class_name QuestSpot
extends Area2D
## A spot in a room that quests can ask the cat to reach (data/quests.json,
## "spots"): the top of a hard climb. There's nothing to see. Once the cat's
## been there it's remembered, whatever quests are under way, like a room.
##
## Placed by a room's decor file: `spot <id> x y w h` (a block of cells). Its
## origin is that block's top left.

@export var spot_id := ""
@export var size_cells := Vector2i(3, 2)


func _ready() -> void:
	var rect := RectangleShape2D.new()
	rect.size = Vector2(size_cells) * 16.0
	var shape := CollisionShape2D.new()
	shape.shape = rect
	shape.position = rect.size / 2.0
	add_child(shape)
	collision_layer = 0
	collision_mask = 4  # the cat
	monitorable = false
	body_entered.connect(func(body: Node2D) -> void:
			if body is Player:
				Quests.reach_spot(spot_id))
