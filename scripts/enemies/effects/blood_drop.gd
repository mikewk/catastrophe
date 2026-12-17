class_name BloodDrop
extends Hitbox
## A puddle of the blood an elite or ultra shade_blood leaves on the ground
## under its path: the same dark red, with a shimmering top to show it's
## dangerous. It lies where it fell for `life` s, half a heart to the cat
## that steps in it. Its position is the ground's surface, in the middle.

const RED := Color(0.48, 0.03, 0.06)
const DEEP := Color(0.3, 0.01, 0.04)
const SURFACE := Color(0.68, 0.08, 0.12)
const SHINE := Color(1.0, 0.55, 0.52)
const WIDTH := 12.0
const HEIGHT := 3.0

var life := 1.2
var _age := 0.0
var _seed := 0.0


func _init() -> void:
	collision_layer = 0
	collision_mask = 16  # the cat's hurtbox
	heart_damage = 0.5
	knockback_force = 60.0
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(WIDTH, 6.0)
	shape.shape = box
	shape.position = Vector2(0.0, -3.0)
	add_child(shape)
	z_index = 1
	_seed = randf() * TAU
	hit_landed.connect(func(_t: Node) -> void: deactivate())


func _ready() -> void:
	activate()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_age += delta
	if _age >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	# Spreads out as it lands, and shrinks away at the end.
	var grow := clampf(_age / 0.12, 0.4, 1.0) * clampf((life - _age) / 0.3, 0.0, 1.0)
	var w := snappedf(WIDTH * grow, 2.0)
	if w <= 0.0:
		return
	var left := -w / 2.0
	# The puddle: dark red, deeper at its rim.
	draw_rect(Rect2(left, -HEIGHT, w, HEIGHT), RED)
	draw_rect(Rect2(left, -1.0, w, 1.0), DEEP)
	draw_rect(Rect2(left - 1.0, -2.0, 1.0, 2.0), DEEP)
	draw_rect(Rect2(left + w, -2.0, 1.0, 2.0), DEEP)
	# Its top shimmers: a wet sheen, with bright glints running along it.
	draw_rect(Rect2(left, -HEIGHT, w, 1.0), SURFACE)
	var t := _age * 7.0 + _seed
	for x in range(int(left), int(left + w)):
		var glint := sin(t + x * 0.9) * 0.5 + sin(t * 1.7 - x * 0.45) * 0.5
		if glint > 0.15:
			var shine := SHINE
			shine.a = clampf((glint - 0.15) / 0.6, 0.0, 1.0)
			draw_rect(Rect2(x, -HEIGHT, 1.0, 1.0), shine)
			if glint > 0.7:
				draw_rect(Rect2(x, -HEIGHT - 1.0, 1.0, 1.0), shine)  # a sparkle above
