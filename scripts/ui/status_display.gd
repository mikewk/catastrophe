extends Control
## Draws the heart row, the energy bar and, once an ability that uses stamina
## has been found, the stamina bar below it. The energy bar is split into
## segments of one special each, the stamina bar into one double jump each.

const HEART_FULL := Color("e5484d")
const HEART_EMPTY := Color("4a3a46")
const ENERGY := Color("7fd8ff")
const ENERGY_BG := Color("2a3340")
const DENIED := Color("e5484d")
const PX_PER_ENERGY := 1.2
const STAMINA := Color("f2d14b")
const STAMINA_BG := Color("40391f")
const PX_PER_STAMINA := 1.5
const BAR_HEIGHT := 6.0

var _denied_timer := 0.0
var _stamina_denied_timer := 0.0


func _ready() -> void:
	GameState.hearts_changed.connect(func(_c: int, _m: int) -> void: queue_redraw())
	GameState.energy_changed.connect(func(_c: float, _m: float) -> void: queue_redraw())
	GameState.energy_denied.connect(func() -> void: _denied_timer = 0.3)
	GameState.stamina_changed.connect(func(_c: float, _m: float) -> void: queue_redraw())
	GameState.stamina_denied.connect(func() -> void: _stamina_denied_timer = 0.3)
	GameState.ability_unlocked.connect(func(_a: StringName) -> void: queue_redraw())
	GameState.abilities_reset.connect(queue_redraw)


func _process(delta: float) -> void:
	if _denied_timer > 0.0 or _stamina_denied_timer > 0.0:
		_denied_timer -= delta
		_stamina_denied_timer -= delta
		queue_redraw()


func _draw() -> void:
	for i in GameState.max_hearts:
		_draw_heart(Vector2(8 + i * 13, 8), HEART_FULL if i < GameState.hearts else HEART_EMPTY)

	_draw_bar(Vector2(8, 22), GameState.energy, GameState.max_energy, PX_PER_ENERGY,
			GameState.SPECIAL_COST, DENIED if _denied_timer > 0.0 else ENERGY, ENERGY_BG)
	if GameState.uses_stamina():
		_draw_bar(Vector2(8, 32), GameState.stamina, GameState.max_stamina, PX_PER_STAMINA,
				GameState.stamina_cost(GameState.DOUBLE_JUMP_STAMINA),
				DENIED if _stamina_denied_timer > 0.0 else STAMINA, STAMINA_BG)


## A bar with a black outline, divided by tick marks every `segment`.
func _draw_bar(pos: Vector2, value: float, maximum: float, px_per_unit: float,
		segment: float, color: Color, background: Color) -> void:
	var bar := Rect2(pos, Vector2(maximum * px_per_unit, BAR_HEIGHT))
	draw_rect(bar.grow(1), Color.BLACK)
	draw_rect(bar, background)
	var fill := bar
	fill.size.x = value * px_per_unit
	draw_rect(fill, color)
	if segment <= 0.0:
		return
	var at := segment
	while at < maximum - 0.01:
		var x := bar.position.x + roundf(at * px_per_unit)
		draw_line(Vector2(x, bar.position.y), Vector2(x, bar.end.y), Color.BLACK, 1.0)
		at += segment


func _draw_heart(pos: Vector2, color: Color) -> void:
	# 11x10 pixel heart.
	draw_rect(Rect2(pos + Vector2(1, 0), Vector2(3, 1)), color)
	draw_rect(Rect2(pos + Vector2(7, 0), Vector2(3, 1)), color)
	draw_rect(Rect2(pos + Vector2(0, 1), Vector2(11, 4)), color)
	draw_rect(Rect2(pos + Vector2(1, 5), Vector2(9, 2)), color)
	draw_rect(Rect2(pos + Vector2(3, 7), Vector2(5, 2)), color)
	draw_rect(Rect2(pos + Vector2(5, 9), Vector2(1, 1)), color)
