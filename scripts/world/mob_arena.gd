class_name MobArena
extends Node2D
## The AI arena's spawner (tools/rooms/test_arena): puts one of each subtype
## of the enemy type being worked on at its spawn points (its Marker2D
## children, from "A" cells in the room map), labelled with id and rank.
##
## Test controls (with the test tools on, like F1-F4):
##   F5                            respawn the enemies (clear them all and
##                                 put a fresh set at the spawn points)
##   Left Trigger                  spawn another set (on top of what's there)
##   F6                            cycle the rank they spawn at: normal,
##                                 elite, ultra
##   F7, or right + View           next enemy type, in the pack's order
##   Shift+F7, or left + View      previous enemy type
## ("right" and "left" are the move directions: stick, d-pad or keys.)
##
## Enemy types are the BESTIARY creatures grouped by the first part of their
## id (slime_green, slime_blood -> "slime"), in the pack's order. The big
## creatures (48 px art and up: slime kings, broodmothers, wraiths, armours)
## are left out until the boss pass, unless include_bosses is on.

## The type to start with (the one being worked on).
@export var start_type := "slime"
## Flyers spawn this far above their spawn point.
@export var flyer_height := 48.0
@export var include_bosses := false

const ENEMY_SCENE := preload("res://scenes/enemies/bestiary_enemy.tscn")

var types: Array[String] = []
var subtypes := {}  # type -> Array of creature ids
var type_index := 0
var rank := Enemy.Rank.NORMAL
var enemies: Array[Enemy] = []
var _info: Label
var _trigger_down := false


func _ready() -> void:
	for creature: Dictionary in Bestiary.manifest().get("creatures", []):
		var id := String(creature.get("id", ""))
		if not include_bosses and int((creature.get("cell_px", [32]) as Array)[0]) >= 48:
			continue
		var type := id.get_slice("_", 0)
		if not subtypes.has(type):
			subtypes[type] = []
			types.append(type)
		subtypes[type].append(id)
	type_index = maxi(0, types.find(start_type))
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_info = Label.new()
	_info.position = Vector2(8, 336)
	_info.add_theme_font_size_override("font_size", 10)
	_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_info.add_theme_constant_override("outline_size", 4)
	layer.add_child(_info)
	respawn.call_deferred()


func current_type() -> String:
	return types[type_index]


## Clears the arena and spawns the current type's subtypes again.
func respawn() -> void:
	for enemy in enemies:
		if is_instance_valid(enemy):
			enemy.queue_free()
	enemies.clear()
	for node in get_children():  # trails, globs and puddles left behind
		if not node is Marker2D and not node is CanvasLayer:
			node.queue_free()
	spawn_set()


## Adds one of each of the current type's subtypes at the spawn points.
func spawn_set() -> void:
	enemies.assign(enemies.filter(func(e: Enemy) -> bool: return is_instance_valid(e)))
	var points: Array[Marker2D] = []
	for child in get_children():
		if child is Marker2D:
			points.append(child)
	if points.is_empty():
		return
	var ids: Array = subtypes[current_type()]
	for i in ids.size():
		var id: String = ids[i]
		var enemy := ENEMY_SCENE.instantiate() as BestiaryEnemy
		enemy.creature_id = id
		enemy.movement = BestiaryEnemy.movement_for(id)
		enemy.rank = rank
		enemy.name = id.to_pascal_case()
		enemy.position = points[i % points.size()].position
		if enemy.movement == BestiaryEnemy.Movement.FLY:
			enemy.position.y -= flyer_height
			enemy.move_speed = 30.0
		var label := Label.new()
		label.text = id if rank == Enemy.Rank.NORMAL else "%s (%s)" % [id, Enemy.Rank.keys()[rank].to_lower()]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.position = Vector2(-48, -56)
		label.size = Vector2(96, 12)
		label.add_theme_font_size_override("font_size", 8)
		label.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 3)
		enemy.add_child(label)
		add_child(enemy)
		enemies.append(enemy)
	_info.text = "AI ARENA  type: %s (%d of %d)  rank: %s   F5 respawn  LT add a set  F6 rank  F7/Shift+F7 or right/left + View: type" % [
		current_type(), type_index + 1, types.size(), Enemy.Rank.keys()[rank].to_lower()]


func next_type(step := 1) -> void:
	type_index = posmod(type_index + step, types.size())
	respawn()


func cycle_rank() -> void:
	rank = posmod(rank + 1, 3) as Enemy.Rank
	respawn()


func _unhandled_input(event: InputEvent) -> void:
	if not GameState.test_tools_enabled():
		return
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_TRIGGER_LEFT:
		# Once per pull: the trigger has to come most of the way back first.
		if event.axis_value > 0.6 and not _trigger_down:
			_trigger_down = true
			spawn_set()
			get_viewport().set_input_as_handled()
		elif event.axis_value < 0.3:
			_trigger_down = false
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_BACK:
		var lean := Input.get_axis(&"move_left", &"move_right")
		if absf(lean) > 0.5:
			next_type(1 if lean > 0.0 else -1)
			get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_F5:
			respawn()
		KEY_F6:
			cycle_rank()
		KEY_F7:
			next_type(-1 if event.shift_pressed else 1)
		_:
			return
	get_viewport().set_input_as_handled()
