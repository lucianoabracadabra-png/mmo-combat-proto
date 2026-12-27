class_name Projectile
extends Node3D

## Projétil visual e teleguiado: aplica o impacto só quando chega ao alvo.

var _target: Node3D = null
var _speed: float = 28.0
var _on_hit: Callable
var _life: float = 3.0


static func launch(parent: Node, from: Vector3, target: Node3D, speed: float, color: Color, on_hit: Callable) -> void:
	var p := Projectile.new()
	p._target = target
	p._speed = speed
	p._on_hit = on_hit
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.22
	sphere.height = 0.44
	mesh.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mesh.material_override = mat
	p.add_child(mesh)
	parent.add_child(p)
	p.global_position = from


func _physics_process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0 or not is_instance_valid(_target):
		queue_free()
		return
	var goal := _target.global_position + Vector3(0, 0.9, 0)
	var step := _speed * minf(delta, 0.05)
	if global_position.distance_to(goal) <= step + 0.4:
		if _on_hit.is_valid():
			_on_hit.call()
		queue_free()
		return
	global_position += (goal - global_position).normalized() * step
