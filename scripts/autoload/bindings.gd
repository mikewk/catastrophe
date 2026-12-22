extends Node
## Saved controls are independent of temporary debug overrides. Negative pad
## codes are triggers. -1 is an empty slot (button A is zero).
const PATH := "user://bindings.cfg"
const KEYBOARD := 0
const PAD := 1
const TOUCH := 2
const EMPTY := -1
const LT := -2
const RT := -3
const DEVICES := ["Keyboard", "Gamepad", "Touchscreen"]
const CHARACTER := ["move_up","move_down","move_left","move_right","jump","attack","special","dash","pause","look_up","look_down","look_left","look_right"]
const MENU := ["nav_up","nav_down","nav_left","nav_right","nav_ok","nav_back","nav_prev","nav_next","nav_in","nav_out","nav_pan_up","nav_pan_down","nav_pan_left","nav_pan_right"]
const TITLES := {"jump":"Jump","attack":"Scratch","special":"Special","dash":"Sprint","pause":"Pause",
	"nav_ok":"OK / Select","nav_back":"Esc / Back","nav_prev":"Previous tab","nav_next":"Next tab",
	"nav_in":"Zoom in","nav_out":"Zoom out"}
const PROTECTED := ["nav_ok","nav_back"]
const DEFAULTS := {
	KEYBOARD: {
		"move_up":[KEY_W,KEY_UP],"move_down":[KEY_S,KEY_DOWN],"move_left":[KEY_A,KEY_LEFT],"move_right":[KEY_D,KEY_RIGHT],
		"jump":[KEY_SPACE,KEY_Z],"attack":[KEY_J,KEY_X],"special":[KEY_K,KEY_C],"dash":[KEY_SHIFT,KEY_L],"pause":[KEY_ESCAPE,EMPTY],
		"look_up":[KEY_KP_8,EMPTY],"look_down":[KEY_KP_2,EMPTY],"look_left":[KEY_KP_4,EMPTY],"look_right":[KEY_KP_6,EMPTY],
		"nav_up":[KEY_W,KEY_UP],"nav_down":[KEY_S,KEY_DOWN],"nav_left":[KEY_A,KEY_LEFT],"nav_right":[KEY_D,KEY_RIGHT],
		"nav_ok":[KEY_ENTER,KEY_SPACE],"nav_back":[KEY_ESCAPE,EMPTY],"nav_prev":[KEY_Q,EMPTY],"nav_next":[KEY_E,EMPTY],
		"nav_in":[KEY_EQUAL,KEY_KP_ADD],"nav_out":[KEY_MINUS,KEY_KP_SUBTRACT],
		"nav_pan_up":[KEY_I,EMPTY],"nav_pan_down":[KEY_K,EMPTY],"nav_pan_left":[KEY_J,EMPTY],"nav_pan_right":[KEY_L,EMPTY]},
	PAD: {
		"move_up":[JOY_BUTTON_DPAD_UP,EMPTY],"move_down":[JOY_BUTTON_DPAD_DOWN,EMPTY],
		"move_left":[JOY_BUTTON_DPAD_LEFT,EMPTY],"move_right":[JOY_BUTTON_DPAD_RIGHT,EMPTY],
		"jump":[JOY_BUTTON_A,EMPTY],"attack":[JOY_BUTTON_X,EMPTY],"special":[JOY_BUTTON_Y,EMPTY],
		"dash":[JOY_BUTTON_B,RT],"pause":[JOY_BUTTON_START,EMPTY],
		"nav_up":[JOY_BUTTON_DPAD_UP,EMPTY],"nav_down":[JOY_BUTTON_DPAD_DOWN,EMPTY],
		"nav_left":[JOY_BUTTON_DPAD_LEFT,EMPTY],"nav_right":[JOY_BUTTON_DPAD_RIGHT,EMPTY],
		"nav_ok":[JOY_BUTTON_A,EMPTY],"nav_back":[JOY_BUTTON_B,JOY_BUTTON_START],
		"nav_prev":[JOY_BUTTON_LEFT_SHOULDER,EMPTY],"nav_next":[JOY_BUTTON_RIGHT_SHOULDER,EMPTY],
		"nav_in":[RT,EMPTY],"nav_out":[LT,EMPTY],"sticks":[false,false]},
	TOUCH:[0,1,2,3], "button_size":0
}
var current := DEFAULTS.duplicate(true)


func _ready() -> void:
	# The automated suites exercise defaults without loading personal mappings.
	for arg in OS.get_cmdline_args():
		if arg.begins_with("res://tests/"):
			apply()
			return
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		var data = config.get_value("controls", "layout")
		if data is Dictionary and validate(data) == "":
			current = data
			current.get_or_add("button_size", 0)
	apply()


func title(action: String) -> String:
	return TITLES.get(action, action.trim_prefix("nav_").capitalize())


func label(device: int, code: int) -> String:
	if code == EMPTY:
		return "-"
	if device == PAD:
		if code == LT or code == RT:
			return "LT" if code == LT else "RT"
		return ControlHints.PAD_BUTTONS.get(code, "Button %d" % code)
	return "Esc" if code == KEY_ESCAPE else OS.get_keycode_string(code)


