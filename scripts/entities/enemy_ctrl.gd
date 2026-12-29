class_name EnemyCtrl
extends CharacterBody3D

## Data-driven enemy state machine: threat table, DR on CC, cast bars, Interrupt, and Stagger.

const SURFACE_SCRIPT := preload("res://scripts/combat/surface_node.gd")

enum State { CHASE, TELEGRAPH, CASTING, STAGGER }

var monster_id: String = "enxame"
var mob_name: String = "Inimigo"
var body_radius: float = 0.65
var max_hp: float:
	get: return entity_state.max_hp if entity_state != null else _cfg_max_hp
	set(v):
		_cfg_max_hp = v
		if entity_state != null:
			entity_state.max_hp = v
var hp: float:
	get: return entity_state.hp if entity_state != null else _cfg_hp
	set(v):
		_cfg_hp = v
		if entity_state != null:
			entity_state.hp = v
var _cfg_max_hp: float = 100.0
var _cfg_hp: float = 100.0
var _role: String = "swarm"
var ai_ctrl: AIController = null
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
var _dots: Dictionary = {} # id -> {dps, left, source, element}
var _dot_tick: float = 0.0
var _vuln: float = 0.0
var _vuln_timer: float = 0.0
var _weaken: float = 0.0
var _weaken_timer: float = 0.0
var _charm_timer: float = 0.0
var _telegraph: Node3D = null
var _cast_label: Label3D = null
var _strike_pos: Vector3 = Vector3.ZERO
var _dead: bool = false
var entity_state: EntityState = null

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

	var diff_cfg := DifficultyConfig.get_config(GameState.difficulty)
	var hp_scale := (1.0 if wave_num <= 10 else pow(1.18, float(wave_num - 10))) * float(diff_cfg["enemy_hp_mult"])
	var dmg_scale := (1.0 if wave_num <= 10 else pow(1.10, float(wave_num - 10))) * float(diff_cfg["enemy_dmg_mult"])
	_role = str(cfg.get("role", "swarm"))

	_cfg_max_hp = float(cfg.get("hp", 100.0)) * hp_scale
	_cfg_hp = _cfg_max_hp
	damage = float(cfg.get("damage", 12.0)) * dmg_scale
	defesa = float(cfg.get("defesa", 10.0))
	base_speed = float(cfg.get("speed", 5.5))
	attack_range = float(cfg.get("attack_range", 2.5))
	attack_cooldown = float(cfg.get("attack_cooldown", 1.4))
	cast_time = float(cfg.get("cast_time", 0.0))
	telegraph_time = float(cfg.get("telegraph_time", 0.0))
	posture_max = float(cfg.get("posture_max", 0.0))
	posture = posture_max
	gold_reward = int(round(float(gold_reward) * float(diff_cfg["reward_mult"])))
	xp_reward = int(round(float(xp_reward) * float(diff_cfg["reward_mult"])))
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
	entity_state = EntityState.new(mob_name, &"enemy", {"STR": 12, "AGI": 10, "DEX": 10, "INT": 8, "RAC": 8, "PER": 8, "VIT": 14, "VOL": 8, "LUK": 5})
	entity_state.class_base_stats = {"vida_max": _cfg_max_hp}
	entity_state.max_hp = _cfg_max_hp
	entity_state.hp = _cfg_hp
	entity_state.exp_reward = xp_reward
	entity_state.equipment["armadura"] = EquipmentInstance.create("enemy_hide", {"slot": "armadura", "base_value": defesa, "rank": 1})
	entity_state.died_once.connect(func(_e: EntityState, _k: EntityState) -> void: _finalize_rewards_once())
	add_child(entity_state)
	var arch := AIController.Archetype.MELEE_FIGHTER
	if _role in ["caster", "toxic"]:
		arch = AIController.Archetype.RANGED_ATTACKER
	elif _role == "support":
		arch = AIController.Archetype.SUPPORT
	ai_ctrl = AIController.new(entity_state, arch, randf() * 0.15)
	_apply_visual_scale_and_color()
	_cast_label = Label3D.new()
	_cast_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_cast_label.no_depth_test = true
	_cast_label.pixel_size = 0.012
	_cast_label.position.y = 2.6 + body_radius
	add_child(_cast_label)


