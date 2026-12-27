class_name SkillExecutor
extends Node

## Executes data-driven skills with GCD, Input Buffer (0.2s), cast bars, and SurfaceNode spawning.

const SURFACE_SCRIPT := preload("res://scripts/combat/surface_node.gd")

var cooldowns: Dictionary = {}
var gcd_left: float = 0.0
var gcd_total: float = 1.0
var queued_skill_id: String = ""
var queued_ground_pos: Vector3 = Vector3.ZERO
var has_queued: bool = false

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
	is_casting = false
	EventBus.skill_cooldowns_updated.emit(cooldowns, gcd_left, gcd_total)


func tick(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if gcd_left > 0.0:
		gcd_left = maxf(0.0, gcd_left - dt)

	for k in cooldowns.keys():
		if cooldowns[k] > 0.0:
			cooldowns[k] = maxf(0.0, cooldowns[k] - dt)

	if is_casting:
		cast_elapsed += dt
		var skill := DataDB.get_skill(cast_skill_id)
		EventBus.cast_bar_updated.emit(_owner_player, str(skill.get("name", cast_skill_id)), clampf(cast_elapsed / maxf(cast_duration, 0.01), 0.0, 1.0), true)
		if cast_elapsed >= cast_duration:
			is_casting = false
			EventBus.cast_bar_updated.emit(_owner_player, "", 0.0, false)
			_resolve_skill(skill, cast_target, cast_ground_pos)

	if has_queued and gcd_left <= 0.0 and not is_casting:
		var q_id := queued_skill_id
		var q_pos := queued_ground_pos
		has_queued = false
		try_cast(q_id, _owner_player.get_current_target() if _owner_player.has_method("get_current_target") else null, q_pos)

	EventBus.skill_cooldowns_updated.emit(cooldowns, gcd_left, gcd_total)


func try_cast(skill_id: String, target: Node3D, ground_pos: Vector3 = Vector3.ZERO) -> bool:
	var skill := DataDB.get_skill(skill_id)
	if skill.is_empty() or _owner_player == null:
		return false

	var off_gcd := bool(skill.get("off_gcd", false))
	var uses_gcd := bool(skill.get("gcd", true)) and not off_gcd

	if is_casting:
		return false

	# Input buffer within last input_buffer_sec of GCD (0.22s default)
	var buffer_win := float(DataDB.get_abilities_meta().get("input_buffer_sec", 0.22))
	if uses_gcd and gcd_left > 0.0:
		if gcd_left <= buffer_win:
			queued_skill_id = skill_id
			queued_ground_pos = ground_pos
			has_queued = true
		return false

	if float(cooldowns.get(skill_id, 0.0)) > 0.0:
		return false

	var stats := GameState.get_computed_player_stats()
	var cost_mult := maxf(0.25, 1.0 - float(stats.get("reducao_custo_pct", 0.0)) / 100.0 + float(stats.get("custo_recurso_pct", 0.0)) / 100.0)
	var cost := float(skill.get("cost_resource", 0.0)) * cost_mult
	if _owner_player.has_method("get_resource") and _owner_player.get_resource() < cost:
		EventBus.status_message.emit("Recurso insuficiente!")
		return false

	var targeting := str(skill.get("targeting", "self"))
	var max_range := float(skill.get("range", 18.0))
	if targeting == "unit_enemy":
		if target == null or not is_instance_valid(target):
			EventBus.status_message.emit("Selecione um alvo inimigo!")
			return false
		var target_r := float(target.get("body_radius")) if target.get("body_radius") != null else 0.6
		var dist := CombatMath.effective_xz_distance(_owner_player.global_position, target.global_position, 0.5, target_r)
		if dist > max_range:
			EventBus.status_message.emit("Alvo fora de alcance (%.1fm / %.1fm)" % [dist, max_range])
			return false

	var aceleracao := float(stats.get("aceleracao", 0.0))

	if uses_gcd:
		gcd_total = CombatMath.compute_gcd(aceleracao)
		gcd_left = gcd_total

	var cast_t := float(skill.get("cast_time", 0.0))
	if cast_t > 0.0:
		is_casting = true
		cast_skill_id = skill_id
		cast_elapsed = 0.0
		cast_duration = CombatMath.compute_real_cooldown(cast_t, aceleracao, 0.25)
		cast_target = target
		cast_ground_pos = ground_pos
		return true

	_resolve_skill(skill, target, ground_pos)
	return true


func _resolve_skill(skill: Dictionary, target: Node3D, ground_pos: Vector3) -> void:
	var skill_id := str(skill.get("id", ""))
	var stats := GameState.get_computed_player_stats()
	var aceleracao := float(stats.get("aceleracao", 0.0))
	var base_cd := float(skill.get("cooldown", 1.0))
	cooldowns[skill_id] = CombatMath.compute_real_cooldown(base_cd, aceleracao, 0.35)

	var cost := float(skill.get("cost_resource", 0.0))
	if cost > 0.0 and _owner_player.has_method("spend_resource"):
		_owner_player.spend_resource(cost)
	var gain := float(skill.get("gain_resource", 0.0))
	if gain > 0.0 and _owner_player.has_method("gain_resource"):
		_owner_player.gain_resource(gain)

	var targeting := str(skill.get("targeting", "self"))
	var element := str(skill.get("element", "FISICO"))
	var poder := float(stats.get("poder", 25.0))
	var crit := 5.0 + float(stats.get("critico", 10.0)) + float(skill.get("crit_bonus", 0.0))

	if bool(skill.get("is_rewind", false)) and _owner_player.has_method("trigger_rewind"):
		_owner_player.trigger_rewind()
		return

	if float(skill.get("active_mitigation", 0.0)) > 0.0 and _owner_player.has_method("apply_active_mitigation"):
		_owner_player.apply_active_mitigation(float(skill.get("active_mitigation")), float(skill.get("duration", 4.0)))

	if float(skill.get("heal_amount", 0.0)) > 0.0 and _owner_player.has_method("heal"):
		var heal_amt := float(skill.get("heal_amount")) + poder * float(skill.get("coef_poder", 0.6))
		_owner_player.heal(heal_amt)

	if float(skill.get("dash_backward", 0.0)) > 0.0 and _owner_player.has_method("dash_backward"):
		_owner_player.dash_backward(float(skill.get("dash_backward")))

	if bool(skill.get("dash_to_target", false)) and _owner_player.has_method("dash_to_point"):
		_owner_player.dash_to_point(ground_pos)

	if targeting == "unit_enemy" and target != null and is_instance_valid(target):
		_apply_hit_to_enemy(skill, target, poder, crit, element)
	elif targeting == "ground_aoe":
		var radius := float(skill.get("radius", 4.0)) * (1.0 + float(stats.get("raio_superficie_pct", 0.0)))
		if skill.has("surface_spawn"):
			var surf := Area3D.new()
			surf.set_script(SURFACE_SCRIPT)
			surf.configure(skill.get("surface_spawn", {}), _owner_player, radius, "player")
			_owner_player.get_parent().add_child(surf)
			surf.global_position = Vector3(ground_pos.x, 0.0, ground_pos.z)

		ElementalSys.trigger_area_element(_owner_player.get_tree(), ground_pos, radius, element, _owner_player)
		for enemy in _owner_player.get_tree().get_nodes_in_group(&"enemies"):
			if not (enemy is Node3D) or not is_instance_valid(enemy):
				continue
			var er := float(enemy.get("body_radius")) if enemy.get("body_radius") != null else 0.6
			if CombatMath.effective_xz_distance(ground_pos, (enemy as Node3D).global_position, radius, er) <= 0.1:
				_apply_hit_to_enemy(skill, enemy as Node3D, poder, crit, element)
	elif targeting == "pet_command":
		for pet in _owner_player.get_tree().get_nodes_in_group(&"pets"):
			if pet.has_method("command_attack") and target != null:
				pet.command_attack(target)


func _apply_hit_to_enemy(skill: Dictionary, enemy: Node3D, poder: float, crit: float, element: String) -> void:
	var base_dmg := float(skill.get("base_damage", 0.0))
	if base_dmg > 0.0 and enemy.has_method("take_damage"):
		var e_def := float(enemy.get("defesa")) if enemy.get("defesa") != null else 10.0
		var res := CombatMath.compute_damage(base_dmg, poder, float(skill.get("coef_poder", 0.8)), e_def, GameState.level, crit)
		enemy.take_damage(float(res["damage"]), _owner_player, element, bool(res["is_crit"]))

	if bool(skill.get("interrupt", false)) and enemy.has_method("interrupt_cast"):
		enemy.interrupt_cast()
	if float(skill.get("taunt_duration", 0.0)) > 0.0 and enemy.has_method("apply_taunt"):
		enemy.apply_taunt(_owner_player, float(skill.get("taunt_duration")))
	if float(skill.get("stun_duration", 0.0)) > 0.0 and enemy.has_method("apply_stun"):
		enemy.apply_stun(float(skill.get("stun_duration")))
	if float(skill.get("slow_pct", 0.0)) > 0.0 and enemy.has_method("apply_slow"):
		enemy.apply_slow(float(skill.get("slow_pct")), float(skill.get("slow_duration", 3.0)))
