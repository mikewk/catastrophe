class_name Ladder
extends Area2D
## A climbable ladder. Pressing up while touching it grabs it; climbing uses
## no stamina (see Player.ladder_speed). The room baker adds one over every
## Ladder decoration (see tools/bake_room.gd); stacked ladders join up.
##
## The node's origin is the ladder's bottom-centre.

## Height in pixels.
@export var height := 64.0

## The cat has to be near the middle of the ladder to grab it.
const WIDTH := 10.0

var _caught: Player = null


func _ready() -> void:
	collision_layer = 0
	collision_mask = 4  # The cat's body.
	var rect := RectangleShape2D.new()
	rect.size = Vector2(WIDTH, height)
	var collision := CollisionShape2D.new()
	collision.shape = rect
	collision.position = Vector2(0.0, -height / 2.0)
	add_child(collision)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _exit_tree() -> void:
	_let_go()


## The top of the ladder, in global coordinates.
func top_y() -> float:
	return global_position.y - height


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		_caught = body as Player
		_caught.enter_ladder(self)


func _on_body_exited(body: Node2D) -> void:
	if body == _caught:
		_let_go()


func _let_go() -> void:
	if is_instance_valid(_caught):
		_caught.exit_ladder(self)
	_caught = null
