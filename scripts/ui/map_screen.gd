class_name MapScreen
extends Control
## The map, shown while the game's paused, drawn from the world grid
## (WorldData): every room the cat has been in (GameState.visited_rooms) is
## a box of its own at its place on the grid, in its zone's colour and
## outlined, with a gap where each portal is, and each link between two
## portals is a line from one gap to the other. A portal into a room not yet
## visited shows as a short stub. The room the cat's in is brighter, with
## the cat blinking at the same relative spot in its box. With the debug
## controls on, rooms not yet visited show too, faintly.
##
## Opens centred on the cat. The right stick, I / J / K / L or dragging with
## the mouse pan; LT / RT, - / + or the mouse wheel zoom. On a touchscreen,
## one finger drags it and two pinch to zoom (only touches begun on the map:
## a thumb still on the joystick from before doesn't move it). At the bottom, a
## small menu (a MenuList, the title screen's controls): Continue, or Exit
## to the title screen.

signal continue_chosen
signal exit_chosen

const FONT := preload("res://assets/fonts/PressStart2P.ttf")
## Pixels per world cell at each zoom step.
const ZOOMS := [8.0, 12.0, 16.0, 24.0, 32.0]
const START_ZOOM := 3
## Panning speed, in screen pixels a second.
const PAN_SPEED := 220.0
const ZONE_COLORS := {
	"alley": Color("8a8d94"), "basement": Color("9c7a55"), "sewer": Color("4f9a8c"),
	"house": Color("c98a8f"), "barn": Color("c0563f"), "rooftop": Color("8b77b8"),
	"park": Color("74b05a"), "dark_forest": Color("4d63a8"),
}
const ZONE_NAMES := {
	"alley": "Alley", "basement": "Basement", "sewer": "Sewer", "house": "House",
	"barn": "Barn", "rooftop": "Rooftop", "park": "Park", "dark_forest": "Dark Forest",
}
const BACKDROP := Color(0.03, 0.02, 0.06, 0.9)
const OUTLINE := Color(0.95, 0.92, 0.85)
const CAT := Color(1.0, 0.62, 0.22)
const LINK := Color(0.95, 0.92, 0.85, 0.75)

## The game whose rooms and cat it shows.
var game: Node
var zoom := START_ZOOM
## The world point (in cells) at the middle of the screen.
var center := Vector2.ZERO
var menu: MenuList
var _time := 0.0
var _trigger_down := {}
var _dragging := false
## Touches begun while the map's open (index -> where): one pans, two pinch.
var _touches := {}
## The fingers' distance when the zoom last changed (pinching).
var _pinch_ref := 0.0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu = MenuList.new(["Continue", "Exit"], 8, 16.0)
	add_child(menu)
	menu.chosen.connect(func(i: int) -> void:
			if i == 0:
				continue_chosen.emit()
			else:
				exit_chosen.emit())
	resized.connect(_place_menu)
	_place_menu()


func _place_menu() -> void:
	if menu:
		menu.position = Vector2(roundf((size.x - menu.size.x) / 2.0), size.y - menu.size.y - 6.0)


## Shows the map centred on the cat.
func open() -> void:
	zoom = START_ZOOM
	_dragging = false
	_touches.clear()
	menu.select(0)
	_place_menu()
	var at: Variant = cat_world()
	if at != null:
		center = at
	visible = true
	_time = 0.0
	queue_redraw()


func close() -> void:
	visible = false
	_dragging = false
	_touches.clear()


## Where the cat is on the world grid (in cells), or null if its room isn't
## in the world: the same relative spot in its room's box as in the room.
func cat_world() -> Variant:
	if game == null or game.current_room_id == "":
		return null
	var r := WorldData.rect(game.current_room_id)
	var bounds: Rect2 = game.current_room.get_bounds()
	var local: Vector2 = game.player.global_position + Vector2(0.0, -Player.BODY_HEIGHT / 2.0) - bounds.position
	var share := (local / bounds.size).clamp(Vector2.ZERO, Vector2.ONE)
	return Vector2(r.position) + share * Vector2(r.size)


func scale_px() -> float:
	return ZOOMS[zoom]


## A world point (cells) on the screen.
func to_screen(world: Vector2) -> Vector2:
	return (size / 2.0 + (world - center) * scale_px()).round()


