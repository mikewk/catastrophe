class_name Npc
extends Interactable
## Someone to talk to (data/npcs/<npc_id>.json): pressing up at one asks for
## its conversation (Game.talk). It turns to face the cat; a mark over it says
## when it has a quest to give, or a part in one under way (Talks.mark).
## Enemies take no notice of it, and scratching it does nothing but annoy it.
##
## An NPC may have a place in several rooms (`npc <id> x y` in each one's
## decor file); its data says which it's in as the story goes on. It's gone
## from a room only when that's next entered, but may turn up while the cat's
## there (fading in).
##
## Its picture can change with the story too (`later`: another sheet, laid
## out the same, and when): someone who's been given something holds it.

signal talk_wanted(npc: Npc)

const SHEET := "res://assets/npcs/%s.png"
const HEADS := "res://assets/npcs/%s_head.png"
const MARK := "res://assets/npcs/mark_%s.png"
const ROWS := ["idle", "talk", "react"]
## It turns to face a cat this near.
const NOTICE := 160.0
const POP_TIME := 1.3
const FADE_IN := 0.8

@export var npc_id := ""

## Whether it's in the room now.
var here := false
## In a conversation: animated though the game's held still.
var talking := false
var _info := {}
var _sprite: Sprite2D
var _mark: Sprite2D
var _mark_kind := ""
var _anim := "idle"
var _time := 0.0
var _mark_time := 0.0
var _pop: PixelText
var _pop_left := 0.0
var _scratches := 0
var _hurtbox: NpcHurtbox
var _tall := 32.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_info = QuestData.npc(npc_id)
	if _info.is_empty():
		# A draft (or gone from the data): not in the game.
		set_process(false)
		set_physics_process(false)
		hide()
		queue_free()
		return
	var look: Dictionary = _info.get("sprite", {"cell": [32, 32], "scale": 1})
	var s: float = look.scale
	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.region_enabled = true
	_sprite.scale = Vector2.ONE * s
	_sprite.offset = Vector2(0.0, -float(look.cell[1]) / 2.0)
	add_child(_sprite)
	_tall = look.cell[1] * s
	lift = _tall + 24.0
	reach = maxf(22.0, look.cell[0] * s * 0.5 + 6.0)
	_mark = Sprite2D.new()
	_mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mark.z_index = 4
	add_child(_mark)
	_hurtbox = NpcHurtbox.new()
	_hurtbox.npc = self
	_hurtbox.size = Vector2(look.cell[0] * s * 0.6, _tall * 0.85)
	add_child(_hurtbox)
	super()
	Quests.changed.connect(_look_again)
	GameState.abilities_reset.connect(_look_again)
	here = _belongs()
	_show_here()
	_look_again()


func action_name() -> String:
	return "talk"


func is_usable() -> bool:
	return here and visible


func use(by: Player) -> void:
	talk_wanted.emit(self)
	by.face(signf(global_position.x - by.global_position.x))


func display_name() -> String:
	return _info.get("name", npc_id.capitalize())


## The top of its head, in the world: where its bubble points.
func head_point() -> Vector2:
	return global_position + Vector2(0.0, -_tall)


func _belongs() -> bool:
	return room() != null and Quests.npc_room(npc_id) == room().room_id


func _show_here() -> void:
	visible = here
	_hurtbox.set_deferred(&"monitorable", here)


## The sheet it's drawn with now.
func _art() -> String:
	var later: Dictionary = _info.get("later", {})
	return later.art if later.has("art") and Quests.fits(later.get("when", {})) else QuestData.look(npc_id)


## Something's changed: it may turn up, or have something new to say.
func _look_again() -> void:
	_sprite.texture = load(SHEET % _art())
	if not here and is_inside_tree() and _belongs():
		here = true
		_show_here()
		modulate.a = 0.0
		create_tween().tween_property(self, ^"modulate:a", 1.0, FADE_IN)
	_mark_kind = Talks.mark(npc_id) if here else ""
	_mark.visible = _mark_kind != ""
	if _mark.visible:
		_mark.texture = load(MARK % _mark_kind)


func mark_kind() -> String:
	return _mark_kind


## Scratched: it says so, and that's all that happens.
func scratched() -> void:
	if not here or talking or _pop_left > 0.0:
		return
	var says: Array = _info.get("scratched", ["Hey!"])
	pop(says[_scratches % says.size()])
	_scratches += 1
	_play("react")


## A few words over its head, without stopping the game.
func pop(text: String) -> void:
	if _pop != null:
		_pop.queue_free()
	_pop = PixelText.new(text, 8, Color.WHITE)
	_pop.z_index = 5
	add_child(_pop)
	_pop.position = Vector2(-roundf(_pop.size.x / 2.0), -_tall - 14.0)
	_pop_left = POP_TIME


func is_popping() -> bool:
	return _pop_left > 0.0


func set_talking(on: bool) -> void:
	talking = on
	_play("idle")


## Its mouth's going (or not), as its line's typed out.
func set_speaking(on: bool) -> void:
	_play("talk" if on else "idle")


func _play(anim: String) -> void:
	if anim != _anim:
		_anim = anim
		_time = 0.0


func _process(delta: float) -> void:
	if get_tree().paused and not talking:
		return
	_time += delta
	_mark_time += delta
	var look: Dictionary = _info.get("sprite", {})
	var frames: Array = look.get(_anim, [1, 1])
	var frame := int(_time * frames[1])
	if _anim == "react" and frame >= frames[0]:
		_play("idle")
		frame = 0
	var cell := Vector2(look.cell[0], look.cell[1])
	_sprite.region_rect = Rect2(Vector2(posmod(frame, frames[0]), ROWS.find(_anim)) * cell, cell)
	if not talking:
		_face_cat()
	_mark.position = Vector2(0.0, -_tall - 10.0 + roundf(sin(_mark_time * 3.0) * 1.5))
	_mark.visible = _mark_kind != "" and not talking and not prompt_shows() and not is_popping()
	if _pop_left > 0.0:
		_pop_left -= delta
		if _pop_left <= 0.0:
			_pop.queue_free()
			_pop = null


## The sheets face left.
func _face_cat() -> void:
	var cat := get_tree().get_first_node_in_group(&"player") as Node2D
	if cat == null:
		return
	var way := cat.global_position.x - global_position.x
	if absf(way) > 6.0 and cat.global_position.distance_to(global_position) < NOTICE:
		_sprite.flip_h = way > 0.0


## What the cat's scratches land on. It turns every hit down, so nothing
## bounces off it (no pogoing on Mrs. Tulk), nor sparks.
class NpcHurtbox:
	extends Hurtbox
	var npc: Npc
	var size := Vector2(20, 24)

	func _ready() -> void:
		collision_layer = 32  # where the cat's attacks look (enemy_hurtbox)
		collision_mask = 0
		monitoring = false
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = size
		shape.shape = rect
		shape.position = Vector2(0.0, -size.y / 2.0)
		add_child(shape)

	func receive_hit(hitbox: Hitbox) -> bool:
		if hitbox.get_parent() is Player:
			npc.scratched()
		return false
