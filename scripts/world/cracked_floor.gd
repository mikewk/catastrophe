class_name CrackedFloor
extends StaticBody2D
## A stretch of cracked floor: solid ground that a Pounce Slam smashes through
## (Player: POUNCE_SLAM). It's drawn with the zone's own floor tiles, darkened,
## and light shows through the cracks in them, yellow or silver, whichever
## stands out better on that floor (GLOWS), a brighter pulse running out from
## the middle. It shatters into pieces of those same tiles; one block of it
## goes all at once, and the cat goes on down, through the next one too if
## there is one. A plain Pounce only shakes it, dust falling from the cracks.
##
## In the world it's gone for good (a world flag, so it's saved); in the test
## rooms it's back when the room's entered again.
##
## Placed by the room baker from blocks of K cells (tools/bake_room.gd). Its
## origin is the block's top-left corner.

const TILE := 16.0
const ART := 8.0  # an art tile, px, shown at 2x
const PLACEHOLDER := Color("6b6470")

enum Glow { YELLOW, SILVER }
## The light in the cracks, its brightest, and the dark the floor sinks into.
const LIGHT: Array[Color] = [Color("ffd23c"), Color("b4c0d0")]
const BRIGHT: Array[Color] = [Color("fff7c4"), Color("ffffff")]
const DEEP: Array[Color] = [Color(0.30, 0.20, 0.02), Color(0.13, 0.15, 0.20)]
## Which light suits each floor, by its tileset and finish (floor_type):
## yellow on greys, dark ground and brick, silver on wood and where the floor
## has gold or orange of its own. Every floor there is has a line.
const GLOWS := {
	"alley/Ground": Glow.YELLOW,
	"basement/Ground": Glow.YELLOW,
	"sewer/Ground": Glow.YELLOW,
	"house/Ground": Glow.SILVER,
	"house/Carpet": Glow.SILVER,
	"house/Quarry": Glow.YELLOW,
	"barn/Ground": Glow.SILVER,
	"rooftop/Ground": Glow.SILVER,
	"park/Ground": Glow.YELLOW,
	"dark_forest/Ground": Glow.YELLOW,
}
const PULSE := 1.2  # s from one pulse to the next
const STEP := 0.05  # s between redraws

@export var size_cells := Vector2i(3, 1)
## The zone's tiles, and which of them each cell shows (its place in the
## atlas), left to right, top to bottom.
@export var tile_set: TileSet
@export var tiles: Array[Vector2i] = []

var _shake := 0.0
var _smashed := false
var _cracks: Array[Vector2i] = []  # pixels of 2 px, from its corner
var _glow := Glow.YELLOW
var _drawn := -1  # the redraw it's showing


func _ready() -> void:
	if GameState.has_world_flag(_flag_key()):
		queue_free()
		return
	GameState.world_flag_set.connect(_on_flag_set)
	add_to_group(&"cracked_floors")
	add_to_group(&"unsafe_ground")  # it may be gone when the cat's sent back
	collision_layer = 1
	collision_mask = 0
	var rect := RectangleShape2D.new()
	rect.size = Vector2(size_cells) * TILE
	var shape := CollisionShape2D.new()
	shape.shape = rect
	shape.position = rect.size / 2.0
	add_child(shape)
	_run_cracks()
	_glow = GLOWS.get(floor_type(), Glow.YELLOW)


## The room it's in, by its id.
func _room_id() -> String:
	return (owner as Room).room_id if owner is Room else ""


## Remembered by its room and place.
func _flag_key() -> String:
	var cell := Vector2i(position / TILE)
	return "cracked:%s:%d,%d" % [_room_id(), cell.x, cell.y]


## Broken by a quest (a "world" reward) while the cat's here.
func _on_flag_set(key: String) -> void:
	if key == _flag_key() and not _smashed:
		smash(area().get_center())


func area() -> Rect2:
	return Rect2(global_position, Vector2(size_cells) * TILE)


func is_smashed() -> bool:
	return _smashed


## Smashed from above, by a cat landing at `from`: it shatters.
func smash(from: Vector2) -> void:
	if _smashed:
		return
	var shards := FloorShards.new()
	shards.position = position
	shards.burst(self, from - global_position)
	get_parent().add_child(shards)
	_go()


## Out of the way with no fuss, if it's over an opening from `x0` to `x1`
## (the cat's coming up through it).
func clear_over(x0: float, x1: float) -> void:
	var a := area()
	if not _smashed and a.position.x < x1 and a.end.x > x0:
		_go()


func _go() -> void:
	_smashed = true
	if WorldData.has_room(_room_id()):
		GameState.set_world_flag(_flag_key())
	collision_layer = 0
	remove_from_group(&"cracked_floors")
	hide()
	queue_free()


