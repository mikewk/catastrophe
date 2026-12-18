class_name SporeCloud
extends Area2D
## A fungus_rot's puff of spores: a cloud `radius` px across the middle,
## hanging `life` seconds. While the cat's in it, it's drowsy
## (Player.drowse: 40% slower); if `sickens` (ultra), its energy doesn't
## refill either (GameState.sicken). Both wear off just after it leaves. It
## does no damage.

const PUFF := Color(0.72, 0.7, 0.42, 0.42)
const DARK := Color(0.5, 0.5, 0.28, 0.38)
const SPECK := Color(0.95, 0.9, 0.55, 0.8)
## How long the cloud's effects outlast the cat leaving it.
const LINGER := 0.15

var radius := 32.0
var life := 3.0
var sickens := false
var _age := 0.0
var _puffs: Array[Vector3] = []
var _specks: Array[Vector3] = []


func _init() -> void:
	collision_layer = 0
	collision_mask = 4  # the cat's body
	monitorable = false
	z_index = 1


func _ready() -> void:
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	add_child(shape)
	for i in 14:
		var a := randf() * TAU
		var r := sqrt(randf()) * radius * 0.7
		_puffs.append(Vector3(cos(a) * r, sin(a) * r * 0.85, randf_range(0.35, 0.6) * radius))
	for i in 12:
		var a := randf() * TAU
		_specks.append(Vector3(cos(a), sin(a), randf()))


func _physics_process(delta: float) -> void:
	_age += delta
	for body in get_overlapping_bodies():
		if body is Player:
			(body as Player).drowse(LINGER)
			if sickens and GameState.sick_time < LINGER:
				GameState.sicken(LINGER)
	if _age >= life:
		set_physics_process(false)
		monitoring = false
		var tween := create_tween()
		tween.tween_property(self, ^"modulate:a", 0.0, 0.4)
		tween.tween_callback(queue_free)
	queue_redraw()


func is_spent() -> bool:
	return _age >= life


func _draw() -> void:
	var grow := clampf(_age / 0.25, 0.25, 1.0)
	for i in _puffs.size():
		var p := _puffs[i]
		var size := snappedf(p.z * grow + sin(_age * 3.0 + i) * 1.5, 2.0)
		var at := Vector2(snappedf(p.x * grow, 2.0), snappedf(p.y * grow + sin(_age * 1.5 + i) * 1.5, 2.0))
		draw_rect(Rect2(at - Vector2(size, size) / 2.0, Vector2(size, size)), DARK if i % 3 == 0 else PUFF)
	# Spores drifting about inside it.
	for s in _specks:
		var t := fmod(s.z + _age * 0.25, 1.0)
		var at := Vector2(s.x, s.y) * radius * 0.8 * t + Vector2(0.0, -6.0 * t)
		draw_rect(Rect2(at.round(), Vector2(1, 1)), SPECK)
