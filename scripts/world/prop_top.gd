class_name PropTop
extends StaticBody2D
## The top of a piece of furniture, or a window's sill, that the cat can
## stand on (placed by the room baker: PROP_TOPS in tools/bake_room.gd).
## One-way, like a platform, and only the cat collides with it: it's on the
## prop_tops physics layer, which nothing else looks at.

const LAYER := 128  # physics layer 8, prop_tops


func _ready() -> void:
	collision_layer = LAYER
	collision_mask = 0
	add_to_group(&"prop_tops")
