class_name FloatingPlatform
extends AnimatableBody2D
## A rubbish raft (a pallet lashed to a drum) floating on Water. It's solid
## (the cat can't drop or slip through it into the water), rides the water's
## surface as it rises and falls, bobs a little and sinks a touch under the
## cat. If the water is drained it settles on the floor.
## It isn't remembered as safe ground: a cat that falls in from a raft goes
## back to the last solid ground it stood on.
##
## Lily pads are the same, set to sink: a set time after the cat first
## lands (sink_delay, whether it stays or hops off), the pad goes under (and
## the cat into the water if it's still there); it bobs back up rise_delay
## after the cat is off it.
##
## The node's origin is the top-left corner of the raft's deck; the room
## baker sets its width and the water it floats on (map character F, see
## tools/bake_room.gd).

## Width in map cells (16 px).
@export var width_cells := 2
## The Water this raft floats on.
@export var water: NodePath
## How far the deck rides above the waterline.
@export var freeboard := 6.0
## How far it sinks with the cat on it.
@export var sink := 3.0
@export var bob_height := 1.5
@export var bob_speed := 2.2
## Lily pads: sink `sink_delay` seconds after the cat first lands, to
## `sink_depth` below the surface, and come back up `rise_delay` seconds
## after the cat is off the sunk pad.
@export var sinks := false
## Change it here to change every lily pad (rooms don't override it).
@export var sink_delay := 2.0
@export var sink_depth := 28.0
@export var rise_delay := 0.8
@export_group("Art")
## Raft_Left, Raft_Middle, Raft_Right and Raft_Single, in that order.
@export var textures: Array[Texture2D] = []
## Lily pads: the stem hanging under the pad's middle (drawn at art_scale).
@export var stem_texture: Texture2D
@export var art_scale := 2.0

const TILE := 16.0
const PLACEHOLDER := Color("6e563c")
## Lily pads afloat are drawn over the water (Water is z 1).
const FLOAT_Z := 2

var _water: Water
var _time := 0.0
var _load := 0.0  # 0 empty, 1 with the cat aboard (eased).
## Lily pads: seconds since the cat first landed, or -1 before it has.
var _landed_time := -1.0
var _away_time := 0.0
var _sunk := 0.0  # 0 floating, 1 fully under (eased).


func _ready() -> void:
	add_to_group(&"unsafe_ground")
	collision_layer = 1  # Solid like the world, so it can't be dropped through.
	collision_mask = 0
	var w := width_cells * TILE
	var rect := RectangleShape2D.new()
	rect.size = Vector2(w, TILE)  # The deck and the drum under it.
	var collision := CollisionShape2D.new()
	collision.shape = rect
	collision.position = rect.size / 2.0
	add_child(collision)
	if sinks:
		# Afloat, a lily pad lies on top of the water (z 1) so it's easy to see;
		# its stem hangs in the water, behind it.
		z_index = FLOAT_Z
		if stem_texture:
			var stem := Sprite2D.new()
			stem.name = "Stem"
			stem.texture = stem_texture
			stem.centered = false
			stem.scale = Vector2(art_scale, art_scale)
			stem.position = Vector2(roundf((w - stem_texture.get_width() * art_scale) / 2.0), 6.0)
			stem.z_as_relative = false
			stem.z_index = 0
			add_child(stem)
	_water = get_node_or_null(water) as Water
	_time = randf() * TAU
	if _water:
		global_position.y = _target_y()


func _physics_process(delta: float) -> void:
	if _water == null:
		return
	_time += delta
	var aboard := 1.0 if _cat_aboard() else 0.0
	_load = move_toward(_load, aboard, delta * 6.0)
	if sinks:
		if aboard > 0.0 and _landed_time < 0.0:
			_landed_time = 0.0  # The countdown starts on the first landing.
		if _landed_time >= 0.0:
			_landed_time += delta
		# Once under, it comes back up when the cat has been off it a while.
		if _landed_time > sink_delay:
			_away_time = 0.0 if aboard > 0.0 else _away_time + delta
			if _away_time > rise_delay:
				_landed_time = -1.0
				_away_time = 0.0
		var under := 1.0 if _landed_time > sink_delay else 0.0
		_sunk = move_toward(_sunk, under, delta * (4.0 if under > 0.0 else 1.5))
		# Going under, it's drawn behind the water.
		z_index = FLOAT_Z if _sunk < 0.15 else 0
	global_position.y = _target_y()


func is_sunk() -> bool:
	return _sunk > 0.5


func _target_y() -> float:
	var y := _water.surface_y() - freeboard + _load * sink + _sunk * sink_depth
	if not _water.is_drained():
		y += sin(_time * bob_speed) * bob_height * (1.0 - _load)
	# Never below the floor under the water: it rests there once drained.
	return minf(y, _water.bottom_y() - TILE)


func _cat_aboard() -> bool:
	var cat := get_tree().get_first_node_in_group(&"player") as Player
	if cat == null or not cat.is_on_floor():
		return false
	var feet := cat.global_position
	var left := global_position.x - 8.0
	var right := global_position.x + width_cells * TILE + 8.0
	return feet.x > left and feet.x < right and absf(feet.y - global_position.y) < 4.0


func _draw() -> void:
	if textures.size() < 4:
		draw_rect(Rect2(0.0, 0.0, width_cells * TILE, 8.0), PLACEHOLDER)
		return
	for i in width_cells:
		var tex := textures[3]
		if width_cells > 1:
			tex = textures[0] if i == 0 else (textures[2] if i == width_cells - 1 else textures[1])
		draw_texture_rect(tex, Rect2(i * TILE, 0.0, TILE, TILE), false)
