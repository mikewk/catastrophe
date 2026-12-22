class_name MobArena
extends Node2D
## The AI arena's spawner (tools/rooms/test_arena): puts one of each subtype
## of the enemy type being worked on at its spawn points (its Marker2D
## children), labelled with id and rank (labels show only with the debug
## controls on). There are two layouts of spawn points: on the floor ("A"
## cells in the room map, Spawn*), and on the platforms ("Q" cells,
## PlatformSpawn*: one platform per subtype, lowest platforms first).
##
## Test controls (with the test tools on, like F1-F4). The controller's are
## debug controls: on only after View turns them on (GameState).
##   F5                            respawn the enemies (clear them all and
##                                 put a fresh set at the spawn points)
##   Left Trigger                  spawn another set (on top of what's there)
##   Right Trigger                 defeat every enemy, refill the cat (game.gd)
##   F6                            cycle the rank they spawn at: normal,
##                                 elite, ultra
##   D-pad up / down               rank up / down
##   F7, or D-pad right            next enemy type, in the pack's order
##   Shift+F7, or D-pad left       previous enemy type
##   F12, or L3 (left stick click)  switch the spawn points: floor or
##                                 platforms (and respawn)
## The line of help at the bottom shows only with the debug controls on.
##
## Fungi grow on walls and ceilings too, so on the floor layout each fungus
## subtype also gets one on a wall (a side of the block in the middle) and
## one on a ceiling (under the ledge in the room on the right): SURFACE_SPOTS.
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
## Extra spots for types that grow on walls and ceilings, one list per
## subtype (in order): just off the block's left and right sides, and just
## under the right-hand room's ledge. FungusAI roots each to the surface
## beside it.
const SURFACE_SPOTS := {
	"fungus": [[Vector2(378, 464), Vector2(1064, 382)], [Vector2(486, 464), Vector2(1192, 382)]],
}
const NAME_LABELS := &"arena_name_labels"

var types: Array[String] = []
var subtypes := {}  # type -> Array of creature ids
var type_index := 0
var rank := Enemy.Rank.NORMAL
var enemies: Array[Enemy] = []
## Spawning on the platforms instead of the floor.
var on_platforms := false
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
	_info.visible = GameState.debug_controls
	ControlHints.changed.connect(_refresh_info)
	GameState.debug_controls_changed.connect(_on_debug_controls)
	respawn.call_deferred()


## The arena's help line and the enemies' name labels show only with the
## debug controls on.
func _on_debug_controls(on: bool) -> void:
	_info.visible = on
	for label in get_tree().get_nodes_in_group(NAME_LABELS):
		(label as CanvasItem).visible = on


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
	enemies.assign(enemies.filter(func(e) -> bool: return is_instance_valid(e)))
	var points := spawn_points(on_platforms)
	if points.is_empty():
		points = spawn_points(not on_platforms)
	if points.is_empty():
		return
	var ids: Array = subtypes[current_type()]
	for i in ids.size():
		_spawn_one(ids[i], points[i % points.size()].position, true)
	if not on_platforms and SURFACE_SPOTS.has(current_type()):
		var spots: Array = SURFACE_SPOTS[current_type()]
		for i in mini(ids.size(), spots.size()):
			for at: Vector2 in spots[i]:
				_spawn_one(ids[i], at, false)
	_refresh_info()


func _refresh_info() -> void:
	_info.text = "AI ARENA  type: %s (%d of %d)  rank: %s  on the %s" % [
		current_type(), type_index + 1, types.size(), Enemy.Rank.keys()[rank].to_lower(),
		"platforms" if on_platforms else "floor"]
	_info.text += ControlHints.pick("   F5 respawn  F6 rank  F7/Shift+F7 type  F12 floor/platforms",
			"   LT add set  RT clear  D-pad type/rank  L3 floor/platforms", "")


## One creature `id` at `at` (flyers `lifted` above it), labelled.
func _spawn_one(id: String, at: Vector2, lifted: bool) -> void:
	var enemy := ENEMY_SCENE.instantiate() as BestiaryEnemy
	enemy.creature_id = id
	enemy.movement = BestiaryEnemy.movement_for(id)
	enemy.rank = rank
	enemy.name = id.to_pascal_case()
	enemy.position = at
	if enemy.movement == BestiaryEnemy.Movement.FLY and lifted:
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
	label.add_to_group(NAME_LABELS)
	label.visible = GameState.debug_controls  # names only with the debug controls on
	enemy.add_child(label)
	add_child(enemy)
	enemies.append(enemy)


## The spawn points of a layout: the floor's in the room map's order, the
## platforms' lowest first, then left to right.
func spawn_points(platforms: bool) -> Array[Marker2D]:
	var points: Array[Marker2D] = []
	for child in get_children():
		if child is Marker2D and String(child.name).begins_with("PlatformSpawn") == platforms:
			points.append(child)
	if platforms:
		points.sort_custom(func(a: Marker2D, b: Marker2D) -> bool:
				return a.position.y > b.position.y or (a.position.y == b.position.y and a.position.x < b.position.x))
	return points


## Switches between the floor's spawn points and the platforms', and respawns.
func toggle_platforms() -> void:
	on_platforms = not on_platforms
	respawn()


func next_type(step := 1) -> void:
	type_index = posmod(type_index + step, types.size())
	respawn()


func cycle_rank() -> void:
	rank = posmod(rank + 1, 3) as Enemy.Rank
	respawn()


## Up (+1) or down (-1) a rank, stopping at normal and ultra.
func step_rank(step: int) -> void:
	var to := clampi(rank + step, Enemy.Rank.NORMAL, Enemy.Rank.ULTRA) as Enemy.Rank
	if to != rank:
		rank = to
		respawn()


## Switches to an enemy type by name ("bat"), if it's one.
func set_type(type: String) -> void:
	var i := types.find(type)
	if i >= 0:
		type_index = i
		respawn()


func _unhandled_input(event: InputEvent) -> void:
	if not GameState.test_tools_enabled():
		return
	if GameState.debug_controls and _pad_input(event):
		get_viewport().set_input_as_handled()
		return
	_key_input(event)


## The controller's debug controls. True if the event was one.
func _pad_input(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_TRIGGER_LEFT:
		# Once per pull: the trigger has to come most of the way back first.
		if event.axis_value > 0.6 and not _trigger_down:
			_trigger_down = true
			spawn_set()
		elif event.axis_value < 0.3:
			_trigger_down = false
		return true
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_DPAD_RIGHT:
				next_type(1)
			JOY_BUTTON_DPAD_LEFT:
				next_type(-1)
			JOY_BUTTON_DPAD_UP:
				step_rank(1)
			JOY_BUTTON_DPAD_DOWN:
				step_rank(-1)
			JOY_BUTTON_LEFT_STICK:
				toggle_platforms()
			_:
				return false
		return true
	return false


func _key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_F5:
			respawn()
		KEY_F6:
			cycle_rank()
		KEY_F7:
			next_type(-1 if event.shift_pressed else 1)
		KEY_F12:
			toggle_platforms()
		_:
			return
	get_viewport().set_input_as_handled()
