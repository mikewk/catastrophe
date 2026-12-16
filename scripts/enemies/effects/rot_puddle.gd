class_name RotPuddle
extends Area2D
## A puddle of rot left by a grub_rot, lying flat on whatever surface it was
## on (floor, wall or ceiling; `normal` points off that surface). The cat in
## it is slowed, as by a cobweb, and stung for `sting` hearts each
## `sting_every` seconds (a damage tick with no knockback and a short
## immunity after; the first the moment it steps in). Stinging puddles bristle
## with bright green spikes. It lasts `life` seconds, then fades.
##
## A trap puddle (left by a grub_rot as it dies) grows from `width` to
## `grow_to` over `grow_time` seconds, and the cat in it can't jump: it
## has to walk out. A normal grub's trap doesn't sting (sting 0).

const GOO := Color(0.32, 0.36, 0.12)
const DARK := Color(0.2, 0.22, 0.07)
const SHINE := Color(0.62, 0.68, 0.3)
const SPIKE := Color(0.55, 1.0, 0.2)
const SPIKE_TIP := Color(0.85, 1.0, 0.55)

var normal := Vector2.UP
var width := 32.0
var grow_to := 0.0
var grow_time := 0.0
var life := 4.0
var sting := 0.5
var sting_every := 1.0
## After a sting the cat can't be hurt for this long (a short immunity).
var immunity := 0.4
var trap := false
var _age := 0.0
var _shape: RectangleShape2D
var _player: Player
var _next_sting := 0.0
var _fading := false
var _bubbles: Array[Vector2] = []


func _ready() -> void:
	collision_layer = 0
	collision_mask = 4  # the cat's body
	monitorable = false
	z_index = 1
	rotation = Vector2.UP.angle_to(normal)
	var shape := CollisionShape2D.new()
	_shape = RectangleShape2D.new()
	shape.shape = _shape
	shape.position = Vector2(0.0, -5.0)  # a little off the surface, to catch feet
	add_child(shape)
	_resize(width)
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)
	for i in 4:
		_bubbles.append(Vector2(randf_range(-0.45, 0.45), randf() * TAU))


func _physics_process(delta: float) -> void:
	_age += delta
	if grow_to > width and grow_time > 0.0:
		_resize(lerpf(width, grow_to, clampf(_age / grow_time, 0.0, 1.0)))
	if _player and is_instance_valid(_player) and sting > 0.0 and not _fading:
		_next_sting -= delta
		# Due a sting: it lands as soon as the cat can be hurt.
		if _next_sting <= 0.0 and _player.sting(sting, immunity):
			_next_sting = sting_every
	if _age >= life and not _fading:
		_fading = true
		_release()
		set_deferred(&"monitoring", false)
		var tween := create_tween()
		tween.tween_property(self, ^"modulate:a", 0.0, 0.35)
		tween.tween_callback(queue_free)
	queue_redraw()


## How wide it is now.
func current_width() -> float:
	return _shape.size.x


func _resize(w: float) -> void:
	_shape.size = Vector2(w, 12.0)


func _on_enter(body: Node2D) -> void:
	var p := body as Player
	if p == null or _fading:
		return
	_player = p
	_next_sting = 0.0  # stings the moment it steps in
	p.enter_web(self)
	if trap:
		p.enter_trap(self)


func _on_exit(body: Node2D) -> void:
	if body == _player:
		_release()


func _release() -> void:
	if _player and is_instance_valid(_player):
		_player.exit_web(self)
		_player.exit_trap(self)
	_player = null


func _exit_tree() -> void:
	_release()


func _draw() -> void:
	# A flat, lumpy slick with a darker rim and a shine, chunky like the art.
	var w := snappedf(current_width(), 2.0)
	var half := w / 2.0
	draw_rect(Rect2(-half, -3, w, 3), GOO)
	draw_rect(Rect2(-half + 2, -4, w - 4, 1), GOO)
	draw_rect(Rect2(-half, -1, w, 1), DARK)
	draw_rect(Rect2(-half + 4, -3, maxf(w * 0.3, 2.0), 1), SHINE)
	# Bright green spikes poking up out of a stinging puddle.
	if sting > 0.0:
		var x := -half + 3.0
		var i := 0
		while x < half - 2.0:
			var tall := 3.0 if i % 2 == 0 else 2.0
			draw_rect(Rect2(x, -3.0 - tall, 2.0, tall), SPIKE)
			draw_rect(Rect2(x, -4.0 - tall, 1.0, 1.0), SPIKE_TIP)
			x += 6.0
			i += 1
	for b in _bubbles:
		var up := 0.5 + 0.5 * sin(_age * 3.0 + b.y)
		if up > 0.6:
			draw_rect(Rect2(snappedf(b.x * w, 2.0), -5, 2, 2), SHINE if up > 0.85 else GOO)
