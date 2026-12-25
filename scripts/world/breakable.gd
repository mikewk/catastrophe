class_name Breakable
extends Node2D
## Something the cat can break (data/quests.json, "breakables"): a vase on a
## mantelpiece, scratched off it, that falls and smashes; an urn too heavy to
## scratch over, that has to be pounced on; tea chests blocking a shaft, that
## a pounce goes straight through ("solid"). Once broken it stays broken, and
## quests can ask for it (an objective of type "break").
##
## One can wait for its moment (`when`, a condition as for quests): till then
## nothing breaks it, and it says why not (`early`).
##
## Placed by a room's decor file: `breakable <id> x y [dx dy]`. Its origin is
## its picture's bottom middle.

signal smashed(art: String)

const ART := "res://assets/breakables/%s.png"
const GRAVITY := 900.0
const WOBBLE := 0.45
const TOPPLE := 0.28  # s leaning before it goes over
const FURTHEST := 900.0
const STAND := 26.0  # px under something heavy: its plinth

@export var breakable_id := ""

var is_broken := false
## Knocked off, and on its way down.
var falling := false
var _info := {}
var _sprite: Sprite2D
var _size := Vector2.ZERO
var _wobble := 0.0
var _way := 1.0
var _lean := 0.0
var _speed := Vector2.ZERO
var _floor := 0.0


func _ready() -> void:
	_info = QuestData.breakable(breakable_id)
	if _info.is_empty() or GameState.has_world_flag(_flag()):
		is_broken = true
		hide()
		queue_free()
		return
	_sprite = Sprite2D.new()
	_sprite.texture = load(ART % _info.art)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(2, 2)
	_sprite.offset = Vector2(0.0, -_sprite.texture.get_height() / 2.0)
	add_child(_sprite)
	_size = _sprite.texture.get_size() * 2.0
	if is_solid():
		add_to_group(&"pounce_breaks")
		add_to_group(&"unsafe_ground")  # it may be gone when the cat's sent back
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.add_child(_box(_size))
		add_child(body)
	var hurt := BreakHurtbox.new()
	hurt.thing = self
	hurt.add_child(_box(_size - Vector2(2, 2)))
	add_child(hurt)
	if _info.has("with") and not is_solid():
		# Scratching at what it stands on, from the floor, rocks it too.
		var stand := BreakHurtbox.new()
		stand.thing = self
		stand.stand = true
		var shape := _box(Vector2(_size.x * 0.6, STAND))
		shape.position.y = STAND / 2.0
		stand.add_child(shape)
		add_child(stand)
	GameState.world_flag_set.connect(func(key: String) -> void:
			if key == _flag():
				smash())


func _box(size: Vector2) -> CollisionShape2D:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	shape.position = Vector2(0.0, -_size.y / 2.0)
	return shape


func _flag() -> String:
	return Quests.BREAK_FLAG + breakable_id


func is_solid() -> bool:
	return _info.get("solid", false)


## Whether it can be broken yet, by anything.
func is_time() -> bool:
	return Quests.fits(_info.get("when", {}))


## Where it is, on the screen's own grid.
func area() -> Rect2:
	return Rect2(global_position - Vector2(_size.x / 2.0, _size.y), _size)


## What it stands on has been hit: it only rocks.
func jolt() -> void:
	if not is_broken and not falling:
		_rock(_info.get("sturdy", "It hardly moved.") if is_time() else _info.get("early", "Not yet."))


## Hit by the cat. True if it's landed (the cat bounces off, as off anything).
func struck(hitbox: Hitbox) -> bool:
	if is_broken or falling:
		return false
	var from: float = (hitbox.get_parent() as Node2D).global_position.x
	_way = 1.0 if from <= global_position.x else -1.0
	if not is_time():
		_rock(_info.get("early", "Not yet."))
		return false
	if _info.has("with") and not Quests.is_move(hitbox.move, _info.with):
		_rock(_info.get("sturdy", "It hardly moved."))
		return false
	if is_solid():
		return false  # that takes a pounce landing on it (Player._smash_floor)
	if _info.has("with"):
		smash()
	else:
		_topple()
	return true


## It rocks, and stays where it is.
func _rock(why: String) -> void:
	_wobble = WOBBLE
	Caption.say(self, why)


## Over the edge it goes: a lean, and then down to whatever's below.
func _topple() -> void:
	falling = true
	_lean = 0.0
	_speed = Vector2(_way * 70.0, -60.0)
	var space := get_world_2d().direct_space_state
	_floor = global_position.y
	# The floor under where it's going: off whatever it's standing on.
	var x := global_position.x + _way * (_size.x / 2.0 + 14.0)
	var ray := PhysicsRayQueryParameters2D.create(Vector2(x, global_position.y - 6.0), Vector2(x, global_position.y + FURTHEST), 1)
	var hit := space.intersect_ray(ray)
	if not hit.is_empty():
		_floor = maxf(hit.position.y, _floor)


## Broken for good: pieces of it everywhere.
func smash() -> void:
	if is_broken:
		return
	is_broken = true
	smashed.emit(_info.art)
	var shards := BreakableShards.new()
	shards.position = position + _sprite.position
	shards.burst(_sprite.texture)
	get_parent().add_child(shards)
	remove_from_group(&"pounce_breaks")
	hide()
	queue_free()
	Quests.break_thing(breakable_id)


func _physics_process(delta: float) -> void:
	if _wobble > 0.0:
		_wobble = maxf(_wobble - delta, 0.0)
		_sprite.rotation = sin(_wobble * 38.0) * 0.09 * _wobble / WOBBLE
	if not falling or is_broken:
		return
	if _lean < TOPPLE:
		_lean += delta
		_sprite.rotation = _way * 0.5 * pow(_lean / TOPPLE, 2.0)
		return
	_speed.y += GRAVITY * delta
	_sprite.position += _speed * delta
	_sprite.rotation += _way * 6.0 * delta
	if global_position.y + _sprite.position.y >= _floor:
		_sprite.position.y = _floor - global_position.y
		smash()


class BreakHurtbox:
	extends Hurtbox
	var thing: Breakable
	## What it stands on, rather than it.
	var stand := false

	func _ready() -> void:
		collision_layer = 32  # where the cat's attacks look (enemy_hurtbox)
		collision_mask = 0
		monitoring = false

	func receive_hit(hitbox: Hitbox) -> bool:
		if stand:
			if hitbox.get_parent() is Player:
				thing.jolt()
			return false
		return hitbox.get_parent() is Player and thing.struck(hitbox)
