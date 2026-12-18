class_name TitleMotes
extends Node2D
## Little motes of void energy drifting up off the "astrophe" of the title
## logo and fading out, a pixel or two each.

const COLORS := [Color(0.85, 0.6, 1.0), Color(0.6, 0.3, 1.0), Color(1.0, 0.92, 1.0)]
const COUNT := 18

## Where they start (on the screen).
var area := Rect2()
var _motes: Array[Dictionary] = []


func _ready() -> void:
	for i in COUNT:
		_motes.append(_new_mote(randf()))


func _new_mote(age: float) -> Dictionary:
	return {
		"at": area.position + Vector2(randf() * area.size.x, randf() * area.size.y),
		"speed": randf_range(6.0, 16.0), "sway": randf() * TAU, "life": randf_range(1.6, 3.0),
		"age": age * 2.0, "color": COLORS.pick_random(), "size": 2.0 if randf() < 0.3 else 1.0,
	}


func _process(delta: float) -> void:
	for i in _motes.size():
		var m := _motes[i]
		m.age += delta
		if m.age >= m.life:
			_motes[i] = _new_mote(0.0)
			continue
		m.at += Vector2(sin(m.age * 3.0 + m.sway) * 6.0, -m.speed) * delta
	queue_redraw()


func _draw() -> void:
	for m in _motes:
		var c: Color = m.color
		c.a = clampf(1.0 - m.age / m.life, 0.0, 1.0) * clampf(m.age * 3.0, 0.0, 1.0)
		var s: float = m.size * 2.0  # shown at the logo's 2x
		draw_rect(Rect2((m.at / 2.0).floor() * 2.0, Vector2(s, s)), c)
