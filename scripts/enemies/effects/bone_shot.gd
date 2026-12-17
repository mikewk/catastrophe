class_name BoneShot
extends Hitbox
## A thrown bone, spinning, half a heart to the cat.
##
## LOB (bonepile_bone, bonepile_grave): flies in an arc under gravity; it
## clatters to a stop where it lands, or breaks off the cat.
##
## BOOMERANG (skeleton_cursed's femur): flies out `distance` px along `aim`
## (at the cat: up, down or across), bowing up a little, turns, and comes
## back the same way to the thrower, taking
## `time` s in all. Nothing stops it: it goes through terrain, and it can hit
## the cat once on the way out and once on the way back. `homing` (the
## ultra's) steers it gently toward the cat's height on its way back.

enum Mode { LOB, BOOMERANG }

const BONE := Color(0.93, 0.9, 0.8)
const SHADE := Color(0.62, 0.58, 0.5)

var mode := Mode.LOB
var velocity := Vector2.ZERO
var fall_gravity := 520.0
# Boomerang
var thrower: Node2D
var origin := Vector2.ZERO
var dir := 1.0
## Which way a boomerang flies out (unit length); straight along `dir` if
## left at zero.
var aim := Vector2.ZERO
var distance := 96.0
var time := 1.2
var arc := 14.0
var homing := 0.0
## Whether it's turned back (a boomerang).
var returning := false

var _t := 0.0
var _spin := 0.0
var _y_off := 0.0
var _done := false


func _init() -> void:
	collision_layer = 0
	collision_mask = 16  # the cat's hurtbox
	heart_damage = 0.5
	knockback_force = 90.0
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(8.0, 8.0)
	shape.shape = box
	add_child(shape)
	z_index = 1
	hit_landed.connect(func(_t: Node) -> void:
		if mode == Mode.LOB:
			_finish())


func _ready() -> void:
	if mode == Mode.BOOMERANG:
		origin = global_position
	activate()


## The velocity that lobs a bone from `from` to land at `to` in `flight` s.
static func lob_velocity(from: Vector2, to: Vector2, flight: float, g := 520.0) -> Vector2:
	return Vector2((to.x - from.x) / flight, (to.y - from.y) / flight - 0.5 * g * flight)


## How far through its flight a boomerang is (0 to 1).
func progress() -> float:
	return clampf(_t / time, 0.0, 1.0) if mode == Mode.BOOMERANG else 1.0


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _done:
		return
	_spin += delta * (18.0 if mode == Mode.BOOMERANG else 12.0)
	queue_redraw()
	if mode == Mode.BOOMERANG:
		_fly_boomerang(delta)
	else:
		_fly_lob(delta)


func _fly_boomerang(delta: float) -> void:
	_t += delta
	var f := clampf(_t / time, 0.0, 1.0)
	if f >= 0.5 and not returning:
		returning = true
		_already_hit.clear()  # it can hit the cat again on its way back
	if returning and homing > 0.0:
		var cat := get_tree().get_first_node_in_group(&"player") as Node2D
		if cat:
			var want := (cat.global_position.y - 12.0) - (origin.y - arc * sin(PI * f))
			_y_off = move_toward(_y_off, want, homing * delta)
	else:
		_y_off = move_toward(_y_off, 0.0, homing * delta) if homing > 0.0 else 0.0
	# Back where the thrower is now, if it's still about.
	var home := origin
	if returning and is_instance_valid(thrower):
		home = origin.lerp(thrower.global_position + Vector2(0.0, -16.0), (f - 0.5) * 2.0)
	var out := aim if aim != Vector2.ZERO else Vector2(dir, 0.0)
	global_position = home + out * distance * sin(PI * f) + Vector2(0.0, -arc * sin(PI * f) + _y_off)
	if f >= 1.0:
		_finish(not is_instance_valid(thrower))


func _fly_lob(delta: float) -> void:
	velocity.y += fall_gravity * delta
	var step := velocity * delta
	var mask := 1 | (64 if velocity.y > 0.0 else 0)
	var ray := PhysicsRayQueryParameters2D.create(global_position, global_position + step, mask)
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		global_position = hit.position
		_finish(true)
		return
	global_position += step
	_t += delta
	if _t > 5.0:
		_finish()


## Done: it stops hurting and goes (clattering where it lies, if `clatter`).
func _finish(clatter := false) -> void:
	if _done:
		return
	_done = true
	deactivate()
	var tween := create_tween()
	if clatter:
		tween.tween_property(self, ^"_spin", _spin + 1.5, 0.25)
		tween.tween_interval(0.3)
	tween.tween_property(self, ^"modulate:a", 0.0, 0.25)
	tween.tween_callback(queue_free)


func _draw() -> void:
	# A femur: a shaft with a knob at each end, spinning.
	draw_set_transform(Vector2.ZERO, snappedf(_spin, PI / 8.0))
	draw_rect(Rect2(-4, -1, 8, 2), BONE)
	draw_rect(Rect2(-4, 1, 8, 1), SHADE)
	for x: float in [-6.0, 4.0]:
		draw_rect(Rect2(x, -2, 2, 4), BONE)
		draw_rect(Rect2(x, 2, 2, 1), SHADE)
