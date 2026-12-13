class_name PulleyCrate
extends Node2D
## A heavy crate on a rope that blocks a low passage. It sits on the floor,
## is hauled up into a shaft in the ceiling, hangs there for a moment and
## drops again. The Basement's Dash gate: the gap under it stays open just
## long enough for a sprinting cat to get through, but not a running one.
##
## It's harmless. If it comes down on the cat, the cat is shoved back out the
## side it came in from, so a cat that's too slow just ends up where it
## started.
##
## The node's origin is the top-left corner of the crate when it rests on the
## floor; the room baker sets the size, how far it rises and where the pulley
## hangs (see tools/bake_room.gd, map character C).

## Crate size in map cells (16 px).
@export var size_cells := Vector2i(4, 2)
## How far the crate rises, in pixels.
@export var travel := 32.0
## Where the pulley hangs, as a y offset from the origin (negative is up).
@export var pulley_y := -40.0
@export_group("Timing")
## Seconds the crate rests on the floor.
@export var rest_time := 1.2
## Seconds it takes to haul the crate up.
@export var rise_time := 0.3
## Seconds it takes to drop.
@export var fall_time := 0.18
## Seconds the gap under the crate is tall enough for the cat. 0 works it out
## from the crate's width and the cat's run and sprint speeds: halfway between
## the time a sprinting cat needs to get under it and the time a running cat
## needs.
@export var open_time := 0.0
## Starts the cycle this many seconds in, so neighbouring crates can be out of step.
@export var phase_offset := 0.0
@export_group("Art")
@export var crate_texture: Texture2D
@export var rope_texture: Texture2D
@export var pulley_texture: Texture2D
@export var art_scale := 2.0

const TILE := 16.0
## The gap the cat needs: its body height plus a little room.
const CLEARANCE := Player.BODY_HEIGHT + 2.0
## The cat's collision box is 20 px wide, centred on its feet.
const CAT_HALF_WIDTH := 10.0
## Shove given to a cat pushed out from under the crate.
const BONK := Vector2(140.0, -100.0)

var _time := 0.0
var _hold_time := 0.0
var _lift := 0.0
var _side := -1.0  # Which side of the crate the cat was last on.

@onready var _body: AnimatableBody2D = $Crate
@onready var _shape: CollisionShape2D = $Crate/CollisionShape2D


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED  # The rope tiles downwards.
	var size := _size_px()
	var rect := RectangleShape2D.new()  # Its own shape, so crates can differ in size.
	rect.size = size
	_shape.shape = rect
	_shape.position = size / 2.0
	_hold_time = _work_out_hold_time()
	_time = phase_offset
	_lift = _lift_at(_time)
	_body.position = Vector2(0.0, -_lift)


func _size_px() -> Vector2:
	return Vector2(size_cells) * TILE


func _period() -> float:
	return rest_time + rise_time + _hold_time + fall_time


## How long to hang at the top so the gap stays open for the open time.
func _work_out_hold_time() -> float:
	if travel <= CLEARANCE:
		push_warning("%s only rises %d px; the cat needs %d px to get under it" % [name, travel, CLEARANCE])
		return 0.5
	var open := open_time
	if open <= 0.0:
		var run := 150.0
		var sprint := 260.0
		var player := get_tree().get_first_node_in_group(&"player") as Player
		if player:
			run = player.run_speed
			sprint = player.sprint_speed
		# To get through, the whole cat has to cross the crate's width.
		var distance := _size_px().x + CAT_HALF_WIDTH * 2.0
		open = 0.5 * (distance / run + distance / sprint)
	var above := 1.0 - CLEARANCE / travel  # Share of the travel that leaves room.
	var open_while_moving := rise_time * above + fall_time * sqrt(above)
	return maxf(0.05, open - open_while_moving)


## How high the crate is at time t of the cycle.
func _lift_at(t: float) -> float:
	t = fposmod(t, _period())
	if t < rest_time:
		return 0.0
	t -= rest_time
	if t < rise_time:
		return travel * t / rise_time  # Hauled up at a steady pace.
	t -= rise_time
	if t < _hold_time:
		return travel
	t -= _hold_time
	var f := t / fall_time
	return travel * (1.0 - f * f)  # Drops, speeding up.


func _physics_process(delta: float) -> void:
	_time += delta
	var lift := _lift_at(_time)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player:
		_keep_cat_clear(player, lift)
	if not is_equal_approx(lift, _lift):
		_lift = lift
		_body.position = Vector2(0.0, -_lift)
		queue_redraw()


## Remembers which side the cat is on, and shoves it back out that side if
## the crate is coming down on it.
func _keep_cat_clear(player: Player, lift: float) -> void:
	var crate := Rect2(global_position + Vector2(0.0, -lift), _size_px())
	var feet := player.global_position
	var cat := Rect2(feet + Vector2(-CAT_HALF_WIDTH, -Player.BODY_HEIGHT), Vector2(CAT_HALF_WIDTH * 2.0, Player.BODY_HEIGHT))
	var over := cat.end.x > crate.position.x and cat.position.x < crate.end.x
	if not over:
		_side = signf(feet.x - crate.get_center().x)
		return
	if lift >= _lift or not crate.intersects(cat):
		return  # Not coming down, or still above the cat.
	var edge := crate.position.x if _side < 0.0 else crate.end.x
	player.global_position.x = edge + _side * (CAT_HALF_WIDTH + 1.0)
	player.velocity = Vector2(_side * BONK.x, BONK.y)


func _draw() -> void:
	var size := _size_px()
	var top := -_lift
	var s := art_scale
	# Rope from the pulley wheel down to the crate's lifting eye.
	var rope_top := pulley_y + 5.0 * s
	if top > rope_top:
		var rope_rect := Rect2(size.x / 2.0 - s, rope_top, 2.0 * s, top - rope_top)
		if rope_texture:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
			draw_texture_rect(rope_texture, Rect2(rope_rect.position / s, rope_rect.size / s), true)
			draw_set_transform(Vector2.ZERO)
		else:
			draw_rect(rope_rect, Color("8c6a46"))
	if pulley_texture:
		var p := pulley_texture.get_size() * s
		draw_texture_rect(pulley_texture, Rect2(Vector2(size.x / 2.0 - p.x / 2.0, pulley_y), p), false)
	else:
		draw_circle(Vector2(size.x / 2.0, pulley_y + 6.0), 6.0, Color("54565a"))
	if crate_texture:
		draw_texture_rect(crate_texture, Rect2(Vector2(0.0, top), size), false)
	else:
		draw_rect(Rect2(Vector2(0.0, top), size), Color("6a4a32"))
		draw_rect(Rect2(Vector2(0.0, top), size), Color("2a1e18"), false, 2.0)
