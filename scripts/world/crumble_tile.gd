class_name CrumbleTile
extends StaticBody2D
## A loose patch of roof filling one cell. It's solid, but a moment after the
## cat lands on it, it shakes and falls away; a few seconds later it grows
## back (once the cat is out of the way), so a missed jump can be retried.
##
## The node's origin is the cell's centre (map character X, see
## tools/bake_room.gd).

## Seconds between the cat landing and the tile falling.
@export var crumble_delay := 0.45
## Seconds before a fallen tile comes back.
@export var regrow_delay := 3.0
@export var texture: Texture2D
@export var art_scale := 2.0

const SIZE := 16.0
const CAT_HALF_WIDTH := 10.0
const PLACEHOLDER := Color("6a6078")

enum Phase { SOLID, SHAKING, FALLEN }

var phase := Phase.SOLID
var _timer := 0.0
var _drop := 0.0  # How far the falling pieces have dropped (for drawing).

@onready var _collision: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	# Never a place to come back to after a hazard: it may have fallen away.
	add_to_group(&"unsafe_ground")


func _physics_process(delta: float) -> void:
	match phase:
		Phase.SOLID:
			if _cat_on_top():
				phase = Phase.SHAKING
				_timer = crumble_delay
		Phase.SHAKING:
			_timer -= delta
			queue_redraw()
			if _timer <= 0.0:
				phase = Phase.FALLEN
				_timer = regrow_delay
				_drop = 0.0
				_collision.set_deferred("disabled", true)
		Phase.FALLEN:
			_timer -= delta
			_drop += 300.0 * delta
			queue_redraw()
			if _timer <= 0.0 and not _cat_inside():
				phase = Phase.SOLID
				_collision.set_deferred("disabled", false)
				queue_redraw()


func _cat() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


func _cat_on_top() -> bool:
	var cat := _cat()
	if cat == null or not cat.is_on_floor():
		return false
	var feet := cat.global_position
	var top := global_position.y - SIZE / 2.0
	return absf(feet.y - top) < 3.0 and absf(feet.x - global_position.x) < SIZE / 2.0 + CAT_HALF_WIDTH


## Whether the cat's body overlaps the cell (it can't grow back into the cat).
func _cat_inside() -> bool:
	var cat := _cat()
	if cat == null:
		return false
	var body := Rect2(cat.global_position - Vector2(CAT_HALF_WIDTH, Player.BODY_HEIGHT), Vector2(CAT_HALF_WIDTH * 2.0, Player.BODY_HEIGHT))
	return body.intersects(Rect2(global_position - Vector2.ONE * SIZE / 2.0, Vector2.ONE * SIZE))


func _draw() -> void:
	var rect := Rect2(-Vector2.ONE * SIZE / 2.0, Vector2.ONE * SIZE)
	var color := Color.WHITE
	if phase == Phase.SHAKING:
		rect.position.x += 1.0 if int(_timer * 30.0) % 2 == 0 else -1.0
	elif phase == Phase.FALLEN:
		# The pieces drop and fade, then nothing until it grows back.
		rect.position.y += _drop
		color.a = clampf(1.0 - _drop / 60.0, 0.0, 1.0)
		if color.a <= 0.0:
			return
	if texture:
		draw_texture_rect(texture, rect, false, color)
	else:
		draw_rect(rect, PLACEHOLDER * color)