func _apply_visual_scale_and_color() -> void:
	if mesh_inst == null:
		return
	var s := body_radius * 1.6
	mesh_inst.scale = Vector3(s, s * (1.5 if is_boss else 1.15), s)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _base_color
	mesh_inst.material_override = mat


func is_alive() -> bool:
	return not _dead and hp > 0.0


func _physics_process(delta: float) -> void:
	if not is_alive():
		return
	var dt := minf(delta, 0.05)

	if _flash_timer > 0.0:
		_flash_timer -= dt
		if _flash_timer <= 0.0 and mesh_inst != null and mesh_inst.material_override is StandardMaterial3D:
			(mesh_inst.material_override as StandardMaterial3D).albedo_color = _base_color

	_process_statuses(dt)
	if not is_alive():
		return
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

	if _charm_timer > 0.0:
		_charm_timer -= dt
		_act_charmed(dt)
		return

	var target := _pick_threat_target()
	if target == null:
		return

	if state == State.CASTING or state == State.TELEGRAPH:
		_state_timer -= dt
		if state == State.CASTING:
			var pct := int(100.0 * clampf(1.0 - _state_timer / maxf(cast_time, 0.01), 0.0, 1.0))
			_cast_label.text = "CONJURANDO %d%%" % pct
		if _state_timer <= 0.0:
			_execute_area_attack()
			_end_windup()
		return

	var dist := CombatMath.effective_xz_distance(global_position, target.global_position, body_radius, 0.5)
	if dist <= attack_range:
		velocity = Vector3.ZERO
		if _attack_cd_timer <= 0.0:
			if cast_time > 0.0 and _interrupt_lock_timer <= 0.0:
				_begin_windup(State.CASTING, cast_time, target.global_position, 3.0)
			elif telegraph_time > 0.0:
				_begin_windup(State.TELEGRAPH, telegraph_time, target.global_position, 2.6)
			else:
				_execute_attack(target)
	else:
		var dir := target.global_position - global_position
		dir.y = 0.0
		velocity = dir.normalized() * (base_speed * _slow_mult)
		move_and_slide()


func _begin_windup(new_state: State, time: float, pos: Vector3, radius: float) -> void:
	state = new_state
	_state_timer = time
	_strike_pos = Vector3(pos.x, 0.0, pos.z)
	_telegraph = Vfx.telegraph(radius * (1.5 if is_boss else 1.0), time)
	get_parent().add_child(_telegraph)
	_telegraph.global_position = _strike_pos + Vector3(0, 0.07, 0)


func _end_windup() -> void:
	state = State.CHASE if state != State.STAGGER else state
	_cast_label.text = ""
	if is_instance_valid(_telegraph):
		_telegraph.queue_free()
	_telegraph = null


## Acerta quem estiver dentro da área desenhada: sair dela evita o golpe.
func _execute_area_attack() -> void:
	_attack_cd_timer = attack_cooldown
	var radius := (3.0 if state == State.CASTING else 2.6) * (1.5 if is_boss else 1.0)
	Vfx.burst(get_parent(), _strike_pos, radius, Color(1.0, 0.3, 0.1))
	for p in get_tree().get_nodes_in_group(&"player") + get_tree().get_nodes_in_group(&"pets"):
		if CombatMath.effective_xz_distance(_strike_pos, p.global_position, radius, 0.5) <= 0.0:
			p.take_damage(damage * (1.0 - _weaken), self, "FISICO", false)


