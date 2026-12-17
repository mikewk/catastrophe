class_name CurseBolt
extends Area2D
## A shade_void's curse bolt: a slow violet wisp that drifts after the cat,
## turning gently toward it, passing through terrain. It does no damage: it
## curses the cat (Player.curse: left and right swapped for `curse_time` s,
## and up and down too if `vertical`) and goes. A scratch or special pops it.
## It fades away after `life` s.

const DARK := Color(0.22, 0.06, 0.38)
const MID := Color(0.58, 0.3, 0.95)
const LIGHT := Color(0.9, 0.78, 1.0)
const RADIUS := 4.0

var velocity := Vector2.ZERO
var speed := 40.0
## How fast it turns toward the cat (radians a second).
var turn := 1.2
var life := 5.0
var curse_time := 2.0
var vertical := false
var target: Node2D
var _age := 0.0
var _popped := false


func _init() -> void:
	collision_layer = 0
	collision_mask = 16  # the cat's hurtbox
	monitorable = false
	z_index = 2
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


func _physics_process(delta: float) -> void:
	if _popped:
		return
	_age += delta
	if _age >= life:
		pop()
		return
	for area in get_overlapping_areas():
		if area is Hurtbox and area.get_parent() is Player:
			(area.get_parent() as Player).curse(curse_time, vertical)
			pop()
			return
	if is_instance_valid(target):
		var want := (target.global_position + Vector2(0.0, -12.0) - global_position).angle()
		velocity = Vector2.from_angle(rotate_toward(velocity.angle(), want, turn * delta)) * speed
	global_position += velocity * delta  # (through anything)
	queue_redraw()


## Bursts in a little puff and goes.
func pop() -> void:
	if _popped:
		return
	_popped = true
	set_deferred(&"monitoring", false)
	var tween := create_tween().set_parallel()
	tween.tween_property(self, ^"scale", Vector2(2.2, 2.2), 0.15)
	tween.tween_property(self, ^"modulate:a", 0.0, 0.15)
	tween.chain().tween_callback(queue_free)


func _draw() -> void:
	# A dark heart in a violet glow, with two motes swirling round it.
	var fade := clampf((life - _age) / 0.4, 0.0, 1.0)
	var glow := MID
	glow.a = 0.45 * fade
	draw_rect(Rect2(-5, -5, 10, 10), glow)
	var core := DARK
	core.a = fade
	draw_rect(Rect2(-3, -3, 6, 6), core)
	var mote := LIGHT
	mote.a = fade
	for i in 2:
		var a := _age * 7.0 + PI * i
		draw_rect(Rect2((Vector2(cos(a), sin(a)) * 5.0).round() - Vector2(1, 1), Vector2(2, 2)), mote)
