class_name Game
extends Node
## Root of a play session. Owns the cat and the HUD, which persist while rooms
## are swapped underneath them.
##
## Rooms in the world (WorldData) are linked by portals, openings at their
## edges: when the cat's middle passes out through one, the screen fades
## quickly to black, the room it leads to comes in, and the cat carries on
## from the matching spot in that portal, moving as it was (coming up
## through a floor, it hops onto the ledge beside the opening).

signal room_changed(room_id: String)
## The cat's just come into a room through a portal (placed, not yet moved).
signal entered_through(room_id: String, portal_id: String)

@export var start_room: PackedScene
## The world it's in (WorldData.use). A game gone on with (`resume`) is in
## whichever it was saved in.
@export_enum("story", "test") var world := WorldData.STORY
## With the test tools on, F4 (and LB / RB with the debug controls on) go
## through the test rooms. Off for a game started with New Game: its world
## isn't one of them (the other debug controls still work).
@export var test_rooms := true
## Off (for tests), Exit on the pause map only emits `exited`, rather than
## going back to the title screen.
@export var exit_to_title_scene := true

## The save slot it's played in (Saves), or 0 for one that isn't saved (the
## test rooms); and whether to go on with the run saved there, starting in
## the last cat bed rested in, or begin a new one.
@export var save_slot := 0
@export var resume := false

## Exit picked on the pause map.
signal exited

const TITLE := "res://scenes/main/title.tscn"

const FADE_OUT := 0.12
const FADE_IN := 0.15
## Dying on Hard: the fade to black, and back in, going back to bed.
const DEATH_FADE := 0.3
## How far inside a room's edge the cat appears, coming through a portal.
const ENTRY_INSET := 10.0
## Coming up through a floor: how high it hops (then Player.hop_onto carries
## it across onto the floor beside the opening).
const HOP_HEIGHT := 44.0
## Half the cat's body width (its collision box is 20 px wide).
const HALF_WIDTH := 10.0

var _rt_down := false
## The spawn point the cat comes back to after dying ("Portal<id>" for the
## portal it came in through, or Default); empty for none.
var spawn_point := &""
@onready var sound := GameAudio.new()
var current_room: Room
## The current room's id in the world ("" for a room that isn't in it).
var current_room_id := ""
## Mid-crossing through a portal (the fade), or lying down in a bed.
var crossing := false
## What plays while the cat travels between beds (a TravelScene).
var travel_scene: Script = DreamTravel
var _fade: ColorRect
## The on-screen touch controls (follow the active input on mobile).
var touch: TouchControls

@onready var rooms: Node2D = $World/Rooms
@onready var player: Player = $World/Player
@onready var hud: Hud = $HUD


## Starting in the AI arena (a test build), the cat has every ability.
const ARENA := "res://scenes/rooms/test_arena.tscn"


