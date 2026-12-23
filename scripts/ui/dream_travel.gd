class_name DreamTravel
extends TravelScene
## Travelling from bed to bed as a dream: night comes over the room, and the
## bed floats up into it with the cat still asleep, sails over moonlit
## rooftops (the way the bed it's going to lies on the map), and comes down
## where that one stands, the new room fading in round it.
##
## The moon, the clouds and the rooftops are painted once, the first time, at
## half size and shown at 2x like the zone art; each frame only places them.

const LENGTH := 3.0
## Night's all there by COVER, and lifts from DAWN on.
const COVER := 0.75
const DAWN := 2.5
## How far the sky goes by, for what's nearest (px).
const DISTANCE := 760.0
const BED_BACK := preload("res://assets/pickups/bed_back.png")
const BED_FRONT := preload("res://assets/pickups/bed_front.png")
const BED_PAW := preload("res://assets/pickups/bed_paw.png")
## The middle of the cat asleep in a bed, from the bed's foot (CatVisual).
const IN_BED := Vector2(0, -21)
const LAMP := Color(1.0, 0.86, 0.5)
const STAR := Color(1.0, 0.96, 0.84)
const SKY: Array[Color] = [Color("0b0a26"), Color("100d30"), Color("16123c"), Color("1d1748"), Color("261c55"),
		Color("322362"), Color("402b6e"), Color("513579"), Color("664181")]
const STARS := 90
## A fish among the stars, joined up nose to tail and back.
const FISH: Array[Vector2] = [Vector2(0, 0), Vector2(14, -12), Vector2(34, -14), Vector2(52, -2), Vector2(68, -14),
		Vector2(66, 12), Vector2(52, -2), Vector2(34, 12), Vector2(14, 11), Vector2(0, 0)]
const Z: Array[Rect2] = [Rect2(0, 0, 5, 1), Rect2(3, 1, 1, 1), Rect2(2, 2, 1, 1), Rect2(1, 3, 1, 1), Rect2(0, 4, 5, 1)]
## The rooftops' rows, far and near: [speed, height, colour].
const ROOFS := [[0.35, 74, Color("221a4c")], [0.75, 44, Color("150f33")]]
const CLOUD_SHAPES := 3

static var _moon: Texture2D
static var _far_clouds: Array[Texture2D] = []
static var _near_clouds: Array[Texture2D] = []
static var _roofs: Array[Texture2D] = []

var _cat := Sprite2D.new()
var _front := Node2D.new()
var _bed := Vector2.ZERO
var _tilt := 0.0
var _big := 1.0
var _way := 1.0
var _frame := 0


func length() -> float:
	return LENGTH


func cover_time() -> float:
	return COVER


func _ready() -> void:
	super()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _moon == null:
		_paint()
	_cat.material = GameState.coat_materials[GameState.coat]
	_cat.offset = Vector2(0, -2)
	_cat.flip_h = facing > 0.0
	add_child(_cat)
	_front.draw.connect(_draw_front)
	add_child(_front)
	if player != null:
		_frame = (player.get_node("Visual/Sprite") as AnimatedSprite2D).frame
	_way = -1.0 if WorldData.bed_point(to_id).x < WorldData.bed_point(from_id).x else 1.0
	advance()


## 0-1 from `a` to `b` seconds in; and eased.
func _part(a: float, b: float) -> float:
	return clampf((t - a) / (b - a), 0.0, 1.0)


func _ease(a: float, b: float) -> float:
	return smoothstep(0.0, 1.0, _part(a, b))


## A number from 0 to 1, always the same for the same `i` and `k`.
static func _any(i: float, k := 0.0) -> float:
	return fposmod(sin(i * 127.1 + k * 311.7) * 43758.5453, 1.0)


func _night() -> float:
	return minf(_ease(0.0, 0.42), 1.0 - _ease(DAWN, LENGTH - 0.08))


func _gone() -> float:
	return DISTANCE * _way * (_ease(0.4, 2.6) * 0.8 + _part(0.4, 2.6) * 0.2)


