class_name WaveManager
extends Node

## Manages Wave 0..10 + Endless, 2.0s portal telegraph, wave rewards, and cleanup.

const ENEMY_SCENE := preload("res://scenes/entities/enemy_base.tscn")
const CHEST_SCRIPT := preload("res://scripts/entities/loot_chest.gd")

@export var portal_positions: Array[Vector3] = [
	Vector3(0, 0, -36),
	Vector3(0, 0, 36),
	Vector3(36, 0, 0),
	Vector3(-36, 0, 0)
]
@export var chest_spawn_pos: Vector3 = Vector3(-24, 0.5, 24)

var _pending_spawns: Array[String] = []
var _telegraph_timer: float = 0.0
var _spawning_active: bool = false
var _alive_count: int = 0
var _entities_root: Node3D = null


func setup(entities_root: Node3D) -> void:
	_entities_root = entities_root
	EventBus.entity_died.connect(_on_entity_died)


func start_next_wave() -> void:
	if GameState.in_combat:
		return
	GameState.current_wave += 1
	GameState.in_combat = true
	var cfg := DataDB.get_wave_config(GameState.current_wave)
	_pending_spawns.clear()
	for entry in cfg.get("spawns", []):
		var m_id := str(entry.get("id", "enxame"))
		var cnt := int(entry.get("count", 1))
		for _i in range(cnt):
			_pending_spawns.append(m_id)

	if GameState.current_wave > 10:
		_pending_spawns = _compose_endless(GameState.current_wave)
	_alive_count = _pending_spawns.size()
	_telegraph_timer = 2.0
	_spawning_active = true
	EventBus.wave_started.emit(GameState.current_wave)
	EventBus.status_message.emit("Onda %d iniciando em 2.0s!" % GameState.current_wave)


## Depois da onda 10, sorteia inimigos dentro de um orçamento de ameaça crescente.
func _compose_endless(wave: int) -> Array[String]:
	var costs := {"enxame": 1, "batedor_toxico": 2, "conjurador": 3, "brutamontes": 3, "totemista": 3, "elite_blindado": 6}
	var budget := 24 + (wave - 10) * 3
	var out: Array[String] = []
	if wave % 5 == 0:
		out.append("mini_boss")
		budget -= 12
	while budget > 0:
		var id: String = costs.keys().pick_random()
		out.append(id)
		budget -= int(costs[id])
	return out


func _process(delta: float) -> void:
	if not _spawning_active:
		return
	_telegraph_timer -= minf(delta, 0.05)
	if _telegraph_timer <= 0.0:
		_spawning_active = false
		_spawn_wave_enemies()


func _spawn_wave_enemies() -> void:
	if _entities_root == null:
		return
	for i in range(_pending_spawns.size()):
		var m_id := _pending_spawns[i]
		var cfg := DataDB.get_monster(m_id)
		if cfg.is_empty():
			_alive_count = maxi(0, _alive_count - 1)
			continue
		var enemy := ENEMY_SCENE.instantiate()
		enemy.configure(cfg, GameState.current_wave)
		_entities_root.add_child(enemy)
		var portal := portal_positions[i % portal_positions.size()]
		var jitter := Vector3(randf_range(-2.5, 2.5), 0.0, randf_range(-2.5, 2.5))
		enemy.global_position = portal + jitter


func _on_entity_died(entity: Node, _killer: Node) -> void:
	if not GameState.in_combat or not entity.is_in_group(&"enemies"):
		return
	_alive_count = maxi(0, _alive_count - 1)
	if _alive_count <= 0 and not _spawning_active:
		_complete_wave()


func _complete_wave() -> void:
	GameState.in_combat = false
	var w := GameState.current_wave

	# Clean up active surfaces at wave end
	for surf in get_tree().get_nodes_in_group(&"surfaces"):
		if is_instance_valid(surf):
			surf.queue_free()

	# +35% HP heal between waves
	for p in get_tree().get_nodes_in_group(&"player"):
		if p.has_method("heal"):
			var stats := GameState.get_computed_player_stats()
			p.heal(float(stats.get("vida_max", 180.0)) * 0.35)

	var bonus_gold := 40 + 20 * w
	GameState.add_gold(bonus_gold)
	EventBus.wave_completed.emit(w)

	var cfg := DataDB.get_wave_config(w)
	if bool(cfg.get("chest", false)):
		_spawn_chest()

	if w == 10 and not GameState.endless_mode:
		EventBus.run_victory.emit(w)
	else:
		EventBus.status_message.emit("Onda %d concluída! +%d Ouro. Mercado reabastecido." % [w, bonus_gold])


func _spawn_chest() -> void:
	if _entities_root == null:
		return
	var chest := Area3D.new()
	chest.set_script(CHEST_SCRIPT)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4, 1.2, 1.4)
	col.shape = box
	chest.add_child(col)

	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(1.2, 0.9, 1.0)
	mesh.mesh = box_mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.78, 0.18)
	mesh.material_override = mat
	chest.add_child(mesh)

	_entities_root.add_child(chest)
	chest.global_position = chest_spawn_pos