func _ready() -> void:
	add_child(sound)
	sound.setup(player)
	hud.dialogue.speaking.connect(sound.speaking)
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 90
	add_child(fade_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(_fade)
	var touch_layer := CanvasLayer.new()
	touch_layer.layer = 20  # over the HUD and its map (the pause button shows on it)
	add_child(touch_layer)
	touch = TouchControls.new()
	touch.game = self
	touch_layer.add_child(touch)
	player.respawned.connect(_on_respawned)
	player.died.connect(_on_died)
	player.bed_menu_wanted.connect(open_bed_menu)
	hud.map_screen.game = self
	hud.travel_map.game = self
	hud.quest_banner.game = self
	hud.lesson.game = self
	hud.card.left.connect(exit_to_title)
	hud.bed_menu.closed.connect(close_bed_menu)
	hud.bed_menu.travel_chosen.connect(_open_travel_map)
	hud.travel_map.closed.connect(_close_travel_map)
	hud.travel_map.travel_confirmed.connect(travel)
	hud.map_screen.continue_chosen.connect(func() -> void: set_paused(false))
	hud.map_screen.exit_chosen.connect(exit_to_title)
	WorldData.use(world)
	GameState.new_game()
	hud.notes.clear()
	if start_room and start_room.resource_path == ARENA and GameState.test_tools_enabled():
		GameState.unlock_all_abilities()
	Saves.slot = 0
	if save_slot > 0 and resume and Saves.resume(save_slot):
		start_room = load(WorldData.START[WorldData.world])
		go_to_bed()
		return
	load_room(start_room)
	if save_slot > 0:
		Saves.begin(save_slot)
		Saves.save_now()


func load_room(room_scene: PackedScene, spawn_name: StringName = &"Default") -> void:
	_swap_room(room_scene)
	player.place_at(current_room.get_spawn(spawn_name))
	_use_spawn(spawn_name, player.global_position)


## Puts a room in place of the current one (the cat stays where it is).
func _swap_room(room_scene: PackedScene) -> void:
	hud.caption.clear()
	if current_room:
		# Out of the world at once: freed only at the end of the frame, its
		# bodies would still be there and shove the new room's (re-entering
		# the same room puts everything in the same places).
		rooms.remove_child(current_room)
		current_room.queue_free()
	current_room = room_scene.instantiate()
	current_room_id = current_room.room_id
	if current_room_id == "":
		current_room_id = room_scene.resource_path.get_file().get_basename()
	if not WorldData.has_room(current_room_id):
		current_room_id = ""
	_leave_out_beaten()
	rooms.add_child(current_room)
	sound.enter(current_room)
	player.camera.limit_smoothed = false
	player.set_camera_limits(current_room.get_bounds())
	for bed in current_room.find_children("*", "CatBed", true, false):
		(bed as CatBed).rest_wanted.connect(rest)
	for npc in current_room.find_children("*", "Npc", true, false):
		(npc as Npc).talk_wanted.connect(talk)
	for ambush in current_room.find_children("*", "Ambush", true, false):
		_watch(ambush as Ambush)
	hud.set_hint(current_room.hud_hint)  # shown with the debug controls on
	GameState.visit_room(current_room_id)
	Quests.enter_room(current_room_id)
	room_changed.emit(current_room_id)


## An ambush, as it goes: what's said of it, how it sounds, and the view held to
## where it's fought.
func _watch(ambush: Ambush) -> void:
	ambush.started.connect(func() -> void:
			hud.caption.put("That's the way out, shut. Something's coming.")
			player.camera.limit_smoothed = true
			player.set_camera_limits(ambush.view(current_room.get_bounds())))
	ambush.shut.connect(sound.play.bind("impact"))
	ambush.wave_coming.connect(func(number: int, of: int) -> void:
			sound.play("warning")
			hud.notes.add("Wave %d of %d" % [number, of]))
	ambush.called_off.connect(func() -> void: player.set_camera_limits(current_room.get_bounds()))
	ambush.cleared.connect(func() -> void:
			sound.play("complete")
			hud.caption.put("That's the last of them.")
			player.set_camera_limits(current_room.get_bounds()))


## In the world, enemies beaten since the cat last rested aren't there when
## their room's entered again (GameState.beat_enemy); the rest are noted as
## they're beaten. Only the ones placed in the room count, not any that
## others call up or turn into. The test rooms have no beds to bring them
## back, so there they always come back.
func _leave_out_beaten() -> void:
	if current_room_id == "":
		return
	var id := current_room_id
	for enemy: Enemy in current_room.find_children("*", "Enemy", true, false):
		var enemy_name := String(current_room.get_path_to(enemy))
		var foe: String = (enemy as BestiaryEnemy).foe_id if enemy is BestiaryEnemy else ""
		if GameState.is_enemy_beaten(id, enemy_name) or (foe != "" and GameState.has_world_flag(Quests.FOE_FLAG + foe)):
			enemy.free()  # it's not in the tree yet
		else:
			enemy.defeated.connect(GameState.beat_enemy.bind(id, enemy_name))
			if enemy is BestiaryEnemy:
				enemy.defeated.connect(func() -> void: Quests.beat((enemy as BestiaryEnemy).creature_id, foe,
						{"room": id, "rank": enemy.rank, "move": enemy.struck_by}))


## A conversation with an NPC, the game held still (the DialogueBox).
func talk(npc: Npc) -> void:
	if crossing or get_tree().paused:
		return
	var what := Talks.pick(npc.npc_id)
	if what.is_empty():
		npc.pop("...")
		return
	sound.conversation(npc.npc_id)
	hud.dialogue.open(npc, player, what)


func _physics_process(delta: float) -> void:
	if crossing or get_tree().paused or current_room == null or current_room_id == "":
		return
	GameState.room_seconds[current_room_id] = GameState.room_seconds.get(current_room_id, 0.0) + delta
	if player.is_out_of_play():
		return
	if _is_time_to_go():
		_throw_out()
		return
	if _is_time_to_stop():
		_stop_here()
		return
	if _is_time_to_think():
		var thought := Quests.thought()
		_settled = 0.0
		hud.dialogue.think(player, thought.id, thought.lines)
		return
	var exit := _portal_exit()
	if not exit.is_empty():
		_cross(exit)


## The cat says what it thinks of a quest to itself (Quests.thought), once
## it's stood still on the ground a moment and there's nothing else going on.
const THINKS_AFTER := 0.7
var _settled := 0.0


func _is_time_to_think() -> bool:
	if hud.quest_banner.is_busy() or not player.is_on_floor() or player.state != Player.State.NORMAL or Quests.thought().is_empty():
		_settled = 0.0
		return false
	_settled += get_physics_process_delta_time()
	return _settled >= THINKS_AFTER


## The introduction's end, in the story: once Biscuit's been asked what's
## next (milestone THROWN_OUT) and there's nothing more to be said about it, he
## barks, and the cat's caught, and put out in the yard. It's noted as done by a world flag,
## so a game saved in between goes on to it when it's loaded.
const THROWN_OUT := "thrown_out"
const THROWN_FLAG := "scene:thrown_out"
const YARD := "alley_yard"
var _aftermath := 0.0


func _is_time_to_go() -> bool:
	if not Quests.milestones.has(THROWN_OUT) or GameState.has_world_flag(THROWN_FLAG) or not WorldData.has_room(YARD):
		_aftermath = 0.0
		return false
	if hud.quest_banner.is_busy():
		return false
	_aftermath += get_physics_process_delta_time()
	return _aftermath >= 0.25 and player.is_on_floor()


func _throw_out() -> void:
	sound.thrown_out()
	crossing = true
	get_tree().paused = true
	hud.notes.clear()
	var layer := CanvasLayer.new()
	layer.layer = 80
	add_child(layer)
	var scene := ThrownOut.new()
	layer.add_child(scene)
	await scene.covered
	# It's outside from now on, saved game and all: the box in the yard's
	# where it wakes.
	GameState.set_world_flag(THROWN_FLAG)
	GameState.find_bed(YARD)
	GameState.current_bed = YARD
	GameState.refill()
	load_room(load(WorldData.room(YARD).scene))
	Saves.save_now()
	await get_tree().process_frame
	scene.lift()
	await scene.finished
	layer.queue_free()
	get_tree().paused = false
	crossing = false


## As far as Act 1 goes for now (docs/design/act-1-tasks.md): once the cat's met
## the three in the dead end, a card says so, with how long each room of the alley
## took, for working out how big the act should be. Once only.
const MET_EYES := "met_eyes"
const STOP_FLAG := "scene:act1_pilot"
const ALLEY := ["alley_yard", "alley_bins", "alley_row", "alley_tenements", "alley_dead_end"]
var _stopping := 0.0


func _is_time_to_stop() -> bool:
	if not Quests.milestones.has(MET_EYES) or GameState.has_world_flag(STOP_FLAG):
		_stopping = 0.0
		return false
	if hud.quest_banner.is_busy() or hud.caption.current() != "":
		return false
	_stopping += get_physics_process_delta_time()
	return _stopping >= 0.5 and player.is_on_floor()


func _stop_here() -> void:
	GameState.set_world_flag(STOP_FLAG)
	Saves.save_now()
	var total := 0.0
	var each := PackedStringArray()
	for id: String in ALLEY:
		var spent: float = GameState.room_seconds.get(id, 0.0)
		total += spent
		each.append("%s %s" % [WorldData.room(id).name, clock(spent)])
	hud.card.open("TO BE CONTINUED", PackedStringArray(["That's as far as the alley goes, for now. It took %s." % clock(total),
			"   ".join(each.slice(0, 3)), "   ".join(each.slice(3))]), "Look round some more")


## Seconds as minutes and seconds: 2:05.
static func clock(seconds: float) -> String:
	var s := roundi(seconds)
	return "%d:%02d" % [s / 60, s % 60]


## The portal the cat's passing out through, if any: {side, portal, along}
## (`along`: how far along the opening the cat is, in px from its start).
func _portal_exit() -> Dictionary:
	var bounds := current_room.get_bounds()
	var middle := player.global_position + Vector2(0.0, -Player.BODY_HEIGHT / 2.0) - bounds.position
	var side := ""
	if middle.x > bounds.size.x:
		side = "E"
	elif middle.x < 0.0:
		side = "W"
	elif middle.y > bounds.size.y:
		side = "S"
	elif middle.y < 0.0:
		side = "N"
	else:
		return {}
	var tile := WorldData.TILE
	var along_px: float = middle.y if side in ["W", "E"] else middle.x
	var portal := WorldData.portal_at(current_room_id, side, along_px / tile)
	if portal == "" or WorldData.target(current_room_id, portal).is_empty():
		return {}
	var p: Dictionary = WorldData.portals(current_room_id)[portal]
	# For the sides, how far down the opening the cat's feet are.
	var feet := player.global_position - bounds.position
	var along: float = (feet.y if side in ["W", "E"] else feet.x) - float(p.start) * tile
	return {"side": side, "portal": portal, "along": along}


## Through a portal: fade out, the next room in, the cat placed, fade in.
func _cross(exit: Dictionary) -> void:
	crossing = true
	var to := WorldData.target(current_room_id, exit.portal)
	var vel := player.velocity
	var was_paused := get_tree().paused
	get_tree().paused = true
	var out := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	out.tween_property(_fade, ^"color:a", 1.0, FADE_OUT)
	await out.finished
	var room_info := WorldData.room(to[0])
	_swap_room(load(room_info.scene))
	_enter(exit, to[1], vel)
	entered_through.emit(current_room_id, to[1])
	var back := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	back.tween_property(_fade, ^"color:a", 0.0, FADE_IN)
	get_tree().paused = was_paused
	await back.finished
	crossing = false


## Puts the cat just inside portal `portal_id` of the room now in place, at
## the spot matching where it left (`exit.along`), moving as it was, turned
## to suit the side it comes in by.
func _enter(exit: Dictionary, portal_id: String, vel: Vector2) -> void:
	var tile := WorldData.TILE
	var bounds := current_room.get_bounds()
	var q: Dictionary = WorldData.portals(current_room_id)[portal_id]
	var lo: float = q.start * tile
	var hi: float = (q.start + q.length) * tile
	var outward := {"N": Vector2.UP, "S": Vector2.DOWN, "W": Vector2.LEFT, "E": Vector2.RIGHT}
	var out_dir: Vector2 = outward[exit.side]
	var in_dir: Vector2 = -outward[q.side]
	# The velocity, turned from the way it left to the way it comes in.
	var ahead := vel.dot(out_dir)
	var aside := vel - out_dir * ahead
	vel = in_dir * maxf(ahead, 0.0) + aside.rotated(out_dir.angle_to(in_dir))
	var along: float = exit.along
	var pos := Vector2.ZERO
	var hold := 0.0
	var hop_x := NAN
	var hop_floor := 0.0
	match q.side:
		"W", "E":
			var x := ENTRY_INSET if q.side == "W" else bounds.size.x - ENTRY_INSET
			if exit.side in ["N", "S"]:
				along = (hi - lo) / 2.0 + Player.BODY_HEIGHT / 2.0  # from above or below: the middle
			var feet := clampf(lo + along, lo + Player.BODY_HEIGHT + 1.0, hi - 1.0)
			pos = Vector2(x, feet)
		"N":
			var x := clampf(lo + along if exit.side in ["N", "S"] else (lo + hi) / 2.0, lo + 6.0, hi - 6.0)
			pos = Vector2(x, Player.BODY_HEIGHT + ENTRY_INSET)
		"S":
			# Wholly inside the opening (so it can't catch on the floor's edge).
			var inset := minf(HALF_WIDTH + 1.0, (hi - lo) / 2.0)
			var x := clampf(lo + along if exit.side in ["N", "S"] else (lo + hi) / 2.0, lo + inset, hi - inset)
			pos = Vector2(x, bounds.size.y - 2.0)
			# Hop up and over onto the floor beside the opening: the side it's
			# heading for, or else the nearer one; straight up until its feet
			# clear the floor, then across (Player.hop_onto). A cracked floor
			# over the opening is out of the way for good.
			for crack in current_room.find_children("*", "CrackedFloor", true, false):
				(crack as CrackedFloor).clear_over(bounds.position.x + lo, bounds.position.x + hi)
			var thick := _floor_thickness(q)
			vel.y = minf(vel.y, player.jump_velocity_for(HOP_HEIGHT + (thick - 1) * tile))
			hop_floor = bounds.end.y - thick * tile
			var dir := signf(vel.x) if absf(vel.x) > 40.0 else (-1.0 if x - lo < hi - x else 1.0)
			hop_x = (lo - HALF_WIDTH - 4.0) if dir < 0.0 else (hi + HALF_WIDTH + 4.0)
			vel.x = 0.0
	player.enter_at(bounds.position + pos, vel, hold)
	if not is_nan(hop_x):
		player.hop_onto(bounds.position.x + hop_x, hop_floor)
	# Dying here brings the cat back by the portal it came in through (its
	# spawn point, worked out by the baker), but on Hard.
	var spawn := StringName("Portal" + portal_id)
	if not current_room.has_spawn(spawn):
		spawn = &"Default"
	_use_spawn(spawn, bounds.position + pos)


## How many tiles thick the floor is beside an opening in it.
func _floor_thickness(portal: Dictionary) -> int:
	var terrain := current_room.terrain
	var bottom := current_room.size_tiles.y - 1
	var most := 1
	for x: int in [int(portal.start) - 1, int(portal.start + portal.length)]:
		var n := 0
		while n < 6 and terrain.get_cell_source_id(Vector2i(x, bottom - n)) != -1:
			n += 1
		most = maxi(most, n)
	return most


## Where the cat comes back after dying: the room's spawn point `spawn_name`
## (or `fallback`, without one).
func _use_spawn(spawn_name: StringName, fallback: Vector2) -> void:
	spawn_point = spawn_name if current_room.has_spawn(spawn_name) else &""
	player.spawn_position = current_room.get_spawn(spawn_name) if spawn_point != &"" else fallback


## The cat rests in a bed: it curls up, then behind a quick fade it's
## refilled, every room's enemies come back and the game's saved.
## It sleeps on until something's pressed.
func rest(bed: CatBed) -> void:
	if crossing or not player.can_rest():
		return
	crossing = true  # no pausing or leaving meanwhile
	sound.play("curl")
	player.rest_at(bed.global_position)
	while not player.is_asleep():
		await get_tree().physics_frame
	get_tree().paused = true
	await _fade_to(1.0, FADE_OUT)
	GameState.use_bed(current_room_id)
	GameState.refill()
	GameState.revive_enemies()
	_swap_room(load(current_room.scene_file_path))
	bed = _bed()
	player.rest_at(bed.global_position, true)
	if Saves.slot > 0:
		var saved := Saves.save_now()
		if saved:
			sound.play("save")
		hud.say("Game saved" if saved else "Couldn't save the game")
	bed.shine()
	get_tree().paused = false
	await _fade_to(0.0, FADE_IN)
	crossing = false


## The menu beside the cat, asleep in a bed; the game's held still.
func open_bed_menu() -> void:
	if crossing or get_tree().paused or not player.is_asleep() or _bed() == null:
		return
	get_tree().paused = true
	_bed().hush()
	hud.bed_menu.open(_on_screen(_bed().global_position), current_room_id)


## Back to the cat, which sleeps on.
func close_bed_menu() -> void:
	hud.bed_menu.close()
	get_tree().paused = false
	player.stay_asleep()


func _open_travel_map() -> void:
	hud.bed_menu.hide()
	hud.travel_map.open()


func _close_travel_map() -> void:
	hud.travel_map.close()
	hud.bed_menu.open(_on_screen(_bed().global_position), current_room_id)


## Whether the bed's menu or its map is up.
func in_bed_menu() -> bool:
	return hud.bed_menu.visible or hud.travel_map.visible


func _on_screen(at: Vector2) -> Vector2:
	return player.get_canvas_transform() * at


## Off to the bed in room `to`, asleep: it's as good as resting there (the
## cat refilled, every room's enemies back, the game saved, and on Hard it's
## where dying goes back to).
func travel(to: String) -> void:
	if crossing or not GameState.travel_beds(current_room_id).has(to):
		return
	crossing = true
	get_tree().paused = true
	_bed().hush()
	var layer := CanvasLayer.new()
	layer.layer = 80
	add_child(layer)
	var scene: TravelScene = travel_scene.new()
	scene.from_id = current_room_id
	scene.to_id = to
	scene.from_at = _on_screen(_bed().global_position)
	scene.to_at = scene.from_at
	scene.facing = float(player.facing)
	scene.player = player
	layer.add_child(scene)
	hud.travel_map.close()
	await scene.covered
	GameState.use_bed(to)
	GameState.refill()
	GameState.revive_enemies()
	_swap_room(load(WorldData.room(to).scene))
	var bed := _bed()
	_use_spawn(&"Bed", bed.global_position)
	player.rest_at(bed.global_position, true)
	await get_tree().process_frame
	await get_tree().process_frame
	scene.arrive(_on_screen(bed.global_position))
	await scene.finished
	layer.queue_free()
	player.show()
	if Saves.slot > 0:
		var saved := Saves.save_now()
		if saved:
			sound.play("save")
		hud.say("Game saved" if saved else "Couldn't save the game")
	bed.shine()
	get_tree().paused = false
	player.stay_asleep()
	crossing = false


## Puts the cat, asleep, in the last bed it rested in (a saved game's start,
## and after dying on Hard), every room's enemies back; or, if it hasn't
## rested in one yet, where the game started.
func go_to_bed() -> void:
	GameState.revive_enemies()
	var id := GameState.current_bed
	if id == "":
		load_room(start_room)
		return
	_swap_room(load(WorldData.room(id).scene))
	var bed := _bed()
	if bed == null:  # (the world file's out of step with the room)
		load_room(start_room)
		return
	_use_spawn(&"Bed", bed.global_position)
	player.rest_at(bed.global_position, true)


func _bed() -> CatBed:
	var beds := current_room.find_children("*", "CatBed", true, false)
	return beds[0] as CatBed if beds else null


func _fade_to(alpha: float, seconds: float) -> void:
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_fade, ^"color:a", alpha, seconds)
	await tween.finished


