class_name BrineGlob
extends Hitbox
## A glob of brine spat by an ooze_brine, flying in an arc. A direct hit
## costs the cat a heart; wherever it comes down on a floor it leaves a
## BrinePuddle that slows the cat.

const COLOR := Color(0.25, 0.62, 0.7)
const SHINE := Color(0.75, 0.95, 0.98)
const FLOOR_MASK := 1 | 64  # ground and one-way platforms (puddles land on both)

@export var fall_gravity := 600.0
@export var puddle_life := 3.0
@export var puddle_width := 28.0
var velocity := Vector2.ZERO
var _age := 0.0


func _init() -> void:
	collision_layer = 0
	collision_mask = 16  # the cat's hurtbox
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 4.0
	shape.shape = circle
	add_child(shape)
	hit_landed.connect(func(_target: Node) -> void: _splash(true))


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if is_queued_for_deletion():
		return
	_age += delta
	velocity.y += fall_gravity * delta
	var step := velocity * delta
	# Ground always stops it; one-way platforms only catch it on the way down.
	var mask := 1 | (64 if velocity.y > 0.0 else 0)
	var query := PhysicsRayQueryParameters2D.create(global_position, global_position + step, mask)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = hit.position
		_splash(false, hit.normal.y < -0.5)  # a puddle only on a floor
		return
	global_position += step
	if _age > 4.0:
		queue_free()


## Bursts; leaves a puddle on the floor where it landed (or under the cat it
## hit, if there's floor just below).
func _splash(on_cat: bool, puddle := true) -> void:
	if is_queued_for_deletion():
		return
	deactivate()
	if puddle:
		var at := global_position
		if on_cat:
			var down := PhysicsRayQueryParameters2D.create(at, at + Vector2(0.0, 40.0), FLOOR_MASK)
			var floor_hit := get_world_2d().direct_space_state.intersect_ray(down)
			puddle = not floor_hit.is_empty()
			if puddle:
				at = floor_hit.position
		if puddle:
			var p := BrinePuddle.new()
			p.life = puddle_life
			p.width = puddle_width
			p.position = at
			get_parent().add_child.call_deferred(p)
	queue_free()


func _draw() -> void:
	draw_rect(Rect2(-3.0, -3.0, 6.0, 6.0), COLOR)
	draw_rect(Rect2(-2.0, -4.0, 4.0, 8.0), COLOR)
	draw_rect(Rect2(-4.0, -2.0, 8.0, 4.0), COLOR)
	draw_rect(Rect2(-2.0, -2.0, 2.0, 2.0), SHINE)
