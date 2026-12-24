class_name TouchControls
extends Control
## On-screen controls for touchscreens, shown in the game when
## touch is the active input on a phone or tablet.
##
## - A dynamic joystick: touch anywhere on the left half of the screen and
##   it appears under the thumb; sliding moves the cat (analog: move_left /
##   right / up / down at the stick's strength); letting go hides it again.
##   A faint one shows where it was last, as a hint.
## - Four buttons at the bottom right, laid out like a controller's: jump
##   (bottom), scratch (left), special (top) and dash (right; held to
##   sprint).
## - A pause button at the top right (the map; tap it again, or Continue,
##   to go back).
##
## While the game's paused (the map, a banner) only the pause button shows
## and the buttons let go; a thumb kept on the joystick picks up again
## afterwards. Crossing to another room doesn't count: everything held
## stays held, so the cat carries on. The menus (the title screen's, the
## map's) take taps as clicks.
##
## Left and right go by how far the stick's pushed (the cat's speed follows
## it: Player.move_scale); up and down only once it leans well that way.
## No debug controls yet.

const JOYSTICK_RADIUS := 30.0
const KNOB_RADIUS := 12.0
const DEAD_ZONE := 0.22
## How far the stick must lean one way before that way's action is pressed
## at all (so a mostly sideways push doesn't press up or down too).
const AXIS_THRESHOLD := 0.4
const BUTTON_RADIUS := 17.0
## Where the buttons sit: the middle of their diamond, from the bottom-right
## corner, and how far each is from it.
const BUTTON_CENTER := Vector2(62.0, 62.0)
const BUTTON_SPREAD := 32.0
const PAUSE_RADIUS := 13.0
const PAUSE_AT := Vector2(24.0, 24.0)  # from the top-right corner
## Touches nearer a button than this (beyond its edge) still press it.
const SLOP := 6.0

const BUTTONS := [
	{"action": &"jump", "at": Vector2(0, 1), "icon": "jump"},
	{"action": &"attack", "at": Vector2(-1, 0), "icon": "claw"},
	{"action": &"special", "at": Vector2(0, -1), "icon": "special"},
	{"action": &"dash", "at": Vector2(1, 0), "icon": "dash"},
]
const AXES := {
	&"move_left": Vector2.LEFT, &"move_right": Vector2.RIGHT,
	&"move_up": Vector2.UP, &"move_down": Vector2.DOWN,
}

const FILL := Color(1, 1, 1, 0.16)
const FILL_DOWN := Color(1.0, 0.87, 0.3, 0.45)
const RING := Color(1, 1, 1, 0.55)
const ICON := Color(1, 1, 1, 0.85)
const SHADOW := Color(0, 0, 0, 0.35)

## Web touch identifiers can use the full signed range, including -1.
## Only null means that a stick has no owner.
var look_touch: Variant = null
var look_origin := Vector2.ZERO
var look_center := Vector2.ZERO
var look_push := Vector2.ZERO
var stick_touch: Variant = null
var stick_center := Vector2.ZERO
var stick := Vector2.ZERO
## Touch index -> the action of the button it's holding.
var _held := {}
var _axes_down := {}
## The game that made these (its crossings don't count as pauses).
var game: Node
## Paused for something other than a crossing: the stick's actions are let
## go (a thumb on it is still followed) and the buttons don't work.
var _suspended := false


## Whether this looks like a phone or tablet: the web build on Android or
## iOS (Godot's web_android / web_ios feature tags, from the browser), an
## iPad (whose Safari says it's a Mac, but Macs have no touchscreen), or a
## native mobile build.
static func is_mobile() -> bool:
	if OS.has_feature("web_android") or OS.has_feature("web_ios"):
		return true
	if OS.has_feature("web_macos") and DisplayServer.is_touchscreen_available():
		return true
	return OS.has_feature("android") or OS.has_feature("ios")


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stick_center = _resting_stick()
	ControlHints.changed.connect(_sync_visibility)
	_sync_visibility()


func _sync_visibility() -> void:
	var active := GameState.touch_controls and ControlHints.scheme == ControlHints.Scheme.TOUCH
	if visible and not active:
		release_all()
	visible = active


func _resting_stick() -> Vector2:
	return Vector2(64.0, size.y - 64.0)


func button_scale() -> float:
	return 1.0 + 0.25 * Bindings.current.button_size


