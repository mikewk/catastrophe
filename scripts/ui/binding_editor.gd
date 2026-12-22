extends RefCounted
## Drawn in Options' 640x360 coordinate space. Rows -2 and -1 are the
## device and category bars. The row after the actions is the footer.
const VISIBLE_ROWS := 5
const SIZES := ["Small", "Medium", "Large"]
const DEVICES := [1, 0, 2]
const FOOTER := ["Save Bindings", "Cancel", "Defaults"]
const RED := Color("ff6969")
const GOLD := Color("ffda67")
const PALE := Color("e5edf9")
const MUTED := Color("9aaed2")
const PANEL := Color("202b46")
const FOCUS := Color("38496f")
var draft: Dictionary
var device := 0
var pool := 0
var row := -2
var col := 0
var top := 0
var selected := -1
var remaining := 0.0
var confirm := false
var discard := false
var message := ""
var error := false
var touch_available := false


func begin() -> void:
	draft = Bindings.current.duplicate(true)
	touch_available = GameState.touch_controls or DisplayServer.is_touchscreen_available()
	device = ControlHints.scheme
	if device == Bindings.TOUCH and not touch_available:
		device = Bindings.KEYBOARD
	pool = 0
	_reset_focus()


func _reset_focus() -> void:
	row = -2
	top = 0
	col = 0
	selected = -1
	remaining = 0
	confirm = false
	message = ""


func actions() -> Array:
	if device == Bindings.TOUCH:
		return [0,1,2,3,"size"]
	var list := []
	if device == Bindings.PAD:
		list.append("sticks")
	for action in (Bindings.MENU if pool else Bindings.CHARACTER):
		if draft[device].has(action):
			list.append(action)
	return list


func request_leave() -> bool:
	if draft == Bindings.current:
		return true
	confirm = true
	discard = false
	return false


func tick(delta: float) -> void:
	if remaining > 0:
		remaining = maxf(0, remaining - delta)
		if remaining == 0:
			message = "Capture timed out"
			error = false


func capture(event: InputEvent) -> void:
	var code := Bindings.EMPTY
	if device == Bindings.KEYBOARD and event is InputEventKey and event.pressed and not event.echo:
		code = event.physical_keycode if event.physical_keycode else event.keycode
	elif device == Bindings.PAD:
		if event is InputEventJoypadButton and event.pressed:
			code = event.button_index
		elif event is InputEventJoypadMotion and event.axis >= JOY_AXIS_TRIGGER_LEFT and event.axis_value > 0.6 and not event.get_meta("held_trigger", false):
			code = Bindings.LT if event.axis == JOY_AXIS_TRIGGER_LEFT else Bindings.RT
	if code == Bindings.EMPTY:
		return
	remaining = 0
	message = Bindings.assign(draft, device, actions()[row], col, code)
	error = message != ""


func move(dx: int, dy: int) -> void:
	if confirm:
		discard = not discard
		return
	message = ""
	var list := actions()
	if dy:
		if device == Bindings.TOUCH:
			var order := [-2,2,1,3,0,4,5]
			row = order[wrapi(order.find(row) + dy, 0, order.size())]
		else:
			row = wrapi(row + dy, -2, list.size() + 1)
		col = 0 if row < 0 or row == list.size() else mini(col, 1)
		if row >= 0 and row < list.size():
			top = clampi(top, row - VISIBLE_ROWS + 1, row)
			if list[row] == "sticks":
				col = 0
	elif row == -2:
		device = DEVICES[wrapi(DEVICES.find(device) + dx, 0, 3 if touch_available else 2)]
		_reset_focus()
	elif row == -1:
		pool = 1 - pool
		top = 0
	elif row == list.size():
		col = wrapi(col + dx, 0, 3)
	elif device == Bindings.TOUCH:
		if row == 4:
			draft.button_size = wrapi(draft.button_size + dx, 0, 3)
		else:
			row = wrapi(row + dx, 0, 4)
	elif list[row] != "sticks":
		col = 1 - col


func choose() -> bool:
	if confirm:
		confirm = false
		return discard
	var list := actions()
	message = ""
	if row < 0:
		move(0, 1)
	elif row == list.size():
		if col == 0:
			message = Bindings.save(draft)
			error = message != ""
			if not error:
				message = "Bindings saved"
		elif col == 1:
			return true
		else:
			draft[device] = Bindings.DEFAULTS[device].duplicate(true)
			if device == Bindings.TOUCH:
				draft.button_size = 0
			selected = -1
			message = "Defaults staged for " + Bindings.DEVICES[device]
			error = false
	elif device == Bindings.TOUCH:
		if row == 4:
			draft.button_size = wrapi(draft.button_size + 1, 0, 3)
		elif selected < 0:
			selected = row
		else:
			var old: int = draft[device][row]
			draft[device][row] = draft[device][selected]
			draft[device][selected] = old
			selected = -1
	elif list[row] == "sticks":
		draft[device].sticks[pool] = not draft[device].sticks[pool]
	else:
		remaining = 6
	return false


func _touch_center(i: int) -> Vector2:
	return Vector2(320, 200) + TouchControls.BUTTONS[i].at * Vector2(128, 57)


func scroll(step: int) -> void:
	if device == Bindings.TOUCH or remaining > 0 or confirm:
		return
	top = clampi(top + step, 0, actions().size() - VISIBLE_ROWS)
	row = top
	col = 0


