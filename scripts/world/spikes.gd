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
##
## Every hazard has the same telegraph, whatever its art: a red haze rising
## from its base, gently pulsing, and a sharp white glint that runs along rows
## of hazards every few seconds (shaders/hazard_glint.gdshader).

const COLOR := Color("c9ced6")

## The hazard's art, drawn pointing up at `texture_scale` and centred. Optional.
@export var texture: Texture2D
@export var texture_scale := 2.0
## Also hurt enemies (pit hazards only; see tools/bake_room.gd).
@export var hurts_enemies := false

const ENEMY_HURTBOX_LAYER := 32
## The telegraph, shared by every hazard.
const GLINT := preload("res://shaders/hazard_glint.gdshader")
const GLOW_COLOR := Color(0.95, 0.12, 0.1)
## How far the red haze rises from the hazard's base, px (above its art).
const GLOW_HEIGHT := 22.0

static var _glint_material: ShaderMaterial


func _ready() -> void:
	add_to_group(&"hazards")  # crawling enemies steer clear (OozeAI)
	# The cat never takes a spot touching it as safe ground (Player
	# _touches_hazard), or a hit would send it back into the hazard, and
	# walking on through it while it can't be hurt would carry the safe spot
	# along with it.
	add_to_group(&"hazard_zones")
	if hurts_enemies:
		collision_mask |= ENEMY_HURTBOX_LAYER
	if _glint_material == null:
		_glint_material = ShaderMaterial.new()
		_glint_material.shader = GLINT
	material = _glint_material
	var glow := HazardGlow.new()
	glow.name = "Glow"
	glow.use_parent_material = false
	glow.show_behind_parent = true
	add_child(glow)


## Where it hurts, in the world (turned with it).
func hazard_rect() -> Rect2:
	var shape := get_node_or_null(^"CollisionShape2D") as CollisionShape2D
	if shape == null or not (shape.shape is RectangleShape2D):
		return Rect2()
	var size := (shape.shape as RectangleShape2D).size
	return shape.global_transform * Rect2(-size / 2.0, size)


## The red glow at a hazard's base (behind its art; turned with it).
class HazardGlow extends Node2D:
	func _process(_delta: float) -> void:
		var t := GameState.game_time()
		var pulse := 0.5 + 0.5 * sin(t * 2.4 + global_position.x * 0.02)
		modulate.a = 0.6 + 0.4 * pulse

	func _draw() -> void:
		var base := 8.0
		var top := base - Spikes.GLOW_HEIGHT
		var low := Color(Spikes.GLOW_COLOR, 0.5)
		var high := Color(Spikes.GLOW_COLOR, 0.0)
		draw_polygon(PackedVector2Array([Vector2(-8, top), Vector2(8, top), Vector2(8, base), Vector2(-8, base)]),
				PackedColorArray([high, high, low, low]))


func _draw() -> void:
	if texture:
		var size := texture.get_size() * texture_scale
		draw_texture_rect(texture, Rect2(-size / 2.0, size), false)
		return
	for i in 4:
		var x := -8.0 + i * 4.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, 8), Vector2(x + 2, 1), Vector2(x + 4, 8)]), COLOR)
