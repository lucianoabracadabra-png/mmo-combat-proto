class_name PlayerCtrl
extends CharacterBody3D

## WoW-style 3D third-person player controller with orbital camera, targeting, auto-attack, and Rewind.

const PET_SCENE := preload("res://scenes/entities/pet_base.tscn")

@export var body_radius: float = 0.5

var hp: float = 180.0
var max_hp: float = 180.0
var resource: float = 100.0
var max_resource: float = 100.0
var resource_name: String = "Fluxo"
var resource_regen: float = 8.0
var attack_range: float = 18.0
var basic_attack_id: String = "dardo_arcano"
var skill_ids: Array[String] = []
var signature_skill_id: String = ""

var active_mitigation: float = 0.0
var _mitigation_timer: float = 0.0
var _auto_attack_enabled: bool = false
var _auto_attack_timer: float = 0.0
var _yaw: float = 0.0
var _pitch: float = -32.0
var _orbiting: bool = false
var _rewind_history: Array[Dictionary] = []
var _rewind_timer: float = 0.0
var resource_mode: String = "spend"
var shield: float = 0.0
var _shield_timer: float = 0.0
var _buffs: Dictionary = {} # nome -> {value, left}
var _overheat_timer: float = 0.0
var _stagger_pool: float = 0.0
var _hot_tick: float = 0.0
var _next_skill_bonus: float = 0.0
var _next_skill_timer: float = 0.0
var _dead: bool = false
var _in_thorns: bool = false
var entity_state: EntityState = null

@onready var cam_pivot: Node3D = $CamPivot
@onready var spring_arm: SpringArm3D = $CamPivot/SpringArm3D
@onready var camera: Camera3D = $CamPivot/SpringArm3D/Camera3D
@onready var body_mesh: MeshInstance3D = $BodyMesh
@onready var targeting: TargetingSys = $TargetingSys
@onready var skill_exec: SkillExecutor = $SkillExecutor


func _ready() -> void:
	add_to_group(&"player")
	entity_state = EntityState.new("Jogador", &"player", {"STR": 18, "AGI": 16, "DEX": 16, "INT": 18, "RAC": 14, "PER": 14, "VIT": 16, "VOL": 14, "LUK": 12})
	entity_state.controller_type = &"human"
	add_child(entity_state)
	skill_exec.setup(self)
	_load_build_from_state()
	_spawn_pet_if_needed()


func _load_build_from_state() -> void:
	var cls := DataDB.get_class_data(GameState.selected_class_id)
	var sp := DataDB.get_spec(GameState.selected_spec_id)
	resource_name = str(cls.get("resource_name", "Recurso"))
	max_resource = float(cls.get("resource_max", 100.0))
	resource_mode = str(cls.get("resource_mode", "spend"))
	resource = 0.0 if resource_mode == "heat" else max_resource
	resource_regen = float(cls.get("resource_regen", 8.0))
	attack_range = float(cls.get("range", 18.0))
	basic_attack_id = str(cls.get("basic_attack_id", "dardo_arcano"))

	skill_ids.clear()
	for sid in cls.get("skill_ids", []):
		skill_ids.append(str(sid))
	signature_skill_id = str(sp.get("signature_skill_id", ""))

	recalculate_vitals(true)


func recalculate_vitals(reset_to_full: bool = false) -> void:
	var stats := GameState.get_computed_player_stats()
	max_hp = float(stats.get("vida_max", 180.0))
	max_resource = float(DataDB.get_class_data(GameState.selected_class_id).get("resource_max", 100.0)) + float(stats.get("recurso_max_bonus", 0.0))
	if resource_mode == "heat":
		max_resource += float(stats.get("heat_cap", 0.0))
	if reset_to_full:
		hp = max_hp
	else:
		# P0.3 FIX: equipar/desequipar ou recalcular vitais NUNCA gera HP gratuito!
		hp = minf(hp, max_hp)
	if entity_state != null:
		entity_state.max_hp = max_hp
		entity_state.hp = hp
	_emit_vitals()


