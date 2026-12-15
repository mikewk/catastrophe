class_name Spikes
extends Hitbox
## One tile of hazard (spikes, rusty nails, broken glass). Costs a heart and
## sends the cat back to safe ground.
##
## It's built pointing up, with its base along the bottom of the cell; the
## room baker rotates it to face away from whatever it's fixed to (floor,
## ceiling or wall), so the collision and art turn with it. Zones give it art
## through `texture`, drawn pointing up; without one it draws plain spikes.
##
## Hazards at the bottom of a pit also hurt enemies knocked into it (the
## baker sets `hurts_enemies` on them); others only hurt the cat.

const COLOR := Color("c9ced6")

## The hazard's art, drawn pointing up at `texture_scale` and centred. Optional.
@export var texture: Texture2D
@export var texture_scale := 2.0
## Also hurt enemies (pit hazards only; see tools/bake_room.gd).
@export var hurts_enemies := false

const ENEMY_HURTBOX_LAYER := 32


func _ready() -> void:
	add_to_group(&"hazards")  # crawling enemies steer clear (OozeAI)
	if hurts_enemies:
		collision_mask |= ENEMY_HURTBOX_LAYER


func _draw() -> void:
	if texture:
		var size := texture.get_size() * texture_scale
		draw_texture_rect(texture, Rect2(-size / 2.0, size), false)
		return
	for i in 4:
		var x := -8.0 + i * 4.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, 8), Vector2(x + 2, 1), Vector2(x + 4, 8)]), COLOR)
