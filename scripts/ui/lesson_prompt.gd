class_name LessonPrompt
extends Control
## The control being taught where the cat is (Lesson), near the top of the
## screen (under the quest notes, clear of the cat and the touch buttons),
## fading in and out. The lowest-listed in the room wins if two do.

const FONT := preload("res://assets/fonts/PressStart2P.ttf")
const FADE := 0.25
const BACK := Color(0.07, 0.05, 0.12, 0.78)
const EDGE := Color("e0b24a")
const TOP := 60.0

var game: Game
## It has the same place on the screen, and goes first.
var caption: Caption
var _text := ""
var _alpha := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## What's showing, or "" (for tests).
func current() -> String:
	return _text if _alpha > 0.0 else ""


func _process(delta: float) -> void:
	var wanted := ""
	if game != null and game.current_room != null and not game.crossing and (caption == null or caption.current() == ""):
		for node in get_tree().get_nodes_in_group(&"lessons"):
			if (node as Lesson).fits(game.player.global_position + Vector2(0.0, -8.0)):
				wanted = Lesson.words(QuestData.lesson((node as Lesson).lesson_id).text)
	if wanted != "" and (_text == wanted or _alpha <= 0.0):
		_text = wanted
		_alpha = minf(_alpha + delta / FADE, 1.0)
	else:
		_alpha = maxf(_alpha - delta / FADE, 0.0)
	visible = _alpha > 0.0
	queue_redraw()


func _draw() -> void:
	var lines := _text.split("\n")
	var wide := 0.0
	for line in lines:
		wide = maxf(wide, FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x)
	var box := Rect2(0.0, 0.0, wide + 24.0, lines.size() * 13.0 + 11.0)
	box.position = Vector2((size.x - box.size.x) / 2.0, TOP).round()
	draw_rect(box, Color(BACK, BACK.a * _alpha))
	draw_rect(Rect2(box.position, Vector2(box.size.x, 1.0)), Color(EDGE, _alpha))
	draw_rect(Rect2(box.position + Vector2(0.0, box.size.y - 1.0), Vector2(box.size.x, 1.0)), Color(EDGE, _alpha))
	for i in lines.size():
		var w := FONT.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		draw_string(FONT, Vector2(roundf((size.x - w) / 2.0), box.position.y + 15.0 + 13.0 * i), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 1, 1, _alpha))