func allowed(device: int, code: int) -> bool:
	if device == KEYBOARD:
		return code > 0 and not (code >= KEY_F1 and code <= KEY_F12) and OS.get_keycode_string(code) != ""
	return code in [LT, RT] or (code >= 0 and code < JOY_BUTTON_MAX and code not in [JOY_BUTTON_BACK, JOY_BUTTON_GUIDE])


func assign(data: Dictionary, device: int, action: String, slot: int, code: int) -> String:
	if not allowed(device, code):
		return "Reserved input. Choose another."
	var page: Dictionary = data[device]
	if page[action][slot] == code:
		if slot == 1:
			page[action][1] = EMPTY
		return ""
	var warning := ""
	for other in (MENU if action in MENU else CHARACTER):
		if not page.has(other) or not page[other].has(code):
			continue
		if other in PROTECTED and (other != action or page[other][0] == code):
			return "Change %s first. %s is reserved." % [title(other), label(device, code)]
		var index: int = page[other].find(code)
		page[other][index] = EMPTY
		warning = "%s unbound from %s (%s)" % [label(device, code), title(other), "primary" if index == 0 else "secondary"]
	page[action][slot] = code
	return warning


func validate(data: Dictionary) -> String:
	for device in [KEYBOARD, PAD]:
		if not data.get(device) is Dictionary:
			return "Invalid device settings"
		for pool in [CHARACTER, MENU]:
			var used := {}
			for action in pool:
				if not DEFAULTS[device].has(action):
					continue
				var pair = data[device].get(action)
				if not pair is Array or pair.size() != 2 or pair[0] == EMPTY:
					return "%s / %s / %s needs a primary" % [DEVICES[device], "Menu" if pool == MENU else "Character", title(action)]
				for code in pair:
					if code == EMPTY:
						continue
					if not code is int or not allowed(device, code) or used.has(code):
						return "Invalid or duplicate binding for " + title(action)
					used[code] = true
	var sticks = data[PAD].get("sticks")
	if not sticks is Array or sticks.size() != 2 or not sticks[0] is bool or not sticks[1] is bool:
		return "Invalid stick assignments"
	var size_index = data.get("button_size", 0)
	if not size_index is int or size_index < 0 or size_index > 2:
		return "Invalid touch button size"
	var buttons = data.get(TOUCH)
	if not buttons is Array or buttons.size() != 4:
		return "Invalid touch layout"
	for i in 4:
		if not buttons.has(i):
			return "Invalid touch layout"
	return ""


func save(data: Dictionary, path := PATH) -> String:
	var error := validate(data)
	if error != "":
		return error
	var config := ConfigFile.new()
	config.set_value("controls", "layout", data)
	if config.save(path) != OK:
		return "Could not save controls"
	current = data.duplicate(true)
	apply()
	return ""


func _axis(action: String, axis: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = -1
	e.axis = axis
	e.axis_value = value
	InputMap.action_add_event(action, e)


func apply() -> void:
	var debug := GameState.debug_controls
	if debug:
		GameState.set_debug_controls(false)
	for action in CHARACTER + MENU:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.1 if action in ["nav_in","nav_out"] else 0.5)
		InputMap.action_erase_events(action)
		for device in [KEYBOARD, PAD]:
			for code in current[device].get(action, []):
				if code == EMPTY:
					continue
				if device == KEYBOARD:
					var key := InputEventKey.new()
					key.device = -1
					key.physical_keycode = code
					InputMap.action_add_event(action, key)
				elif code in [LT, RT]:
					_axis(action, JOY_AXIS_TRIGGER_LEFT if code == LT else JOY_AXIS_TRIGGER_RIGHT, 1.0)
				else:
					var button := InputEventJoypadButton.new()
					button.device = -1
					button.button_index = code
					InputMap.action_add_event(action, button)
	for prefix in ["move_", "look_", "nav_", "nav_pan_"]:
		var right: bool = current[PAD].sticks[int(prefix.begins_with("nav"))] != (prefix in ["look_", "nav_pan_"])
		var x := JOY_AXIS_RIGHT_X if right else JOY_AXIS_LEFT_X
		var y := JOY_AXIS_RIGHT_Y if right else JOY_AXIS_LEFT_Y
		_axis(prefix + "left", x, -1)
		_axis(prefix + "right", x, 1)
		_axis(prefix + "up", y, -1)
		_axis(prefix + "down", y, 1)
	if debug:
		GameState.set_debug_controls(true)
	ControlHints.changed.emit()


func nav_y() -> JoyAxis:
	return JOY_AXIS_RIGHT_Y if current[PAD].sticks[1] else JOY_AXIS_LEFT_Y


func pressed(event: InputEvent, action: String) -> bool:
	if event is InputEventJoypadMotion and event.axis >= JOY_AXIS_TRIGGER_LEFT:
		if event.get_meta("held_trigger", false):
			return false
	return event.is_action_pressed(action)
