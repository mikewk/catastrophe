extends Node
## Global run state, autoloaded as `GameState`: unlocked abilities, hearts,
## energy and stamina. Gameplay nodes read and change the run through this node and listen
## to its signals (the HUD, ability gates, pickups).

signal room_visited(id: String)
signal damaged
signal heart_added
signal hearts_changed(current: float, maximum: int)
signal energy_changed(current: float, maximum: float)
signal ability_unlocked(ability: StringName)
signal abilities_reset
## The run's got further (or the world's changed): worth saving (Saves).
signal progress_changed
## A cat bed's been found (walked up to), in this room.
signal bed_found(id: String)
## Something about the world's been changed for good, by its key.
signal world_flag_set(key: String)
signal energy_denied  ## A special was attempted without enough energy.
signal stamina_changed(current: float, maximum: float)
signal stamina_denied  ## A move was attempted without enough stamina.

# Traversal abilities, in the order the zones hand them out.
const DASH := &"dash"
const DOUBLE_JUMP := &"double_jump"
const WALL_JUMP := &"wall_jump"
const WALL_CLIMB := &"wall_climb"
const DIG := &"dig"
## Upgrades Pounce: it smashes cracked floors, and lands with a shockwave.
const POUNCE_SLAM := &"pounce_slam"
## Prickly plants (Spikes.PRICKLY: brambles, nettles, cacti) don't hurt.
const THICK_COAT := &"thick_coat"
const ALL_ABILITIES: Array[StringName] = [DASH, DOUBLE_JUMP, WALL_JUMP, WALL_CLIMB, DIG, POUNCE_SLAM, THICK_COAT]
const ABILITY_NAMES: Dictionary[StringName, String] = {
	DASH: "Dash",
	DOUBLE_JUMP: "Double Jump",
	WALL_JUMP: "Wall Jump",
	WALL_CLIMB: "Wall Climb",
	DIG: "Dig",
	POUNCE_SLAM: "Pounce Slam",
	THICK_COAT: "Thick Coat",
}

const STARTING_HEARTS := 4
const STARTING_ENERGY := 50.0
const SPECIAL_COST := 25.0

# Stamina powers Double Jump and climbing with Wall Climb. Regaining it is
# driven by the cat (only while standing on the ground), not by this node.
const STAMINA_ABILITIES: Array[StringName] = [DOUBLE_JUMP, WALL_CLIMB]
const STARTING_STAMINA := 20.0
const DOUBLE_JUMP_STAMINA := 5.0
## Stamina used per second while climbing up a wall.
const CLIMB_STAMINA_PER_SECOND := 4.0
## Stamina regained per second on the ground, before upgrades.
const STAMINA_REGEN_PER_SECOND := 10.0

## Energy regained per second.
@export var energy_regen_per_second := 10.0

var max_hearts := STARTING_HEARTS
## Hearts left; can be a half (some hits take half a heart).
var hearts: float = STARTING_HEARTS
var max_energy := STARTING_ENERGY
var energy := STARTING_ENERGY
var stamina := STARTING_STAMINA
## Stamina upgrades (see add_max_stamina and the two below it).
var bonus_stamina := 0.0
var stamina_regen_multiplier := 1.0
var stamina_cost_multiplier := 1.0
var _scratch_modifiers: Dictionary[StringName, float] = {}
var _beam_modifiers: Dictionary[StringName, float] = {}
var max_stamina: float:
	get:
		return STARTING_STAMINA + bonus_stamina
var _abilities: Dictionary[StringName, bool] = {}
## Changes the cat has made to the world (valves turned and the like), by
## key, so they stay made when a room is entered again.
var _world_flags: Dictionary[String, bool] = {}


## Sick (a rat_plague's bite): energy doesn't refill until this runs out.
var sick_time := 0.0
## Stamina locked out (crow_plague's cloud): nothing that spends stamina
## works until this runs out.
var stamina_lock_time := 0.0
signal stamina_lock_changed(locked: bool)

signal sickness_changed(sick: bool)


func _process(delta: float) -> void:
	if stamina_lock_time > 0.0:
		stamina_lock_time -= delta
		if stamina_lock_time <= 0.0:
			stamina_lock_changed.emit(false)
	if sick_time > 0.0:
		sick_time -= delta
		if sick_time <= 0.0:
			sickness_changed.emit(false)
		return
	if energy < max_energy:
		energy = minf(energy + energy_regen_per_second * delta, max_energy)
		energy_changed.emit(energy, max_energy)


