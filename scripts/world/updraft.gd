class_name Updraft
extends Area2D
## A floor vent blowing a column of steam straight up. While in the column
## the cat is carried upwards instead of falling (see Player.updraft_speed),
## so it bobs at the top of the column until it moves out sideways. Harmless.
##
## The node's origin is the bottom-centre of the vent's cell; the room baker
## sets how many cells tall the column is (map character U, see
## tools/bake_room.gd).

## Column height in map cells, counting the vent's own cell.
@export var height_cells := 6
@export_group("Art")
@export var vent_texture: Texture2D
@export var steam_texture: Texture2D
@export var art_scale := 2.0

const TILE := 16.0
## The column is a little narrower than its cell.
const WIDTH := 14.0
const PLACEHOLDER := Color("4a4f52")

var _caught: Player = null


func _ready() -> void:
	collision_layer = 0
	collision_mask = 4  # The cat's body.
	var height := height_cells * TILE
	var rect := RectangleShape2D.new()
	rect.size = Vector2(WIDTH, height)
	var collision := CollisionShape2D.new()
	collision.shape = rect
	collision.position = Vector2(0.0, -height / 2.0)
	add_child(collision)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_add_steam(height)


func _exit_tree() -> void:
	_let_go()


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		_caught = body as Player
		_caught.enter_updraft(self)


func _on_body_exited(body: Node2D) -> void:
	if body == _caught:
		_let_go()


func _let_go() -> void:
	if is_instance_valid(_caught):
		_caught.exit_updraft(self)
	_caught = null


## Puffs of steam rising the height of the column.
func _add_steam(height: float) -> void:
	var steam := CPUParticles2D.new()
	steam.name = "Steam"
	steam.amount = int(4 * height_cells)
	steam.lifetime = 1.4
	steam.position = Vector2(0.0, -6.0)
	steam.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	steam.emission_rect_extents = Vector2(WIDTH / 2.0 - 2.0, 2.0)
	steam.direction = Vector2.UP
	steam.spread = 6.0
	steam.gravity = Vector2.ZERO
	# Fast enough to reach the top of the column in one lifetime.
	steam.initial_velocity_min = (height - 8.0) / steam.lifetime * 0.8
	steam.initial_velocity_max = (height - 8.0) / steam.lifetime
	steam.scale_amount_min = art_scale
	steam.scale_amount_max = art_scale * 1.6
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.7))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	steam.color_ramp = fade
	if steam_texture:
		steam.texture = steam_texture
	else:
		steam.scale_amount_min = 3.0
		steam.scale_amount_max = 5.0
		steam.color = Color(0.85, 0.9, 0.88)
	add_child(steam)


func _draw() -> void:
	if vent_texture:
		var size := vent_texture.get_size() * art_scale
		draw_texture_rect(vent_texture, Rect2(Vector2(-size.x / 2.0, -size.y), size), false)
	else:
		draw_rect(Rect2(-8.0, -8.0, 16.0, 8.0), PLACEHOLDER)
