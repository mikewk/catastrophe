class_name HealingBeam
extends Area2D
## Sunlight to heal in: while the cat stands still in it on the ground, it
## gains half a heart every HALF_HEART seconds (sooner with a bonus from a skill
## or equipment: GameState.set_beam_healing_modifier). Moving, jumping,
## attacking or being hit pauses that; walking out starts the half heart in
## progress again.
## There's no end to it, but it saves nothing, refills no energy and brings no
## enemies back: that's what cat beds are for.
##
## Outdoors it's a shaft of sun, narrow at the top; indoors a curtain of light
## (CURTAINS), in its zone's colour. With no hearts to heal, it's dimmer. The
## cat glows as it heals (cat_palette.gdshader), with its hearts over its head
## and small ones floating up; when they're full, it flashes and they burst out.
##
## Placed by a room's decor file: `sun x y` (tools/bake_room.gd), which works
## out how tall it is. Its origin is the middle of its foot, on the floor. No
## enemy may be placed within its attack distance of one (SpawnRules).

const BEAM := preload("res://shaders/healing_beam.gdshader")
const HALF_HEART := 0.75
## How far either side of its middle the cat can stand.
const REACH := 26.0
const WIDTH := 128.0
const GROUND := 14.0
## Zones whose beams are curtains of light: the indoor ones.
const CURTAINS := ["house", "basement", "sewer", "barn"]
## Each zone's light, and its brightest.
const LIGHTS := {
	"house": [Color("ffbe45"), Color("ffeeb8")], "basement": [Color("ffc868"), Color("ffeec4")],
	"sewer": [Color("ecc860"), Color("fff2c0")], "barn": [Color("ffb03c"), Color("ffe9a8")],
	"alley": [Color("e8cf96"), Color("fff4d6")], "rooftop": [Color("ff8c3c"), Color("ffdfa8")],
	"park": [Color("ffd95a"), Color("fff6c0")], "dark_forest": [Color("6f98ff"), Color("d8e5ff")],
}
const HEART := Color("ff4d5e")
const HEART_EMPTY := Color("4a3a46")
const HEART_RISING := Color("ff8fa8")
const HEART_EDGE := Color(0.08, 0.05, 0.1)
const HEART_ROWS: Array[Rect2i] = [Rect2i(1, 0, 2, 1), Rect2i(4, 0, 2, 1), Rect2i(0, 1, 7, 2), Rect2i(1, 3, 5, 1), Rect2i(2, 4, 3, 1), Rect2i(3, 5, 1, 1)]
## Its hearts, over the cat: how far up, and how many to a row.
const HEARTS_UP := 50.0
const PER_ROW := 8
const BURST_TIME := 0.9
const MOTES := 14

## The zone whose light it is.
@export var zone := "house"
## From the floor to its top, px; and whether that's a ceiling or open air.
@export var tall := 150.0
@export var open_top := true

var _cat: Player
var _light: ShaderMaterial
var _over: Node2D
var _time := 0.0
var _progress := 0.0  # s toward the next half heart
var _healing := 0.0   # 0-1, eased: how much the healing shows
var _rest := 0.0
var _since_gain := 9.0
var _since_full := 9.0
var _dressed := false  # the cat's material is showing it


func _ready() -> void:
	var rect := ColorRect.new()
	rect.size = Vector2(WIDTH, tall + GROUND)
	rect.position = Vector2(-WIDTH / 2.0, -tall)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light = ShaderMaterial.new()
	_light.shader = BEAM
	rect.material = _light
	add_child(rect)
	var colors: Array = LIGHTS.get(zone, LIGHTS.house)
	for p: Array in [[&"curtain", is_curtain()], [&"area", rect.size], [&"ground", GROUND], [&"tall", tall],
			[&"open_top", open_top], [&"color", colors[0]], [&"bright", colors[1]]]:
		_light.set_shader_parameter(p[0], p[1])
	_over = Node2D.new()
	_over.name = "Over"
	_over.z_index = 5
	_over.draw.connect(_draw_over)
	add_child(_over)
	_rest = 1.0 if _is_full() else 0.0

	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(REACH * 2.0, 20.0)
	shape.shape = box
	shape.position = Vector2(0.0, -10.0)
	add_child(shape)
	collision_layer = 0
	collision_mask = 4  # the cat
	monitorable = false
	body_entered.connect(func(body: Node2D) -> void:
			if body is Player:
				_cat = body)
	body_exited.connect(func(body: Node2D) -> void:
			if body == _cat:
				_cat = null
				_progress = 0.0)


func _exit_tree() -> void:
	_undress()


func is_curtain() -> bool:
	return zone in CURTAINS


func _is_full() -> bool:
	return GameState.hearts >= GameState.max_hearts


## Whether it's healing the cat now.
func is_healing() -> bool:
	return _cat != null and not _is_full() and _cat.is_still()


func _physics_process(delta: float) -> void:
	if not is_healing():
		return
	_progress += delta * GameState.beam_healing_multiplier()
	if _progress < HALF_HEART:
		return
	_progress -= HALF_HEART
	_since_gain = 0.0
	GameState.heal(0.5)
	if _is_full():
		_since_full = 0.0


func _process(delta: float) -> void:
	_time += delta
	_since_gain += delta
	_since_full += delta
	_healing = move_toward(_healing, 1.0 if is_healing() else 0.0, delta * 3.0)
	_rest = move_toward(_rest, 1.0 if _is_full() and _since_full > 0.5 else 0.0, delta * 1.8)
	for p: Array in [[&"time", _time], [&"healing", _healing], [&"burst", _flash(3.5)], [&"rest", _rest]]:
		_light.set_shader_parameter(p[0], p[1])
	if _cat != null and (_healing > 0.0 or _since_full < BURST_TIME):
		_dress()
	elif _dressed:
		_undress()
	_over.queue_redraw()