## How hard the game is, set on the title screen before starting (it lasts
## past new_game; a saved run keeps its own). For now it decides only what
## dying does: on Easy and Normal the cat comes back by the portal it came
## into the room through, the room as it was on Easy (enemies beaten stay
## beaten, the rest where they are), afresh on Normal, all its enemies back;
## on Hard it goes back to the last cat bed it rested in, every room's
## enemies back.
enum Difficulty { EASY, NORMAL, HARD }
const DIFFICULTY_NAMES := ["Easy", "Normal", "Hard"]
var difficulty := Difficulty.EASY


func difficulty_name() -> String:
	return DIFFICULTY_NAMES[difficulty]


## Whether dying resets the room the cat's in (all but Easy).
func resets_room_on_death() -> bool:
	return difficulty != Difficulty.EASY


## The on-screen touch controls (TouchControls) show in the game: on by
## default on a phone or tablet.
var touch_controls := TouchControls.is_mobile()

## Whether dying takes the cat back to the last cat bed it rested in (Hard),
## rather than to the portal it came into the room by.
func returns_to_bed_on_death() -> bool:
	return difficulty == Difficulty.HARD


## Rooms the cat has been in (by room id): the map shows these.
var visited_rooms := {}
## Seconds spent in play in each room (not in menus, talk or the map), by room
## id: how long a stretch of the story takes. Game adds to it.
var room_seconds := {}
## What the world flag for having rested in a room's bed starts with.
const REST_FLAG := "rested:"
## Rooms the map shows though the cat's never been in them, fainter: someone's
## drawn it a map (reveal_rooms).
var revealed_rooms := {}
## How many times the cat's rested in a bed: what an NPC says can wait for it
## to have slept since something (Quests.has_rested_since).
var rests := 0
## Rooms whose cat bed the cat has found (walked up to), by room id (a room
## has one at most): the map marks these.
var found_beds := {}
## The room whose bed the cat last rested in ("" for none yet): a saved game
## starts there, and on Hard dying goes back to it.
var current_bed := ""


## Fast travel between cat beds, for the story to switch on and off
## (set_fast_travel), and whether it's ever been on: until then the bed's menu
## leaves it out, and after that it's greyed while it's off.
var fast_travel := false
var fast_travel_known := false
## Beds the story has closed to fast travel, by room id (set_bed_closed).
var closed_beds := {}
## The test world always has fast travel, every bed open, whatever the story
## says; on (for tests, or trying out a story), it goes by the switches too.
var story_travel_in_test_world := false

## Enemies beaten since the cat last rested, by room id: {name: true} of the
## ones placed there. They stay beaten when the room's entered again; resting
## in a cat bed brings them all back. Not saved: a saved game starts just
## rested.
var _beaten := {}


## An enemy placed in room `id` has been beaten.
func beat_enemy(id: String, enemy_name: String) -> void:
	if not _beaten.has(id):
		_beaten[id] = {}
	_beaten[id][enemy_name] = true


func is_enemy_beaten(id: String, enemy_name: String) -> bool:
	return _beaten.has(id) and _beaten[id].has(enemy_name)


## Brings back the enemies beaten in room `id`, or, left out, in every room.
func revive_enemies(id := "") -> void:
	if id == "":
		_beaten.clear()
	else:
		_beaten.erase(id)


## The cat's come up to the bed in room `id`: it's on the map from now on.
func find_bed(id: String) -> void:
	if WorldData.has_bed(id) and not found_beds.has(id):
		found_beds[id] = true
		bed_found.emit(id)
		progress_changed.emit()


## The cat's resting in the bed in room `id`.
func use_bed(id: String) -> void:
	if WorldData.has_bed(id):
		find_bed(id)
		current_bed = id
		rests += 1
		set_world_flag(REST_FLAG + id)  # quests can ask for a rest here
		progress_changed.emit()


## Switches fast travel on or off, everywhere at once.
func set_fast_travel(on: bool) -> void:
	if fast_travel != on or (on and not fast_travel_known):
		fast_travel = on
		fast_travel_known = fast_travel_known or on
		progress_changed.emit()


## Closes one bed to fast travel, there or back (or opens it again).
func set_bed_closed(id: String, closed: bool) -> void:
	if closed_beds.has(id) != closed:
		if closed:
			closed_beds[id] = true
		else:
			closed_beds.erase(id)
		progress_changed.emit()


