class_name QuestDoor
extends StaticBody2D
## A locked door across a passage. A quest's reward opens it (type "open"),
## for good. A cat that comes up to it locked is told so (data/quests.json,
## "doors").
##
## Placed by a room's decor file: `door <id> x y w h` (the block of cells it
## fills, one wide). Its origin is that block's top left.

const DOOR := preload("res://assets/npcs/door.png")
const OPEN_TIME := 0.5

@export var door_id := ""
@export var size_cells := Vector2i(1, 4)

var is_open := false
var _sprite: Sprite2D
var _shape: CollisionShape2D
var _near := 0


func _ready() -> void:
	collision_layer = 1  # solid like the world
	collision_mask = 0
	var size := Vector2(size_cells) * 16.0
	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	_shape.shape = rect
	_shape.position = size / 2.0
	add_child(_shape)
	_sprite = Sprite2D.new()
	_sprite.texture = DOOR
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = size / DOOR.get_size()
	add_child(_sprite)
	var sense := Area2D.new()
	sense.collision_layer = 0
	sense.collision_mask = 4  # the cat
	sense.monitorable = false
	var around := CollisionShape2D.new()
	var reach := RectangleShape2D.new()
	reach.size = size + Vector2(36.0, 0.0)
	around.shape = reach
	around.position = size / 2.0
	sense.add_child(around)
	add_child(sense)
	sense.body_entered.connect(func(_b: Node2D) -> void: _come_near(1))
	sense.body_exited.connect(func(_b: Node2D) -> void: _come_near(-1))
	GameState.world_flag_set.connect(func(_key: String) -> void: _look())
	_look(true)


func _look(at_once := false) -> void:
	if is_open or not GameState.has_world_flag(Quests.DOOR_FLAG + door_id):
		return
	is_open = true
	_shape.set_deferred(&"disabled", true)
	# It swings back against the wall: a sliver, in shadow.
	if at_once:
		_sprite.scale.x *= 0.3
		_sprite.modulate = Color(0.6, 0.55, 0.6)
		return
	var tween := create_tween().set_parallel()
	tween.tween_property(_sprite, ^"scale:x", _sprite.scale.x * 0.3, OPEN_TIME).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_sprite, ^"modulate", Color(0.6, 0.55, 0.6), OPEN_TIME)


func _come_near(by: int) -> void:
	_near += by
	if by > 0 and not is_open:
		Caption.say(self, QuestData.door(door_id).get("locked", "Locked."))