func button_center(i: int) -> Vector2:
	var b: Dictionary = BUTTONS[i]
	return Vector2(size.x, size.y) + (b.at * BUTTON_SPREAD - BUTTON_CENTER) * button_scale()


func pause_center() -> Vector2:
	return Vector2(size.x - PAUSE_AT.x, PAUSE_AT.y)


func _process(_delta: float) -> void:
	var crossing: bool = game != null and game.get(&"crossing") == true
	var suspended := get_tree().paused and not crossing
	if suspended and not _suspended:
		_suspended = true
		_end_look()
		_release_buttons()
		_set_axes()
	elif not suspended and _suspended:
		_suspended = false
		_set_axes()  # a thumb still on the stick carries on
	queue_redraw()


## Whether the game's paused for something other than a crossing.
func is_suspended() -> bool:
	return _suspended


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_inside_tree():
		release_all()


func _input(event: InputEvent) -> void:
	# This layer receives events before the autoload. Use the waking touch too.
	if event is InputEventScreenTouch and event.pressed:
		ControlHints.observe(event)
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			_touch_down(event.index, event.position)
		else:
			_touch_up(event.index)
	elif event is InputEventScreenDrag and event.index == look_touch:
		look_push = ((event.position - look_origin) / JOYSTICK_RADIUS).limit_length()
		var dead := InputMap.action_get_deadzone("look_right")
		game.player.camera.touch_look = look_push.normalized() * maxf(0, (look_push.length() - dead) / (1.0 - dead))
	elif event is InputEventScreenDrag and event.index == stick_touch:
		_move_stick(event.position)


func _touch_down(index: int, at: Vector2) -> void:
	if at.distance_to(pause_center()) <= PAUSE_RADIUS + SLOP:
		_tap(&"pause")
		return
	if _suspended:
		return  # the map's menu takes it, as a click
	for i in BUTTONS.size():
		if at.distance_to(button_center(i)) <= BUTTON_RADIUS * button_scale() + SLOP:
			var action: StringName = BUTTONS[Bindings.current[Bindings.TOUCH][i]].action
			_held[index] = action
			_send(action, true)
			return
	if at.x >= size.x / 2.0 and at.y < size.y / 2.0 and look_touch == null:
		look_touch = index
		look_origin = at
		var edge := Vector2.ONE * (JOYSTICK_RADIUS + 4)
		look_center = at.clamp(Vector2(size.x / 2.0, 0) + edge, Vector2(size.x, size.y / 2.0) - edge)
	elif at.x < size.x / 2.0 and stick_touch == null:
		stick_touch = index
		# Kept far enough in that the whole stick shows.
		stick_center = at.clamp(Vector2.ONE * (JOYSTICK_RADIUS + 4.0), size - Vector2.ONE * (JOYSTICK_RADIUS + 4.0))
		_move_stick(at)


func _end_look() -> void:
	if look_touch != null:
		look_touch = null
		look_push = Vector2.ZERO
		game.player.camera.release_touch_look()
		queue_redraw()


func _touch_up(index: int) -> void:
	if index == look_touch:
		_end_look()
	elif index == stick_touch:
		stick_touch = null
		stick = Vector2.ZERO
		_set_axes()
	elif _held.has(index):
		_send(_held[index], false)
		_held.erase(index)


func _move_stick(at: Vector2) -> void:
	var offset := (at - stick_center).limit_length(JOYSTICK_RADIUS)
	stick = offset / JOYSTICK_RADIUS
	_set_axes()


## The stick's push as the four move actions, each at its strength (past
## the dead zone; up and down only once leant past AXIS_THRESHOLD their
## way, left and right past the cat's own dead zone).
func _set_axes() -> void:
	var push := stick if stick.length() > DEAD_ZONE and not _suspended else Vector2.ZERO
	for action: StringName in AXES:
		var strength := maxf(push.dot(AXES[action]), 0.0)
		var horizontal: bool = AXES[action].y == 0.0
		if strength >= (Player.STICK_DEAD_ZONE if horizontal else AXIS_THRESHOLD):
			Input.action_press(action, clampf(strength, 0.0, 1.0))
			_axes_down[action] = true
		elif _axes_down.get(action, false):
			Input.action_release(action)
			_axes_down[action] = false


## Lets go of everything held: the stick and the buttons.
func release_all() -> void:
	_end_look()
	stick_touch = null
	stick = Vector2.ZERO
	_set_axes()
	_release_buttons()


