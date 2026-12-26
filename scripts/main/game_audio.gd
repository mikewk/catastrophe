class_name GameAudio
extends Node
## Lives with a play session, not a room. Only House has a score and
## surface library so far. Shared actions work throughout the world.

signal cue_played(key: String)

const THEMES := {
	"normal": preload("res://assets/audio/music/house_normal.ogg"),
	"tense": preload("res://assets/audio/music/house_tense.ogg"),
	"energetic": preload("res://assets/audio/music/house_energetic.ogg"),
	"room": preload("res://assets/audio/sfx/house_room.ogg"),
}
# One-shot levels. Keep repeated paws well below combat cues.
const LEVELS := {
	"walk_wood": -21.0, "run_wood": -19.0,
	"walk_stone": -26.0, "run_stone": -23.0,
	"walk_carpet": -25.0, "run_carpet": -22.0,
	"jump": -11.0, "land": -11.0, "hit": -10.0,
	"scratch_side": -12.0, "scratch_up": -12.0, "scratch_down": -12.0,
	"snore": -21.0, "grunt": -15.0, "grumble": -17.0, "bark": -14.0,
	"alarm": -13.0, "babble": -16.0,
	"scurry": -20.0, "squeak": -17.0, "warning": -12.0, "defeat": -13.0,
	"ball": -13.0, "plush": -15.0, "feather": -13.0, "pickup": -14.0,
	"spin": -12.0, "pounce": -13.0, "impact": -10.0, "dash": -12.0,
	"chest": -11.0, "rung": -21.0, "creak": -22.0,
	"accepted": -14.0, "objective": -17.0, "complete": -13.0, "heart": -12.0,
	"curl": -16.0, "purr": -19.0, "yawn": -16.0, "save": -13.0,
	"hurt": -14.0, "vase": -8.0, "meow": -14.0,
}
## The scratches and the Spin: what each can sound like, four takes of each.
## Every swing picks a take at random, never the last one again, and moves its
## pitch and volume about.
const VARIED := {
	"scratch_side": ["scratch/side_soft", "scratch/side_clawed", "scratch/side_slow"],
	"scratch_up": ["scratch/up_shwip"],
	"scratch_down": ["scratch/down_halfway"],
	"spin": ["spin/whirl", "spin/ring"],
}
const TAKES := 4
const VARY_PITCH := 1.12  # up to 12% either way
const VARY_VOLUME := 3.5  # dB, either way
const VOICES := ["hurt", "meow", "snore", "grunt", "grumble", "bark", "alarm",
	"babble", "squeak", "warning", "defeat", "purr", "yawn"]
const HOUSE := preload("res://resources/tilesets/house_tileset.tres")

var theme := ""
var _cat: Player
var _sprite: AnimatedSprite2D
var _structure: TileMapLayer
var _surfaces := {}
var _loops := {}
var _effects := {}
var _pitched := {}
# Accelerated headless tests have no audio device to drain playing streams.
var _silent := AudioServer.get_driver_name() == "Dummy"
var _dog: Npc
var _rat: BestiaryEnemy
var _snore_in := 0.0
var _scurry_in := 0.0
var _creak_in := 0.0
var _reply := ""
var _voice_in := 0.0
var _purring := false
var _notice := ""
var _notice_in := 0.0
var _random := RandomNumberGenerator.new()


