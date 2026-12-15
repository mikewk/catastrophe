class_name EmberSpark
extends Hitbox
## A hot ember flung out by a wisp_ember's burst. It falls, then sits glowing
## on the floor for `life` seconds, flickering, and stings the cat (half a
## heart) if it touches it, flying or landed.

const HOT := Color(1.0, 0.85, 0.4)
const GLOW := Color(1.0, 0.45, 0.1)
const DIM := Color(0.55, 0.16, 0.05)

@export var fall_gravity := 520.0
var velocity := Vector2.ZERO
var life := 3.0
var _landed := false
var _age := 0.0


func _init() -> void:
	collision_layer = 0
	collision_mask = 16  # the cat's hurtbox
	heart_damage = 0.5
	knockback_force = 100.0
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(5.0, 4.0)
	shape.shape = box
	shape.position = Vector2(0.0, -2.0)
	add_child(shape)
	z_index = 1


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_age += delta
	queue_redraw()
	if _landed:
		if _age >= life:
			deactivate()
			var tween := create_tween()
			tween.tween_property(self, ^"modulate:a", 0.0, 0.3)
			tween.tween_callback(queue_free)
			set_physics_process(false)
		return
	velocity.y += fall_gravity * delta
	var step := velocity * delta
	var mask := 1 | (64 if velocity.y > 0.0 else 0)
	var query := PhysicsRayQueryParameters2D.create(global_position, global_position + step, mask)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		if hit.normal.y < -0.5:
			global_position = hit.position
			_landed = true
			_age = 0.0
		else:
			# Off a wall or ceiling: bounce away and keep falling.
			velocity = velocity.bounce(hit.normal) * 0.4
		return
	global_position += step
	if _age > 4.0:
		queue_free()


func _draw() -> void:
	var flicker := 0.5 + 0.5 * sin(_age * 23.0 + get_instance_id())
	var glow := GLOW.lerp(DIM, 0.0 if not _landed else clampf(_age / life, 0.0, 0.6))
	draw_rect(Rect2(-2, -3, 4, 3), glow)
	draw_rect(Rect2(-1, -4 + (1 if flicker > 0.5 else 0), 2, 2), HOT)
