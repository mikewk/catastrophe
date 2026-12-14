class_name Water
extends Hitbox
## Deep water filling a block of cells. Cats hate water: falling in costs a
## heart and puts the cat back on safe ground, like spikes. A drain valve
## (see Valve) lowers it away, leaving the floor underneath to walk on, and
## turning the valve again fills it back up. Rafts (FloatingPlatform) ride on
## its surface as it rises and falls.
##
## The node's origin is the top-left corner of the block; the room baker
## sets its size (map character ~, see tools/bake_room.gd). It draws itself
## in front of the cat, see-through, so a cat that falls in shows a little.

## Size in map cells (16 px).
@export var size_cells := Vector2i(1, 1)
## Seconds it takes to drain or fill.
@export var drain_time := 1.5
@export_group("Art")
@export var surface_texture: Texture2D
@export var fill_texture: Texture2D
@export var art_scale := 2.0

const TILE := 16.0
## The top few pixels of the water don't hurt, so a paw dipped from a raft is fine.
const SAFE_DEPTH := 4.0
const PLACEHOLDER := Color(0.13, 0.27, 0.24, 0.8)
const PLACEHOLDER_SURFACE := Color(0.4, 0.6, 0.52, 0.9)

## How full the water is, from 1 (full) to 0 (drained).
var level := 1.0:
	set(value):
		level = value
		_fit_shape()
		queue_redraw()

var _shape: RectangleShape2D
var _collision: CollisionShape2D
var _tween: Tween


func _ready() -> void:
	add_to_group(&"water")
	is_hazard = true
	continuous = true
	collision_layer = 0
	collision_mask = 16  # The cat's hurtbox.
	z_index = 1  # In front of the cat.
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_shape = RectangleShape2D.new()
	_collision = CollisionShape2D.new()
	_collision.shape = _shape
	add_child(_collision)
	_fit_shape()


func size_px() -> Vector2:
	return Vector2(size_cells) * TILE


## The water's surface, in global coordinates.
func surface_y() -> float:
	return global_position.y + size_px().y * (1.0 - level)


## The floor under the water, in global coordinates.
func bottom_y() -> float:
	return global_position.y + size_px().y


func is_drained() -> bool:
	return level <= 0.0


## The whole block the water can fill, in global coordinates.
func area() -> Rect2:
	return Rect2(global_position, size_px())


## Lowers the water away. `instant` skips the animation (a room entered
## after its drain valve was turned).
func drain(instant := false) -> void:
	_move_level(0.0, instant)


## Fills the water back up.
func fill(instant := false) -> void:
	activate()
	visible = true
	_move_level(1.0, instant)


func _move_level(to: float, instant: bool) -> void:
	if _tween:
		_tween.kill()
	if instant:
		level = to
	else:
		_tween = create_tween()
		var time := drain_time * absf(level - to)
		_tween.tween_property(self, "level", to, time).set_trans(Tween.TRANS_SINE)
		await _tween.finished
	if is_drained():
		deactivate()
		visible = false


func _fit_shape() -> void:
	if _shape == null:
		return
	var size := size_px()
	var depth := maxf(1.0, size.y * level - SAFE_DEPTH)
	_shape.size = Vector2(size.x, depth)
	_collision.position = Vector2(size.x / 2.0, size.y - depth / 2.0)


func _draw() -> void:
	var size := size_px()
	var depth := size.y * level
	if depth <= 0.0:
		return
	var top := size.y - depth
	var s := art_scale
	if surface_texture and fill_texture:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
		var strip := minf(depth, TILE)
		draw_texture_rect(surface_texture, Rect2(Vector2(0.0, top) / s, Vector2(size.x, strip) / s), true)
		if depth > TILE:
			draw_texture_rect(fill_texture, Rect2(Vector2(0.0, top + TILE) / s, Vector2(size.x, depth - TILE) / s), true)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_rect(Rect2(0.0, top, size.x, depth), PLACEHOLDER)
		draw_rect(Rect2(0.0, top, size.x, 2.0), PLACEHOLDER_SURFACE)
