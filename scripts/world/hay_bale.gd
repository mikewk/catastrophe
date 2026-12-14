class_name HayBale
extends CharacterBody2D
## A hay bale. A plain bale (two cells by two) slides along when the cat
## walks into it while both are on the ground. A strapped stack (two bales
## strapped together, two cells by four) can't be pushed and weighs twice as
## much. Both fall off ledges and land on whatever is below, can be stood on
## (but not clung to: no wall climbing or wall jumping off a bale), and
## count as weight on a hoist (see HoistPair). They're back where they
## started when the room is entered again.
##
## The node's origin is its top-left corner (map characters B and T, see
## tools/bake_room.gd).

## Size in map cells (16 px).
@export var size_cells := Vector2i(2, 2)
## How much it counts for on a hoist (the cat counts 1).
@export var weight := 1
@export var pushable := true
@export var push_speed := 70.0
@export var texture: Texture2D
@export var art_scale := 2.0

const TILE := 16.0
const GRAVITY := 900.0
const MAX_FALL := 420.0
## The cat's collision box is 20 px wide and 18 tall, from its feet.
const CAT_HALF_WIDTH := 10.0
const PLACEHOLDER := Color("c8963c")


func _ready() -> void:
	add_to_group(&"hay_bale")
	add_to_group(&"no_wall_grab")
	collision_layer = 1  # Solid like the world: the cat and enemies bump into it.
	collision_mask = 1 | 2 | 64  # World, soft blocks, one-way platforms.
	floor_snap_length = 6.0  # Stay on a hoist as it goes down.
	var rect := RectangleShape2D.new()
	rect.size = size_px()
	var collision := CollisionShape2D.new()
	collision.shape = rect
	collision.position = rect.size / 2.0
	add_child(collision)


func size_px() -> Vector2:
	return Vector2(size_cells) * TILE


## The space the bale takes up, in global coordinates.
func rect() -> Rect2:
	return Rect2(global_position, size_px())


## The bale's underside, in global coordinates.
func bottom_y() -> float:
	return global_position.y + size_px().y


func _physics_process(delta: float) -> void:
	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
	if is_on_floor():
		velocity.x = _push_direction() * push_speed if pushable else 0.0
	else:
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
	move_and_slide()


## +1 or -1 while the cat is on the ground pushing against a side, else 0.
func _push_direction() -> float:
	var cat := get_tree().get_first_node_in_group(&"player") as Player
	if cat == null or cat.state != Player.State.NORMAL or not cat.is_on_floor():
		return 0.0
	var feet := cat.global_position
	var box := rect()
	if feet.y - Player.BODY_HEIGHT >= box.end.y - 2.0 or feet.y <= box.position.y + 2.0:
		return 0.0  # Not level with the bale.
	var input := Input.get_axis(&"move_left", &"move_right")
	if input > 0.0 and absf(feet.x + CAT_HALF_WIDTH - box.position.x) < 2.0:
		return 1.0
	if input < 0.0 and absf(feet.x - CAT_HALF_WIDTH - box.end.x) < 2.0:
		return -1.0
	return 0.0


func _draw() -> void:
	if texture:
		draw_texture_rect(texture, Rect2(Vector2.ZERO, texture.get_size() * art_scale), false)
	else:
		draw_rect(Rect2(Vector2.ZERO, size_px()), PLACEHOLDER)
		draw_rect(Rect2(Vector2.ZERO, size_px()), PLACEHOLDER.darkened(0.5), false, 2.0)
