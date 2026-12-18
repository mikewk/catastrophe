class_name IceShard
extends Hitbox
## A shard of an ultra jelly_frost's shell, flung out as it thaws. It flies
## in an arc and breaks on whatever it hits (walls, floors, platforms from
## above), stinging the cat for half a heart if it hits it first.

const ICE := Color(0.82, 0.95, 1.0)
const EDGE := Color(0.45, 0.68, 0.95)

var velocity := Vector2.ZERO
var fall_gravity := 420.0
var life := 1.5
var _age := 0.0


func _init() -> void:
	collision_layer = 0
	collision_mask = 16  # the cat's hurtbox
	heart_damage = 0.5
	knockback_force = 120.0
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(5.0, 5.0)
	shape.shape = box
	add_child(shape)
	z_index = 2
	hit_landed.connect(func(_t: Node) -> void: _break())


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_age += delta
	if _age >= life:
		_break()
		return
	velocity.y += fall_gravity * delta
	var step := velocity * delta
	var mask := 1 | (64 if velocity.y > 0.0 else 0)
	var hit := get_world_2d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters2D.create(global_position, global_position + step, mask))
	if not hit.is_empty():
		global_position = hit.position
		_break()
		return
	global_position += step
	rotation = velocity.angle()
	queue_redraw()


func _break() -> void:
	if not is_physics_processing():
		return
	set_physics_process(false)
	deactivate()
	var tween := create_tween().set_parallel()
	tween.tween_property(self, ^"scale", Vector2(0.2, 2.0), 0.12)
	tween.tween_property(self, ^"modulate:a", 0.0, 0.12)
	tween.chain().tween_callback(queue_free)


func _draw() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(4, 0), Vector2(-2, -2), Vector2(-4, 0), Vector2(-2, 2)]), ICE)
	draw_line(Vector2(-3, 0), Vector2(4, 0), EDGE, 1.0)
