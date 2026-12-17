class_name BloodDrop
extends Hitbox
## A spot of the blood trail an elite or ultra shade_blood leaves along its
## path: it hangs where it was left for `life` s, half a heart to the cat.

const RED := Color(0.62, 0.05, 0.08)
const DARK := Color(0.35, 0.02, 0.05)

var life := 1.2
var _age := 0.0


func _init() -> void:
	collision_layer = 0
	collision_mask = 16  # the cat's hurtbox
	heart_damage = 0.5
	knockback_force = 60.0
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(8.0, 8.0)
	shape.shape = box
	add_child(shape)
	z_index = 1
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
	var fade := clampf((life - _age) / 0.3, 0.0, 1.0)
	var size := snappedf(6.0 * (0.6 + 0.4 * fade), 2.0)
	var c := RED
	c.a = 0.85 * fade
	draw_rect(Rect2(-size / 2.0, -size / 2.0, size, size), c)
	var d := DARK
	d.a = fade
	draw_rect(Rect2(-1, size / 2.0 - 2.0, 2, 2), d)
