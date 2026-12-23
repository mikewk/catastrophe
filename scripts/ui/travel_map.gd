class_name TravelMap
extends MapScreen
## The fast travel map: the pause map's rooms, links, panning and zoom, laid
## over the game, which shows through out of focus (screen_blur). Every bed
## found is marked, and one of them chosen: a push of the left stick (or the
## D-pad or keys) moves to the next bed that way. OK asks "Travel to ...?",
## yes or no; tapping or clicking a bed chooses it and asks at once. Beds the
## story's closed (GameState.is_bed_open) are faint, and passed over.

signal travel_confirmed(id: String)
signal closed

const BLUR := preload("res://shaders/screen_blur.gdshader")
const BLUR_TIME := 0.2
## The stick: pushed this far it moves on, once a push, or every `REPEAT` s
## held; back under `NEUTRAL`, it can again (as MenuList's).
const PUSH := 0.5
const NEUTRAL := 0.3
const REPEAT := 0.35
## Beds further round than this from the way pushed don't count (its cosine).
const CONE := 0.25
## A finger or the mouse moved further than this is dragging, not tapping.
const TAP_SLOP := 6.0
## How near a bed's mark a tap has to be.
const TAP_REACH := 16.0
const GLIDE := 10.0

## The bed chosen, by its room's id.
var chosen := ""
var confirm: MenuList
var _blur: ColorRect
var _question: PixelText
var _panel := Rect2()
var _glide: Variant = null  # where the map's middle is easing to
var _sticks := {}
var _latched := false
var _repeat := 0.0
var _press_at := Vector2.INF


func _make_menu() -> void:
	_blur = ColorRect.new()
	_blur.show_behind_parent = true
	_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = BLUR
	_blur.material = mat
	add_child(_blur)


func open() -> void:
	_stop_asking()
	chosen = game.current_room_id
	_glide = null
	_sticks.clear()
	_latched = true  # a stick still held from the menu doesn't count
	_press_at = Vector2.INF
	super()
	center = _bed_middle(chosen)
	(_blur.material as ShaderMaterial).set_shader_parameter(&"amount", 0.0)


func close() -> void:
	_stop_asking()
	super()


func is_asking() -> bool:
	return confirm != null


## The beds that can be chosen: this one, and those the cat can go to.
func beds() -> Array:
	return [game.current_room_id] + GameState.travel_beds(game.current_room_id)


func _bed_middle(id: String) -> Vector2:
	return WorldData.bed_point(id)


## The next bed from the chosen one the way `dir` points, or "" for none:
## the nearest, those further off its line counting as further away.
func next_bed(dir: Vector2) -> String:
	var best := ""
	var least := INF
	for id: String in beds():
		if id == chosen:
			continue
		var to := _bed_middle(id) - _bed_middle(chosen)
		var ahead := to.normalized().dot(dir.normalized())
		if ahead < CONE:
			continue
		var far := to.length() * (1.0 + 2.0 * (1.0 - ahead))
		if far < least:
			least = far
			best = id
	return best


func choose(id: String) -> void:
	chosen = id
	_glide = _bed_middle(id)
	queue_redraw()


func step(dir: Vector2) -> void:
	var id := next_bed(dir)
	if id != "":
		choose(id)


## Asks whether to go to the chosen bed (unless it's the one it's in).
func ask() -> void:
	if chosen == game.current_room_id or is_asking():
		return
	_question = PixelText.new("Travel to the %s?" % WorldData.room_name(chosen), 8, Color.WHITE)
	confirm = MenuList.new(["Yes", "No"], 8, 15.0)
	var area := Vector2(maxf(_question.size.x, confirm.size.x) + 20.0, _question.size.y + confirm.size.y + 18.0)
	_panel = Rect2(((size - area) / 2.0 + Vector2(0.0, 62.0)).round(), area.round())
	# Under the bed, or over it if it's low on the screen.
	if bed_rect(chosen).get_center().y > _panel.position.y - 24.0 and _glide == null:
		_panel.position.y = roundf(size.y / 2.0 - 40.0 - area.y)
	add_child(_question)
	add_child(confirm)
	_question.position = Vector2(roundf(_panel.get_center().x - _question.size.x / 2.0), _panel.position.y + 7.0)
	confirm.position = Vector2(roundf(_panel.get_center().x - confirm.size.x / 2.0), _question.position.y + _question.size.y + 5.0)
	confirm.chosen.connect(func(i: int) -> void:
			if i == 0:
				confirm.enabled = false
				travel_confirmed.emit(chosen)
			else:
				_stop_asking())
	queue_redraw()


func _stop_asking() -> void:
	for node: Control in [confirm, _question]:
		if node != null:
			node.hide()
			node.queue_free()
	confirm = null
	_question = null
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	var before := center
	super(delta)
	if center != before or _dragging or not _touches.is_empty():
		_glide = null  # panned by hand
	if _glide != null:
		center = center.lerp(_glide, 1.0 - exp(-GLIDE * delta))
		if center.distance_to(_glide) * scale_px() < 0.4:
			center = _glide
			_glide = null
	(_blur.material as ShaderMaterial).set_shader_parameter(&"amount", clampf(_time / BLUR_TIME, 0.0, 1.0))
	_stick_step(delta)


