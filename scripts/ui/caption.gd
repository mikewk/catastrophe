class_name Caption
extends Control
## What the cat makes of something it's looked at, sniffed or scratched (a
## WorldObject, a Breakable that won't break, a locked door): a line or two near the top of the
## screen on a see-through grey box, while the game goes on. The newest
## takes the place of the last. The lesson that shows in the same place
## (LessonPrompt) waits for it.

const FONT := preload("res://assets/fonts/PressStart2P.ttf")
const BACK := Color(0.24, 0.24, 0.27, 0.72)
const TOP := 62.0
const FADE := 0.15
## How long it stays: a moment, and so much a letter.
const STAY := 1.6
const READING := 0.055
## Letters to a line.
const WIDE := 56
const LINE := 13.0

var _lines := PackedStringArray()
var _left := 0.0
var _shown := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group(&"caption")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Says it on the screen `by` is in (nothing, if there's no caption there).
static func say(by: Node, text: String) -> void:
	var it := by.get_tree().get_first_node_in_group(&"caption") as Caption
	if it != null:
		it.put(text)


func put(text: String) -> void:
	_lines = broken(text)
	_left = STAY + text.length() * READING
	_shown = 0.0


func clear() -> void:
	_left = 0.0


## What it's saying, or "" (for tests).
func current() -> String:
	return " ".join(_lines) if _left > 0.0 else ""


## Broken into as few lines as it takes, all about as long.
static func broken(text: String) -> PackedStringArray:
	var out := _broken(text, WIDE)
	for wide in range(WIDE - 1, 12, -1):
		var tighter := _broken(text, wide)
		if tighter.size() > out.size():
			break
		out = tighter
	return out


static func _broken(text: String, wide: int) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for word in text.split(" ", false):
		if line != "" and line.length() + 1 + word.length() > wide:
			out.append(line)
			line = word
		else:
			line = word if line == "" else line + " " + word
	out.append(line)
	return out


## Its box, on the screen.
func box() -> Rect2:
	var wide := 0.0
	for line in _lines:
		wide = maxf(wide, FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x)
	var s := Vector2(wide + 24.0, _lines.size() * LINE + 11.0)
	return Rect2(Vector2(roundf((size.x - s.x) / 2.0), TOP), s)


func _process(delta: float) -> void:
	if get_tree().paused:  # a conversation, the map
		visible = false
		return
	_left = maxf(_left - delta, 0.0)
	_shown += delta
	visible = _left > 0.0
	queue_redraw()


func _draw() -> void:
	var alpha := clampf(minf(_shown, _left) / FADE, 0.0, 1.0)
	var r := box()
	draw_rect(Rect2(r.position + Vector2(2, 0), r.size - Vector2(4, 0)), Color(BACK, BACK.a * alpha))
	for x: float in [r.position.x, r.end.x - 2.0]:  # its corners cut
		draw_rect(Rect2(x, r.position.y + 2.0, 2.0, r.size.y - 4.0), Color(BACK, BACK.a * alpha))
	for i in _lines.size():
		var w := FONT.get_string_size(_lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var at := Vector2(roundf((size.x - w) / 2.0), r.position.y + 15.0 + LINE * i)
		draw_string(FONT, at + Vector2(1, 1), _lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0, 0, 0, 0.6 * alpha))
		draw_string(FONT, at, _lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 1, 1, alpha))
