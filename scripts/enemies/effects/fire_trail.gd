class_name FireTrail
extends Node2D
## The trail of fire behind a flying skull_ember: flickering flecks that
## shrink and fade over `life` seconds. Just for show (it doesn't burn).
## It lives in the room, so the trail stays where it was left; once nothing
## is adding to it and it's burnt out, it frees itself.

const HOT := Color(1.0, 0.92, 0.55)
const FLAME := Color(1.0, 0.55, 0.12)
const DARK := Color(0.75, 0.2, 0.05)

var life := 0.35
var _flecks: Array[Vector4] = []  # x, y, age, size
var _feeding := true


func _init() -> void:
	z_index = -1
	top_level = true


## Adds a few flecks at `at` (in the world).
func add(at: Vector2) -> void:
	for i in 2:
		_flecks.append(Vector4(at.x + randf_range(-3.0, 3.0), at.y + randf_range(-3.0, 3.0), 0.0, randf_range(3.0, 6.0)))


## No more flecks coming: it burns out and goes.
func stop() -> void:
	_feeding = false


func _process(delta: float) -> void:
	for i in range(_flecks.size() - 1, -1, -1):
		var f := _flecks[i]
		f.z += delta
		f.y -= 12.0 * delta  # flames rise
		if f.z >= life:
			_flecks.remove_at(i)
		else:
			_flecks[i] = f
	if not _feeding and _flecks.is_empty():
		queue_free()
	queue_redraw()


func _draw() -> void:
	for f in _flecks:
		var t := f.z / life
		var size := snappedf(maxf(f.w * (1.0 - t), 1.0), 1.0)
		var color := HOT if t < 0.3 else (FLAME if t < 0.7 else DARK)
		color.a = 1.0 - t * 0.6
		var at := (Vector2(f.x, f.y) - Vector2(size, size) / 2.0).round()
		draw_rect(Rect2(at, Vector2(size, size)), color)
