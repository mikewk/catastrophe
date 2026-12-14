class_name BeeSwarm
extends Hitbox
## A swarm of bees flying out from a BeeHive in a straight line. A hazard:
## touching it costs a heart and puts the cat back on safe ground. It
## disperses once it has flown `distance` pixels.

@export var direction := Vector2.RIGHT
@export var distance := 160.0
@export var speed := 110.0
@export var bee_texture: Texture2D
@export var art_scale := 2.0

const RADIUS := 11.0
const BEES := 9
const FADE_TIME := 0.3

var _flown := 0.0
var _fading := false
var _time := 0.0
var _offsets: Array[Vector2] = []


func _ready() -> void:
	collision_layer = 0
	collision_mask = 16  # The cat's hurtbox.
	is_hazard = true
	continuous = true
	z_index = 2
	var shape := CircleShape2D.new()
	shape.radius = RADIUS
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)
	for i in BEES:
		_offsets.append(Vector2(randf_range(-1, 1), randf_range(-1, 1)) * RADIUS * 0.8)


func _physics_process(delta: float) -> void:
	super(delta)
	_time += delta
	if _fading:
		return
	position += direction * speed * delta
	_flown += speed * delta
	if _flown >= distance:
		_fading = true
		deactivate()
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 0.0, FADE_TIME)
		tween.tween_callback(queue_free)
	queue_redraw()


func _draw() -> void:
	for i in _offsets.size():
		# Each bee buzzes round its spot in the swarm.
		var p := _offsets[i] + Vector2(sin(_time * 23.0 + i), cos(_time * 19.0 + i * 2.0)) * 3.0
		if bee_texture:
			var size := bee_texture.get_size() * art_scale
			draw_texture_rect(bee_texture, Rect2(p - size / 2.0, size), false)
		else:
			draw_circle(p, 2.0, Color("ecbe28"))