func _travel_is_free(id: String) -> bool:
	return WorldData.in_test_world(id) and not story_travel_in_test_world


## Whether the menu of the bed in room `id` has fast travel on it at all.
func shows_fast_travel(id: String) -> bool:
	return fast_travel_known or _travel_is_free(id)


## Whether the bed in room `id` is one the cat can travel from and to.
func is_bed_open(id: String) -> bool:
	return found_beds.has(id) and WorldData.has_bed(id) and (_travel_is_free(id) or (fast_travel and not closed_beds.has(id)))


## Why the cat can't travel from the bed in room `id` ("" if it can).
func travel_trouble(id: String) -> String:
	if not _travel_is_free(id) and not fast_travel:
		return "Not possible right now"
	if not is_bed_open(id):
		return "Not from this bed"
	if travel_beds(id).is_empty():
		return "No other beds found"
	return ""


## The beds the cat could travel to from the one in room `id`, by room id.
func travel_beds(id: String) -> Array:
	return found_beds.keys().filter(func(to: String) -> bool: return to != id and is_bed_open(to))


## The cat's come into a room: it's on the map from now on.
func visit_room(id: String) -> void:
	if id != "" and not visited_rooms.has(id):
		visited_rooms[id] = true
		room_visited.emit(id)
		progress_changed.emit()


## Puts rooms on the map before the cat's been to them.
func reveal_rooms(ids: Array) -> void:
	for id: String in ids:
		if WorldData.has_room(id):
			revealed_rooms[id] = true
	progress_changed.emit()


## Whether the map shows a room.
func is_on_map(id: String) -> bool:
	return visited_rooms.has(id) or revealed_rooms.has(id)


func new_game() -> void:
	visited_rooms.clear()
	room_seconds.clear()
	revealed_rooms.clear()
	rests = 0
	found_beds.clear()
	current_bed = ""
	fast_travel = false
	fast_travel_known = false
	closed_beds.clear()
	_beaten.clear()
	max_hearts = STARTING_HEARTS
	max_energy = STARTING_ENERGY
	bonus_stamina = 0.0
	stamina_regen_multiplier = 1.0
	stamina_cost_multiplier = 1.0
	_scratch_modifiers.clear()
	_beam_modifiers.clear()
	_abilities.clear()
	_world_flags.clear()
	Quests.reset()
	abilities_reset.emit()
	refill()


## Everything about the run worth saving, as plain data (Saves writes it).
func snapshot() -> Dictionary:
	return {
		"world": WorldData.world,
		"difficulty": DIFFICULTY_NAMES[difficulty],
		"abilities": ALL_ABILITIES.filter(has_ability).map(func(a: StringName) -> String: return String(a)),
		"rooms": visited_rooms.keys(),
		"seconds": room_seconds.duplicate(),
		"revealed": revealed_rooms.keys(),
		"rests": rests,
		"beds": found_beds.keys(),
		"bed": current_bed,
		"fast_travel": fast_travel,
		"fast_travel_known": fast_travel_known,
		"closed_beds": closed_beds.keys(),
		"flags": _world_flags.duplicate(),
		"max_hearts": max_hearts,
		"max_energy": max_energy,
		"bonus_stamina": bonus_stamina,
		"stamina_regen": stamina_regen_multiplier,
		"stamina_cost": stamina_cost_multiplier,
		"quests": Quests.snapshot(),
	}


## The world a saved run's in (WorldData). Before the story there was only the
## test world, and runs didn't say.
static func world_of(run: Dictionary) -> String:
	return WorldData.STORY if str(run.get("world", "")) == WorldData.STORY else WorldData.TEST


