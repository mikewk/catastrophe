class_name Cobweb
extends Area2D
## A sticky web filling one cell. While touching it, the cat moves slowly
## (see Player.web_slow). Any scratch or special tears it down; it's back when
## the room is entered again.
##
## Zones give it art through `texture` (the Basement's cobwebs); without one
## it draws a plain web.

## The web's art, drawn at `texture_scale` and centred. Optional.
@export var texture: Texture2D
@export var texture_scale := 2.0

const COLOR := Color(0.85, 0.84, 0.8, 0.7)
const TEAR_TIME := 0.2

var _caught: Player = null
var _torn := false

@onready var _hurtbox: Hurtbox = $Hurtbox


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_hurtbox.hit_received.connect(_on_hit_received)


func _exit_tree() -> void:
	_let_go()


func _on_body_entered(body: Node2D) -> void:
	if body is Player and not _torn:
		_caught = body as Player
		_caught.enter_web(self)


func _on_body_exited(body: Node2D) -> void:
	if body == _caught:
		_let_go()


func _on_hit_received(_hitbox: Hitbox) -> void:
	tear()


## Rips the web down: it stops slowing the cat at once and fades away.
func tear() -> void:
	if _torn:
		return
	_torn = true
	_let_go()
	set_deferred("monitoring", false)
	_hurtbox.set_deferred("monitorable", false)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.3, 0.4), TEAR_TIME)
	tween.parallel().tween_property(self, "modulate:a", 0.0, TEAR_TIME)
	tween.tween_callback(queue_free)


func _let_go() -> void:
	if is_instance_valid(_caught):
		_caught.exit_web(self)
	_caught = null


func _draw() -> void:
	if texture:
		var size := texture.get_size() * texture_scale
		draw_texture_rect(texture, Rect2(-size / 2.0, size), false)
		return
	for i in 4:
		var a := i * PI / 4.0
		var d := Vector2(cos(a), sin(a)) * 7.0
		draw_line(-d, d, COLOR, 1.0)
	draw_arc(Vector2.ZERO, 3.0, 0.0, TAU, 12, COLOR, 1.0)
	draw_arc(Vector2.ZERO, 6.0, 0.0, TAU, 16, COLOR, 1.0)
