class_name CrackedFloor
extends StaticBody2D
## A stretch of cracked floor: solid ground that a Pounce Slam smashes through
## (Player: POUNCE_SLAM). It's drawn with the zone's own floor tiles, cracks
## run over them, and shatters into pieces of those same tiles; one block of
## it goes all at once, and the cat goes on down, through the next one too if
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
const CRACK := Color(0.05, 0.03, 0.06, 0.92)
const EDGE := Color(1.0, 0.97, 0.9, 0.38)

@export var size_cells := Vector2i(3, 1)
## The zone's tiles, and which of them each cell shows (its place in the
## atlas), left to right, top to bottom.
@export var tile_set: TileSet
@export var tiles: Array[Vector2i] = []

var _shake := 0.0
var _smashed := false
var _cracks: Array[Vector2i] = []  # pixels of 2 px, from its corner


func _ready() -> void:
	if GameState.has_world_flag(_flag_key()):
		queue_free()
		return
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


## The room it's in, by its id.
func _room_id() -> String:
	return (owner as Room).room_id if owner is Room else ""


## Remembered by its room and place.
func _flag_key() -> String:
	var cell := Vector2i(position / TILE)
	return "cracked:%s:%d,%d" % [_room_id(), cell.x, cell.y]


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
	if _shake > 0.0:
		_shake = maxf(_shake - delta, 0.0)
		queue_redraw()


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
	for p in _cracks:
		draw_rect(Rect2(Vector2(p) * 2.0 + jolt + Vector2(0, 1), Vector2(2, 2)), EDGE)
	for p in _cracks:
		draw_rect(Rect2(Vector2(p) * 2.0 + jolt, Vector2(2, 2)), CRACK)
	if _shake > 0.0:
		var fall := (0.3 - _shake) * 70.0
		for i in size_cells.x * 2:
			draw_rect(Rect2(Vector2(4 + i * 8, size_cells.y * TILE + fall * (0.6 + 0.4 * (i % 3))), Vector2(2, 2)), Color(0.85, 0.8, 0.72, _shake * 3.0))
