class_name CatBed
extends Area2D
## A cat bed: a save point. Coming up to it finds it (the map marks it from
## then on); pressing up at it, the cat curls up in it and sleeps, which
## refills it, brings every room's enemies back and saves the game (Game.rest
## does all that; the bed only asks). Special, while it sleeps there, opens
## the bed's menu (BedMenu: fast travel, equipment). A saved game starts in the last bed
## rested in, and on Hard, dying goes back to it.
##
## The paw print on its rim is dull until the cat's rested in it, and glows
## while it's the last one it did.
##
## Until it's been rested in once, it sparkles a little (Shimmer).
##
## Placed by a room's decor file: `bed x y` (tools/bake_room.gd), one a room
## at most. Its origin is the middle of its foot, on the floor.

const BACK := preload("res://assets/pickups/bed_back.png")
const FRONT := preload("res://assets/pickups/bed_front.png")
const PAW := preload("res://assets/pickups/bed_paw.png")
const LIGHT := Color(1.0, 0.86, 0.5)
## Drawn at 2x, like the zone art (the paw print at 1x: it's a small one).
const SCALE := 2.0
const MOTES := 6
const BURST_TIME := 0.8
## How far either side of its middle the cat can lie down from.
const REACH := 20.0
## How high over the bed its prompt shows.
const PROMPT_LIFT := 50.0

## The cat's pressed up at the bed.
signal rest_wanted(bed: CatBed)

var _shimmer: Shimmer
var _cat: Player
var _prompt: PixelText
var _menu_prompt: PixelText
var _paw: Sprite2D
var _paw_glow: Sprite2D
var _light: Sprite2D
var _motes: Node2D
var _time := 0.0
var _burst := 0.0


func _ready() -> void:
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var middle := Vector2(0.0, -BACK.get_height() * SCALE / 2.0)
	_light = _sprite(AbilityShrine._glow_texture(48), middle, -1, additive)
	_sprite(BACK, middle, -1).scale = Vector2.ONE * SCALE
	# The near side of the rim goes over the cat, so it lies in the bed.
	_sprite(FRONT, middle, 1).scale = Vector2.ONE * SCALE
	var paw_at := Vector2(-0.5, -5.0)
	_paw = _sprite(PAW, paw_at, 1)
	_paw_glow = _sprite(AbilityShrine._glow_texture(8), paw_at, 1, additive)
	_motes = Node2D.new()
	_motes.name = "Motes"
	_motes.material = additive
	_motes.z_index = 1
	_motes.draw.connect(_draw_motes)
	add_child(_motes)

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(REACH * 2.0, 20.0)
	shape.shape = rect
	shape.position = Vector2(0.0, -10.0)
	add_child(shape)
	collision_layer = 0
	collision_mask = 4  # the cat
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(func(body: Node2D) -> void:
			if body == _cat:
				_cat = null)
	ControlHints.changed.connect(_say_how)
	_say_how()
	if not GameState.has_world_flag("rested:" + room_id()):
		_shimmer = Shimmer.new()
		_shimmer.area = Rect2(-24.0, -26.0, 48.0, 22.0)
		add_child(_shimmer)
		GameState.world_flag_set.connect(_on_world_flag)


## Rested in: no more sparkling.
func _on_world_flag(key: String) -> void:
	if _shimmer != null and key == "rested:" + room_id():
		_shimmer.stop()
		_shimmer = null


func _sprite(texture: Texture2D, at: Vector2, z: int, mat: Material = null) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = texture
	s.position = at
	s.z_index = z
	s.material = mat
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(s)
	return s


## The room it's in (its id in the world).
func room_id() -> String:
	var node := get_parent()
	while node != null and not node is Room:
		node = node.get_parent()
	return (node as Room).room_id if node != null else ""


## Whether it's the last bed the cat rested in.
func is_current() -> bool:
	return GameState.current_bed != "" and GameState.current_bed == room_id()


