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
## Room above and below what's on the band, and between the token and the
## text, px.
const PADDING := 8.0
const TOKEN_GAP := 6.0
const GOLD := Color(1.0, 0.85, 0.4)
var _ability: StringName
const HELP := {
	"double_jump": "Jump again in mid-air",
	"dash": "Hold to sprint",
	"wall_jump": "Jump off walls",
	"wall_climb": "Climb walls",
	"dig": "Scratch through soft blocks",
	"pounce_slam": "Pounce harder: smash cracked floors",
	"thick_coat": "Walk right through prickly plants",
}
## What an ability works on, pictured in a row under its help, each
## with its name: [name, picture].
const PICTURES := {
	"pounce_slam": [
		["Yellow cracks", preload("res://assets/pickups/cracked_yellow.png")],
		["Silver cracks", preload("res://assets/pickups/cracked_silver.png")],
	],
	"thick_coat": [
		["Brambles", preload("res://assets/tilesets/park/Hazards/Brambles_1.png")],
		["Nettles", preload("res://assets/tilesets/park/Hazards/Nettles_1.png")],
		["Cacti", preload("res://assets/tilesets/house/Hazards/Cactus_1.png")],
	],
}
## The gap above the pictures, between them and their names, and between one
## and the next.
const PICTURE_GAP := 8.0
const NAME_GAP := 3.0
const PICTURE_SPACE := 18.0
const PICTURE_SCALE := 3.0
const PLAQUE := 3.0

var showing := false
var _time := 0.0
var _closing := 0.0
var _token: TextureRect
var _lines: Array[PixelText] = []
var _pictures: Array[Control] = []
var _band: ColorRect
var _token_y := 0.0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	add_to_group(&"ability_banner")


func _refresh_hint() -> void:
	if not showing:
		return
	var old := _lines.pop_back() as PixelText
	_line(_how(), old.font_size, old.color, old.position.y)
	old.queue_free()


func _ready() -> void:
	ControlHints.changed.connect(_refresh_hint)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Shows `ability` (with its token, if given) and holds the game still.
## The band is as tall as what's on it, centred on the screen.
func show_ability(ability: StringName, token: Texture2D = null) -> void:
	for child in get_children():
		child.queue_free()
	_lines.clear()
	_pictures.clear()
	_token = null
	_ability = ability
	# Top to bottom: the token (at 2x), then the four lines, each [text, px,
	# colour], with the gap above each.
	var lines := [["NEW ABILITY", 8, GOLD], [GameState.ability_display_name(ability).to_upper(), 16, Color.WHITE],
			[HELP.get(ability, ""), 8, Color(1, 1, 1, 0.9)], [_how(), 8, Color(0.7, 0.85, 1.0, 0.9)]]
	var gaps := [0.0, 5.0, 8.0, 5.0]
	var token_h := token.get_height() * 2.0 if token != null else 0.0
	var content := token_h + (TOKEN_GAP if token != null else 0.0)
	for i in lines.size():
		content += gaps[i] + _line_height(lines[i][1])
	content += _pictures_height()
	var mid := size.y / 2.0
	var top := roundf(mid - content / 2.0 - PADDING)
	var bottom := roundf(mid + content / 2.0 + PADDING)
	_band = ColorRect.new()
	_band.color = Color(0.03, 0.02, 0.06, 0.78)
	_band.position = Vector2(0, top)
	_band.size = Vector2(size.x, bottom - top)
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_band)
	for y in [top, bottom - 1]:
		var edge := ColorRect.new()
		edge.color = Color(GOLD, 0.8)
		edge.position = Vector2(0, y)
		edge.size = Vector2(size.x, 1)
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(edge)
	var y := top + PADDING
	if token != null:
		_token = TextureRect.new()
		_token.texture = token
		_token.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_token.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_token.size = token.get_size() * 2.0
		_token.position = Vector2(roundf(size.x / 2.0 - token.get_width()), y)
		_token_y = y
		add_child(_token)
		y += token_h + TOKEN_GAP
	for i in lines.size():
		y += gaps[i]
		if i == lines.size() - 1:
			# The pictures go over the last line, which says how.
			_add_pictures(y - gaps[i] + PICTURE_GAP)
			y += _pictures_height()
		_line(lines[i][0], lines[i][1], lines[i][2], y)
		y += _line_height(lines[i][1])
	_time = 0.0
	_closing = 0.0
	showing = true
	visible = true
	modulate.a = 0.0
	get_tree().paused = true