func zoom_by(step: int) -> void:
	zoom = clampi(zoom + step, 0, ZOOMS.size() - 1)
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	# The right stick, or I / J / K / L (up / down are the menu's).
	var pan := Vector2(Input.get_axis(&"look_left", &"look_right"), Input.get_axis(&"look_up", &"look_down"))
	pan += Vector2(float(Input.is_physical_key_pressed(KEY_L)) - float(Input.is_physical_key_pressed(KEY_J)),
			float(Input.is_physical_key_pressed(KEY_K)) - float(Input.is_physical_key_pressed(KEY_I)))
	if pan != Vector2.ZERO:
		center += pan * PAN_SPEED * delta / scale_px()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
		_pinch_ref = _pinch_distance()
		return  # a tap on Continue / Exit still reaches the menu, as a click
	if event is InputEventScreenDrag:
		if _touches.has(event.index):
			_touch_moved(event.index, event.position)
		return
	var step := 0
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_EQUAL, KEY_KP_ADD:
				step = 1
			KEY_MINUS, KEY_KP_SUBTRACT:
				step = -1
	elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		var down: bool = _trigger_down.get(event.axis, false)
		if event.axis_value > 0.6 and not down:
			_trigger_down[event.axis] = true
			step = 1 if event.axis == JOY_AXIS_TRIGGER_RIGHT else -1
		elif event.axis_value < 0.3:
			_trigger_down[event.axis] = false
	if step != 0:
		zoom_by(step)
		get_viewport().set_input_as_handled()


## One finger on the map drags it; two pinch to zoom (about the point
## between them, which stays put) and drag it along with their middle.
func _touch_moved(index: int, at: Vector2) -> void:
	var fingers := _touches.keys()
	if fingers.size() == 1:
		center -= (at - _touches[index]) / scale_px()
		_touches[index] = at
	else:
		var a: int = fingers[0]
		var b: int = fingers[1]
		var old_mid: Vector2 = (_touches[a] + _touches[b]) / 2.0
		_touches[index] = at
		var mid: Vector2 = (_touches[a] + _touches[b]) / 2.0
		center -= (mid - old_mid) / scale_px()
		var dist := _pinch_distance()
		if _pinch_ref > 0.0:
			# A step in or out each time the fingers spread (or close) by the
			# ratio between zoom steps, so the map keeps up with them.
			while zoom < ZOOMS.size() - 1 and dist / _pinch_ref >= ZOOMS[zoom + 1] / ZOOMS[zoom]:
				_pinch_ref *= ZOOMS[zoom + 1] / ZOOMS[zoom]
				_zoom_about(1, mid)
			while zoom > 0 and dist / _pinch_ref <= ZOOMS[zoom - 1] / ZOOMS[zoom]:
				_pinch_ref *= ZOOMS[zoom - 1] / ZOOMS[zoom]
				_zoom_about(-1, mid)
			# At either end of the zoom, the fingers going further that way
			# don't build up: turning back zooms straight away.
			if (zoom == ZOOMS.size() - 1 and dist > _pinch_ref) or (zoom == 0 and dist < _pinch_ref):
				_pinch_ref = dist
	queue_redraw()


func _pinch_distance() -> float:
	var fingers := _touches.keys()
	if fingers.size() < 2:
		return 0.0
	return (_touches[fingers[0]] as Vector2).distance_to(_touches[fingers[1]])


## Zooms a step, keeping the world point under `at` (screen) where it is.
func _zoom_about(step: int, at: Vector2) -> void:
	var world := center + (at - size / 2.0) / scale_px()
	zoom_by(step)
	center = world - (at - size / 2.0) / scale_px()


## The mouse over the map: the wheel zooms, dragging pans. Mice made up from
## touches don't count (the touches are followed themselves, above).
func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION and (event is InputEventMouseButton or event is InputEventMouseMotion):
		accept_event()
		return
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(1)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(-1)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		center -= event.relative / scale_px()
		queue_redraw()
		accept_event()