## Whether dying now goes back to bed: on Hard, in the world (the test rooms
## have no way back to one).
func _dying_goes_to_bed() -> bool:
	return GameState.returns_to_bed_on_death() and current_room_id != ""


## On Hard, the screen fades to black as the cat's about to go back to bed.
func _on_died() -> void:
	if _dying_goes_to_bed():
		var out := create_tween()
		out.tween_interval(player.death_respawn_delay - DEATH_FADE - 0.05)
		out.tween_property(_fade, ^"color:a", 1.0, DEATH_FADE)


## The cat's back after dying. On Hard it's in the last bed it rested in. On
## Normal it's by the portal it came in through and the room starts afresh
## (GameState.resets_room_on_death), its enemies back; on Easy the room
## stays as it was.
func _on_respawned() -> void:
	if current_room == null or not GameState.resets_room_on_death():
		return
	if _dying_goes_to_bed():
		go_to_bed()
		_fade.color.a = 1.0
		create_tween().tween_property(_fade, ^"color:a", 0.0, DEATH_FADE)
		return
	var at := player.spawn_position
	GameState.revive_enemies(current_room_id)
	_swap_room(load(current_room.scene_file_path))
	if spawn_point != &"":
		at = current_room.get_spawn(spawn_point)
	player.spawn_position = at
	player.place_at(at)


