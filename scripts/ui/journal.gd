class_name Journal
extends Control
## The journal, from the pause screen's menu: the quests under way and those
## done, each with what it asks for and how far it's got; and, on a page of
## its own, what the cat's carrying (quest items, and equipment, which does
## nothing yet).

const FONT := preload("res://assets/fonts/PressStart2P.ttf")
const BACK := Color("111629")
const PANEL := Color("1d263f")
const LIT := Color("303d5b")
const GOLD := Color("ffda67")
const PALE := Color("e5edf9")
const MUTED := Color("a5b5d4")
const DONE := Color("8fd07a")
const PAGES := ["Quests", "Bag"]
const LIST := Rect2(20, 92, 212, 206)
const DETAIL := Rect2(240, 92, 380, 206)
const BACK_BUTTON := Rect2(250, 306, 140, 34)
## Rows of the list that show at once.
const ROWS := 13

var page := 0
var list: ReplyList
var _menu: MenuList
## What each row of the list is: quest ids, or item and equipment ids.
var ids: Array = []
## The picture of what's chosen in the bag.
var _picture: Texture2D


func _init() -> void:
	hide()
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ControlHints.changed.connect(queue_redraw)


func open(menu: MenuList) -> void:
	_menu = menu
	menu.enabled = false
	menu.hide()
	show()
	_turn_to(0)


func close() -> void:
	hide()
	_menu.enabled = true
	_menu.show()


func _turn_to(which: int) -> void:
	page = wrapi(which, 0, PAGES.size())
	if list != null:
		list.hide()
		list.queue_free()
	list = ReplyList.new([], 8, 15.0)
	list.on_dark = true
	list.clip_contents = false
	if page == 0:
		ids = Quests.begun([Quests.READY]) + Quests.begun([Quests.ACTIVE]) + Quests.begun([Quests.DONE])
	else:
		ids = QuestData.item_ids().filter(func(id: String) -> bool: return Quests.items.has(id)) + Quests.gear.keys()
	for id: String in ids:
		list.add_option(_row(id))
		(list.options[-1] as ReplyList.Line).faint = page == 0 and Quests.state(id) == Quests.DONE
	add_child(list)
	list.moved.connect(func(_i: int) -> void: _scroll())
	_scroll()


func _row(id: String) -> String:
	if page == 0:
		return QuestData.quest(id).title
	if Quests.gear.has(id):
		return QuestData.equipment(id).name
	var count := int(Quests.items[id])
	return String(QuestData.item(id).name) + (" x%d" % count if count > 1 else "")


## Keeps the selected row in sight.
func _scroll() -> void:
	var first := clampi(list.selected - ROWS + 1, 0, maxi(ids.size() - ROWS, 0))
	list.position = _offset() + LIST.position + Vector2(6.0, 6.0 - first * list.gap)
	for i in list.options.size():
		list.options[i].visible = i >= first and i < first + ROWS
	queue_redraw()


func chosen_id() -> String:
	return ids[list.selected] if list != null and list.selected < ids.size() else ""


func _offset() -> Vector2:
	return ((size - Vector2(640, 360)) / 2.0).round()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	ControlHints.observe(event)
	if Bindings.pressed(event, "nav_back") or (event is InputEventAction and event.is_action_pressed(&"pause")):
		get_viewport().set_input_as_handled()
		close()
	elif Bindings.pressed(event, "nav_prev") or Bindings.pressed(event, "nav_next"):
		get_viewport().set_input_as_handled()
		_turn_to(page + (1 if Bindings.pressed(event, "nav_next") else -1))
	elif not event is InputEventJoypadMotion and (Bindings.pressed(event, "nav_left") or Bindings.pressed(event, "nav_right")):
		get_viewport().set_input_as_handled()
		_turn_to(page + (1 if Bindings.pressed(event, "nav_right") else -1))


