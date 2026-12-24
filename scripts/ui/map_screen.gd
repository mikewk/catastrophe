class_name MapScreen
extends Control
## The map, shown while the game's paused, drawn from the world grid
## (WorldData): every room the cat has been in (GameState.visited_rooms) is
## a box of its own at its place on the grid, in its zone's colour and
## outlined, with a gap where each portal is, and each link between two
## portals is a line from one gap to the other, along its route round the
## rooms (WorldData.route: straight runs and right-angled bends through the
## gaps between boxes). Where two lines cross, one passes under the other: a
## faint line under a bright one, otherwise the up-and-down one under the
## side-to-side one, with a gap in it either side of the other. A link with
## no way round (route_direct) is a straight line, dashed where it's over a
## room. A portal into a room not yet visited shows as a short stub. The room the cat's in is brighter, with
## the cat blinking at the same relative spot in its box. A little bed marks each
## cat bed found (a save point); on Hard, the one the cat goes back to when
## it dies is gold, with a ring round it, pulsing. With the debug
## controls on, rooms not yet visited show too, faintly.
##
## Opens centred on the cat. The right stick, I / J / K / L or dragging with
## the mouse pan; LT / RT, - / + or the mouse wheel zoom, smoothly, anywhere
## between MIN_SCALE and MAX_SCALE (held, LT / RT and - / + zoom steadily,
## the triggers faster the further they're pulled; a wheel notch or a press
## of - / + nudges it, easing in). On a touchscreen,
## one finger drags it and two pinch to zoom (only touches begun on the map:
## a thumb still on the joystick from before doesn't move it). At the bottom, a
## small menu (a MenuList, the title screen's controls): Continue, the
## Journal, Options, or Exit to the title screen.

signal continue_chosen
signal exit_chosen

const FONT := preload("res://assets/fonts/PressStart2P.ttf")
## Pixels per world cell: the zoom's limits, and where it opens.
const MIN_SCALE := 8.0
const MAX_SCALE := 32.0
const START_SCALE := 24.0
## Held zoom (- / +, a trigger fully pulled): how many times bigger (or
## smaller) the map gets each second.
const ZOOM_RATE := 2.5
## A wheel notch, or a press of - / +: how many times bigger (or smaller).
const ZOOM_NUDGE := 1.12
## How quickly the zoom eases to where it's headed (higher is snappier).
const ZOOM_EASE := 14.0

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
## The cat beds found, and (on Hard) the one dying goes back to.
const BED := preload("res://assets/ui/map_bed.png")
const BED_GOLD := preload("res://assets/ui/map_bed_gold.png")
const GOLD := Color(1.0, 0.84, 0.36)
## Where a quest goes next, and where one can be handed in.
const QUEST_MARKS := {"part": preload("res://assets/npcs/mark_part.png"), "ready": preload("res://assets/npcs/mark_ready.png")}
## The marks are drawn at 2x from this far zoomed in.
const BED_BIG_FROM := 20.0

## The game whose rooms and cat it shows.
var game: Node
## The zoom: pixels per world cell, as shown, and where it's easing to.
var zoom := START_SCALE
var zoom_target := START_SCALE
## The world point (in cells) at the middle of the screen.
var center := Vector2.ZERO
var menu: MenuList
var options: OptionsMenu
var journal: Journal
var _time := 0.0

var _dragging := false
## Touches begun while the map's open (index -> where): one pans, two pinch.
var _touches := {}
## The fingers' distance when they last moved (pinching).
var _pinch_ref := 0.0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _ready() -> void:
	ControlHints.changed.connect(queue_redraw)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_make_menu()


func _make_menu() -> void:
	menu = MenuList.new(["Continue", "Journal", "Options", "Exit"], 8, 16.0)
	add_child(menu)
	options = OptionsMenu.new()
	add_child(options)
	journal = Journal.new()
	add_child(journal)
	menu.chosen.connect(func(i: int) -> void:
			if i == 0:
				continue_chosen.emit()
			elif i == 1:
				journal.open(menu)
			elif i == 2:
				options.open(menu)
			else:
				exit_chosen.emit())
	resized.connect(_place_menu)
	_place_menu()


func _place_menu() -> void:
	if menu:
		menu.position = Vector2(roundf((size.x - menu.size.x) / 2.0), size.y - menu.size.y - 6.0)


