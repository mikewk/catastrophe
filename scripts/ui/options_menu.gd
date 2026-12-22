class_name OptionsMenu
extends Control
## Shared title and pause overlay. Both previews sample the same clock.
const FONT := preload("res://assets/fonts/PressStart2P.ttf")
const GOLD := Color("ffda67")
const PALE := Color("e5edf9")
const MUTED := Color("a5b5d4")
const SECTIONS := ["Appearance", "Controls"]
const NAMES := ["Ginger", "Tuxedo"]
const POSES := [&"idle", &"walk", &"run", &"jump", &"running_jump", &"attack", &"attack_up", &"attack_down", &"hurt"]
const BACK := Rect2(250, 303, 140, 38)
var section := 0
var _menu: MenuList
var _time := 0.0
var _stick := false


func _init() -> void:
	hide()
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func open(menu: MenuList) -> void:
	_menu = menu
	menu.enabled = false
	menu.hide()
	section = 0
	_time = 0.0
	_stick = false
	show()
	queue_redraw()


func close() -> void:
	hide()
	_menu.enabled = true
	_menu.show()


func _process(delta: float) -> void:
	if is_visible_in_tree() and section == 0:
		_time += delta
		queue_redraw()


func _step(by: int) -> void:
	section = wrapi(section + by, 0, SECTIONS.size())
	queue_redraw()


func _pick(index: int) -> void:
	GameState.select_coat(index)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_LEFT_X:
			if absf(event.axis_value) < 0.3:
				_stick = false
			elif not _stick and absf(event.axis_value) > 0.5:
				_stick = true
				if section == 0:
					_pick(int(event.axis_value > 0))
	elif event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B):
		close()
	elif event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		_step(1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_Q, KEY_E]:
		_step(1 if event.keycode == KEY_E else -1)
	elif section == 0:
		if event.is_action_pressed(&"move_left") or event.is_action_pressed(&"ui_left"):
			_pick(0)
		elif event.is_action_pressed(&"move_right") or event.is_action_pressed(&"ui_right"):
			_pick(1)
		elif event.is_action_pressed(&"jump") or event.is_action_pressed(&"ui_accept"):
			_pick(1 - GameState.coat)
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction:
		get_viewport().set_input_as_handled()


func _card(i: int) -> Rect2:
	return Rect2(92 + 238 * i, 105, 218, 156)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var at: Vector2 = event.position - _offset()
		if BACK.has_point(at):
			close()
		elif at.y >= 45 and at.y < 90:
			if at.x >= 92 and at.x <= 548:
				section = int(at.x >= 320)
		elif section == 0:
			for i in 2:
				if _card(i).has_point(at):
					_pick(i)
		queue_redraw()
		accept_event()


func _offset() -> Vector2:
	return ((size - Vector2(640, 360)) / 2).round()


func _text(label: String, x: int, y: int, color := PALE, px := 8) -> void:
	draw_string(FONT, Vector2(x - label.length() * px / 2.0, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("111629"))
	draw_set_transform(_offset())
	_text("OPTIONS", 320, 34, PALE, 16)
	for i in SECTIONS.size():
		var tab := Rect2(92 + 228 * i, 49, 228, 34)
		draw_rect(tab, Color("303d5b") if section == i else Color("1d263f"))
		_text(SECTIONS[i], 206 + 228 * i, 71, GOLD if section == i else MUTED)
		if section == i:
			draw_rect(Rect2(tab.position.x, 81, 228, 2), GOLD)
	_text("LB / Q", 55, 71, MUTED)
	_text("RB / E", 585, 71, MUTED)
	if section == 0:
		for i in 2:
			_draw_cat(i)
		_text("Left / Right or tap a cat to switch", 320, 286, MUTED)
	else:
		var rows := [["Move", "Left stick / D-pad", "WASD / Arrows"], ["Jump", "A", "Space / Z"], ["Scratch", "X", "J / X"], ["Special", "Y", "K / C"], ["Sprint", "B / RT", "Shift / L"], ["Pause", "Start", "Esc"]]
		for i in rows.size():
			for j in 3:
				_text(rows[i][j], 152 + 168 * j, 121 + i * 29, GOLD if j == 0 else PALE)
	draw_rect(BACK, Color("303d5b"))
	_text("Back", 320, 328, GOLD)


func _draw_cat(i: int) -> void:
	var rect := _card(i)
	var x := int(rect.get_center().x)
	var active := GameState.coat == i
	draw_rect(rect, Color("344361"))
	draw_rect(Rect2(rect.position.x, 216, rect.size.x, 45), Color("232e49"))
	draw_rect(rect, GOLD if active else Color("506284"), false, 2.0)
	_text(NAMES[i], x, 236, GOLD if active else PALE)
	if active:
		_text("Selected", x, 252, GOLD)
	var frames: SpriteFrames = GameState.COATS[i]
	var pose: StringName = POSES[int(_time / 1.5) % POSES.size()]
	var t := fmod(_time, 1.5)
	var count := frames.get_frame_count(pose)
	var index := int(t * frames.get_animation_speed(pose)) % count
	if pose in [&"jump", &"running_jump"]:
		index = int(t * 2.0)
	elif not frames.get_animation_loop(pose):
		index = int(t * 8.0)
		if index >= count:
			pose = &"idle"
			index = 0
	var texture := frames.get_frame_texture(pose, index)
	draw_texture_rect(texture, Rect2(x - 120, 70, 240, 192), false)