func _release_buttons() -> void:
	for index in _held:
		_send(_held[index], false)
	_held.clear()


func is_held(action: StringName) -> bool:
	return _held.values().has(action)


func _tap(action: StringName) -> void:
	_send(action, true)
	_send(action, false)


## Presses or lets go of an action as an input event, so it reaches both
## what polls the actions (the cat) and what waits for events (pausing).
func _send(action: StringName, pressed: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = pressed
	e.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(e)


# --- Drawing -----------------------------------------------------------------------

func _draw() -> void:
	# (In a conversation, a tap anywhere goes on: no pause button then.)
	if not (game != null and game.hud != null and game.hud.dialogue.showing):
		_draw_pause()
	if _suspended:
		return
	# The joystick: bright under the thumb, faint where it last was.
	var live: bool = stick_touch != null
	var base_col := Color(FILL, FILL.a * (1.0 if live else 0.5))
	var ring_col := Color(RING, RING.a * (1.0 if live else 0.4))
	draw_circle(stick_center, JOYSTICK_RADIUS, base_col)
	_ring(stick_center, JOYSTICK_RADIUS, ring_col)
	var knob := stick_center + stick * JOYSTICK_RADIUS
	draw_circle(knob + Vector2(0, 1), KNOB_RADIUS, SHADOW)
	draw_circle(knob, KNOB_RADIUS, Color(1, 1, 1, 0.5 if live else 0.25))
	if look_touch != null:
		draw_circle(look_center, JOYSTICK_RADIUS, FILL)
		_ring(look_center, JOYSTICK_RADIUS, RING)
		draw_circle(look_center + look_push * JOYSTICK_RADIUS, KNOB_RADIUS, RING)
	# The buttons.
	for i in BUTTONS.size():
		draw_set_transform(button_center(i), 0, Vector2.ONE * button_scale())
		var c := Vector2.ZERO
		var down := is_held(BUTTONS[Bindings.current[Bindings.TOUCH][i]].action)
		draw_circle(c + Vector2(0, 1), BUTTON_RADIUS, SHADOW)
		draw_circle(c, BUTTON_RADIUS, FILL_DOWN if down else FILL)
		_ring(c, BUTTON_RADIUS, RING)
		draw_icon(self, BUTTONS[Bindings.current[Bindings.TOUCH][i]].icon, c)


func _draw_pause() -> void:
	var c := pause_center()
	draw_circle(c, PAUSE_RADIUS, FILL)
	_ring(c, PAUSE_RADIUS, RING)
	if _suspended:
		# A play triangle: tap to go back.
		draw_colored_polygon(PackedVector2Array([c + Vector2(-3, -5), c + Vector2(5, 0), c + Vector2(-3, 5)]), ICON)
	else:
		draw_rect(Rect2(c + Vector2(-5, -5), Vector2(3, 10)), ICON)
		draw_rect(Rect2(c + Vector2(2, -5), Vector2(3, 10)), ICON)


func _ring(c: Vector2, r: float, color: Color) -> void:
	draw_arc(c, r, 0.0, TAU, 32, color, 1.5, true)


## Simple pixel icons for the buttons.
static func draw_icon(canvas: CanvasItem, kind: String, c: Vector2) -> void:
	match kind:
		"jump":  # an arrow up
			canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(6, -1), c + Vector2(-6, -1)]), ICON)
			canvas.draw_rect(Rect2(c + Vector2(-2, -1), Vector2(4, 7)), ICON)
		"claw":  # three claw marks
			for k in 3:
				var x := -5.0 + k * 5.0
				canvas.draw_line(c + Vector2(x - 2, 6), c + Vector2(x + 2, -6), ICON, 2.0)
		"special":  # a star of energy
			var pts := PackedVector2Array()
			for k in 10:
				var r := 7.0 if k % 2 == 0 else 3.0
				pts.append(c + Vector2.from_angle(-PI / 2.0 + k * PI / 5.0) * r)
			canvas.draw_colored_polygon(pts, ICON)
		"dash":  # two chevrons
			for k in 2:
				var x := -4.0 + k * 5.0
				canvas.draw_polyline(PackedVector2Array([c + Vector2(x - 2, -5), c + Vector2(x + 3, 0), c + Vector2(x - 2, 5)]), ICON, 2.0)