## Puts a saved run back (what snapshot gave), the cat rested. Anything
## missing, or no longer in the game (a room or a bed since removed), is
## left at a new game's.
func restore(run: Dictionary) -> void:
	WorldData.use(world_of(run))
	new_game()
	difficulty = difficulty_from(run.get("difficulty"))
	for a: Variant in _list(run.get("abilities")):
		if a is String and StringName(a) in ALL_ABILITIES:
			_abilities[StringName(a)] = true
	for id: Variant in _list(run.get("rooms")):
		if id is String and WorldData.has_room(id):
			visited_rooms[id] = true
	var seconds: Variant = run.get("seconds")
	if seconds is Dictionary:
		for id: Variant in seconds:
			if id is String and WorldData.has_room(id):
				room_seconds[id] = maxf(_number(seconds[id], 0.0), 0.0)
	for id: Variant in _list(run.get("revealed")):
		if id is String and WorldData.has_room(id):
			revealed_rooms[id] = true
	rests = maxi(int(_number(run.get("rests"), 0.0)), 0)
	for id: Variant in _list(run.get("beds")):
		if id is String and WorldData.has_bed(id):
			found_beds[id] = true
	var bed: Variant = run.get("bed")
	if bed is String and WorldData.has_bed(bed):
		current_bed = bed
		found_beds[bed] = true
	fast_travel = run.get("fast_travel") is bool and run.fast_travel
	fast_travel_known = fast_travel or (run.get("fast_travel_known") is bool and run.fast_travel_known)
	for id: Variant in _list(run.get("closed_beds")):
		if id is String and WorldData.has_bed(id):
			closed_beds[id] = true
	var flags: Variant = run.get("flags")
	if flags is Dictionary:
		for key: Variant in flags:
			if key is String and flags[key] is bool:
				_world_flags[key] = flags[key]
	max_hearts = clampi(int(_number(run.get("max_hearts"), STARTING_HEARTS)), 1, 99)
	max_energy = maxf(_number(run.get("max_energy"), STARTING_ENERGY), 0.0)
	bonus_stamina = maxf(_number(run.get("bonus_stamina"), 0.0), 0.0)
	stamina_regen_multiplier = maxf(_number(run.get("stamina_regen"), 1.0), 0.0)
	stamina_cost_multiplier = maxf(_number(run.get("stamina_cost"), 1.0), 0.0)
	Quests.restore(run.get("quests"))
	abilities_reset.emit()
	refill()


## A saved difficulty (its name), or Easy if it isn't one.
static func difficulty_from(saved: Variant) -> Difficulty:
	return maxi(DIFFICULTY_NAMES.find(str(saved)), 0) as Difficulty


static func _list(value: Variant) -> Array:
	return value if value is Array else []


static func _number(value: Variant, fallback: float) -> float:
	return float(value) if (value is float or value is int) and is_finite(value) else fallback


# --- World changes -----------------------------------------------------------

func set_world_flag(key: String, value := true) -> void:
	_world_flags[key] = value
	if value:
		world_flag_set.emit(key)
	progress_changed.emit()


func has_world_flag(key: String) -> bool:
	return _world_flags.get(key, false)


## Forgets every world flag starting with `prefix` (the debug controls'
## quest reset).
func clear_world_flags(prefix: String) -> void:
	for key: String in _world_flags.keys():
		if key.begins_with(prefix):
			_world_flags.erase(key)


# --- Abilities ---------------------------------------------------------------

func has_ability(ability: StringName) -> bool:
	return _abilities.get(ability, false)


func unlock_ability(ability: StringName) -> void:
	if has_ability(ability):
		return
	_abilities[ability] = true
	ability_unlocked.emit(ability)
	progress_changed.emit()


## Game time in seconds: physics steps taken so far. Use this, not the real
## clock (Time.get_ticks_msec), for anything timed in the game: it keeps in
## step with the game however fast frames run (the tests run unthrottled,
## with --fixed-fps).
static func game_time() -> float:
	return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)


func unlock_all_abilities() -> void:
	for ability in ALL_ABILITIES:
		unlock_ability(ability)


func clear_abilities() -> void:
	_abilities.clear()
	abilities_reset.emit()
	progress_changed.emit()


func has_all_abilities() -> bool:
	return ALL_ABILITIES.all(func(a: StringName) -> bool: return has_ability(a))


## R3 with the debug controls on: every ability, or (with them all) none.
func toggle_all_abilities() -> void:
	if has_all_abilities():
		clear_abilities()
	else:
		unlock_all_abilities()


func ability_display_name(ability: StringName) -> String:
	return ABILITY_NAMES.get(ability, String(ability))


# --- Hearts --------------------------------------------------------------------

## Removes hearts (in halves: 0.5 is half a heart). Returns true if this hit
## was fatal.
func damage(amount: float = 1.0) -> bool:
	if god_mode:
		return false  # a debug toggle: the cat takes no damage
	hearts = maxf(snappedf(hearts - amount, 0.5), 0.0)
	damaged.emit()
	hearts_changed.emit(hearts, max_hearts)
	return hearts <= 0.0


