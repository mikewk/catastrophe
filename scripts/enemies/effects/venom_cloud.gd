class_name VenomCloud
extends Hitbox
## A cloud of venom gas sprayed by a beetle_venom. It puffs out toward the
## cat, slowing to a stop, and lingers for `life` seconds. The cat touching
## it is poisoned, as by a spider_venom's bite: half a heart, then a heart
## more over 3 s (once per cloud).

const PUFF := Color(0.55, 0.85, 0.3, 0.55)
const DARK := Color(0.25, 0.5, 0.15, 0.45)

var velocity := Vector2.ZERO
var life := 2.0
var radius := 18.0
var poison_ticks := 2
var poison_every := 1.5
var poison_amount := 0.5
var _age := 0.0
var _puffs: Array[Vector3] = []  # x, y offset and size, at random


func _init() -> void:
	collision_layer = 0
	collision_mask = 16  # the cat's hurtbox
	heart_damage = 0.5
	knockback_force = 60.0
	# It keeps trying while the cat's in it (an invulnerable cat isn't
	# touched), but poisons it only once.
	continuous = true
	hit_landed.connect(_on_landed)
	z_index = 1


func _ready() -> void:
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius * 0.8
	shape.shape = circle
	add_child(shape)
	for i in 9:
		var a := randf() * TAU
		var r := randf() * radius * 0.7
		_puffs.append(Vector3(cos(a) * r, sin(a) * r, randf_range(0.35, 0.6) * radius))


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_age += delta
	velocity = velocity.move_toward(Vector2.ZERO, 90.0 * delta)
	global_position += velocity * delta
	if _age >= life:
		active = false
		var tween := create_tween()
		tween.tween_property(self, ^"modulate:a", 0.0, 0.3)
		tween.tween_callback(queue_free)
		set_physics_process(false)
	queue_redraw()


func _on_landed(target: Node) -> void:
	deactivate()
	var victim := target as Player
	if victim == null and target:
		victim = target.get_parent() as Player
	if victim:
		victim.poison(poison_ticks, poison_every, poison_amount)


func _draw() -> void:
	# Swelling puffs, chunky like the art (2 px steps).
	var grow := clampf(_age / 0.25, 0.3, 1.0)
	for i in _puffs.size():
		var p := _puffs[i]
		var wobble := sin(_age * 3.0 + i) * 1.5
		var size := snappedf(p.z * grow + wobble, 2.0)
		var at := Vector2(snappedf(p.x, 2.0), snappedf(p.y, 2.0))
		draw_rect(Rect2(at - Vector2(size, size) / 2.0, Vector2(size, size)), DARK if i % 3 == 0 else PUFF)
