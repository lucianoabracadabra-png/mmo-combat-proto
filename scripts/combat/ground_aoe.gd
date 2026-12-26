class_name GroundAoE
extends Area2D

## Ground-targeted AoE spell (e.g., Poça Arcana) that ticks damage and slows enemies.

@export var spell_name: String = "Poça Arcana"
@export var radius: float = 84.0
@export var duration: float = 5.0
@export var tick_interval: float = 0.5
@export var damage_per_tick: float = 16.0
@export var slow_factor: float = 0.35
@export var pool_color: Color = Color(0.45, 0.28, 0.95, 0.38)
@export var enemy_group: StringName = &"enemies"

var _elapsed: float = 0.0
var _tick_timer: float = 0.0
var _caster: Node2D = null


func setup(caster: Node2D, world_pos: Vector2, power_bonus: float = 0.0) -> void:
	_caster = caster
	global_position = world_pos
	damage_per_tick += power_bonus * 0.35


func _ready() -> void:
	monitoring = true
	monitorable = false
	_ensure_collision_shape()
	queue_redraw()


func _ensure_collision_shape() -> void:
	for child in get_children():
		if child is CollisionShape2D:
			var existing := child as CollisionShape2D
			if existing.shape is CircleShape2D:
				(existing.shape as CircleShape2D).radius = radius
			return
	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	col.shape = circle
	add_child(col)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	_tick_timer += delta

	if _tick_timer >= tick_interval:
		_tick_timer -= tick_interval
		_apply_tick()

	if _elapsed >= duration:
		queue_free()
	else:
		queue_redraw()


func _apply_tick() -> void:
	for body in get_overlapping_bodies():
		if body == _caster:
			continue
		if body.is_in_group(enemy_group) and body.has_method("take_damage"):
			body.take_damage(damage_per_tick, _caster)
			if body.has_method("apply_slow"):
				body.apply_slow(slow_factor, tick_interval + 0.1)


func _draw() -> void:
	var life_ratio := clampf(1.0 - (_elapsed / maxf(duration, 0.01)), 0.0, 1.0)
	var fill := Color(pool_color.r, pool_color.g, pool_color.b, pool_color.a * (0.45 + 0.55 * life_ratio))
	var border := Color(pool_color.r + 0.2, pool_color.g + 0.2, 1.0, 0.85 * life_ratio)
	draw_circle(Vector2.ZERO, radius, fill)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, border, 2.5)
