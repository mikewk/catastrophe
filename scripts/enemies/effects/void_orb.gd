class_name VoidOrb
extends Hitbox
## A snake_void's orb: flies in a straight line (at where the cat was when it
## was fired) for `life` seconds, popping on any surface it hits, or (with
## `bounces`) glancing off it. It hurts the cat for half a heart and pops.

const DARK := Color(0.16, 0.05, 0.26)
const RIM := Color(0.55, 0.3, 0.85)
const CORE := Color(0.85, 0.7, 1.0)

var velocity := Vector2.ZERO
var life := 3.0
var bounces := false
var _age := 0.0
var _popped := false


func _init() -> void:
	collision_layer = 0
	collision_mask = 16  # the cat's hurtbox
	heart_damage = 0.5
	knockback_force = 110.0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 3.5
	shape.shape = circle
	add_child(shape)
	hit_landed.connect(func(_t: Node) -> void: pop())
	z_index = 2


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _popped:
		return
	_age += delta
	if _age >= life:
		pop()
		return
	var step := velocity * delta
	var query := PhysicsRayQueryParameters2D.create(global_position, global_position + step, 1 | 2)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		if bounces:
			velocity = velocity.bounce(hit.normal)
			global_position = hit.position + hit.normal * 1.0
		else:
			pop()
		return
	global_position += step
	queue_redraw()


func pop() -> void:
	if _popped:
		return
	_popped = true
	deactivate()
	var tween := create_tween().set_parallel()
	tween.tween_property(self, ^"scale", Vector2(2.0, 2.0), 0.12)
	tween.tween_property(self, ^"modulate:a", 0.0, 0.12)
	tween.chain().tween_callback(queue_free)


func is_popped() -> bool:
	return _popped


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_age * 16.0)
	draw_rect(Rect2(-3, -3, 6, 6), RIM)
	draw_rect(Rect2(-4, -2, 8, 4), RIM)
	draw_rect(Rect2(-2, -4, 4, 8), RIM)
	draw_rect(Rect2(-2, -2, 4, 4), DARK)
	if pulse > 0.5:
		draw_rect(Rect2(-1, -1, 1, 1), CORE)