## A plain Pounce on it: it shudders, and dust falls.
func shake() -> void:
	_shake = 0.3
	queue_redraw()


func _process(delta: float) -> void:
	var step := int(GameState.game_time() / STEP)
	if _shake > 0.0:
		_shake = maxf(_shake - delta, 0.0)
		queue_redraw()
	elif step != _drawn:
		queue_redraw()
	_drawn = step


## What the floor's made of: its tileset and finish, such as house/Quarry
## (from its first tile's name, Quarry_05_1).
func floor_type() -> String:
	if tile_set == null or tiles.is_empty():
		return ""
	var names: Dictionary = tile_set.get_meta(&"tiles", {})
	for tile_name: String in names:
		if names[tile_name] == tiles[0]:
			return "%s/%s" % [tile_set.resource_path.get_file().trim_suffix("_tileset.tres"), tile_name.get_slice("_", 0)]
	return ""


## The part of the atlas a cell shows.
func tile_region(i: int) -> Rect2:
	return Rect2(Vector2(tiles[i]) * ART, Vector2(ART, ART))


func atlas() -> Texture2D:
	if tile_set == null or tiles.is_empty():
		return null
	return (tile_set.get_source(tile_set.get_source_id(0)) as TileSetAtlasSource).texture


## Works out the cracks: a jagged one from side to side, and others off it to
## the top and bottom, always the same for the same place.
func _run_cracks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(_flag_key())
	var w := size_cells.x * 8
	var h := size_cells.y * 8
	var y := h / 2
	for x in range(1, w - 1):
		_cracks.append(Vector2i(x, y))
		if rng.randf() < 0.45:
			y = clampi(y + rng.randi_range(-1, 1), 2, h - 3)
			_cracks.append(Vector2i(x, y))
	var at := rng.randi_range(2, 4)
	while at < w - 2:
		for dir: int in [-1, 1]:
			var x := at
			var yy := h / 2
			while yy >= 0 and yy < h:
				_cracks.append(Vector2i(x, yy))
				yy += dir
				if rng.randf() < 0.5:
					x = clampi(x + rng.randi_range(-1, 1), 0, w - 1)
					_cracks.append(Vector2i(x, clampi(yy, 0, h - 1)))
		at += rng.randi_range(5, 8)


func _draw() -> void:
	var jolt := Vector2(roundf(sin(_shake * 90.0)), 0.0) if _shake > 0.0 else Vector2.ZERO
	var tex := atlas()
	for y in size_cells.y:
		for x in size_cells.x:
			var to := Rect2(Vector2(x, y) * TILE + jolt, Vector2(TILE, TILE))
			if tex != null:
				draw_texture_rect_region(tex, to, tile_region(y * size_cells.x + x))
			else:
				draw_rect(to, PLACEHOLDER)
	_draw_glow(jolt)
	if _shake > 0.0:
		var fall := (0.3 - _shake) * 70.0
		for i in size_cells.x * 2:
			draw_rect(Rect2(Vector2(4 + i * 8, size_cells.y * TILE + fall * (0.6 + 0.4 * (i % 3))), Vector2(2, 2)), Color(0.85, 0.8, 0.72, _shake * 3.0))


## The floor darkened, darker still about the cracks (so they show on pale
## floors too), and the light in them.
func _draw_glow(jolt: Vector2) -> void:
	var light := LIGHT[_glow]
	var bright := BRIGHT[_glow]
	var deep := DEEP[_glow]
	var box := Rect2(jolt, Vector2(size_cells) * TILE)
	draw_rect(box, Color(deep, 0.35))
	for p in _cracks:
		draw_rect(Rect2(Vector2(p) * 2.0 + jolt, Vector2(2, 2)).grow(2.0).intersection(box), Color(deep.darkened(0.5), 0.55))
	var beat := GameState.game_time() / PULSE
	var dim := light.darkened(0.14 - 0.14 * sin(beat * TAU))
	var middle := size_cells.x * 4.0
	var front := fposmod(beat, 1.0) * 1.5  # how far out the pulse is
	for p in _cracks:
		var near := maxf(0.0, 1.0 - absf(absf(p.x - middle) / middle - front) * 4.0)
		draw_rect(Rect2(Vector2(p) * 2.0 + jolt, Vector2(2, 2)), dim.lerp(bright, near * 0.75))
	draw_rect(Rect2(box.position, Vector2(box.size.x, 2)), Color(light, 0.45))
	# Now and then a spark drifts up off it.
	for i in 2:
		var life := fposmod(beat / 2.0 + i * 0.37, 1.0)
		var at := Vector2(box.size.x * fposmod(i * 0.618 + 0.2, 1.0), -life * 12.0).floor()
		draw_rect(Rect2(at, Vector2(2, 2)), Color(bright, sin(life * PI) * 0.6))
