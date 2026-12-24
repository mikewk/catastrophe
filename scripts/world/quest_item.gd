class_name QuestItem
extends Area2D
## An item lying in a room (data/quests.json, "items"), bobbing in a soft
## light, picked up by touching it. Once picked up it's gone for good (a
## world flag), whatever quests are under way. One that `gives` something (an
## upgrade) does so at once, with a banner; the rest go in the cat's bag, in
## the journal.
##
## One with a `when` isn't there till that's so (Quests.fits): it turns up
## then, even with the cat in the room.
##
## Placed by a room's decor file: `item <id> x y`.

const LIGHT := Color(1.0, 0.92, 0.65)

@export var item_id := ""

var _time := 0.0
var _taken := false
## Whether it's in the room yet.
var here := true
var _icon: Sprite2D
var _glow: Sprite2D


func _ready() -> void:
	if GameState.has_world_flag(flag()):
		queue_free()
		return
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow = Sprite2D.new()
	_glow.texture = AbilityShrine._glow_texture(16)
	_glow.material = additive
	add_child(_glow)
	_icon = Sprite2D.new()
	_icon.texture = QuestData.icon(item_id)
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_icon)
	_time = position.x * 0.1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, 20)
	shape.shape = rect
	shape.position = Vector2(0, -10)
	add_child(shape)
	collision_layer = 0
	collision_mask = 4  # the cat
	monitorable = false
	body_entered.connect(_on_body_entered)
	if not QuestData.item(item_id).get("when", {}).is_empty():
		Quests.changed.connect(_look_again)
		here = _is_time()
		visible = here
		monitoring = here


func _is_time() -> bool:
	return Quests.fits(QuestData.item(item_id).get("when", {}))


## Something's changed: it may be time for it (or, a quest forgotten by the
## debug controls, not time after all).
func _look_again() -> void:
	if _taken or here == _is_time():
		return
	here = not here
	visible = here
	set_deferred(&"monitoring", here)
	if here:
		modulate.a = 0.0
		create_tween().tween_property(self, ^"modulate:a", 1.0, 0.5)


## The world flag that says it's been picked up.
func flag() -> String:
	var node := get_parent()
	while node != null and not node is Room:
		node = node.get_parent()
	return "%s%s:%s:%s" % [Quests.ITEM_FLAG, item_id, (node as Room).room_id if node != null else "", name]


func _process(delta: float) -> void:
	if _icon == null:
		return
	_time += delta
	_icon.position = Vector2(0.0, -11.0 + roundf(sin(_time * 2.4) * 2.0))
	_glow.position = _icon.position
	_glow.modulate = Color(LIGHT, 0.4 + 0.15 * sin(_time * 3.0))


func _on_body_entered(body: Node2D) -> void:
	if _taken or not here or not body is Player:
		return
	_taken = true
	GameState.set_world_flag(flag())
	var gives: Array = QuestData.item(item_id).get("gives", [])
	if gives.is_empty():
		Quests.add_item(item_id)
	else:
		for reward: Dictionary in gives:
			Quests.give(reward)
		var banner := get_tree().get_first_node_in_group(&"quest_banner") as QuestBanner
		if banner != null:
			banner.announce("FOUND", QuestData.item(item_id).name, gives, item_id)
	var tween := create_tween().set_parallel()
	tween.tween_property(self, ^"position:y", position.y - 14.0, 0.25)
	tween.tween_property(self, ^"modulate:a", 0.0, 0.25)
	tween.chain().tween_callback(queue_free)
