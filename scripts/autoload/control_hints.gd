extends Node
## Track real input independently of the on-screen controls and simulated actions.
signal changed

enum Scheme { KEYBOARD, GAMEPAD, TOUCH }
var _triggers := {}
var scheme := Scheme.KEYBOARD

const TOUCH_LABELS := {
	"move": "Joystick", "move_up": "Stick up", "jump": "Jump", "attack": "Scratch",
	"special": "Special", "dash": "Dash", "pause": "Pause",
}
const PAD_BUTTONS := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_START: "Start", JOY_BUTTON_BACK: "View", JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right",
}


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if GameState.touch_controls:
		scheme = Scheme.TOUCH
	elif not Input.get_connected_joypads().is_empty():
		scheme = Scheme.GAMEPAD
	GameState.debug_controls_changed.connect(func(_on: bool) -> void: changed.emit())


# Menus that consume events in _input also call observe before handling them.
func _input(event: InputEvent) -> void:
	observe(event)


func observe(event: InputEvent) -> void:
	if event is InputEventJoypadMotion and event.axis >= JOY_AXIS_TRIGGER_LEFT and not event.has_meta("held_trigger"):
		var id := Vector2i(event.device, event.axis)
		event.set_meta("held_trigger", _triggers.get(id, false))
		if event.axis_value < 0.25:
			_triggers.erase(id)
		elif event.axis_value >= 0.5:
			_triggers[id] = true
	var next := scheme
	if event is InputEventKey and event.pressed and not event.echo:
		next = Scheme.KEYBOARD
	elif event is InputEventJoypadButton and event.pressed:
		next = Scheme.GAMEPAD
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.2:
		next = Scheme.GAMEPAD
	elif (event is InputEventScreenTouch and event.pressed) or event is InputEventScreenDrag:
		next = Scheme.TOUCH
	if next != scheme:
		scheme = next
		changed.emit()


func pick(keyboard: String, gamepad: String, touch: String) -> String:
	return [keyboard, gamepad, touch][scheme]


# Read the live action map, including temporary debug overrides.
func binding(action: StringName, primary := false) -> String:
	if scheme == Scheme.TOUCH:
		return TOUCH_LABELS.get(action, "")
	var labels: PackedStringArray = []
	for event in InputMap.action_get_events(action):
		var label := ""
		if scheme == Scheme.KEYBOARD and event is InputEventKey:
			var code: Key = event.physical_keycode if event.physical_keycode else event.keycode
			label = OS.get_keycode_string(code)
			if code == KEY_ESCAPE:
				label = "Esc"
		elif scheme == Scheme.GAMEPAD:
			if event is InputEventJoypadButton:
				label = PAD_BUTTONS.get(event.button_index, "Button %d" % event.button_index)
			elif event is InputEventJoypadMotion:
				match event.axis:
					JOY_AXIS_TRIGGER_LEFT: label = "LT"
					JOY_AXIS_TRIGGER_RIGHT: label = "RT"
					JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y: label = "Left stick"
					JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y: label = "Right stick"
		if label != "" and not labels.has(label):
			labels.append(label)
			if primary:
				break
	if labels:
		return " / ".join(labels)
	return "Debug mode" if scheme == Scheme.GAMEPAD and GameState.debug_controls else "Unbound"


func movement() -> String:
	if scheme == Scheme.TOUCH:
		return TOUCH_LABELS.move
	var directions := []
	for action in [&"move_up", &"move_left", &"move_down", &"move_right"]:
		# Debug mode restores D-pad events after the analog axes.
		var label := binding(action)
		if label.begins_with("Left stick / D-pad "):
			label = label.trim_prefix("Left stick / ") + " / Left stick"
		directions.append(label)
	if directions == ["W / Up", "A / Left", "S / Down", "D / Right"]:
		return "WASD / Arrows"
	if directions == ["D-pad up / Left stick", "D-pad left / Left stick", "D-pad down / Left stick", "D-pad right / Left stick"]:
		return "Left stick / D-pad"
	if directions.count("Left stick") == 4:
		return "Left stick"
	return ", ".join(directions)