func heal(amount: float = 1.0) -> void:
	hearts = minf(snappedf(hearts + amount, 0.5), max_hearts)
	hearts_changed.emit(hearts, max_hearts)


func add_max_heart() -> void:
	heart_added.emit()
	max_hearts += 1
	hearts = max_hearts
	hearts_changed.emit(hearts, max_hearts)
	progress_changed.emit()


# --- Energy ----------------------------------------------------------------------

## Spends energy for a special attack. Returns false (and emits energy_denied)
## if there isn't enough.
func try_spend_energy(amount: float = SPECIAL_COST) -> bool:
	if energy < amount:
		energy_denied.emit()
		return false
	energy -= amount
	energy_changed.emit(energy, max_energy)
	return true


## Makes the cat sick for `seconds`: no energy refill meanwhile. A new bite
## starts it over.
func sicken(seconds: float) -> void:
	var was := sick_time > 0.0
	sick_time = seconds
	if not was:
		sickness_changed.emit(true)


func is_sick() -> bool:
	return sick_time > 0.0


## Locks out stamina for `seconds` (at least: it never cuts a lock short).
func lock_stamina(seconds: float) -> void:
	var was := stamina_lock_time > 0.0
	stamina_lock_time = maxf(stamina_lock_time, seconds)
	if not was:
		stamina_lock_changed.emit(true)


func is_stamina_locked() -> bool:
	return stamina_lock_time > 0.0


## Takes energy away (an enemy's draining hit), down to nothing at most.
func drain_energy(amount: float) -> void:
	energy = maxf(energy - amount, 0.0)
	energy_changed.emit(energy, max_energy)


## Gives energy back (an imp_ember's stolen energy, picked up), up to the
## most the cat can hold.
func restore_energy(amount: float) -> void:
	energy = minf(energy + amount, max_energy)
	energy_changed.emit(energy, max_energy)


func add_max_energy(amount: float = SPECIAL_COST) -> void:
	max_energy += amount
	energy = max_energy
	energy_changed.emit(energy, max_energy)
	progress_changed.emit()


func refill() -> void:
	if stamina_lock_time > 0.0:
		stamina_lock_time = 0.0
		stamina_lock_changed.emit(false)
	sick_time = 0.0
	hearts = max_hearts
	energy = max_energy
	stamina = max_stamina
	hearts_changed.emit(hearts, max_hearts)
	energy_changed.emit(energy, max_energy)
	stamina_changed.emit(stamina, max_stamina)


# --- Stamina ---------------------------------------------------------------------

## Whether the cat has any ability that uses stamina (the HUD shows the bar then).
func uses_stamina() -> bool:
	for ability in STAMINA_ABILITIES:
		if has_ability(ability):
			return true
	return false


## The stamina a move really costs once cost upgrades are applied.
func stamina_cost(base_cost: float) -> float:
	return base_cost * stamina_cost_multiplier


## Spends stamina for a one-off move such as a double jump. Returns false (and
## emits stamina_denied) if there isn't enough; nothing is spent then.
func try_spend_stamina(base_cost: float) -> bool:
	if is_stamina_locked():
		return false
	var cost := stamina_cost(base_cost)
	if stamina < cost:
		stamina_denied.emit()
		return false
	stamina -= cost
	stamina_changed.emit(stamina, max_stamina)
	return true


## Spends stamina for a move that runs continuously, such as climbing. Spends
## what it can and returns the fraction of `base_cost` that was covered (1 when
## there was enough, 0 when stamina is empty) so the move can scale itself.
func drain_stamina(base_cost: float) -> float:
	if is_stamina_locked():
		return 0.0
	var cost := stamina_cost(base_cost)
	if cost <= 0.0:
		return 1.0
	if stamina <= 0.0:
		return 0.0
	var spent := minf(cost, stamina)
	stamina -= spent
	stamina_changed.emit(stamina, max_stamina)
	return spent / cost


## Regains stamina over `delta` seconds. The cat calls this while on the ground.
func regen_stamina(delta: float) -> void:
	if stamina >= max_stamina:
		return
	stamina = minf(stamina + STAMINA_REGEN_PER_SECOND * stamina_regen_multiplier * delta, max_stamina)
	stamina_changed.emit(stamina, max_stamina)


## Upgrade: more stamina. Also refills it.
func add_max_stamina(amount: float = 5.0) -> void:
	bonus_stamina += amount
	stamina = max_stamina
	stamina_changed.emit(stamina, max_stamina)