func _spawn_pet_if_needed() -> void:
	var cls := DataDB.get_class_data(GameState.selected_class_id)
	var sp := DataDB.get_spec(GameState.selected_spec_id)
	if bool(cls.get("has_pet", false)) or bool(sp.get("has_pet", false)):
		var pet := PET_SCENE.instantiate()
		pet.set("owner_player", self)
		get_parent().call_deferred("add_child", pet)
		pet.position = global_position + Vector3(2.2, 0.0, 1.5)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera_orbit"):
		if targeting.ground_reticle_active:
			targeting.cancel_ground_reticle()
		else:
			_orbiting = true
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_released("camera_orbit"):
		_orbiting = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if event is InputEventMouseMotion and _orbiting:
		var mm := event as InputEventMouseMotion
		_yaw -= mm.relative.x * 0.25
		_pitch = clampf(_pitch - mm.relative.y * 0.22, -72.0, -15.0)
		cam_pivot.rotation_degrees = Vector3(_pitch, _yaw, 0.0)

	if event is InputEventMouseButton and event.is_pressed():
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			spring_arm.spring_length = clampf(spring_arm.spring_length - 1.2, 7.0, 26.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			spring_arm.spring_length = clampf(spring_arm.spring_length + 1.2, 7.0, 26.0)

	if event.is_action_pressed("target_select"):
		if targeting.ground_reticle_active:
			if targeting.ground_reticle_valid:
				var sid := targeting.pending_skill_id
				var gpos := targeting.ground_reticle_pos
				targeting.cancel_ground_reticle()
				skill_exec.try_cast(sid, targeting.current_target, gpos)
			else:
				EventBus.status_message.emit("Fora de alcance!")
			return
		var picked := targeting.raycast_clickable(camera, get_viewport().get_mouse_position())
		if picked != null and picked.is_in_group(&"enemies"):
			targeting.set_target(picked)
			_auto_attack_enabled = true
		elif picked != null and (picked.is_in_group(&"pets") or picked.is_in_group(&"allies") or picked == self):
			targeting.set_target(picked)
			_auto_attack_enabled = false
		elif picked != null and picked.has_method("interact"):
			picked.interact(self)
		else:
			targeting.set_target(null)
			_auto_attack_enabled = false

	if event.is_action_pressed("cancel") and targeting.ground_reticle_active:
		targeting.cancel_ground_reticle()

	if event.is_action_pressed("tab_target"):
		targeting.cycle_tab_target(camera, global_position)
		_auto_attack_enabled = targeting.current_target != null

	if event.is_action_pressed("basic_attack"):
		_auto_attack_enabled = true
		_try_basic_attack()

	if event.is_action_pressed("skill_1") and skill_ids.size() >= 1:
		_trigger_skill(skill_ids[0])
	elif event.is_action_pressed("skill_2") and skill_ids.size() >= 2:
		_trigger_skill(skill_ids[1])
	elif event.is_action_pressed("skill_3") and skill_ids.size() >= 3:
		_trigger_skill(skill_ids[2])
	elif event.is_action_pressed("skill_4") and skill_ids.size() >= 4:
		_trigger_skill(skill_ids[3])
	elif event.is_action_pressed("skill_5") and not signature_skill_id.is_empty():
		_trigger_skill(signature_skill_id)


func _trigger_skill(skill_id: String) -> void:
	var skill := DataDB.get_skill(skill_id)
	if skill.is_empty():
		return
	var mode := str(skill.get("targeting", "self"))
	if mode == "ground_aoe" or mode == "ground_cone_or_line":
		targeting.start_ground_reticle(skill_id, float(skill.get("range", 18.0)), float(skill.get("radius", 4.0)))
	else:
		skill_exec.try_cast(skill_id, targeting.current_target)


func _physics_process(delta: float) -> void:
	var dt := minf(delta, 0.05)

	if _mitigation_timer > 0.0:
		_mitigation_timer -= dt
		if _mitigation_timer <= 0.0:
			active_mitigation = 0.0
			EventBus.on_mitigation_end.emit(self)

	_process_buffs(dt)

	# Rewind 4s circular history
	_rewind_timer += dt
	if _rewind_timer >= 0.25:
		_rewind_timer = 0.0
		_rewind_history.append({"pos": global_position, "hp": hp})
		if _rewind_history.size() > 16:
			_rewind_history.pop_front()

	# Camera-relative WASD movement
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var yaw_rad := deg_to_rad(_yaw)
	var forward := Vector3(-sin(yaw_rad), 0.0, -cos(yaw_rad))
	var right := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
	var move_vec := (right * input_dir.x - forward * input_dir.y)
	if move_vec.length() > 1.0:
		move_vec = move_vec.normalized()

	var stats := GameState.get_computed_player_stats()
	var speed := float(stats.get("velocidade", 6.8)) * (1.0 + buff_value("speed_pct"))
	if skill_exec.is_casting and move_vec.length_squared() > 0.01:
		if not bool(DataDB.get_skill(skill_exec.cast_skill_id).get("cast_while_moving", false)):
			skill_exec.cancel_cast()
	velocity.x = move_vec.x * speed
	velocity.z = move_vec.z * speed
	if not is_on_floor():
		velocity.y -= 24.0 * dt
	else:
		velocity.y = 0.0
	move_and_slide()

	if move_vec.length_squared() > 0.01:
		var target_angle := atan2(move_vec.x, move_vec.z)
		body_mesh.rotation.y = lerp_angle(body_mesh.rotation.y, target_angle, 12.0 * dt)

	skill_exec.tick(dt)

	if _auto_attack_timer > 0.0:
		_auto_attack_timer -= dt
	if _auto_attack_enabled and _auto_attack_timer <= 0.0 and targeting.current_target != null:
		_try_basic_attack()


func _try_basic_attack() -> void:
	var target := targeting.current_target
	if target == null or not is_instance_valid(target):
		return
	var tr := float(target.get("body_radius")) if target.get("body_radius") != null else 0.6
	if CombatMath.effective_xz_distance(global_position, target.global_position, body_radius, tr) <= attack_range:
		var basic := DataDB.get_skill(basic_attack_id)
		_auto_attack_timer = float(basic.get("cooldown", 0.9))
		skill_exec.try_cast(basic_attack_id, target)


## Usado também pelos botões da barra de habilidades. Índice 4 = assinatura.
func use_slot(index: int) -> void:
	if index < skill_ids.size():
		_trigger_skill(skill_ids[index])
	elif index == 4 and not signature_skill_id.is_empty():
		_trigger_skill(signature_skill_id)


func can_pay(cost: float) -> bool:
	if resource_mode == "heat":
		return cost <= 0.0 or _overheat_timer <= 0.0
	return resource >= cost


func pay(cost: float) -> void:
	if resource_mode != "heat":
		spend_resource(cost)
		return
	resource = minf(max_resource, resource + cost)
	if resource >= max_resource and cost > 0.0:
		_overheat_timer = 4.0
		EventBus.show_floating_text.emit(global_position + Vector3(0, 2.2, 0), "SOBREAQUECEU!", Color(1.0, 0.45, 0.1))
	_emit_vitals()


func add_buff(key: String, value: float, duration: float) -> void:
	_buffs[key] = {"value": value, "left": duration}
	GameState.combat_buffs[key] = value


func buff_value(key: String) -> float:
	return float(GameState.combat_buffs.get(key, 0.0))


func add_shield(amount: float, duration: float) -> void:
	shield = maxf(shield, amount)
	_shield_timer = duration
	EventBus.show_floating_text.emit(global_position + Vector3(0, 2.0, 0), "Escudo %d" % int(amount), Color(0.6, 0.85, 1.0))


func set_next_skill_bonus(bonus: float, duration: float) -> void:
	_next_skill_bonus = bonus
	_next_skill_timer = duration


func consume_next_skill_mult() -> float:
	var mult := 1.0 + _next_skill_bonus
	_next_skill_bonus = 0.0
	return mult


func dash_near(pt: Vector3) -> void:
	var dir := Vector3(pt.x - global_position.x, 0.0, pt.z - global_position.z)
	if dir.length() > 1.6:
		dash_to_point(global_position + dir.normalized() * (dir.length() - 1.4))


func _process_buffs(dt: float) -> void:
	for key in _buffs.keys():
		_buffs[key]["left"] -= dt
		if _buffs[key]["left"] <= 0.0:
			_buffs.erase(key)
			GameState.combat_buffs.erase(key)
	_next_skill_timer -= dt
	if _next_skill_timer <= 0.0:
		_next_skill_bonus = 0.0
	if _shield_timer > 0.0:
		_shield_timer -= dt
		if _shield_timer <= 0.0:
			shield = 0.0
	var stats := GameState.get_computed_player_stats()
	var regen := resource_regen + float(stats.get("recurso_regen_bonus", 0.0)) + buff_value("regen")
	if resource_mode == "heat":
		_overheat_timer = maxf(0.0, _overheat_timer - dt)
		var cooling := regen * (1.0 + float(stats.get("heat_cool_pct", 0.0)) / 100.0)
		var before := resource
		resource = maxf(0.0, resource - cooling * dt)
		if resource != before:
			_emit_vitals()
	else:
		gain_resource(regen * dt)
	_hot_tick += dt
	if _hot_tick >= 0.5:
		_hot_tick -= 0.5
		if buff_value("hot") > 0.0 and hp < max_hp:
			heal(buff_value("hot") * 0.5)
		if _stagger_pool > 0.0:
			var chunk := minf(_stagger_pool, maxf(2.0, _stagger_pool * 0.18))
			_stagger_pool -= chunk
			_lose_hp(chunk)


func _lose_hp(amount: float) -> void:
	if _dead:
		return
	hp = maxf(0.0, hp - amount)
	if entity_state != null:
		entity_state.hp = hp
	_emit_vitals()
	if hp <= 0.0:
		_dead = true
		skill_exec.cancel_cast() # P0.1 FIX: morte interrompe conjuracao e timers!
		EventBus.run_defeat.emit(GameState.current_wave)


func get_current_target() -> Node3D:
	return targeting.current_target


func get_resource() -> float:
	return resource


func spend_resource(amt: float) -> void:
	resource = maxf(0.0, resource - amt)
	_emit_vitals()


func gain_resource(amt: float) -> void:
	var prev := resource
	if resource_mode == "heat":
		amt = -absf(amt)
	resource = clampf(resource + amt, 0.0, max_resource)
	if absf(resource - prev) > 0.05:
		_emit_vitals()


func apply_active_mitigation(pct: float, dur: float) -> void:
	active_mitigation = maxf(active_mitigation, pct)
	_mitigation_timer = maxf(_mitigation_timer, dur)


func heal(amount: float) -> void:
	amount *= 1.0 + float(GameState.get_computed_player_stats().get("sustento_cura_pct", 0.0)) / 100.0
	hp = minf(max_hp, hp + amount)
	GameState.total_healing_done += amount
	EventBus.show_floating_text.emit(global_position + Vector3(0, 1.8, 0), "+%d" % int(round(amount)), Color(0.3, 1.0, 0.45))
	_emit_vitals()


func take_damage(amount: float, source: Node = null, _element: String = "FISICO", _is_crit: bool = false) -> void:
	if _dead:
		return
	var stats := GameState.get_computed_player_stats()
	var evasion := float(stats.get("evasao_pct", 0.0)) / 100.0 + buff_value("evasion")
	if randf() < minf(evasion, 0.75):
		EventBus.show_floating_text.emit(global_position + Vector3(0, 1.8, 0), "ESQUIVA", Color(0.8, 0.9, 1.0))
		return
	var def_red := CombatMath.compute_defense_mitigation(float(stats.get("defesa", 20.0)), maxi(1, GameState.current_wave))
	var item_red := float(stats.get("dano_recebido_red_pct", 0.0)) / 100.0
	if amount > max_hp * 0.15:
		item_red += float(stats.get("mitigacao_pico_pct", 0.0)) / 100.0
	var final_dmg := maxf(1.0, amount * (1.0 - def_red) * (1.0 - active_mitigation) * (1.0 - minf(item_red, 0.6)))
	var absorbed := minf(shield, final_dmg)
	shield -= absorbed
	final_dmg -= absorbed
	if buff_value("stagger") > 0.0:
		var delayed := final_dmg * minf(buff_value("stagger"), 0.8)
		_stagger_pool += delayed
		final_dmg -= delayed
	if buff_value("thorns") > 0.0 and not _in_thorns and source != null and source.is_in_group(&"enemies"):
		_in_thorns = true
		source.take_damage(amount * buff_value("thorns"), self, "FISICO", false)
		_in_thorns = false
	if final_dmg <= 0.0:
		return
	EventBus.show_floating_text.emit(global_position + Vector3(0, 1.8, 0), "-%d" % int(round(final_dmg)), Color(1.0, 0.3, 0.3))
	_lose_hp(final_dmg)


func trigger_rewind() -> void:
	if _rewind_history.is_empty():
		return
	_stagger_pool = 0.0
	var snap: Dictionary = _rewind_history[0]
	global_position = snap["pos"]
	hp = maxf(hp, float(snap["hp"]))
	EventBus.show_floating_text.emit(global_position + Vector3(0, 2.0, 0), "REWIND!", Color(0.55, 0.9, 1.0))
	_emit_vitals()


func dash_backward(dist: float) -> void:
	var back := -Vector3(sin(body_mesh.rotation.y), 0.0, cos(body_mesh.rotation.y))
	global_position += back * dist


func dash_to_point(pt: Vector3) -> void:
	var dir := Vector3(pt.x - global_position.x, 0.0, pt.z - global_position.z)
	if dir.length() > 0.5:
		global_position += dir.normalized() * minf(dir.length(), 14.0)


func _emit_vitals() -> void:
	EventBus.player_vitals_changed.emit(hp, max_hp, resource, max_resource, resource_name)
