class_name BeeHive
extends Node2D
## A wild bees' nest that sends out a swarm at intervals. Each swarm flies
## out in a straight line (left, right, up or down) for a set distance and
## then disperses. Touching a swarm costs a heart and puts the cat back on
## safe ground, like a hazard. The hive shakes just before a swarm comes out.
##
## The node's origin is the centre of the hive's cell; the room baker sets
## it up from the decor file's `bees` lines (see tools/bake_room.gd).

## Which way the swarms fly.
@export var direction := Vector2i.RIGHT
## How far a swarm flies before it disperses, in map cells.
@export var length_cells := 10
## Seconds between swarms, and their speed in pixels per second.
@export var interval := 3.0
@export var speed := 110.0
## Seconds the hive shakes before a swarm comes out.
@export var warning_time := 0.6
@export var phase_offset := 0.0
@export_group("Art")
@export var hive_texture: Texture2D
@export var bee_texture: Texture2D
@export var art_scale := 2.0

const TILE := 16.0

var _time := 0.0
var _shake := 0.0


func _ready() -> void:
	_time = phase_offset


func _physics_process(delta: float) -> void:
	var before := fposmod(_time, interval)
	_time += delta
	var now := fposmod(_time, interval)
	if now < before:  # The interval came round: out comes a swarm.
		_release()
	var warning := now > interval - warning_time
	var shake := 1.0 if warning else 0.0
	if shake != _shake or warning:
		_shake = shake
		queue_redraw()


func _release() -> void:
	var swarm := BeeSwarm.new()
	swarm.name = "Swarm"
	swarm.direction = Vector2(direction)
	swarm.distance = length_cells * TILE
	swarm.speed = speed
	swarm.bee_texture = bee_texture
	swarm.art_scale = art_scale
	add_child(swarm, true)


func _draw() -> void:
	var offset := Vector2.ZERO
	if _shake > 0.0:
		offset.x = 1.0 if int(_time * 30.0) % 2 == 0 else -1.0
	if hive_texture:
		var size := hive_texture.get_size() * art_scale
		# Hangs from the top of its cell.
		draw_texture_rect(hive_texture, Rect2(Vector2(-size.x / 2.0, -TILE / 2.0) + offset, size), false)
	else:
		draw_circle(offset + Vector2(0.0, 4.0), 9.0, Color("a27e3e"))
