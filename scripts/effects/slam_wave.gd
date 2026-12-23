class_name SlamWave
extends Node2D
## A Pounce Slam's shockwave: two fronts of energy racing out along the
## ground from the cat to the edges of the hitbox, kicking up dust. Just for
## show; the hitbox does the hitting.

const TIME := 0.28
const ENERGY := Color("7fd8ff")
const CORE := Color("eafaff")
const DUST := Color(0.85, 0.8, 0.72)

var _left := 0.0
var _right := 0.0
var _time := 0.0


func setup(hitbox: Hitbox) -> void:
	var shape := (hitbox.get_child(0) as CollisionShape2D).shape as RectangleShape2D
	var cat := (hitbox.get_parent() as Node2D).global_position
	position = cat.round()
	_left = shape.size.x / 2.0 - hitbox.position.x
	_right = shape.size.x / 2.0 + hitbox.position.x


func _process(delta: float) -> void:
	_time += delta
	if _time >= TIME:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var k := minf(_time / TIME, 1.0)
	var out := 1.0 - (1.0 - k) * (1.0 - k)
	var fade := 1.0 - k * k
	for side: Array in [[-1.0, _left], [1.0, _right]]:
		var dir: float = side[0]
		var reach: float = side[1]
		var x := lerpf(8.0, reach, out)
		# The front: a leaning crest, tallest at the start.
		var tall := roundf(lerpf(14.0, 6.0, out))
		var front := PackedVector2Array([Vector2(dir * x, 0), Vector2(dir * (x - 9.0), 0), Vector2(dir * (x - 2.0), -tall)])
		if reach > 10.0:
			draw_colored_polygon(front, Color(ENERGY, 0.85 * fade))
			draw_line(Vector2(dir * x, 0), Vector2(dir * (x - 2.0), -tall), Color(CORE, fade), 2.0)
		draw_rect(Rect2(minf(dir * x, 0.0), -2.0, x, 2.0), Color(ENERGY, 0.5 * fade))
		for i in 4:
			var back := x * (0.3 + 0.2 * i)
			var up := (6.0 + i * 3.0) * k
			var s := 3.0 - 2.0 * k
			draw_rect(Rect2(dir * back - s / 2.0, -up - s, s, s), Color(DUST, 0.7 * fade))