func _unhandled_input(event: InputEvent) -> void:
	if crossing or hud.banner.showing or hud.quest_banner.showing or hud.dialogue.showing or hud.card.showing or in_bed_menu():
		return
	if GameState.test_tools_enabled() and not get_tree().paused and _quest_debug(event):
		get_viewport().set_input_as_handled()
		return
	if GameState.test_tools_enabled() and not get_tree().paused:
		var step := _test_room_step(event) if test_rooms else 0
		if step != 0:
			_cycle_test_room(step)
			get_viewport().set_input_as_handled()
			return
		# Debug controls: Right Trigger defeats every enemy in the room and
		# refills the cat (once per pull).
		if GameState.debug_controls and event is InputEventJoypadMotion and event.axis == JOY_AXIS_TRIGGER_RIGHT:
			if event.axis_value > 0.6 and not _rt_down:
				_rt_down = true
				clear_enemies()
				GameState.refill()
				get_viewport().set_input_as_handled()
			elif event.axis_value < 0.3:
				_rt_down = false
			return
	var toggle := Bindings.pressed(event, "nav_back") if get_tree().paused else Bindings.pressed(event, "pause")
	if toggle or (event is InputEventAction and event.is_action_pressed(&"pause")):
		set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()


## Paused, the map shows (with Continue and Exit); unpaused, it goes.
func set_paused(paused: bool) -> void:
	get_tree().paused = paused
	hud.set_paused(paused)


