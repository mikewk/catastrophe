class_name BrinePuddle
extends Area2D
## A slick puddle where a glob of brine landed: the cat moves slowly while
## it's in it (like a cobweb: Player.web_slow), and it dries up after `life`
## seconds.

const COLOR := Color(0.2, 0.55, 0.62, 0.75)
const SHINE := Color(0.7, 0.92, 0.95, 0.9)

@export var life := 3.0
@export var width := 28.0
var _age := 0.0
var _caught: Player


func _ready() -> void:
	collision_layer = 0
	collision_mask = 4  # the cat's body
	monitorable = false
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(width, 8.0)
	shape.shape = box
	shape.position = Vector2(0.0, -4.0)
	add_child(shape)
	body_entered.connect(func(body: Node2D) -> void:
		if body is Player:
			_caught = body
			_caught.enter_web(self))
	body_exited.connect(func(body: Node2D) -> void:
		if body == _caught:
			_let_go())


func _exit_tree() -> void:
	_let_go()


func _let_go() -> void:
	if _caught and is_instance_valid(_caught):
		_caught.exit_web(self)
	_caught = null


func _physics_process(delta: float) -> void:
	_age += delta
	modulate.a = clampf(1.0 - (_age - life * 0.7) / (life * 0.3), 0.0, 1.0)
	if _age >= life:
		_let_go()
		queue_free()


func _draw() -> void:
	var h := width / 2.0
	draw_rect(Rect2(-h, -2.0, width, 2.0), COLOR)
	draw_rect(Rect2(-h + 3.0, -3.0, width - 6.0, 1.0), COLOR)
	draw_rect(Rect2(-h + 5.0, -3.0, 4.0, 1.0), SHINE)
	draw_rect(Rect2(h - 8.0, -2.0, 2.0, 1.0), SHINE)
