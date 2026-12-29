class_name TargetingSys
extends Node3D

## Separate raycast targeting (Enemies|Interactables vs GroundRaycast) + ground reticle + Tab cycling.

const MASK_CLICKABLE := (1 << 1) | (1 << 2) | (1 << 3) | (1 << 4) # Player | Pets/Allies | Enemies | Interactables
const MASK_GROUND := (1 << 5)                                      # Layer 6 (GroundRaycast)

var current_target: Node3D = null
var ground_reticle_active: bool = false
var ground_reticle_range: float = 18.0
var ground_reticle_radius: float = 4.5
var ground_reticle_pos: Vector3 = Vector3.ZERO
var ground_reticle_valid: bool = false
var pending_skill_id: String = ""

var _reticle_mesh: MeshInstance3D = null
var _reticle_mat: StandardMaterial3D = null
var _target_ring: MeshInstance3D = null


func _ready() -> void:
	_build_reticle_and_ring()


func _build_reticle_and_ring() -> void:
	_reticle_mesh = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.03
	disc.radial_segments = 28
	_reticle_mesh.mesh = disc
	_reticle_mat = StandardMaterial3D.new()
	_reticle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_reticle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_reticle_mat.albedo_color = Color(0.2, 0.95, 0.45, 0.45)
	_reticle_mat.render_priority = 3
	_reticle_mesh.material_override = _reticle_mat
	_reticle_mesh.visible = false
	add_child(_reticle_mesh)

	_target_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.05
	torus.rings = 24
	torus.ring_segments = 8
	_target_ring.mesh = torus
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(0.95, 0.25, 0.25, 0.9)
	_target_ring.material_override = ring_mat
	_target_ring.visible = false
	add_child(_target_ring)


func _process(_delta: float) -> void:
	if current_target != null and not is_instance_valid(current_target):
		set_target(null)
	elif current_target != null and current_target.has_method("is_alive") and not current_target.is_alive():
		set_target(null)

	if current_target != null and is_instance_valid(current_target):
		_target_ring.visible = true
		_target_ring.global_position = Vector3(current_target.global_position.x, 0.06, current_target.global_position.z)
		var r := float(current_target.get("body_radius")) if current_target.get("body_radius") != null else 0.7
		_target_ring.scale = Vector3(r + 0.25, 1.0, r + 0.25)
		var ring_mat := _target_ring.material_override as StandardMaterial3D
		if ring_mat != null:
			if current_target.is_in_group(&"enemies"):
				ring_mat.albedo_color = Color(0.95, 0.25, 0.25, 0.9)
			elif current_target.is_in_group(&"pets") or current_target.is_in_group(&"player") or current_target.is_in_group(&"allies"):
				ring_mat.albedo_color = Color(0.25, 0.95, 0.45, 0.9)
			else:
				ring_mat.albedo_color = Color(0.95, 0.80, 0.22, 0.9)
	else:
		_target_ring.visible = false

	if ground_reticle_active:
		_update_ground_reticle()


func set_target(node: Node3D) -> void:
	if current_target == node:
		return
	current_target = node
	EventBus.target_changed.emit(current_target)


func raycast_clickable(camera: Camera3D, screen_pos: Vector2) -> Node3D:
	if camera == null:
		return null
	var origin := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 140.0, MASK_CLICKABLE)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	return hit.get("collider") as Node3D


func raycast_ground(camera: Camera3D, screen_pos: Vector2) -> Variant:
	if camera == null:
		return null
	var origin := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 140.0, MASK_GROUND)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	return hit.get("position")


func start_ground_reticle(skill_id: String, max_range: float, radius: float) -> void:
	pending_skill_id = skill_id
	ground_reticle_range = max_range
	ground_reticle_radius = radius
	ground_reticle_active = true
	_reticle_mesh.visible = true
	_reticle_mesh.scale = Vector3(radius, 1.0, radius)
	_update_ground_reticle()


func cancel_ground_reticle() -> void:
	ground_reticle_active = false
	pending_skill_id = ""
	_reticle_mesh.visible = false


func _update_ground_reticle() -> void:
	var cam := get_viewport().get_camera_3d()
	var pos_var: Variant = raycast_ground(cam, get_viewport().get_mouse_position())
	if pos_var == null:
		ground_reticle_valid = false
		return
	var pos: Vector3 = pos_var
	ground_reticle_pos = Vector3(pos.x, 0.05, pos.z)
	_reticle_mesh.global_position = ground_reticle_pos
	var owner_pos := (get_parent() as Node3D).global_position if get_parent() is Node3D else Vector3.ZERO
	var dist := CombatMath.effective_xz_distance(owner_pos, ground_reticle_pos, 0.5, 0.0)
	ground_reticle_valid = dist <= ground_reticle_range
	_reticle_mat.albedo_color = Color(0.2, 0.95, 0.45, 0.45) if ground_reticle_valid else Color(0.95, 0.2, 0.2, 0.48)


func cycle_tab_target(camera: Camera3D, player_pos: Vector3) -> void:
	var candidates: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group(&"enemies"):
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		var enemy := node as Node3D
		if enemy.has_method("is_alive") and not enemy.is_alive():
			continue
		if camera != null and not camera.is_position_in_frustum(enemy.global_position):
			continue
		candidates.append(enemy)

	if candidates.is_empty():
		set_target(null)
		return

	candidates.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return CombatMath.effective_xz_distance(player_pos, a.global_position) < CombatMath.effective_xz_distance(player_pos, b.global_position)
	)
	if current_target == null or not candidates.has(current_target):
		set_target(candidates[0])
	else:
		var idx := candidates.find(current_target)
		set_target(candidates[(idx + 1) % candidates.size()])
