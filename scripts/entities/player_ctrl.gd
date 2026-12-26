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

@onready var cam_pivot: Node3D = $CamPivot
@onready var spring_arm: SpringArm3D = $CamPivot/SpringArm3D
@onready var camera: Camera3D = $CamPivot/SpringArm3D/Camera3D
@onready var body_mesh: MeshInstance3D = $BodyMesh
@onready var targeting: TargetingSys = $TargetingSys
@onready var skill_exec: SkillExecutor = $SkillExecutor


func _ready() -> void:
	add_to_group(&"player")
	skill_exec.setup(self)
	_load_build_from_state()
	_spawn_pet_if_needed()


func _load_build_from_state() -> void:
	var cls := DataDB.get_class_data(GameState.selected_class_id)
	var sp := DataDB.get_spec(GameState.selected_spec_id)
	resource_name = str(cls.get("resource_name", "Recurso"))
	max_resource = float(cls.get("resource_max", 100.0))
	resource = max_resource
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
	if reset_to_full:
		hp = max_hp
	else:
		hp = minf(hp, max_hp)
	_emit_vitals()


func _spawn_pet_if_needed() -> void:
	if GameState.selected_class_id == "invocador" or GameState.selected_spec_id == "fera_alfa":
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

	# Resource passive regen
	gain_resource(resource_regen * dt)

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
	var speed := float(stats.get("velocidade", 6.8))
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


func get_current_target() -> Node3D:
	return targeting.current_target


func get_resource() -> float:
	return resource


func spend_resource(amt: float) -> void:
	resource = maxf(0.0, resource - amt)
	_emit_vitals()


func gain_resource(amt: float) -> void:
	var prev := resource
	resource = minf(max_resource, resource + amt)
	if absf(resource - prev) > 0.05:
		_emit_vitals()


func apply_active_mitigation(pct: float, dur: float) -> void:
	active_mitigation = maxf(active_mitigation, pct)
	_mitigation_timer = maxf(_mitigation_timer, dur)


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)
	GameState.total_healing_done += amount
	EventBus.show_floating_text.emit(global_position + Vector3(0, 1.8, 0), "+%d" % int(round(amount)), Color(0.3, 1.0, 0.45))
	_emit_vitals()


func take_damage(amount: float, _source: Node = null, _element: String = "FISICO", _is_crit: bool = false) -> void:
	var stats := GameState.get_computed_player_stats()
	var def_red := CombatMath.compute_defense_mitigation(float(stats.get("defesa", 20.0)), maxi(1, GameState.current_wave))
	var final_dmg := maxf(1.0, amount * (1.0 - def_red) * (1.0 - active_mitigation))
	hp = maxf(0.0, hp - final_dmg)
	EventBus.show_floating_text.emit(global_position + Vector3(0, 1.8, 0), "-%d" % int(round(final_dmg)), Color(1.0, 0.3, 0.3))
	_emit_vitals()
	if hp <= 0.0:
		EventBus.run_defeat.emit(GameState.current_wave)


func trigger_rewind() -> void:
	if _rewind_history.is_empty():
		return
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
