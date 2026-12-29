class_name Projectile
extends Node3D

## Sistema de projeteis com contratos reutilizaveis e colisao continua (swept raycast) contra paredes.
## Mantem Projectile.launch(...) compativel com SkillEffects existente.

enum Mode {
	INSTANT,
	TARGETED,
	HOMING,
	STRAIGHT,
	BALLISTIC,
	FIRST_CONTACT,
	PIERCING,
	RICOCHET,
	EXPLOSIVE,
	CHAIN,
	PERSISTENT,
	ORBITAL,
	BEAM,
	GROUND_AREA,
	CONE,
	WAVE,
	CHANNEL
}

const LAYER_WORLD_STATIC: int = 1 # Layer 1: WorldStatic

var mode: Mode = Mode.HOMING
var _target: Node3D = null
var _direction: Vector3 = Vector3.FORWARD
var _velocity: Vector3 = Vector3.ZERO
var _speed: float = 28.0
var _gravity: float = 0.0
var _radius: float = 0.45
var _life: float = 3.0
var _on_hit: Callable
var _on_entity_hit: Callable

var collides_world: bool = true
var pierce_allies: bool = true
var pierce_enemies: bool = false
var max_pierces: int = 0
var can_hit_same_target: bool = false
var hit_interval: float = 0.5
var _hit_count: int = 0
var _resolved: bool = false
var _hit_timestamps: Dictionary = {} # instance_id -> last_hit_time_sec
var _source_node: Node3D = null
var _enemy_group: StringName = &"enemies"
var _blocked_by_wall: bool = false


## Assinatura retrocompativel com SkillEffects.
static func launch(parent: Node, from: Vector3, target: Node3D, speed: float, color: Color, on_hit: Callable) -> Projectile:
	var p := Projectile.new()
	p.mode = Mode.HOMING
	p._target = target
	p._speed = speed
	p._on_hit = on_hit
	p.collides_world = true
	p._build_visual(color)
	parent.add_child(p)
	p.global_position = from
	return p


## Factory parametrizada completa para todas as categorias fundamentais.
static func launch_advanced(parent: Node, cfg: Dictionary) -> Projectile:
	var p := Projectile.new()
	p.mode = cfg.get("mode", Mode.STRAIGHT)
	p._target = cfg.get("target", null)
	p._source_node = cfg.get("source", null)
	p._speed = float(cfg.get("speed", 26.0))
	p._gravity = float(cfg.get("gravity", 0.0))
	p._radius = float(cfg.get("radius", 0.5))
	p._life = float(cfg.get("life", 3.5))
	p.collides_world = bool(cfg.get("collides_world", true))
	p.pierce_allies = bool(cfg.get("pierce_allies", true))
	p.pierce_enemies = bool(cfg.get("pierce_enemies", p.mode == Mode.PIERCING))
	p.max_pierces = int(cfg.get("max_pierces", 0))
	p.can_hit_same_target = bool(cfg.get("can_hit_same_target", false))
	p.hit_interval = float(cfg.get("hit_interval", 0.5))
	p._enemy_group = cfg.get("target_group", &"enemies")
	var dir_val: Vector3 = cfg.get("direction", Vector3.FORWARD)
	p._direction = dir_val.normalized() if dir_val.length_squared() > 0.0001 else Vector3.FORWARD
	p._velocity = p._direction * p._speed
	p._on_hit = cfg.get("on_hit", Callable())
	p._on_entity_hit = cfg.get("on_entity_hit", Callable())
	p._build_visual(cfg.get("color", Color(0.6, 0.9, 1.0)))
	parent.add_child(p)
	p.global_position = cfg.get("from", Vector3.ZERO)
	return p


func _build_visual(color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.22
	sphere.height = 0.44
	mesh.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mesh.material_override = mat
	add_child(mesh)


func was_blocked_by_wall() -> bool:
	return _blocked_by_wall


func get_hit_count() -> int:
	return _hit_count


func _physics_process(delta: float) -> void:
	if _resolved:
		return
	var dt := minf(delta, 0.05)
	_life -= dt
	if _life <= 0.0:
		_finish()
		return

	var prev_pos := global_position
	var next_pos := prev_pos

	if mode == Mode.HOMING:
		if not is_instance_valid(_target) or (_target.has_method("is_alive") and not _target.is_alive()):
			_finish()
			return
		var goal := _target.global_position + Vector3(0, 0.9, 0)
		var to_goal := goal - prev_pos
		var step := _speed * dt
		if to_goal.length() <= step + 0.45:
			next_pos = goal
		else:
			next_pos = prev_pos + to_goal.normalized() * step
	elif mode == Mode.BALLISTIC:
		_velocity.y -= _gravity * dt
		next_pos = prev_pos + _velocity * dt
	else:
		next_pos = prev_pos + _direction * (_speed * dt)

	# 1. Colisao continua (raycast) contra WorldStatic (paredes/pilares) - evita tunneling!
	if collides_world and is_inside_tree() and get_world_3d() != null:
		var query := PhysicsRayQueryParameters3D.create(prev_pos, next_pos, LAYER_WORLD_STATIC)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			global_position = hit["position"]
			_blocked_by_wall = true
			_finish()
			return

	global_position = next_pos

	# 2. Resolucao de contato
	if mode == Mode.HOMING and is_instance_valid(_target):
		var goal := _target.global_position + Vector3(0, 0.9, 0)
		if global_position.distance_to(goal) <= 0.55:
			_register_hit(_target)
			if _on_hit.is_valid():
				_on_hit.call()
			_finish()
			return
	else:
		_check_segment_entity_hits(prev_pos, next_pos)


func _check_segment_entity_hits(a: Vector3, b: Vector3) -> void:
	if not is_inside_tree():
		return
	var now_s := Time.get_ticks_msec() / 1000.0
	var candidates := get_tree().get_nodes_in_group(_enemy_group)
	for node in candidates:
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		if node == _source_node:
			continue
		if node.has_method("is_alive") and not node.is_alive():
			continue
		var nid := node.get_instance_id()
		if _hit_timestamps.has(nid):
			if not can_hit_same_target:
				continue
			if (now_s - float(_hit_timestamps[nid])) < hit_interval:
				continue
		var center := (node as Node3D).global_position + Vector3(0, 0.9, 0)
		var closest := Geometry3D.get_closest_point_to_segment(center, a, b)
		var ent_r := float(node.get("body_radius")) if node.get("body_radius") != null else 0.65
		if closest.distance_to(center) <= ent_r + _radius:
			_hit_timestamps[nid] = now_s
			_register_hit(node as Node3D)
			if _resolved:
				return


func _register_hit(node: Node3D) -> void:
	_hit_count += 1
	if _on_entity_hit.is_valid():
		_on_entity_hit.call(node)
	if mode != Mode.PIERCING and not pierce_enemies:
		if _on_hit.is_valid():
			_on_hit.call()
		_finish()
	elif max_pierces > 0 and _hit_count >= max_pierces:
		_finish()


func _finish() -> void:
	if _resolved:
		return
	_resolved = true
	queue_free()
