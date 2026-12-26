class_name QuestDoor
extends StaticBody2D
## A locked door across a passage. A quest's reward opens it (type "open"),
## for good. A cat that comes up to it locked is told so (data/quests.json,
## "doors").
##
## One with a `latch` ("left", "right", "above" or "below") is bolted on that
## side instead: a scratch (or any attack) from there opens it, for good, and
## from the other side it's only shut. That's how a long way round becomes a
## short way back.
##
## Placed by a room's decor file: `door <id> x y w h` (the block of cells it
## fills, one wide). Its origin is that block's top left.

const DOOR := preload("res://assets/npcs/door.png")
const OPEN_TIME := 0.5
const BOLT := Color("c9a24a")
const BOLT_DARK := Color("5a4524")
const BOLTED := "There's a bolt on this side. One good scratch would do it."
## Which way each side is.
const SIDES := {"left": Vector2.LEFT, "right": Vector2.RIGHT, "above": Vector2.UP, "below": Vector2.DOWN}

@export var door_id := ""
@export var size_cells := Vector2i(1, 4)

var is_open := false
var _sprite: Sprite2D
var _shape: CollisionShape2D
var _near := 0
var _bolt: Node2D
var _hurtbox: Hurtbox


func _ready() -> void:
	collision_layer = 1  # solid like the world
	collision_mask = 0
	var size := Vector2(size_cells) * 16.0
	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	_shape.shape = rect
	_shape.position = size / 2.0
	add_child(_shape)
	_sprite = Sprite2D.new()
	_sprite.texture = DOOR
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = size / DOOR.get_size()
	add_child(_sprite)
	var sense := Area2D.new()
	sense.collision_layer = 0
	sense.collision_mask = 4  # the cat
	sense.monitorable = false
	var around := CollisionShape2D.new()
	var reach := RectangleShape2D.new()
	reach.size = size + (Vector2(0.0, 36.0) if _latch() in ["above", "below"] else Vector2(36.0, 0.0))
	around.shape = reach
	around.position = size / 2.0
	sense.add_child(around)
	add_child(sense)
	sense.body_entered.connect(func(_b: Node2D) -> void: _come_near(1))
	sense.body_exited.connect(func(_b: Node2D) -> void: _come_near(-1))
	if _latch() != "":
		_add_latch(size)
	GameState.world_flag_set.connect(func(_key: String) -> void: _look())
	_look(true)


func _look(at_once := false) -> void:
	if is_open or not GameState.has_world_flag(Quests.DOOR_FLAG + door_id):
		return
	is_open = true
	if _bolt != null:
		_bolt.queue_free()
		_hurtbox.queue_free()
		_bolt = null
		_hurtbox = null
	_shape.set_deferred(&"disabled", true)
	# It swings back against the wall: a sliver, in shadow.
	if at_once:
		_sprite.scale.x *= 0.3
		_sprite.modulate = Color(0.6, 0.55, 0.6)
		return
	var tween := create_tween().set_parallel()
	tween.tween_property(_sprite, ^"scale:x", _sprite.scale.x * 0.3, OPEN_TIME).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_sprite, ^"modulate", Color(0.6, 0.55, 0.6), OPEN_TIME)


func _come_near(by: int) -> void:
	_near += by
	if by > 0 and not is_open:
		var info := QuestData.door(door_id)
		if _latch() != "" and _cat_on_latch_side():
			Caption.say(self, info.get("bolt", BOLTED))
		else:
			Caption.say(self, info.get("locked", "Locked."))


## The side its bolt's on, or "" for a door only a quest opens.
func _latch() -> String:
	return QuestData.door(door_id).get("latch", "")


## Whether `at` is on the side the bolt's on.
func is_latch_side(at: Vector2) -> bool:
	var middle := global_position + Vector2(size_cells) * 8.0
	return SIDES.has(_latch()) and (at - middle).dot(SIDES[_latch()]) > 0.0


## The bolt, drawn on its own side, and something for a scratch to land on.
func _add_latch(size: Vector2) -> void:
	var out: Vector2 = SIDES[_latch()]
	_bolt = Node2D.new()
	_bolt.position = size / 2.0 + out * (size / 2.0 + Vector2(1.0, 1.0))
	var across := Vector2(4.0, 10.0) if out.x != 0.0 else Vector2(10.0, 4.0)
	_bolt.draw.connect(func() -> void:
			_bolt.draw_rect(Rect2(-across / 2.0 - Vector2.ONE, across + Vector2.ONE * 2.0), BOLT_DARK)
			_bolt.draw_rect(Rect2(-across / 2.0, across), BOLT))
	_bolt.z_index = 1
	add_child(_bolt)
	_hurtbox = Hurtbox.new()
	_hurtbox.collision_layer = 32
	_hurtbox.collision_mask = 0
	_hurtbox.monitoring = false
	_hurtbox.invulnerable = true
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size + Vector2(6.0, 6.0)
	shape.shape = rect
	shape.position = size / 2.0
	_hurtbox.add_child(shape)
	add_child(_hurtbox)
	_hurtbox.hit_received.connect(func(_hitbox: Hitbox) -> void:
			if not is_open:
				GameState.set_world_flag(Quests.DOOR_FLAG + door_id))


## From the wrong side a scratch goes by it: nothing to hit, or bounce off.
func _physics_process(_delta: float) -> void:
	if _hurtbox != null:
		_hurtbox.invulnerable = not _cat_on_latch_side()


func _cat_on_latch_side() -> bool:
	var cat := get_tree().get_first_node_in_group(&"player") as Node2D
	return cat != null and is_latch_side(cat.global_position + Vector2(0.0, -Player.BODY_HEIGHT / 2.0))