## Shows the map centred on the cat.
func open() -> void:
	zoom = START_SCALE
	zoom_target = START_SCALE

	_dragging = false
	_touches.clear()
	if menu:
		menu.select(0)
	_place_menu()
	var at: Variant = cat_world()
	if at != null:
		center = at
	visible = true
	_time = 0.0
	queue_redraw()


func close() -> void:
	if options != null and options.visible:
		options.close()
	if journal != null and journal.visible:
		journal.close()
	visible = false
	_dragging = false
	_touches.clear()


## Whether the options or the journal are up over it.
func _options_open() -> bool:
	return (options != null and options.visible) or (journal != null and journal.visible)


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
	return zoom


## A world point (cells) on the screen.
func to_screen(world: Vector2) -> Vector2:
	return (size / 2.0 + (world - center) * scale_px()).round()


## Heads the zoom `factor` times bigger (or smaller, below 1), within the
## limits; it eases there.
func zoom_by(factor: float) -> void:
	zoom_target = clampf(zoom_target * factor, MIN_SCALE, MAX_SCALE)
	queue_redraw()


## Sets the zoom at once (no easing), within the limits, keeping the world
## point under `at` (screen) where it is.
func zoom_to(px: float, at: Vector2) -> void:
	var world := center + (at - size / 2.0) / scale_px()
	zoom = clampf(px, MIN_SCALE, MAX_SCALE)
	zoom_target = zoom
	center = world - (at - size / 2.0) / scale_px()
	queue_redraw()


func _process(delta: float) -> void:
	if not visible or _options_open():
		return
	_time += delta
	var pan := Vector2(Input.get_axis("nav_pan_left", "nav_pan_right"), Input.get_axis("nav_pan_up", "nav_pan_down"))
	if pan != Vector2.ZERO:
		center += pan * PAN_SPEED * delta / scale_px()
	var hold := Input.get_axis("nav_out", "nav_in")
	if hold != 0.0:
		zoom_by(pow(ZOOM_RATE, clampf(hold, -1.0, 1.0) * delta))
	# Ease toward where the zoom's headed (by ratio, so in and out feel alike).
	if zoom != zoom_target:
		var eased := exp(lerpf(log(zoom), log(zoom_target), 1.0 - exp(-ZOOM_EASE * delta)))
		zoom = zoom_target if absf(eased - zoom_target) < 0.01 else eased
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible or _options_open():
		return
	ControlHints.observe(event)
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
	if event is InputEventKey or event is InputEventJoypadButton:
		if Bindings.pressed(event, "nav_in"):
			zoom_by(ZOOM_NUDGE)
			get_viewport().set_input_as_handled()
		elif Bindings.pressed(event, "nav_out"):
			zoom_by(1.0 / ZOOM_NUDGE)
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
		if _pinch_ref > 0.0 and dist > 0.0:
			# The map grows and shrinks with the fingers' spread, at once. At
			# either end of the zoom, the fingers going further that way don't
			# build up: turning back zooms straight away.
			zoom_to(scale_px() * dist / _pinch_ref, mid)
		_pinch_ref = dist
	queue_redraw()


func _pinch_distance() -> float:
	var fingers := _touches.keys()
	if fingers.size() < 2:
		return 0.0
	return (_touches[fingers[0]] as Vector2).distance_to(_touches[fingers[1]])


## The mouse over the map: the wheel zooms, dragging pans. Mice made up from
## touches don't count (the touches are followed themselves, above).
func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION and (event is InputEventMouseButton or event is InputEventMouseMotion):
		accept_event()
		return
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(ZOOM_NUDGE)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.0 / ZOOM_NUDGE)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		center -= event.relative / scale_px()
		queue_redraw()
		accept_event()


## Rooms shown on the map: visited ones, those a quest's put there, fainter
## (GameState.reveal_rooms), and, with the debug controls on, the rest.
func shown_rooms() -> Array:
	var out := []
	for id: String in WorldData.rooms():
		if GameState.is_on_map(id) or GameState.debug_controls:
			out.append(id)
	return out


## How strongly a room's drawn: one the cat's only been told of is fainter.
static func strength(id: String) -> float:
	return 1.0 if GameState.visited_rooms.has(id) else 0.6 if GameState.revealed_rooms.has(id) else 0.3


