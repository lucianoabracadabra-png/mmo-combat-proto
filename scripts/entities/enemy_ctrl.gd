class_name EnemyCtrl
extends CharacterBody3D

## Data-driven enemy state machine: threat table, DR on CC, cast bars, Interrupt, and Stagger.

const SURFACE_SCRIPT := preload("res://scripts/combat/surface_node.gd")

enum State { CHASE, TELEGRAPH, CASTING, STAGGER }

var monster_id: String = "enxame"
var mob_name: String = "Inimigo"
var body_radius: float = 0.65
var max_hp: float = 100.0
var hp: float = 100.0
var damage: float = 12.0
var defesa: float = 10.0
var base_speed: float = 5.5
var attack_range: float = 2.5
var attack_cooldown: float = 1.4
var cast_time: float = 0.0
var telegraph_time: float = 0.0
var is_elite: bool = false
var is_boss: bool = false
var posture_max: float = 0.0
var posture: float = 0.0
var drops_poison_on_death: bool = false
var gold_reward: int = 10
var xp_reward: int = 20

var state: State = State.CHASE
var _attack_cd_timer: float = 0.0
var _state_timer: float = 0.0
var _slow_mult: float = 1.0
var _slow_timer: float = 0.0
var _stun_timer: float = 0.0
var _interrupt_lock_timer: float = 0.0
var _taunt_target: Node3D = null
var _taunt_timer: float = 0.0
var _threat_table: Dictionary = {} # instance_id -> float
var _cc_timestamps: Array[float] = []
var _flash_timer: float = 0.0
var _base_color: Color = Color(0.9, 0.25, 0.25)

@onready var mesh_inst: MeshInstance3D = $MeshInstance3D


func configure(cfg: Dictionary, wave_num: int = 1) -> void:
	monster_id = str(cfg.get("id", "enxame"))
	mob_name = str(cfg.get("name", "Inimigo"))
	body_radius = float(cfg.get("radius", 0.65))
	is_elite = bool(cfg.get("is_elite", false))
	is_boss = bool(cfg.get("is_boss", false))
	drops_poison_on_death = bool(cfg.get("drops_poison_on_death", false))
	gold_reward = int(cfg.get("gold_reward", 10))
	xp_reward = int(cfg.get("xp_reward", 20))

	var hp_scale := 1.0 if wave_num <= 10 else pow(1.18, float(wave_num - 10))
	var dmg_scale := 1.0 if wave_num <= 10 else pow(1.10, float(wave_num - 10))

	max_hp = float(cfg.get("hp", 100.0)) * hp_scale
	hp = max_hp
	damage = float(cfg.get("damage", 12.0)) * dmg_scale
	defesa = float(cfg.get("defesa", 10.0))
	base_speed = float(cfg.get("speed", 5.5))
	attack_range = float(cfg.get("attack_range", 2.5))
	attack_cooldown = float(cfg.get("attack_cooldown", 1.4))
	cast_time = float(cfg.get("cast_time", 0.0))
	telegraph_time = float(cfg.get("telegraph_time", 0.0))
	posture_max = float(cfg.get("posture_max", 0.0))
	posture = posture_max

	var col_arr: Array = cfg.get("color", [0.9, 0.25, 0.25])
	if col_arr.size() >= 3:
		_base_color = Color(float(col_arr[0]), float(col_arr[1]), float(col_arr[2]))


func _ready() -> void:
	add_to_group(&"enemies")
	_apply_visual_scale_and_color()


func _apply_visual_scale_and_color() -> void:
	if mesh_inst == null:
		return
	var s := body_radius * 1.6
	mesh_inst.scale = Vector3(s, s * (1.5 if is_boss else 1.15), s)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _base_color
	mesh_inst.material_override = mat


func is_alive() -> bool:
	return hp > 0.0


func _physics_process(delta: float) -> void:
	if not is_alive():
		return
	var dt := minf(delta, 0.05)

	if _flash_timer > 0.0:
		_flash_timer -= dt
		if _flash_timer <= 0.0 and mesh_inst != null and mesh_inst.material_override is StandardMaterial3D:
			(mesh_inst.material_override as StandardMaterial3D).albedo_color = _base_color

	_attack_cd_timer = maxf(0.0, _attack_cd_timer - dt)
	_interrupt_lock_timer = maxf(0.0, _interrupt_lock_timer - dt)
	if _taunt_timer > 0.0:
		_taunt_timer -= dt
		if _taunt_timer <= 0.0:
			_taunt_target = null
	if _slow_timer > 0.0:
		_slow_timer -= dt
		if _slow_timer <= 0.0:
			_slow_mult = 1.0
	if _stun_timer > 0.0:
		_stun_timer -= dt
		return

	if state == State.STAGGER:
		_state_timer -= dt
		if _state_timer <= 0.0:
			state = State.CHASE
			posture = posture_max
		return

	var target := _pick_threat_target()
	if target == null:
		return

	if state == State.CASTING or state == State.TELEGRAPH:
		_state_timer -= dt
		var total := cast_time if state == State.CASTING else telegraph_time
		if state == State.CASTING:
			EventBus.cast_bar_updated.emit(self, mob_name + " (Cast)", clampf(1.0 - (_state_timer / maxf(total, 0.01)), 0.0, 1.0), true)
		if _state_timer <= 0.0:
			if state == State.CASTING:
				EventBus.cast_bar_updated.emit(self, "", 0.0, false)
			_execute_attack(target)
			state = State.CHASE
		return

	var dist := CombatMath.effective_xz_distance(global_position, target.global_position, body_radius, 0.5)
	if dist <= attack_range:
		velocity = Vector3.ZERO
		if _attack_cd_timer <= 0.0:
			if cast_time > 0.0 and _interrupt_lock_timer <= 0.0:
				state = State.CASTING
				_state_timer = cast_time
			elif telegraph_time > 0.0:
				state = State.TELEGRAPH
				_state_timer = telegraph_time
			else:
				_execute_attack(target)
	else:
		var dir := target.global_position - global_position
		dir.y = 0.0
		velocity = dir.normalized() * (base_speed * _slow_mult)
		move_and_slide()


