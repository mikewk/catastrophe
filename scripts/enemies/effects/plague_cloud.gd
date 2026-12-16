class_name PlagueCloud
extends Area2D
## A puff of the plague trail a crow_plague leaves behind it. It hangs in the
## air `life` seconds; while the cat's in it, its stamina is locked out (no
## dash, double jump, wall climb...) for `lock` seconds from when it leaves.
## It does no damage.

const PUFF := Color(0.5, 0.62, 0.25, 0.5)
const DARK := Color(0.32, 0.4, 0.15, 0.45)

var life := 2.0
var lock := 2.0
var radius := 9.0
var _age := 0.0
var _puffs: Array[Vector3] = []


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
	for i in 4:
		var a := randf() * TAU
		var r := randf() * radius * 0.6
		_puffs.append(Vector3(cos(a) * r, sin(a) * r, randf_range(0.6, 1.0) * radius))


func _physics_process(delta: float) -> void:
	_age += delta
	for body in get_overlapping_bodies():
		if body is Player:
			GameState.lock_stamina(lock)
	if _age >= life:
		set_physics_process(false)
		monitoring = false
		var tween := create_tween()
		tween.tween_property(self, ^"modulate:a", 0.0, 0.25)
		tween.tween_callback(queue_free)
	queue_redraw()


func _draw() -> void:
	var grow := clampf(_age / 0.2, 0.3, 1.0)
	for i in _puffs.size():
		var p := _puffs[i]
		var size := snappedf(p.z * grow + sin(_age * 4.0 + i) * 1.0, 2.0)
		var at := Vector2(snappedf(p.x, 2.0), snappedf(p.y + sin(_age * 2.0 + i) * 1.5, 2.0))
		draw_rect(Rect2(at - Vector2(size, size) / 2.0, Vector2(size, size)), DARK if i % 2 == 0 else PUFF)