## The rooms with a bed marked on the map: those whose bed's been found.
func bed_marks() -> Array:
	return shown_rooms().filter(func(id: String) -> bool: return GameState.found_beds.has(id))


## The room whose bed is picked out: on Hard, the one dying goes back to.
func highlighted_bed() -> String:
	return GameState.current_bed if GameState.returns_to_bed_on_death() else ""


## Where a bed's mark is on the screen: kept inside its room's box, off the
## outline.
func bed_rect(id: String) -> Rect2:
	var at := to_screen(WorldData.bed_point(id))
	var r := WorldData.rect(id)
	var area := BED.get_size() * (2.0 if scale_px() >= BED_BIG_FROM else 1.0)
	var half := area / 2.0
	var lo := to_screen(Vector2(r.position)) + half + Vector2.ONE * 2.0
	var hi := to_screen(Vector2(r.end)) - half - Vector2.ONE * 2.0
	at = Vector2(clampf(at.x, lo.x, maxf(lo.x, hi.x)), clampf(at.y, lo.y, maxf(lo.y, hi.y)))
	return Rect2((at - half).round(), area)


func _draw_bed(id: String) -> void:
	var gold := id == highlighted_bed()
	var icon: Texture2D = BED_GOLD if gold else BED
	var ring := bed_rect(id)
	if gold:
		var pulse := 0.5 + 0.5 * sin(_time * 4.0)
		draw_rect(ring.grow(4.0), Color(GOLD, 0.18 + 0.2 * pulse))
		draw_rect(ring.grow(3.0 + roundf(pulse)), Color(GOLD, 0.6 + 0.4 * pulse), false, 1.0)
	draw_texture_rect(icon, ring, false)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKDROP)
	draw_rooms()
	_draw_beds()
	_draw_quests()
	_draw_cat()
	_draw_heading()


## The rooms seen, and the links between them.
func draw_rooms() -> void:
	var here: String = game.current_room_id if game else ""
	var s := scale_px()
	var width := maxf(1.0, roundf(s / 8.0))
	var shown := shown_rooms()
	# The links first, under the boxes: a line along each link's route (once
	# each), or a stub out of the portal if the room it leads to isn't shown.
	var lines := []
	for id: String in shown:
		var ps := WorldData.portals(id)
		for pid: String in ps:
			var to := WorldData.target(id, pid)
			if to.is_empty():
				continue
			var fade := strength(id)
			if shown.has(to[0]):
				if id + ":" + pid > String(to[0]) + ":" + String(to[1]):
					continue  # drawn from the other end
				var pts := WorldData.route(id, pid)
				if pts.size() < 2:
					pts = PackedVector2Array([WorldData.portal_point(id, pid), WorldData.portal_point(to[0], to[1])])
				fade = minf(fade, strength(to[0]))
				lines.append({"points": pts, "color": Color(LINK, LINK.a * fade), "direct": WorldData.route_direct(id, pid)})
			else:
				var from := to_screen(WorldData.portal_point(id, pid))
				var out: Vector2 = {"N": Vector2.UP, "S": Vector2.DOWN, "W": Vector2.LEFT, "E": Vector2.RIGHT}[ps[pid].side]
				draw_line(from, from + out * s * 0.6, Color(LINK, LINK.a * fade), width)
	var cuts := crossings(lines)
	# The gap either side of a line passing over: its half width, and as much
	# again of clear space.
	var gap := width / 2.0 + maxf(2.0, width)
	for i in lines.size():
		_draw_route(lines[i], cuts.get(i, {}), width, gap)
	for id: String in shown:
		var r := WorldData.rect(id)
		var info := WorldData.room(id)
		var known := strength(id)
		var tl := to_screen(Vector2(r.position))
		var br := to_screen(Vector2(r.end))
		var box := Rect2(tl, br - tl)
		var col: Color = ZONE_COLORS.get(info.get("zone", ""), Color.GRAY)
		var fill := col.darkened(0.15 if id == here else 0.45)
		var line := OUTLINE
		if known < 1.0:
			fill = Color(col, 0.6 * known)
			line = Color(OUTLINE, known)
		draw_rect(box, fill)
		_draw_outline(id, box, line, width)
	# A link with no way round shows over the rooms it crosses, dashed.
	for l: Dictionary in lines:
		if l.direct:
			_draw_dashed_over(l, shown, width)


