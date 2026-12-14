class_name HayBale
extends CharacterBody2D
## A square hay bale, two cells by two. The cat shoves it along by walking
## into it while both are on the ground; it falls off ledges and lands on
## whatever is below. The cat can stand on it, and on a hoist it counts as
## weight (see HoistPair). It's back where it started when the room is
## entered again.
##
## The node's origin is its top-left corner (map character B, see
## tools/bake_room.gd).

@export var push_speed := 70.0
@export var texture: Texture2D
@export var art_scale := 2.0

const SIZE := 32.0
const GRAVITY := 900.0
const MAX_FALL := 420.0
## The cat's collision box is 20 px wide and 18 tall, from its feet.
const CAT_HALF_WIDTH := 10.0
const PLACEHOLDER := Color("c8963c")


func _ready() -> void:
	add_to_group(&"hay_bale")
	collision_layer = 1  # Solid like the world: the cat and enemies bump into it.
	collision_mask = 1 | 2 | 64  # World, soft blocks, one-way platforms.
	floor_snap_length = 6.0  # Stay on a hoist as it goes down.
	var rect := RectangleShape2D.new()
	rect.size = Vector2(SIZE, SIZE)
	var collision := CollisionShape2D.new()
	collision.shape = rect
	collision.position = rect.size / 2.0
	add_child(collision)


## The bale's underside, in global coordinates.
func bottom_y() -> float:
	return global_position.y + SIZE


func _physics_process(delta: float) -> void:
	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
	if is_on_floor():
		velocity.x = _push_direction() * push_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
	move_and_slide()


## +1 or -1 while the cat is on the ground pushing against a side, else 0.
func _push_direction() -> float:
	var cat := get_tree().get_first_node_in_group(&"player") as Player
	if cat == null or cat.state != Player.State.NORMAL or not cat.is_on_floor():
		return 0.0
	var feet := cat.global_position
	var top := global_position.y
	if feet.y - Player.BODY_HEIGHT >= top + SIZE - 2.0 or feet.y <= top + 2.0:
		return 0.0  # Not level with the bale.
	var input := Input.get_axis(&"move_left", &"move_right")
	if input > 0.0 and absf(feet.x + CAT_HALF_WIDTH - global_position.x) < 2.0:
		return 1.0
	if input < 0.0 and absf(feet.x - CAT_HALF_WIDTH - (global_position.x + SIZE)) < 2.0:
		return -1.0
	return 0.0


func _draw() -> void:
	if texture:
		draw_texture_rect(texture, Rect2(Vector2.ZERO, texture.get_size() * art_scale), false)
	else:
		draw_rect(Rect2(0.0, 0.0, SIZE, SIZE), PLACEHOLDER)
		draw_rect(Rect2(0.0, 0.0, SIZE, SIZE), PLACEHOLDER.darkened(0.5), false, 2.0)
