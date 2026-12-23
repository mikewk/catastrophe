class_name TravelScene
extends Control
## Plays while the cat travels from one bed to another (Game.travel), with no
## skipping it. By cover_time it hides the whole screen and says so (`covered`),
## so the rooms can be swapped behind it; told where the cat is now (`arrive`),
## it plays on to its end (`finished`). By itself it's a plain fade to black
## and back: a scene of its own overrides the two times, advance and _draw.

signal covered
signal finished

## The beds' feet on the screen: where the cat left, and where it's going.
var from_at := Vector2.ZERO
var to_at := Vector2.ZERO
var from_id := ""
var to_id := ""
## The way the cat faces (1 right, -1 left).
var facing := 1.0
## The cat itself: a scene may hide it, to act its part (it's shown again at
## the end).
var player: Node2D
var t := 0.0
var _covered := false
var _arrived := false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## How long it all takes, and when the screen's hidden.
func length() -> float:
	return 0.8


func cover_time() -> float:
	return 0.4


func arrive(at: Vector2) -> void:
	to_at = at
	_arrived = true


func _process(delta: float) -> void:
	t += minf(delta, 0.05)  # a hitch loading the room doesn't jump it on
	if not _arrived:
		t = minf(t, cover_time())
	if t >= cover_time() and not _covered:
		_covered = true
		covered.emit()
	advance()
	queue_redraw()
	if t >= length():
		set_process(false)
		finished.emit()


## Moves things on to time `t`.
func advance() -> void:
	pass


func _draw() -> void:
	var dark := minf(t / cover_time(), (length() - t) / (length() - cover_time()))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, clampf(dark, 0.0, 1.0)))