func _draw_beds() -> void:
	for id: String in bed_marks():
		_draw_bed(id)


## Where the quests under way have the cat go next, in rooms the map shows:
## [[mark, where on the screen], ...]. A quest that's ready to hand in marks
## who it's for.
func quest_marks() -> Array:
	var out := []
	var taken := {}
	for id: String in Quests.begun([Quests.READY, Quests.ACTIVE]):
		for m: Array in Quests.marked_rooms(id):
			if not GameState.is_on_map(m[0]) or not WorldData.has_room(m[0]) or taken.has(m):
				continue
			taken[m] = true
			var kind := "part"
			if Quests.state(id) == Quests.READY or (m[1] == "npcs" and Talks.mark(m[2]) == "ready"):
				kind = "ready"
			out.append([kind, to_screen(WorldData.thing_point(m[0], m[1], m[2]))])
	return out


func _draw_quests() -> void:
	for m: Array in quest_marks():
		var mark: Texture2D = QUEST_MARKS[m[0]]
		var bob := roundf(sin(_time * 4.0))
		draw_texture(mark, (m[1] - Vector2(mark.get_width() / 2.0, mark.get_height() + bob)).round())


## The cat, blinking.
func _draw_cat() -> void:
	var here: String = game.current_room_id if game else ""
	var s := scale_px()
	if here != "":
		var at: Variant = cat_world()
		if at != null and fmod(_time, 0.8) < 0.55:
			var p := to_screen(at)
			var d := maxf(3.0, roundf(s / 4.0))
			draw_rect(Rect2(p - Vector2(d, d) / 2.0 - Vector2.ONE, Vector2(d, d) + Vector2(2, 2)), Color.BLACK)
			draw_rect(Rect2(p - Vector2(d, d) / 2.0, Vector2(d, d)), CAT)


## The title (the zone the cat's in) and the controls.
func _draw_heading() -> void:
	var here: String = game.current_room_id if game else ""
	var title := "MAP"
	if here != "":
		title = ZONE_NAMES.get(WorldData.room(here).get("zone", ""), "MAP").to_upper()
	_text(title, Vector2(size.x / 2.0, 22.0), 16, OUTLINE)
	if here == "":
		_text("No map of this room", size / 2.0, 8, OUTLINE)
	var help := ControlHints.map_help()
	_text(help, Vector2(size.x / 2.0, 40.0), 8, Color(OUTLINE, 0.7))


## Where the lines cross: {line index: {segment index: [world points]}}, the
## points where another line passes over that segment of that line (and so
## where it has a gap). Only straight runs that cross square on, each
## somewhere along its middle (not at an end or bend), count. Of the two, the
## fainter goes under; if they're alike, the up-and-down one does.
static func crossings(lines: Array) -> Dictionary:
	var out := {}
	for i in lines.size():
		for j in range(i + 1, lines.size()):
			var a: Dictionary = lines[i]
			var b: Dictionary = lines[j]
			if a.get("direct", false) or b.get("direct", false):
				continue
			var pa: PackedVector2Array = a.points
			var pb: PackedVector2Array = b.points
			for si in pa.size() - 1:
				for sj in pb.size() - 1:
					var hit: Variant = _square_crossing(pa[si], pa[si + 1], pb[sj], pb[sj + 1])
					if hit == null:
						continue
					var a_vertical := is_equal_approx(pa[si].x, pa[si + 1].x)
					var under_a: bool
					var alpha_a: float = (a.color as Color).a if a.has("color") else 1.0
					var alpha_b: float = (b.color as Color).a if b.has("color") else 1.0
					if not is_equal_approx(alpha_a, alpha_b):
						under_a = alpha_a < alpha_b
					else:
						under_a = a_vertical
					var line_i := i if under_a else j
					var seg := si if under_a else sj
					if not out.has(line_i):
						out[line_i] = {}
					if not out[line_i].has(seg):
						out[line_i][seg] = []
					out[line_i][seg].append(hit)
	return out


