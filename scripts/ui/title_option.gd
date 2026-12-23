class_name TitleOption
extends Control
## A title screen menu option: pixel text (Press Start 2P), white with a
## black outline; when selected, glowing yellow, the glow gently pulsing.
## Hovering it with the mouse selects it; clicking it chooses it.

signal hovered
signal chosen

## (Imported crisp: no antialiasing, hinting or subpixel positioning; see
## its .import.)
const FONT := preload("res://assets/fonts/PressStart2P.ttf")
## The font's pixels are 8 to the em: 16 (the default) draws each at 2x2
## screen pixels, 8 at 1x1.
var font_size := 16
## One font pixel, in screen pixels: the outline's width.
var px := 2
const WHITE := Color(1, 1, 1)
const YELLOW := Color(1.0, 0.87, 0.3)
const GLOW := Color(1.0, 0.78, 0.15)
const OUTLINE := Color(0.06, 0.04, 0.08)
const GREY := Color(0.55, 0.53, 0.58)

var text := ""
var selected := false:
	set(value):
		selected = value
		queue_redraw()
## Greyed out: it can be selected (to say why), but not chosen.
var disabled := false:
	set(value):
		disabled = value
		queue_redraw()
var _time := 0.0


func _init(label := "", size_px := 16) -> void:
	text = label
	font_size = size_px
	px = maxi(1, size_px / 8)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	custom_minimum_size = Vector2(w + 8 * px, font_size + 6 * px)
	size = custom_minimum_size
	mouse_entered.connect(func() -> void: hovered.emit())


## Changes the option's text (and its size to fit).
func set_text(label: String) -> void:
	text = label
	var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	custom_minimum_size = Vector2(w + 8 * px, font_size + 6 * px)
	size = custom_minimum_size
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()  # first: being chosen can take it out of the tree at once
		chosen.emit()


func _process(delta: float) -> void:
	if selected:
		_time += delta
		queue_redraw()


## Where the text's baseline starts, centred in the option.
func _origin() -> Vector2:
	var w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	return Vector2(roundf((size.x - w) / 2.0), roundf((size.y + font_size) / 2.0) - px)


func _draw() -> void:
	var at := _origin()
	if selected and not disabled:
		# The glow: the text again in soft yellow, in steps further out,
		# pulsing.
		var pulse := 0.75 + 0.25 * sin(_time * 4.0)
		for ring: Array in [[3 * px, 0.12], [2 * px, 0.2], [px, 0.3]]:
			var c := GLOW
			c.a = ring[1] * pulse
			var r: int = ring[0]
			for off: Vector2 in [Vector2(-r, 0), Vector2(r, 0), Vector2(0, -r), Vector2(0, r),
					Vector2(-r, -r) * 0.7, Vector2(r, -r) * 0.7, Vector2(-r, r) * 0.7, Vector2(r, r) * 0.7]:
				draw_string(FONT, at + off.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, c)
	# A crisp black outline (one font pixel all round), then the text.
	for dx in [-px, 0, px]:
		for dy in [-px, 0, px]:
			if dx != 0 or dy != 0:
				draw_string(FONT, at + Vector2(dx, dy), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, OUTLINE)
	draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, (GREY.lightened(0.35) if selected else GREY) if disabled else (YELLOW if selected else WHITE))