func setup(cat: Player) -> void:
	# Dialogue and the eviction scene pause the tree.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cat = cat
	_sprite = cat.get_node("Visual/Sprite")
	var tiles: Dictionary = HOUSE.get_meta(&"tiles")
	for key: String in tiles:
		if key.begins_with("Carpet_"):
			_surfaces[tiles[key]] = "carpet"
		elif key.begins_with("Quarry_"):
			_surfaces[tiles[key]] = "stone"
	for key: String in THEMES:
		var loop := AudioStreamPlayer.new()
		loop.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		loop.bus = "Ambience" if key == "room" else "Music"
		loop.stream = THEMES[key]
		loop.volume_linear = 0.0
		add_child(loop)
		_loops[key] = loop
	for key: String in LEVELS:
		var effect := AudioStreamPlayer.new()
		effect.stream = _varied(key) if key in VARIED else load("res://assets/audio/sfx/%s.wav" % key)
		effect.bus = "Voices" if key in VOICES else "Effects"
		# Web samples can go silent on custom buses. Mix every cue like the score.
		effect.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		effect.volume_db = LEVELS[key]
		effect.max_polyphony = 2
		add_child(effect)
		_effects[key] = effect
	# Separate players keep a double jump from retuning the first jump's tail.
	for key in ["jump", "land"]:
		var main: AudioStreamPlayer = _effects[key]
		_pitched[key] = [main]
		for semitones in [-1, 1]:
			var variant := main.duplicate() as AudioStreamPlayer
			variant.pitch_scale = pow(2.0, semitones / 12.0)
			add_child(variant)
			_pitched[key].append(variant)
	_sprite.frame_changed.connect(_step)
	cat.jumped.connect(play.bind("jump"))
	cat.landed.connect(_land)
	cat.stats.damaged.connect(play.bind("hurt"))
	cat.scratch_started.connect(func(dir: Player.ScratchDir) -> void: play(["scratch_side", "scratch_up", "scratch_down"][dir]))
	cat.scratch_hitbox.hit_landed.connect(_hit)
	cat.state_entered.connect(_action)
	cat.woke.connect(play.bind("yawn"))
	cat.stats.heart_added.connect(play.bind("heart"))
	Quests.item_gained.connect(_pickup)
	Quests.started.connect(func(_id: String) -> void: _notify("accepted"))
	Quests.progressed.connect(func(_id: String, _goal: Dictionary) -> void: _notify("objective"))
	Quests.completed.connect(func(_id: String, _gains: Array) -> void: _notify("complete"))


func _varied(key: String) -> AudioStreamRandomizer:
	var takes := AudioStreamRandomizer.new()
	takes.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	takes.random_pitch = VARY_PITCH
	takes.random_volume_offset_db = VARY_VOLUME
	for sound: String in VARIED[key]:
		for take in TAKES:
			takes.add_stream(-1, load("res://assets/audio/sfx/%s_%d.wav" % [sound, take + 1]))
	return takes


func enter(room: Room) -> void:
	_reply = ""
	_dog = null
	_rat = null
	_snore_in = 0.5
	_scurry_in = 0.0
	_creak_in = 2.0
	for key in ["alarm", "snore", "scurry", "warning", "grumble", "babble"]:
		_effects[key].stop()
	for npc: Npc in room.find_children("*", "Npc", true, false):
		if npc.npc_id == "biscuit":
			_dog = npc
	_structure = room.get_node_or_null("Structure")
	var in_house := _structure != null and _structure.tile_set == HOUSE
	theme = "normal" if in_house else ""
	if room.room_id == "house_kitchen" and in_house:
		for enemy: Enemy in room.find_children("*", "Enemy", true, false):
			if enemy is BestiaryEnemy and enemy.foe_id == "crumbs":
				theme = "tense"
				_rat = enemy
				enemy.defeated.connect(_calm)
				if _rat.ai is RatAI:
					(_rat.ai as RatAI).rushing.connect(play.bind("warning"))
	for object: Breakable in room.find_children("*", "Breakable", true, false):
		object.smashed.connect(_smash)


func _calm() -> void:
	_rat = null
	_effects.warning.stop()
	play("defeat")
	if theme == "tense":
		theme = "normal"


func thrown_out() -> void:
	theme = "energetic"
	play("alarm")


func _action(state: Player.State) -> void:
	match state:
		Player.State.SPIN: play("spin")
		Player.State.DASH_ATTACK: play("dash")
		Player.State.POUNCE: play("pounce")
		Player.State.POUNCE_LAND: play("impact")


func _pickup(id: String) -> void:
	match id:
		"toy_ball": play("ball")
		"toy_feather": play("feather")
		"squashy_bear", "squashy_penguin", "squashy_duck": play("plush")
		_: play("pickup")


# Item and quest signals can arrive in the same frame. Leave space after
# the pickup, and let completion replace an individual progress tick.
func _notify(key: String) -> void:
	if _notice == "complete" or (_notice == "accepted" and key == "objective"):
		return
	_notice = key
	_notice_in = 0.65 if key == "complete" else 0.32


func conversation(id: String) -> void:
	play("meow")
	_voice_in = 0.7
	_reply = ""
	if id == "biscuit":
		_effects.snore.stop()
		_snore_in = 4.0
		_reply = "grunt"
	elif id == "maggie":
		_reply = "babble"


func speaking(id: String, mood: String) -> void:
	if _voice_in > 0.0:
		return
	if id == "biscuit":
		play("bark" if mood == "happy" else "grumble")
	elif id == "maggie":
		play("babble")
	_voice_in = 2.2


