class_name PetCtrl
extends CharacterBody3D

## Deterministic allied Pet (Colosso / Lobo Alfa) with -50% indirect AoE damage and Fallen state.

@export var body_radius: float = 0.55

var owner_player: Node3D = null
var max_hp: float = 240.0
var hp: float = 240.0
var atk_damage: float = 18.0
var move_speed: float = 7.0
var is_fallen: bool = false
var _revive_timer: float = 0.0
var _attack_timer: float = 0.0
var _forced_target: Node3D = null
var _buff: float = 0.0
var _buff_timer: float = 0.0


func _ready() -> void:
	add_to_group(&"pets")
	max_hp *= 1.0 + _set_bonus()
	hp = max_hp


func _set_bonus() -> float:
	var bonus := float(GameState.get_computed_player_stats().get("invocacao_poder_pct", 0.0)) / 100.0
	return bonus + (0.25 if GameState.set_bonuses.has("pacto_sombrio") else 0.0)


func apply_buff(pct: float, duration: float) -> void:
	_buff = pct
	_buff_timer = duration
	hp = minf(max_hp, hp + max_hp * 0.25)
	is_fallen = false


func command_attack(target: Node3D) -> void:
	_forced_target = target


func is_alive() -> bool:
	return not is_fallen and hp > 0.0


func take_damage(amount: float, _source: Node = null, _element: String = "FISICO", is_indirect_aoe: bool = false) -> void:
	if is_fallen:
		return
	var mult := 0.5 if is_indirect_aoe else 1.0
	hp = maxf(0.0, hp - amount * mult)
	if hp <= 0.0:
		is_fallen = true
		_revive_timer = 8.0
		EventBus.show_floating_text.emit(global_position + Vector3(0, 1.5, 0), "Pet Caído!", Color(0.9, 0.5, 0.2))


func _physics_process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if is_fallen:
		_revive_timer -= dt
		if _revive_timer <= 0.0:
			is_fallen = false
			hp = max_hp * 0.75
		return

	_attack_timer = maxf(0.0, _attack_timer - dt)
	_buff_timer -= dt
	if _buff_timer <= 0.0:
		_buff = 0.0
	var target := _resolve_target()
	if target != null and is_instance_valid(target):
		var dist := CombatMath.effective_xz_distance(global_position, target.global_position, body_radius, 0.6)
		if dist <= 2.4:
			velocity = Vector3.ZERO
			if _attack_timer <= 0.0 and target.has_method("take_damage"):
				_attack_timer = 1.15
				target.take_damage(atk_damage * (1.0 + _buff + _set_bonus()), self, "FISICO", false)
		else:
			var dir := (target.global_position - global_position)
			dir.y = 0.0
			velocity = dir.normalized() * move_speed
	elif owner_player != null and is_instance_valid(owner_player):
		var follow_pos := owner_player.global_position + Vector3(2.2, 0.0, 1.5)
		var d := follow_pos - global_position
		d.y = 0.0
		velocity = d.normalized() * move_speed if d.length() > 1.2 else Vector3.ZERO

	move_and_slide()


func _resolve_target() -> Node3D:
	if _forced_target != null and is_instance_valid(_forced_target):
		if not _forced_target.has_method("is_alive") or _forced_target.is_alive():
			return _forced_target
	_forced_target = null
	var best: Node3D = null
	var best_d := 14.0
	for e in get_tree().get_nodes_in_group(&"enemies"):
		if e is Node3D and is_instance_valid(e):
			var d := CombatMath.effective_xz_distance(global_position, (e as Node3D).global_position)
			if d < best_d:
				best_d = d
				best = e as Node3D
	return best
