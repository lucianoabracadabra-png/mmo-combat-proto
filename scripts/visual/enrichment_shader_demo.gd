extends Node3D

## Demonstracao visual dos niveis de enriquecimento (+0, +2, +4, +6, +8, +9, +10)
## e separacao entre Material, Pelicula de Enriquecimento e Encantamento Eletrico (+9).

const OVERLAY_SHADER := preload("res://shaders/enrichment_overlay.gdshader")
const LEVELS := [0, 2, 4, 6, 8, 9, 10]

enum CosmeticQuality { HIGH, MEDIUM, LOW, RAID_MINIMAL }

@export var cosmetic_quality: CosmeticQuality = CosmeticQuality.HIGH

var _materials: Array[ShaderMaterial] = []
var _particles: Array[CPUParticles3D] = []
var _arc_meshes: Array[MeshInstance3D] = []
var _swords: Array[Node3D] = []


func _ready() -> void:
	_build_showcase()
	set_cosmetic_quality(cosmetic_quality)
	get_viewport().size_changed.connect(_frame_swords)
	_frame_swords()


func _frame_swords() -> void:
	var camera := get_node_or_null("Camera3D") as Camera3D
	if not is_inside_tree() or camera == null or get_viewport() == null:
		return
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / maxf(1.0, size.y)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(4.6, 18.8 / maxf(0.1, aspect))
	camera.look_at(Vector3(0, 1.45, 0))


func _build_showcase() -> void:
	var spacing := 2.2
	var start_x := -spacing * float(LEVELS.size()) * 0.5
	for i in range(LEVELS.size() + 1):
		var is_electric_demo := (i == LEVELS.size())
		var lvl: int = 9 if is_electric_demo else LEVELS[i]
		var sword_root := _make_sword(lvl, is_electric_demo)
		sword_root.position = Vector3(start_x + i * spacing, 1.2, 0.0)
		add_child(sword_root)
		_swords.append(sword_root)

		var lbl := Label3D.new()
		lbl.text = "Elétrica +9" if is_electric_demo else ("+%d" % lvl)
		lbl.position = Vector3(start_x + i * spacing, 0.16, 0.0)
		lbl.pixel_size = 0.009
		lbl.outline_size = 8
		lbl.no_depth_test = true
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(lbl)


func _make_sword(lvl: int, enchanted_electric: bool) -> Node3D:
	var root := Node3D.new()

	# Cabo e guarda (preservam silhueta legivel da espada!)
	var hilt := MeshInstance3D.new()
	var hilt_mesh := BoxMesh.new()
	hilt_mesh.size = Vector3(0.12, 0.55, 0.12)
	hilt.mesh = hilt_mesh
	hilt.position.y = -0.65
	var hilt_mat := StandardMaterial3D.new()
	hilt_mat.albedo_color = Color(0.28, 0.18, 0.10)
	hilt_mat.roughness = 0.85
	hilt.material_override = hilt_mat
	root.add_child(hilt)

	var guard := MeshInstance3D.new()
	var guard_mesh := BoxMesh.new()
	guard_mesh.size = Vector3(0.62, 0.10, 0.16)
	guard.mesh = guard_mesh
	guard.position.y = -0.36
	var guard_mat := StandardMaterial3D.new()
	guard_mat.albedo_color = Color(0.75, 0.60, 0.25)
	guard_mat.metallic = 0.85
	guard_mat.roughness = 0.35
	guard.material_override = guard_mat
	root.add_child(guard)

	# Lamina com shader de enriquecimento
	var blade := MeshInstance3D.new()
	var blade_mesh := BoxMesh.new()
	blade_mesh.size = Vector3(0.16, 1.85, 0.05)
	blade.mesh = blade_mesh
	blade.position.y = 0.60
	var s_mat := ShaderMaterial.new()
	s_mat.shader = OVERLAY_SHADER
	s_mat.set_shader_parameter("refine_level", lvl)
	s_mat.set_shader_parameter("base_color", Color(0.66, 0.70, 0.76))
	s_mat.set_shader_parameter("sheen_color", _color_for_level(lvl))
	s_mat.set_shader_parameter("cosmetic_scale", _quality_scale())
	blade.material_override = s_mat
	root.add_child(blade)
	_materials.append(s_mat)

	# Particulas leves para +5..+10 (GL Compatibility usa CPUParticles3D!)
	if lvl >= 5:
		var pt := CPUParticles3D.new()
		pt.amount = 6 + (lvl - 5) * 4
		pt.lifetime = 0.9
		pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		pt.emission_box_extents = Vector3(0.14, 0.9, 0.08)
		pt.direction = Vector3(0, 1, 0)
		pt.initial_velocity_min = 0.4
		pt.initial_velocity_max = 1.2
		pt.position.y = 0.6
		var p_mesh := SphereMesh.new()
		p_mesh.radius = 0.03
		p_mesh.height = 0.06
		pt.mesh = p_mesh
		var p_mat := StandardMaterial3D.new()
		p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		p_mat.albedo_color = _color_for_level(lvl)
		p_mesh.material = p_mat
		root.add_child(pt)
		_particles.append(pt)

	# Encantamento elemental SEPARADO da pelicula de enriquecimento (ex: Eletrica +9)
	if enchanted_electric:
		var arc := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.32
		torus.outer_radius = 0.36
		arc.mesh = torus
		arc.position.y = 0.65
		arc.rotation_degrees = Vector3(70, 25, 0)
		var arc_mat := StandardMaterial3D.new()
		arc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		arc_mat.albedo_color = Color(0.35, 0.92, 1.0)
		arc.material_override = arc_mat
		root.add_child(arc)
		_arc_meshes.append(arc)

	return root


func _color_for_level(lvl: int) -> Color:
	if lvl <= 2:
		return Color(0.85, 0.85, 0.88)
	elif lvl <= 4:
		return Color(0.85, 0.92, 1.0)
	elif lvl <= 6:
		return Color(1.0, 0.88, 0.42)
	elif lvl <= 8:
		return Color(1.0, 0.52, 0.18)
	elif lvl == 9:
		return Color(1.0, 0.25, 0.35)
	return Color(0.28, 0.95, 1.0)


func _quality_scale() -> float:
	match cosmetic_quality:
		CosmeticQuality.HIGH: return 1.0
		CosmeticQuality.MEDIUM: return 0.70
		CosmeticQuality.LOW: return 0.35
		CosmeticQuality.RAID_MINIMAL: return 0.15
	return 1.0


func set_cosmetic_quality(q: CosmeticQuality) -> void:
	cosmetic_quality = q
	var sc := _quality_scale()
	for m in _materials:
		m.set_shader_parameter("cosmetic_scale", sc)
	for pt in _particles:
		pt.emitting = (q != CosmeticQuality.RAID_MINIMAL)


func _process(delta: float) -> void:
	for s in _swords:
		s.rotation.y += delta * 0.65
	for a in _arc_meshes:
		a.rotation.z += delta * 4.2
