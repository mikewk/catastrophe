extends Area2D
## A quest object struck through the normal attack collision layer, never Up.

@export var object_id := ""
@export var width := 22.0

const GLAZES := {"blue_vase": "54adf1", "rose_vase": "ec6382", "jade_vase": "5adaab"}
var broken := false
var age := 0.0


func _ready() -> void:
	z_index = 3
	broken = Quests.is_objective_done("outside", object_id)
	if broken:
		age = 1.0
		return
	var target := Hurtbox.new()
	target.collision_layer = 32
	target.collision_mask = 0
	target.monitoring = false
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(width, 32)
	shape.shape = rect
	shape.position.y = -16
	target.add_child(shape)
	add_child(target)
	target.hit_received.connect(_strike)


func _strike(hit: Hitbox) -> void:
	if broken or not hit.get_parent() is Player or not String(hit.move).begins_with("scratch"):
		return
	if Quests.state("outside") != Quests.ACTIVE or Quests.step_index("outside") != 1:
		return
	broken = true
	age = 0
	Quests.use_object(object_id)
	queue_redraw()


func _process(delta: float) -> void:
	if not broken or age < 0.6:
		age += delta
		queue_redraw()


func _draw() -> void:
	var glaze := Color(GLAZES[object_id])
	var gold := Color("ffdb79")
	var ink := Color("332341")
	if broken:
		var t := minf(1, age / 0.55)
		for i in 9:
			var x := roundf((i - 4) * (2 + 4 * t))
			var y := roundf(-14 * (1 - t) - (42 + i % 3 * 20) * t * (1 - t))
			draw_rect(Rect2(x, y - 4, 6, 4), ink)
			draw_rect(Rect2(x + 1, y - 4, 4, 3), gold if i % 3 == 0 else glaze)
		return
	var widths := [8, 10, 12, 12, 12, 10, 6, 6, 9]
	for i in widths.size():
		var w: int = widths[i]
		var y := -4 * (i + 1)
		draw_rect(Rect2(-w, y, w * 2, 4), ink)
		draw_rect(Rect2(2 - w, y, w * 2 - 4, 4), gold if i in [0, 5, 8] else glaze)
		draw_rect(Rect2(w - 5, y, 3, 4), Color(ink, 0.35))
	draw_rect(Rect2(-8, -20, 3, 9), Color.WHITE)
	draw_colored_polygon(PackedVector2Array([Vector2(0,-19),Vector2(4,-14),Vector2(0,-9),Vector2(-4,-14)]), gold)
	if Quests.step_index("outside") == 1:
		var h := -47 + roundf(sin(age * 4) * 2)
		draw_rect(Rect2(-6, h, 12, 2), gold)
		draw_rect(Rect2(-1, h - 5, 2, 12), gold)
