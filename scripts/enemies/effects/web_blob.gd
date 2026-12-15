class_name WebBlob
extends Area2D
## A blob of web spat by a spider_venom, flying in an arc. Wherever it
## lands, on a floor, wall or ceiling, or on the cat itself, it leaves a
## cobweb (the Basement's cobweb) that slows the cat until it's scratched
## down.

const COBWEB := preload("res://scenes/world/cobweb.tscn")
const COLOR := Color(0.9, 0.9, 0.86)
const SHADE := Color(0.68, 0.7, 0.66)
const TILE := 16.0

@export var fall_gravity := 600.0
var velocity := Vector2.ZERO
var _age := 0.0
var _done := false


func _init() -> void:
	collision_layer = 0
	collision_mask = 4  # the cat's body
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 4.0
	shape.shape = circle
	add_child(shape)
	body_entered.connect(func(body: Node2D) -> void:
		if body is Player:
			_land(body.global_position + Vector2(0.0, -8.0)))
	z_index = 1


func _physics_process(delta: float) -> void:
	if _done:
		return
	_age += delta
	velocity.y += fall_gravity * delta
	var step := velocity * delta
	var mask := 1 | (64 if velocity.y > 0.0 else 0)
	var query := PhysicsRayQueryParameters2D.create(global_position, global_position + step, mask)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		# In the cell just off the surface it hit.
		_land(hit.position + hit.normal * TILE / 2.0)
		return
	global_position += step
	if _age > 4.0:
		queue_free()
	queue_redraw()


func _land(at: Vector2) -> void:
	if _done:
		return
	_done = true
	var web := COBWEB.instantiate()
	web.position = Vector2(floorf(at.x / TILE) * TILE + TILE / 2.0, floorf(at.y / TILE) * TILE + TILE / 2.0)
	web.add_to_group(&"spider_webs")
	get_parent().add_child.call_deferred(web)
	queue_free()


func _draw() -> void:
	draw_rect(Rect2(-3, -2, 6, 4), SHADE)
	draw_rect(Rect2(-2, -3, 4, 6), SHADE)
	draw_rect(Rect2(-2, -2, 3, 3), COLOR)