func advance() -> void:
	var up := minf(_ease(0.38, 1.05), 1.0 - _ease(2.0, 2.62))
	var aloft := Vector2(size.x * 0.5 + _way * lerpf(-46.0, 46.0, _part(0.5, 2.5)), size.y * 0.56 + 14.0)
	_big = lerpf(1.0, 2.0, up)
	_tilt = (sin(t * 3.4) * 0.07 + _way * 0.05) * up
	_bed = (from_at.lerp(to_at, _ease(COVER, 2.3)).lerp(aloft, up) + Vector2(0.0, sin(t * 5.2) * 5.0 * up)).round()
	var frames: SpriteFrames = GameState.COATS[GameState.coat]
	_cat.texture = frames.get_frame_texture(&"sleep", (_frame + int(t * frames.get_animation_speed(&"sleep"))) % frames.get_frame_count(&"sleep"))
	_cat.position = (_bed + (IN_BED * _big).rotated(_tilt)).round()
	_cat.rotation = _tilt
	_cat.scale = Vector2.ONE * _big
	_front.queue_redraw()


func _draw() -> void:
	var a := _night()
	if a > 0.0:
		_draw_sky(a)
		_draw_roofs(a)
		_draw_clouds(self, _far_clouds, 5, 0.55, size.y * 0.72, 1.0, a)
		_draw_light(a)
	_draw_bed(self, BED_BACK)


func _draw_sky(a: float) -> void:
	var band := size.y / SKY.size()
	for i in SKY.size():
		draw_rect(Rect2(0.0, band * i, size.x, band), Color(SKY[i], a))
	var gone := _gone()
	for i in STARS:
		var at := Vector2(fposmod(_any(i, 1) * size.x - gone * (0.04 + 0.1 * _any(i, 3)), size.x), _any(i, 2) * size.y * 0.72).floor()
		var c := Color(STAR, a * (0.45 + 0.55 * absf(sin(t * (2.0 + _any(i, 4) * 3.0) + i))))
		draw_rect(Rect2(at, Vector2.ONE * (2.0 if i % 5 == 0 else 1.0)), c)
		if i % 15 == 0:  # a few with rays
			c.a *= 0.35
			draw_rect(Rect2(at + Vector2(-2, 0), Vector2(6, 2)), c)
			draw_rect(Rect2(at + Vector2(0, -2), Vector2(2, 6)), c)
	var fish := Vector2(size.x * 0.5 - _way * 40.0 - gone * 0.16 - 34.0, 92.0)
	for i in FISH.size() - 1:
		draw_line(fish + FISH[i], fish + FISH[i + 1], Color(0.75, 0.8, 1.0, a * 0.22), 1.0)
		draw_rect(Rect2((fish + FISH[i]).floor() - Vector2.ONE, Vector2(3, 3)), Color(1, 1, 1, a * 0.9))
	draw_rect(Rect2((fish + Vector2(13, -2)).floor(), Vector2(2, 2)), Color(1, 1, 1, a))  # its eye
	var moon := Vector2(size.x * 0.5 + _way * 150.0 - gone * 0.16, 78.0)
	for ring: Array in [[56.0, 0.06], [46.0, 0.09]]:
		_disc(moon, ring[0], Color(1.0, 0.93, 0.7, a * ring[1]))
	_put(self, _moon, moon - _moon.get_size(), a)


func _draw_roofs(a: float) -> void:
	for i in ROOFS.size():
		var wide := _roofs[i].get_width() * 2.0
		var x := -fposmod(_gone() * ROOFS[i][0], wide)
		while x < size.x:
			_put(self, _roofs[i], Vector2(x, size.y - _roofs[i].get_height() * 2.0), a)
			x += wide


func _draw_clouds(on: CanvasItem, shapes: Array[Texture2D], count: int, speed: float, top: float, kind: float, a: float) -> void:
	var span := size.x + 200.0
	for i in count:
		var shape := shapes[i % shapes.size()]
		var at := Vector2(fposmod(_any(i, 20 + kind) * span - _gone() * speed, span) - 100.0, top + _any(i, 24 + kind) * 46.0)
		_put(on, shape, at - shape.get_size(), a)