func _stick_step(delta: float) -> void:
	var push := Vector2.ZERO
	for v: Vector2 in _sticks.values():
		if v.length() > push.length():
			push = v
	_repeat -= delta
	if push.length() < NEUTRAL:
		_latched = false
	elif push.length() >= PUSH and (not _latched or _repeat <= 0.0) and not is_asking():
		if _latched and _repeat <= -REPEAT:
			return  # held since before the map opened
		_latched = true
		_repeat = REPEAT
		step(push)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventJoypadMotion and event.axis in [Bindings.nav_y(), Bindings.nav_y() - 1]:
		var v: Vector2 = _sticks.get(event.device, Vector2.ZERO)
		v[1 if event.axis == Bindings.nav_y() else 0] = event.axis_value
		_sticks[event.device] = v
		get_viewport().set_input_as_handled()
		return
	if Bindings.pressed(event, "nav_back") or (event is InputEventAction and event.is_action_pressed(&"pause")):
		get_viewport().set_input_as_handled()
		if is_asking():
			_stop_asking()
		else:
			closed.emit()
		return
	if is_asking() or event is InputEventJoypadMotion:
		return
	if Bindings.pressed(event, "nav_ok"):
		get_viewport().set_input_as_handled()
		ask()
		return
	var ways := {"nav_up": Vector2.UP, "nav_down": Vector2.DOWN, "nav_left": Vector2.LEFT, "nav_right": Vector2.RIGHT}
	for action: String in ways:
		if Bindings.pressed(event, action):
			get_viewport().set_input_as_handled()
			step(ways[action])
			return


## Touches: one that comes off where it went down is a tap.
func _input(event: InputEvent) -> void:
	if not visible or is_asking():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_press_at = event.position if _touches.is_empty() else Vector2.INF
		elif _press_at.distance_to(event.position) <= TAP_SLOP:
			super(event)
			tap(event.position)
			return
	super(event)


func _gui_input(event: InputEvent) -> void:
	if is_asking():
		# A click or tap off the question is a no.
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not _panel.has_point(event.position):
			_stop_asking()
		accept_event()
		return
	super(event)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.pressed:
			_press_at = event.position
		elif _press_at.distance_to(event.position) <= TAP_SLOP:
			tap(event.position)


## Chooses the bed at `at` (on the screen), if there's one by it, and asks.
func tap(at: Vector2) -> void:
	var best := ""
	var least := INF
	for id: String in beds():
		var mark := bed_rect(id)
		var off := at.distance_to(at.clamp(mark.position, mark.end))
		if off <= TAP_REACH and off < least:
			least = off
			best = id
	if best != "":
		chosen = best  # (without moving the map from under the finger)
		ask()
		queue_redraw()


func _draw() -> void:
	draw_rooms()
	# Darker behind the lines at the top and bottom.
	for strip: Rect2 in [Rect2(0.0, 0.0, size.x, 46.0), Rect2(0.0, size.y - 20.0, size.x, 20.0)]:
		draw_rect(strip, Color(BACKDROP, 0.72))
	for id: String in bed_marks():
		if GameState.is_bed_open(id):
			_draw_bed(id)
		else:
			draw_texture_rect(BED, bed_rect(id), false, Color(1, 1, 1, 0.3))
	_draw_cat()
	_draw_choice()
	_text("FAST TRAVEL", Vector2(size.x / 2.0, 22.0), 16, OUTLINE)
	_text(ControlHints.travel_help(), Vector2(size.x / 2.0, 40.0), 8, Color(OUTLINE, 0.85))
	_text(ControlHints.map_help(), Vector2(size.x / 2.0, size.y - 8.0), 8, Color(OUTLINE, 0.7))
	if is_asking():
		BedMenu.draw_panel(self, _panel)


## The chosen bed: white corners round it, breathing, and its room's name.
func _draw_choice() -> void:
	var r := bed_rect(chosen).grow(4.0 + roundf(0.5 + 0.5 * sin(_time * 5.0)))
	for shade: Array in [[1.0, Color.BLACK], [0.0, Color.WHITE]]:
		for c in 4:
			var corner := Vector2(r.position.x if c % 2 == 0 else r.end.x - 2.0, r.position.y if c < 2 else r.end.y - 2.0)
			var along := Rect2(corner + Vector2(0.0 if c % 2 == 0 else -4.0, 0.0), Vector2(6, 2))
			var down := Rect2(corner + Vector2(0.0, 0.0 if c < 2 else -4.0), Vector2(2, 6))
			draw_rect(along.grow(shade[0]), shade[1])
			draw_rect(down.grow(shade[0]), shade[1])
	var label := WorldData.room_name(chosen)
	if chosen == game.current_room_id:
		label += " (here)"
	_text(label, Vector2(r.get_center().x, r.position.y - 6.0), 8, Color.WHITE)
