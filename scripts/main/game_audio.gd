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
# Peak-normalized one-shots. Keep repeated paws well below combat cues.
const LEVELS := {
	"walk_wood": -17.0, "run_wood": -16.0, "land_wood": -10.0,
	"walk_carpet": -25.0, "run_carpet": -22.0, "land_carpet": -15.0,
	"jump": -13.0, "scratch": -12.0, "hit": -10.0,
	"hurt": -14.0, "vase": -8.0, "meow": -14.0,
}
const HOUSE := preload("res://resources/tilesets/house_tileset.tres")

var theme := ""
var _cat: Player
var _sprite: AnimatedSprite2D
var _structure: TileMapLayer
var _carpet := {}
var _loops := {}
var _effects := {}
# Accelerated headless tests have no audio device to drain playing streams.
var _silent := AudioServer.get_driver_name() == "Dummy"
var _random := RandomNumberGenerator.new()


func setup(cat: Player) -> void:
	# Dialogue and the eviction scene pause the tree.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cat = cat
	_sprite = cat.get_node("Visual/Sprite")
	var tiles: Dictionary = HOUSE.get_meta(&"tiles")
	for key: String in tiles:
		if key.begins_with("Carpet_"):
			_carpet[tiles[key]] = true
	for key: String in THEMES:
		var loop := AudioStreamPlayer.new()
		loop.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		loop.stream = THEMES[key]
		loop.volume_linear = 0.0
		add_child(loop)
		_loops[key] = loop
	for key: String in LEVELS:
		var effect := AudioStreamPlayer.new()
		effect.stream = load("res://assets/audio/sfx/%s.wav" % key)
		effect.volume_db = LEVELS[key]
		effect.max_polyphony = 2
		add_child(effect)
		_effects[key] = effect
	_sprite.frame_changed.connect(_step)
	cat.jumped.connect(play.bind("jump"))
	cat.landed.connect(_land)
	cat.stats.damaged.connect(play.bind("hurt"))
	cat.scratch_started.connect(func(_dir: int) -> void: play("scratch"))
	cat.scratch_hitbox.hit_landed.connect(_hit)


func enter(room: Room) -> void:
	_structure = room.get_node_or_null("Structure")
	var in_house := _structure != null and _structure.tile_set == HOUSE
	theme = "normal" if in_house else ""
	if room.room_id == "house_kitchen" and in_house:
		for enemy: Enemy in room.find_children("*", "Enemy", true, false):
			if enemy is BestiaryEnemy and enemy.foe_id == "crumbs":
				theme = "tense"
				enemy.defeated.connect(_calm)
	for object: Breakable in room.find_children("*", "Breakable", true, false):
		object.smashed.connect(_smash)


func _calm() -> void:
	if theme == "tense":
		theme = "normal"


func thrown_out() -> void:
	theme = "energetic"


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


func play(key: String) -> void:
	var effect: AudioStreamPlayer = _effects[key]
	effect.pitch_scale = _random.randf_range(0.95, 1.05)
	if not _silent:
		effect.play()
	cue_played.emit(key)


func _hit(target: Node) -> void:
	if target is Hurtbox and target.get_parent() is Enemy:
		play("hit")


func _smash(art: String) -> void:
	if art in ["vase_blue", "vase_green", "urn", "teapot"]:
		play("vase")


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
	return "carpet" if _structure.get_cell_atlas_coords(cell) in _carpet else "wood"


func _step() -> void:
	var gait := _sprite.animation
	if theme.is_empty() or gait not in [&"walk", &"run"] or not _cat.is_on_floor():
		return
	if absf(_cat.velocity.x) < 10.0 or _cat.is_pushing_wall():
		return
	if _sprite.frame in [1, 1 + (_sprite.sprite_frames.get_frame_count(gait) >> 1)]:
		play(String(gait) + "_" + surface())


func _land() -> void:
	if not theme.is_empty():
		play("land_" + surface())
