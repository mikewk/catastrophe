class_name VoidAura
extends Area2D
## skull_void's aura: an undulating purple cloud round it, `radius` px out,
## that stings the cat while it's on (the AI times the stings and turns it
## on and off). It eases in and out over `fade` seconds.

const DEEP := Color(0.3, 0.08, 0.45, 0.4)
const MID := Color(0.52, 0.22, 0.78, 0.38)
const LIGHT := Color(0.78, 0.55, 1.0, 0.32)

var radius := 32.0
var fade := 0.25
var on := false
var _shown := 0.0
var _time := 0.0
var _puffs: Array[Vector3] = []  # angle, distance out (0-1), phase


func _init() -> void:
	collision_layer = 0
	collision_mask = 16  # the cat's hurtbox
	monitorable = false


func _ready() -> void:
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	add_child(shape)
	for i in 34:
		_puffs.append(Vector3(randf() * TAU, sqrt(randf()) * 0.78, randf() * TAU))


## Whether it's on and has the cat in it.
func has_cat() -> bool:
	if not on:
		return false
	for area in get_overlapping_areas():
		if area is Hurtbox and area.get_parent() is Player:
			return true
	return false


func _process(delta: float) -> void:
	_time += delta
	_shown = move_toward(_shown, 1.0 if on else 0.0, delta / fade)
	visible = _shown > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	# Puffs of cloud swirling slowly round, swelling and shrinking out of
	# step; the outermost ones mark its edge.
	for i in _puffs.size():
		var p := _puffs[i]
		var a := p.x + _time * (0.6 if i % 2 == 0 else -0.45)
		var out := radius * (p.y + 0.08 * sin(_time * 2.3 + p.z))
		var at := Vector2(cos(a), sin(a)) * out
		var size := snappedf((11.0 + 5.0 * sin(_time * 3.1 + p.z)) * (0.6 + 0.4 * _shown), 2.0)
		var color := [DEEP, MID, LIGHT][i % 3] as Color
		color.a *= _shown
		draw_rect(Rect2((at - Vector2(size, size) / 2.0).snapped(Vector2(2, 2)), Vector2(size, size)), color)
	# The rim, undulating.
	var rim := MID
	rim.a = 0.35 * _shown
	for k in 24:
		var a := TAU * k / 24.0
		var r := radius - 3.0 + 2.5 * sin(_time * 4.0 + a * 3.0)
		draw_rect(Rect2((Vector2(cos(a), sin(a)) * r - Vector2(2, 2)).snapped(Vector2(2, 2)), Vector2(4, 4)), rim)