func click(at: Vector2) -> bool:
	if remaining > 0:
		return false
	if confirm:
		if Rect2(164,190,312,36).has_point(at):
			discard = at.x > 320
			return choose()
		return false
	if at.x < 32 or at.x >= 608:
		return false
	message = ""
	if at.y >= 88 and at.y < 115:
		var next: int = DEVICES[int((at.x - 32) / 192)]
		if next != Bindings.TOUCH or touch_available:
			device = next
			_reset_focus()
	elif at.y >= 313 and at.y < 349:
		row = actions().size()
		col = int((at.x - 32) / 192)
		return choose()
	elif device == Bindings.TOUCH:
		if Rect2(500,148,108,120).has_point(at):
			row = 4
			draft.button_size = int((at.y - 148) / 40)
			return false
		for i in 4:
			if Rect2(_touch_center(i) - Vector2(56,25), Vector2(112,50)).has_point(at):
				row = i
				return choose()
	elif at.y >= 116 and at.y < 141:
		pool = int(at.x >= 320)
		row = -1
		top = 0
	elif at.y >= 159 and at.y < 289:
		row = top + int((at.y - 159) / 26)
		col = int(at.x >= 438 and actions()[row] != "sticks")
		return choose()
	elif at.x < 260 and at.y >= 141 and at.y < 159:
		scroll(-VISIBLE_ROWS if at.x < 146 else VISIBLE_ROWS)
	return false


func _box(view, rect: Rect2, text: String, focus: bool, active := false, color := PALE) -> void:
	view.draw_rect(rect.grow(-1), FOCUS if focus or active else PANEL)
	if focus:
		view.draw_rect(rect.grow(-1), GOLD, false, 1)
	var center := rect.get_center()
	view._text(text, int(center.x), int(center.y + 4), GOLD if focus else color)


func draw(view) -> void:
	for i in 3:
		var d: int = DEVICES[i]
		var disabled := d == Bindings.TOUCH and not touch_available
		_box(view, Rect2(32 + 192*i,88,192,27), Bindings.DEVICES[d], row == -2 and device == d,
				device == d, Color("66718a") if disabled else PALE)
	var list := actions()
	if device == Bindings.TOUCH:
		view._text("Button size", 554, 139, MUTED)
		for index in 3:
			var active: bool = index == draft.button_size
			_box(view, Rect2(500,148+40*index,108,40), SIZES[index], active and row == 4, active, GOLD if active else PALE)
		for i in 4:
			var c := _touch_center(i)
			var b: Dictionary = TouchControls.BUTTONS[draft[device][i]]
			_box(view, Rect2(c - Vector2(56,25),Vector2(112,50)), "", row == i, selected == i)
			TouchControls.draw_icon(view, b.icon, c - Vector2(0,7))
			view._text(ControlHints.TOUCH_LABELS[b.action], int(c.x), int(c.y + 17), GOLD if selected == i else PALE)
	else:
		for i in 2:
			_box(view, Rect2(32 + 288*i,116,288,25), ["Character","Menu"][i], row == -1 and pool == i, pool == i)
		_box(view, Rect2(32,141,55,18), "<", false, false, MUTED if top else Color("66718a"))
		view._text("%d-%d of %d" % [top+1, top+VISIBLE_ROWS, list.size()], 146, 154, MUTED)
		_box(view, Rect2(205,141,55,18), ">", false, false, MUTED if top+VISIBLE_ROWS < list.size() else Color("66718a"))
		view._text("Primary", 353, 154, MUTED)
		view._text("Secondary", 523, 154, MUTED)
		for i in VISIBLE_ROWS:
			var index := top + i
			var action: String = list[index]
			var y := 159 + i * 26
			if action == "sticks":
				var swap: bool = draft[device].sticks[pool]
				view._text("Swap sticks", 146, y+17, PALE)
				var roles := ["Move","Look"] if pool == 0 else ["Navigate","Pan"]
				_box(view, Rect2(268,y,340,26), "Left: %s   Right: %s" % [roles[int(swap)],roles[int(not swap)]], row == index)
				continue
			view._text(Bindings.title(action), 146, y+17, GOLD if row == index else PALE)
			for slot in 2:
				var code: int = draft[device][action][slot]
				var missing := slot == 0 and code == Bindings.EMPTY
				_box(view, Rect2(268+170*slot,y,170,26), "Unbound" if missing else Bindings.label(device,code),
						row == index and col == slot, false, RED if missing else PALE)
	var help := "Choose two buttons to swap" if device == Bindings.TOUCH else "Select a slot to bind. Repeat a secondary input to clear it."
	if remaining > 0:
		help = "Press a %s   (%ds)" % ["key" if device == 0 else "button or trigger", ceili(remaining)]
	view._text(message if message != "" else help, 320, 304, RED if error and message != "" else MUTED)
	for i in 3:
		_box(view, Rect2(32 + i*192,313,192,36), FOOTER[i], row == list.size() and col == i)
	if confirm:
		view.draw_rect(Rect2(0,0,640,360), Color(0,0,0,0.78))
		view.draw_rect(Rect2(120,132,400,110), PANEL)
		view._text("Discard all unsaved bindings?", 320, 169, GOLD)
		_box(view,Rect2(164,190,156,36),"Keep editing",not discard)
		_box(view,Rect2(320,190,156,36),"Discard",discard)
