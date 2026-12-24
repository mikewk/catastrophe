class_name OptionsMenu
extends Control
## Shared title and pause overlay. Both previews sample the same clock.
const FONT := preload("res://assets/fonts/PressStart2P.ttf")
const GOLD := Color("ffda67")
const PALE := Color("e5edf9")
const MUTED := Color("a5b5d4")
const SECTIONS := ["Appearance", "Controls"]
const NAMES := ["Sam", "Rosie"]
const POSES := [&"idle", &"walk", &"run", &"wall_climb", &"wall_hang", &"wall_sprint", &"wall_slide", &"ladder_climb", &"jump", &"running_jump", &"attack", &"attack_up", &"attack_down", &"hurt", &"curl", &"sleep"]
signal begin_adventure(slot: int)

var new_slot := 0
const START := Rect2(402, 303, 148, 38)
const BACK := Rect2(250, 303, 140, 38)
var editor := preload("res://scripts/ui/binding_editor.gd").new()
var _leave_section := false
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


func _begin() -> void:
	var slot := new_slot
	close()
	begin_adventure.emit(slot)


func close() -> void:
	new_slot = 0
	hide()
	_menu.enabled = true
	_menu.show()


func _process(delta: float) -> void:
	if is_visible_in_tree() and section == 1 and editor.remaining > 0:
		editor.tick(delta)
		queue_redraw()
	if is_visible_in_tree() and section == 0:
		_time += delta
		queue_redraw()


func _step(by: int) -> void:
	if section == 1:
		_leave(true)
		return
	section = wrapi(section + by, 0, SECTIONS.size())
	editor.begin()
	queue_redraw()


func _leave(tab: bool) -> void:
	_leave_section = tab
	if section == 0 or editor.request_leave():
		_finish()
	queue_redraw()


func _finish() -> void:
	if _leave_section:
		section = 0
	else:
		close()
	_leave_section = false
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
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	queue_redraw()
	if section == 1 and editor.remaining > 0:
		editor.capture(event)
		return
	var dx := 0
	var dy := 0
	if event is InputEventJoypadMotion and event.axis < JOY_AXIS_TRIGGER_LEFT:
		var y := Bindings.nav_y()
		if event.axis in [y - 1,y]:
			if absf(event.axis_value) < 0.3:
				_stick = false
			elif not _stick and absf(event.axis_value) > 0.5:
				_stick = true
				if event.axis == y:
					dy = int(signf(event.axis_value))
				else:
					dx = int(signf(event.axis_value))
	elif Bindings.pressed(event,"nav_back") or (event is InputEventAction and event.is_action_pressed("pause")):
		if section == 1 and editor.confirm:
			editor.confirm = false
			_leave_section = false
		else:
			_leave(false)
		return
	elif Bindings.pressed(event,"nav_prev") or Bindings.pressed(event,"nav_next"):
		if section == 0 or not editor.confirm:
			_step(1 if Bindings.pressed(event,"nav_next") else -1)
		return
	elif Bindings.pressed(event,"nav_ok"):
		if section == 0 and new_slot > 0:
			_begin()
		elif section == 0:
			_move(1 if _eyes_row or GameState.coat == 0 else -1)
		else:
			var confirming := editor.confirm
			if editor.choose():
				_finish()
			elif confirming and not editor.confirm:
				_leave_section = false
		return
	else:
		dx = int(Bindings.pressed(event,"nav_right")) - int(Bindings.pressed(event,"nav_left"))
		dy = int(Bindings.pressed(event,"nav_down")) - int(Bindings.pressed(event,"nav_up"))
	if dx or dy:
		if section == 1:
			editor.move(dx, dy)
		elif dy:
			_eyes_row = dy > 0
		else:
			_move(dx)


func _card(i: int) -> Rect2:
	return Rect2(92 + 238 * i, 94, 218, 120)


func _gui_input(event: InputEvent) -> void:
	if section == 1 and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		editor.scroll(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		queue_redraw()
		accept_event()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var at: Vector2 = event.position - _offset()
		if section == 1 and (editor.confirm or at.y >= 88):
			var confirming := editor.confirm
			if editor.click(at):
				_finish()
			elif confirming and not editor.confirm:
				_leave_section = false
		elif section == 0 and new_slot > 0 and START.has_point(at):
			_begin()
		elif section == 0 and BACK.has_point(at):
			close()
		elif at.y >= 45 and at.y < 88:
			if at.x >= 92 and at.x <= 548 and section != int(at.x >= 320) and editor.remaining <= 0:
				_step(1)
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
	if x in [55,585] and label.length() > 12:
		label = label.left(11) + "."
	draw_string(FONT, Vector2(x - label.length() * px / 2.0, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("111629"))
	draw_set_transform(_offset())
	_text("CHOOSE YOUR CAT" if new_slot else "OPTIONS", 320, 34, PALE, 16)
	for i in SECTIONS.size():
		var tab := Rect2(92 + 228 * i, 49, 228, 34)
		draw_rect(tab, Color("303d5b") if section == i else Color("1d263f"))
		_text(SECTIONS[i], 206 + 228 * i, 71, GOLD if section == i else MUTED)
		if section == i:
			draw_rect(Rect2(tab.position.x, 81, 228, 2), GOLD)
	_text(ControlHints.binding("nav_prev", true), 55, 71, MUTED)
	_text(ControlHints.binding("nav_next", true), 585, 71, MUTED)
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
		_text(ControlHints.pick("%s / %s: row    %s / %s: change" % [ControlHints.binding("nav_up",true),ControlHints.binding("nav_down",true),ControlHints.binding("nav_left",true),ControlHints.binding("nav_right",true)], ControlHints.stick(true) + ": choose row and change", "Tap a cat or eye color"), 320, 296, MUTED)
		if new_slot:
			draw_rect(START, Color("275653"))
			_text((ControlHints.binding("nav_ok", true) + "  Start").strip_edges(), 476, 328, GOLD)
		draw_rect(BACK, Color("303d5b"))
		_text((ControlHints.binding("nav_back", true) + "  Back").strip_edges(), 320, 328, GOLD)
	else:
		editor.draw(self)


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
	# Allow three seconds for the longer wall hang, ladder and sleep loops.
	var t := fmod(_time, 1.5 * (POSES.size() + 3))
	var pose: StringName = POSES[0]
	for candidate in POSES:
		pose = candidate
		var duration := 3.0 if pose in [&"wall_hang", &"ladder_climb", &"sleep"] else 1.5
		if t < duration:
			break
		t -= duration
	var count := frames.get_frame_count(pose)
	var speed := frames.get_animation_speed(pose)
	if pose == &"wall_sprint":
		speed *= 156.0 / 90.0
	var index := int(t * speed) % count
	if pose == &"wall_hang" and t >= 1.0 and t < 1.0 + Player.TRAP_TUG_TIME:
		pose = &"wall_strain"
		index = 0 if t < 1.0 + Player.TRAP_TUG_TIME * 0.5 else 1
	elif pose in [&"jump", &"running_jump"]:
		index = int(t * 2.0)
	elif pose == &"curl":
		index = mini(int(t * 4.0), count - 1)  # down, and into the sleep loop
	elif not frames.get_animation_loop(pose):
		index = int(t * 8.0)
		if index >= count:
			pose = &"idle"
			index = 0
	_cats[i].texture = frames.get_frame_texture(pose, index)