## Where two straight runs, one side to side and one up and down, cross each
## other somewhere along their middles (not at either's ends), or null.
static func _square_crossing(a0: Vector2, a1: Vector2, b0: Vector2, b1: Vector2) -> Variant:
	var a_h := is_equal_approx(a0.y, a1.y)
	var a_v := is_equal_approx(a0.x, a1.x)
	var b_h := is_equal_approx(b0.y, b1.y)
	var b_v := is_equal_approx(b0.x, b1.x)
	var h0: Vector2
	var h1: Vector2
	var v0: Vector2
	var v1: Vector2
	if a_h and b_v and not a_v and not b_h:
		h0 = a0; h1 = a1; v0 = b0; v1 = b1
	elif a_v and b_h and not a_h and not b_v:
		h0 = b0; h1 = b1; v0 = a0; v1 = a1
	else:
		return null
	var x := v0.x
	var y := h0.y
	const E := 0.001
	if x > minf(h0.x, h1.x) + E and x < maxf(h0.x, h1.x) - E and y > minf(v0.y, v1.y) + E and y < maxf(v0.y, v1.y) - E:
		return Vector2(x, y)
	return null


## A link's line along its route, with a gap of `gap` px either side of each
## point in `cuts` ({segment index: [world points]}) where another passes
## over it. Straight runs are drawn as rects running half the width past
## each end, so the bends close up square.
func _draw_route(l: Dictionary, cuts: Dictionary, width: float, gap: float) -> void:
	var pts: PackedVector2Array = l.points
	var color: Color = l.color
	for k in pts.size() - 1:
		var a := to_screen(pts[k])
		var b := to_screen(pts[k + 1])
		if not (is_equal_approx(a.x, b.x) or is_equal_approx(a.y, b.y)):
			draw_line(a, b, color, width)  # no way round: straight across
			continue
		var length := a.distance_to(b)
		if length < 0.5:
			continue
		var dir := (b - a) / length
		# The stretches to draw, as distances along the run.
		var runs := [[-width / 2.0, length + width / 2.0]]
		for c: Vector2 in cuts.get(k, []):
			var at := (to_screen(c) - a).dot(dir)
			var kept := []
			for r: Array in runs:
				if at + gap <= r[0] or at - gap >= r[1]:
					kept.append(r)
					continue
				if at - gap > r[0]:
					kept.append([r[0], at - gap])
				if at + gap < r[1]:
					kept.append([at + gap, r[1]])
			runs = kept
		for r: Array in runs:
			var p0: Vector2 = a + dir * r[0]
			var p1: Vector2 = a + dir * r[1]
			var lo := Vector2(minf(p0.x, p1.x), minf(p0.y, p1.y))
			var hi := Vector2(maxf(p0.x, p1.x), maxf(p0.y, p1.y))
			if is_equal_approx(dir.y, 0.0):
				lo.y -= width / 2.0
				hi.y += width / 2.0
			else:
				lo.x -= width / 2.0
				hi.x += width / 2.0
			lo = lo.round()
			hi = hi.round()
			draw_rect(Rect2(lo, hi - lo), color)


## A straight link (no way round) drawn again over the rooms it crosses,
## dashed, so it can be followed across them.
func _draw_dashed_over(l: Dictionary, shown: Array, width: float) -> void:
	var pts: PackedVector2Array = l.points
	var dash := maxf(3.0, roundf(scale_px() * 0.2))
	for k in pts.size() - 1:
		for id: String in shown:
			var clip: Variant = clip_to_box(pts[k], pts[k + 1], Rect2(WorldData.rect(id)))
			if clip == null:
				continue
			var a := to_screen(clip[0])
			var b := to_screen(clip[1])
			var length := a.distance_to(b)
			var dir := (b - a) / maxf(length, 0.001)
			var t := 0.0
			while t < length:
				draw_line(a + dir * t, a + dir * minf(t + dash, length), l.color, width)
				t += dash * 2.0


## The part of a straight line from `a` to `b` inside a box (not along its
## edge), as [start, end], or null if none of it is.
static func clip_to_box(a: Vector2, b: Vector2, box: Rect2) -> Variant:
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	for axis in 2:
		var lo := box.position[axis]
		var hi := box.end[axis]
		if is_zero_approx(d[axis]):
			if a[axis] <= lo or a[axis] >= hi:
				return null
			continue
		var u0 := (lo - a[axis]) / d[axis]
		var u1 := (hi - a[axis]) / d[axis]
		t0 = maxf(t0, minf(u0, u1))
		t1 = minf(t1, maxf(u0, u1))
	if t1 - t0 <= 0.0001:
		return null
	return [a + d * t0, a + d * t1]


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
