class_name EnvironmentInteraction
extends RefCounted

## Interacoes ambientais reutilizaveis: agua/fogo/eletricidade/gelo/estruturas destrutiveis/luz.

const SURFACE_SCRIPT := preload("res://scripts/combat/surface_node.gd")


## Cria uma bacia de agua funcional na arena (permite testar combo Agua+Raio / Agua+Fogo).
static func spawn_water_basin(parent: Node, pos: Vector3, radius: float = 5.5) -> SurfaceNode:
	var surf := Area3D.new()
	surf.set_script(SURFACE_SCRIPT)
	surf.configure({
		"surface_id": "arena_water_basin",
		"element": "AGUA",
		"duration": 9999.0,
		"tick_rate": 0.5,
		"tick_damage": 0.0,
		"slow_pct": 0.15,
		"color": [0.14, 0.56, 0.92, 0.36]
	}, null, radius, "neutral")
	parent.add_child(surf)
	surf.global_position = Vector3(pos.x, 0.02, pos.z)
	return surf


## Resolve interacao direta entre elemento e estado de superficie (usavel sem cena 3D em testes).
static func resolve_element_pair(existing_element: String, incoming_element: String) -> Dictionary:
	var ex := existing_element.to_upper()
	var inc := incoming_element.to_upper()
	if ex == "AGUA" and inc == "RAIO":
		return {"reaction": "ELETRIFICADA", "converts_to": "RAIO", "interrupts": true, "stun_sec": 0.4, "bonus_dmg": 32.0}
	if ex == "AGUA" and inc == "FOGO":
		return {"reaction": "VAPOR", "consumes": true, "blind_pct": 25.0, "slow_pct": 25.0, "bonus_dmg": 26.0}
	if ex == "AGUA" and inc == "GELO":
		return {"reaction": "PISO_CONGELADO", "converts_to": "GELO", "slow_pct": 45.0, "stun_sec": 1.2}
	if ex == "GELO" and inc == "FOGO":
		return {"reaction": "CHOQUE_TERMICO", "converts_to": "AGUA", "mult": 1.5, "bonus_dmg": 35.0}
	if (ex == "VENENO" or ex == "OLEO") and inc == "FOGO":
		return {"reaction": "COMBUSTAO", "consumes": true, "bonus_dmg": 48.0}
	return {"reaction": "NONE"}


## Cria um barril/caixote destrutivel simples (StaticBody3D na Layer 4 Enemies + Layer 1 WorldStatic).
static func spawn_destructible_crate(parent: Node, pos: Vector3, max_hp: float = 60.0) -> StaticBody3D:
	var crate := StaticBody3D.new()
	crate.name = "DestructibleCrate"
	crate.collision_layer = (1 << 0) | (1 << 3) # WorldStatic | Enemies (targetavel!)
	crate.collision_mask = 0
	var script := GDScript.new()
	script.source_code = """extends StaticBody3D
var mob_name: String = 'Caixa de Suprimentos'
var body_radius: float = 0.9
var max_hp: float = %.1f
var hp: float = %.1f
var defesa: float = 5.0
var _broken: bool = false
func _ready() -> void:
	add_to_group(&'enemies')
	add_to_group(&'destructibles')
func is_alive() -> bool:
	return not _broken and hp > 0.0
func is_casting() -> bool:
	return false
func take_damage(amount: float, _src: Node = null, _el: String = 'FISICO', _crit: bool = false) -> void:
	if _broken:
		return
	hp = maxf(0.0, hp - amount)
	EventBus.show_floating_text.emit(global_position + Vector3(0, 1.4, 0), '-%%d' %% int(round(amount)), Color(0.95, 0.78, 0.4))
	if hp <= 0.0:
		_broken = true
		GameState.add_gold(25)
		EventBus.status_message.emit('Caixa destruída! +25 Ouro.')
		queue_free()
func apply_slow(_p: float, _d: float) -> void: pass
func apply_stun(_d: float) -> void: pass
func interrupt_cast() -> void: pass
""" % [max_hp, max_hp]
	script.reload()
	crate.set_script(script)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, 1.3, 1.5)
	col.shape = box
	col.position.y = 0.65
	crate.add_child(col)

	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.5, 1.3, 1.5)
	mesh.mesh = bm
	mesh.position.y = 0.65
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.36, 0.18)
	mat.roughness = 0.85
	mesh.material_override = mat
	crate.add_child(mesh)

	parent.add_child(crate)
	crate.global_position = pos
	return crate