## Dying away from 1 as the hearts fill.
func _flash(rate: float) -> float:
	return exp(-_since_full * rate) if _since_full < BURST_TIME * 1.5 else 0.0


func _dress() -> void:
	var colors: Array = LIGHTS.get(zone, LIGHTS.house)
	var coat: ShaderMaterial = GameState.coat_materials[GameState.coat]
	for p: Array in [[&"heal", _healing], [&"heal_flash", _flash(4.0)], [&"heal_time", _time], [&"heal_ripples", is_curtain()],
			[&"heal_color", colors[0]], [&"heal_bright", colors[1]]]:
		coat.set_shader_parameter(p[0], p[1])
	_dressed = true


func _undress() -> void:
	if _dressed:
		_dressed = false
		for coat in GameState.coat_materials:
			coat.set_shader_parameter(&"heal", 0.0)
			coat.set_shader_parameter(&"heal_flash", 0.0)


# --- Drawing ------------------------------------------------------------------------

## A number from 0 to 1, always the same for the same `i` and `k`.
static func _any(i: float, k: float) -> float:
	return fposmod(sin(i * 127.1 + k * 311.7) * 43758.5453, 1.0)


func _draw_over() -> void:
	var bright: Color = LIGHTS.get(zone, LIGHTS.house)[1]
	_draw_motes(bright)
	if _cat == null:
		return
	var feet := (_cat.global_position - global_position).round()
	var row := maxf(_healing, 1.0 - clampf((_since_full - BURST_TIME) / 0.4, 0.0, 1.0))
	if row > 0.0:
		_draw_hearts(feet, row)
	if _healing > 0.0:
		_draw_rising(feet, _healing)
	if _since_full < BURST_TIME:
		_draw_burst(feet, bright)


## Dust in the light: drifting down a shaft, up a curtain.
func _draw_motes(bright: Color) -> void:
	for i in MOTES:
		var life := fposmod(_time * 0.2 + _any(i, 1), 1.0)
		var up := life if is_curtain() else 1.0 - life
		var half := 25.0 if is_curtain() else 0.85 * lerpf(29.0, 4.0, up)
		var high := up * (minf(tall, 110.0) if is_curtain() else tall * (0.75 if open_top else 1.0))
		var at := Vector2((_any(i, 2) * 2.0 - 1.0) * half + (sin(life * 7.0 + i) * 4.0 if is_curtain() else 0.0), -high)
		_over.draw_rect(Rect2((at / 2.0).floor() * 2.0, Vector2(2, 2)), Color(bright, sin(life * PI) * 0.8 * (1.0 - 0.5 * _rest)))


func _draw_hearts(feet: Vector2, alpha: float) -> void:
	var many := GameState.max_hearts
	var latest := ceili(GameState.hearts) - 1
	for i in many:
		var in_row := mini(PER_ROW, many - i / PER_ROW * PER_ROW)
		var at := feet + Vector2(-in_row * 5.0 + (i % PER_ROW) * 10.0 + 1.0, -HEARTS_UP - float(i / PER_ROW) * 9.0)
		if _since_full < BURST_TIME:
			at.y -= 4.0 * sin(clampf((_since_full - i * 0.07) / 0.25, 0.0, 1.0) * PI)
		elif i == latest and _since_gain < 0.15:
			at.y -= 2.0
		_draw_heart(at.round(), clampf(GameState.hearts - i, 0.0, 1.0), alpha, HEART)


## Small hearts floating up past the row: either side of it, and over it.
func _draw_rising(feet: Vector2, alpha: float) -> void:
	for i in 3:
		var life := fposmod(_time * 0.75 + i / 3.0, 1.0)
		var from: Vector2 = [Vector2(-32, -12), Vector2(-3, -58), Vector2(25, -12)][i]
		var at := Vector2(from.x * (1.0 - 0.25 * life) + sin(life * 6.0 + i) * 3.0, from.y - life * (34.0 if i == 1 else 66.0))
		_draw_heart((feet + at).round(), 1.0, minf(1.0, sin(life * PI) * 2.2) * alpha, HEART_RISING)


func _draw_burst(feet: Vector2, bright: Color) -> void:
	var k := _since_full / BURST_TIME
	if not is_curtain():
		_over.draw_arc(feet + Vector2(0, -14), 12.0 + 64.0 * k, 0.0, TAU, 48, Color(bright, 1.0 - k), 3.0)
	for i in 9:
		var out := Vector2.from_angle(-PI * (i + 0.5) / 9.0) * (14.0 + 66.0 * sqrt(k))
		_draw_heart((feet + Vector2(-3, -20) + out).round(), 1.0, 1.0 - k, HEART_RISING)


## A 7x6 heart, outlined, filled from the left.
func _draw_heart(at: Vector2, fill: float, alpha: float, color: Color) -> void:
	for r in HEART_ROWS:
		_over.draw_rect(Rect2(at + Vector2(r.position) - Vector2.ONE, Vector2(r.size) + Vector2(2, 2)), Color(HEART_EDGE, alpha))
	var full := Rect2(0.0, 0.0, 7.0 if fill >= 1.0 else (4.0 if fill > 0.0 else 0.0), 6.0)
	for r in HEART_ROWS:
		_over.draw_rect(Rect2(at + Vector2(r.position), r.size), Color(HEART_EMPTY, alpha) if fill < 1.0 else Color(color, alpha))
		var part := Rect2(r).intersection(full)
		if fill < 1.0 and part.has_area():
			_over.draw_rect(Rect2(at + part.position, part.size), Color(color, alpha))