## Back to the title screen (Exit on the pause map).
func exit_to_title() -> void:
	set_paused(false)
	Saves.end()
	exited.emit()
	if exit_to_title_scene:
		get_tree().change_scene_to_file(TITLE)


## With the test tools on (GameState.test_tools_enabled: debug builds, and
## release builds while catastrophe/debug/test_tools is set): F4 goes to the
## next test room, Shift+F4 to the previous one (the AI arena, the house
## mechanics room, then one art room per zone); with the debug controls on
## (View), RB and LB do too.
## Rooms that haven't been baked are skipped.
const TEST_ROOMS := [
	"res://scenes/rooms/test_arena.tscn",
	"res://scenes/rooms/test_room.tscn",
	"res://scenes/rooms/test_alley.tscn",
	"res://scenes/rooms/test_basement.tscn",
	"res://scenes/rooms/test_sewer.tscn",
	"res://scenes/rooms/test_barn.tscn",
	"res://scenes/rooms/test_rooftop.tscn",
	"res://scenes/rooms/test_park.tscn",
	"res://scenes/rooms/test_dark_forest.tscn",
]


## +1 (next test room), -1 (previous) or 0 for an input event.
static func _test_room_step(event: InputEvent) -> int:
	if GameState.debug_controls and event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_RIGHT_SHOULDER:
				return 1
			JOY_BUTTON_LEFT_SHOULDER:
				return -1
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F4:
		return -1 if event.shift_pressed else 1
	return 0


