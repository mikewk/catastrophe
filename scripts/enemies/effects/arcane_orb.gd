class_name ArcaneOrb
extends Hitbox
## A wisp_arcane's orb: a slow, glowing purple orb that drifts after the cat,
## turning gently toward it. It hurts the cat (half a heart) and pops; a
## scratch or special pops it, and so does a wall. It fizzles out after
## `life` seconds (life < 0: it lasts until popped, or its caster dies).

const DARK := Color(0.32, 0.12, 0.55)
const MID := Color(0.62, 0.38, 0.95)
const CORE := Color(0.95, 0.88, 1.0)
const RADIUS := 4.0

var velocity := Vector2.ZERO
var speed := 45.0
## How fast it turns toward the cat (radians a second).
var turn := 1.6
var life := 2.0
var target: Node2D
var _age := 0.0
var _popped := false


func _init() -> void:
	collision_layer = 0
	collision_mask = 16  # the cat's hurtbox
	heart_damage = 0.5
	knockback_force = 120.0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	# Its own hurtbox, so the cat's attacks can pop it.
	var hurtbox := Hurtbox.new()
	hurtbox.collision_layer = 32
	hurtbox.collision_mask = 0
	hurtbox.monitoring = false
	var hurt_shape := CollisionShape2D.new()
	var hurt_circle := CircleShape2D.new()
	hurt_circle.radius = RADIUS + 2.0
	hurt_shape.shape = hurt_circle
	hurtbox.add_child(hurt_shape)
	add_child(hurtbox)
	hurtbox.hit_received.connect(func(_h: Hitbox) -> void: pop())
	hit_landed.connect(func(_t: Node) -> void: pop())
	z_index = 2


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _popped:
		return
	_age += delta
	if life >= 0.0 and _age >= life:
		pop()
		return
	if is_instance_valid(target):
		var want := (target.global_position + Vector2(0.0, -12.0) - global_position).angle()
		var now := velocity.angle()
		velocity = Vector2.from_angle(rotate_toward(now, want, turn * delta)) * speed
	var step := velocity * delta
	var query := PhysicsRayQueryParameters2D.create(global_position, global_position + step, 1)
	if not get_world_2d().direct_space_state.intersect_ray(query).is_empty():
		pop()
		return
	global_position += step
	queue_redraw()


## Bursts in a little flash and goes.
func pop() -> void:
	if _popped:
		return
	_popped = true
	set_deferred(&"monitoring", false)
	deactivate()
	var tween := create_tween().set_parallel()
	tween.tween_property(self, ^"scale", Vector2(2.0, 2.0), 0.12)
	tween.tween_property(self, ^"modulate:a", 0.0, 0.12)
	tween.chain().tween_callback(queue_free)


func is_popped() -> bool:
	return _popped


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_age * 12.0)
	# Chunky, pixel-style rings: dark rim, bright middle, white core.
	draw_rect(Rect2(-3, -4, 6, 8), DARK)
	draw_rect(Rect2(-4, -3, 8, 6), DARK)
	draw_rect(Rect2(-2, -3, 4, 6), MID)
	draw_rect(Rect2(-3, -2, 6, 4), MID)
	draw_rect(Rect2(-1, -1 - pulse, 2, 2), CORE)
