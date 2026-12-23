class_name AbilityShrine
extends Area2D
## An ability's shrine: a carved stone pedestal, a paw print glowing on it,
## and the ability's token floating over it (a feather for Double Jump, a
## paw for Pounce Slam, a tuft of fur for Thick Coat),
## bobbing and now and then turning, light motes spiralling up round it and
## a soft light pulsing on the wall behind. Walking into it takes the token:
## it bursts in a ring of light, the ability's found, and the AbilityBanner
## says what it does (the game holds still meanwhile). The pedestal stays,
## its paw print dimmed; it's empty from then on (also when the room's
## entered with the ability already found).
##
## Placed by a room's decor file: `shrine <ability> x y` (tools/bake_room.gd).

const PEDESTAL := preload("res://assets/pickups/pedestal.png")
const PEDESTAL_GLOW := preload("res://assets/pickups/pedestal_glow.png")
## Each ability's token, drawn at 1x (like the cat).
const TOKENS := {
	"double_jump": preload("res://assets/pickups/feather.png"),
	"pounce_slam": preload("res://assets/pickups/slam_paw.png"),
	"thick_coat": preload("res://assets/pickups/fur.png"),
}
const LIGHT := Color(1.0, 0.9, 0.6)
## The pedestal is drawn at 2x, like the zone art.
const PEDESTAL_SCALE := 2.0
## How high the token floats: its middle, above the pedestal's top.
const TOKEN_LIFT := 16.0
const MOTES := 9
const BURST_TIME := 0.7

@export_enum("dash", "double_jump", "wall_jump", "wall_climb", "dig", "pounce_slam", "thick_coat") var ability := "double_jump"

var _time := 0.0
var _empty := false
## Counts down after the token's taken (the ring of light).
var _burst := 0.0
var _wall_glow: Sprite2D
var _paw_glow: Sprite2D
var _token_glow: Sprite2D
var _token: Sprite2D
var _motes: Node2D
var _top := 0.0  # the pedestal's top, from the shrine's feet


func _ready() -> void:
	# The burst keeps playing while the banner holds the game still.
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = -1  # behind the cat
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_top = -PEDESTAL.get_height() * PEDESTAL_SCALE
	var token_at := Vector2(0, _top - TOKEN_LIFT)

	_wall_glow = _sprite(_glow_texture(64), token_at + Vector2(0, 6), additive)
	_wall_glow.modulate = Color(LIGHT, 0.0)
	var pedestal := _sprite(PEDESTAL, Vector2(0, _top / 2.0), null)
	pedestal.scale = Vector2.ONE * PEDESTAL_SCALE
	_paw_glow = _sprite(PEDESTAL_GLOW, pedestal.position, additive)
	_paw_glow.scale = pedestal.scale
	_token_glow = _sprite(_glow_texture(32), token_at, additive)
	_token = _sprite(TOKENS.get(ability, TOKENS.double_jump), token_at, null)
	_motes = Node2D.new()
	_motes.name = "Motes"
	_motes.material = additive
	_motes.draw.connect(_draw_motes)
	add_child(_motes)

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(22.0, -_top + TOKEN_LIFT + 14.0)
	shape.shape = rect
	shape.position = Vector2(0, -rect.size.y / 2.0)
	add_child(shape)
	collision_layer = 0
	collision_mask = 4  # the cat
	monitorable = false
	body_entered.connect(_on_body_entered)
	_set_empty(GameState.has_ability(StringName(ability)))


func _sprite(texture: Texture2D, at: Vector2, mat: Material) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = texture
	s.position = at
	s.material = mat
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(s)
	return s


## A soft round light, `radius` px, brightest in the middle.
static func _glow_texture(radius: int) -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.45))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = radius * 2
	t.height = radius * 2
	return t


func is_empty() -> bool:
	return _empty


func _set_empty(empty: bool) -> void:
	_empty = empty
	_token.visible = not empty
	_token_glow.visible = not empty
	set_deferred(&"monitoring", not empty)


func _process(delta: float) -> void:
	_time += delta
	var pulse := 0.5 + 0.5 * sin(_time * 2.2)
	if _empty:
		_paw_glow.modulate = Color(1, 1, 1, 0.18 + 0.06 * pulse)
		_wall_glow.modulate = Color(LIGHT, 0.0)
	else:
		_paw_glow.modulate = Color(1, 1, 1, 0.45 + 0.45 * pulse)
		_wall_glow.modulate = Color(LIGHT, 0.10 + 0.08 * pulse)
		_token_glow.modulate = Color(LIGHT, 0.55 + 0.3 * pulse)
		var at := Vector2(0, _top - TOKEN_LIFT + sin(_time * 1.7) * 2.5)
		_token.position = at
		_token_glow.position = at
		# Every 4 s it turns once round (squashed sideways, as if seen
		# edge-on halfway).
		var spin := fposmod(_time, 4.0)
		_token.scale.x = cos(spin / 0.6 * TAU) if spin < 0.6 else 1.0
	if _burst > 0.0:
		_burst = maxf(_burst - delta, 0.0)
	_motes.queue_redraw()


func _draw_motes() -> void:
	var at := Vector2(0, _top - TOKEN_LIFT)
	if _burst > 0.0:
		# The ring of light and the motes flung out from where the token was.
		var k := 1.0 - _burst / BURST_TIME
		var fade := 1.0 - k
		_motes.draw_arc(at, 6.0 + 34.0 * k, 0.0, TAU, 32, Color(LIGHT, 0.9 * fade), 2.0 * fade + 0.5, true)
		_motes.draw_circle(at, 14.0 * fade, Color(1, 1, 1, 0.6 * fade))
		for i in 12:
			var dir := Vector2.from_angle(i * TAU / 12.0 + 0.3)
			_motes.draw_rect(Rect2(at + dir * (4.0 + 40.0 * k) - Vector2.ONE, Vector2(2, 2)), Color(LIGHT, fade))
	if _empty:
		return
	# Motes spiralling up round the token, each fading in and out on its way.
	for i in MOTES:
		var life := fposmod(_time * 0.55 + float(i) / MOTES, 1.0)
		var angle := _time * 1.6 + i * TAU / MOTES
		var radius := 11.0 - 5.0 * life
		var p := at + Vector2(cos(angle) * radius, 14.0 - life * 34.0)
		var alpha := sin(life * PI) * (0.55 + 0.45 * (1.0 if sin(angle) > 0.0 else 0.4))
		_motes.draw_rect(Rect2(p.floor(), Vector2(1, 1) if i % 3 else Vector2(2, 2)), Color(LIGHT, alpha))


func _on_body_entered(body: Node2D) -> void:
	if _empty or not body is Player:
		return
	_set_empty(true)
	_burst = BURST_TIME
	var banner := get_tree().get_first_node_in_group(&"ability_banner") as AbilityBanner
	if banner != null:
		banner.show_ability(StringName(ability), TOKENS.get(ability))
	GameState.unlock_ability(StringName(ability))
