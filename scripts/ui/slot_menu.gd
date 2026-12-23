class_name SlotMenu
extends Control
## The title screen's save slots, in place of its menu (which it hides, and
## brings back when it's done), worked the same way (MenuList). Continue
## lists the saved games, the last played first; New Game all the slots, the
## first empty one selected, and one with a game in it asks before that's
## replaced. Back (or B / Esc) goes back.

## A slot's been picked: to go on with its game, or start a new one in it.
signal picked(slot: int, resume: bool)

const TOP := 214.0
const GAP := 30.0

var heading: PixelText
var list: MenuList
var _title_menu: MenuList
var _resume := false
## The slots listed, in order (Back comes after them).
var _slots: Array[int] = []
## The slot whose game would be replaced, while it asks (0: it isn't).
var _asking := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func open(title_menu: MenuList, resume: bool) -> void:
	_title_menu = title_menu
	_title_menu.enabled = false
	_title_menu.hide()
	_resume = resume
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	show()
	_list_slots()


func close() -> void:
	hide()
	_clear()
	_title_menu.enabled = true
	_title_menu.show()


func is_asking() -> bool:
	return _asking > 0


func _list_slots(select := 0) -> void:
	_asking = 0
	_slots = Saves.used_slots()
	if not _resume:
		_slots.assign(range(1, Saves.SLOTS + 1))
	var at := 0
	if not _resume:
		for i in _slots.size():
			if Saves.read(_slots[i]).is_empty():
				at = i
				break
	if select > 0:
		at = maxi(_slots.find(select), 0)
	var rows := _slots.map(Saves.describe)
	_show("Continue which game?" if _resume else "Start in which slot?", rows + ["Back"], at)


func _ask(slot: int) -> void:
	_asking = slot
	_show("Replace the game in slot %d?" % slot, ["Keep it", "Replace it"], 0)


func _show(title: String, rows: Array, select: int) -> void:
	_clear()
	heading = PixelText.new(title, 8, Color(1, 1, 1, 0.9))
	add_child(heading)
	heading.position = Vector2(roundf((size.x - heading.size.x) / 2.0), TOP - 14.0)
	list = MenuList.new(rows, 16, GAP)
	add_child(list)
	list.position = Vector2(roundf((size.x - list.size.x) / 2.0), TOP)
	list.select(select)
	list.chosen.connect(_on_chosen)


func _clear() -> void:
	for node: Control in [heading, list]:
		if node != null:
			node.hide()  # gone at once: it's freed at the end of the frame
			node.queue_free()
	heading = null
	list = null


func _on_chosen(i: int) -> void:
	if _asking > 0:
		if i == 0:
			_list_slots(_asking)
		else:
			_pick(_asking)
	elif i >= _slots.size():
		close()
	elif not _resume and not Saves.read(_slots[i]).is_empty():
		_ask(_slots[i])
	else:
		_pick(_slots[i])


func _pick(slot: int) -> void:
	list.enabled = false
	picked.emit(slot, _resume)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or list == null or not list.enabled:
		return
	if Bindings.pressed(event, "nav_back"):
		get_viewport().set_input_as_handled()
		if _asking > 0:
			_list_slots(_asking)
		else:
			close()
