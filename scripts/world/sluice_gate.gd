class_name SluiceGate
extends AnimatableBody2D
## A steel gate blocking a tunnel. A gate valve (see Valve) winds it up into
## the ceiling for good. It's drawn behind the ground tiles, so it slides
## out of sight into the concrete above.
##
## The node's origin is the top-left corner of the closed gate; the room
## baker sets its size (map character G, see tools/bake_room.gd).

## Size in map cells (16 px).
@export var size_cells := Vector2i(1, 3)
## Seconds it takes to wind open.
@export var open_time := 1.2
@export_group("Art")
@export var gate_texture: Texture2D
@export var bottom_texture: Texture2D
@export var art_scale := 2.0

const TILE := 16.0
const PLACEHOLDER := Color("5a5e60")

var is_open := false


func _ready() -> void:
	collision_layer = 1  # Solid like the world.
	collision_mask = 0
	z_index = -1  # Behind the ground tiles, so it vanishes into the ceiling.
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var size := _size_px()
	var rect := RectangleShape2D.new()
	rect.size = size
	var collision := CollisionShape2D.new()
	collision.shape = rect
	collision.position = size / 2.0
	add_child(collision)


func _size_px() -> Vector2:
	return Vector2(size_cells) * TILE


## Winds the gate up out of the way. `instant` skips the animation (a room
## entered after its valve was turned).
func open(instant := false) -> void:
	if is_open:
		return
	is_open = true
	var target := position - Vector2(0.0, _size_px().y)
	if instant:
		position = target
		return
	var tween := create_tween()
	tween.tween_property(self, "position", target, open_time).set_trans(Tween.TRANS_SINE)


func _draw() -> void:
	var size := _size_px()
	if gate_texture and bottom_texture:
		var s := art_scale
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
		draw_texture_rect(gate_texture, Rect2(Vector2.ZERO, Vector2(size.x, size.y - TILE) / s), true)
		draw_texture_rect(bottom_texture, Rect2(Vector2(0.0, size.y - TILE) / s, Vector2(size.x, TILE) / s), true)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), PLACEHOLDER)
		for y in range(0, int(size.y), 8):
			draw_line(Vector2(0, y), Vector2(size.x, y), PLACEHOLDER.darkened(0.3), 1.0)
