class_name Shimmer
extends Node2D
## The slight shimmer on something the cat can press up at and hasn't yet (a
## WorldObject, a CatBed): a sheen sliding over the decoration it stands for,
## and a small sparkle now and then. `stop` once it's been tried.

const SHEEN := preload("res://shaders/shimmer.gdshader")
const LIGHT := Color(1.0, 0.95, 0.75)
## How far a decoration's middle can be from the thing's to be it.
const NEAR := 14.0
const TWINKLE := 0.7  # s
const EVERY := 1.5  # s, between them

## What sparkles, from its origin.
var area := Rect2(-20.0, -40.0, 40.0, 40.0)
var _on: Array[Sprite2D] = []
var _time := 0.0


func _init() -> void:
	z_index = 2


func _ready() -> void:
	_time = fposmod(global_position.x * 0.037, EVERY)


## Puts the sheen on `sprites`.
func over(sprites: Array[Sprite2D]) -> void:
	for sprite in sprites:
		if sprite.material != null:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = SHEEN
		mat.set_shader_parameter(&"offset", global_position.x * 0.7)
		sprite.material = mat
		_on.append(sprite)
	if not sprites.is_empty():
		var s := sprites[0]
		area = Rect2(to_local(s.to_global(s.get_rect().position)), s.get_rect().size * s.scale)


## The decoration something at `at` (on the floor) stands for: of those with
## their middle over it, the nearest to it; failing any nearer the floor, one
## on the wall. Its own things first (`among`: the room's decorations).
static func decoration(among: Node, at: Vector2) -> Array[Sprite2D]:
	var best: Sprite2D = null
	var least := INF
	for node in among.get_children():
		var sprite := node as Sprite2D
		if sprite == null or sprite.texture == null or sprite.material != null:
			continue
		var off := sprite.global_position - at
		if absf(off.x) > NEAR or off.y > 4.0 or off.y < -190.0:
			continue
		var far := absf(off.x) - off.y
		if far < least:
			least = far
			best = sprite
	var out: Array[Sprite2D] = []
	if best != null:
		out.append(best)
	return out


func stop() -> void:
	for sprite in _on:
		if is_instance_valid(sprite):
			sprite.material = null
	_on.clear()
	queue_free()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var n := int(_time / EVERY)
	var t := fposmod(_time, EVERY) / TWINKLE
	if t >= 1.0:
		return
	# Somewhere on it, a different place each time.
	var spread := Vector2(fposmod(n * 0.618 + area.position.x * 0.013, 1.0), fposmod(n * 0.382 + 0.2, 1.0))
	var at := (area.position + area.size * (Vector2(0.15, 0.12) + spread * Vector2(0.7, 0.6))).round()
	var long := roundf(sin(t * PI) * 4.0)
	draw_rect(Rect2(at - Vector2(long, 0), Vector2(long * 2.0 + 1.0, 1.0)), Color(LIGHT, 0.75))
	draw_rect(Rect2(at - Vector2(0, long), Vector2(1.0, long * 2.0 + 1.0)), Color(LIGHT, 0.75))
	draw_rect(Rect2(at, Vector2.ONE), Color.WHITE)
