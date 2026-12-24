class_name ReplyList
extends MenuList
## A menu whose options line up on the left, each a plain line with an arrow
## by the one selected: the cat's replies in a talk bubble (dark on cream),
## and the journal's quests (`on_dark`).

var on_dark := false


func _make_option(label: String) -> TitleOption:
	var option := Line.new(label, font_size)
	option.on_dark = on_dark
	return option


func _lay_out() -> void:
	super()
	for option in options:
		option.position.x = 0.0


class Line:
	extends TitleOption
	const INK := Color("33283a")
	const PICKED := Color("b03a2e")
	var on_dark := false
	## Drawn before the text (a done quest's tick).
	var faint := false

	func _draw() -> void:
		var colour := (Color("e5edf9") if on_dark else INK) if not selected else (Color("ffda67") if on_dark else PICKED)
		if faint and not selected:
			colour.a = 0.55
		if selected:
			draw_rect(Rect2(Vector2.ZERO, size), Color(colour, 0.13))
			var nudge := roundf(sin(_time * 6.0) * 0.6 + 0.4)
			var y := roundf(size.y / 2.0)
			for i in 4:
				draw_rect(Rect2(nudge + i, y - (3 - i), 1.0, 2.0 * (3 - i) + 1.0), colour)
		draw_string(FONT, Vector2(9.0, roundf((size.y + font_size) / 2.0)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)