func ability(id: StringName) -> String:
	var needs: StringName = {&"dash": &"dash", &"dig": &"attack", &"pounce_slam": &"special"}.get(id, &"")
	if needs != &"" and binding(needs) == "Debug mode":
		return "Turn off debug controls with View"
	var jump := binding(&"jump", true)
	var press := pick("Press ", "Press ", "Tap ")
	match id:
		&"double_jump": return "%s again in mid-air" % (press + jump)
		&"dash": return "Hold " + binding(&"dash", true)
		&"wall_jump": return "%s while sliding down a wall" % (press + jump)
		&"wall_climb": return pick("Hold toward a wall and press " + binding(&"move_up", true), "Push the " + stick(false).to_lower() + " toward a wall and up", "Push the joystick toward a wall and up")
		&"pounce_slam": return "%s in mid-air" % (pick("Hold %s and press %s" % [binding(&"move_down", true), binding(&"special", true)],
				"Push the %s down and press %s" % [stick(false).to_lower(), binding(&"special", true)], "Push the joystick down and tap Special"))
		&"thick_coat": return "Brambles, stinging nettles and cacti don't hurt"
		&"dig": return "%s at a cardboard box" % (press + binding(&"attack", true))
	return ""


## How to lie down in a cat bed: up, whichever way that is.
func rest() -> String:
	return up_to("rest")


## What pressing up does here ("W: talk").
func up_to(what: String) -> String:
	return "%s: %s" % [pick(binding(&"move_up", true), stick(false) + " up", TOUCH_LABELS.move_up), what]


## How to open a cat bed's menu, asleep in it.
func bed_menu() -> String:
	return binding(&"special", true) + ": menu"


## The fast travel map's: choosing a bed, going there, and back.
func travel_help() -> String:
	if scheme == Scheme.TOUCH:
		return "Tap a bed to travel there"
	var way := stick(true)
	if scheme == Scheme.KEYBOARD:
		way = "%s %s %s %s" % [binding(&"nav_up", true), binding(&"nav_left", true), binding(&"nav_down", true), binding(&"nav_right", true)]
	return "%s: choose a bed    %s: travel    %s: back" % [way, binding(&"nav_ok", true), binding(&"nav_back", true)]


func room(template: String) -> String:
	var debug := pick(
		"F8 debug   F4 room   F1 unlock all   F2 remove all   F3 refill   {pause} pause\nF9 freeze enemies   F10 god mode   F11 hitboxes",
		"View debug   LB/RB room   RT clear + refill   R3 toggle abilities   {pause} pause\nB freeze enemies   X god mode   Y hitboxes",
		"Debug controls unavailable on touch")
	var basic := "Move: %s   Jump: %s   Scratch: %s (+up / +down in air)\nSpecial: %s (25 energy)   Down in air: Pounce   Sprinting: Dash attack\nSprint: hold %s (needs Dash)   Drop through platform: down + jump" % [
		movement(), binding(&"jump", true), binding(&"attack", true), binding(&"special", true), binding(&"dash", true)]
	if scheme == Scheme.GAMEPAD and GameState.debug_controls:
		basic = "Move: %s   Jump: %s   View restores gameplay bindings" % [stick(false), binding(&"jump", true)]
	return template.format({"debug": debug.replace("{pause}", binding(&"pause", true)), "basic": basic, "pause": binding(&"pause", true)})


func stick(menu: bool, opposite := false) -> String:
	return "Right stick" if Bindings.current[Bindings.PAD].sticks[int(menu)] != opposite else "Left stick"


func map_help() -> String:
	if scheme == Scheme.TOUCH:
		return "Drag: pan    Pinch: zoom"
	var pan := stick(true, true)
	if scheme == Scheme.KEYBOARD:
		pan = "%s %s %s %s" % [binding("nav_pan_up", true), binding("nav_pan_left", true),
				binding("nav_pan_down", true), binding("nav_pan_right", true)]
	return "%s: pan    %s / %s: zoom" % [pan, binding("nav_out", true), binding("nav_in", true)]
