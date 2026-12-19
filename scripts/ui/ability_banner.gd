class_name AbilityBanner
extends Control
## Says what a newly found ability does (an AbilityShrine shows it): a band
## across the screen with the ability's token, its name and how to use it.
## The game holds still while it shows. After a moment (MIN_TIME) jump,
## scratch, accept, pause, a tap or a click puts it away; so does waiting
## (MAX_TIME). In the HUD, in the "ability_banner" group.

const MIN_TIME := 0.8
const MAX_TIME := 6.0
const FADE := 0.25
const GOLD := Color(1.0, 0.85, 0.4)
## How to use each ability: with a controller or keyboard, and on a
## touchscreen.
const HELP := {
	"double_jump": ["Jump again in mid-air", "A / Space, then again in the air", "Tap jump, then again in the air"],
	"dash": ["Hold to sprint", "Hold B / Shift", "Hold the dash button"],
	"wall_jump": ["Jump off walls", "Jump while sliding down a wall", "Tap jump while sliding down a wall"],
	"wall_climb": ["Climb walls", "Hold toward a wall and press up", "Push the stick toward a wall and up"],
	"dig": ["Scratch through soft blocks", "Scratch a cardboard box", "Tap scratch at a cardboard box"],
}

var showing := false
var _time := 0.0
var _closing := 0.0
var _token: TextureRect
var _lines: Array[PixelText] = []
var _band: ColorRect


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	add_to_group(&"ability_banner")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Shows `ability` (with its token, if given) and holds the game still.
func show_ability(ability: StringName, token: Texture2D = null) -> void:
	for child in get_children():
		child.queue_free()
	_lines.clear()
	var help: Array = HELP.get(String(ability), ["", "", ""])
	var mid := size.y / 2.0
	_band = ColorRect.new()
	_band.color = Color(0.03, 0.02, 0.06, 0.78)
	_band.position = Vector2(0, mid - 52)
	_band.size = Vector2(size.x, 104)
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_band)
	for y in [mid - 52, mid + 51]:
		var edge := ColorRect.new()
		edge.color = Color(GOLD, 0.8)
		edge.position = Vector2(0, y)
		edge.size = Vector2(size.x, 1)
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(edge)
	if token != null:
		_token = TextureRect.new()
		_token.texture = token
		_token.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_token.size = token.get_size() * 2.0
		_token.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_token.position = Vector2(size.x / 2.0 - token.get_width(), mid - 48)
		add_child(_token)
	var top := mid - (2.0 if token != null else 30.0)
	_line("NEW ABILITY", 8, GOLD, top)
	_line(GameState.ability_display_name(ability).to_upper(), 16, Color.WHITE, top + 13)
	_line(help[0], 8, Color(1, 1, 1, 0.9), top + 35)
	_line(help[2] if GameState.touch_controls else help[1], 8, Color(0.7, 0.85, 1.0, 0.9), top + 47)
	_time = 0.0
	_closing = 0.0
	showing = true
	visible = true
	modulate.a = 0.0
	get_tree().paused = true


func _line(text: String, px: int, color: Color, y: float) -> void:
	var label := PixelText.new(text, px, color)
	label.position = Vector2(roundf((size.x - label.size.x) / 2.0), roundf(y))
	add_child(label)
	_lines.append(label)


func _process(delta: float) -> void:
	if not showing:
		return
	_time += delta
	if _closing > 0.0:
		_closing -= delta
		modulate.a = clampf(_closing / FADE, 0.0, 1.0)
		if _closing <= 0.0:
			showing = false
			visible = false
			get_tree().paused = false
		return
	modulate.a = clampf(_time / FADE, 0.0, 1.0)
	if _token != null:
		_token.position.y = size.y / 2.0 - 48 + sin(_time * 2.0) * 1.5
	if _time >= MAX_TIME:
		close()


## Puts the banner away (fading out, then the game carries on).
func close() -> void:
	if showing and _closing <= 0.0:
		_closing = FADE


func _input(event: InputEvent) -> void:
	if not showing:
		return
	# While it shows, it takes every press, so nothing reaches the game.
	var press: bool = (event is InputEventScreenTouch and event.pressed) \
			or (event is InputEventMouseButton and event.pressed)
	for action: StringName in [&"jump", &"attack", &"ui_accept", &"pause", &"special"]:
		if event.is_action_pressed(action):
			press = true
	if press and _time >= MIN_TIME:
		close()
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction \
			or event is InputEventScreenTouch or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