## The light about the bed, and the sparks it leaves behind it.
func _draw_light(a: float) -> void:
	if t < 0.36 or t > 2.62:
		return
	for ring: Array in [[58.0, 0.05], [42.0, 0.08], [28.0, 0.12]]:
		_disc(_bed + Vector2(0, -12) * _big, ring[0] * (0.6 + 0.55 * _big), Color(LAMP, ring[1] * a))
	for i in 26:
		var life := fposmod(t * 1.1 + i * 0.137, 1.0)
		var at := _bed + Vector2(-_way * (14.0 * _big + life * 190.0), -8.0 * _big + sin(i * 2.4 + t * 2.0) * (5.0 + 14.0 * life))
		draw_rect(Rect2((at / 2.0).floor() * 2.0, Vector2.ONE * (4.0 if i % 6 == 0 else 2.0)), Color(LAMP, a * (1.0 - life) * minf(1.0, (t - 0.36) * 3.0)))


## The bed's far side goes behind the cat, its near one over it.
func _draw_bed(on: CanvasItem, side: Texture2D) -> void:
	on.draw_set_transform(_bed, _tilt, Vector2.ONE * _big)
	var area := side.get_size() * CatBed.SCALE
	on.draw_texture_rect(side, Rect2(Vector2(-area.x / 2.0, -BED_BACK.get_height() - area.y / 2.0), area), false)
	if side == BED_FRONT:
		on.draw_texture(BED_PAW, Vector2(-0.5, -5.0) - BED_PAW.get_size() / 2.0)
	on.draw_set_transform(Vector2.ZERO)


func _draw_front() -> void:
	_draw_bed(_front, BED_FRONT)
	var a := _night()
	if a <= 0.0:
		return
	# Clouds nearer than the bed, only once it's up: they'd hide the cat in it.
	_draw_clouds(_front, _near_clouds, 4, 1.35, size.y * 0.86, 2.0, a * minf(_ease(0.55, 1.0), 1.0 - _ease(2.05, 2.45)))
	for i in 3:
		var life := fposmod(t * 0.7 + i / 3.0, 1.0)
		var at := _bed + Vector2(facing * 10.0 - _way * life * 26.0 + sin(life * 6.0) * 3.0, -32.0 * _big - life * 34.0)
		_front.draw_set_transform(at.round(), 0.0, Vector2.ONE * (1 + int(life * 2.0 + _big - 1.0)))
		for stroke in Z:
			_front.draw_rect(stroke, Color(1, 1, 1, sin(life * PI) * a))
	_front.draw_set_transform(Vector2.ZERO)


func _put(on: CanvasItem, art: Texture2D, at: Vector2, a: float) -> void:
	on.draw_texture_rect(art, Rect2(at.round(), art.get_size() * 2.0), false, Color(1, 1, 1, a))


func _disc(at: Vector2, radius: float, color: Color) -> void:
	var middle := (at / 2.0).floor() * 2.0
	var n := int(radius / 2.0)
	for y in range(-n, n + 1):
		var half := _half_width(n, y)
		draw_rect(Rect2(middle + Vector2(-half, y) * 2.0, Vector2(half * 4.0 + 2.0, 2.0)), color)


static func _half_width(n: int, y: int) -> int:
	return roundi(sqrt(maxf(0.0, (n + 0.4) * (n + 0.4) - y * y)))


# --- Painting, once ---------------------------------------------------------------

static func _paint() -> void:
	_moon = _paint_moon()
	for i in CLOUD_SHAPES:
		_far_clouds.append(_paint_cloud(i, Color("6d548f"), Color("8a6ca6")))
		_near_clouds.append(_paint_cloud(i + CLOUD_SHAPES, Color("9a80b4"), Color("c6b0d4")))
	for i in ROOFS.size():
		_roofs.append(_paint_roofs(i, ROOFS[i][1] / 2, ROOFS[i][2]))