## Upgrade: faster regaining, e.g. 0.5 for +50%. Bonuses add together.
func add_stamina_regen_bonus(fraction: float) -> void:
	stamina_regen_multiplier += fraction


## Upgrade: cheaper moves, e.g. 0.25 for 25% less. Reductions multiply, so
## stacking them never brings costs to zero.
func add_stamina_cost_reduction(fraction: float) -> void:
	stamina_cost_multiplier *= clampf(1.0 - fraction, 0.0, 1.0)
	stamina_changed.emit(stamina, max_stamina)  # The HUD's tick marks move.


# --- Debug shortcuts --------------------------------------------------------------

## Whether the test tools are on: the F1-F8 keys and the controller's debug
## controls (scripts/main/game.gd, scripts/world/mob_arena.gd). Always in
## debug builds; in release exports too while the project setting
## catastrophe/debug/test_tools is on (turn it off before shipping).
func test_tools_enabled() -> bool:
	return OS.is_debug_build() or ProjectSettings.get_setting("catastrophe/debug/test_tools", false)


## Debug controls on the controller (View, or F8, toggles them; off to start).
## While they're on, the D-pad, B, X, Y and Right Trigger are debug buttons
## (and stop moving, dashing, scratching and specials: the stick still moves
## and A still jumps), and the test rooms show their control help at the top
## and bottom of the screen.
## The keyboard's F-keys work either way.
var debug_controls := false
signal debug_controls_changed(on: bool)

## Debug toggles (B / F9, X / F10, Y / F11 with the debug controls on). They
## stay on after the debug controls are turned off, for testing with them.
## Freeze: every enemy stops (its AI, movement, animation and touch) where it
## is. God mode: the cat takes no damage. Hitboxes: collision shapes are drawn.
var enemies_frozen := false
var god_mode := false
var show_hitboxes := false
signal debug_toggles_changed
## The controller inputs debug controls take over: action -> events removed.
var _taken_inputs := {}
## Debug shortcuts take priority over custom character bindings.
const _DEBUG_PAD := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT,
		JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER,
		JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK]


func set_debug_controls(on: bool) -> void:
	if on == debug_controls:
		return
	debug_controls = on
	if on:
		for action in InputMap.get_actions():
			if String(action).begins_with("ui_") or String(action).begins_with("nav_"):
				continue
			for ev in InputMap.action_get_events(action):
				if _is_debug_input(ev):
					InputMap.action_erase_event(action, ev)
					_taken_inputs.get_or_add(action, []).append(ev)
	else:
		for action in _taken_inputs:
			for ev in _taken_inputs[action]:
				InputMap.action_add_event(action, ev)
		_taken_inputs.clear()
	debug_controls_changed.emit(on)


func set_enemies_frozen(on: bool) -> void:
	enemies_frozen = on
	for enemy in get_tree().get_nodes_in_group(&"enemies"):
		(enemy as Enemy).apply_freeze()
	debug_toggles_changed.emit()


func set_god_mode(on: bool) -> void:
	god_mode = on
	debug_toggles_changed.emit()


func set_show_hitboxes(on: bool) -> void:
	show_hitboxes = on
	get_tree().debug_collisions_hint = on
	# Shapes draw themselves (or stop) on their next redraw.
	for shape in get_tree().root.find_children("*", "CollisionShape2D", true, false):
		(shape as CanvasItem).queue_redraw()
	for shape in get_tree().root.find_children("*", "CollisionPolygon2D", true, false):
		(shape as CanvasItem).queue_redraw()
	debug_toggles_changed.emit()


## The debug toggles that are on, for the HUD ("" if none).
func debug_toggles_text() -> String:
	var on: Array[String] = []
	if enemies_frozen:
		on.append("ENEMIES FROZEN")
	if god_mode:
		on.append("GOD MODE")
	if show_hitboxes:
		on.append("HITBOXES")
	return "   ".join(on)


func _is_debug_input(ev: InputEvent) -> bool:
	if ev is InputEventJoypadButton:
		return ev.button_index in _DEBUG_PAD
	if ev is InputEventJoypadMotion:
		return ev.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]
	return false


