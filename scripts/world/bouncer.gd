class_name Bouncer
extends StaticBody2D
## Something springy that launches the cat when it lands on top: a bouncy
## mushroom or a garden trampoline. Two cells wide and one tall; the top is a
## one-way platform, so the cat can jump up through it from below.
##
## The node's origin is the top-left corner of its cells (map characters M
## and J, see tools/bake_room.gd).

enum Kind { MUSHROOM, TRAMPOLINE }

@export var kind := Kind.MUSHROOM
## Width in map cells (16 px).
@export var width_cells := 2
## Launch speed: a mushroom sends the cat about 7 cells up, a trampoline 10.
@export var mushroom_speed := 520.0
@export var trampoline_speed := 620.0
@export var texture: Texture2D
@export var art_scale := 2.0

const TILE := 16.0
## The springy surface sits this far below the top of the cell.
const TOP := 2.0
const CAT_HALF_WIDTH := 10.0

var _squash := 0.0


func _ready() -> void:
	collision_layer = 64  # One-way platforms.
	collision_mask = 0
	var w := width_cells * TILE
	var rect := RectangleShape2D.new()
	rect.size = Vector2(w, 6.0)
	var collision := CollisionShape2D.new()
	collision.shape = rect
	collision.position = Vector2(w / 2.0, TOP + 3.0)
	collision.one_way_collision = true
	add_child(collision)


func launch_speed() -> float:
	return trampoline_speed if kind == Kind.TRAMPOLINE else mushroom_speed


func _physics_process(delta: float) -> void:
	if _squash > 0.0:
		_squash = maxf(0.0, _squash - delta * 5.0)
		queue_redraw()
	var cat := get_tree().get_first_node_in_group(&"player") as Player
	if cat == null or not cat.is_on_floor():
		return
	var feet := cat.global_position
	var top := global_position.y + TOP
	if absf(feet.y - top) < 3.0 and feet.x + CAT_HALF_WIDTH > global_position.x \
			and feet.x - CAT_HALF_WIDTH < global_position.x + width_cells * TILE:
		cat.bounce(launch_speed())
		_squash = 1.0


func _draw() -> void:
	var w := width_cells * TILE
	# Squashes flat for a moment after a bounce, anchored at the bottom.
	var h := TILE * (1.0 - 0.35 * _squash)
	var rect := Rect2(0.0, TILE - h, w, h)
	if texture:
		draw_texture_rect(texture, rect, false)
	else:
		draw_rect(rect, Color("ce3a34") if kind == Kind.MUSHROOM else Color("3c6eaa"))