func _execute_attack(target: Node3D) -> void:
	_attack_cd_timer = attack_cooldown
	if target != null and is_instance_valid(target) and target.has_method("take_damage"):
		var dist := CombatMath.effective_xz_distance(global_position, target.global_position, body_radius, 0.5)
		if dist <= attack_range + 1.2:
			var t_es: EntityState = target.get("entity_state") if target.get("entity_state") is EntityState else null
			if t_es != null and entity_state != null:
				var res := ActionSystem.resolve_entity_hit(entity_state, t_es, {
					"name": mob_name,
					"is_magic": _role == "caster",
					"weapon_min": damage * 0.85 * (1.0 - _weaken),
					"weapon_max": damage * 1.15 * (1.0 - _weaken),
					"skill_coef": 1.0
				})
				if target.has_method("_emit_vitals"):
					target._emit_vitals()
				if str(res["outcome"]) in ["DODGED", "PERFECT_DODGE"]:
					EventBus.show_floating_text.emit(target.global_position + Vector3(0, 1.8, 0), "ESQUIVA", Color(0.8, 0.9, 1.0))
				elif float(res["final_damage"]) > 0.0:
					EventBus.show_floating_text.emit(target.global_position + Vector3(0, 1.8, 0), "-%d" % int(round(float(res["final_damage"]))), Color(1.0, 0.3, 0.3))
			else:
				target.take_damage(damage * (1.0 - _weaken), self, "FISICO", false)


func _act_charmed(_dt: float) -> void:
	var victim: Node3D = null
	var best := 18.0
	for e in get_tree().get_nodes_in_group(&"enemies"):
		var d := global_position.distance_to(e.global_position)
		if e != self and e.is_alive() and d < best:
			best = d
			victim = e
	if victim == null:
		return
	if best - body_radius - victim.body_radius > 1.5:
		velocity = (victim.global_position - global_position).normalized() * base_speed
		move_and_slide()
	elif _attack_cd_timer <= 0.0:
		_attack_cd_timer = attack_cooldown
		victim.take_damage(damage, self, "FISICO", false)


func _process_statuses(dt: float) -> void:
	_vuln_timer = maxf(0.0, _vuln_timer - dt)
	if _vuln_timer <= 0.0:
		_vuln = 0.0
	_weaken_timer = maxf(0.0, _weaken_timer - dt)
	if _weaken_timer <= 0.0:
		_weaken = 0.0
	_dot_tick += dt
	if _dot_tick < 0.5:
		return
	_dot_tick -= 0.5
	for id in _dots.keys():
		if not is_alive():
			return
		var d: Dictionary = _dots[id]
		d["left"] -= 0.5
		var src: Node = d["source"] if is_instance_valid(d["source"]) else null
		take_damage(float(d["dps"]) * 0.5, src, str(d["element"]), false)
		if d["left"] <= 0.0:
			_dots.erase(id)


func apply_dot(id: String, dps: float, dur: float, source: Node, element: String) -> void:
	_dots[id] = {"dps": dps, "left": dur, "source": source, "element": element}


## Remove os efeitos de dano contínuo e devolve o dano que ainda causariam.
func consume_dots() -> float:
	var total := 0.0
	for d in _dots.values():
		total += float(d["dps"]) * float(d["left"])
	_dots.clear()
	return total


func apply_vulnerability(pct: float, dur: float) -> void:
	_vuln = maxf(_vuln, pct)
	_vuln_timer = maxf(_vuln_timer, dur)


func apply_weaken(pct: float, dur: float) -> void:
	_weaken = clampf(maxf(_weaken, pct), 0.0, 0.8)
	_weaken_timer = maxf(_weaken_timer, dur)


func apply_charm(dur: float) -> void:
	if is_boss or is_elite:
		_damage_posture(dur * 20.0)
		return
	_end_windup()
	_charm_timer = maxf(_charm_timer, dur)
	EventBus.show_floating_text.emit(global_position + Vector3(0, 1.8, 0), "DOMINADO!", Color(1.0, 0.45, 0.85))


func push_from(origin: Vector3, dist: float) -> void:
	if is_boss:
		return
	var dir := global_position - origin
	dir.y = 0.0
	move_and_collide(dir.normalized() * dist)


func is_casting() -> bool:
	return state == State.CASTING


