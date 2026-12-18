class_name EnergyOrb
extends Area2D
## The energy an imp_ember stole, dropped when it's killed in time: a
## glowing orb that drifts down to rest on the ground and gives `amount`
## energy back when the cat touches it. It fades away after `life` s.

const CORE := Color(1.0, 0.95, 0.6)
const GLOW := Color(1.0, 0.7, 0.2, 0.55)

var amount := 25.0
var life := 8.0
var _age := 0.0
var _rest_y := INF


func _init() -> void:
	collision_layer = 0
	collision_mask = 4  # the cat's body
	monitorable = false
	z_index = 2


func _ready() -> void:
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 7.0
	shape.shape = circle
	add_child(shape)
	var hit := get_world_2d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0.0, 400.0), 1 | 64))
	if not hit.is_empty():
		_rest_y = hit.position.y - 8.0


func _physics_process(delta: float) -> void:
	_age += delta
	if global_position.y < _rest_y:
		global_position.y = minf(global_position.y + 60.0 * delta, _rest_y)
	for body in get_overlapping_bodies():
		if body is Player and (body as Player).state != Player.State.DEAD:
			GameState.restore_energy(amount)
			_finish(0.15)
			return
	if _age >= life:
		_finish(0.4)
		return
	queue_redraw()


func _finish(fade: float) -> void:
	set_physics_process(false)
	set_deferred(&"monitoring", false)
	var tween := create_tween().set_parallel()
	tween.tween_property(self, ^"scale", Vector2(1.8, 1.8), fade)
	tween.tween_property(self, ^"modulate:a", 0.0, fade)
	tween.chain().tween_callback(queue_free)


func _draw() -> void:
	var pulse := 1.0 + 0.25 * sin(_age * 6.0)
	if life - _age < 2.0 and int(_age * 8.0) % 2 == 0:
		pulse *= 0.7  # blinking as it's about to go
	draw_circle(Vector2.ZERO, 5.0 * pulse, GLOW)
	draw_circle(Vector2.ZERO, 3.0, CORE)