func _execute_attack(target: Node3D) -> void:
	_attack_cd_timer = attack_cooldown
	if target != null and is_instance_valid(target) and target.has_method("take_damage"):
		var dist := CombatMath.effective_xz_distance(global_position, target.global_position, body_radius, 0.5)
		if dist <= attack_range + 1.2:
			target.take_damage(damage, self, "FISICO", false)


func _pick_threat_target() -> Node3D:
	if _taunt_target != null and is_instance_valid(_taunt_target):
		return _taunt_target
	var best: Node3D = null
	var best_threat := -1.0
	for p in get_tree().get_nodes_in_group(&"player") + get_tree().get_nodes_in_group(&"pets"):
		if not (p is Node3D) or not is_instance_valid(p):
			continue
		if p.has_method("is_alive") and not p.is_alive():
			continue
		var t := float(_threat_table.get(p.get_instance_id(), 0.0))
		if t > best_threat:
			best_threat = t
			best = p as Node3D
	if best == null:
		var players := get_tree().get_nodes_in_group(&"player")
		if not players.is_empty():
			return players[0] as Node3D
	return best


func take_damage(amount: float, source: Node = null, element: String = "FISICO", is_crit: bool = false) -> void:
	if not is_alive():
		return
	var mult := 1.25 if state == State.STAGGER else 1.0
	var final_dmg := amount * mult
	hp = maxf(0.0, hp - final_dmg)

	GameState.total_damage_dealt += final_dmg
	EventBus.damage_dealt.emit(source, self, final_dmg, is_crit, element)
	EventBus.show_floating_text.emit(
		global_position + Vector3(0, 1.5, 0),
		"%d%s" % [int(round(final_dmg)), "!" if is_crit else ""],
		Color(1.0, 0.85, 0.2) if is_crit else Color.WHITE
	)

	if source != null:
		var sid := source.get_instance_id()
		_threat_table[sid] = float(_threat_table.get(sid, 0.0)) + final_dmg

	_flash_timer = 0.07
	if mesh_inst != null and mesh_inst.material_override is StandardMaterial3D:
		(mesh_inst.material_override as StandardMaterial3D).albedo_color = Color.WHITE

	if hp <= 0.0:
		_die(source)


func apply_taunt(source: Node3D, dur: float) -> void:
	_taunt_target = source
	_taunt_timer = dur
	var sid := source.get_instance_id()
	_threat_table[sid] = float(_threat_table.get(sid, 0.0)) * 1.15 + 50.0


func apply_slow(pct: float, dur: float) -> void:
	_slow_mult = clampf(1.0 - pct, 0.25, 1.0)
	_slow_timer = maxf(_slow_timer, dur)


func apply_stun(dur: float) -> void:
	if is_boss or is_elite:
		_damage_posture(dur * 25.0)
		return
	var now := Time.get_ticks_msec() / 1000.0
	_cc_timestamps = _cc_timestamps.filter(func(t: float) -> bool: return now - t <= 12.0)
	var mult := CombatMath.dr_multiplier(_cc_timestamps.size())
	if mult <= 0.0:
		EventBus.show_floating_text.emit(global_position + Vector3(0, 1.6, 0), "IMUNE", Color(0.7, 0.7, 0.7))
		return
	_cc_timestamps.append(now)
	_stun_timer = maxf(_stun_timer, dur * mult)


func interrupt_cast() -> void:
	if state == State.CASTING:
		state = State.CHASE
		_interrupt_lock_timer = 2.5
		GameState.total_interrupts += 1
		EventBus.on_interrupt.emit(null, self)
		EventBus.cast_bar_updated.emit(self, "", 0.0, false)
		EventBus.show_floating_text.emit(global_position + Vector3(0, 1.8, 0), "INTERROMPIDO!", Color(0.35, 0.9, 1.0))
	if is_boss or is_elite:
		_damage_posture(35.0)


func _damage_posture(amt: float) -> void:
	if posture_max <= 0.0 or state == State.STAGGER:
		return
	posture = maxf(0.0, posture - amt)
	if posture <= 0.0:
		state = State.STAGGER
		_state_timer = 4.0
		EventBus.show_floating_text.emit(global_position + Vector3(0, 2.0, 0), "STAGGER!", Color(1.0, 0.65, 0.1))


func _die(killer: Node) -> void:
	if drops_poison_on_death:
		var surf := Area3D.new()
		surf.set_script(SURFACE_SCRIPT)
		surf.configure({
			"surface_id": "poison_death",
			"element": "VENENO",
			"duration": 5.0,
			"tick_rate": 0.6,
			"tick_damage": 12.0,
			"color": [0.35, 0.9, 0.2, 0.4]
		}, self, 3.2, "enemy")
		get_parent().add_child(surf)
		surf.global_position = Vector3(global_position.x, 0.0, global_position.z)

	GameState.total_kills += 1
	GameState.add_gold(gold_reward)
	GameState.add_exp(xp_reward)
	EventBus.entity_died.emit(self, killer)
	queue_free()