## Presses the list hasn't taken go no further (the map's under this).
func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and (event is InputEventKey or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()


func _tab(i: int) -> Rect2:
	return Rect2(92 + 228 * i, 49, 228, 34)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		var at: Vector2 = event.position - _offset()
		if BACK_BUTTON.has_point(at):
			close()
		for i in PAGES.size():
			if _tab(i).has_point(at):
				_turn_to(i)


## A step's lines, in order: [objective, how far in]. Those any one of which
## will do come together, after a line for "Any one of these:" ([{}, 0]); once
## one's done the others go. `only_done`: the rest too.
static func lines(id: String, objectives: Array, only_done := false) -> Array:
	var out := []
	var seen := {}
	for o: Dictionary in objectives:
		if not o.has("either"):
			if not only_done or Quests.is_objective_done(id, o.id):
				out.append([o, 0.0])
			continue
		if seen.has(o.either):
			continue
		seen[o.either] = true
		var ways := objectives.filter(func(other: Dictionary) -> bool: return other.get("either", "") == o.either)
		var done := ways.filter(func(other: Dictionary) -> bool: return Quests.is_objective_done(id, other.id))
		if not done.is_empty():
			out.append_array(done.map(func(other: Dictionary) -> Array: return [other, 0.0]))
		elif not only_done:
			out.append([{}, 0.0])
			out.append_array(ways.map(func(other: Dictionary) -> Array: return [other, 12.0]))
	return out


## An objective's line: a tick once it's done, how many, and a hint where to
## look while it isn't.
static func objective_text(id: String, o: Dictionary) -> String:
	var line: String = o.text
	var p := Quests.progress(id, o)
	if p[1] > 1:
		line += " (%d of %d)" % p
	if o.get("optional", false):
		line += ", if you like"
	return line


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	draw_set_transform(_offset())
	_centred("JOURNAL", 320, 34, PALE, 16)
	for i in PAGES.size():
		draw_rect(_tab(i), LIT if page == i else PANEL)
		_centred(PAGES[i], _tab(i).get_center().x, 71, GOLD if page == i else MUTED)
		if page == i:
			draw_rect(Rect2(_tab(i).position.x, 81, 228, 2), GOLD)
	_centred(ControlHints.binding("nav_prev", true), 55, 71, MUTED)
	_centred(ControlHints.binding("nav_next", true), 585, 71, MUTED)
	draw_rect(LIST, PANEL)
	draw_rect(DETAIL, PANEL)
	if ids.is_empty():
		_centred("Nothing yet", LIST.get_center().x, 190, MUTED)
		_wrapped(["Talk to anyone with a mark over their head.", "Paws are empty."][page], DETAIL.position.y + 98.0, MUTED)
	elif page == 0:
		_draw_quest(chosen_id())
	else:
		_draw_thing(chosen_id())
	draw_rect(BACK_BUTTON, LIT)
	_centred((ControlHints.binding("nav_back", true) + "  Back").strip_edges(), 320, 327, GOLD)


func _draw_quest(id: String) -> void:
	var quest := QuestData.quest(id)
	var now := Quests.state(id)
	var y := DETAIL.position.y + 18.0
	y = _wrapped(quest.title, y, GOLD) + 6.0
	y = _wrapped(quest.about, y, MUTED) + 10.0
	var all := QuestData.steps(id)
	for i in all.size():
		if now == Quests.ACTIVE and i > Quests.step_index(id):
			break  # what comes later isn't given away
		for line: Array in lines(id, all[i].objectives, now == Quests.DONE):
			if line[0].is_empty():
				y = _wrapped("Any one of these:", y, MUTED) + 2.0
				continue
			var o: Dictionary = line[0]
			var is_done := Quests.is_objective_done(id, o.id)
			_tick(Vector2(DETAIL.position.x + 10.0 + line[1], y - 8.0), is_done)
			y = _wrapped(objective_text(id, o), y, Color(DONE, 0.8) if is_done else PALE, 16.0 + line[1])
			if not is_done and o.has("hint"):
				y = _wrapped(o.hint, y, Color(MUTED, 0.8), 16.0 + line[1])
			y += 4.0
	if now == Quests.READY:
		draw_texture(MapScreen.QUEST_MARKS.ready, Vector2(DETAIL.position.x + 8.0, y - 10.0))
		_wrapped("Go back to " + QuestData.npc_name(quest.hand_in), y, PALE, 16.0)
	elif now == Quests.DONE:
		_wrapped("Done.", y + 2.0, DONE)


func _tick(at: Vector2, on: bool) -> void:
	draw_rect(Rect2(at, Vector2(8, 8)), DONE if on else MUTED, false, 1.0)
	if on:
		draw_rect(Rect2(at + Vector2(2, 2), Vector2(4, 4)), DONE)


func _draw_thing(id: String) -> void:
	var gear := Quests.gear.has(id)
	var info := QuestData.equipment(id) if gear else QuestData.item(id)
	_picture = QuestData.icon(id)
	if _picture:
		draw_texture_rect(_picture, Rect2(DETAIL.position + Vector2(12, 14), Vector2(48, 48)), false)
	var y := _wrapped(info.name, DETAIL.position.y + 34.0, GOLD, 60.0)
	if gear:
		_wrapped("Equipment: " + info.slot, y + 2.0, MUTED, 60.0)
	_wrapped(info.about, DETAIL.position.y + 84.0, PALE)


## Text wrapped in the details' panel, its first line's baseline at `y`.
## Returns where the next would go.
func _wrapped(text: String, y: float, colour: Color, indent := 0.0) -> float:
	var letters := int((DETAIL.size.x - 20.0 - indent) / 8.0)
	var line := ""
	for word in text.split(" ") + PackedStringArray([""]):
		var longer := (line + " " + word).strip_edges()
		if word == "" or longer.length() > letters:
			draw_string(FONT, Vector2(DETAIL.position.x + 10.0 + indent, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, colour)
			y += 12.0
			line = word
		else:
			line = longer
	return y


func _centred(text: String, x: float, y: float, colour: Color, px := 8) -> void:
	draw_string(FONT, Vector2(roundf(x - text.length() * px / 2.0), y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, colour)
