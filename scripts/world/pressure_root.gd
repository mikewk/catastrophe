class_name PressureRoot
extends Node2D
## A gnarled root humped over the forest floor. While the cat stands on it,
## it's pressed flat and holds open the thorn wall it's linked to (see
## ThornWall).
##
## The node's origin is the bottom-centre of its cell; the room baker points
## `target` at the nearest thorn wall (map character O, see
## tools/bake_room.gd).

@export var target: NodePath
@export var texture: Texture2D
@export var pressed_texture: Texture2D
@export var art_scale := 2.0

const HALF_WIDTH := 16.0  # The root is two cells wide, centred on its own.
const CAT_HALF_WIDTH := 10.0

var pressed := false


func _physics_process(_delta: float) -> void:
	var now := _cat_on_root()
	if now == pressed:
		return
	pressed = now
	var wall := get_node_or_null(target) as ThornWall
	if wall:
		wall.hold(pressed)
	queue_redraw()


func _exit_tree() -> void:
	if pressed:
		var wall := get_node_or_null(target) as ThornWall
		if wall:
			wall.hold(false)


func _cat_on_root() -> bool:
	var cat := get_tree().get_first_node_in_group(&"player") as Player
	if cat == null or not cat.is_on_floor():
		return false
	var feet := cat.global_position
	return absf(feet.y - global_position.y) < 3.0 and absf(feet.x - global_position.x) < HALF_WIDTH + CAT_HALF_WIDTH


func _draw() -> void:
	var tex := pressed_texture if pressed else texture
	if tex:
		var size := tex.get_size() * art_scale
		draw_texture_rect(tex, Rect2(Vector2(-size.x / 2.0, -size.y), size), false)
	else:
		draw_rect(Rect2(-16.0, -6.0 if not pressed else -3.0, 32.0, 6.0 if not pressed else 3.0), Color("5a4a46"))
