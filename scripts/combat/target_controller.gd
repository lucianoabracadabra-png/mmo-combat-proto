class_name TargetController
extends Node2D

## Handles mouse hover/click targeting on enemies and range checks relative to its parent.

signal target_changed(new_target: Node2D)
signal target_out_of_range(target: Node2D)

@export var max_range: float = 240.0
@export var pick_radius: float = 28.0
@export var enemy_group: StringName = &"enemies"

var current_target: Node2D = null
var hovered_target: Node2D = null


func _process(_delta: float) -> void:
	if current_target != null and not is_instance_valid(current_target):
		set_target(null)
	elif current_target != null and current_target.has_method("is_alive") and not current_target.is_alive():
		set_target(null)

	hovered_target = _find_enemy_near(get_global_mouse_position())
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("target_select"):
		var picked := _find_enemy_near(get_global_mouse_position())
		set_target(picked)


func set_target(target: Node2D) -> void:
	if current_target == target:
		return
	current_target = target
	emit_signal("target_changed", current_target)


func is_target_in_range(custom_range: float = -1.0) -> bool:
	if current_target == null or not is_instance_valid(current_target):
		return false
	var owner_node := get_parent() as Node2D
	if owner_node == null:
		return false
	var limit := max_range if custom_range < 0.0 else custom_range
	var in_range := owner_node.global_position.distance_to(current_target.global_position) <= limit
	if not in_range:
		emit_signal("target_out_of_range", current_target)
	return in_range


func get_target_distance() -> float:
	if current_target == null or not is_instance_valid(current_target):
		return INF
	var owner_node := get_parent() as Node2D
	if owner_node == null:
		return INF
	return owner_node.global_position.distance_to(current_target.global_position)


func _find_enemy_near(world_pos: Vector2) -> Node2D:
	var best: Node2D = null
	var best_dist := pick_radius
	for node in get_tree().get_nodes_in_group(enemy_group):
		if not (node is Node2D):
			continue
		var enemy := node as Node2D
		if enemy.has_method("is_alive") and not enemy.is_alive():
			continue
		var d := enemy.global_position.distance_to(world_pos)
		if d <= best_dist:
			best_dist = d
			best = enemy
	return best


func _draw() -> void:
	if hovered_target != null and is_instance_valid(hovered_target) and hovered_target != current_target:
		var local_hover := to_local(hovered_target.global_position)
		draw_arc(local_hover, 22.0, 0.0, TAU, 24, Color(1.0, 0.9, 0.4, 0.6), 2.0)

	if current_target != null and is_instance_valid(current_target):
		var local_pos := to_local(current_target.global_position)
		var ring_color := Color(0.95, 0.25, 0.25, 0.9) if is_target_in_range() else Color(0.75, 0.55, 0.25, 0.8)
		draw_arc(local_pos, 26.0, 0.0, TAU, 32, ring_color, 3.0)
