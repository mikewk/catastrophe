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
var _eyes_row := false
var _cats: Array[Sprite2D] = []
var _faces: Array[Sprite2D] = []


func _init() -> void:
	hide()
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	ControlHints.changed.connect(queue_redraw)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for i in GameState.COATS.size():
		var cat := Sprite2D.new()
		cat.material = GameState.coat_materials[i]
		cat.scale = Vector2(2, 2)
		add_child(cat)
		_cats.append(cat)
		# A steady close-up stays readable during jumps and the hurt flash.
		var face := Sprite2D.new()
		var idle := GameState.COATS[i].get_frame_texture(&"idle", 0) as AtlasTexture
		var crop := AtlasTexture.new()
		crop.atlas = idle.atlas
		crop.region = Rect2(25, 19, 18, 16)
		face.texture = crop
		face.material = cat.material
		face.scale = Vector2(5, 5)
		add_child(face)
		_faces.append(face)


func open(menu: MenuList) -> void:
	_menu = menu
	menu.enabled = false
	menu.hide()
	section = 0
	_eyes_row = false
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
	_eyes_row = false
	GameState.select_coat(index)
	queue_redraw()


func _move(by: int) -> void:
	if _eyes_row:
		var keys := GameState.EYES.keys()
		var index := keys.find(GameState.eyes[GameState.coat])
		GameState.select_eyes(keys[wrapi(index + by, 0, keys.size())])
	else:
		_pick(int(by > 0))


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	ControlHints.observe(event)
	if event is InputEventJoypadMotion:
		if event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			if absf(event.axis_value) < 0.3:
				_stick = false
			elif not _stick and absf(event.axis_value) > 0.5:
				_stick = true
				if section == 0:
					if event.axis == JOY_AXIS_LEFT_Y:
						_eyes_row = event.axis_value > 0
					else:
						_move(1 if event.axis_value > 0 else -1)
	elif event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B):
		close()
	elif event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		_step(1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_Q, KEY_E]:
		_step(1 if event.keycode == KEY_E else -1)
	elif section == 0:
		if event.is_action_pressed(&"move_down") or event.is_action_pressed(&"ui_down"):
			_eyes_row = true
		elif event.is_action_pressed(&"move_up") or event.is_action_pressed(&"ui_up"):
			_eyes_row = false
		elif event.is_action_pressed(&"move_left") or event.is_action_pressed(&"ui_left"):
			_move(-1)
		elif event.is_action_pressed(&"move_right") or event.is_action_pressed(&"ui_right"):
			_move(1)
		elif event.is_action_pressed(&"jump") or event.is_action_pressed(&"ui_accept"):
			_move(1 if _eyes_row or GameState.coat == 0 else -1)
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction:
		get_viewport().set_input_as_handled()


func _card(i: int) -> Rect2:
	return Rect2(92 + 238 * i, 94, 218, 120)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var at: Vector2 = event.position - _offset()
		if BACK.has_point(at):
			close()
		elif at.y >= 45 and at.y < 90:
			if at.x >= 92 and at.x <= 548:
				section = int(at.x >= 320)
		elif section == 0:
			for j in GameState.EYES.size():
				if _swatch(j).has_point(at):
					_eyes_row = true
					GameState.select_eyes(GameState.EYES.keys()[j])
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
	_text(ControlHints.pick("Q", "LB", ""), 55, 71, MUTED)
	_text(ControlHints.pick("E", "RB", ""), 585, 71, MUTED)
	for i in _cats.size():
		_cats[i].visible = section == 0
		_faces[i].visible = section == 0
	if section == 0:
		for i in 2:
			_draw_cat(i)
		var choice := GameState.eyes[GameState.coat]
		_text("Eye color   " + choice, 320, 235, GOLD if _eyes_row else PALE)
		var j := 0
		for key in GameState.EYES:
			var box := _swatch(j).grow(-4)
			draw_rect(box, GameState.EYES[key][0])
			draw_rect(Rect2(box.position, Vector2(box.size.x, 16)), GameState.EYES[key][1])
			if key == choice:
				draw_rect(box.grow(3), GOLD if _eyes_row else PALE, false, 2)
				draw_rect(box.grow(1), Color("111629"), false, 1)
			j += 1
		_text(ControlHints.pick("Up / Down: row    Left / Right: change", "Left stick: choose row and change", "Tap a cat or eye color"), 320, 296, MUTED)
	else:
		var rows := [["Move", ControlHints.movement()], ["Jump", ControlHints.binding(&"jump")],
			["Scratch", ControlHints.binding(&"attack")], ["Special", ControlHints.binding(&"special")],
			["Sprint", ControlHints.binding(&"dash")], ["Pause", ControlHints.binding(&"pause")]]
		_text(ControlHints.pick("Keyboard", "Gamepad", "Touchscreen"), 320, 108, MUTED)
		for i in rows.size():
			_text(rows[i][0], 210, 134 + i * 27, GOLD)
			_text(rows[i][1], 410, 134 + i * 27)
	draw_rect(BACK, Color("303d5b"))
	_text(ControlHints.pick("Esc  Back", "B  Back", "Back"), 320, 328, GOLD)


func _swatch(i: int) -> Rect2:
	return Rect2(122 + i * 44, 243, 44, 36)


func _draw_cat(i: int) -> void:
	var rect := _card(i)
	var x := int(rect.get_center().x)
	var active := GameState.coat == i
	draw_rect(rect, Color("344361"))
	draw_rect(Rect2(rect.position.x, 185, rect.size.x, 29), Color("232e49"))
	draw_rect(rect, GOLD if active and not _eyes_row else Color("506284"), false, 2.0)
	_text(NAMES[i] + ("  [Selected]" if active else ""), x, 204, GOLD if active else PALE)
	_faces[i].position = _offset() + Vector2(x + 52, 140)
	_cats[i].position = _offset() + Vector2(x - 50, 150)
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
	_cats[i].texture = frames.get_frame_texture(pose, index)
