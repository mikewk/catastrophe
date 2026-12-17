class_name PropArt
extends RefCounted
## The props mimics disguise themselves as, drawn in pixels onto any canvas
## item, standing on `feet` (the bottom middle): a closed wooden chest
## (mimic_wood), an urn or a headstone (mimic_grave). No face anywhere.

const WOOD := Color(0.5, 0.31, 0.17)
const WOOD_DARK := Color(0.32, 0.19, 0.1)
const WOOD_LIGHT := Color(0.64, 0.42, 0.24)
const IRON := Color(0.42, 0.43, 0.47)
const IRON_LIGHT := Color(0.66, 0.67, 0.7)
const STONE := Color(0.55, 0.56, 0.52)
const STONE_DARK := Color(0.36, 0.37, 0.35)
const STONE_LIGHT := Color(0.72, 0.73, 0.68)
const MOSS := Color(0.32, 0.46, 0.22)


static func _r(ci: CanvasItem, feet: Vector2, x: float, y: float, w: float, h: float, c: Color) -> void:
	ci.draw_rect(Rect2(feet + Vector2(x, y), Vector2(w, h)), c)


## A closed chest, 22 x 16.
static func chest(ci: CanvasItem, feet: Vector2) -> void:
	_r(ci, feet, -11, -16, 22, 16, WOOD_DARK)      # outline
	_r(ci, feet, -10, -15, 20, 5, WOOD_LIGHT)      # lid
	_r(ci, feet, -10, -10, 20, 1, WOOD_DARK)       # the lid's seam
	_r(ci, feet, -10, -9, 20, 8, WOOD)             # body
	for x in [-6.0, 0.0, 5.0]:
		_r(ci, feet, x, -9, 1, 8, WOOD_DARK)        # planks
	for x in [-9.0, 7.0]:
		_r(ci, feet, x, -15, 2, 14, IRON)           # iron bands
		_r(ci, feet, x, -15, 1, 14, IRON_LIGHT)
	_r(ci, feet, -2, -11, 4, 4, IRON)              # the lock
	_r(ci, feet, -1, -10, 2, 1, IRON_LIGHT)
	_r(ci, feet, -10, -1, 20, 1, WOOD_DARK)


## A stone urn, 14 x 18.
static func urn(ci: CanvasItem, feet: Vector2) -> void:
	_r(ci, feet, -5, -18, 10, 2, STONE_DARK)       # rim
	_r(ci, feet, -4, -17, 8, 1, STONE_LIGHT)
	_r(ci, feet, -3, -16, 6, 2, STONE_DARK)        # neck
	_r(ci, feet, -7, -14, 14, 9, STONE_DARK)       # belly
	_r(ci, feet, -6, -13, 12, 7, STONE)
	_r(ci, feet, -5, -13, 3, 5, STONE_LIGHT)       # shine
	_r(ci, feet, -6, -10, 12, 1, STONE_DARK)       # a band round it
	_r(ci, feet, -3, -5, 6, 2, STONE_DARK)         # foot
	_r(ci, feet, -5, -3, 10, 3, STONE_DARK)
	_r(ci, feet, -4, -3, 8, 2, STONE)
	_r(ci, feet, 2, -14, 3, 2, MOSS)               # a little moss


## A headstone, 16 x 20.
static func headstone(ci: CanvasItem, feet: Vector2) -> void:
	_r(ci, feet, -6, -20, 12, 2, STONE_DARK)       # rounded top
	_r(ci, feet, -7, -18, 14, 17, STONE_DARK)
	_r(ci, feet, -5, -19, 10, 1, STONE)
	_r(ci, feet, -6, -18, 12, 16, STONE)
	_r(ci, feet, -6, -18, 2, 15, STONE_LIGHT)
	_r(ci, feet, -1, -15, 2, 7, STONE_DARK)        # a cross carved in it
	_r(ci, feet, -3, -13, 6, 2, STONE_DARK)
	_r(ci, feet, -8, -2, 16, 2, STONE_DARK)        # its base
	_r(ci, feet, 2, -5, 4, 3, MOSS)