func _pick_threat_target() -> Node3D:
	if _taunt_target != null and is_instance_valid(_taunt_target):
		return _taunt_target
	if ai_ctrl != null and entity_state != null:
		var cands: Array[Dictionary] = []
		var node_map := {}
		for p in get_tree().get_nodes_in_group(&"player") + get_tree().get_nodes_in_group(&"pets") + get_tree().get_nodes_in_group(&"enemies"):
			if p == self or not (p is Node3D) or not is_instance_valid(p):
				continue
			var p_es: EntityState = p.get("entity_state") if p.get("entity_state") is EntityState else null
			if p_es == null:
				continue
			node_map[p_es.entity_id] = p
			cands.append({"entity": p_es, "pos": (p as Node3D).global_position, "los": true, "is_casting": false})
		var dec := ai_ctrl.evaluate(global_position, cands)
		var tgt_es: EntityState = dec.get("target", null)
		if tgt_es != null and node_map.has(tgt_es.entity_id):
			return node_map[tgt_es.entity_id] as Node3D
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
	var final_dmg := amount * mult * (1.0 + _vuln)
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
		var threat_mult := 1.0
		if source.is_in_group(&"player"):
			threat_mult += float(GameState.get_computed_player_stats().get("ameaca_pct", 0.0)) / 100.0
		_threat_table[sid] = float(_threat_table.get(sid, 0.0)) + final_dmg * threat_mult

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
		_end_windup()
		_interrupt_lock_timer = 2.5
		GameState.total_interrupts += 1
		EventBus.on_interrupt.emit(null, self)
		EventBus.show_floating_text.emit(global_position + Vector3(0, 1.8, 0), "INTERROMPIDO!", Color(0.35, 0.9, 1.0))
	if is_boss or is_elite:
		_damage_posture(35.0)


func _damage_posture(amt: float) -> void:
	if posture_max <= 0.0 or state == State.STAGGER:
		return
	posture = maxf(0.0, posture - amt)
	if posture <= 0.0:
		_end_windup()
		state = State.STAGGER
		_state_timer = 4.0
		EventBus.show_floating_text.emit(global_position + Vector3(0, 2.0, 0), "STAGGER!", Color(1.0, 0.65, 0.1))


func sync_from_entity_state(res: Dictionary, source: Node) -> void:
	var final_dmg := float(res.get("final_damage", 0.0))
	var is_crit := bool(res.get("is_crit", false))
	var element := str(res.get("element", "FISICO"))
	GameState.total_damage_dealt += final_dmg
	EventBus.damage_dealt.emit(source, self, final_dmg, is_crit, element)
	EventBus.show_floating_text.emit(
		global_position + Vector3(0, 1.5, 0),
		"%d%s" % [int(round(final_dmg)), "!" if is_crit else ""],
		Color(1.0, 0.85, 0.2) if is_crit else Color.WHITE
	)
	if source != null and ai_ctrl != null:
		var src_es: EntityState = source.get("entity_state") if source.get("entity_state") is EntityState else null
		if src_es != null:
			ai_ctrl.add_threat(src_es.entity_id, final_dmg)
	_flash_timer = 0.07
	if mesh_inst != null and mesh_inst.material_override is StandardMaterial3D:
		(mesh_inst.material_override as StandardMaterial3D).albedo_color = Color.WHITE
	if entity_state != null and entity_state.hp <= 0.0:
		_die(source)


func _finalize_rewards_once() -> void:
	if _dead:
		return
	_dead = true
	GameState.total_kills += 1
	GameState.add_gold(gold_reward)
	GameState.add_exp(xp_reward)
	EventBus.entity_died.emit(self, null)


func _die(killer: Node) -> void:
	if _dead:
		return # P0 FIX: garante morte, XP e loot exatamente uma vez!
	_finalize_rewards_once()
	if entity_state != null:
		entity_state.finalize_death(killer.get("entity_state") if (killer != null and killer.get("entity_state") is EntityState) else null)
	_end_windup()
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
