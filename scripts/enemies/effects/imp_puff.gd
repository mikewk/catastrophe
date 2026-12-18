class_name ImpPuff
extends Node2D
## A little burst of violet smoke: an imp_void's decoy popping, a decoy
## splitting off, or the real imp swapping places with one.

const COLORS := [Color(0.7, 0.45, 1.0, 0.8), Color(0.35, 0.18, 0.6, 0.7)]

var _age := 0.0
var _bits: Array[Vector2] = []


func _ready() -> void:
	z_index = 2
	for i in 7:
		_bits.append(Vector2.from_angle(TAU * i / 7.0 + randf() * 0.5))


func _process(delta: float) -> void:
	_age += delta
	if _age >= 0.35:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := _age / 0.35
	for i in _bits.size():
		var at := _bits[i] * (4.0 + 12.0 * t)
		var size := snappedf(5.0 * (1.0 - t) + 1.0, 1.0)
		var c: Color = COLORS[i % 2]
		c.a *= 1.0 - t
		draw_rect(Rect2(at.round() - Vector2(size, size) / 2.0, Vector2(size, size)), c)