## The last line: how to do it, or, for one that needs no doing, its limits.
func _how() -> String:
	return "Other hazards still hurt" if _ability == &"thick_coat" else ControlHints.ability(_ability)


func _pictures_height() -> float:
	return PICTURE_GAP + _tallest() + NAME_GAP + _line_height(8) if PICTURES.has(String(_ability)) else 0.0


## The height of the tallest picture, on its plaque.
func _tallest() -> float:
	var most := 0.0
	for p: Array in PICTURES.get(String(_ability), []):
		most = maxf(most, (p[1] as Texture2D).get_height() * PICTURE_SCALE + 2.0 * PLAQUE)
	return most


## The pictures of what the ability works on, side by side from `top` down,
## each on a pale plaque, their names under them.
func _add_pictures(top: float) -> void:
	var row: Array = PICTURES.get(String(_ability), [])
	if row.is_empty():
		return
	var names: Array[PixelText] = []
	var total := PICTURE_SPACE * (row.size() - 1)
	var tallest := _tallest()
	for p: Array in row:
		names.append(PixelText.new(p[0], 8, Color(1, 1, 1, 0.9)))
		total += maxf(names[-1].size.x, p[1].get_width() * PICTURE_SCALE + 2.0 * PLAQUE)
	var x := roundf((size.x - total) / 2.0)
	for i in row.size():
		var texture: Texture2D = row[i][1]
		var plaque := ColorRect.new()
		plaque.color = Color(0.8, 0.76, 0.68)
		plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plaque.size = texture.get_size() * PICTURE_SCALE + Vector2.ONE * 2.0 * PLAQUE
		var width := maxf(names[i].size.x, plaque.size.x)
		plaque.position = Vector2(roundf(x + (width - plaque.size.x) / 2.0), top + tallest - plaque.size.y)
		var picture := TextureRect.new()
		picture.texture = texture
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.size = texture.get_size() * PICTURE_SCALE
		picture.position = Vector2.ONE * PLAQUE
		plaque.add_child(picture)
		names[i].position = Vector2(roundf(x + (width - names[i].size.x) / 2.0), top + tallest + NAME_GAP)
		for node: Control in [plaque, names[i]]:
			add_child(node)
			_pictures.append(node)
		x += width + PICTURE_SPACE


## The pictures and their names, in the screen (for checking the layout).
func picture_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for node in _pictures:
		out.append(Rect2(node.position, node.size))
	return out


## The band: its top and bottom, in the screen (for checking it holds
## everything on it).
func band_rect() -> Rect2:
	return Rect2(_band.position, _band.size) if _band else Rect2()


## What's on the band: the token and each line, in the screen.
func content_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _token:
		out.append(Rect2(_token.position, _token.size))
	for label in _lines:
		out.append(Rect2(label.position, label.size))
	return out


## A line's height with its outline (PixelText's size).
static func _line_height(px: int) -> float:
	var sample := PixelText.new("X", px, Color.WHITE)
	var height := sample.size.y
	sample.free()
	return height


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
		_token.position.y = _token_y + roundf(sin(_time * 2.0) * 1.5)
	if _time >= MAX_TIME:
		close()


## Puts the banner away (fading out, then the game carries on).
func close() -> void:
	if showing and _closing <= 0.0:
		_closing = FADE


func _input(event: InputEvent) -> void:
	if not showing:
		return
	ControlHints.observe(event)
	# While it shows, it takes every press, so nothing reaches the game.
	var press: bool = (event is InputEventScreenTouch and event.pressed) \
			or (event is InputEventMouseButton and event.pressed)
	for action: StringName in [&"jump", &"attack", &"nav_ok", &"nav_back", &"pause", &"special"]:
		if event.is_action_pressed(action):
			press = true
	if press and _time >= MIN_TIME:
		close()
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction \
			or event is InputEventScreenTouch or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
