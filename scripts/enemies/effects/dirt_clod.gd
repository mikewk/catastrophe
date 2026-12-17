class_name DirtClod
extends Hitbox
## A clod of grave dirt (mimic_grave): flies in a low arc, half a heart to
## the cat, breaking apart on whatever it hits.

const DIRT := Color(0.34, 0.25, 0.16)
const DIRT_LIGHT := Color(0.5, 0.38, 0.24)

var velocity := Vector2.ZERO
var fall_gravity := 300.0
var _t := 0.0
var _done := false


func _init() -> void:
	collision_layer = 0
	collision_mask = 16  # the cat
	heart_damage = 0.5
	knockback_force = 80.0
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(5.0, 5.0)
	shape.shape = box
	add_child(shape)
	z_index = 1
	hit_landed.connect(func(_t: Node) -> void: _break())


func _ready() -> void:
	activate()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _done:
		return
	_t += delta
	velocity.y += fall_gravity * delta
	var step := velocity * delta
	var mask := 1 | (64 if velocity.y > 0.0 else 0)
	var ray := PhysicsRayQueryParameters2D.create(global_position, global_position + step, mask)
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() or _t > 3.0:
		if not hit.is_empty():
			global_position = hit.position
		_break()
		return
	global_position += step
	queue_redraw()


func _break() -> void:
	if _done:
		return
	_done = true
	deactivate()
	var tween := create_tween()
	tween.tween_property(self, ^"scale", Vector2(1.8, 0.5), 0.12)
	tween.parallel().tween_property(self, ^"modulate:a", 0.0, 0.2)
	tween.tween_callback(queue_free)


func _draw() -> void:
	draw_rect(Rect2(-2, -2, 4, 4), DIRT)
	draw_rect(Rect2(-2, -2, 2, 2), DIRT_LIGHT)
	draw_rect(Rect2(2, 0, 1, 1), DIRT)
