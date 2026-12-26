class_name MinimapRadar
extends Control

## Radar minimap displaying player, camps, campfire, and boss positions.

@export var world_size: Vector2 = Vector2(2400.0, 1800.0)
@export var background_color: Color = Color(0.08, 0.1, 0.12, 0.82)
@export var border_color: Color = Color(0.75, 0.72, 0.58, 0.9)

var player_node: Node2D = null
var campfire_pos: Vector2 = Vector2(600.0, 900.0)
var camps: Array[Dictionary] = []
var boss_info: Dictionary = {}


func configure(p_world_size: Vector2, p_campfire_pos: Vector2, p_camps: Array[Dictionary], p_boss: Dictionary) -> void:
	world_size = p_world_size
	campfire_pos = p_campfire_pos
	camps = p_camps
	boss_info = p_boss
	queue_redraw()


func set_player(player: Node2D) -> void:
	player_node = player


func _process(_delta: float) -> void:
	queue_redraw()


func _world_to_map(pos: Vector2) -> Vector2:
	var safe_w := maxf(world_size.x, 1.0)
	var safe_h := maxf(world_size.y, 1.0)
	var nx := clampf(pos.x / safe_w, 0.0, 1.0)
	var ny := clampf(pos.y / safe_h, 0.0, 1.0)
	return Vector2(nx * size.x, ny * size.y)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), background_color, true)
	draw_rect(Rect2(Vector2.ZERO, size), border_color, false, 2.0)

	# Campfire marker
	var cf_pt := _world_to_map(campfire_pos)
	draw_circle(cf_pt, 5.0, Color(1.0, 0.6, 0.15, 1.0))

	# Enemy camps
	for camp in camps:
		var pos: Vector2 = camp.get("position", Vector2.ZERO)
		var cleared: bool = bool(camp.get("cleared", false))
		var col := Color(0.45, 0.45, 0.45, 0.8) if cleared else Color(0.9, 0.25, 0.25, 0.95)
		draw_circle(_world_to_map(pos), 4.5, col)

	# Boss marker
	if not boss_info.is_empty():
		var b_pos: Vector2 = boss_info.get("position", Vector2.ZERO)
		var b_cleared: bool = bool(boss_info.get("cleared", false))
		var b_col := Color(0.5, 0.5, 0.5, 0.8) if b_cleared else Color(0.75, 0.25, 0.95, 1.0)
		var pt := _world_to_map(b_pos)
		draw_rect(Rect2(pt - Vector2(5, 5), Vector2(10, 10)), b_col, true)

	# Player marker
	if player_node != null and is_instance_valid(player_node):
		var p_pt := _world_to_map(player_node.global_position)
		draw_circle(p_pt, 4.5, Color(0.25, 0.9, 1.0, 1.0))
		draw_arc(p_pt, 6.5, 0.0, TAU, 16, Color(1.0, 1.0, 1.0, 0.9), 1.5)
