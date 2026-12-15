class_name FlyCloud
extends Hitbox
## The cloud of flies a rat_plague bursts into when it dies. It hangs there
## for `life` seconds, stinging anything inside it every `sting_every`
## seconds: the cat (half a heart) and other enemies (1 damage).

const FLY := Color(0.12, 0.12, 0.1)
const WING := Color(0.75, 0.8, 0.7, 0.8)

var life := 2.0
var radius := 20.0
var sting_every := 0.75
var _age := 0.0
var _since_sting := 0.0
var _flies: Array[Vector4] = []  # orbit radius, speed, phase, height


func _init() -> void:
	collision_layer = 0
	collision_mask = 16 | 32  # the cat's hurtbox, and enemies'
	damage = 1
	heart_damage = 0.5
	knockback_force = 40.0
	z_index = 2


func _ready() -> void:
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	add_child(shape)
	for i in 22:
		_flies.append(Vector4(randf_range(3.0, radius), randf_range(3.0, 7.0) * (1.0 if randf() < 0.5 else -1.0),
				randf() * TAU, randf_range(0.4, 0.9)))


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_age += delta
	_since_sting += delta
	if _since_sting >= sting_every:
		_since_sting = 0.0
		_already_hit.clear()  # it stings again
	if _age >= life:
		deactivate()
		var tween := create_tween()
		tween.tween_property(self, ^"modulate:a", 0.0, 0.3)
		tween.tween_callback(queue_free)
		set_physics_process(false)
	queue_redraw()


func _draw() -> void:
	for f in _flies:
		var a := f.z + _age * f.y
		var at := Vector2(cos(a) * f.x, sin(a * 1.3) * f.x * f.w).round()
		draw_rect(Rect2(at, Vector2(2, 2)), FLY)
		if int(_age * 30.0 + f.z * 10.0) % 2 == 0:
			draw_rect(Rect2(at + Vector2(-1, -1), Vector2(1, 1)), WING)
			draw_rect(Rect2(at + Vector2(2, -1), Vector2(1, 1)), WING)
