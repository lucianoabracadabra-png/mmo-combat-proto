class_name SurfaceNode
extends Area3D

## Elemental ground surface (Area3D) with Unshaded mesh, tick damage/slow, and reaction ICD.

var surface_id: String = "poca_arcana"
var element: String = "AGUA"
var owner_team: String = "player"
var owner_node: Node3D = null
var radius: float = 4.5
var duration: float = 7.0
var tick_rate: float = 0.5
var tick_damage: float = 8.0
var slow_pct: float = 0.25
var owner_bonus_resource_per_sec: float = 0.0
var surface_color: Color = Color(0.18, 0.62, 0.96, 0.42)

var _elapsed: float = 0.0
var _tick_timer: float = 0.0
var _reaction_icd_map: Dictionary = {} # instance_id -> last_reaction_time
var _mesh_inst: MeshInstance3D = null


func configure(cfg: Dictionary, p_owner: Node3D, p_radius: float, p_team: String = "player") -> void:
	surface_id = str(cfg.get("surface_id", "surface"))
	element = str(cfg.get("element", "AGUA"))
	owner_node = p_owner
	owner_team = p_team
	radius = p_radius
	duration = float(cfg.get("duration", 6.0))
	tick_rate = maxf(0.1, float(cfg.get("tick_rate", 0.5)))
	tick_damage = float(cfg.get("tick_damage", 8.0))
	slow_pct = float(cfg.get("slow_pct", 0.2))
	owner_bonus_resource_per_sec = float(cfg.get("owner_bonus_resource_per_sec", 0.0))
	var col_arr: Array = cfg.get("color", [0.2, 0.65, 0.95, 0.42])
	if col_arr.size() >= 4:
		surface_color = Color(float(col_arr[0]), float(col_arr[1]), float(col_arr[2]), float(col_arr[3]))


func _ready() -> void:
	add_to_group(&"surfaces")
	collision_layer = 1 << 6 # Layer 7: Surfaces
	collision_mask = (1 << 1) | (1 << 2) | (1 << 3) # Player | Pets | Enemies
	monitoring = true
	monitorable = true
	_build_shape_and_visual()


func _build_shape_and_visual() -> void:
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = 1.2
	col.shape = cyl
	add_child(col)

	_mesh_inst = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.04
	disc.radial_segments = 28
	_mesh_inst.mesh = disc
	_mesh_inst.position.y = 0.03

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = surface_color
	mat.render_priority = 2
	_mesh_inst.material_override = mat
	add_child(_mesh_inst)


func _physics_process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_elapsed += dt
	_tick_timer += dt

	# Sifão de Fluxo: owner standing inside their own arcane/water pool
	if owner_bonus_resource_per_sec > 0.0 and owner_node != null and is_instance_valid(owner_node):
		if CombatMath.effective_xz_distance(global_position, owner_node.global_position, 0.0, 0.0) <= radius:
			if owner_node.has_method("gain_resource"):
				owner_node.gain_resource(owner_bonus_resource_per_sec * dt)

	if _tick_timer >= tick_rate:
		_tick_timer -= tick_rate
		_apply_tick()

	if _elapsed >= duration:
		queue_free()


func _apply_tick() -> void:
	var source: Node = owner_node if is_instance_valid(owner_node) else null
	for body in get_overlapping_bodies():
		if owner_team == "player" and body.is_in_group(&"enemies"):
			if body.has_method("take_damage") and tick_damage > 0.0:
				body.take_damage(tick_damage, source, element, false)
			if body.has_method("apply_slow") and slow_pct > 0.0:
				body.apply_slow(slow_pct, tick_rate + 0.15)
		elif owner_team == "enemy" and (body.is_in_group(&"player") or body.is_in_group(&"pets")):
			if body.has_method("take_damage") and tick_damage > 0.0:
				body.take_damage(tick_damage, source, element, false)


func can_react_with(entity_id: int) -> bool:
	var icd := DataDB.get_reaction_icd()
	var now := Time.get_ticks_msec() / 1000.0
	var last := float(_reaction_icd_map.get(entity_id, -99.0))
	if now - last < icd:
		return false
	_reaction_icd_map[entity_id] = now
	return true


func convert_element(new_element: String, new_color: Color, new_duration: float, new_slow: float = -1.0) -> void:
	element = new_element
	surface_color = new_color
	duration = new_duration
	_elapsed = 0.0
	if new_slow >= 0.0:
		slow_pct = new_slow
	if _mesh_inst != null and _mesh_inst.material_override is StandardMaterial3D:
		(_mesh_inst.material_override as StandardMaterial3D).albedo_color = new_color
