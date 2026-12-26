class_name CampfireRest
extends Area2D

## Campfire sanctuary: heals player to full, resets skill cooldowns, and saves local state.

signal rested(save_data: Dictionary)
signal player_proximity_changed(is_near: bool)

@export var campfire_id: String = "forest_sanctuary_campfire"
@export var rest_radius: float = 96.0
@export var save_path: String = "user://save_proto.json"

var _player_near: Node2D = null


func _ready() -> void:
	monitoring = true
	_ensure_collision_shape()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	queue_redraw()


func _ensure_collision_shape() -> void:
	for child in get_children():
		if child is CollisionShape2D:
			var col := child as CollisionShape2D
			if col.shape is CircleShape2D:
				(col.shape as CircleShape2D).radius = rest_radius
			return
	var shape_node := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = rest_radius
	shape_node.shape = circle
	add_child(shape_node)


func _unhandled_input(event: InputEvent) -> void:
	if _player_near != null and event.is_action_pressed("interact"):
		rest(_player_near)


func rest(player: Node2D) -> Dictionary:
	if player == null:
		return {}

	if player.has_method("heal_full"):
		player.heal_full()
	if player.has_method("reset_cooldowns"):
		player.reset_cooldowns()

	var save_data := _build_save_payload(player)
	_write_local_save(save_data)
	emit_signal("rested", save_data)
	return save_data


func _build_save_payload(player: Node2D) -> Dictionary:
	var payload := {
		"campfire_id": campfire_id,
		"saved_at_unix": Time.get_unix_time_from_system(),
		"player_position": [player.global_position.x, player.global_position.y]
	}
	if player.has_method("export_save_state"):
		payload["player_state"] = player.export_save_state()
	return payload


func _write_local_save(data: Dictionary) -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("[CampfireRest] Could not write save file: %s" % save_path)
		return
	file.store_string(JSON.stringify(data, "\t"))


func load_local_save() -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return {}
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _on_body_entered(body: Node) -> void:
	if body.is_in_group(&"player") and body is Node2D:
		_player_near = body as Node2D
		emit_signal("player_proximity_changed", true)
		queue_redraw()


func _on_body_exited(body: Node) -> void:
	if body == _player_near:
		_player_near = null
		emit_signal("player_proximity_changed", false)
		queue_redraw()


func _draw() -> void:
	var ring_alpha := 0.55 if _player_near != null else 0.2
	draw_arc(Vector2.ZERO, rest_radius, 0.0, TAU, 36, Color(1.0, 0.65, 0.2, ring_alpha), 2.0)
	draw_circle(Vector2.ZERO, 16.0, Color(0.95, 0.42, 0.12, 0.9))
	draw_circle(Vector2(0, -4), 8.0, Color(1.0, 0.85, 0.3, 0.95))
