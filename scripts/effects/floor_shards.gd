class_name FloorShards
extends Node2D
## A cracked floor shattering (CrackedFloor.smash): quarters of its own tiles
## flung out from where the cat came down, tumbling as they fall and fade,
## in a puff of dust. Just for show.

const TIME := 0.9
const GRAVITY := 700.0
const PIECE := 8.0
const DUST := Color(0.85, 0.8, 0.72)

var _texture: Texture2D
var _color := CrackedFloor.PLACEHOLDER
## Each piece: {at, vel, turn, spin, region}.
var _pieces: Array[Dictionary] = []
var _dust: Array[Vector2] = []
var _time := 0.0


func burst(from: CrackedFloor, hit: Vector2) -> void:
	z_index = 2
	_texture = from.atlas()
	for cy in from.size_cells.y:
		for cx in from.size_cells.x:
			_dust.append(Vector2(cx + 0.5, cy + 0.5) * CrackedFloor.TILE)
			for q in 4:
				var corner := Vector2(q % 2, q / 2)
				var at := (Vector2(cx, cy) * 2.0 + corner + Vector2(0.5, 0.5)) * PIECE
				var region := Rect2()
				if _texture != null:
					region = Rect2(from.tile_region(cy * from.size_cells.x + cx).position + corner * PIECE / 2.0, Vector2.ONE * PIECE / 2.0)
				var away := at.x - hit.x
				_pieces.append({"at": at, "turn": 0.0, "region": region, "spin": randf_range(-12.0, 12.0),
						"vel": Vector2(away * randf_range(2.5, 5.0) + randf_range(-25.0, 25.0), randf_range(-170.0, 40.0))})


func _process(delta: float) -> void:
	_time += delta
	if _time >= TIME:
		queue_free()
		return
	for p in _pieces:
		p.vel.y += GRAVITY * delta
		p.at += p.vel * delta
		p.turn += p.spin * delta
	queue_redraw()


func _draw() -> void:
	var k := _time / TIME
	for i in _dust.size():
		var r := lerpf(6.0, 17.0, sqrt(k))
		draw_circle(_dust[i] + Vector2(0.0, -10.0 * k), r, Color(DUST, 0.4 * (1.0 - k) * (1.0 - k)))
	var tint := Color(1, 1, 1, clampf((1.0 - k) * 2.5, 0.0, 1.0))
	for p in _pieces:
		draw_set_transform((p.at as Vector2).round(), p.turn)
		var box := Rect2(-PIECE / 2.0, -PIECE / 2.0, PIECE, PIECE)
		if _texture != null:
			draw_texture_rect_region(_texture, box, p.region, tint)
		else:
			draw_rect(box, Color(_color, tint.a))
