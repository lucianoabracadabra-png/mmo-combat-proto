class_name Vfx
extends RefCounted

## Efeitos curtos e telegrafias no chão (malhas unshaded, compatíveis com GL Compatibility).

const ELEMENT_COLORS := {
	"FISICO": Color(0.95, 0.92, 0.85), "ARCANO": Color(0.72, 0.45, 1.0),
	"AGUA": Color(0.2, 0.6, 1.0), "RAIO": Color(1.0, 0.95, 0.4),
	"FOGO": Color(1.0, 0.48, 0.12), "GELO": Color(0.7, 0.95, 1.0),
	"VENENO": Color(0.4, 0.9, 0.22), "SOMBRA": Color(0.45, 0.22, 0.65),
	"LUZ": Color(1.0, 0.9, 0.55),
}


static func color_of(element: String) -> Color:
	return ELEMENT_COLORS.get(element, Color.WHITE)


static func _flat(color: Color, alpha: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	return mat


static func disc(radius: float, color: Color, alpha: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.02
	mesh.radial_segments = 32
	mi.mesh = mesh
	mi.material_override = _flat(color, alpha)
	return mi


## Anel de impacto que expande e some, com um clarão de luz.
static func burst(parent: Node, pos: Vector3, radius: float, color: Color) -> void:
	var mi := disc(radius, color, 0.55)
	parent.add_child(mi)
	mi.global_position = Vector3(pos.x, 0.08, pos.z)
	mi.scale = Vector3(0.3, 1.0, 0.3)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 2.5
	light.omni_range = radius * 1.6
	light.position.y = 1.5
	mi.add_child(light)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE, 0.18)
	tw.parallel().tween_property(mi.material_override, "albedo_color:a", 0.0, 0.32)
	tw.parallel().tween_property(light, "light_energy", 0.0, 0.32)
	tw.tween_callback(mi.queue_free)


## Área de perigo que preenche de dentro para fora durante o preparo.
static func telegraph(radius: float, duration: float) -> Node3D:
	var root := Node3D.new()
	root.add_child(disc(radius, Color(0.95, 0.15, 0.1), 0.18))
	var fill := disc(radius, Color(1.0, 0.35, 0.1), 0.4)
	fill.position.y = 0.02
	fill.scale = Vector3(0.05, 1.0, 0.05)
	root.add_child(fill)
	fill.ready.connect(func() -> void:
		fill.create_tween().tween_property(fill, "scale", Vector3.ONE, maxf(duration, 0.05))
	)
	return root
