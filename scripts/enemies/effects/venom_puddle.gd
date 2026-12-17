class_name VenomPuddle
extends Area2D
## A splash of venom an elite or ultra eye_venom's spray leaves on a wall or
## floor, lasting `life` s: a cat touching it that isn't already poisoned is
## poisoned (as by the spray). `normal` is the surface's (it lies flat along
## it).

const GREEN := Color(0.3, 0.75, 0.2, 0.85)
const DARK := Color(0.12, 0.42, 0.1, 0.9)
const SHINE := Color(0.7, 1.0, 0.5)

var life := 3.0
var normal := Vector2.UP
var poison_ticks := 3
var poison_every := 0.5
var poison_amount := 0.5
var _age := 0.0
var _seed := 0.0


func _init() -> void:
	collision_layer = 0
	collision_mask = 16  # the cat's hurtbox
	monitorable = false
	z_index = 1
	_seed = randf() * TAU


func _ready() -> void:
	rotation = normal.angle() + PI / 2.0  # its "up" along the normal
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(12.0, 5.0)
	shape.shape = box
	shape.position = Vector2(0.0, -2.0)
	add_child(shape)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= life:
		queue_free()
		return
	for area in get_overlapping_areas():
		if area is Hurtbox and area.get_parent() is Player:
			var cat := area.get_parent() as Player
			if not cat.is_poisoned():
				cat.poison(poison_ticks, poison_every, poison_amount)
	queue_redraw()


func _draw() -> void:
	var fade := clampf((life - _age) / 0.3, 0.0, 1.0) * clampf(_age / 0.1, 0.3, 1.0)
	var c := GREEN
	c.a *= fade
	var d := DARK
	d.a *= fade
	draw_rect(Rect2(-6, -2, 12, 2), c)
	draw_rect(Rect2(-5, -3, 10, 1), c)
	draw_rect(Rect2(-6, 0, 12, 1), d)
	var glint := int(floorf(sin(_age * 5.0 + _seed) * 4.0))
	var s := SHINE
	s.a *= fade
	draw_rect(Rect2(glint, -3, 2, 1), s)