func _physics_process(delta: float) -> void:
	# Dialogue and quest banners freeze the world, but their cues continue.
	_voice_in -= delta
	if _reply != "" and _voice_in <= 0.0:
		play(_reply)
		_reply = ""
		_voice_in = 1.5
	if _notice != "":
		_notice_in -= delta
		if _notice_in <= 0.0:
			play(_notice)
			_notice = ""
	if _cat.is_asleep() != _purring:
		_purring = _cat.is_asleep()
		if _purring:
			play("purr")
		else:
			_effects.purr.stop()
	if get_tree().paused:
		return
	_creak_in -= delta
	_snore_in -= delta
	_scurry_in -= delta
	if is_instance_valid(_dog) and _dog.visible and not _dog.talking and _snore_in <= 0.0:
		if _dog.global_position.distance_to(_cat.global_position) < 270:
			play("snore")
			_snore_in = _random.randf_range(7.0, 11.0)
	if is_instance_valid(_rat) and _scurry_in <= 0.0 and absf(_rat.velocity.x) > 15.0:
		if _rat.global_position.distance_to(_cat.global_position) < 275:
			play("scurry")
			_scurry_in = 1.5


func _process(delta: float) -> void:
	if _silent:
		return
	# Keep the same player across doors. Crossfade only on a change of cue.
	var duck := 0.4 if get_tree().paused and theme != "energetic" else 1.0
	for key: String in _loops:
		var loop: AudioStreamPlayer = _loops[key]
		var active := key == theme or (key == "room" and theme != "")
		if not active and not loop.playing:
			continue
		if active and not loop.playing:
			loop.play()
		var gain := 0.11 if key == "room" else 0.46
		var target := gain * duck if active else 0.0
		loop.volume_linear = move_toward(loop.volume_linear, target, delta * gain * 1.6)
		if not active and loop.volume_linear < 0.0001:
			loop.stop()


# Ten equally likely rolls. Eight use the original, one lower and one higher.
func _pitch_player(key: String, roll: int) -> AudioStreamPlayer:
	return _pitched[key][0 if roll < 8 else roll - 7]


func play(key: String, gain := 1.0) -> void:
	var effect: AudioStreamPlayer = _effects[key]
	if key in _pitched:
		effect = _pitch_player(key, _random.randi_range(0, 9))
		effect.volume_db = LEVELS[key] + linear_to_db(gain)
	elif not key in VARIED:  # those see to it themselves
		effect.pitch_scale = _random.randf_range(0.95, 1.05)
	if not _silent:
		effect.play()
	cue_played.emit(key)


func _hit(target: Node) -> void:
	if target is Hurtbox and target.get_parent() is Enemy:
		play("hit")
		if target.get_parent() == _rat:
			play("squeak")


func _smash(art: String) -> void:
	if art in ["vase_blue", "vase_green", "urn", "teapot"]:
		play("vase")
	elif art == "crates":
		play("chest")


func surface() -> String:
	if theme.is_empty():
		return ""
	for i in _cat.get_slide_collision_count():
		var contact := _cat.get_slide_collision(i)
		if contact.get_normal().y < -0.7 and contact.get_collider() is PropTop:
			var prop := String(contact.get_collider().get_parent().name)
			return "carpet" if prop.begins_with("Sofa") or prop.begins_with("Armchair") else "wood"
	var feet := _structure.to_local(_cat.global_position + Vector2.DOWN * 2.0)
	var cell := _structure.local_to_map(feet)
	return _surfaces.get(_structure.get_cell_atlas_coords(cell), "wood")


func _step() -> void:
	var gait := _sprite.animation
	if gait == &"ladder_climb":
		var half := _sprite.sprite_frames.get_frame_count(gait) >> 1
		if absf(_cat.velocity.y) > 1 and _sprite.frame in [1, half + 1]:
			play("rung")
		return
	if theme.is_empty() or gait not in [&"walk", &"run"] or not _cat.is_on_floor():
		return
	if absf(_cat.velocity.x) < 10.0 or _cat.is_pushing_wall():
		return
	if _sprite.frame in [1, 1 + (_sprite.sprite_frames.get_frame_count(gait) >> 1)]:
		var material := surface()
		play(String(gait) + "_" + material)
		if material == "wood" and _creak_in <= 0.0 and _random.randf() < 0.12:
			play("creak")
			_creak_in = 6.0


func _landing_gain(drop: float) -> float:
	var half_screen := _cat.get_viewport_rect().size.y * 0.5 / _cat.camera.zoom.y
	return lerpf(0.2, 1.0, clampf(drop / half_screen, 0.0, 1.0))


func _land(drop: float) -> void:
	if _cat.state != Player.State.POUNCE:
		play("land", _landing_gain(drop))