func _unhandled_input(event: InputEvent) -> void:
	if not test_tools_enabled():
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_BACK:
		set_debug_controls(not debug_controls)
		get_viewport().set_input_as_handled()
		return
	if debug_controls and event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_B:
				set_enemies_frozen(not enemies_frozen)
			JOY_BUTTON_X:
				set_god_mode(not god_mode)
			JOY_BUTTON_Y:
				set_show_hitboxes(not show_hitboxes)
			JOY_BUTTON_RIGHT_STICK:
				toggle_all_abilities()
			_:
				return
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_F8:
			set_debug_controls(not debug_controls)
		KEY_F9:
			set_enemies_frozen(not enemies_frozen)
		KEY_F10:
			set_god_mode(not god_mode)
		KEY_F11:
			set_show_hitboxes(not show_hitboxes)
		KEY_F1:
			unlock_all_abilities()
		KEY_F2:
			clear_abilities()
		KEY_F3:
			refill()


## One fractional bonus per source. Setting zero removes it.
func set_scratch_range_modifier(source: StringName, bonus: float) -> void:
	if bonus == 0.0:
		_scratch_modifiers.erase(source)
	else:
		_scratch_modifiers[source] = bonus


func scratch_range_multiplier() -> float:
	var factor := 1.0
	for bonus in _scratch_modifiers.values():
		factor += bonus
	return maxf(0.0, factor)


## How much faster (or slower, below zero) healing beams heal the cat, for
## skills and equipment: one fractional bonus per source, added together (0.5
## is 50% faster). Setting zero removes it.
func set_beam_healing_modifier(source: StringName, bonus: float) -> void:
	if bonus == 0.0:
		_beam_modifiers.erase(source)
	else:
		_beam_modifiers[source] = bonus


func beam_healing_multiplier() -> float:
	var factor := 1.0
	for bonus in _beam_modifiers.values():
		factor += bonus
	return maxf(0.0, factor)


# Appearance belongs to the player across runs, including test rooms.
signal coat_changed

const COATS := [preload("res://resources/sprites/cat_frames.tres"), preload("res://resources/sprites/tuxedo_frames.tres")]
const COAT_PATH := "user://appearance.cfg"
# Stable names are saved per coat. Blue is also the source artwork key.
const EYES := {
	"Blue": [Color("0069aa"), Color("0098dc")],
	"Ice Blue": [Color("368bbb"), Color("8ceaff")],
	"Green": [Color("21834a"), Color("62d96b")],
	"Emerald": [Color("087c68"), Color("20deab")],
	"Amber": [Color("b76311"), Color("ffb52e")],
	"Gold": [Color("c58a18"), Color("ffe45c")],
	"Yellow": [Color("eadc42"), Color("ffff99")],
	"Violet": [Color("7744b5"), Color("c28aff")],
	"Crimson": [Color("a22032"), Color("ff5261")],
}
var coat := 0
var eyes: Array[String] = []
var coat_materials: Array[ShaderMaterial] = []


func _ready() -> void:
	if self != GameState:
		# A local arena fighter needs resource timers only.
		set_process_unhandled_input(false)
		return
	var config := ConfigFile.new()
	config.load(COAT_PATH)
	var saved: Variant = config.get_value("appearance", "coat", 0)
	if saved is int and saved >= 0 and saved < COATS.size():
		coat = saved
	for i in COATS.size():
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/cat_palette.gdshader")
		mat.set_shader_parameter(&"key_dark", EYES.Blue[0])
		mat.set_shader_parameter(&"key_light", EYES.Blue[1])
		coat_materials.append(mat)
		eyes.append("Blue")
		_apply_eyes(i, str(config.get_value("eyes", str(i), "Blue")))


func _apply_eyes(index: int, palette: String) -> void:
	if not EYES.has(palette):
		palette = "Blue"
	eyes[index] = palette
	coat_materials[index].set_shader_parameter(&"eye_dark", EYES[palette][0])
	coat_materials[index].set_shader_parameter(&"eye_light", EYES[palette][1])


func select_eyes(palette: String) -> void:
	if eyes[coat] != palette and EYES.has(palette):
		_apply_eyes(coat, palette)
		_save_appearance()


func select_coat(index: int) -> void:
	if coat == index or index < 0 or index >= COATS.size():
		return
	coat = index
	coat_changed.emit()
	_save_appearance()


func _save_appearance() -> void:
	var config := ConfigFile.new()
	config.set_value("appearance", "coat", coat)
	for i in eyes.size():
		config.set_value("eyes", str(i), eyes[i])
	if config.save(COAT_PATH) != OK:
		push_warning("Could not save cat appearance")
