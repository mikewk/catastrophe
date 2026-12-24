class_name BreakableShards
extends Node2D
## A breakable smashing (Breakable.smash): its picture cut into pieces, flung
## up and out, that bounce once and lie there a moment. Just for show.

const TIME := 1.4
const GRAVITY := 760.0
const PIECE := 4  # art px, shown at 2x
const DUST := Color(0.95, 0.93, 0.88)

var _texture: Texture2D
var _pieces: Array[Dictionary] = []
var _time := 0.0


## Its origin's where the thing's bottom middle came down.
func burst(texture: Texture2D) -> void:
	z_index = 2
	_texture = texture
	var size := texture.get_size()
	for y in range(0, int(size.y), PIECE):
		for x in range(0, int(size.x), PIECE):
			var at := Vector2(x + PIECE / 2.0 - size.x / 2.0, y + PIECE / 2.0 - size.y) * 2.0
			_pieces.append({"at": at, "turn": 0.0, "spin": randf_range(-14.0, 14.0), "bounced": false,
					"region": Rect2(x, y, PIECE, PIECE), "vel": Vector2(at.x * randf_range(2.0, 6.0) + randf_range(-40.0, 40.0), randf_range(-190.0, -30.0))})


func _process(delta: float) -> void:
	_time += delta
	if _time >= TIME:
		queue_free()
		return
	for p in _pieces:
		p.vel.y += GRAVITY * delta
		p.at += p.vel * delta
		p.turn += p.spin * delta
		if p.at.y > -2.0 and p.vel.y > 0.0:
			p.at.y = -2.0
			p.vel = Vector2(p.vel.x * 0.35, 0.0 if p.bounced else p.vel.y * -0.3)
			p.spin *= 0.3
			p.bounced = true
	queue_redraw()


func _draw() -> void:
	var k := _time / TIME
	if k < 0.35:
		for i in 3:
			draw_circle(Vector2((i - 1) * 12.0, -6.0 - 14.0 * k), lerpf(5.0, 16.0, k / 0.35), Color(DUST, 0.35 * (1.0 - k / 0.35)))
	var tint := Color(1, 1, 1, clampf((1.0 - k) * 3.0, 0.0, 1.0))
	for p in _pieces:
		draw_set_transform((p.at as Vector2).round(), p.turn)
		draw_texture_rect_region(_texture, Rect2(-PIECE, -PIECE, PIECE * 2.0, PIECE * 2.0), p.region, tint)
