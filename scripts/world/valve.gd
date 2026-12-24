class_name Valve
extends Node2D
## A valve wheel the cat turns with a scratch (or any attack). A gate valve
## (red) winds a SluiceGate open for good. A drain valve (blue) drains a
## Water block, and turning it again fills it back up. Valves are remembered
## in GameState, so a gate is still open and water still drained (or full)
## when the room is entered again.
##
## The node's origin is the bottom-centre of its cell; the room baker points
## `target` at the gate or water nearest to it (map characters V and D, see
## tools/bake_room.gd).

enum Kind { GATE, DRAIN }

@export var kind := Kind.GATE
## The SluiceGate (gate valve) or Water (drain valve) this valve works.
@export var target: NodePath
@export var texture: Texture2D
@export var art_scale := 2.0

## The wheel spins this many times while turning.
const TURNS := 2.0
const TURN_TIME := 0.6
const STUB := Color("4a4f52")

var _turned := false  # Gate valves: opened. Drain valves: water drained.
var _busy := false
var _wheel_angle := 0.0

@onready var _hurtbox: Hurtbox = $Hurtbox


func _ready() -> void:
	_hurtbox.hit_received.connect(_on_hit_received)
	if GameState.has_world_flag(_flag_key()):
		_turned = true
		_wheel_angle = TAU * TURNS
		_work.call_deferred(true)
	GameState.world_flag_set.connect(_on_flag_set)


func is_turned() -> bool:
	return _turned


## Remembered per room and valve.
func _flag_key() -> String:
	var room := owner.scene_file_path if owner else ""
	return "%s:%s" % [room, name]


func _on_hit_received(_hitbox: Hitbox) -> void:
	if _busy or (_turned and kind == Kind.GATE):
		return
	_turn(not _turned)


## Turned by a quest (a "world" reward) while the cat's here.
func _on_flag_set(key: String) -> void:
	if key == _flag_key() and not _turned and not _busy:
		_turn(true)


func _turn(on: bool) -> void:
	_turned = on
	_busy = true
	GameState.set_world_flag(_flag_key(), _turned)
	# Spins one way to drain or open, the other way to fill.
	var to := TAU * TURNS if _turned else 0.0
	var tween := create_tween()
	tween.tween_method(_set_wheel_angle, _wheel_angle, to, TURN_TIME).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(_work.bind(false))
	tween.tween_callback(func() -> void: _busy = false)


func _work(instant: bool) -> void:
	var node := get_node_or_null(target)
	if node == null:
		push_warning("%s has no target" % name)
		return
	if kind == Kind.GATE and node.has_method("open"):
		node.open(instant)
	elif kind == Kind.DRAIN and node.has_method("drain"):
		if _turned:
			node.drain(instant)
		else:
			node.fill(instant)


func _set_wheel_angle(angle: float) -> void:
	_wheel_angle = angle
	queue_redraw()


func _draw() -> void:
	# The wheel's centre is 12 px up (its stub stands on the floor).
	var centre := Vector2(0.0, -12.0)
	draw_rect(Rect2(-3.0, -12.0, 6.0, 12.0), STUB)  # pipe stub up from the floor
	draw_rect(Rect2(-3.0, -12.0, 2.0, 12.0), STUB.lightened(0.25))
	if texture:
		var size := texture.get_size() * art_scale
		draw_set_transform(centre, _wheel_angle, Vector2.ONE)
		draw_texture_rect(texture, Rect2(-size / 2.0, size), false)
		draw_set_transform(Vector2.ZERO)
		return
	var color := Color("963c2c") if kind == Kind.GATE else Color("3c608c")
	draw_arc(centre, 10.0, 0.0, TAU, 20, color, 2.0)
	for i in 4:
		var d := Vector2.from_angle(_wheel_angle + i * PI / 2.0) * 10.0
		draw_line(centre, centre + d, color, 2.0)
