class_name PixelText
extends Control
## A line of pixel text (Press Start 2P) with a crisp black outline, a font
## pixel wide, sized to fit: the title screen's version number, say. Set
## `align_right` to grow it leftward from its position's right edge.

const FONT := preload("res://assets/fonts/PressStart2P.ttf")
const OUTLINE := Color(0.06, 0.04, 0.08)

var text := ""
var font_size := 8
var color := Color(1, 1, 1, 0.85)


func _init(line := "", size_px := 8, tint := Color(1, 1, 1, 0.85)) -> void:
	text = line
	font_size = size_px
	color = tint
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var px := maxi(1, font_size / 8)
	size = Vector2(FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 2 * px, font_size + 2 * px)


func _draw() -> void:
	var px := maxi(1, font_size / 8)
	var at := Vector2(px, font_size + px)
	for dx in [-px, 0, px]:
		for dy in [-px, 0, px]:
			if dx != 0 or dy != 0:
				draw_string(FONT, at + Vector2(dx, dy), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, OUTLINE)
	draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