static func _sheet(w: int, h: int) -> Image:
	return Image.create_empty(w, h, false, Image.FORMAT_RGBA8)


static func _dab(on: Image, x: int, y: int, w: int, h: int, color: Color) -> void:
	on.fill_rect(Rect2i(x, y, w, h), color)


static func _dot(on: Image, at: Vector2i, n: int, color: Color) -> void:
	for y in range(-n, n + 1):
		var half := _half_width(n, y)
		_dab(on, at.x - half, at.y + y, half * 2 + 1, 1, color)


## A full moon with a cat's ears, asleep.
static func _paint_moon() -> Texture2D:
	var img := _sheet(49, 49)
	var m := Vector2i(24, 26)
	var ink := Color(0.45, 0.32, 0.3)
	for side: int in [-1, 1]:
		for y in 11:
			_dab(img, m.x + side * 10 - y / 2, m.y - 22 + y, y + 1, 1, Color(0.98, 0.9, 0.68))
		for y in 6:
			_dab(img, m.x + side * 10 - y / 2, m.y - 18 + y, y + 1, 1, Color(0.93, 0.72, 0.6))
	_dot(img, m, 16, Color(0.98, 0.9, 0.68))
	_dot(img, m + Vector2i(-1, -1), 13, Color(1.0, 0.95, 0.78))
	for crater: Array in [[Vector2i(8, 6), 2], [Vector2i(-9, 7), 1], [Vector2i(2, -10), 2]]:
		_dot(img, m + crater[0], crater[1], Color(0.92, 0.82, 0.58))
	for side: int in [-1, 1]:
		_dab(img, m.x + side * 6 - 2, m.y - 2, 1, 1, ink)
		_dab(img, m.x + side * 6 - 1, m.y - 1, 3, 1, ink)
		_dab(img, m.x + side * 6 + 2, m.y - 2, 1, 1, ink)
	_dab(img, m.x, m.y + 2, 1, 1, ink)
	for x: int in [-2, -1, 1, 2]:
		_dab(img, m.x + x, m.y + (3 if absi(x) == 2 else 4), 1, 1, ink)
	return ImageTexture.create_from_image(img)


static func _paint_cloud(seed_: int, under: Color, over: Color) -> Texture2D:
	var img := _sheet(62, 30)
	for layer: Array in [[under, 2], [over, 0]]:
		for puff in 5:
			var off := absi(puff - 2)
			_dot(img, Vector2i(31 + int((puff - 2) * 8.5), 14 + off * 2 + layer[1]), int((8.5 - off * 2.0) * (0.8 + 0.4 * _any(seed_ * 7 + puff, 23))), layer[0])
	return ImageTexture.create_from_image(img)


## A stretch of terraced roofs, which joins up end to end, some windows lit.
static func _paint_roofs(row: int, height: int, color: Color) -> Texture2D:
	const HOUSES := 14
	const STEP := 29
	var h := height + 26
	var img := _sheet(HOUSES * STEP, h)
	for i in HOUSES:
		var top := h - height - int(_any(i, row + 1) * 13.0)
		var wide := 29 + int(_any(i, row + 6) * 8.0)
		for go: int in [0, -HOUSES * STEP]:  # past the end, on at the start
			var x := i * STEP + go
			_dab(img, x, top, wide, h - top, color)
			for y in 11:
				_dab(img, x - 2 + y, top - 1 - y, maxi(wide + 4 - y * 2, 0), 1, color)
			_dab(img, x + int(wide * 0.7), top - 13, 4, 12, color)
	for i in HOUSES:
		if _any(i, row + 10) > 0.35:
			var at := Vector2i(i * STEP + 5 + int(_any(i, 7) * 10.0), h - height - int(_any(i, row + 1) * 13.0) + 4)
			for pane: int in [0, 2]:
				_dab(img, at.x + pane, at.y, 1, 5, Color("e0ad5e"))
	return ImageTexture.create_from_image(img)