## Quests' debug controls, in the world's rooms: F6 / Shift+F6 (or, with the
## debug controls on, D-pad right / left) picks the next / previous quest, F5
## (D-pad up) starts it, does what its step asks or hands it in, and F7
## (D-pad down) forgets it. (The AI arena has other uses for them.)
func _quest_debug(event: InputEvent) -> bool:
	if current_room_id == "":
		return false
	var what := ""
	if GameState.debug_controls and event is InputEventJoypadButton and event.pressed:
		what = {JOY_BUTTON_DPAD_UP: "step", JOY_BUTTON_DPAD_DOWN: "reset", JOY_BUTTON_DPAD_RIGHT: "next", JOY_BUTTON_DPAD_LEFT: "previous"}.get(event.button_index, "")
	elif event is InputEventKey and event.pressed and not event.echo:
		what = {KEY_F5: "step", KEY_F6: "previous" if event.shift_pressed else "next", KEY_F7: "reset"}.get(event.physical_keycode, "")
	match what:
		"":
			return false
		"step":
			Quests.debug_step()
		"reset":
			Quests.debug_reset()
		"next", "previous":
			Quests.debug_pick(1 if what == "next" else -1)
	hud.notes.clear()
	hud.say(Quests.debug_text())
	return true


## Defeats every enemy in the room (even ones that can't be hurt).
func clear_enemies() -> void:
	if current_room == null:
		return
	for enemy in current_room.find_children("*", "Enemy", true, false):
		if not enemy.dead:
			enemy._die()


func _cycle_test_room(step: int) -> void:
	var current := TEST_ROOMS.find(current_room.scene_file_path) if current_room else -1
	for i in range(1, TEST_ROOMS.size() + 1):
		var next: String = TEST_ROOMS[posmod(current + i * step, TEST_ROOMS.size())]
		if ResourceLoader.exists(next):
			load_room(load(next))
			return
