class_name AreaBlast
extends Node2D
## A round blast (ghost_void's ring of flame, wisp_ember's explosion): while
## it winds up, a rippling disc shows the whole area it'll cover
## (shaders/ghost_ripple.gdshader); then a ring of flame races out to the
## edge (shaders/ghost_flame_ring.gdshader). The ring is the attack: the
## hitbox grows with it, so anything it sweeps over is hit, once. Purple by
## default; set the colours before adding it to the tree.

const RIPPLE := preload("res://shaders/ghost_ripple.gdshader")
const RING := preload("res://shaders/ghost_flame_ring.gdshader")
## The shaders' edge sits this far into their square, leaving room for flames.
const EDGE := 0.9

var radius := 64.0
var damage := 1
## Hearts it costs the cat (0: `damage`, as usual).
var heart_damage := 0.0
## Whether it hurts enemies too (they take `damage`), not just the cat.
var hits_enemies := false
## The telegraph's colours, then the ring's (hot front, flame, smoke).
var tint := Color(0.58, 0.32, 0.9)
var rim := Color(0.78, 0.55, 1.0)
var hot := Color(0.95, 0.8, 1.0)
var flame := Color(0.66, 0.3, 0.95)
var smoke := Color(0.25, 0.06, 0.4)
## How long the ring takes to reach the edge, then to die away.
var spread_time := 0.22
var fade_time := 0.18

var _ripple: ShaderMaterial
var _ring: ShaderMaterial
var _ripple_rect: ColorRect
var _ring_rect: ColorRect
var _hitbox: Hitbox
var _shape: CircleShape2D


func _ready() -> void:
	z_index = 1
	var half := radius / EDGE
	_ripple_rect = _rect(half, RIPPLE)
	_ripple = _ripple_rect.material
	_ripple.set_shader_parameter(&"grow", 0.0)
	_ripple.set_shader_parameter(&"tint", tint)
	_ripple.set_shader_parameter(&"rim_tint", rim)
	_ring_rect = _rect(half, RING)
	_ring = _ring_rect.material
	_ring.set_shader_parameter(&"hot", hot)
	_ring.set_shader_parameter(&"flame", flame)
	_ring.set_shader_parameter(&"smoke", smoke)
	_ring_rect.visible = false
	_hitbox = Hitbox.new()
	_hitbox.name = "Blast"
	_hitbox.collision_layer = 0
	_hitbox.collision_mask = 16 | (32 if hits_enemies else 0)  # the cat's hurtbox (and enemies')
	_hitbox.damage = damage
	_hitbox.heart_damage = heart_damage
	_hitbox.knockback_force = 220.0
	_hitbox.active = false
	var shape := CollisionShape2D.new()
	_shape = CircleShape2D.new()
	_shape.radius = 1.0
	shape.shape = _shape
	_hitbox.add_child(shape)
	add_child(_hitbox)


## The wind-up, 0 to 1; `grow` is how far the disc has spread out to the
## blast's edge, 0 to 1.
func telegraph(progress: float, grow := 1.0) -> void:
	_ripple.set_shader_parameter(&"progress", clampf(progress, 0.0, 1.0))
	_ripple.set_shader_parameter(&"grow", clampf(grow, 0.0, 1.0))


## Sets the ring off; frees itself once it's died away.
func blast() -> void:
	_ripple_rect.visible = false
	_ring_rect.visible = true
	_hitbox.activate()
	var tween := create_tween()
	tween.tween_method(_spread, 0.05, 1.0, spread_time)
	tween.tween_callback(_hitbox.deactivate)
	tween.tween_method(func(f: float) -> void: _ring.set_shader_parameter(&"fade", f), 1.0, 0.0, fade_time)
	tween.tween_callback(queue_free)


func _spread(t: float) -> void:
	_ring.set_shader_parameter(&"radius", t)
	_shape.radius = maxf(radius * t, 1.0)


func _rect(half: float, shader: Shader) -> ColorRect:
	var rect := ColorRect.new()
	rect.size = Vector2(half, half) * 2.0
	rect.position = -rect.size / 2.0
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"edge", EDGE)
	material.set_shader_parameter(&"pixels", roundf(half))  # 2 px cells, as the art
	rect.material = material
	add_child(rect)
	return rect
