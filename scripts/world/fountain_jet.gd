class_name FountainJet
extends Area2D
## A fountain nozzle in the ground that pulses: off for a while, then a jet
## of water shoots up, holds and falls away. While it's up, touching it
## tosses the cat high into the air (once per touch). Harmless.
##
## The node's origin is the bottom-centre of the nozzle's cell; the room
## baker sets how many cells tall the jet is (map character Y, see
## tools/bake_room.gd).

enum Phase { OFF, RISING, ON, FALLING }

## Jet height in map cells, counting the nozzle's cell.
@export var height_cells := 6
@export var toss_speed := 560.0
@export var off_time := 1.6
@export var rise_time := 0.25
@export var on_time := 1.3
@export var fall_time := 0.35
@export var phase_offset := 0.0
@export_group("Art")
@export var nozzle_texture: Texture2D
@export var water_texture: Texture2D
@export var spray_texture: Texture2D
@export var art_scale := 2.0

const TILE := 16.0
const WIDTH := 8.0  # The jet is a narrow column.

var phase := Phase.OFF
var _time := 0.0
var _level := 0.0  # 0 off, 1 full height.
var _tossed := false
var _cat: Player = null
var _spray: CPUParticles2D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 4  # The cat's body.
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var height := height_cells * TILE
	var rect := RectangleShape2D.new()
	rect.size = Vector2(WIDTH + 8.0, height)
	var collision := CollisionShape2D.new()
	collision.shape = rect
	collision.position = Vector2(0.0, -height / 2.0)
	add_child(collision)
	body_entered.connect(func(body: Node2D) -> void:
		if body is Player:
			_cat = body as Player
			_tossed = false)
	body_exited.connect(func(body: Node2D) -> void:
		if body == _cat:
			_cat = null)
	_spray = CPUParticles2D.new()
	_spray.amount = 12
	_spray.lifetime = 0.5
	_spray.direction = Vector2.UP
	_spray.spread = 60.0
	_spray.gravity = Vector2(0.0, 400.0)
	_spray.initial_velocity_min = 40.0
	_spray.initial_velocity_max = 80.0
	_spray.scale_amount_min = art_scale
	_spray.scale_amount_max = art_scale * 1.5
	if spray_texture:
		_spray.texture = spray_texture
	_spray.emitting = false
	add_child(_spray)
	_time = phase_offset


func is_on() -> bool:
	return phase == Phase.ON


## The top of the water column right now, as a height above the nozzle.
func jet_height() -> float:
	return _level * (height_cells * TILE - 6.0)


func _physics_process(delta: float) -> void:
	_time += delta
	var cycle := off_time + rise_time + on_time + fall_time
	var t := fposmod(_time, cycle)
	if t < off_time:
		phase = Phase.OFF
		_level = 0.0
		_tossed = false
	elif t < off_time + rise_time:
		phase = Phase.RISING
		_level = (t - off_time) / rise_time
	elif t < off_time + rise_time + on_time:
		phase = Phase.ON
		_level = 1.0
	else:
		phase = Phase.FALLING
		_level = 1.0 - (t - off_time - rise_time - on_time) / fall_time
	_spray.emitting = _level > 0.05
	_spray.position = Vector2(0.0, -6.0 - jet_height())
	# Toss the cat if it's in the water column.
	if _cat and not _tossed and phase in [Phase.RISING, Phase.ON]:
		if global_position.y - _cat.global_position.y < jet_height() + 6.0:
			_cat.bounce(toss_speed)
			_tossed = true
	queue_redraw()


func _draw() -> void:
	var s := art_scale
	var h := jet_height()
	if h > 0.0:
		var rect := Rect2(-WIDTH / 2.0, -6.0 - h, WIDTH, h)
		if water_texture:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
			draw_texture_rect(water_texture, Rect2(rect.position / s, rect.size / s), true)
			draw_set_transform(Vector2.ZERO)
		else:
			draw_rect(rect, Color(0.6, 0.8, 0.85, 0.8))
	if nozzle_texture:
		var size := nozzle_texture.get_size() * s
		draw_texture_rect(nozzle_texture, Rect2(Vector2(-size.x / 2.0, -size.y), size), false)
	else:
		draw_rect(Rect2(-8.0, -8.0, 16.0, 8.0), Color("a4a094"))
