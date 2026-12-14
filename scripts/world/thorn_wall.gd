class_name ThornWall
extends AnimatableBody2D
## A wall of woven thorny vines blocking the way. While the cat stands on a
## pressure root linked to it (see PressureRoot), the wall sinks into the
## ground; when the cat steps off, it stays open for `stay_open` seconds and
## then grows back. Growing back up through the cat hurts (a heart, and back
## to safe ground), so the dash through has to be timed. Touching the closed
## wall is harmless: it just blocks.
##
## It's drawn behind the ground tiles, so it vanishes into the earth below
## it: put solid ground under the wall at least as deep as it is tall. The
## node's origin is the top-left corner of the closed wall (map character Z,
## see tools/bake_room.gd).

enum Phase { CLOSED, OPENING, OPEN, CLOSING }

## Size in map cells (16 px).
@export var size_cells := Vector2i(1, 3)
## Seconds to sink and to grow back.
@export var open_time := 0.35
@export var close_time := 0.5
## Seconds it stays open after the cat leaves the root.
@export var stay_open := 1.2
@export_group("Art")
@export var wall_texture: Texture2D
@export var top_texture: Texture2D
@export var art_scale := 2.0

const TILE := 16.0
const PLACEHOLDER := Color("28403a")
## How far above the wall the thorns sting while it grows back.
const THORN_REACH := 10.0

var phase := Phase.CLOSED
## 0 closed (fully up) to 1 open (sunk into the ground).
var open_amount := 0.0
var _held := 0
var _timer := 0.0
var _closed_position := Vector2.ZERO
var _thorns: Hitbox


func _ready() -> void:
	collision_layer = 1  # Solid like the world.
	collision_mask = 0
	z_index = -1  # Behind the ground tiles, so it sinks out of sight.
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_closed_position = position
	var size := _size_px()
	var rect := RectangleShape2D.new()
	rect.size = size
	var collision := CollisionShape2D.new()
	collision.shape = rect
	collision.position = size / 2.0
	add_child(collision)
	# Thorns that hurt only while the wall grows back up.
	_thorns = Hitbox.new()
	_thorns.name = "Thorns"
	_thorns.collision_layer = 0
	_thorns.collision_mask = 16  # The cat's hurtbox.
	_thorns.is_hazard = true
	_thorns.continuous = true
	_thorns.active = false
	var thorn_shape := CollisionShape2D.new()
	# They reach a little above the top, so a cat the wall lifts as it grows
	# is stung rather than carried up on top of it.
	var thorn_rect := RectangleShape2D.new()
	thorn_rect.size = Vector2(size.x - 2.0, size.y + THORN_REACH)
	thorn_shape.shape = thorn_rect
	thorn_shape.position = Vector2(size.x / 2.0, (size.y - THORN_REACH) / 2.0)
	_thorns.add_child(thorn_shape)
	add_child(_thorns)


func _size_px() -> Vector2:
	return Vector2(size_cells) * TILE


## Called by a PressureRoot: true while the cat stands on it.
func hold(pressed: bool) -> void:
	_held = maxi(0, _held + (1 if pressed else -1))


func is_open() -> bool:
	return phase == Phase.OPEN


func _physics_process(delta: float) -> void:
	match phase:
		Phase.CLOSED:
			if _held > 0:
				phase = Phase.OPENING
		Phase.OPENING:
			open_amount = minf(1.0, open_amount + delta / open_time)
			if open_amount >= 1.0:
				phase = Phase.OPEN
				_timer = stay_open
		Phase.OPEN:
			if _held > 0:
				_timer = stay_open
			else:
				_timer -= delta
				if _timer <= 0.0:
					phase = Phase.CLOSING
					_thorns.activate()
		Phase.CLOSING:
			if _held > 0:
				phase = Phase.OPENING
				_thorns.deactivate()
			else:
				open_amount = maxf(0.0, open_amount - delta / close_time)
				if open_amount <= 0.0:
					phase = Phase.CLOSED
					_thorns.deactivate()
	position = _closed_position + Vector2(0.0, open_amount * _size_px().y)


func _draw() -> void:
	var size := _size_px()
	if wall_texture and top_texture:
		var s := art_scale
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
		draw_texture_rect(top_texture, Rect2(Vector2.ZERO, Vector2(size.x, TILE) / s), true)
		if size.y > TILE:
			draw_texture_rect(wall_texture, Rect2(Vector2(0.0, TILE) / s, Vector2(size.x, size.y - TILE) / s), true)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), PLACEHOLDER)
