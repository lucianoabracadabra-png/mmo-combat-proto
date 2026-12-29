class_name SkillExecutor
extends Node

## Executa habilidades descritas em dados: validar -> conjurar -> cobrar -> aplicar efeitos.

const SURFACE_SCRIPT := preload("res://scripts/combat/surface_node.gd")

var cooldowns: Dictionary = {}
var gcd_left: float = 0.0
var gcd_total: float = 1.0
var queued_skill_id: String = ""
var queued_target_ref: WeakRef = null
var queued_ground_pos: Vector3 = Vector3.ZERO
var has_queued: bool = false
var cast_generation: int = 0

var is_casting: bool = false
var cast_skill_id: String = ""
var cast_elapsed: float = 0.0
var cast_duration: float = 0.0
var cast_target: Node3D = null
var cast_ground_pos: Vector3 = Vector3.ZERO

var _owner_player: Node3D = null


func setup(player_node: Node3D) -> void:
	_owner_player = player_node


func reset_all_cooldowns() -> void:
	cooldowns.clear()
	gcd_left = 0.0
	has_queued = false
	queued_target_ref = null
	is_casting = false
	cast_generation += 1
	EventBus.skill_cooldowns_updated.emit(cooldowns, gcd_left, gcd_total)


func cancel_cast() -> void:
	cast_generation += 1 # Invalida timers multi-hit pendentes de casts interrompidos!
	if not is_casting:
		return
	is_casting = false
	cast_target = null
	gcd_left = 0.0
	EventBus.cast_bar_updated.emit(_owner_player, "", 0.0, false)


func tick(delta: float) -> void:
	var dt := minf(delta, 0.05)
	gcd_left = maxf(0.0, gcd_left - dt)
	for k in cooldowns.keys():
		cooldowns[k] = maxf(0.0, float(cooldowns[k]) - dt)

	if is_casting:
		cast_elapsed += dt
		var skill := DataDB.get_skill(cast_skill_id)
		EventBus.cast_bar_updated.emit(_owner_player, str(skill.get("name", cast_skill_id)), clampf(cast_elapsed / maxf(cast_duration, 0.01), 0.0, 1.0), true)
		if cast_elapsed >= cast_duration:
			is_casting = false
			EventBus.cast_bar_updated.emit(_owner_player, "", 0.0, false)
			var needs_target := str(skill.get("targeting", "self")) == "unit_enemy"
			if not needs_target or (cast_target != null and is_instance_valid(cast_target) and (not cast_target.has_method("is_alive") or cast_target.is_alive())):
				if _owner_player.can_pay(get_cost(skill)):
					_commit(skill, cast_target if is_instance_valid(cast_target) else null, cast_ground_pos)
			else:
				gcd_left = 0.0 # Alvo morreu durante cast: devolve GCD sem cobrar recurso/recarga!

	if has_queued and gcd_left <= 0.0 and not is_casting:
		has_queued = false
		# Preserva o ALVO ORIGINAL capturado ao enfileirar (P0.10)!
		var q_target: Node3D = queued_target_ref.get_ref() if queued_target_ref != null else null
		queued_target_ref = null
		try_cast(queued_skill_id, q_target, queued_ground_pos)

	EventBus.skill_cooldowns_updated.emit(cooldowns, gcd_left, gcd_total)


func get_cost(skill: Dictionary) -> float:
	var stats := GameState.get_computed_player_stats()
	var mult := maxf(0.25, 1.0 - float(stats.get("reducao_custo_pct", 0.0)) / 100.0 + float(stats.get("custo_recurso_pct", 0.0)) / 100.0)
	return float(skill.get("cost_resource", 0.0)) * mult


func try_cast(skill_id: String, target: Node3D, ground_pos: Vector3 = Vector3.ZERO) -> bool:
	var skill := DataDB.get_skill(skill_id)
	if skill.is_empty() or _owner_player == null or is_casting:
		return false

	var uses_gcd := bool(skill.get("gcd", true)) and not bool(skill.get("off_gcd", false))
	if uses_gcd and gcd_left > 0.0:
		if gcd_left <= float(DataDB.get_abilities_meta().get("input_buffer_sec", 0.22)):
			queued_skill_id = skill_id
			queued_target_ref = weakref(target) if target != null else null
			queued_ground_pos = ground_pos
			has_queued = true
		return false
	if float(cooldowns.get(skill_id, 0.0)) > 0.0:
		return false
	if not _owner_player.can_pay(get_cost(skill)):
		EventBus.status_message.emit("Recurso insuficiente!")
		return false

	if str(skill.get("targeting", "self")) == "unit_enemy":
		if target == null or not is_instance_valid(target):
			EventBus.status_message.emit("Selecione um alvo inimigo!")
			return false
		var max_range := float(skill.get("range", 18.0))
		var dist := CombatMath.effective_xz_distance(_owner_player.global_position, target.global_position, 0.5, float(target.body_radius))
		if dist > max_range:
			EventBus.status_message.emit("Alvo fora de alcance (%.1fm / %.1fm)" % [dist, max_range])
			return false

	var haste := float(GameState.get_computed_player_stats().get("aceleracao", 0.0))
	if uses_gcd:
		gcd_total = CombatMath.compute_gcd(haste)
		gcd_left = gcd_total

	var cast_t := float(skill.get("cast_time", 0.0))
	if cast_t > 0.0:
		is_casting = true
		cast_skill_id = skill_id
		cast_elapsed = 0.0
		cast_duration = CombatMath.compute_real_cooldown(cast_t, haste, 0.25)
		cast_target = target
		cast_ground_pos = ground_pos
		return true

	_commit(skill, target, ground_pos)
	return true


## Cobra custo e recarga apenas quando a habilidade realmente sai.
func _commit(skill: Dictionary, target: Node3D, ground_pos: Vector3) -> void:
	var haste := float(GameState.get_computed_player_stats().get("aceleracao", 0.0))
	cooldowns[str(skill.get("id", ""))] = CombatMath.compute_real_cooldown(float(skill.get("cooldown", 1.0)), haste, 0.35)
	_owner_player.pay(get_cost(skill))
	var gain := float(skill.get("gain_resource", 0.0))
	if gain > 0.0:
		_owner_player.gain_resource(gain)
	SkillEffects.resolve(_owner_player, skill, target, ground_pos, SURFACE_SCRIPT)
