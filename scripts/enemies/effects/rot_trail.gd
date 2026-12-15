class_name RotTrail
extends Hitbox
## A smear of rot left behind by a crawling ooze_rot, on whatever surface it
## was on. It stings the cat that touches it (half a heart by default, with
## the usual invulnerability after) and fades away after `life` seconds.

const COLOR := Color(0.42, 0.4, 0.12, 0.85)
const SPOTS := Color(0.62, 0.6, 0.2, 0.9)

@export var life := 3.0
var _age := 0.0


func _init() -> void:
	collision_layer = 0
	collision_mask = 16  # the cat's hurtbox
	continuous = true
	heart_damage = 0.5
	knockback_force = 60.0
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(8.0, 4.0)
	shape.shape = box
	shape.position = Vector2(0.0, -2.0)
	add_child(shape)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_age += delta
	modulate.a = clampf(1.0 - (_age - life * 0.6) / (life * 0.4), 0.0, 1.0)
	if _age >= life:
		queue_free()


func _draw() -> void:
	# Drawn on its surface's "floor" (local down is into the surface).
	draw_rect(Rect2(-4.0, -2.0, 8.0, 2.0), COLOR)
	draw_rect(Rect2(-3.0, -3.0, 2.0, 1.0), SPOTS)
	draw_rect(Rect2(1.0, -3.0, 1.0, 1.0), SPOTS)
