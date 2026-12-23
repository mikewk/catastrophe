class_name BedMenu
extends Control
## A cat bed's menu, beside the cat asleep in it: Fast Travel and Equipment
## (still to come, so greyed out). Opened by Special (Game.open_bed_menu), the
## game held still. Back, or a tap or click off it, closes it, the cat
## sleeping on.
##
## Fast Travel is left out until the story's first switched it on, and
## greyed while it's off, or when this bed's closed or there's nowhere to go
## (GameState.shows_fast_travel, travel_trouble); a line under the options
## says why.

signal travel_chosen
signal closed

const FILL := Color(0.03, 0.02, 0.06, 0.88)
const EDGE := Color(0.95, 0.92, 0.85)
const PADDING := 5.0
## How far the panel is from the middle of the bed, and up from the floor.
const BESIDE := 34.0
const LIFT := 14.0
const NOTE_HEIGHT := 13.0
const TRAVEL := "Fast Travel"
const EQUIPMENT := "Equipment"

var list: MenuList
var _panel := Rect2()
var _bed := Vector2.ZERO
var _notes := {}  # option -> why it's greyed
var _note: PixelText


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


## Beside the bed at `at` (its foot, on the screen), in room `id`.
func open(at: Vector2, id: String) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_clear()
	_bed = at
	_notes = {EQUIPMENT: "Coming later"}
	var rows := [EQUIPMENT]
	if GameState.shows_fast_travel(id):
		rows.push_front(TRAVEL)
		var trouble := GameState.travel_trouble(id)
		if trouble != "":
			_notes[TRAVEL] = trouble
	list = MenuList.new(rows, 8, 15.0)
	var widest := list.size.x
	for i in rows.size():
		list.options[i].disabled = _notes.has(rows[i])
		if _notes.has(rows[i]):
			widest = maxf(widest, PixelText.FONT.get_string_size(_notes[rows[i]], HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 2.0)
	add_child(list)
	list.chosen.connect(func(i: int) -> void:
			if rows[i] == TRAVEL:
				travel_chosen.emit())
	list.moved.connect(func(_i: int) -> void: _say_why())
	var area := Vector2(widest, list.size.y + NOTE_HEIGHT) + Vector2.ONE * 2.0 * PADDING
	# To the right of the cat, or the left if there's no room.
	var x := at.x + BESIDE
	if x + area.x > size.x - 4.0:
		x = at.x - BESIDE - area.x
	_panel = Rect2(Vector2(x, clampf(at.y - LIFT - area.y / 2.0, 4.0, size.y - area.y - 4.0)).round(), area.round())
	list.position = Vector2(roundf(_panel.position.x + (_panel.size.x - list.size.x) / 2.0), _panel.position.y + PADDING)
	visible = true
	_say_why()
	queue_redraw()


func close() -> void:
	visible = false
	_clear()


func panel_rect() -> Rect2:
	return _panel


## Why the option selected is greyed, or "".
func note() -> String:
	return _notes.get(list.options[list.selected].text, "") if list else ""


func _clear() -> void:
	for node: Control in [list, _note]:
		if node != null:
			node.hide()
			node.queue_free()
	list = null
	_note = null


func _say_why() -> void:
	if _note != null:
		_note.queue_free()
	_note = PixelText.new(note(), 8, Color(1, 1, 1, 0.6))
	add_child(_note)
	_note.position = Vector2(roundf(_panel.get_center().x - _note.size.x / 2.0), _panel.end.y - PADDING - 10.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not _panel.has_point(event.position):
			closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (Bindings.pressed(event, "nav_back") or (event is InputEventAction and event.is_action_pressed(&"pause"))):
		get_viewport().set_input_as_handled()
		closed.emit()


func _draw() -> void:
	draw_panel(self, _panel)
	# A point toward the cat.
	var right := _panel.position.x > _bed.x
	var x := _panel.position.x if right else _panel.end.x
	var y := clampf(_bed.y - LIFT, _panel.position.y + 8.0, _panel.end.y - 8.0)
	for i in 4:
		var px := x - 1.0 - i if right else x + i
		draw_rect(Rect2(px, y - (3 - i), 1.0, 2.0 * (3 - i) + 1.0), EDGE)


## A menu's panel: dark, with a pale edge a pixel wide, its corners cut.
static func draw_panel(on: CanvasItem, r: Rect2) -> void:
	on.draw_rect(r, FILL)
	for side: Rect2 in [Rect2(r.position.x + 1, r.position.y - 1, r.size.x - 2, 1), Rect2(r.position.x + 1, r.end.y, r.size.x - 2, 1),
			Rect2(r.position.x - 1, r.position.y + 1, 1, r.size.y - 2), Rect2(r.end.x, r.position.y + 1, 1, r.size.y - 2),
			Rect2(r.position, Vector2.ONE), Rect2(r.end.x - 1, r.position.y, 1, 1), Rect2(r.position.x, r.end.y - 1, 1, 1), Rect2(r.end - Vector2.ONE, Vector2.ONE)]:
		on.draw_rect(side, EDGE)
