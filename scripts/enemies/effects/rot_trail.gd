class_name RotTrail
extends Hitbox
## A smear of rot left behind by a crawling ooze_rot, on whatever surface it
## was on. It stings the cat that touches it (half a heart by default, with
## the usual invulnerability after) and fades away after `life` seconds.

const SHADOW := Color(0.26, 0.24, 0.06, 0.95)
const COLOR := Color(0.46, 0.44, 0.14, 0.95)
const SHINE := Color(0.68, 0.66, 0.26, 1.0)
## The last fraction of its life it spends fading out.
const FADE := 0.25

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
	box.size = Vector2(8.0, 5.0)
	shape.shape = box
	shape.position = Vector2(0.0, -2.5)
	add_child(shape)


## Gone in a moment (its ooze died): stops stinging and fades out quickly.
func vanish() -> void:
	deactivate()
	set_physics_process(false)  # its own fade stops; this one takes over
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.25)
	tween.tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_age += delta
	# Solid until near the end, then a quick ease out.
	var t := clampf((_age - life * (1.0 - FADE)) / (life * FADE), 0.0, 1.0)
	modulate.a = 1.0 - t * t
	if _age >= life:
		queue_free()


func _draw() -> void:
	# Three pixels tall on its surface (local down is into the surface): a
	# dark underside, the body, and a glossy top with lumps, so it reads as
	# goo with some depth rather than a painted line.
	draw_rect(Rect2(-4.0, -1.0, 8.0, 1.0), SHADOW)
	draw_rect(Rect2(-4.0, -2.0, 8.0, 1.0), COLOR)
	draw_rect(Rect2(-3.0, -3.0, 5.0, 1.0), COLOR)
	draw_rect(Rect2(-2.0, -3.0, 1.0, 1.0), SHINE)
	draw_rect(Rect2(1.0, -2.0, 2.0, 1.0), SHINE)
