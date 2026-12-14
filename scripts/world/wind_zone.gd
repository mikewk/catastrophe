class_name WindZone
extends Area2D
## A block of air where the wind pushes the cat sideways (see Player
## wind handling). A steady zone always blows; a gusting one is calm, then
## blows a few leaves as a warning, then gusts hard for a couple of seconds.
## Leaves and streaks show which way it blows; they're kept inside the
## zone, so what's drawn matches where the wind pushes.
##
## The node's origin is the top-left corner of the zone; the room baker sets
## it up from the decor file's `wind` lines (see tools/bake_room.gd).

enum Phase { CALM, WARNING, GUST }

## Size in map cells (16 px).
@export var size_cells := Vector2i(4, 4)
## +1 blows to the right, -1 to the left.
@export var direction := 1
## Gusts come and go; otherwise the wind blows steadily.
@export var gusting := false
## Push in pixels per second (the cat runs at 150).
@export var steady_strength := 70.0
@export var gust_strength := 130.0
@export var calm_time := 2.4
@export var warning_time := 0.8
@export var gust_time := 2.0
@export var phase_offset := 0.0
@export_group("Art")
@export var leaf_texture: Texture2D
@export var streak_texture: Texture2D
@export var art_scale := 2.0

const TILE := 16.0

var phase := Phase.GUST
var _time := 0.0
var _caught: Player = null
var _leaves: CPUParticles2D
var _streaks: CPUParticles2D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 4  # The cat's body.
	var size := Vector2(size_cells) * TILE
	var rect := RectangleShape2D.new()
	rect.size = size
	var collision := CollisionShape2D.new()
	collision.shape = rect
	collision.position = size / 2.0
	add_child(collision)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	# Leaves and streaks are clipped to the zone's rectangle.
	var clip := Control.new()
	clip.name = "Clip"
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.size = size
	add_child(clip)
	_leaves = _make_particles(clip, leaf_texture, size, maxi(4, size_cells.x * size_cells.y / 6), 1.0)
	_streaks = _make_particles(clip, streak_texture, size, maxi(4, size_cells.x * size_cells.y / 4), 2.0)
	_time = phase_offset
	_update_phase()


func _exit_tree() -> void:
	_let_go()


## How hard the wind pushes right now (signed: + right, - left).
func push() -> float:
	if not gusting:
		return direction * steady_strength
	return direction * gust_strength if phase == Phase.GUST else 0.0


func _physics_process(delta: float) -> void:
	_time += delta
	_update_phase()


func _update_phase() -> void:
	if not gusting:
		phase = Phase.GUST
		_leaves.emitting = true
		_streaks.emitting = true
		return
	var t := fposmod(_time, calm_time + warning_time + gust_time)
	if t < calm_time:
		phase = Phase.CALM
	elif t < calm_time + warning_time:
		phase = Phase.WARNING
	else:
		phase = Phase.GUST
	# Leaves first as a warning, then streaks join them for the gust.
	_leaves.emitting = phase != Phase.CALM
	_streaks.emitting = phase == Phase.GUST


func _make_particles(parent: Node, tex: Texture2D, size: Vector2, amount: int, scale_amount: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	# Born along the upwind edge; they live about long enough to cross the
	# zone, fading in and out at the ends (the clip trims any overshoot).
	p.lifetime = size.x / 185.0
	p.position = Vector2(8.0 if direction > 0 else size.x - 8.0, size.y / 2.0)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(8.0, maxf(size.y / 2.0 - 4.0, 1.0))
	p.direction = Vector2(direction, 0.0)
	p.spread = 4.0
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.1, 0.8, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = fade
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 150.0
	p.initial_velocity_max = 220.0
	p.angular_velocity_min = -200.0 if tex == leaf_texture else 0.0
	p.angular_velocity_max = 200.0 if tex == leaf_texture else 0.0
	p.scale_amount_min = art_scale * scale_amount * 0.7
	p.scale_amount_max = art_scale * scale_amount
	if tex:
		p.texture = tex
	else:
		p.color = Color(1, 1, 1, 0.5)
	p.emitting = false
	parent.add_child(p)
	return p


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		_caught = body as Player
		_caught.enter_wind(self)


func _on_body_exited(body: Node2D) -> void:
	if body == _caught:
		_let_go()


func _let_go() -> void:
	if is_instance_valid(_caught):
		_caught.exit_wind(self)
	_caught = null
