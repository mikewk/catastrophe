class_name TitleScreen
extends Control
## The opening menu: the Catastrophe logo over shots of the early zones
## (crossfading from one to the next), and the options. Up / down (stick,
## D-pad, arrows, W / S) choose, A / Enter / Space picks, or the mouse. The
## stick steps once per push (again when it's back to neutral, or every
## `stick_repeat` s held over).
##
## - New Game: nothing yet.
## - Test Rooms: the game as it's been starting (the AI arena, with the test
##   rooms a press of F4 / RB away).

## Picking an option that starts something: the scene it goes to.
signal started(scene_path: String)

const GAME := "res://scenes/main/game.tscn"
const SHOTS := [
	preload("res://assets/ui/title/bg_alley.png"),
	preload("res://assets/ui/title/bg_basement.png"),
	preload("res://assets/ui/title/bg_sewer.png"),
]
const LOGO := preload("res://assets/ui/title/logo.png")
const LOGO_GLOW := preload("res://assets/ui/title/logo_glow.png")
const LOGO_CRACKS := preload("res://assets/ui/title/logo_cracks.png")
const LOGO_SCALE := 2
const LOGO_TOP := 34.0
## Each shot shows this long, then fades into the next.
const SHOT_TIME := 7.0
const FADE_TIME := 1.5
const OPTIONS := ["New Game", "Test Rooms"]
const MENU_TOP := 214.0
const MENU_GAP := 34.0

## Off (for tests), picking an option only emits `started`.
@export var change_scene := true
## The stick moves the selection once per push: again only once it's back
## to neutral, or after this long held over (so holding it steps along).
@export var stick_repeat := 0.25
## Past this far the stick counts as pushed; under `stick_neutral`, it's
## back to neutral.
@export var stick_push := 0.5
@export var stick_neutral := 0.3

var options: Array[TitleOption] = []
var selected := 0
## True once an option's been picked and the screen is fading out.
var leaving := false
var _shots: Array[TextureRect] = []
var _shot := 0
var _shot_clock := 0.0
var _glow: TextureRect
var _cracks: TextureRect
var _motes: TitleMotes
var _fade: ColorRect
var _time := 0.0
## The stick's up / down, as last reported by each controller.
var _stick := {}
## The stick has moved the selection, and won't again until it's back to
## neutral or `_stick_wait` runs out.
var _stick_latched := false
var _stick_wait := 0.0
var _stick_dir := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# The shots, in a layer of their own under everything else.
	var shots := Control.new()
	shots.name = "Shots"
	shots.set_anchors_preset(Control.PRESET_FULL_RECT)
	shots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shots)
	for tex: Texture2D in SHOTS:
		var shot := TextureRect.new()
		shot.texture = tex
		shot.set_anchors_preset(Control.PRESET_FULL_RECT)
		shot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shot.modulate.a = 0.0
		shots.add_child(shot)
		_shots.append(shot)
	_shots[0].modulate.a = 1.0
	# Darkened, so the logo and the menu stand out.
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.02, 0.08, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	# The logo: its glow, the letters, the cracks' light, and void motes.
	var logo_at := Vector2(roundf((size_or_viewport().x - LOGO.get_width() * LOGO_SCALE) / 2.0), LOGO_TOP)
	_glow = _logo_layer(LOGO_GLOW, logo_at)
	_logo_layer(LOGO, logo_at)
	_cracks = _logo_layer(LOGO_CRACKS, logo_at)
	_motes = TitleMotes.new()
	_motes.area = Rect2(logo_at + Vector2(LOGO.get_width() * 0.42, 12.0) * LOGO_SCALE,
			Vector2(LOGO.get_width() * 0.55, LOGO.get_height() - 24.0) * LOGO_SCALE)
	add_child(_motes)
	# The menu.
	for i in OPTIONS.size():
		var option := TitleOption.new(OPTIONS[i])
		add_child(option)
		option.position = Vector2(roundf((size_or_viewport().x - option.size.x) / 2.0), MENU_TOP + i * MENU_GAP)
		option.hovered.connect(func() -> void: select(i))
		option.chosen.connect(func() -> void: select(i); choose())
		options.append(option)
	select(0)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)


func size_or_viewport() -> Vector2:
	return get_viewport_rect().size


func _logo_layer(tex: Texture2D, at: Vector2) -> TextureRect:
	var layer := TextureRect.new()
	layer.texture = tex
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.size = tex.get_size() * LOGO_SCALE
	layer.position = at
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	return layer


func _process(delta: float) -> void:
	_time += delta
	_stick_step(delta)
	# The void pulses; the cracks' light flickers.
	_glow.modulate.a = 0.75 + 0.25 * sin(_time * 2.0)
	var flicker := 0.85 + 0.15 * sin(_time * 7.3) * sin(_time * 3.1)
	_cracks.modulate = Color(flicker, flicker, flicker, 1.0)
	# The next shot, now and then.
	_shot_clock += delta
	if _shot_clock >= SHOT_TIME:
		_shot_clock = 0.0
		var from := _shots[_shot]
		_shot = (_shot + 1) % _shots.size()
		var to := _shots[_shot]
		to.get_parent().move_child(to, -1)  # the new one fades in over the old
		var tween := create_tween()
		tween.tween_property(to, ^"modulate:a", 1.0, FADE_TIME)
		tween.tween_callback(func() -> void: from.modulate.a = 0.0)


func current_shot() -> int:
	return _shot


func _unhandled_input(event: InputEvent) -> void:
	if leaving:
		return
	# The stick is debounced by itself (_stick_step), not taken as presses.
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		if motion.axis == JOY_AXIS_LEFT_Y:
			_stick[motion.device] = motion.axis_value
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"move_up"):
		select(wrapi(selected - 1, 0, options.size()))
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"move_down"):
		select(wrapi(selected + 1, 0, options.size()))
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"jump"):
		choose()
	else:
		return
	get_viewport().set_input_as_handled()


## The stick: one step per push. Back to neutral (or flicked the other
## way), or held past `stick_repeat`, and it can step again.
func _stick_step(delta: float) -> void:
	var y := 0.0
	for value: float in _stick.values():
		if absf(value) > absf(y):
			y = value
	if absf(y) < stick_neutral:
		_stick_latched = false
		return
	var dir := 1 if y > 0.0 else -1
	if _stick_latched and dir == _stick_dir:
		_stick_wait -= delta
		if _stick_wait > 0.0:
			return
	if absf(y) < stick_push:
		return
	# A flick straight the other way (past neutral between reports) is a new
	# push too.
	_stick_latched = true
	_stick_dir = dir
	_stick_wait = stick_repeat
	if not leaving:
		select(wrapi(selected + dir, 0, options.size()))


func select(i: int) -> void:
	selected = i
	for j in options.size():
		options[j].selected = j == i


## Picks the selected option.
func choose() -> void:
	if leaving:
		return
	match OPTIONS[selected]:
		"New Game":
			pass  # nothing yet
		"Test Rooms":
			leaving = true
			var tween := create_tween()
			tween.tween_property(_fade, ^"color:a", 1.0, 0.25)
			tween.tween_callback(func() -> void: _start(GAME))


func _start(path: String) -> void:
	started.emit(path)
	if change_scene:
		get_tree().change_scene_to_file(path)
