class_name ChapterCard
extends Control
## The end of what there is of the story so far: "to be continued", and a
## choice of going back to the title or having a look round where it stops.
## The game's held still meanwhile.

signal left
signal stayed

const GOLD := Color(1.0, 0.85, 0.35)
const FADE := 0.6
const SETTLE := 0.8

var showing := false
var list: ReplyList
var _time := 0.0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## `lines`, one under the other, then the two choices: `stay` is the second.
func open(title: String, lines: PackedStringArray, stay: String) -> void:
	for child in get_children():
		child.queue_free()
	_line(title, 16, GOLD, 116.0)
	for i in lines.size():
		_line(lines[i], 8, Color(0.85, 0.85, 0.95), 146.0 + 15.0 * i)
	list = ReplyList.new([], 8, 18.0)
	list.on_dark = true
	for text: String in ["Back to the title", stay]:
		list.add_option(text)
	list.enabled = false  # a press from before doesn't pick one
	list.position = Vector2(roundf((size.x - list.size.x) / 2.0), 200.0)
	add_child(list)
	list.chosen.connect(func(i: int) -> void:
			list.enabled = false
			showing = false
			visible = false
			get_tree().paused = false
			(left if i == 0 else stayed).emit())
	_time = 0.0
	modulate.a = 0.0
	showing = true
	visible = true
	get_tree().paused = true


func _line(text: String, px: int, tint: Color, y: float) -> void:
	var line := PixelText.new(text, px, tint)
	add_child(line)
	line.position = Vector2(roundf((size.x - line.size.x) / 2.0), y)


func _process(delta: float) -> void:
	if not showing:
		return
	_time += delta
	modulate.a = minf(_time / FADE, 1.0)
	if _time >= SETTLE:
		list.enabled = true


## Pause and back do nothing here: there's a choice to make.
func _input(event: InputEvent) -> void:
	if showing and (event.is_action_pressed(&"pause") or Bindings.pressed(event, "nav_back")):
		get_viewport().set_input_as_handled()


func _draw() -> void:
	draw_rect(Rect2(0.0, 100.0, size.x, 160.0), Color(0.06, 0.04, 0.1, 0.88))
	draw_rect(Rect2(0.0, 100.0, size.x, 1.0), GOLD)
	draw_rect(Rect2(0.0, 259.0, size.x, 1.0), GOLD)
