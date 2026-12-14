class_name HoistPair
extends Node2D
## Two hoist platforms hung from one rope that runs over a pulley above each:
## weight on one lowers it and raises the other by the same amount. The cat
## counts 1, a hay bale 1 and a strapped stack of bales 2 (see HayBale), and
## anything piled on top counts too (the cat on a bale on a platform is 2).
## The heavier side sinks; with the same weight on both they stay where
## they are. Each stops when it would hit the floor below it or come too
## close to the ceiling above the other.
##
## The node sits at the room's origin; the room baker sets where the two
## platforms start, their widths, the pulleys and how far they can travel
## (map character H, see tools/bake_room.gd).

## Top-left corner of each platform where it starts, in pixels.
@export var a_start := Vector2.ZERO
@export var b_start := Vector2.ZERO
## Widths in map cells (16 px).
@export var a_width := 2
@export var b_width := 2
## The ceiling each platform's pulley hangs from (y, in pixels).
@export var a_pulley_y := 0.0
@export var b_pulley_y := 0.0
## How far platform A can go down (positive) and up (negative) from the
## start; B always moves the opposite way.
@export var max_offset := 64.0
@export var min_offset := -64.0
## How fast the heavier side sinks.
@export var speed := 60.0
@export_group("Art")
## Hoist_Left, Hoist_Middle, Hoist_Right and Hoist_Single, in that order.
@export var platform_textures: Array[Texture2D] = []
@export var rope_texture: Texture2D
@export var pulley_texture: Texture2D
@export var art_scale := 2.0

const TILE := 16.0
const CAT_HALF_WIDTH := 10.0
## Height of the platform's collision (one-way, from the top).
const DECK := 6.0
const ROPE := Color("bc923a")
const PLACEHOLDER := Color("8c6a46")

## How far A has gone down from its start (B has gone up as far).
var offset := 0.0

var _a: AnimatableBody2D
var _b: AnimatableBody2D


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_a = _make_platform("A", a_width)
	_b = _make_platform("B", b_width)
	_place()


func _make_platform(platform_name: String, width: int) -> AnimatableBody2D:
	var body := AnimatableBody2D.new()
	body.name = platform_name
	body.collision_layer = 64  # One-way platforms.
	body.collision_mask = 0
	var rect := RectangleShape2D.new()
	rect.size = Vector2(width * TILE, DECK)
	var collision := CollisionShape2D.new()
	collision.shape = rect
	collision.position = rect.size / 2.0
	collision.one_way_collision = true
	body.add_child(collision)
	add_child(body)
	return body


func _place() -> void:
	_a.position = a_start + Vector2(0.0, offset)
	_b.position = b_start - Vector2(0.0, offset)


func weight_on_a() -> int:
	return _load(a_start + Vector2(0.0, offset), a_width)


func weight_on_b() -> int:
	return _load(b_start - Vector2(0.0, offset), b_width)


func _physics_process(delta: float) -> void:
	var net := weight_on_a() - weight_on_b()
	var target := offset
	if net > 0:
		target = max_offset
	elif net < 0:
		target = min_offset
	var moved := move_toward(offset, target, speed * delta)
	if not is_equal_approx(moved, offset):
		offset = moved
		_place()
		queue_redraw()


## How much weight is on a platform: whatever stands on it, and whatever
## stands on that, and so on (bales on bales, the cat on top).
func _load(top_left: Vector2, width: int) -> int:
	var supports: Array[Rect2] = [Rect2(top_left, Vector2(width * TILE, DECK))]
	var bales := get_tree().get_nodes_in_group(&"hay_bale")
	var counted := {}
	var weight := 0
	var found := true
	while found:
		found = false
		for node: Node in bales:
			var bale := node as HayBale
			if counted.has(bale):
				continue
			var box := bale.rect()
			if _rests_on(box.position.x, box.end.x, box.end.y, supports):
				counted[bale] = true
				supports.append(box)
				weight += bale.weight
				found = true
	var cat := get_tree().get_first_node_in_group(&"player") as Player
	if cat and cat.is_on_floor():
		var feet := cat.global_position
		if _rests_on(feet.x - CAT_HALF_WIDTH, feet.x + CAT_HALF_WIDTH, feet.y, supports):
			weight += 1
	return weight


## Whether something spanning left..right with its underside at `bottom` is
## standing on one of the supports.
static func _rests_on(left: float, right: float, bottom: float, supports: Array[Rect2]) -> bool:
	for s in supports:
		if absf(bottom - s.position.y) < 4.0 and right > s.position.x and left < s.end.x:
			return true
	return false


func _draw() -> void:
	# Worked out from the offset: the bodies' own positions can lag a frame.
	var a_top := a_start + Vector2(0.0, offset)
	var b_top := b_start - Vector2(0.0, offset)
	var a_mid := Vector2(a_top.x + a_width * TILE / 2.0, a_pulley_y)
	var b_mid := Vector2(b_top.x + b_width * TILE / 2.0, b_pulley_y)
	# The rope over both pulleys: along the ceiling between them...
	draw_line(a_mid + Vector2(0, 4), b_mid + Vector2(0, 4), ROPE, 2.0)
	# ...and down to each platform, where a bridle spreads to its corners.
	for side: Array in [[a_top, a_width, a_mid], [b_top, b_width, b_mid]]:
		var top: Vector2 = side[0]
		var width: float = side[1] * TILE
		var mid: Vector2 = side[2]
		var knot := Vector2(mid.x, top.y - 10.0)
		_draw_rope(Vector2(mid.x, mid.y + 10.0), knot)
		draw_line(knot, top + Vector2(2, 0), ROPE, 1.0)
		draw_line(knot, top + Vector2(width - 2, 0), ROPE, 1.0)
		if pulley_texture:
			var p := pulley_texture.get_size() * art_scale
			draw_texture_rect(pulley_texture, Rect2(Vector2(mid.x - p.x / 2.0, mid.y), p), false)
		else:
			draw_circle(mid + Vector2(0, 8), 6.0, Color("54565a"))
		_draw_platform(top, side[1])


func _draw_rope(from: Vector2, to: Vector2) -> void:
	if to.y <= from.y:
		return
	if rope_texture:
		var s := art_scale
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
		draw_texture_rect(rope_texture, Rect2(Vector2(from.x - s, from.y) / s, Vector2(2.0 * s, to.y - from.y) / s), true)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_line(from, to, ROPE, 2.0)


func _draw_platform(top: Vector2, width: int) -> void:
	for i in width:
		var rect := Rect2(top + Vector2(i * TILE, 0.0), Vector2(TILE, TILE))
		if platform_textures.size() < 4:
			draw_rect(Rect2(rect.position, Vector2(TILE, 8.0)), PLACEHOLDER)
			continue
		var tex := platform_textures[3]
		if width > 1:
			tex = platform_textures[0] if i == 0 else (platform_textures[2] if i == width - 1 else platform_textures[1])
		draw_texture_rect(tex, rect, false)