## Rooms shown on the map: visited ones (and, with the debug controls on,
## the rest).
func shown_rooms() -> Array:
	var out := []
	for id: String in WorldData.rooms():
		if GameState.visited_rooms.has(id) or GameState.debug_controls:
			out.append(id)
	return out


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKDROP)
	var here: String = game.current_room_id if game else ""
	var s := scale_px()
	var width := maxf(1.0, roundf(s / 8.0))
	var shown := shown_rooms()
	# The links first, under the boxes: a line from each portal to its
	# target (once each), or a stub out of it if that room isn't shown.
	for id: String in shown:
		var ps := WorldData.portals(id)
		for pid: String in ps:
			var to := WorldData.target(id, pid)
			var from := to_screen(WorldData.portal_point(id, pid))
			if to.is_empty():
				continue
			var fade := 1.0 if GameState.visited_rooms.has(id) else 0.3
			if shown.has(to[0]):
				if id + ":" + pid > String(to[0]) + ":" + String(to[1]):
					continue  # drawn from the other end
				var end := to_screen(WorldData.portal_point(to[0], to[1]))
				draw_line(from, end, Color(LINK, LINK.a * fade), width)
			else:
				var out: Vector2 = {"N": Vector2.UP, "S": Vector2.DOWN, "W": Vector2.LEFT, "E": Vector2.RIGHT}[ps[pid].side]
				draw_line(from, from + out * s * 0.6, Color(LINK, LINK.a * fade), width)
	for id: String in shown:
		var r := WorldData.rect(id)
		var info := WorldData.room(id)
		var visited := GameState.visited_rooms.has(id)
		var tl := to_screen(Vector2(r.position))
		var br := to_screen(Vector2(r.end))
		var box := Rect2(tl, br - tl)
		var col: Color = ZONE_COLORS.get(info.get("zone", ""), Color.GRAY)
		var fill := col.darkened(0.15 if id == here else 0.45)
		var line := OUTLINE
		if not visited:
			fill = Color(col, 0.18)
			line = Color(OUTLINE, 0.3)
		draw_rect(box, fill)
		_draw_outline(id, box, line, width)
	if here != "":
		var at: Variant = cat_world()
		if at != null and fmod(_time, 0.8) < 0.55:
			var p := to_screen(at)
			var d := maxf(3.0, roundf(s / 4.0))
			draw_rect(Rect2(p - Vector2(d, d) / 2.0 - Vector2.ONE, Vector2(d, d) + Vector2(2, 2)), Color.BLACK)
			draw_rect(Rect2(p - Vector2(d, d) / 2.0, Vector2(d, d)), CAT)
	# The title (the zone the cat's in) and the controls.
	var title := "MAP"
	if here != "":
		title = ZONE_NAMES.get(WorldData.room(here).get("zone", ""), "MAP").to_upper()
	_text(title, Vector2(size.x / 2.0, 22.0), 16, OUTLINE)
	if here == "":
		_text("No map of this room", size / 2.0, 8, OUTLINE)
	var help := "Drag: pan    Pinch: zoom" if GameState.touch_controls else "Right stick / IJKL: pan    LT / RT, - / +: zoom"
	_text(help, Vector2(size.x / 2.0, 40.0), 8, Color(OUTLINE, 0.7))


## A room's box outline, with a gap at each portal (its span on the edge,
## narrowed a little so the corners stay closed).
func _draw_outline(id: String, box: Rect2, color: Color, width: float) -> void:
	var r := WorldData.rect(id)
	var s := scale_px()
	var gaps := {"N": [], "S": [], "W": [], "E": []}
	var ps := WorldData.portals(id)
	for pid: String in ps:
		var p: Dictionary = ps[pid]
		var mid := (float(p.world[0]) + float(p.world[1])) / 2.0
		var half := minf(0.3, (float(p.world[1]) - float(p.world[0])) / 2.0 - 0.1)
		gaps[p.side].append([mid - half, mid + half])
	var sides := {
		"N": [box.position, Vector2.RIGHT, r.size.x],
		"S": [box.position + Vector2(0, box.size.y - width), Vector2.RIGHT, r.size.x],
		"W": [box.position, Vector2.DOWN, r.size.y],
		"E": [box.position + Vector2(box.size.x - width, 0), Vector2.DOWN, r.size.y],
	}
	for side: String in sides:
		var origin: Vector2 = sides[side][0]
		var dir: Vector2 = sides[side][1]
		var length: float = sides[side][2]
		var cuts: Array = gaps[side].duplicate()
		cuts.sort_custom(func(a, b) -> bool: return a[0] < b[0])
		var from := 0.0
		for cut: Array in cuts + [[length, length]]:
			if cut[0] > from:
				var a: Vector2 = origin + dir * roundf(from * s)
				var run: float = roundf(cut[0] * s) - roundf(from * s)
				var seg := Vector2(run, width) if dir == Vector2.RIGHT else Vector2(width, run)
				draw_rect(Rect2(a, seg), color)
			from = maxf(from, cut[1])


## Pixel text, centred on `at`, with a black outline.
func _text(text: String, at: Vector2, font_size: int, color: Color) -> void:
	var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var origin := (at - Vector2(w / 2.0, -font_size / 2.0)).round()
	var o := maxf(1.0, font_size / 8.0)
	for d: Vector2 in [Vector2(-o, 0), Vector2(o, 0), Vector2(0, -o), Vector2(0, o), Vector2(-o, -o), Vector2(o, o), Vector2(-o, o), Vector2(o, -o)]:
		draw_string(FONT, origin + d, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, color.a))
	draw_string(FONT, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
