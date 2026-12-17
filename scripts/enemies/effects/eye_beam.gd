class_name EyeBeam
extends Hitbox
## eye_void's beam: a violet ray from the eye along `angle`, `reach` px long
## or to the first wall (unless `through_walls`); it passes through one-way
## platforms. 1 heart to the cat. It lives `time` s; the eye turns it
## (`angle`) for the ultra's sweep. Drawn as a glowing ray with a bright,
## flickering core.

const OUTER := Color(0.55, 0.25, 0.95, 0.45)
const MID := Color(0.75, 0.5, 1.0, 0.8)
const CORE := Color(0.97, 0.92, 1.0)

var angle := 0.0
var reach := 320.0
var through_walls := false
var time := 0.6
## How long the ray is right now (to a wall, or its full reach).
var length := 0.0
var _age := 0.0
var _shape: CollisionShape2D
var _segment := SegmentShape2D.new()


func _init() -> void:
	collision_layer = 0
	collision_mask = 16  # the cat
	damage = 1
	knockback_force = 150.0
	_shape = CollisionShape2D.new()
	_shape.shape = _segment
	add_child(_shape)
	z_index = 2


func _ready() -> void:
	activate()
	_aim()


func _physics_process(delta: float) -> void:
	_aim()
	super._physics_process(delta)
	_age += delta
	if _age >= time:
		deactivate()
		queue_free()
		return
	queue_redraw()


## Where it ends: its full reach, or the first wall.
func _aim() -> void:
	var dir := Vector2.from_angle(angle)
	length = reach
	if not through_walls:
		var ray := PhysicsRayQueryParameters2D.create(global_position, global_position + dir * reach, 1)
		var hit := get_world_2d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			length = global_position.distance_to(hit.position)
	_segment.a = Vector2.ZERO
	_segment.b = dir * length


func _draw() -> void:
	var dir := Vector2.from_angle(angle)
	var end := dir * length
	var fade := clampf(minf(_age / 0.05, (time - _age) / 0.1), 0.0, 1.0)
	var flicker := 0.85 + 0.15 * sin(_age * 90.0)
	var outer := OUTER
	outer.a *= fade
	var mid := MID
	mid.a *= fade
	var core := CORE
	core.a *= fade * flicker
	draw_line(Vector2.ZERO, end, outer, 7.0)
	draw_line(Vector2.ZERO, end, mid, 4.0)
	draw_line(Vector2.ZERO, end, core, 2.0)
	draw_circle(Vector2.ZERO, 4.0 * fade, mid)
	draw_circle(end, 3.0 * fade, mid)
