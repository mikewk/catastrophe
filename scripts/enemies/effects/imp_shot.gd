class_name ImpShot
extends Hitbox
## A small shot an imp throws at the cat: an ultra imp_ember's fireball, or
## an imp_void's void spark. It flies straight, stopped by walls (not
## one-way platforms), half a heart on the cat. A `harmless` one (a decoy's
## spark) looks the same but only pops on the cat. A scratch pops either.

const FIRE := [Color(1.0, 0.9, 0.45), Color(1.0, 0.5, 0.12), Color(0.6, 0.15, 0.05)]
const VOID := [Color(0.92, 0.8, 1.0), Color(0.6, 0.32, 0.95), Color(0.22, 0.08, 0.38)]
const RADIUS := 3.0

var velocity := Vector2.ZERO
var fire := false
var harmless := false
var life := 3.0
var _age := 0.0
var _done := false


func _init() -> void:
	collision_layer = 0
	collision_mask = 16  # the cat's hurtbox
	heart_damage = 0.5
	knockback_force = 120.0
	z_index = 2


func _ready() -> void:
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	if harmless:
		active = false
	hit_landed.connect(func(_t: Node) -> void: pop())
	# Its own hurtbox, so the cat's scratches pop it.
	var hurtbox := Hurtbox.new()
	hurtbox.collision_layer = 32
	hurtbox.collision_mask = 0
	hurtbox.monitoring = false
	var hurt_shape := CollisionShape2D.new()
	var hurt_circle := CircleShape2D.new()
	hurt_circle.radius = RADIUS + 2.0
	hurt_shape.shape = hurt_circle
	hurtbox.add_child(hurt_shape)
	add_child(hurtbox)
	hurtbox.hit_received.connect(func(_h: Hitbox) -> void: pop())


func _physics_process(delta: float) -> void:
	if _done:
		return
	super._physics_process(delta)
	if harmless:
		for area in get_overlapping_areas():
			if area is Hurtbox and area.get_parent() is Player:
				pop()
				return
	_age += delta
	if _age >= life:
		pop()
		return
	var step := velocity * delta
	var hit := get_world_2d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters2D.create(global_position, global_position + step, 1))
	if not hit.is_empty():
		global_position = hit.position
		pop()
		return
	global_position += step
	queue_redraw()


func pop() -> void:
	if _done:
		return
	_done = true
	deactivate()
	set_deferred(&"monitoring", false)
	var tween := create_tween().set_parallel()
	tween.tween_property(self, ^"scale", Vector2(2.2, 2.2), 0.12)
	tween.tween_property(self, ^"modulate:a", 0.0, 0.12)
	tween.chain().tween_callback(queue_free)


func _draw() -> void:
	var colors: Array = FIRE if fire else VOID
	var flick := 0.5 if int(_age * 20.0) % 2 == 0 else 0.0
	draw_circle(Vector2.ZERO, RADIUS + 1.0 + flick, colors[2])
	draw_circle(Vector2.ZERO, RADIUS, colors[1])
	draw_circle(Vector2.ZERO, RADIUS - 1.5, colors[0])
	var back := -velocity.normalized() * (RADIUS + 2.0)
	draw_line(back * 0.6, back * 1.4, colors[1], 2.0)