## Its prompt, for the controls in use. (Remade: a PixelText is one line.)
func _say_how() -> void:
	_prompt = _make_prompt(_prompt, ControlHints.rest())
	_menu_prompt = _make_prompt(_menu_prompt, ControlHints.bed_menu())


func _make_prompt(old: PixelText, text: String) -> PixelText:
	if old != null:
		old.queue_free()
	var prompt := PixelText.new(text, 8, Color.WHITE)
	prompt.z_index = 5
	prompt.visible = false
	add_child(prompt)
	# Over the bed, but never past the sides of the room.
	var x := -prompt.size.x / 2.0
	var node := get_parent()
	while node != null and not node is Room:
		node = node.get_parent()
	if node != null and node.is_node_ready():
		x = _within((node as Room).get_bounds(), x, prompt.size.x)
	elif node != null:
		node.ready.connect(func() -> void:
				if is_instance_valid(prompt):
					prompt.position.x = _within((node as Room).get_bounds(), x, prompt.size.x), CONNECT_ONE_SHOT)
	prompt.position = Vector2(roundf(x), -PROMPT_LIFT)
	return prompt


func _within(bounds: Rect2, x: float, width: float) -> float:
	var left := bounds.position.x + 4.0 - global_position.x
	var right := bounds.end.x - 4.0 - width - global_position.x
	return roundf(clampf(x, left, maxf(left, right)))


func prompt_shows() -> bool:
	return _prompt.visible


## Puts its prompts away (the cat's menu's up, or it's off travelling; while
## the game's held still they don't come back by themselves).
func hush() -> void:
	_prompt.hide()
	_menu_prompt.hide()


func menu_prompt_shows() -> bool:
	return _menu_prompt.visible


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		_cat = body
		GameState.find_bed(room_id())


func _physics_process(_delta: float) -> void:
	var ready_to := _cat != null and _cat.can_rest()
	_prompt.visible = ready_to
	_menu_prompt.visible = _cat != null and _cat.is_asleep()
	if ready_to and Input.is_action_just_pressed(&"move_up"):
		rest_wanted.emit(self)


## The game's saved: a ring of light from the paw print.
func shine() -> void:
	_burst = BURST_TIME


func _process(delta: float) -> void:
	_time += delta
	_burst = maxf(_burst - delta, 0.0)
	var pulse := 0.5 + 0.5 * sin(_time * 2.0)
	var lit := is_current()
	_paw.modulate = Color.WHITE if lit else Color(0.62, 0.62, 0.72)
	_paw_glow.modulate = Color(LIGHT, 0.25 + 0.3 * pulse if lit else 0.0)
	_light.modulate = Color(LIGHT, (0.16 if lit else 0.07) + 0.05 * pulse)
	_motes.queue_redraw()


func _draw_motes() -> void:
	# A few motes drifting up out of the fleece.
	for i in MOTES:
		var life := fposmod(_time * 0.3 + float(i) / MOTES, 1.0)
		var x := -15.0 + 30.0 * fposmod(i * 0.618, 1.0) + sin(_time * 1.3 + i * 2.0) * 2.0
		var p := Vector2(x, -12.0 - life * 22.0)
		_motes.draw_rect(Rect2(p.floor(), Vector2.ONE * (2.0 if i % 3 == 0 else 1.0)), Color(LIGHT, sin(life * PI) * 0.7))
	if _burst > 0.0:
		var k := 1.0 - _burst / BURST_TIME
		var at := Vector2(0.0, -10.0)
		_motes.draw_arc(at, 8.0 + 34.0 * k, 0.0, TAU, 32, Color(LIGHT, 0.8 * (1.0 - k)), 2.0 * (1.0 - k) + 0.5, true)
		for i in 10:
			var dir := Vector2.from_angle(PI + i * PI / 9.0)
			_motes.draw_rect(Rect2((at + dir * (8.0 + 38.0 * k)).floor(), Vector2(2, 2)), Color(LIGHT, 1.0 - k))
