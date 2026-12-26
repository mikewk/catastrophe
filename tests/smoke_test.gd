extends Node
## Scripted playtest of the cat's mechanics in the test room. Simulates
## controller input and checks the results.
##   godot --headless res://tests/smoke_test.tscn                 everything
##   godot --headless res://tests/smoke_test.tscn -- core sewer   some sections
## Exits with code 0 if every check passes.

const TILE := 16

var game: Node
var player: Player
var _failures: Array[String] = []


## The sections, in order: the cat's moves and combat in the house test room
## ("core"), then each zone's mechanics, test room switching and the look
## camera. Run some with
##   godot --headless res://tests/smoke_test.tscn -- core sewer
const SECTIONS := ["core", "basement", "sewer", "barn", "rooftop", "park", "dark_forest", "rooms", "camera", "title", "world", "test_world", "touch", "stick", "prop_tops", "bindings", "saves", "abilities", "travel", "sun", "quests", "quest_types", "quest_sim", "intro", "act1"]


func _ready() -> void:
	var pick := TestSections.pick(SECTIONS)
	if pick.listed:
		get_tree().quit(0)
		return
	if not pick.ok:
		_failures.append("unknown section")
	game = load("res://scenes/main/game.tscn").instantiate()
	game.start_room = load("res://scenes/rooms/test_room.tscn")  # Not the AI arena.
	game.world = WorldData.TEST  # the story's has a section of its own, "intro"
	OS.set_environment("CAT_WORLD", "test")  # and so the tools run from here
	add_child(game)
	player = game.player
	var checks := {
		"core": _run, "basement": _basement_checks, "sewer": _sewer_checks, "barn": _barn_checks,
		"rooftop": _rooftop_checks, "park": _park_checks, "dark_forest": _dark_forest_checks,
		"rooms": _test_room_switching, "camera": _camera_look_checks, "title": _title_checks,
		"world": _world_checks,
		"test_world": _test_world_checks,
		"touch": _touch_checks,
		"stick": _stick_checks,
		"prop_tops": _prop_top_checks,
		"bindings": _binding_checks,
		"saves": _save_checks,
		"abilities": _new_ability_checks,
		"travel": _travel_checks,
		"sun": _sun_checks,
		"quests": _quest_checks,
		"quest_types": _quest_type_checks,
		"quest_sim": _quest_sim_checks,
		"intro": _intro_checks,
		"act1": _act1_checks,
	}
	for section: String in pick.run:
		print("-- ", section)
		await checks[section].call()
	print("\n%d check(s) failed" % _failures.size() if _failures else "\nAll checks passed")
	for f in _failures:
		print("  FAIL: ", f)
	get_tree().quit(1 if _failures else 0)


func _run() -> void:
	var unmixable := []
	for key: String in GameAudio.LEVELS:
		var effect: AudioStreamPlayer = game.sound._effects[key]
		var expected := "Voices" if key in GameAudio.VOICES else "Effects"
		if effect.stream == null or effect.playback_type != AudioServer.PLAYBACK_TYPE_STREAM or effect.bus != expected:
			unmixable.append(key)
	_check(unmixable.is_empty(), "all voices and effects use the stream mixer on their assigned bus %s" % str(unmixable))
	for cue: String in GameAudio.VARIED:
		var takes := game.sound._effects[cue].stream as AudioStreamRandomizer
		var clips := {}
		for i in takes.streams_count:
			clips[takes.get_stream(i)] = true
		_check(clips.size() == {"scratch_side": 12, "scratch_up": 4, "scratch_down": 4, "spin": 8}[cue] and not clips.has(null) and takes.playback_mode == AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
				and is_equal_approx(takes.random_pitch, 1.12) and is_equal_approx(takes.random_volume_offset_db, 3.5), "%s varies between %d takes, in pitch and volume" % [cue, clips.size()])
	var swings := []
	var record_swing := func(key: String) -> void: swings.append(key)
	game.sound.cue_played.connect(record_swing)
	for dir: Player.ScratchDir in [Player.ScratchDir.SIDE, Player.ScratchDir.UP, Player.ScratchDir.DOWN]:
		player.scratch_started.emit(dir)
	game.sound.cue_played.disconnect(record_swing)
	_check(swings == ["scratch_side", "scratch_up", "scratch_down"], "each way of scratching has its own sound %s" % str(swings))
	for cue in ["jump", "land"]:
		var pitches := []
		for roll in 10:
			var voice: AudioStreamPlayer = game.sound._pitch_player(cue, roll)
			if voice.stream == game.sound._effects[cue].stream and voice.bus == "Effects" and voice.playback_type == AudioServer.PLAYBACK_TYPE_STREAM:
				pitches.append(roundi(12.0 * log(voice.pitch_scale) / log(2.0)))
		_check(pitches.count(0) == 8 and pitches.count(-1) == 1 and pitches.count(1) == 1, "%s uses eight normal, one lower and one higher pitch on Effects" % cue)
	var specials := {}
	var record_special := func(key: String) -> void: specials[key] = true
	game.sound.cue_played.connect(record_special)
	# Abilities are unlocked explicitly below, so remove the room's pickups,
	# and keep only the rat the combat check fights so others don't interfere.
	var test_rat := _nearest_rat(Vector2(22 * TILE, 42 * TILE))
	for n in game.current_room.get_node("Entities").get_children():
		if n is AbilityPickup or (n is Enemy and n != test_rat):
			n.queue_free()
	await _frames(30)
	_check(player.is_on_floor(), "cat lands on the floor at spawn")

	# Running.
	var x0 := player.global_position.x
	await _hold(&"move_right", 20)
	_check(player.global_position.x > x0 + 30, "running right moves the cat")

	# Single jump height, and no double jump before the ability.
	_teleport(5, 41)
	await _frames(10)
	var drops: Array[float] = []
	var record_drop := func(distance: float) -> void: drops.append(distance)
	player.landed.connect(record_drop)
	var half_screen := player.get_viewport_rect().size.y * 0.5 / player.camera.zoom.y
	_check(is_equal_approx(game.sound._landing_gain(0.0), 0.2) and is_equal_approx(game.sound._landing_gain(half_screen / 2), 0.6), "landing gain starts at 20% and reaches 60% at a quarter screen")
	_check(game.sound._landing_gain(half_screen) == 1.0 and game.sound._landing_gain(half_screen * 2) == 1.0, "landing gain caps at half a screen")
	var peak := await _jump_peak(false)
	_check(not drops.is_empty() and absf(drops.back() - peak) < 1.0, "landing measures the single jump from its apex")
	_check(peak > 60 and peak < 85, "single jump reaches about 72 px (got %.0f)" % peak)
	_teleport(5, 41)
	await _frames(10)
	var peak_no_dj := await _jump_peak(true)
	_check(peak_no_dj < 85, "second jump does nothing without Double Jump (got %.0f)" % peak_no_dj)

	GameState.unlock_ability(GameState.DOUBLE_JUMP)
	_teleport(5, 41)
	await _frames(10)
	drops.clear()
	var peak_dj := await _jump_peak(true)
	player.landed.disconnect(record_drop)
	_check(not drops.is_empty() and absf(drops.back() - peak_dj) < 1.0, "landing measures the higher double-jump apex")
	_check(peak_dj > 115, "Double Jump reaches the 112 px ledge height (got %.0f)" % peak_dj)

	# Stamina: double jumps cost 5, and it only comes back on the ground.
	_teleport(5, 41)
	await _frames(10)
	GameState.refill()
	Input.action_press(&"jump")
	await _frames(20)
	Input.action_release(&"jump")
	await _frames(1)
	await _tap(&"jump")
	await _frames(5)
	_check(is_equal_approx(GameState.stamina, GameState.max_stamina - 5.0),
			"a double jump costs 5 stamina (%.1f left)" % GameState.stamina)
	await _frames(15)
	_check(not player.is_on_floor() and GameState.stamina < GameState.max_stamina - 4.9,
			"stamina doesn't come back in the air")
	await _frames(90)
	GameState.stamina = 0.0
	await _frames(30)
	_check(absf(GameState.stamina - 5.0) < 0.6, "stamina comes back at 10 a second on the ground (%.1f after 0.5 s)" % GameState.stamina)
	_teleport(5, 41)
	await _frames(10)
	GameState.stamina = 4.0
	var peak_tired := await _jump_peak(true)
	_check(peak_tired < 85, "no double jump with less than 5 stamina (got %.0f)" % peak_tired)
	GameState.add_stamina_cost_reduction(0.25)
	_check(is_equal_approx(GameState.stamina_cost(5.0), 3.75), "a cost upgrade makes a double jump cheaper")
	GameState.add_stamina_regen_bonus(0.5)
	GameState.stamina = 0.0
	await _frames(30)
	_check(absf(GameState.stamina - 7.5) < 0.6, "a regen upgrade speeds up stamina coming back (%.1f)" % GameState.stamina)
	GameState.stamina_cost_multiplier = 1.0
	GameState.stamina_regen_multiplier = 1.0

	# Range changes apply on the next swing and leave the near edge fixed.
	GameState.set_scratch_range_modifier(&"talent", 0.5)
	GameState.set_scratch_range_modifier(&"talent", 0.25)
	GameState.set_scratch_range_modifier(&"trinket", -0.5)
	player.scratch_dir = Player.ScratchDir.UP
	player._size_scratch()
	player._position_scratch_hitbox()
	_check(player.scratch_shape.size == Vector2(42, 26) and player.scratch_hitbox.position == Vector2(0, -30),
			"replacing and stacking modifiers reduces centered upward reach to 34")
	GameState.set_scratch_range_modifier(&"trinket", 0)
	player.scratch_dir = Player.ScratchDir.DOWN
	player._size_scratch()
	player._position_scratch_hitbox()
	_check(player.scratch_shape.size == Vector2(24, 37) and player.scratch_hitbox.position == Vector2(0, 17.5),
			"downward reach stays at 45 with a positive modifier")
	GameState.set_scratch_range_modifier(&"talent", -0.5)
	player._size_scratch()
	_check(player.scratch_shape.size.y == 37, "penalties cannot shorten a pogo")
	GameState.set_scratch_range_modifier(&"talent", 0)
	player.scratch_dir = Player.ScratchDir.UP
	player._size_scratch()
	player._position_scratch_hitbox()
	_check(player.scratch_shape.size == Vector2(42, 37) and player.scratch_hitbox.position == Vector2(0, -35.5),
			"overhead scratch spans 42 pixels and reaches 45")

	var visual := player.get_node("Visual")
	var world := player.get_parent()
	var before_fx := world.get_child_count()
	for direction in [Player.ScratchDir.UP, Player.ScratchDir.DOWN]:
		player.scratch_dir = direction
		player._size_scratch()
		player._position_scratch_hitbox()
		player.scratch_started.emit(direction)
		var pose: StringName = &"attack_up" if direction == Player.ScratchDir.UP else &"attack_down"
		var cat: AnimatedSprite2D = visual.sprite
		_check(cat.animation == pose and cat.is_playing() and cat.sprite_frames.get_frame_count(pose) == 6
				and not cat.sprite_frames.get_animation_loop(pose), "%s starts a six-frame one-shot" % pose)
		var sheet := "res://assets/sprites/player/%s.png" % String(pose).to_upper()
		var correct_sheet := true
		for frame in 6:
			var cell := cat.sprite_frames.get_frame_texture(pose, frame) as AtlasTexture
			correct_sheet = correct_sheet and cell.atlas.resource_path == sheet and cell.region.position.x == frame * 80
		_check(correct_sheet, "%s uses its own sheet in order" % pose)
		var slash: ShaderBurst = visual._slash
		_check(slash.material.shader == visual.VERTICAL_CLAWS, "vertical scratch uses three clean arcs")
	_check(world.get_child_count() == before_fx, "a missed pogo creates no splash")
	var contact := Node2D.new()
	world.add_child(contact)
	contact.global_position = player.scratch_hitbox.global_position
	visual._on_scratch_landed(contact)
	var splash := world.get_child(-1) as ShaderBurst
	_check(splash != null and splash.material.shader == visual.POGO_SPLASH and
			splash.global_position == contact.global_position.round(), "pogo impact stays in the world at contact")
	_check(not splash.material.get_shader_parameter(&"spark_shower"), "golden shockwave is the default")
	visual.pogo_impact = visual.PogoImpact.SPARK_SHOWER
	visual._on_scratch_landed(contact)
	var sparks := world.get_child(-1) as ShaderBurst
	_check(sparks.material.get_shader_parameter(&"spark_shower") and
			not splash.material.get_shader_parameter(&"spark_shower"), "spark shower applies only to new hits")
	visual.pogo_impact = visual.PogoImpact.GOLDEN_SHOCKWAVE
	contact.queue_free()
	await _frames(16)
	_check(not is_instance_valid(splash) and not is_instance_valid(sparks), "both pogo impacts expire")
	_check(not visual._attacking and visual.sprite.animation != &"attack_down", "kick releases the movement pose")

	# Scratching a rat to death.
	var rat := _nearest_rat(Vector2(22 * TILE, 42 * TILE))
	if rat:
		rat.set_physics_process(false)
		player.global_position = rat.global_position + Vector2(-54, 0)
		player.facing = 1
		_teleport_hold()
		_check(not (rat as Enemy).health_bar.visible, "an unhurt enemy shows no health bar")
		for i in 3:
			await _tap(&"attack")
			if i == 0:
				var slash: ShaderBurst = player.get_node("Visual")._slash
				_check(player.scratch_shape.size == Vector2(58, 22) and player.scratch_hitbox.position == Vector2(39, -9),
						"side scratch covers 10 to 68 pixels")
				_check(slash.position == player.scratch_hitbox.position and
						(slash.scale * slash.texture.get_size()).is_equal_approx(player.scratch_shape.size),
						"slash matches the active scratch bounds")
			await _frames(20)
			if i == 0:
				var bar := (rat as Enemy).health_bar
				var full := float((rat as Enemy).max_health)
				_check(bar.visible and is_equal_approx(bar.ratio, (full - 1.0) / full),
						"once hurt, its health bar shows the health left (%.2f)" % bar.ratio)
		_check(not is_instance_valid(rat) or rat.dead, "three scratches defeat a rat")
		_check(not is_instance_valid(rat) or not (rat as Enemy).health_bar.visible, "and its health bar goes")
	else:
		_check(false, "found a rat to test against")
	_check(EnemyHealthBar.color_for(1.0).is_equal_approx(EnemyHealthBar.GREEN)
			and EnemyHealthBar.color_for(0.5).is_equal_approx(EnemyHealthBar.YELLOW)
			and EnemyHealthBar.color_for(0.0).is_equal_approx(EnemyHealthBar.RED)
			and EnemyHealthBar.color_for(0.75).is_equal_approx(EnemyHealthBar.YELLOW.lerp(EnemyHealthBar.GREEN, 0.5)),
			"health bars shade green to yellow to red")

	# Sprint.
	_teleport(5, 41)
	await _frames(5)
	Input.action_press(&"move_right")
	Input.action_press(&"dash")
	await _frames(20)
	_check(absf(player.velocity.x) < player.run_speed + 1, "no sprint without Dash")
	Input.action_release(&"dash")
	GameState.unlock_ability(GameState.DASH)
	Input.action_press(&"dash")
	await _frames(20)
	_check(absf(player.velocity.x) > player.run_speed + 50, "holding Dash sprints (%.0f px/s)" % player.velocity.x)

	# Dash attack out of a sprint.
	GameState.refill()
	await _tap(&"special")
	_check(player.state == Player.State.DASH_ATTACK, "special while sprinting starts the Dash attack")
	_check(GameState.energy < 26, "specials cost 25 energy")
	Input.action_release(&"dash")
	Input.action_release(&"move_right")
	await _frames(30)

	# Spin on the ground.
	GameState.refill()
	_teleport(5, 41)
	await _frames(10)
	await _tap(&"special")
	_check(player.state == Player.State.SPIN, "special on the ground starts the Spin (state %d, energy %.0f)" % [player.state, GameState.energy])
	var spin_cells := {}
	while player.state == Player.State.SPIN and spin_cells.size() < 19:
		await _frames(1)
		var cat_sprite: AnimatedSprite2D = player.get_node("Visual/Sprite")
		if cat_sprite.animation == &"spin":
			spin_cells[cat_sprite.frame] = true
	_check(spin_cells.size() >= 10 and spin_cells.has(17), "the Spin rolls through its own animation (%d cells)" % spin_cells.size())
	var spin_reach: float = (player.spin_hitbox.get_node("CollisionShape2D").shape as CircleShape2D).radius
	_check(is_equal_approx(spin_reach, 42.0) and player.spin_hitbox.position == Vector2(0, -14), "it reaches 42 px, about the middle of the cat")
	await _frames(40)

	# Not enough energy.
	GameState.energy = 10
	await _tap(&"special")
	_check(player.state == Player.State.NORMAL, "no special without 25 energy")

	# Pounce: down + special in the air.
	GameState.refill()
	_teleport(5, 41)
	await _frames(10)
	await _tap(&"jump")
	await _frames(8)
	Input.action_press(&"move_down")
	await _tap(&"special")
	Input.action_release(&"move_down")
	_check(player.state == Player.State.POUNCE, "down + special in the air starts the Pounce")
	await _frames(60)

	game.sound.cue_played.disconnect(record_special)
	for key in ["spin", "dash", "pounce", "impact"]:
		_check(specials.has(key), "special plays " + key)
	# Soft blocks need Dig.
	var block := _block_at(53, 41)
	player.global_position = Vector2(51 * TILE + 8, 42 * TILE)
	player.facing = 1
	_teleport_hold()
	await _frames(5)
	await _tap(&"attack")
	await _frames(15)
	_check(is_instance_valid(block), "scratch can't break a soft block without Dig")
	GameState.unlock_ability(GameState.DIG)
	await _frames(10)
	await _tap(&"attack")
	await _frames(15)
	_check(not is_instance_valid(block), "scratch breaks a soft block with Dig")

	# Pushing into a wall: the speed flickers frame to frame, but the sprite
	# keeps to one animation instead of flipping between idle and walk.
	_teleport(4, 41)
	await _frames(10)
	Input.action_press(&"move_left")
	await _frames(40)
	var sprite := player.get_node(^"Visual/Sprite") as AnimatedSprite2D
	var anims := {}
	var pushing := true
	for i in 20:
		await get_tree().process_frame
		anims[sprite.animation] = true
		pushing = pushing and player.is_pushing_wall()
	Input.action_release(&"move_left")
	_check(pushing, "walking into a wall counts as pushing it")
	_check(anims.size() == 1, "and the sprite keeps to one animation (%s)" % [anims.keys()])

	# Spikes cost a heart and return the cat to safe ground.
	GameState.refill()
	_teleport(25, 41)
	await _frames(20)
	var hearts := GameState.hearts
	player.global_position = Vector2(29 * TILE + 8, 43 * TILE)
	await _frames(40)
	_check(GameState.hearts == hearts - 1, "spikes cost one heart (%d -> %d)" % [hearts, GameState.hearts])
	_check(player.global_position.y <= 42 * TILE + 1 and player.global_position.x < 27 * TILE,
			"spikes return the cat to safe ground (at %s)" % player.global_position)
	# Walking off the edge into the pit: back on the ground, but well back from
	# the edge so the cat doesn't topple straight back in.
	await _frames(70)  # Let invulnerability wear off.
	hearts = GameState.hearts
	_teleport(20, 41)
	await _frames(20)
	Input.action_press(&"move_right")
	for i in 120:
		await _frames(1)
		if player.state != Player.State.NORMAL:
			break
	Input.action_release(&"move_right")
	await _frames(40)
	_check(GameState.hearts == hearts - 1 and player.is_on_floor()
			and player.global_position.x <= 27 * TILE - player.safe_ground_margin,
			"walking into the pit puts the cat back well clear of the edge (x %d, edge %d)" % [player.global_position.x, 27 * TILE])

	# Pit spikes hurt enemies too: a rat dropped into the pit takes damage,
	# hops, and is worn down; spikes elsewhere leave enemies alone.
	var pit_rat := load("res://scenes/enemies/bestiary_enemy.tscn").instantiate() as BestiaryEnemy
	pit_rat.creature_id = "rat_grey"
	pit_rat.position = Vector2(29 * TILE + 8, 42 * TILE)
	game.current_room.get_node("Entities").add_child(pit_rat)
	await _frames(30)
	_check(pit_rat.health < pit_rat.max_health and pit_rat.health_bar.visible,
			"pit spikes hurt an enemy that lands in the pit (%d of %d)" % [pit_rat.health, pit_rat.max_health])
	await _frames(240)
	_check(not is_instance_valid(pit_rat) or pit_rat.dead, "and wear it down until it's defeated")

	# Wall jumping up the shaft (walls at x 58-59 and 66-67).
	GameState.unlock_ability(GameState.WALL_JUMP)
	await _frames(70)  # Let invulnerability wear off.
	_teleport(65, 41)
	await _frames(10)
	var start_y := player.global_position.y
	var dir := 1
	Input.action_press(&"move_right")
	await _hold(&"jump", 8)
	for i in 14:
		# Wall jump away from the current wall, then steer to the other one.
		await _tap(&"jump")
		Input.action_release(&"move_right" if dir == 1 else &"move_left")
		dir = -dir
		Input.action_press(&"move_right" if dir == 1 else &"move_left")
		var waited := 0
		await _frames(4)
		while player._get_wall_dir() == 0 and waited < 60:
			await _frames(1)
			waited += 1
	Input.action_release(&"move_right")
	Input.action_release(&"move_left")
	var climbed := start_y - player.global_position.y
	_check(climbed > 150, "wall jumps climb the two-wall shaft (%.0f px)" % climbed)
	await _frames(90)

	# A single wall can't be scaled with wall jumps alone (keeps Wall Climb a real gate).
	_teleport(69, 41)
	await _frames(10)
	var floor_y := player.global_position.y
	var best_y := floor_y
	Input.action_press(&"move_left")
	Input.action_press(&"jump")
	for i in 240:
		await _frames(1)
		best_y = minf(best_y, player.global_position.y)
		if i % 10 == 0:
			Input.action_release(&"jump")  # Mash jump while pushing into the wall.
		elif i % 10 == 1:
			Input.action_press(&"jump")
	Input.action_release(&"jump")
	Input.action_release(&"move_left")
	_check(floor_y - best_y < 140, "wall jumps alone can't scale a single wall (best %.0f px)" % (floor_y - best_y))
	await _frames(60)

	# Wall Climb: a single wall that wall jumps alone can't scale.
	_teleport(69, 41)
	await _frames(10)
	Input.action_press(&"move_left")
	await _tap(&"jump")
	await _frames(30)
	_check(player.state == Player.State.WALL_SLIDE, "without Wall Climb the cat slides instead of clinging")
	_check(sprite.animation == &"wall_slide" and sprite.is_playing() and sprite.rotation == 0.0
			and sprite.flip_h == (player.facing > 0) and not sprite.flip_v
			and sprite.position == Vector2(-4 * player.facing, -14), "braced slide faces the wall upright")
	var slide_frame := sprite.frame
	await _frames(5)
	_check(sprite.animation == &"wall_slide" and sprite.frame != slide_frame, "braced slide advances")
	Input.action_release(&"move_left")
	GameState.unlock_ability(GameState.WALL_CLIMB)
	await _frames(3)
	_check(sprite.animation != &"wall_slide", "releasing the wall stops the slide animation")
	_teleport(69, 41)
	await _frames(10)
	GameState.refill()  # The wall jump checks above spent stamina on double jumps.
	Input.action_press(&"move_left")
	await _tap(&"jump")
	await _frames(10)
	Input.action_release(&"move_left")
	_check(player.state == Player.State.WALL_CLIMB, "with Wall Climb the cat clings to the wall")
	await _frames(60)
	_check(player.state == Player.State.WALL_CLIMB, "the cat stays on the wall with no input")
	_check(is_equal_approx(GameState.stamina, GameState.max_stamina), "clinging without climbing uses no stamina")

	var hang_y := player.global_position.y
	GameState.lock_stamina(0.3)
	Input.action_press(&"move_up")
	await _frames(3)
	Input.action_release(&"move_up")
	_check(sprite.animation == &"wall_strain" and sprite.frame == 0, "locked climb reaches")
	await _frames(5)
	_check(sprite.animation == &"wall_strain" and sprite.frame == 1, "locked climb slips back")
	await _frames(14)
	_check(sprite.animation == &"wall_hang" and is_equal_approx(player.global_position.y, hang_y),
			"locked climb resumes hanging without gaining height")

	# Climbing up uses 4 stamina a second; 20 isn't enough for this tall wall.
	var climb_start := player.global_position.y
	Input.action_press(&"move_up")
	await _frames(60)
	_check(absf(GameState.stamina - 16.0) < 0.3, "climbing uses 4 stamina a second (%.1f left)" % GameState.stamina)
	await _frames(240)
	var stuck_y := player.global_position.y
	await _frames(30)
	_check(player.state == Player.State.WALL_CLIMB and GameState.stamina == 0.0
			and absf(player.global_position.y - stuck_y) < 0.5, "climbing stops when stamina runs out")
	_check(absf(climb_start - stuck_y - 450.0) < 20.0, "20 stamina climbs about 450 px (%.0f)" % (climb_start - stuck_y))
	Input.action_release(&"move_up")
	await _frames(60)
	_check(GameState.stamina == 0.0 and player.state == Player.State.WALL_CLIMB,
			"stamina doesn't come back while holding the wall")

	# A stamina upgrade gets the cat the rest of the way.
	GameState.add_max_stamina(10.0)
	_check(GameState.max_stamina == 30.0 and GameState.stamina == 30.0, "a stamina upgrade adds to and refills the bar")
	Input.action_press(&"move_up")
	await _frames(200)
	Input.action_release(&"move_up")
	await _frames(30)
	_check(player.global_position.y <= 10 * TILE + 1, "climbing hops onto the top of the wall (y=%.0f)" % player.global_position.y)

	# Sprinting up a wall: faster, same stamina per pixel, needs Dash.
	var normal_rate := await _climb_for(30, false)
	var sprint_rate := await _climb_for(30, true)
	_check(sprint_rate.x > normal_rate.x * 1.5, "holding Dash climbs faster (%.0f vs %.0f px)" % [sprint_rate.x, normal_rate.x])
	_check(absf(sprint_rate.y / sprint_rate.x - normal_rate.y / normal_rate.x) < 0.002,
			"sprint climbing uses the same stamina per pixel (%.4f vs %.4f)" % [sprint_rate.y / sprint_rate.x, normal_rate.y / normal_rate.x])
	GameState._abilities.erase(GameState.DASH)
	var no_dash_rate := await _climb_for(30, true)
	_check(absf(no_dash_rate.x - normal_rate.x) < 2.0, "no sprint climbing without Dash (%.0f px)" % no_dash_rate.x)
	GameState.unlock_ability(GameState.DASH)

	# Dying returns the cat to the spawn point with full hearts.
	GameState.hearts = 1
	await _frames(70)
	player.global_position = Vector2(29 * TILE + 8, 43 * TILE)
	await _frames(10)
	_check(player.state == Player.State.DEAD, "losing the last heart kills the cat")
	await _frames(90)
	_check(player.global_position.distance_to(player.spawn_position) < 2.0, "the cat respawns at the spawn point")
	_check(GameState.hearts == GameState.max_hearts, "respawning refills hearts")

	# Alley hazards: rusty nails only in pit traps, broken glass on flat
	# floors, walls and ceilings, each turned to face away from what it's on.
	game.load_room(load("res://scenes/rooms/test_alley.tscn"))
	await _frames(5)
	var kinds := {"pit nails": 0, "floor glass": 0, "ceiling glass": 0, "wall glass": 0, "other": 0}
	var nails: Spikes = null
	var ceiling_glass: Spikes = null
	for n in game.current_room.get_node("Entities").get_children():
		if n is not Spikes:
			continue
		var art: String = n.texture.resource_path.get_file() if n.texture else ""
		var side := "floor" if is_zero_approx(n.rotation) else ("ceiling" if is_equal_approx(absf(n.rotation), PI) else "wall")
		if art.begins_with("Nails") and side == "floor":
			kinds["pit nails"] += 1
			nails = n
		elif art.begins_with("Glass"):
			kinds[side + " glass"] += 1
			if side == "ceiling":
				ceiling_glass = n
		else:
			kinds["other"] += 1
	_check(kinds == {"pit nails": 3, "floor glass": 2, "ceiling glass": 7, "wall glass": 9, "other": 0},
			"alley hazards: nails only in the pit, glass elsewhere, all facing out %s" % kinds)
	for hazard: Spikes in [nails, ceiling_glass]:
		if hazard == null:
			continue
		GameState.refill()
		player._invulnerable_timer = 0.0
		player._change_state(Player.State.NORMAL)
		await _frames(2)
		var before := GameState.hearts
		# Put the cat's body over the sharp side of the hazard.
		player.global_position = hazard.global_position + Vector2(0, 2 if hazard == nails else 12)
		player.velocity = Vector2.ZERO
		await _frames(3)
		_check(GameState.hearts == before - 1, "%s cost a heart" % ("rusty nails" if hazard == nails else "ceiling glass"))
		await _frames(40)


## Basement: the pulley crate only lets a sprinting cat through and never
## hurts; cobwebs slow the cat and a scratch tears them down.
func _basement_checks() -> void:
	game.load_room(load("res://scenes/rooms/test_basement.tscn"))
	await _frames(5)
	for n in game.current_room.get_node("Entities").get_children():
		if n is Enemy:
			n.queue_free()
	GameState.new_game()
	await _frames(2)

	# The 4x2 crate rests in cells 31-34 of the floor passage (rows 29-30).
	var crate: PulleyCrate = game.current_room.get_node("Entities/PulleyCrate1")
	var crate_left := 31 * TILE
	var crate_right := 35 * TILE
	_check(crate != null and crate.size_cells == Vector2i(4, 2) and is_equal_approx(crate.travel, 32.0),
			"the basement crate is 4x2 and rises 32 px")

	# Running at it for several cycles: it always shoves the cat back.
	_teleport(27, 30)
	var hearts := GameState.hearts
	var furthest := 0.0
	var shoved := false
	Input.action_press(&"move_right")
	for i in 420:
		await _frames(1)
		furthest = maxf(furthest, player.global_position.x)
		if player.global_position.x > crate_left + 10.0:
			shoved = true  # It got partly under at some point.
	Input.action_release(&"move_right")
	await _frames(20)
	_check(player.global_position.x < crate_left, "a running cat can't get past the crate (x=%d)" % player.global_position.x)
	_check(shoved, "a running cat gets under the crate but is shoved back (furthest x=%d)" % furthest)
	_check(GameState.hearts == hearts, "the crate never hurts the cat")

	# Sprinting from a standstill against the crate gets through.
	GameState.unlock_ability(GameState.DASH)
	_teleport(29, 30)
	Input.action_press(&"move_right")
	Input.action_press(&"dash")
	var passed_at := -1
	for i in 420:
		await _frames(1)
		if player.global_position.x > crate_right + 10.0:
			passed_at = i
			break
	Input.action_release(&"dash")
	Input.action_release(&"move_right")
	_check(passed_at >= 0, "a sprinting cat gets past the crate (frame %d)" % passed_at)
	_check(GameState.hearts == hearts, "still no damage after sprinting under")
	await _frames(10)

	# Cobwebs at cells 51-53, rows 29-30: running through them is slow.
	_teleport(48, 30)
	await _frames(5)
	var webs_before := _count(Cobweb)
	Input.action_press(&"move_right")
	var web_speed := 0.0
	var in_web := false
	for i in 60:
		await _frames(1)
		if player.is_in_web():
			in_web = true
			web_speed = maxf(web_speed, absf(player.velocity.x))
		if player.global_position.x > 53 * TILE:
			break
	Input.action_release(&"move_right")
	_check(in_web, "walking into a cobweb catches the cat")
	_check(in_web and web_speed <= player.run_speed * player.web_slow + 1.0,
			"the cat runs at 40%% speed in a cobweb (%d px/s)" % web_speed)

	# A scratch tears the web the cat is in.
	_teleport(52, 30)
	player._set_facing(1)
	await _frames(3)
	_tap(&"attack")
	await _frames(25)
	_check(_count(Cobweb) < webs_before, "a scratch tears cobwebs down (%d -> %d)" % [webs_before, _count(Cobweb)])

	# The column of webs under the gap in the high ledge (x=74, rows 12-18)
	# slows a fall.
	_teleport(74, 11)
	var fall := 0.0
	for i in 40:
		await _frames(1)
		if player.is_in_web():
			fall = maxf(fall, player.velocity.y)
	_check(fall > 0.0 and fall <= player.max_fall_speed * player.web_slow + 1.0,
			"falling through cobwebs is slow (%d px/s)" % fall)


## Sewer: water hurts and sends the cat back, rafts float, valves open gates
## and drain water (and stay turned), steam lifts the cat.
func _sewer_checks() -> void:
	game.load_room(load("res://scenes/rooms/test_sewer.tscn"))
	await _frames(5)
	for n in game.current_room.get_node("Entities").get_children():
		if n is Enemy:
			n.queue_free()
	GameState.new_game()
	await _frames(2)
	var pools := _all(Water)
	var gates := _all(SluiceGate)
	var valves := _all(Valve)
	var rafts := _all(FloatingPlatform)
	_check(pools.size() == 2 and gates.size() == 1 and valves.size() == 2 and rafts.size() == 3 and _all(Updraft).size() == 2,
			"the sewer room has 2 pools, 3 rafts, a gate, 2 valves and 2 vents")

	# Water: costs a heart and puts the cat back on dry ground.
	_teleport(27, 27)
	await _frames(20)
	var hearts := GameState.hearts
	player.global_position = Vector2(31 * TILE, 30 * TILE)
	await _frames(60)
	_check(GameState.hearts == hearts - 1, "falling in the water costs a heart")
	_check(player.global_position.y <= 28 * TILE and player.global_position.x < 29 * TILE,
			"and puts the cat back on the bank (%s)" % player.global_position)

	# Rafts: the cat can stand on one above the water without getting hurt.
	var raft: FloatingPlatform = rafts[0]
	player._invulnerable_timer = 0.0
	hearts = GameState.hearts
	player.global_position = raft.global_position + Vector2(16, -2)
	_teleport_hold()
	await _frames(60)
	_check(player.is_on_floor() and GameState.hearts == hearts, "a raft holds the cat up out of the water")
	_check(raft.global_position.y < pools[0].surface_y(), "the raft floats on the surface")
	# Down + jump drops through one-way platforms, but never through a raft.
	var on_raft := player.global_position.y
	Input.action_press(&"move_down")
	await _tap(&"jump")
	Input.action_release(&"move_down")
	await _frames(60)
	_check(GameState.hearts == hearts and absf(player.global_position.y - on_raft) < 8.0,
			"the cat can't drop through a raft into the water (y %d -> %d)" % [on_raft, player.global_position.y])

	# Ladders: climbing one uses no stamina and reaches its top.
	GameState.unlock_ability(GameState.DOUBLE_JUMP)  # So stamina is in use.
	GameState.refill()
	_teleport(28, 27)
	await _frames(5)
	var stamina := GameState.stamina
	await _hold(&"move_up", 200)
	_check(player.state == Player.State.LADDER and absf(player.global_position.y - 12 * TILE) < 2.0,
			"the cat climbs the ladder to the top (y=%d)" % player.global_position.y)
	_check(is_equal_approx(GameState.stamina, stamina), "climbing a ladder uses no stamina")
	await _hold(&"move_left", 20)
	await _frames(30)
	_check(player.is_on_floor() and absf(player.global_position.y - 13 * TILE) < 2.0,
			"and steps off onto the ledge (y=%d)" % player.global_position.y)

	# Drain valve (blue, at cell 47): a scratch drains the pool next to it.
	var drain_valve: Valve = valves[0] if valves[0].kind == Valve.Kind.DRAIN else valves[1]
	var gate_valve: Valve = valves[1] if drain_valve == valves[0] else valves[0]
	var pool: Water = drain_valve.get_node(drain_valve.target)
	await _scratch(drain_valve)
	await _frames(150)
	_check(pool.is_drained(), "scratching the blue valve drains the water")
	# The drained pool is a pit the cat can cross (its raft resting on the
	# bottom): walk in, hopping over the raft and out the far side.
	_teleport(47, 27)
	Input.action_press(&"move_right")
	for i in 8:
		await _frames(15)
		await _hold(&"jump", 20)  # Full jumps: the pit is 3 cells deep.
		if player.global_position.x > 58 * TILE:
			break
	Input.action_release(&"move_right")
	_check(player.global_position.x > 58 * TILE, "the cat can cross the drained pool (x=%d)" % player.global_position.x)

	# Gate valve (red, at cell 60): a scratch winds the gate up.
	var gate: SluiceGate = gate_valve.get_node(gate_valve.target)
	_teleport(57, 27)
	await _hold(&"move_right", 60)
	_check(player.global_position.x < 63 * TILE, "the closed gate blocks the tunnel")
	await _scratch(gate_valve)
	await _frames(100)
	_check(gate.is_open, "scratching the red valve opens the gate")
	_teleport(61, 27)
	await _hold(&"move_right", 60)
	_check(player.global_position.x > 65 * TILE, "the cat can go through the open gate (x=%d)" % player.global_position.x)

	# Both stay done when the room is entered again.
	game.load_room(load("res://scenes/rooms/test_sewer.tscn"))
	await _frames(5)
	var again_pools := _all(Water)
	var again_gate: SluiceGate = _all(SluiceGate)[0]
	_check(again_pools[1].is_drained() and not again_pools[0].is_drained() and again_gate.is_open,
			"the drained pool and the open gate stay that way on re-entry")

	# Turning the blue valve again fills the pool back up. Its raft rises
	# with the water, and a cat standing in the pool is sent back to the bank.
	var pool2: Water = again_pools[1]
	var raft2: FloatingPlatform = null
	for r: FloatingPlatform in _all(FloatingPlatform):
		if pool2.area().has_point(r.global_position + Vector2(1, 1)):
			raft2 = r
	var resting := raft2.global_position.y
	var blue: Valve = null
	for v: Valve in _all(Valve):
		if v.kind == Valve.Kind.DRAIN:
			blue = v
	_teleport(46, 27)  # Remember the bank as safe ground.
	await _frames(20)
	hearts = GameState.hearts
	player._invulnerable_timer = 0.0
	await _scratch(blue)
	_teleport(50, 30)  # Down on the floor of the drained pool.
	await _frames(150)
	_check(not pool2.is_drained() and is_equal_approx(pool2.level, 1.0), "turning the blue valve again fills the pool")
	_check(raft2.global_position.y < resting - 32.0 and raft2.global_position.y < pool2.surface_y(),
			"the raft rises with the water (y %d -> %d)" % [resting, raft2.global_position.y])
	_check(GameState.hearts == hearts - 1 and player.global_position.y <= 28 * TILE and not pool2.area().has_point(player.global_position + Vector2(0, -2)),
			"a cat caught by the rising water goes back to the bank (%s)" % player.global_position)
	await _frames(60)
	await _scratch(blue)
	await _frames(150)
	_check(pool2.is_drained() and raft2.global_position.y > resting - 2.0, "and drains again, the raft settling back down")

	# Steam vent at cell 17: lifts the cat from the floor up past the ledge (row 13).
	_teleport(17, 27)
	var top := player.global_position.y
	for i in 150:
		await _frames(1)
		top = minf(top, player.global_position.y)
	_check(top < 12 * TILE, "the steam vent carries the cat up (to y=%d)" % top)
	# Drift right off the top of the column onto the ledge.
	await _hold(&"move_right", 40)
	await _frames(40)
	_check(player.is_on_floor() and absf(player.global_position.y - 13 * TILE) < 2.0,
			"and the cat can step off it onto the ledge (y=%d)" % player.global_position.y)


## Barn: the cat pushes hay bales; hoists lower under weight (the cat or a
## bale) and raise their partner, and stay put when balanced.
func _barn_checks() -> void:
	game.load_room(load("res://scenes/rooms/test_barn.tscn"))
	await _frames(5)
	for n in game.current_room.get_node("Entities").get_children():
		if n is Enemy:
			n.queue_free()
	GameState.new_game()
	await _frames(20)
	var bales := _all(HayBale)
	var hoists := _all(HoistPair)
	_check(bales.size() == 4 and hoists.size() == 2, "the barn room has 3 hay bales, a strapped stack and 2 hoists")

	var bale: HayBale = bales[0]
	for b: HayBale in bales:
		if absf(b.global_position.x - 10 * TILE) < 1.0:
			bale = b

	# Bales can't be clung to: in the air against a bale's side, pressing
	# into it, the cat neither wall climbs nor wall slides.
	GameState.unlock_ability(GameState.WALL_JUMP)
	GameState.unlock_ability(GameState.WALL_CLIMB)
	var clung := false
	player.global_position = Vector2(10 * TILE - 11, 27 * TILE - 2)
	_teleport_hold()
	Input.action_press(&"move_right")
	for i in 20:
		await _frames(1)
		clung = clung or player.state in [Player.State.WALL_CLIMB, Player.State.WALL_SLIDE]
	Input.action_release(&"move_right")
	_check(not clung, "the cat can't cling to the side of a hay bale")
	await _frames(20)

	# Pushing: walk into the bale at cells 10-11; it slides until the ledge at 16.
	_teleport(7, 27)
	await _hold(&"move_right", 60)
	_check(bale.global_position.x > 12 * TILE, "walking into a hay bale pushes it (x=%d)" % bale.global_position.x)
	await _hold(&"move_right", 120)
	_check(absf(bale.global_position.x - 14 * TILE) < 2.0, "the bale stops against the ledge (x=%d)" % bale.global_position.x)
	await _hold(&"move_left", 20)
	_check(absf(bale.global_position.x - 14 * TILE) < 2.0, "walking away doesn't pull it")

	# The hoist: A is flush with the floor at cells 28-30, B hangs at row 20.
	var hoist: HoistPair = hoists[0]
	_teleport(29, 27)
	await _frames(90)
	_check(is_equal_approx(hoist.offset, hoist.max_offset) and hoist.max_offset > 0.0,
			"the cat's weight lowers its platform all the way (%d px)" % hoist.offset)
	var b_top := hoist.b_start.y - hoist.offset
	_check(is_equal_approx(b_top, hoist.b_start.y - hoist.max_offset), "and raises the other one as far")
	await _hold(&"jump", 20)
	await _hold(&"move_left", 30)
	await _frames(60)
	_check(is_equal_approx(hoist.offset, hoist.max_offset), "with no weight on either, the hoist stays where it is")

	# A bale pushed onto the low platform holds it down.
	game.load_room(load("res://scenes/rooms/test_barn.tscn"))
	await _frames(20)
	hoist = _all(HoistPair)[0]
	var cart: HayBale = null
	for b: HayBale in _all(HayBale):
		if absf(b.global_position.x - 26 * TILE) < 1.0:
			cart = b
	_teleport(24, 27)
	Input.action_press(&"move_right")
	for i in 120:
		await _frames(1)
		if cart.global_position.x >= 28 * TILE + 8:
			break
	Input.action_release(&"move_right")
	await _hold(&"move_left", 10)
	await _frames(90)
	_check(is_equal_approx(hoist.offset, hoist.max_offset), "a hay bale on a hoist lowers it (%d px)" % hoist.offset)
	# The cat on top of the bale adds its weight to the platform's.
	player.global_position = cart.global_position + Vector2(16.0, -1.0)
	_teleport_hold()
	await _frames(20)
	_check(hoist.weight_on_a() == 2, "the cat on a bale on a hoist counts too (weight %d)" % hoist.weight_on_a())

	# The cat on the raised platform balances the bale: it stays up.
	var raised := hoist.b_start - Vector2(0.0, hoist.offset)
	player.global_position = raised + Vector2(24.0, -1.0)
	_teleport_hold()
	await _frames(60)
	_check(player.is_on_floor() and is_equal_approx(hoist.offset, hoist.max_offset),
			"the cat on the other side balances the bale, so it stays up")

	# Strapped bales: can't be pushed, weigh 2. They sit on hoist C, so C is
	# down and its partner D up; the cat alone on D can't bring it down.
	var heavy: HoistPair = _all(HoistPair)[1]
	var stack: HayBale = null
	for b: HayBale in _all(HayBale):
		if b.weight == 2:
			stack = b
	_check(stack != null and not stack.pushable and stack.size_cells == Vector2i(2, 4), "strapped bales are a 2x4 stack that can't be pushed")
	_check(heavy.weight_on_a() == 2 and is_equal_approx(heavy.offset, heavy.max_offset),
			"strapped bales weigh 2 and hold their hoist down (weight %d, %d px)" % [heavy.weight_on_a(), heavy.offset])
	player.global_position = heavy.b_start - Vector2(0.0, heavy.offset) + Vector2(24.0, -1.0)
	_teleport_hold()
	await _frames(60)
	_check(player.is_on_floor() and heavy.weight_on_b() == 1 and is_equal_approx(heavy.offset, heavy.max_offset),
			"the cat alone (1) can't outweigh strapped bales (2)")
	# Standing on top of the stack adds the cat's weight to it.
	player.global_position = stack.global_position + Vector2(16.0, -1.0)
	_teleport_hold()
	await _frames(20)
	_check(heavy.weight_on_a() == 3, "the cat on top of strapped bales counts too (weight %d)" % heavy.weight_on_a())
	# Walking into the stack doesn't move it.
	var stack_x := stack.global_position.x
	player.global_position = Vector2(stack.global_position.x - 11.0, stack.bottom_y())
	_teleport_hold()
	await _hold(&"move_right", 40)
	_check(is_equal_approx(stack.global_position.x, stack_x), "walking into strapped bales doesn't push them")


## Rooftop: the cat slides down steep roofs (and can jump while sliding, but
## not cling to them), crumbling tiles fall and grow back, wind pushes.
func _rooftop_checks() -> void:
	game.load_room(load("res://scenes/rooms/test_rooftop.tscn"))
	await _frames(5)
	for n in game.current_room.get_node("Entities").get_children():
		if n is Enemy:
			n.queue_free()
	GameState.new_game()
	GameState.unlock_ability(GameState.WALL_JUMP)
	GameState.unlock_ability(GameState.WALL_CLIMB)
	await _frames(5)

	# The left gable: "/" from cell 8 (row 27) up to the ridge at row 22.
	player.global_position = Vector2(11 * TILE + 8, 23 * TILE)
	_teleport_hold()
	var slid := false
	var clung := false
	Input.action_press(&"move_right")  # Pressing into the slope.
	for i in 90:
		await _frames(1)
		slid = slid or player.is_sliding()
		clung = clung or player.state in [Player.State.WALL_CLIMB, Player.State.WALL_SLIDE]
	Input.action_release(&"move_right")
	_check(slid, "the cat slides on a steep roof")
	_check(not clung, "and can't cling to it, even with Wall Climb")
	await _frames(60)
	_check(player.is_on_floor() and player.global_position.x < 9 * TILE and absf(player.global_position.y - 28 * TILE) < 2.0,
			"it ends up at the bottom of the roof (%s)" % player.global_position)

	# Jumping while sliding leaps up and away from the slope.
	player.global_position = Vector2(11 * TILE + 8, 23 * TILE)
	_teleport_hold()
	for i in 30:
		await _frames(1)
		if player.is_sliding():
			break
	var slide_y := player.global_position.y
	await _hold(&"jump", 10)
	_check(player.global_position.y < slide_y - 20.0 and player.velocity.x < 0.0,
			"jumping while sliding leaps up and away (rose %d px)" % (slide_y - player.global_position.y))
	await _frames(90)

	# Crumbling tiles: the bridge (cells 25-32, row 21) gives way under the cat
	# and grows back a few seconds later.
	var tile: CrumbleTile = null
	for t: CrumbleTile in _all(CrumbleTile):
		if absf(t.global_position.x - (28 * TILE + 8)) < 1.0:
			tile = t
	GameState.refill()
	player._invulnerable_timer = 0.0
	player.global_position = Vector2(28 * TILE + 8, 21 * TILE)
	_teleport_hold()
	await _frames(10)
	_check(tile.phase == CrumbleTile.Phase.SHAKING, "a crumbling tile starts to shake when the cat lands on it")
	await _frames(40)
	_check(tile.phase == CrumbleTile.Phase.FALLEN, "then falls away")
	_teleport(18, 27)
	await _frames(200)
	_check(tile.phase == CrumbleTile.Phase.SOLID, "and grows back after a few seconds")

	# Steady wind over the bridge blows left: standing still on the tower
	# top at cell 35 (row 20), the cat drifts left.
	player.global_position = Vector2(35 * TILE + 8, 21 * TILE)
	_teleport_hold()
	await _frames(10)
	var x0 := player.global_position.x
	await _frames(40)
	_check(player.global_position.x < x0 - 10.0, "steady wind pushes the cat (drifted %d px)" % (x0 - player.global_position.x))

	# Gusts come and go: calm (no push), then a gust (a strong push).
	var gust: WindZone = null
	for z: WindZone in _all(WindZone):
		if z.gusting:
			gust = z
	var seen_calm := false
	var seen_gust := false
	for i in 400:
		await _frames(1)
		seen_calm = seen_calm or (gust.phase == WindZone.Phase.CALM and gust.push() == 0.0)
		seen_gust = seen_gust or (gust.phase == WindZone.Phase.GUST and gust.push() > 100.0)
	_check(seen_calm and seen_gust, "gusts come and go")


## Park: mushrooms and trampolines launch the cat (trampolines higher),
## fountain jets toss it up when on, lily pads sink under it.
func _park_checks() -> void:
	game.load_room(load("res://scenes/rooms/test_park.tscn"))
	await _frames(5)
	for n in game.current_room.get_node("Entities").get_children():
		if n is Enemy:
			n.queue_free()
	GameState.new_game()
	await _frames(5)

	var mushroom_rise := await _bounce_height(Vector2(11 * TILE, 27 * TILE))
	_check(mushroom_rise > 100.0, "a mushroom launches the cat (%d px)" % mushroom_rise)
	var trampoline_rise := await _bounce_height(Vector2(19 * TILE, 27 * TILE))
	_check(trampoline_rise > mushroom_rise + 30.0, "a trampoline launches it higher (%d px)" % trampoline_rise)

	# Fountain jet at cell 31: standing on its nozzle, the cat is tossed up
	# when it comes on.
	var jet: FountainJet = _all(FountainJet)[0]
	_teleport(31, 27)
	var ground := player.global_position.y
	var top := ground
	var was_off := false
	for i in 300:
		await _frames(1)
		was_off = was_off or jet.phase == FountainJet.Phase.OFF
		top = minf(top, player.global_position.y)
	_check(was_off and ground - top > 100.0, "a fountain jet tosses the cat up when it comes on (%d px)" % (ground - top))

	# Lily pads: the cat can land on one, but it sinks sink_delay seconds later
	# and the cat ends up in the pond (a heart, back to the bank). Then it
	# floats again.
	var pad: FloatingPlatform = null
	for f: FloatingPlatform in _all(FloatingPlatform):
		if f.sinks and absf(f.global_position.x - 44 * TILE) < 1.0:
			pad = f
	_teleport(38, 27)
	await _frames(20)
	GameState.refill()
	player._invulnerable_timer = 0.0
	var hearts := GameState.hearts
	player.global_position = pad.global_position + Vector2(16.0, -1.0)
	_teleport_hold()
	await _frames(15)
	_check(player.is_on_floor() and GameState.hearts == hearts, "the cat can land on a lily pad")
	var sink_frames := int(pad.sink_delay * 60.0)
	await _frames(sink_frames - 30)
	_check(not pad.is_sunk() and GameState.hearts == hearts,
			"it holds the cat until sink_delay (%.1f s) is nearly up" % pad.sink_delay)
	await _frames(60)
	_check(GameState.hearts == hearts - 1 and player.global_position.x < 40 * TILE,
			"then the pad sinks and the cat ends up in the water, back on the bank (%s)" % player.global_position)
	await _frames(120)
	_check(not pad.is_sunk(), "the pad floats back up")
	# Hopping off doesn't stop the countdown: it sinks on time anyway.
	player.global_position = pad.global_position + Vector2(16.0, -1.0)
	_teleport_hold()
	await _frames(15)
	_teleport(38, 27)
	await _frames(sink_frames)
	_check(pad.is_sunk(), "a pad sinks sink_delay after the cat first lands, even if it hopped off")
	await _frames(120)
	_check(not pad.is_sunk(), "and floats back up")


## Drops the cat onto a bouncer just below `feet` and returns how high it flew.
func _bounce_height(feet: Vector2) -> float:
	player.global_position = feet - Vector2(0, 8)
	_teleport_hold()
	var start := feet.y
	var top := start
	for i in 80:
		await _frames(1)
		top = minf(top, player.global_position.y)
	await _frames(60)
	return start - top


## Dark Forest: a pressure root sinks its thorn wall (which closes again a
## moment after the cat steps off, and hurts if it closes on it); bee swarms
## stream out of their nests and hurt like a hazard.
func _dark_forest_checks() -> void:
	game.load_room(load("res://scenes/rooms/test_dark_forest.tscn"))
	await _frames(5)
	for n in game.current_room.get_node("Entities").get_children():
		if n is Enemy:
			n.queue_free()
	GameState.new_game()
	await _frames(5)
	var wall: ThornWall = _all(ThornWall)[0]

	# The closed wall (cells 20-21, rows 23-27) blocks the way.
	_teleport(17, 27)
	await _hold(&"move_right", 50)
	_check(player.global_position.x < 20 * TILE and wall.phase == ThornWall.Phase.CLOSED, "a closed thorn wall blocks the way")

	# Standing on the root (cell 14) opens it; running from there gets through.
	_teleport(14, 27)
	await _frames(40)
	_check(wall.is_open(), "standing on the pressure root sinks the thorn wall")
	var hearts := GameState.hearts
	await _hold(&"move_right", 70)
	_check(player.global_position.x > 22 * TILE and GameState.hearts == hearts,
			"the wall stays open long enough to run through (x=%d)" % player.global_position.x)
	await _frames(120)
	_check(wall.phase == ThornWall.Phase.CLOSED, "then grows shut again")

	# Closing on the cat hurts it and sends it back to safe ground.
	_teleport(14, 27)
	await _frames(40)
	_teleport(10, 27)  # Safe ground away from the wall.
	await _frames(20)
	player._invulnerable_timer = 0.0
	hearts = GameState.hearts
	player.global_position = Vector2(20 * TILE + 16, 28 * TILE)
	_teleport_hold()
	await _frames(150)
	_check(GameState.hearts == hearts - 1 and player.global_position.x < 20 * TILE,
			"a thorn wall growing back through the cat hurts it (%s)" % player.global_position)

	# Bees: the nest at cell 31 sends swarms down to the floor.
	GameState.refill()
	_teleport(31, 27)
	player._invulnerable_timer = 0.0
	hearts = GameState.hearts
	var hit := false
	var saw_swarm := false
	for i in 360:
		await _frames(1)
		for hive: BeeHive in _all(BeeHive):
			saw_swarm = saw_swarm or hive.get_child_count() > 0
		if GameState.hearts < hearts:
			hit = true
			break
	_check(saw_swarm and hit, "a bee swarm streams out of its nest and stings the cat")
	await _frames(60)
	_check(player.state != Player.State.DEAD and absf(player.global_position.y - 28 * TILE) < 2.0,
			"and the cat is put back on safe ground")

	# Swarms disperse at the end of their flight.
	_teleport(10, 27)
	var most := 0
	for i in 300:
		await _frames(1)
		for hive: BeeHive in _all(BeeHive):
			most = maxi(most, hive.get_child_count())
	var alive := 0
	for hive: BeeHive in _all(BeeHive):
		alive += hive.get_child_count()
	_check(most <= 3 and alive <= 4, "swarms disperse after flying their distance (at most %d at once)" % most)


## The right stick looks around: up to 60% of the screen, easing in, and
## springing back quickly when released; never past the room's edges.
func _camera_look_checks() -> void:
	game.load_room(load("res://scenes/rooms/test_alley.tscn"))
	await _frames(30)
	var cam: LookCamera = player.camera
	var limit := 640.0 * cam.look_fraction
	# The easing runs on real time, so sample by time rather than by frame.
	Input.action_press(&"look_right", 1.0)
	var at_quarter := await _look_after(cam, 0.25)
	var at_half := await _look_after(cam, 0.25)
	# It lands on the limit in a set time instead of creeping the last bit.
	var settle_time := log(1.0 + 1.0 / cam.settle) / cam.look_rate
	var held := await _look_after(cam, settle_time + 0.1 - 0.5)
	_check(absf(held - limit) < 0.5, "the right stick looks up to %d%% of the screen, arriving within %.1f s (%d of %d px)"
			% [roundi(cam.look_fraction * 100.0), settle_time, held, limit])
	_check(at_half - at_quarter < at_quarter * 0.6, "the look eases in, slowing near its limit (%d px, then +%d px)" % [at_quarter, at_half - at_quarter])
	Input.action_release(&"look_right")
	var back := await _look_after(cam, 0.25)
	_check(absf(back) < limit * 0.1, "and springs back quickly when the stick is let go (%d px left after 0.25 s)" % back)
	# At the room's left edge the view can't be pushed any further left.
	Input.action_press(&"look_left", 1.0)
	await _look_after(cam, 1.0)
	var left_edge := cam.get_screen_center_position().x - 320.0
	Input.action_release(&"look_left")
	var rest := await _look_after(cam, 0.5)
	_check(left_edge >= cam.limit_left - 0.5 and absf(rest) < 0.5, "looking never shows past the room's edge (view starts at x=%d)" % left_edge)
	await _one_screen_view_checks()


## A room a screen high (or less) keeps still up and down, wherever the cat
## is in it and wherever it looks; a taller one still follows it.
func _one_screen_view_checks() -> void:
	var moved: Array[String] = []
	var stuck: Array[String] = []
	var still := 0
	for file in DirAccess.get_files_at("res://scenes/rooms"):
		if not file.ends_with(".tscn") or file.begins_with("duel_"):
			continue
		game.load_room(load("res://scenes/rooms/" + file))
		await _frames(2)
		var cam: LookCamera = player.camera
		var bounds: Rect2 = game.current_room.get_bounds()
		player.set_physics_process(false)
		var views: Array[float] = []
		for part: float in [1.0, 0.0]:
			player.global_position = Vector2(bounds.get_center().x, lerpf(bounds.position.y + 40.0, bounds.end.y - 16.0, part))
			cam.snap()
			await _frames(2)
			views.append(cam.get_screen_center_position().y)
			Input.action_press(&"look_up" if part == 0.0 else &"look_down", 1.0)
			await _frames(20)
			views.append(cam.get_screen_center_position().y)
			Input.action_release(&"look_up" if part == 0.0 else &"look_down")
			await _frames(2)
		player.set_physics_process(true)
		var shift: float = views.max() - views.min()
		if bounds.size.y < 360.0 + 16.0:
			still += 1
			if shift > 0.01:
				moved.append("%s by %.1f px" % [file.get_basename(), shift])
		elif shift < 16.0:
			stuck.append(file.get_basename())
	_check(still > 10 and moved.is_empty(), "the view never moves up or down in the %d rooms a screen high (moved: %s)" % [still, ", ".join(moved)])
	_check(stuck.is_empty(), "and still follows the cat up the taller ones (stuck: %s)" % ", ".join(stuck))


## Waits `seconds` of game time, then returns the camera's sideways look.
func _look_after(cam: LookCamera, seconds: float) -> float:
	var until := GameState.game_time() + seconds
	while GameState.game_time() < until:
		await get_tree().physics_frame
	return cam.look.x


## Debug builds: RB goes to the next test room, LB to the previous one
## (wrapping round), on the controller as well as F4 / Shift+F4.
## RB and LB switch test rooms, but only with the debug controls on (View).
func _test_room_switching() -> void:
	var rooms: Array = game.TEST_ROOMS
	GameState.set_debug_controls(false)
	var start: int = rooms.find(game.current_room.scene_file_path)
	await _press_button(JOY_BUTTON_RIGHT_SHOULDER)
	_check(rooms.find(game.current_room.scene_file_path) == start, "with the debug controls off, RB doesn't switch rooms")
	await _press_button(JOY_BUTTON_BACK)
	_check("View debug" in game.hud.hint.text and "F8" not in game.hud.hint.text,
			"debug hints follow the gamepad that enabled them")
	await _hint_key()
	_check("F8 debug" in game.hud.hint.text and "View" not in game.hud.hint.text,
			"keyboard replaces gamepad hints in the open debug HUD")
	_check(GameState.debug_controls, "View turns the debug controls on")
	await _press_button(JOY_BUTTON_RIGHT_SHOULDER)
	var after_rb: int = rooms.find(game.current_room.scene_file_path)
	_check(after_rb == (start + 1) % rooms.size(), "RB goes to the next test room (%d -> %d)" % [start, after_rb])
	await _press_button(JOY_BUTTON_LEFT_SHOULDER)
	await _press_button(JOY_BUTTON_LEFT_SHOULDER)
	var after_lb: int = rooms.find(game.current_room.scene_file_path)
	_check(after_lb == posmod(start - 1, rooms.size()), "LB goes to the previous test room (%d -> %d)" % [start, after_lb])
	await _press_button(JOY_BUTTON_BACK)
	_check(not GameState.debug_controls, "and View turns them off again")
	_check(ControlHints.movement() == "Left stick / D-pad", "restored D-pad bindings stay compact")


func _hint_key() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_H
	key.physical_keycode = KEY_H
	for down in [true, false]:
		key.pressed = down
		Input.parse_input_event(key)
		await _frames(2)


func _press_button(button: JoyButton) -> void:
	var press := InputEventJoypadButton.new()
	press.button_index = button
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(3)
	var release := InputEventJoypadButton.new()
	release.button_index = button
	release.pressed = false
	Input.parse_input_event(release)
	await _frames(5)


## Stands the cat just left of `target` facing it, and scratches.
func _scratch(target: Node2D) -> void:
	player.global_position = target.global_position + Vector2(-18, 0)
	_teleport_hold()
	player._set_facing(1)
	await _frames(5)
	await _tap(&"attack")
	await _frames(5)


func _all(type: Variant) -> Array:
	var out := []
	for node in game.current_room.get_node("Entities").get_children():
		if is_instance_of(node, type) and not node.is_queued_for_deletion():
			out.append(node)
	return out


# --- Helpers ---------------------------------------------------------------------

## Clings to the tall wall, climbs for `n` frames (holding Dash if `sprint`) and
## returns (pixels climbed, stamina used).
func _climb_for(n: int, sprint: bool) -> Vector2:
	_teleport(69, 41)
	await _frames(10)
	Input.action_press(&"move_left")
	await _tap(&"jump")
	await _frames(10)
	Input.action_release(&"move_left")
	GameState.refill()
	var y0 := player.global_position.y
	if sprint:
		Input.action_press(&"dash")
	Input.action_press(&"move_up")
	await _frames(n)
	Input.action_release(&"move_up")
	Input.action_release(&"dash")
	var cat := player.get_node("Visual/Sprite") as AnimatedSprite2D
	var fast := sprint and GameState.has_ability(GameState.DASH)
	var expected := &"wall_sprint" if fast else &"wall_climb"
	_check(cat.animation == expected and cat.is_playing() and cat.rotation == 0.0
			and cat.flip_h == (player.facing > 0) and not cat.flip_v
			and cat.sprite_frames.get_frame_count(expected) == 8,
			"wall motion selects upright %s" % expected)
	var result := Vector2(y0 - player.global_position.y, GameState.max_stamina - GameState.stamina)
	await _frames(5)
	_check(cat.animation == &"wall_hang" and cat.is_playing() and cat.get_playing_speed() == 1.0
			and cat.sprite_frames.get_animation_loop(&"wall_hang"), "stopping starts the relaxed hang")
	var grip := cat.frame
	await _frames(10)
	_check(cat.frame != grip and cat.animation == &"wall_hang", "the idle hang advances")
	var stamina_before := GameState.stamina
	Input.action_press(&"move_down")
	await _frames(6)
	_check(player.state == Player.State.WALL_CLIMB and cat.animation == &"wall_slide"
			and cat.get_playing_speed() > 0.0 and cat.frame != 0,
			"holding down with Wall Climb plays the braced slide")
	_check(is_equal_approx(player.velocity.y, player.climb_speed)
			and is_equal_approx(GameState.stamina, stamina_before), "controlled descent keeps its speed and costs no stamina")
	Input.action_release(&"move_down")
	await _frames(3)
	_check(cat.animation == &"wall_hang", "releasing down resumes the relaxed hang")
	return result


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_failures.append(what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)


func _hold(action: StringName, n: int) -> void:
	Input.action_press(action)
	await _frames(n)
	Input.action_release(action)


## Holds jump (and taps it again mid-air if `second`) and returns peak height.
func _jump_peak(second: bool) -> float:
	var ground := player.global_position.y
	var best := ground
	Input.action_press(&"jump")
	for i in 90:
		await _frames(1)
		best = minf(best, player.global_position.y)
		if second and i == 20:
			Input.action_release(&"jump")
			await _frames(1)
			Input.action_press(&"jump")
	Input.action_release(&"jump")
	await _frames(20)
	return ground - best


func _teleport(cell_x: int, cell_y: int) -> void:
	player.global_position = Vector2(cell_x * TILE + 8, (cell_y + 1) * TILE)
	_teleport_hold()


func _teleport_hold() -> void:
	player.velocity = Vector2.ZERO
	player._change_state(Player.State.NORMAL)


func _nearest_rat(pos: Vector2) -> Node2D:
	var best: Node2D = null
	for n in game.current_room.get_node("Entities").get_children():
		if n is Enemy and (best == null or n.global_position.distance_to(pos) < best.global_position.distance_to(pos)):
			best = n
	return best


func _count(type: Variant) -> int:
	var n := 0
	for node in game.current_room.get_node("Entities").get_children():
		if is_instance_of(node, type) and not node.is_queued_for_deletion():
			n += 1
	return n


func _block_at(cell_x: int, cell_y: int) -> Node2D:
	var pos := Vector2(cell_x * TILE + 8, cell_y * TILE + 8)
	for n in game.current_room.get_node("Entities").get_children():
		if n is SoftBlock and n.global_position.distance_to(pos) < 1.0:
			return n
	return null


## The title screen: the game opens on it; up and down choose, accept picks;
## New Game does nothing yet, Test Rooms starts the game as it was (the AI
## arena); the background shots take turns.
func _title_checks() -> void:
	AudioMix.set_level("Music", 100)
	_check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/main/title.tscn", "the game opens on the title screen")
	var title: TitleScreen = load("res://scenes/main/title.tscn").instantiate()
	title.change_scene = false
	var started: Array[String] = []
	title.started.connect(func(path: String) -> void: started.append(path))
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	layer.add_child(title)
	await _frames(3)
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	var label := title.version_label
	var logo_right := title.size_or_viewport().x / 2.0 + TitleScreen.LOGO.get_width()
	_check(version.split(".").size() == 3 and label.text == "v" + version and label.position.x > title.size_or_viewport().x / 2.0
			and label.position.x + label.size.x < logo_right and label.position.y < TitleScreen.MENU_TOP,
			"the version (%s) is under the title, on the right" % label.text)
	var names := title.menu.options.map(func(o: TitleOption) -> String: return o.text)
	_check(names == ["New Game", "Arena", "Testing", "Difficulty: Easy", "Options"] and title.menu.selected == 0 and title.menu.options[0].selected and not title.menu.options[1].selected,
			"it offers New Game, Arena, Testing and Difficulty (Easy), New Game selected %s" % str(names))
	var picks := []
	for action: StringName in [&"nav_down", &"nav_down", &"nav_down", &"nav_up", &"nav_down", &"nav_up"]:
		await _tap_action(action)
		picks.append(title.menu.selected)
	_check(picks == [1, 2, 3, 2, 3, 2], "up and down (arrows, D-pad, W / S) move the selection, wrapping round (%s)" % str(picks))
	title.menu.select(4)
	await _tap_action(&"nav_ok")
	_check(title.options.visible and title.options.section == 0, "Options opens on Appearance")
	await _press_button(JOY_BUTTON_RIGHT_SHOULDER)
	_check(title.options.section == 1, "RB reaches Controls")
	_check(ControlHints.binding(&"jump") == "A" and ControlHints.binding(&"dash") == "B / RT",
			"consumed shoulder input selects only gamepad bindings")
	await _hint_key()
	_check(ControlHints.binding(&"jump") == "Space / Z" and ControlHints.movement() == "WASD / Arrows",
			"Controls updates to keyboard bindings without reopening")
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_X
	motion.axis_value = 0.1
	Input.parse_input_event(motion)
	await _frames(2)
	_check(ControlHints.scheme == ControlHints.Scheme.KEYBOARD, "stick drift leaves keyboard hints alone")
	motion.axis_value = 0.8
	Input.parse_input_event(motion)
	await _frames(2)
	_check(ControlHints.scheme == ControlHints.Scheme.GAMEPAD, "stick movement selects gamepad hints")
	motion.axis_value = 0.0
	Input.parse_input_event(motion)
	await _frames(2)
	var extra := InputEventJoypadButton.new()
	extra.button_index = JOY_BUTTON_LEFT_SHOULDER
	InputMap.action_add_event(&"jump", extra)
	_check(ControlHints.binding(&"jump") == "A / LB", "binding labels read changes to the live action map")
	InputMap.action_erase_event(&"jump", extra)
	await _press_button(JOY_BUTTON_LEFT_SHOULDER)
	_check(title.options.section == 0, "LB returns to Appearance")
	await _press_button(JOY_BUTTON_LEFT_SHOULDER)
	_check(title.options.section == 2, "LB wraps to Audio")
	await _tap_action(&"nav_down")
	await _tap_action(&"nav_left")
	var music_bus := AudioServer.get_bus_index("Music")
	_check(AudioMix.levels.Music == 95 and AudioServer.get_bus_volume_db(music_bus) < 0.0, "music adjusts independently")
	await _tap_action(&"nav_ok")
	AudioMix.load_levels()
	_check(AudioServer.is_bus_mute(music_bus) and not AudioServer.is_bus_mute(0), "mute persists independently of Master")
	await _tap_action(&"nav_ok")
	_check(AudioMix.levels.Music == 95, "unmute restores the previous level")
	await _tap_action(&"nav_right")
	await _press_button(JOY_BUTTON_RIGHT_SHOULDER)
	var original := GameState.coat
	await _tap_action(&"nav_ok")
	_check(GameState.coat != original and player.get_node("Visual/Sprite").sprite_frames == GameState.COATS[GameState.coat], "switching coats updates the player")
	var previous := GameState.eyes.duplicate()
	await _tap_action(&"nav_down")
	await _tap_action(&"nav_right")
	var selected := GameState.coat
	var changed := GameState.eyes[selected]
	var cat := player.get_node("Visual/Sprite") as AnimatedSprite2D
	_check(changed != previous[selected] and GameState.eyes[original] == previous[original],
			"eye controls change only the active coat")
	_check(cat.material == title.options._cats[selected].material and cat.material == title.options._faces[selected].material,
			"the player and both views of its coat share a palette")
	var config := ConfigFile.new()
	_check(config.load(GameState.COAT_PATH) == OK and config.get_value("eyes", str(selected)) == changed
			and config.get_value("appearance", "coat") == selected, "eye and coat settings save together")
	GameState._apply_eyes(selected, "unknown")
	_check(GameState.eyes[selected] == "Blue", "unknown saved eye colors fall back to blue")
	GameState.select_eyes(changed)
	GameState.select_eyes(previous[selected])
	await _tap_action(&"nav_up")
	_check_eye_keys()
	await _tap_action(&"nav_ok")
	await _tap_action(&"nav_back")
	_check(title.menu.visible and not title.options.visible and GameState.coat == original, "Back returns to title")
	# The stick: one step per push, however it wobbles past the threshold.
	title.menu.select(0)
	await _stick(0.9)
	var once := title.menu.selected
	for wobble: float in [0.6, 0.95, 0.55, 1.0]:  # pushed all along
		await _stick(wobble, 1)
	_check(once == 1 and title.menu.selected == 1, "the stick moves the selection once per push, not on every wobble")
	await _stick(0.0, 2)
	await _stick(0.9)
	_check(title.menu.selected == 2, "back to neutral, it can move again")
	await _stick(0.0, 2)
	# Held over, it steps again every stick_repeat (0.25 s).
	title.menu.select(0)
	await _stick(0.9)
	await _frames(int(title.menu.stick_repeat * 60) - 4)
	var before := title.menu.selected
	await _frames(8)
	_check(before == 1 and title.menu.selected == 2, "held over, it steps again after %.2f s" % title.menu.stick_repeat)
	title.menu.stick_repeat = 0.5
	title.menu.select(0)
	await _stick(0.0, 2)
	await _stick(0.9)
	await _frames(20)
	var slow := title.menu.selected
	await _frames(14)
	_check(slow == 1 and title.menu.selected == 2, "the timeout is configurable (0.5 s)")
	title.menu.stick_repeat = 0.25
	await _stick(-0.9)
	var flicked := title.menu.selected
	await _stick(0.0, 2)
	_check(flicked == 1, "up on the stick goes up, even flicked straight from down")
	title.menu.select(1)
	_check(title.menu.options[1].selected and not title.menu.options[0].selected, "only the selected option glows")
	# Difficulty: picking it, or left / right on it, steps the setting
	# (Easy, Normal, Hard, round); it starts nothing.
	title.menu.select(3)
	var steps := []
	for action: StringName in [&"nav_ok", &"nav_right", &"nav_right", &"nav_left", &"nav_left"]:
		await _tap_action(action)
		steps.append(title.menu.options[3].text.get_slice(": ", 1))
	_check(steps == ["Normal", "Hard", "Easy", "Hard", "Normal"] and GameState.difficulty == GameState.Difficulty.NORMAL
			and started.is_empty(), "Difficulty steps through Easy, Normal and Hard %s" % str(steps))
	await _tap_action(&"nav_left")
	_check(GameState.difficulty == GameState.Difficulty.EASY and GameState.resets_room_on_death() == false,
			"back to Easy (the default), where dying doesn't reset the room")
	# New Game starts the story; Test World and Test Rooms, those.
	title.menu.select(0)
	await _tap_action(&"nav_ok")
	await _frames(30)
	_check(started == [WorldData.START[WorldData.STORY]] and started[0].ends_with("house_parlour.tscn") and title._world == WorldData.STORY,
			"New Game starts the story, in the parlour")
	title.leaving = false
	title.menu.enabled = true
	title._fade.color.a = 0.0
	title.menu.select(2)
	await _tap_action(&"nav_ok")
	_check(title.testing.visible and not title.menu.visible, "Testing opens the developer menu")
	await _tap_action(&"nav_ok")
	await _frames(30)
	_check(started.size() == 2 and started[1] == WorldData.START[WorldData.TEST] and title._world == WorldData.TEST, "Test World, the test world, in its hub")
	title.leaving = false
	title.menu.enabled = true
	title._fade.color.a = 0.0
	title.menu.options[2].hovered.emit()
	_check(title.menu.selected == 2, "the mouse selects an option it's over")
	await _tap_action(&"nav_ok")
	title.testing.select(1)
	await _tap_action(&"nav_ok")
	await _frames(30)
	_check(started.size() == 3 and started[2] == TitleScreen.TEST_ROOM and TitleScreen.TEST_ROOM.ends_with("test_arena.tscn"),
			"Test Rooms starts in the AI arena, as it did")
	# Picking an option that takes the menu away at once (Exit on the pause
	# map leaves the scene) mustn't trip over the menu being gone.
	var holder := Control.new()
	layer.add_child(holder)
	var gone := MenuList.new(["Leave"])
	holder.add_child(gone)
	var picked := []
	gone.chosen.connect(func(_i: int) -> void:
			picked.append(true)
			holder.remove_child(gone))
	await _tap_action(&"nav_ok")
	_check(picked.size() == 1 and not gone.is_inside_tree(), "an option that takes its menu away is picked cleanly")
	gone.free()
	holder.queue_free()
	title._shot_clock = TitleScreen.SHOT_TIME - 0.01
	await _frames(3)
	var next := title.current_shot()
	await _frames(int(TitleScreen.FADE_TIME * 60) + 5)
	_check(next == 1 and is_equal_approx(title._shots[1].modulate.a, 1.0) and title._shots[0].modulate.a == 0.0,
			"the background shots take turns, fading from one to the next")
	layer.queue_free()
	WorldData.use(WorldData.TEST)
	await _frames(2)


## The left stick's up / down (positive is down), held for `frames`.
func _stick(y: float, frames := 2) -> void:
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_Y
	motion.axis_value = y
	Input.parse_input_event(motion)
	await _frames(frames)


func _tap_action(action: StringName) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(2)
	var release := InputEventAction.new()
	release.action = action
	release.pressed = false
	Input.parse_input_event(release)
	await _frames(2)


## The test world: rooms linked by portals (tools/world/world.json, built
## into data/world.json by tools/world.py).
const HUB := "res://scenes/rooms/test_world_hub.tscn"


## Where the cat was, and how it was moving, the moment it came through its
## last portal.
var _entry := {}


func _world_checks() -> void:
	game.entered_through.connect(func(_id: String, _p: String) -> void:
			_entry = {"pos": player.global_position, "vel": player.velocity})
	WorldData.forget()
	var ids := WorldData.rooms().keys()
	_check(ids.size() >= 6 and WorldData.has_room("test_world_hub"), "the world's rooms load (%d)" % ids.size())
	# Every world room's scene matches the world data: its size, and an
	# opening in its terrain at every portal.
	var bad := []
	for id: String in ids:
		var info := WorldData.room(id)
		var room: Room = load(info.scene).instantiate()
		add_child(room)
		if room.size_tiles != Vector2i(int(info.tiles[0]), int(info.tiles[1])) or room.room_id != id:
			bad.append("%s size" % id)
		for pid: String in info.portals:
			var p: Dictionary = info.portals[pid]
			for i in int(p.length):
				var cell := Vector2i.ZERO
				match p.side:
					"N": cell = Vector2i(int(p.start) + i, 0)
					"S": cell = Vector2i(int(p.start) + i, int(info.tiles[1]) - 1)
					"W": cell = Vector2i(0, int(p.start) + i)
					"E": cell = Vector2i(int(info.tiles[0]) - 1, int(p.start) + i)
				if room.terrain.get_cell_source_id(cell) != -1 and room.terrain.get_cell_tile_data(cell) != null \
						and room.terrain.get_cell_tile_data(cell).get_collision_polygons_count(0) > 0:
					bad.append("%s:%s" % [id, pid])
					break
		room.free()
	_check(bad.is_empty(), "every room's scene matches the world: its size, and an opening at each portal %s" % str(bad))
	# Links: two openings on one side to two portals of one room, two to two
	# rooms, up and down, and a link set by hand.
	var links := {
		"test_world_hub:W8": ["test_world_west", "E8"], "test_world_hub:W18": ["test_world_west", "E18"],
		"test_world_hub:E4": ["test_world_east_a", "W4"], "test_world_hub:E18": ["test_world_east_b", "W6"],
		"test_world_hub:N18": ["test_world_up", "S18"], "test_world_hub:S30": ["test_world_down", "N30"],
		"test_world_down:E18": ["test_world_west", "W18"],
	}
	var wrong := []
	for k: String in links:
		var to := WorldData.target(k.get_slice(":", 0), k.get_slice(":", 1))
		if to != links[k]:
			wrong.append("%s -> %s" % [k, str(to)])
	_check(wrong.is_empty(), "portals link to the room beside them, or where a link sends them %s" % str(wrong))
	GameState.unlock_all_abilities()
	game.load_room(load(HUB))
	await _frames(5)
	_check(game.current_room_id == "test_world_hub" and GameState.visited_rooms.has("test_world_hub"), "the hub is in the world, and visited")
	_teleport(8, 21)
	await _frames(5)
	var ladder_cat := player.get_node("Visual/Sprite") as AnimatedSprite2D
	var ladder_frames := ladder_cat.sprite_frames
	var cycle_time := ladder_frames.get_frame_count(&"ladder_climb") / ladder_frames.get_animation_speed(&"ladder_climb")
	await _hold(&"move_up", 18)
	_check(is_equal_approx(ladder_cat.get_playing_speed() / cycle_time, 2.5)
			and is_equal_approx(player.velocity.y, -100.0), "ladder ascent advances two strides per 40 pixels")
	_check(player.state == Player.State.LADDER and ladder_cat.animation == &"ladder_climb"
			and ladder_cat.rotation == 0.0 and ladder_cat.get_playing_speed() > 0.0,
			"hub ladder plays the upright rear-view climb")
	await _frames(4)
	_check(not ladder_cat.is_playing() and ladder_cat.frame == 0, "resting on a ladder holds the grip")
	await _hold(&"move_down", 9)
	_check(is_equal_approx(ladder_cat.get_playing_speed() / cycle_time, -2.5) and ladder_cat.frame != 0,
			"ladder descent reverses the climb")
	await _hold(&"move_up", 45)
	_check(absf(player.position.y - 18 * TILE) < 1.0, "hub ladder reaches the first platform")
	await _hold(&"move_right", 8)
	_check(player.state == Player.State.NORMAL and ladder_cat.animation != &"ladder_climb",
			"stepping onto the platform restores movement")
	# Out the right, upper opening (from its ledge) into the room it faces.
	await _walk_out("test_world_hub", Vector2(36 * TILE, 7 * TILE), &"move_right")
	var into: Vector2 = _entry.pos
	var still_moving: bool = _entry.vel.x > 50.0
	_check(game.current_room_id == "test_world_east_a" and absf(into.x - Game.ENTRY_INSET) < 1.0 and absf(into.y - 7 * TILE) < 3.0 and still_moving,
			"out of the upper right opening into the room beside it, at the same height, still moving (%s)" % str(into))
	_check(not get_tree().paused and not game.crossing and game._fade.color.a < 0.01, "the fade's done and the game's going again")
	await _walk_out("test_world_east_a", Vector2(3 * TILE, 7 * TILE), &"move_left")
	_check(game.current_room_id == "test_world_hub" and absf(_entry.pos.x - (40 * TILE - Game.ENTRY_INSET)) < 1.0,
			"and back the way it came")
	# The lower right opening goes to a different room.
	await _walk_out("test_world_hub", Vector2(35 * TILE, 22 * TILE), &"move_right")
	_check(game.current_room_id == "test_world_east_b" and absf(player.global_position.y - 10 * TILE) < 3.0,
			"the lower right opening leads to a different room")
	# The two left openings go to two portals of one room.
	await _walk_out("test_world_hub", Vector2(4 * TILE, 22 * TILE), &"move_left")
	var lower := [game.current_room_id, roundi(player.global_position.y / TILE)]
	await _walk_out("test_world_hub", Vector2(4 * TILE, 11 * TILE), &"move_left")
	var upper := [game.current_room_id, roundi(player.global_position.y / TILE)]
	_check(lower == ["test_world_west", 22] and upper == ["test_world_west", 11],
			"the two left openings lead to the two openings of one room (%s, %s)" % [str(lower), str(upper)])
	# Down through the pit: still falling at the top of the room below.
	game.load_room(load(HUB))
	player.place_at(Vector2(31 * TILE + 8, 21 * TILE))
	var fell := await _until_room("test_world_down", 90)
	_check(fell and _entry.pos.y < 3 * TILE and _entry.vel.y > 0.0, "down through the pit into the room below, still falling")
	# Up through its ceiling: the cat hops onto the floor beside the pit.
	player.place_at(Vector2(31 * TILE + 8, 3 * TILE))
	await _frames(3)
	Input.action_press(&"jump")
	var rose := await _until_room("test_world_hub", 60)
	Input.action_release(&"jump")
	var landed := false
	for i in 90:
		await _frames(1)
		if player.is_on_floor():
			landed = true
			break
	_check(rose and landed and game.current_room_id == "test_world_hub" and player.global_position.y <= 22 * TILE + 1.0,
			"up through a ceiling opening, it hops onto the floor beside it (%s)" % str(player.global_position))
	# Up through the hub's ceiling the same way.
	player.place_at(Vector2(19 * TILE + 8, 3 * TILE))
	await _frames(3)
	Input.action_press(&"jump")
	rose = await _until_room("test_world_up", 60)
	Input.action_release(&"jump")
	landed = false
	for i in 90:
		await _frames(1)
		if player.is_on_floor():
			landed = true
			break
	_check(rose and landed and game.current_room_id == "test_world_up", "and up into the room above, landing beside the opening")
	# A link set by hand: out of the room below's right side, into the west
	# room's left.
	game.load_room(load("res://scenes/rooms/test_world_down.tscn"))
	await _walk_out("test_world_down", Vector2(36 * TILE, 22 * TILE), &"move_right")
	_check(game.current_room_id == "test_world_west" and absf(_entry.pos.x - Game.ENTRY_INSET) < 1.0 and _entry.vel.x > 0.0,
			"a link set by hand: out of one room's right side into a room it doesn't touch")
	# The map: pausing shows it, centred on the cat, with the rooms visited.
	await _frames(10)
	await _tap_action(&"pause")
	var map: MapScreen = game.hud.map_screen
	var at: Variant = map.cat_world()
	var r := WorldData.rect("test_world_west")
	_check(get_tree().paused and map.visible and at != null and Rect2(r).has_point(at) and map.center.is_equal_approx(at),
			"pausing shows the map, centred on the cat in its room")
	# The map's grid isn't the rooms' tiles: the cat shows at the same share
	# of its room's box as of the room.
	var bounds: Rect2 = game.current_room.get_bounds()
	var keep := player.global_position
	player.global_position = bounds.position + bounds.size * Vector2(0.25, 0.75) + Vector2(0.0, Player.BODY_HEIGHT / 2.0)
	var share: Vector2 = (map.cat_world() - Vector2(r.position)) / Vector2(r.size)
	player.global_position = keep
	_check(WorldData.tiles("test_world_west") == Vector2i(40, 23) and r.size == Vector2i(4, 2) and share.is_equal_approx(Vector2(0.25, 0.75)),
			"the cat shows at the same share of its room's box as of the room (%s)" % str(share))
	var shown := map.shown_rooms()
	_check(shown.has("test_world_west") and shown.has("test_world_east_a") and shown.size() == GameState.visited_rooms.size(),
			"it shows the rooms visited (%d)" % shown.size())
	# The links run round the rooms: straight runs and square bends from
	# portal to portal, never across a box.
	var routes_ok := true
	var routed := 0
	for id: String in WorldData.rooms():
		for pid: String in WorldData.portals(id):
			var to := WorldData.target(id, pid)
			if to.is_empty():
				continue
			var pts := WorldData.route(id, pid)
			routed += 1
			if pts.size() < 2 or WorldData.route_direct(id, pid) \
					or not pts[0].is_equal_approx(WorldData.portal_point(id, pid)) \
					or not pts[pts.size() - 1].is_equal_approx(WorldData.portal_point(to[0], to[1])):
				routes_ok = false
				continue
			for k in pts.size() - 1:
				if not (is_equal_approx(pts[k].x, pts[k + 1].x) or is_equal_approx(pts[k].y, pts[k + 1].y)):
					routes_ok = false
				for other: String in WorldData.rooms():
					if MapScreen.clip_to_box(pts[k], pts[k + 1], Rect2(WorldData.rect(other))) != null:
						routes_ok = false
	_check(routed > 0 and routes_ok, "the map's links run round the rooms, in straight runs and square bends (%d)" % routed)
	# Where two cross, one goes under: the up-and-down one, or the fainter.
	var across := {"points": PackedVector2Array([Vector2(0, 1), Vector2(4, 1)]), "color": Color.WHITE}
	var down := {"points": PackedVector2Array([Vector2(2, 0), Vector2(2, 3)]), "color": Color.WHITE}
	var faint_across := {"points": across.points, "color": Color(1, 1, 1, 0.3)}
	var bend := {"points": PackedVector2Array([Vector2(0, 0), Vector2(0, 1), Vector2(-2, 1)]), "color": Color.WHITE}
	var cut := MapScreen.crossings([across, down])
	var faint := MapScreen.crossings([faint_across, down])
	_check(cut.keys() == [1] and cut[1].get(0, []) == [Vector2(2, 1)] and faint.keys() == [0]
			and MapScreen.crossings([across, bend]).is_empty(),
			"where two links cross, one goes under the other, with a gap in it (%s, %s)" % [cut, faint])
	var before := map.scale_px()
	var key := InputEventKey.new()
	key.physical_keycode = KEY_EQUAL
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(2)
	var zoomed := map.scale_px() > before
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	Input.action_press(&"nav_pan_right")
	await _frames(20)
	Input.action_release(&"nav_pan_right")
	_check(zoomed and map.center.x > at.x + 1.0, "it zooms, and the right stick pans")
	# The zoom is smooth: a press of + eases in a little, to no set step;
	# held, it keeps on zooming, and stops at its limits.
	await _frames(30)
	var nudged := map.scale_px()
	# (the nudge, and a little more for the frames + was held)
	var eased := nudged >= MapScreen.START_SCALE * MapScreen.ZOOM_NUDGE - 0.01 and nudged < MapScreen.START_SCALE * MapScreen.ZOOM_NUDGE * 1.1 \
			and map.zoom == map.zoom_target
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.5)
	await _frames(5)
	var pulled := map.scale_px()
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _frames(90)
	var top := map.scale_px()
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _frames(20)
	var out := map.scale_px()
	await _frames(120)
	var bottom := map.scale_px()
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _frames(10)
	_check(eased and pulled > nudged and top == MapScreen.MAX_SCALE and out > MapScreen.MIN_SCALE and out < top
			and bottom == MapScreen.MIN_SCALE and map.scale_px() == bottom,
			"the zoom is smooth: a press eases in, a trigger zooms as far as it's pulled, to its limits and no further (%.2f %.2f %.2f %.2f %.2f)" % [nudged, pulled, top, out, bottom])
	map.zoom_to(MapScreen.START_SCALE, map.size / 2.0)
	# Its menu: Continue and Exit, worked like the title screen's.
	var names := map.menu.options.map(func(o: TitleOption) -> String: return o.text)
	_check(names == ["Continue", "Journal", "Options", "Exit"] and map.menu.selected == 0 and map.menu.is_visible_in_tree(),
			"at the bottom, a menu: Continue, Journal, Options and Exit, Continue selected")
	await _tap_action(&"nav_ok")
	_check(not get_tree().paused and not map.visible, "Continue goes back to the game")
	await _tap_action(&"pause")
	await _stick(0.9)
	await _stick(0.0, 2)
	await _tap_action(&"nav_down")
	await _tap_action(&"nav_ok")
	_check(map.options.visible and get_tree().paused, "pause Options holds gameplay")
	_check(map.z_index > game.hud.lesson.z_index, "tutorial text stays behind the Options tabs")
	await _tap_action(&"nav_back")
	_check(not map.options.visible and map.visible and get_tree().paused, "Back returns to paused map")
	await _tap_action(&"nav_down")
	var exits := []
	game.exit_to_title_scene = false
	game.exited.connect(func() -> void: exits.append(true), CONNECT_ONE_SHOT)
	var on_exit := map.menu.selected
	await _tap_action(&"nav_ok")
	_check(on_exit == 3 and exits.size() == 1 and not get_tree().paused, "Exit (chosen with the stick and A) goes back to the title screen")
	await _tap_action(&"pause")
	await _tap_action(&"pause")
	_check(not get_tree().paused and not map.visible, "and Start closes the map too")
	game.exit_to_title_scene = true
	# A game started with New Game: the debug controls work, but LB / RB don't
	# switch test rooms.
	game.test_rooms = false
	GameState.set_debug_controls(true)
	var room_before: String = game.current_room_id
	await _press_button(JOY_BUTTON_RIGHT_SHOULDER)
	await _press_button(JOY_BUTTON_LEFT_SHOULDER)
	_check(game.current_room_id == room_before, "in a New Game, LB / RB don't switch test rooms")
	GameState.set_debug_controls(false)
	game.test_rooms = true
	_check(not game.TEST_ROOMS.has(HUB), "and the test world isn't one of the test rooms")


## The cat at `at` (its feet) in room `id`, walking `dir` until it's in
## another room (or 3 s pass).
func _walk_out(id: String, at: Vector2, dir: StringName) -> void:
	if game.current_room_id != id:
		game.load_room(load(WorldData.room(id).scene))
	player.place_at(at)
	await _frames(5)
	Input.action_press(dir)
	await _until_room("", 180, id)
	Input.action_release(dir)
	await _frames(15)


## Waits until the cat's in room `id` (or, with `from`, any room but that
## one) and the crossing's done; false if `frames` pass first.
func _until_room(id: String, frames: int, from := "") -> bool:
	for i in frames:
		await _frames(1)
		var there: bool = game.current_room_id != from if from != "" else game.current_room_id == id
		if there and not game.crossing:
			return true
	return false


const WORLD_ROOMS := ["hub", "up", "down", "west", "east_a", "east_b", "stairwell", "attic", "kitchen", "pantry", "cellar", "garden"]


## What's in the test world's rooms: enemies (all but the hub), hazards,
## portals that only partly line up, the Double Jump shrine and the ledges
## that need it.
func _test_world_checks() -> void:
	GameState.clear_abilities()
	WorldData.forget()
	# Enemies: none in the hub; in every other room, of the house's types,
	# mostly normal, some elite and ultra. Hazards in some rooms.
	var empty := []
	var foreign := []
	var ranks := {}
	var hazards := 0
	for r: String in WORLD_ROOMS:
		var room: Room = load("res://scenes/rooms/test_world_%s.tscn" % r).instantiate()
		var enemies: Array[Node] = room.find_children("*", "BestiaryEnemy", true, false)
		if (r == "hub") != enemies.is_empty():
			empty.append(r)
		for e: BestiaryEnemy in enemies:
			if not ZonePools.POOLS[WorldData.room("test_world_" + r).zone].has(e.creature_id):
				foreign.append(e.creature_id)
			if e.foe_id == "":
				ranks[e.rank] = ranks.get(e.rank, 0) + 1
		if room.find_children("*", "Spikes", true, false).size() > 0:
			hazards += 1
		room.free()
	_check(empty.is_empty() and foreign.is_empty(), "enemies in every test world room but the hub, all of their zone's types %s %s" % [str(empty), str(foreign)])
	_check(hazards >= 5, "hazards in some of the rooms (%d)" % hazards)
	_check(ranks.keys() == [Enemy.Rank.NORMAL], "all at normal rank, for now, but the named ones %s" % str(ranks))
	# A spawn point by every portal, on safe ground: standing on something,
	# well inside the room, nothing hazardous within 3 tiles; and no enemy
	# placed nearer one than SpawnRules allows.
	var missing := []
	var unsafe := []
	var near := []
	for r: String in WORLD_ROOMS:
		var id := "test_world_" + r
		var room: Room = load(WorldData.room(id).scene).instantiate()
		add_child(room)
		await _frames(1)
		for pid: String in WorldData.portals(id):
			var name := StringName("Portal" + pid)
			if not room.has_spawn(name):
				missing.append("%s:%s" % [id, pid])
				continue
			var at := room.get_spawn(name)
			var cell := Vector2i(at / TILE) - Vector2i(0, 1)
			var under := room.terrain.get_cell_source_id(cell + Vector2i.DOWN) != -1
			var inside := cell.x >= 2 and cell.x < room.size_tiles.x - 2
			var clear := true
			for h in room.find_children("*", "Spikes", true, false):
				if (h as Node2D).global_position.distance_to(at - Vector2(0, TILE / 2.0)) < 3.5 * TILE:
					clear = false
			for w in room.find_children("*", "Water", true, false):
				var pool := Rect2((w as Node2D).global_position, Vector2((w as Water).size_cells) * TILE).grow(3 * TILE)
				if pool.has_point(at):
					clear = false
			if not (under and inside and clear):
				unsafe.append("%s:%s" % [id, pid])
		near.append_array(SpawnRules.violations(room))
		room.queue_free()
	await _frames(1)
	_check(missing.is_empty(), "every portal in the world has a spawn point %s" % str(missing))
	_check(unsafe.is_empty(), "each stands on ground, well inside the room, clear of hazards %s" % str(unsafe))
	_check(near.is_empty(), "no enemy is placed nearer a spawn point than SpawnRules allows %s" % str(near))
	_check(SpawnRules.min_distance("rat_grey", Enemy.Rank.NORMAL) > SpawnRules.min_distance("slime_green", Enemy.Rank.NORMAL)
			and SpawnRules.min_distance("ooze_rot", Enemy.Rank.NORMAL) == SpawnRules.MIN_DISTANCE
			and SpawnRules.time_to_hit("rat_grey", 0, SpawnRules.min_distance("rat_grey", 0)) >= SpawnRules.REACT,
			"fast enemies must be placed further off than slow ones, never nearer than 6 tiles")
	# Cat beds are stricter: no enemy within its attack distance of one.
	var no_attack := SpawnRules.THREATS.keys().filter(func(id: String) -> bool:
			var a: Variant = SpawnRules.THREATS[id].get("attack")
			return not a is float and not (a is Array and a.size() == 3))
	_check(no_attack.is_empty(), "every enemy type has an attack distance %s" % str(no_attack))
	var made := Node2D.new()
	var spots := Node2D.new()
	spots.name = "Spawns"
	made.add_child(spots)
	for n: String in ["Bed", "PortalW8"]:
		var spot := Marker2D.new()
		spot.name = n
		spots.add_child(spot)
	var caster := (load("res://scenes/enemies/bestiary_enemy.tscn") as PackedScene).instantiate() as BestiaryEnemy
	caster.creature_id = "wisp_arcane"  # casts from 160 px, slowly
	made.add_child(caster)
	caster.position.x = 158.0
	var inside := SpawnRules.violations(made).map(func(v: Array) -> String: return v[1])
	caster.position.x = 162.0
	var outside := SpawnRules.violations(made)
	made.free()
	_check(inside == ["Bed"] and outside.is_empty(), "an enemy may be by a portal, but not within its attack distance of a bed %s %s" % [str(inside), str(outside)])
	_check(SpawnRules.min_bed_distance("skull_ember", Enemy.Rank.ELITE) > SpawnRules.min_bed_distance("skull_ember", Enemy.Rank.NORMAL)
			and SpawnRules.min_bed_distance("jelly_frost", Enemy.Rank.NORMAL) >= SpawnRules.MIN_DISTANCE,
			"it goes by rank, and never less than the usual 6 tiles")
	# Portals that only partly line up on the world grid, each still linking
	# both ways.
	var partial := []
	for k: String in ["test_world_up:E4", "test_world_stairwell:S26", "test_world_down:E9", "test_world_kitchen:E6"]:
		var id := k.get_slice(":", 0)
		var pid := k.get_slice(":", 1)
		var to := WorldData.target(id, pid)
		var a: Array = WorldData.room(id).portals[pid].world
		var b: Array = WorldData.room(to[0]).portals[to[1]].world
		var back := WorldData.target(to[0], to[1])
		var pa := WorldData.rect(id).position
		var pb := WorldData.rect(to[0]).position
		var along := 1 if pid[0] in ["W", "E"] else 0
		var a0 := pa[along] + int(a[0])
		var b0 := pb[along] + int(b[0])
		var a1 := pa[along] + int(a[1])
		var b1 := pb[along] + int(b[1])
		if back == [id, pid] and maxi(a0, b0) < mini(a1, b1) and (a0 != b0 or a1 != b1):
			partial.append(k)
	_check(partial.size() == 4, "portals that only partly line up still link, both ways (%s)" % str(partial))
	_check(WorldData.target("test_world_east_a", "E7") == ["test_world_stairwell", "W6"]
			and WorldData.target("test_world_east_b", "E6") == ["test_world_stairwell", "W15"]
			and WorldData.target("test_world_attic", "S36") == ["test_world_stairwell", "N22"],
			"two passages into one tall room at different heights, and the attic over it")
	if not game.entered_through.is_connected(_on_entered):
		game.entered_through.connect(_on_entered)
	GameState.god_mode = true  # the enemies would get in the way
	# Up through a floor opening right by either edge, drifting that way: the
	# cat still hops onto the floor beside it (it used to catch on the
	# floor's edge and drop back).
	var hops := []
	for side: Array in [[30 * TILE + 11.0, &"move_left"], [33 * TILE - 11.0, &"move_right"]]:
		game.load_room(load("res://scenes/rooms/test_world_down.tscn"))
		game.clear_enemies()
		player.place_at(Vector2(side[0], 3 * TILE))
		await _frames(3)
		Input.action_press(&"jump")
		await _frames(2)
		Input.action_press(side[1])
		var up := await _until_room("test_world_hub", 60)
		Input.action_release(&"jump")
		Input.action_release(side[1])
		var on_floor := false
		for i in 120:
			await _frames(1)
			if player.is_on_floor() and not player.is_hopping():
				on_floor = true
				break
		var px := player.global_position.x
		hops.append(up and on_floor and game.current_room_id == "test_world_hub"
				and absf(player.global_position.y - 22 * TILE) < 1.5 and (px < 30 * TILE or px > 33 * TILE))
	_check(hops == [true, true], "up through a floor opening by either edge, onto the floor beside it %s" % str(hops))
	# Walking on into a row of hazards while it can't be hurt (just after a
	# hit) still sends it back, and doesn't carry the safe spot along: the
	# cat can't get through by taking damage.
	GameState.god_mode = false
	game.load_room(load("res://scenes/rooms/test_world_west.tscn"))
	game.clear_enemies()
	player.place_at(Vector2(4 * TILE, 22 * TILE))
	await _frames(20)
	var furthest := 0.0
	var safe_furthest := 0.0
	Input.action_press(&"move_right")
	for i in 600:
		await _frames(1)
		GameState.refill()
		furthest = maxf(furthest, player.global_position.x)
		safe_furthest = maxf(safe_furthest, player._last_safe_position.x)
	Input.action_release(&"move_right")
	_check(furthest < 12 * TILE and safe_furthest < 8 * TILE - 8.0,
			"walking on into toy bricks, the cat never gets past them, nor its safe spot into them (%d, %d px)" % [furthest, safe_furthest])
	GameState.god_mode = true
	# A wide archway into a small opening: the cat comes out of the smaller
	# one, on the pantry's floor.
	await _walk_out("test_world_kitchen", Vector2(47 * TILE, 16 * TILE), &"move_right")
	_check(game.current_room_id == "test_world_pantry" and absf(_entry.pos.y - 11 * TILE) < 3.0,
			"out of a wide archway into a smaller opening, on its floor (%s)" % str(_entry.get("pos")))
	# A doorway at the bottom of one wall into one near the top of another.
	await _walk_out("test_world_east_a", Vector2(37 * TILE, 11 * TILE), &"move_right")
	_check(game.current_room_id == "test_world_stairwell" and _entry.pos.y > 6 * TILE and _entry.pos.y <= 10 * TILE + 1.0,
			"into an opening at another height, inside it (%s)" % str(_entry.get("pos")))
	# The ledges that need Double Jump: too high for a jump, not for two.
	var gates := [["test_world_stairwell", Vector2(17 * TILE + 8, 10 * TILE), 4 * TILE],
			["test_world_up", Vector2(29 * TILE + 8, 14 * TILE), 8 * TILE]]
	var single := []
	var double := []
	for g: Array in gates:
		single.append(await _jump_for(g[0], g[1], g[2], false))
		double.append(await _jump_for(g[0], g[1], g[2], true))
	_check(single == [false, false], "a jump can't reach the Double Jump ledges %s" % str(single))
	_check(double == [true, true], "a double jump can %s" % str(double))
	# The shrine: walking into it finds Double Jump, the banner says so and
	# the game holds still until a press (after a moment).
	GameState.clear_abilities()
	game.load_room(load("res://scenes/rooms/test_world_kitchen.tscn"))
	await _frames(3)
	var shrine := game.current_room.find_child("DoubleJumpShrine", true, false) as AbilityShrine
	var banner: AbilityBanner = game.hud.banner
	_check(shrine != null and not shrine.is_empty(), "the kitchen has the Double Jump shrine, its feather in place")
	player.place_at(shrine.global_position + Vector2(-40, 0))
	game.hud._toast_timer = 0.0  # the jump checks' "Unlocked" message
	game.hud.toast.visible = false
	await _frames(3)
	var orphans_before := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	Input.action_press(&"move_right")
	for i in 90:
		await _frames(1)
		if banner.showing:
			break
	Input.action_release(&"move_right")
	_check(GameState.has_ability(&"double_jump") and banner.showing and get_tree().paused and shrine.is_empty()
			and not game.hud.toast.visible, "walking into it finds Double Jump; the banner shows and the game holds still")
	var orphans_after := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	_check(orphans_after == orphans_before,
			"ability banner leaves no orphan nodes (%d -> %d)" % [orphans_before, orphans_after])
	await _hint_key()
	_check("Space" in banner._lines[-1].text, "paused banner shows the keyboard jump key")
	await _press_button(JOY_BUTTON_LEFT_SHOULDER)
	_check(banner._lines[-1].text == "Press A again in mid-air", "paused banner switches to gamepad in place")
	# Everything on the banner fits inside it, centred on the screen.
	var band := banner.band_rect()
	var fits := true
	var centred := absf(band.get_center().y - banner.size.y / 2.0) <= 1.0
	for r: Rect2 in banner.content_rects():
		fits = fits and band.encloses(r.grow(-0.01)) and r.position.y >= band.position.y + 2.0 and r.end.y <= band.end.y - 2.0
		centred = centred and absf(r.get_center().x - banner.size.x / 2.0) <= 1.0
	_check(fits and centred, "the banner holds its token and text, centred (band %s)" % str(band))
	await _tap_action(&"jump")
	var early := banner.showing
	await _frames(roundi(AbilityBanner.MIN_TIME * 60))
	await _tap_action(&"jump")
	await _frames(roundi(AbilityBanner.FADE * 60) + 4)
	_check(early and not banner.showing and not get_tree().paused and player.velocity.y >= 0.0,
			"a press puts it away only after a moment, and the press doesn't make the cat jump")
	await _tap_action(&"pause")
	var map_opens: bool = get_tree().paused and game.hud.map_screen.visible
	await _tap_action(&"pause")
	_check(map_opens and not get_tree().paused, "the game carries on as usual afterwards")
	game.load_room(load("res://scenes/rooms/test_world_kitchen.tscn"))
	await _frames(3)
	shrine = game.current_room.find_child("DoubleJumpShrine", true, false) as AbilityShrine
	_check(shrine != null and shrine.is_empty(), "back in the room, the shrine's empty")
	# Dying brings the cat back by the portal it came in through. On Easy
	# the room stays as it was; on Normal (and Hard) it starts afresh.
	for level: GameState.Difficulty in [GameState.Difficulty.EASY, GameState.Difficulty.NORMAL]:
		GameState.difficulty = level
		game.load_room(load("res://scenes/rooms/test_world_down.tscn"))
		game.clear_enemies()
		await _walk_out("test_world_down", Vector2(36 * TILE, 14 * TILE), &"move_right")
		var room: Room = game.current_room
		var enemies: Array[Node] = room.find_children("*", "BestiaryEnemy", true, false)
		var all: int = enemies.size()
		(enemies[0] as BestiaryEnemy).queue_free()
		await _frames(2)
		player.global_position = Vector2(25 * TILE, 15 * TILE)  # wandered off
		player._die()
		await _frames(roundi(player.death_respawn_delay * 60) + 10)
		var spot: Vector2 = game.current_room.get_spawn(&"PortalW6")
		var count: int = game.current_room.find_children("*", "BestiaryEnemy", true, false).size()
		var by_portal: bool = game.current_room_id == "test_world_kitchen" and player.global_position.distance_to(spot) < 2.0 \
				and player.state != Player.State.DEAD
		if level == GameState.Difficulty.EASY:
			_check(by_portal and game.current_room == room and count == all - 1,
					"on Easy, dying brings the cat back by the portal it came in by, the room as it was (%d of %d)" % [count, all])
		else:
			_check(by_portal and game.current_room != room and count == all,
					"on Normal, the same spot, and the room starts afresh (%d of %d)" % [count, all])
	GameState.difficulty = GameState.Difficulty.EASY
	GameState.god_mode = false
	GameState.clear_abilities()


func _on_entered(_id: String, _p: String) -> void:
	_entry = {"pos": player.global_position, "vel": player.velocity}


## Whether the cat, starting at `from` in room `id` (on a ledge), can land at
## or above `top` (a surface's y) up and to the right: jumping, and with
## `double`, jumping again at the top of the jump.
func _jump_for(id: String, from: Vector2, top: float, double: bool) -> bool:
	if double:
		GameState.unlock_ability(&"double_jump")
	else:
		GameState.clear_abilities()
	game.load_room(load(WorldData.room(id).scene))
	game.clear_enemies()
	player.place_at(from)
	await _frames(10)
	Input.action_press(&"move_right")
	Input.action_press(&"jump")
	var reached := false
	var second := false
	for i in 150:
		await _frames(1)
		if not second and player.velocity.y >= 0.0 and not player.is_on_floor():
			Input.action_release(&"jump")
			await _frames(1)
			Input.action_press(&"jump")
			second = true
		if player.is_on_floor() and player.global_position.y <= top + 1.0:
			reached = true
			break
		if i > 20 and player.is_on_floor():
			break
	Input.action_release(&"jump")
	Input.action_release(&"move_right")
	await _frames(5)
	return reached


## The touch controls: a dynamic joystick on the left, four buttons at the
## bottom right, a pause button at the top right.
func _touch_checks() -> void:
	var t: TouchControls = game.touch
	_check(not TouchControls.is_mobile() and not GameState.touch_controls and not t.visible,
			"off a phone or tablet, the touch controls start hidden")
	await _touch(8, Vector2(120, 250), true)
	_check(not t.visible and t.stick_touch == null, "desktop touch does not enable mobile controls")
	await _touch(8, Vector2(120, 250), false)
	GameState.touch_controls = true
	await _hint_key()
	game.load_room(load("res://scenes/rooms/test_room.tscn"))
	player.place_at(Vector2(200, 400))
	await _frames(10)
	# The joystick appears where the thumb lands, and pushing it moves the cat.
	var at := Vector2(120, 250)
	await _touch(0, at, true)
	_check(ControlHints.binding(&"jump") == "Jump" and ControlHints.ability(&"dash") == "Hold Dash",
			"touch selects touchscreen hints")
	_check(t.visible and t.stick_touch == 0, "first touch after keyboard input owns the joystick")
	await _drag(0, at + Vector2(40, 0))
	var pan := Vector2(460, 92)
	await _touch(6, pan, true)
	await _drag(6, pan + Vector2(36, 0))
	_check(t.look_touch == 6 and player.camera.touch_look == Vector2.RIGHT and player.camera.look.x > 0
			and t.stick_touch == 0, "upper-right stick pans while the movement stick stays active")
	await _touch(6, pan, false)
	_check(t.look_touch == null and player.camera.touch_look == Vector2.ZERO, "releasing look hides and centers the stick")
	# Browser identifiers arrive as signed 32-bit integers, including -1.
	await _touch(-1, pan, true)
	await _drag(-1, pan + Vector2(40, 0))
	_check(t.look_touch != null and player.camera.offset.x > 0, "a signed touch ID can pan the view")
	await _touch(-1, pan, false)
	_check(player.camera.offset == Vector2.ZERO and player.camera.look == Vector2.ZERO
			and t.stick_touch == 0 and Input.is_action_pressed("move_right"),
			"lifting the camera finger snaps the view back without releasing movement")
	await _touch(6, Vector2(440, 220), true)
	_check(t.look_touch == null, "lower-right touches cannot start camera look")
	await _touch(6, Vector2(440, 220), false)
	await _touch(6, pan, true)
	await _drag(6, pan + Vector2(0, 30))
	await _touch(1, t.button_center(3), true)
	game.hud._on_ability_unlocked(&"double_jump")
	_check("Tap Jump" in game.hud.toast.text, "unlock toast uses touch instructions")
	await _hint_key()
	_check("Press Space" in game.hud.toast.text and "Tap" not in game.hud.toast.text,
			"open toast follows keyboard without waiting for another unlock")
	_check(not t.visible and t.look_touch == null and player.camera.touch_look == Vector2.ZERO and t.stick_touch == null and not Input.is_action_pressed(&"move_right")
			and not Input.is_action_pressed(&"dash"), "keyboard hides overlay and releases held touch inputs")
	await _touch(6, pan, false)
	await _touch(0, at, false)
	await _touch(1, t.button_center(3), false)
	_check(not t.visible, "lifting old fingers does not wake the overlay")
	await _touch(1, t.button_center(3), true)
	_check(t.visible and Input.is_action_pressed(&"dash"), "first touch on a hidden button works immediately")
	await _touch(1, t.button_center(3), false)
	await _press_button(JOY_BUTTON_LEFT_SHOULDER)
	_check(not t.visible, "gamepad hides the mobile overlay")
	# Reset after simultaneous movement and panning so the run has clear ground.
	player.place_at(Vector2(200, 400))
	await _frames(10)
	await _touch(0, at, true)
	var appeared: bool = t.stick_touch == 0 and t.stick_center.is_equal_approx(at)
	await _drag(0, at + Vector2(40, 0))
	var right := Input.get_action_strength(&"move_right")
	var x0 := player.global_position.x
	await _frames(20)
	_check(appeared and is_equal_approx(right, 1.0) and not Input.is_action_pressed(&"move_left") and player.global_position.x > x0 + 20.0,
			"the joystick appears under the thumb, and pushing it right runs the cat right")
	# A mostly sideways push doesn't press up or down too.
	await _drag(0, at + Vector2(30, -8))
	_check(Input.is_action_pressed(&"move_right") and not Input.is_action_pressed(&"move_up"), "a mostly sideways push is only sideways")
	await _drag(0, at + Vector2(0, 30))
	_check(Input.is_action_pressed(&"move_down") and not Input.is_action_pressed(&"move_right"), "pushed down, it's down")
	# With the stick still held, a button works too (two thumbs).
	var jump := t.button_center(0)
	await _touch(1, jump, true)
	var both := Input.is_action_pressed(&"jump") and Input.is_action_pressed(&"move_down")
	await _touch(1, jump, false)
	_check(both and not Input.is_action_pressed(&"jump"), "a button held with the stick: both at once")
	await _touch(0, at, false)
	var none := true
	for action: StringName in TouchControls.AXES:
		none = none and not Input.is_action_pressed(action)
	_check(none and t.stick_touch == null, "letting go of the stick lets go of every direction")
	# Each button presses its action while held.
	var held := []
	for i in TouchControls.BUTTONS.size():
		var action: StringName = TouchControls.BUTTONS[i].action
		await _touch(2, t.button_center(i), true)
		var down := Input.is_action_pressed(action)
		await _touch(2, t.button_center(i), false)
		if down and not Input.is_action_pressed(action):
			held.append(String(action))
	_check(held == ["jump", "attack", "special", "dash"], "the four buttons: jump, scratch, special, dash (%s)" % str(held))
	# A touch on the right half that misses the buttons does nothing.
	await _touch(3, Vector2(t.size.x * 0.7, 100), true)
	_check(t.stick_touch == null and t._held.is_empty(), "a touch on the right, away from the buttons, does nothing")
	await _touch(3, Vector2(t.size.x * 0.7, 100), false)
	# Pause: the map; everything held is let go; only the pause button works.
	await _touch(2, t.button_center(3), true)  # holding dash
	await _touch(4, t.pause_center(), true)
	await _touch(4, t.pause_center(), false)
	await _frames(2)
	var paused: bool = get_tree().paused and game.hud.map_screen.visible and not Input.is_action_pressed(&"dash")
	await _touch(2, t.button_center(3), false)
	await _hint_key()
	_check(not t.visible and get_tree().paused, "keyboard hides the overlay on the paused map")
	await _touch(5, t.button_center(0), true)
	_check(t.visible and t.is_suspended(), "touch restores only the pause control while paused")
	var ignored := not Input.is_action_pressed(&"jump")
	await _touch(5, t.button_center(0), false)
	_check(paused and ignored, "the pause button opens the map, lets go of what's held, and the other buttons wait")
	await _touch(4, t.pause_center(), true)
	await _touch(4, t.pause_center(), false)
	await _frames(2)
	_check(not get_tree().paused and not game.hud.map_screen.visible, "and tapping it again goes back to the game")
	# Through a portal with a thumb on the stick: the stick stays held (the
	# crossing's pause doesn't let go), so the cat carries on into the next
	# room.
	if not game.entered_through.is_connected(_on_entered):
		game.entered_through.connect(_on_entered)
	GameState.god_mode = true
	game.load_room(load("res://scenes/rooms/test_world_hub.tscn"))
	player.place_at(Vector2(36 * TILE, 22 * TILE))
	await _frames(5)
	var thumb := Vector2(100, 250)
	await _touch(0, thumb, true)
	await _drag(0, thumb + Vector2(40, 0))
	var crossed := await _until_room("test_world_east_b", 120)
	await _frames(20)
	var x1 := player.global_position.x
	await _frames(20)
	_check(crossed and t.stick_touch == 0 and Input.is_action_pressed(&"move_right") and player.global_position.x > x1 + 30.0,
			"crossing into another room with a thumb on the stick, the cat carries on")
	# The map: the stick lets go meanwhile (no menu moves) and picks up
	# again afterwards, the thumb still down.
	await _touch(1, t.pause_center(), true)
	await _touch(1, t.pause_center(), false)
	await _frames(2)
	await _drag(0, thumb + Vector2(0, 30))
	var let_go := get_tree().paused and not Input.is_action_pressed(&"move_right") and not Input.is_action_pressed(&"move_down")
	await _drag(0, thumb + Vector2(40, 0))
	await _touch(1, t.pause_center(), true)
	await _touch(1, t.pause_center(), false)
	await _frames(3)
	_check(let_go and not get_tree().paused and Input.is_action_pressed(&"move_right"),
			"on the map it lets go, and afterwards the thumb still on it carries on")
	await _touch(0, thumb, false)
	# A thumb held on the joystick through pausing doesn't pan the map.
	await _touch(0, thumb, true)
	await _drag(0, thumb + Vector2(40, 0))
	await _touch(1, t.pause_center(), true)
	await _touch(1, t.pause_center(), false)
	await _frames(2)
	var map: MapScreen = game.hud.map_screen
	var before: Vector2 = map.center
	for k in 10:
		await _drag(0, thumb + Vector2(40 - k * 6, k * 3))
	await _frames(30)
	_check(map.visible and map.center.is_equal_approx(before), "a thumb held on the joystick doesn't pan the map (%s)" % str(map.center - before))
	# Touches begun on the map: one finger drags it, two pinch to zoom.
	await _touch(2, Vector2(300, 150), true)
	await _drag(2, Vector2(340, 150))
	var dragged: Vector2 = map.center - before
	await _touch(2, Vector2(340, 150), false)
	var z0 := map.zoom
	await _touch(2, Vector2(300, 180), true)
	await _touch(3, Vector2(340, 180), true)
	for k in 10:
		await _drag(2, Vector2(300 - k * 4, 180))
		await _drag(3, Vector2(340 + k * 4, 180))
	var spread := map.zoom
	for k in 10:
		await _drag(2, Vector2(260 + k * 4, 180))
		await _drag(3, Vector2(380 - k * 4, 180))
	var pinched := map.zoom
	await _touch(2, Vector2(300, 180), false)
	await _touch(3, Vector2(340, 180), false)
	_check(dragged.x < -0.5 and absf(dragged.y) < 0.01, "a finger begun on the map drags it (%s)" % str(dragged))
	_check(spread > z0 and pinched < spread, "two fingers spreading zoom in, pinching zoom out (%d, %d, %d)" % [z0, spread, pinched])
	await _touch(1, t.pause_center(), true)
	await _touch(1, t.pause_center(), false)
	await _touch(0, thumb, false)
	GameState.god_mode = false
	t.release_all()
	GameState.touch_controls = false
	t._sync_visibility()


## Left / right on a stick: the cat's speed follows how far it's pushed,
## full from half way; keys and the D-pad are full speed; the walk cycle
## gives way to the run at 60% of the run speed.
func _stick_checks() -> void:
	GameState.clear_abilities()
	game.load_room(load("res://scenes/rooms/test_room.tscn"))
	game.clear_enemies()  # one wandering by would knock the cat back
	var speeds := {}
	var anims := {}
	for v: float in [0.1, 0.25, 0.35, 0.5, 1.0]:
		player.place_at(Vector2(6 * TILE, 41 * TILE))
		await _frames(10)
		_axis(JOY_AXIS_LEFT_X, v)
		await _frames(40)
		speeds[v] = roundf(player.velocity.x)
		anims[v] = String(player.get_node("Visual/Sprite").animation) if player.has_node("Visual/Sprite") else ""
		_axis(JOY_AXIS_LEFT_X, 0.0)
		await _frames(20)
	var run := player.run_speed
	var expect := {0.1: 0.0, 0.25: run * (0.05 / 0.3), 0.35: run * 0.5, 0.5: run, 1.0: run}
	var right := true
	for v: float in expect:
		right = right and absf(speeds[v] - expect[v]) <= 2.0
	_check(right, "the cat's speed follows the stick: none in the dead zone, full from half way %s" % str(speeds))
	_check(anims[0.25] == "walk" and anims[0.35] == "walk" and anims[0.5] == "run",
			"slow, it walks; past 60%% of its speed, it runs %s" % str(anims))
	# The D-pad (and keys): full speed, as ever.
	player.place_at(Vector2(6 * TILE, 41 * TILE))
	await _frames(10)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_RIGHT
	pad.pressed = true
	Input.parse_input_event(pad)
	await _frames(40)
	var dpad := player.velocity.x
	pad = pad.duplicate()
	pad.pressed = false
	Input.parse_input_event(pad)
	await _frames(20)
	_check(is_equal_approx(dpad, run), "the D-pad is full speed (%d)" % dpad)
	# The touch joystick the same way: half way, full speed.
	var t: TouchControls = game.touch
	GameState.touch_controls = true
	player.place_at(Vector2(6 * TILE, 41 * TILE))
	await _frames(10)
	await _touch(0, Vector2(100, 250), true)
	await _drag(0, Vector2(100 + TouchControls.JOYSTICK_RADIUS * 0.35, 250))
	await _frames(40)
	var slow := player.velocity.x
	await _drag(0, Vector2(100 + TouchControls.JOYSTICK_RADIUS * 0.6, 250))
	await _frames(40)
	var full := player.velocity.x
	await _touch(0, Vector2(100, 250), false)
	GameState.touch_controls = false
	t._sync_visibility()
	_check(absf(slow - run * 0.5) <= 2.0 and is_equal_approx(full, run),
			"the touch joystick too: a third of the way, half speed; past half way, full (%d, %d)" % [slow, full])


## Furniture tops and window sills (PropTop): the cat stands on them, drops
## through them and jumps up through them; nothing else does.
func _prop_top_checks() -> void:
	GameState.clear_abilities()
	game.load_room(load("res://scenes/rooms/test_world_hub.tscn"))
	await _frames(3)
	var tops: Array[Node] = game.current_room.find_children("Top", "PropTop", true, false)
	var named := []
	for t: PropTop in tops:
		named.append(String(t.get_parent().name))
	named.sort()
	_check(named == ["Armchair", "Bookcase", "Fireplace", "SashWindow", "Sofa"] and (tops[0] as PropTop).collision_layer == PropTop.LAYER,
			"the hub's bookcase, sofa, armchair, fireplace and window sill have tops %s" % str(named))
	# The fireplace (21, 21): its mantel 52 px up from the floor.
	var mantel := Vector2(21 * TILE + 8, 22 * TILE - 52)
	player.place_at(mantel + Vector2(0, -40))
	await _frames(40)
	_check(player.is_on_floor() and absf(player.global_position.y - mantel.y) < 1.5,
			"dropped from above, the cat lands on the mantel (y=%d)" % player.global_position.y)
	await _hold(&"move_down", 2)
	Input.action_press(&"move_down")
	await _tap_action(&"jump")
	await _frames(30)
	Input.action_release(&"move_down")
	_check(player.is_on_floor() and absf(player.global_position.y - 22 * TILE) < 1.5,
			"down and jump drops through it to the floor (y=%d)" % player.global_position.y)
	await _frames(10)
	Input.action_press(&"jump")
	await _frames(50)
	Input.action_release(&"jump")
	await _frames(20)
	_check(player.is_on_floor() and absf(player.global_position.y - mantel.y) < 1.5,
			"and a jump from below comes up through it onto it (y=%d)" % player.global_position.y)
	# The window sill (25, 16; shifted 8 px right and down).
	var sill := Vector2(25 * TILE + 16, 17 * TILE + 8 - 8)
	player.place_at(sill + Vector2(0, -30))
	await _frames(40)
	_check(player.is_on_floor() and absf(player.global_position.y - sill.y) < 1.5,
			"the cat can sit on the window sill (y=%d)" % player.global_position.y)
	# An enemy dropped on the mantel falls through it to the floor.
	player.place_at(Vector2(4 * TILE, 22 * TILE))
	var slime := BestiaryEnemy.spawn(game.current_room.get_node("Entities"), "slime_green", Enemy.Rank.NORMAL, mantel + Vector2(0, -30))
	await _frames(60)
	var fell: float = slime.global_position.y
	slime.queue_free()
	_check(absf(fell - 22 * TILE) < 2.0, "an enemy drops straight through it to the floor (y=%d)" % fell)


func _axis(axis: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	Input.parse_input_event(e)


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	_touch_at[index] = at
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = pressed
	Input.parse_input_event(e)
	await _frames(2)


var _touch_at := {}


func _drag(index: int, at: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = at
	e.relative = at - _touch_at.get(index, at)
	_touch_at[index] = at
	Input.parse_input_event(e)
	await _frames(2)


# Blue keys are reserved for eyes. Match both coats, including occluded frames.
func _check_eye_keys() -> void:
	var valid := true
	for pose in GameState.COATS[0].get_animation_names():
		var reference := PackedInt32Array()
		for frames: SpriteFrames in GameState.COATS:
			var cell := frames.get_frame_texture(pose, 0) as AtlasTexture
			var image := cell.atlas.get_image()
			var keys := PackedInt32Array()
			for y in image.get_height():
				for x in image.get_width():
					var pixel := image.get_pixel(x, y)
					if pixel.a > 0 and pixel.to_rgba32() in [0x0069aaff, 0x0098dcff]:
						keys.append((y * image.get_width() + x) * 2 + int(pixel.g8 == 152))
			if frames == GameState.COATS[0]:
				reference = keys
			else:
				valid = valid and keys == reference
		var expected := 17 if pose == &"hurt" else (56 if pose == &"attack_up" else 11 * GameState.COATS[0].get_frame_count(pose))
		if pose == &"ladder_climb":
			expected = 0  # Rear view, eyes hidden.
			valid = valid and GameState.COATS[0].get_frame_count(pose) == 64
		if pose == &"wall_hang":
			expected = 23 * 11  # Frame 17 is a closed-eye blink.
			valid = valid and GameState.COATS[0].get_frame_count(pose) == 24
		if pose == &"spin":
			expected = 131  # Narrowed to a glare, and turned.
		if pose == &"curl":
			expected = 11  # The eyes shut after the first cell.
		if pose == &"sleep":
			expected = 0
		valid = valid and reference.size() == expected
	_check(valid, "eye keys match across all animation sheets and occur only as often as expected")


const PANTRY := "test_world_pantry"


## The cat bed in the room the game's in.
func _cat_bed() -> CatBed:
	return game.current_room.find_child("CatBed", true, false) as CatBed


## Rests in the room's bed, from beside it, and waits until it's done.
func _rest_here() -> void:
	player.place_at(_cat_bed().global_position + Vector2(12, 0))
	await _frames(6)
	await _tap(&"move_up")
	for i in 180:
		await _frames(1)
		if player.is_asleep() and not game.crossing:
			return


func _die_here() -> void:
	GameState.damage(99.0)
	player._die()
	await _frames(int(player.death_respawn_delay * 60) + 30)


func _living() -> int:
	return game.current_room.find_children("*", "Enemy", true, false).filter(func(e: Enemy) -> bool: return not e.dead).size()


## Cat beds, saved games, dying on Hard and the map's bed marks.
func _save_checks() -> void:
	var bed_audio := {}
	var listen := func(key: String) -> void: bed_audio[key] = true
	game.sound.cue_played.connect(listen)
	_check(Saves.path(1).begins_with(Saves.TEST_DIR) and Saves.all_empty(), "the tests keep to saves of their own, and start with none")
	WorldData.forget()
	var with_beds := WorldData.rooms().keys().filter(WorldData.has_bed)
	_check(with_beds == ["test_world_attic", CELLAR, GARDEN, "test_world_hub", PANTRY, WEST], "beds in six rooms, one next door to the Double Jump shrine %s" % str(with_beds))
	GameState.new_game()
	GameState.difficulty = GameState.Difficulty.EASY
	game.load_room(load(HUB))
	Saves.begin(1)
	await _frames(5)
	# Coming up to a bed.
	var bed := _cat_bed()
	_check(GameState.found_beds.is_empty() and not bed.prompt_shows(), "a bed isn't found, nor its prompt shown, from across the room")
	player.place_at(bed.global_position + Vector2(-60, 0))
	await _hold(&"move_right", 22)
	await _frames(12)
	await _hint_key()
	_check(GameState.found_beds.has("test_world_hub") and bed.prompt_shows() and bed._prompt.text == "W: rest" and GameState.current_bed == "",
			"walking up to it finds it, and says how to rest (%s)" % bed._prompt.text)
	await _press_button(JOY_BUTTON_LEFT_SHOULDER)
	_check(bed._prompt.text == "Left stick up: rest", "on a gamepad too (%s)" % bed._prompt.text)
	Saves.erase(1)
	# Resting: refilled, saved, asleep until something's pressed.
	GameState.damage(2.5)
	GameState.drain_energy(40.0)
	player.poison(5, 1.0, 0.5)
	await _tap(&"move_up")
	_check(player.is_resting() and not player.is_asleep() and player.get_node("Visual/Sprite").animation == &"curl", "up at the bed, the cat curls up in it")
	_check(not player.sting(1.0) and not player.is_poisoned(), "nothing hurts it there, and its poison's gone")
	for i in 120:
		await _frames(1)
		if player.is_asleep() and not game.crossing:
			break
	bed = _cat_bed()
	var sprite: AnimatedSprite2D = player.get_node("Visual/Sprite")
	await _frames(2)
	_check(player.is_asleep() and sprite.animation == &"sleep" and player.global_position.distance_to(bed.global_position) < 1.0, "then sleeps in the middle of it")
	_check(GameState.hearts == GameState.max_hearts and GameState.energy == GameState.max_energy, "it's refilled")
	_check(GameState.current_bed == "test_world_hub" and bed.is_current() and Saves.can_load(1) and game.hud.toast.visible
			and game.hud.toast.text == "Game saved" and not get_tree().paused, "the game's saved, and says so")
	await _frames(60)
	_check(player.is_asleep(), "it sleeps on")
	await _tap(&"move_up")
	_check(player.state == Player.State.NORMAL and player.is_invulnerable() and not player.is_flickering(), "a press gets it up, safe for a moment")
	game.sound.cue_played.disconnect(listen)
	for key in ["curl", "save", "purr", "yawn"]:
		_check(bed_audio.has(key), "rest plays " + key)
	_check(not game.sound._purring, "waking ends the purr")
	await _frames(40)
	_check(player.state == Player.State.NORMAL and player.is_on_floor(), "and doesn't put it straight back")
	# It saves by itself as the run goes on; the test rooms don't.
	GameState.unlock_ability(&"double_jump")
	await _frames(3)
	_check(Saves.read(1).run.abilities == ["double_jump"], "finding an ability saves by itself")
	# Resting brings the enemies back, and they leave a sleeping cat alone.
	game.load_room(load(WorldData.room(PANTRY).scene))
	await _frames(3)
	_check(Saves.read(1).run.rooms.has(PANTRY) and Saves.read(1).run.bed == "test_world_hub", "so does coming into a room; it still starts at the last bed")
	var were := _living()
	game.clear_enemies()
	await _frames(60)
	var beaten := _living()
	await _rest_here()
	_check(were > 0 and beaten == 0 and _living() == were, "resting brings the room's enemies back (%d, %d, %d)" % [were, beaten, _living()])
	# Beaten, they stay beaten when the room's entered again; the others
	# don't go. Resting anywhere brings back every room's.
	var room := func(id: String) -> void:
		game.load_room(load(WorldData.room(id).scene))
		await _frames(2)
	var one := game.current_room.find_children("*", "Enemy", true, false)[0] as Enemy
	one._die()
	await room.call("test_world_down")
	var down := _living()
	game.clear_enemies()
	await room.call(PANTRY)
	var again := _living()
	await room.call("test_world_down")
	var down_again := _living()
	_check(again == were - 1 and down > 0 and down_again == 0, "coming back into a room, the ones beaten aren't there, and only those (%d of %d; %d of %d)" % [again, were, down_again, down])
	game.load_room(load(HUB))
	await _frames(2)
	await _rest_here()
	await room.call("test_world_down")
	var down_rested := _living()
	await room.call(PANTRY)
	_check(down_rested == down and _living() == were, "resting in one room brings back every room's (%d, %d)" % [down_rested, _living()])
	await _rest_here()
	var ai: EnemyAI = null
	for e in game.current_room.find_children("*", "BestiaryEnemy", true, false):
		ai = (e as BestiaryEnemy).ai
	_check(player.is_asleep() and ai != null and ai.cat() == null, "an enemy can't see a sleeping cat")
	await _frames(300)
	_check(player.is_asleep() and GameState.hearts == GameState.max_hearts, "and it isn't hurt, however long it sleeps")
	# Going on with a saved game.
	GameState.set_world_flag("test_valve")
	GameState.add_max_heart()
	GameState.difficulty = GameState.Difficulty.HARD
	Saves.play_time = 3900.0
	Saves.end()
	_check(Saves.slot == 0 and Saves.describe(1) == "1  Test World  Hard  1:05", "a slot says where it is, how hard and how long (%s)" % Saves.describe(1))
	GameState.new_game()
	GameState.difficulty = GameState.Difficulty.EASY
	game.load_room(load(HUB))
	await _frames(3)
	var resumed := Saves.resume(1)
	game.go_to_bed()
	await _frames(5)
	_check(_living() == were, "a saved game starts with every enemy there")
	_check(resumed and Saves.slot == 1 and Saves.play_time >= 3900.0 and game.current_room_id == PANTRY and player.is_asleep()
			and player.global_position.distance_to(_cat_bed().global_position) < 1.0, "a saved game starts asleep in the last bed")
	_check(GameState.has_ability(&"double_jump") and not GameState.has_ability(&"dash") and GameState.has_world_flag("test_valve")
			and GameState.max_hearts == GameState.STARTING_HEARTS + 1 and GameState.hearts == GameState.max_hearts
			and GameState.difficulty == GameState.Difficulty.HARD and GameState.visited_rooms.has("test_world_hub")
			and GameState.found_beds.size() == 2, "with everything it had")
	# The map: the beds found; on Hard, the one it goes back to stands out.
	var map: MapScreen = game.hud.map_screen
	_check(map.bed_marks() == ["test_world_hub", PANTRY] and map.highlighted_bed() == PANTRY, "the map marks the beds found, and on Hard picks out the current one")
	var inside := true
	for id: String in with_beds:
		inside = inside and Rect2(WorldData.rect(id)).has_point(WorldData.bed_point(id))
	_check(inside, "each inside its own room")
	GameState.found_beds.erase("test_world_hub")
	_check(map.bed_marks() == [PANTRY], "but not one that hasn't been found")
	GameState.found_beds["test_world_hub"] = true
	for level: GameState.Difficulty in [GameState.Difficulty.EASY, GameState.Difficulty.NORMAL]:
		GameState.difficulty = level
		_check(map.highlighted_bed() == "", "on %s none is picked out" % GameState.difficulty_name())
	# Dying: on Hard, back to the last bed, with the enemies back; on Easy and
	# Normal, by the portal it came in through, as ever.
	for level: GameState.Difficulty in [GameState.Difficulty.EASY, GameState.Difficulty.NORMAL, GameState.Difficulty.HARD]:
		GameState.difficulty = level
		await _walk_out("test_world_kitchen", Vector2(47 * TILE, 16 * TILE), &"move_right")
		GameState.current_bed = "test_world_hub"
		game.clear_enemies()
		GameState.beat_enemy("test_world_down", "Entities/SlimeGreen1")
		await _frames(60)
		await _die_here()
		_check(GameState.is_enemy_beaten("test_world_down", "Entities/SlimeGreen1") == (level != GameState.Difficulty.HARD),
				"dying on %s %s other rooms' enemies" % [GameState.difficulty_name(), "brings back" if level == GameState.Difficulty.HARD else "doesn't bring back"])
		if level == GameState.Difficulty.HARD:
			_check(game.current_room_id == "test_world_hub" and player.is_asleep() and GameState.hearts == GameState.max_hearts
					and GameState.has_ability(&"double_jump") and game._fade.color.a < 0.01,
					"on Hard, dying goes back to the last bed (from another room), keeping what it's found")
		else:
			_check(game.current_room_id == PANTRY and not player.is_resting() and (_living() > 0) == (level == GameState.Difficulty.NORMAL)
					and player.global_position.distance_to(game.current_room.get_spawn(game.spawn_point)) < 24.0
					and String(game.spawn_point).begins_with("PortalW"),
					"on %s, dying comes back by the portal, even with a bed rested in" % GameState.difficulty_name())
	game.load_room(load(WorldData.room(PANTRY).scene))
	GameState.current_bed = PANTRY
	game.clear_enemies()
	await _frames(60)
	await _die_here()
	_check(player.is_asleep() and _living() == were, "and brings its enemies back there")
	GameState.current_bed = ""
	await _die_here()
	_check(game.current_room.scene_file_path == game.start_room.resource_path and not player.is_resting(), "with no bed rested in yet, to where the game started")
	# The test rooms aren't saved, and dying there on Hard doesn't leave them.
	Saves.end()
	Saves.erase(1)
	game.load_room(load("res://scenes/rooms/test_barn.tscn"))
	GameState.unlock_ability(&"dash")
	GameState.current_bed = PANTRY
	await _die_here()
	_check(game.current_room.scene_file_path.ends_with("test_barn.tscn") and Saves.all_empty(), "the test rooms save nothing, and Hard doesn't leave them for a bed")
	await _slot_checks()
	GameState.difficulty = GameState.Difficulty.EASY
	GameState.new_game()


## A key pressed and let go, as the menus hear it.
func _press_key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(2)


## Asleep in the bed in room `id`.
func _asleep_in(id: String) -> void:
	game.load_room(load(WorldData.room(id).scene))
	player.rest_at(_cat_bed().global_position, true)
	GameState.use_bed(id)
	await _frames(8)


## Fast travel: a bed's menu, the map to choose from, yes or no, and off; and
## the story's switches.
func _travel_checks() -> void:
	WorldData.forget()
	GameState.new_game()
	GameState.difficulty = GameState.Difficulty.HARD
	var menu: BedMenu = game.hud.bed_menu
	var map: TravelMap = game.hud.travel_map
	await _asleep_in("test_world_hub")
	_check(_cat_bed().menu_prompt_shows() and not _cat_bed().prompt_shows(), "asleep in a bed, the cat's told how to open its menu")
	await _press_key(KEY_K)
	_check(menu.visible and get_tree().paused and player.is_asleep() and menu.list.options.size() == 2, "Special opens it, the cat sleeping on")
	var bed_at: Vector2 = player.get_global_transform_with_canvas().origin
	_check(Rect2(Vector2.ZERO, menu.size).encloses(menu.panel_rect()) and not menu.panel_rect().has_point(bed_at + Vector2(0, -8))
			and menu.panel_rect().get_center().distance_to(bed_at) < 140.0, "beside the cat, on the screen %s" % str(menu.panel_rect()))
	_check(menu.note() == "No other beds found" and menu.list.options[0].disabled, "with nowhere to go, Fast Travel is greyed, and says why")
	await _press_key(KEY_ENTER)
	_check(menu.visible and not map.visible, "and can't be picked")
	await _press_key(KEY_S)
	_check(menu.note() == "Coming later" and menu.list.options[1].disabled, "nor can Equipment, yet")
	await _press_key(KEY_ESCAPE)
	await _frames(12)
	_check(not menu.visible and not get_tree().paused and player.is_asleep() and not game.hud.map_screen.visible, "Back closes it, and the cat's still asleep")
	# Choosing a bed.
	var beds := WorldData.rooms().keys().filter(WorldData.has_bed)
	for id: String in WorldData.rooms():
		GameState.visit_room(id)
	for id: String in beds:
		if id != GARDEN:
			GameState.find_bed(id)
	await _press_key(KEY_K)
	await _press_key(KEY_ENTER)
	_check(map.visible and not menu.visible and map.chosen == "test_world_hub" and not map.beds().has(GARDEN) and map.beds().size() == 5,
			"Fast Travel opens the map, on this bed; one not found isn't there to choose")
	GameState.find_bed(GARDEN)
	await _press_key(KEY_A)
	_check(map.chosen == WEST, "left goes to the next bed that way (%s)" % map.chosen)
	await _press_key(KEY_A)
	_check(map.chosen == GARDEN, "and on to the next (%s)" % map.chosen)
	await _press_key(KEY_A)
	_check(map.chosen == GARDEN, "and stays at the last")
	# The stick, any way it points: one bed a push.
	map.choose("test_world_hub")
	var way: Vector2 = (WorldData.bed_point("test_world_attic") - WorldData.bed_point("test_world_hub")).normalized()
	for push: Vector2 in [way, way, Vector2.ZERO]:
		for axis in 2:
			var e := InputEventJoypadMotion.new()
			e.axis = [Bindings.nav_y() - 1, Bindings.nav_y()][axis]
			e.axis_value = push[axis]
			Input.parse_input_event(e)
		await _frames(3)
	_check(map.chosen == "test_world_attic", "a push of the stick goes to the bed it points at (%s)" % map.chosen)
	# Every bed can be got to from every other.
	var stuck := []
	for from: String in beds:
		var reached := {from: true}
		var queue := [from]
		while queue:
			map.chosen = queue.pop_front()
			for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				var next := map.next_bed(dir)
				if next != "" and not reached.has(next):
					reached[next] = true
					queue.append(next)
		if reached.size() < beds.size():
			stuck.append(from)
	_check(stuck.is_empty(), "every bed can be reached from any other by up, down, left and right %s" % str(stuck))
	var zoomed := map.zoom_target
	await _press_key(KEY_MINUS)
	_check(map.zoom_target < zoomed, "it zooms like the pause map")
	# Yes or no.
	map.choose("test_world_hub")
	await _press_key(KEY_ENTER)
	_check(not map.is_asking(), "the bed it's in isn't somewhere to go")
	map.choose(PANTRY)
	await _press_key(KEY_ENTER)
	_check(map.is_asking() and map._question.text == "Travel to the Pantry?", "OK asks first")
	await _press_key(KEY_S)
	await _press_key(KEY_ENTER)
	_check(not map.is_asking() and map.visible and game.current_room_id == "test_world_hub", "No goes back to the map")
	await _press_key(KEY_ESCAPE)
	_check(menu.visible and not map.visible, "Back goes back to the menu")
	await _press_key(KEY_ENTER)
	# Tapping: a bed's mark asks at once; a drag, or nowhere near one, doesn't.
	await _frames(30)
	var mark := map.bed_rect(CELLAR).get_center()
	map._input(_a_touch(mark + Vector2(40, 0), true))
	map._input(_a_touch(mark, false))
	_check(not map.is_asking(), "a finger dragged to a bed isn't a tap on it")
	map._input(_a_touch(mark, true))
	map._input(_a_touch(mark, false))
	_check(map.is_asking() and map.chosen == CELLAR, "tapping a bed chooses it and asks")
	# Off it goes.
	GameState.beat_enemy(CELLAR, "RatGrey1")
	GameState.hearts = 1.0
	await _press_key(KEY_ENTER)
	_check(game.crossing and not map.visible, "Yes sets off")
	# Nothing cuts the journey short, and the rooms swap out of sight.
	var took := 0
	while game.crossing and took < 400:
		if took == 60:
			await _press_key(KEY_ENTER)
			await _press_key(KEY_ESCAPE)
			took += 8
		await _frames(1)
		took += 1
	_check(absi(took - 180) < 15, "it's three seconds on the way, and can't be skipped (%d frames)" % took)
	_check(game.current_room_id == CELLAR and player.is_asleep() and player.global_position.distance_to(_cat_bed().global_position) < 1.0
			and not get_tree().paused and player.visible, "and the cat wakes in the other bed, asleep")
	_check(GameState.current_bed == CELLAR and game.spawn_point == &"Bed" and GameState.hearts == GameState.max_hearts
			and not GameState.is_enemy_beaten(CELLAR, "RatGrey1"), "as good as rested there: refilled, enemies back, and Hard's way back")
	await _frames(12)
	await _tap(&"jump")
	await _frames(4)
	_check(not player.is_resting(), "any other press gets it up")

	# The story's switches (the test world goes by them only when told to).
	GameState.story_travel_in_test_world = true
	await _asleep_in("test_world_hub")
	await _press_key(KEY_K)
	_check(menu.list.options.size() == 1 and menu.list.options[0].text == BedMenu.EQUIPMENT, "before the story first allows it, Fast Travel isn't in the menu")
	await _press_key(KEY_ESCAPE)
	GameState.set_fast_travel(true)
	GameState.set_bed_closed(CELLAR, true)
	_check(GameState.travel_trouble("test_world_hub") == "" and not GameState.travel_beds("test_world_hub").has(CELLAR)
			and GameState.travel_beds("test_world_hub").has(PANTRY), "switched on, every bed's open but one that's closed")
	_check(GameState.travel_trouble(CELLAR) == "Not from this bed", "and there's no leaving from that one")
	GameState.set_fast_travel(false)
	await _frames(12)
	await _press_key(KEY_K)
	_check(menu.list.options.size() == 2 and menu.list.options[0].disabled and menu.note() == "Not possible right now", "switched off again, it's greyed")
	await _press_key(KEY_ESCAPE)
	var kept := GameState.snapshot()
	GameState.new_game()
	_check(not GameState.shows_fast_travel("test_world_hub") and GameState.closed_beds.is_empty(), "a new game starts without it")
	GameState.restore(JSON.parse_string(JSON.stringify(kept)))
	_check(GameState.fast_travel_known and not GameState.fast_travel and GameState.closed_beds.has(CELLAR), "and it's all saved")
	GameState.story_travel_in_test_world = false
	_check(GameState.is_bed_open(CELLAR) and GameState.shows_fast_travel("test_world_hub"), "the test world always has it, every bed open")
	GameState.difficulty = GameState.Difficulty.EASY
	GameState.new_game()


## Healing beams: standing still in one gives hearts back, slowly.
func _sun_checks() -> void:
	WorldData.forget()
	GameState.new_game()
	GameState.difficulty = GameState.Difficulty.EASY
	var odd := []
	for zone: String in HealingBeam.LIGHTS:
		var room: Node = load("res://scenes/rooms/test_%s.tscn" % ("room" if zone == "house" else zone)).instantiate()
		var beams := room.find_children("*", "HealingBeam", true, false)
		if beams.size() != 1 or beams[0].zone != zone or beams[0].is_curtain() != (zone in ["house", "basement", "sewer", "barn"]) or beams[0].tall < 64.0:
			odd.append(zone)
		room.free()
	_check(odd.is_empty(), "every zone has its beam: curtains of light indoors, shafts of sun outdoors %s" % str(odd))
	await _go(CELLAR, Vector2(30 * TILE, 22 * TILE))
	var beam := game.current_room.find_children("*", "HealingBeam", true, false)[0] as HealingBeam
	var coat: ShaderMaterial = GameState.coat_materials[GameState.coat]
	var half := roundi(HealingBeam.HALF_HEART * 60)
	GameState.hearts = 2.0
	GameState.energy = 0.0
	await _frames(half + 20)
	_check(GameState.hearts == 2.0 and not beam.is_healing(), "beside it, nothing")
	player.place_at(beam.global_position)
	await _frames(half - 10)
	_check(beam.is_healing() and GameState.hearts == 2.0 and coat.get_shader_parameter(&"heal") > 0.9, "standing still in it, the cat glows")
	await _frames(20)
	_check(GameState.hearts == 2.5, "and after three quarters of a second, has half a heart more")
	# Moving about in it pauses that; what it's gained it keeps.
	await _frames(half / 4)
	for i in 6:
		await _hold(&"move_left" if i % 2 == 0 else &"move_right", 14)
	await _frames(4)
	_check(GameState.hearts == 2.5 and absf(player.global_position.x - beam.global_position.x) < HealingBeam.REACH, "moving about in it, no more")
	await _frames(half / 2 + 8)
	_check(GameState.hearts == 3.0, "still again, it goes on from where it was")
	await _frames(half / 3)
	player.place_at(beam.global_position + Vector2(-80, 0))
	await _frames(30)
	_check(coat.get_shader_parameter(&"heal") == 0.0, "out of it, the glow goes")
	player.place_at(beam.global_position)
	await _frames(half - 10)
	_check(GameState.hearts == 3.0, "and the half heart in progress starts again")
	await _frames(half + 20)
	_check(GameState.hearts == 4.0 and beam._flash(3.5) > 0.0 and not beam.is_healing(), "it stops at full, with a flash")
	await _frames(100)
	_check(beam._rest == 1.0 and coat.get_shader_parameter(&"heal_flash") == 0.0, "then dims")
	GameState.hearts = 3.5
	await _frames(half + 60)
	_check(GameState.hearts == 4.0, "and heals again if it's hurt again")
	# Skills and equipment change how fast it goes, their bonuses adding up.
	GameState.max_hearts = 12
	var gained := func() -> float:
		GameState.hearts = 1.0
		beam._progress = 0.0
		await _frames(half * 4 + 4)
		return GameState.hearts - 1.0
	var plain: float = await gained.call()
	GameState.set_beam_healing_modifier(&"skill", 0.5)
	GameState.set_beam_healing_modifier(&"collar", 0.5)
	var faster: float = await gained.call()
	GameState.set_beam_healing_modifier(&"skill", 0.0)
	GameState.set_beam_healing_modifier(&"collar", -0.5)
	var slower: float = await gained.call()
	GameState.set_beam_healing_modifier(&"collar", 0.0)
	_check(plain == 2.0 and faster == 4.0 and slower == 1.0 and GameState.beam_healing_multiplier() == 1.0,
			"skills and equipment make it faster or slower (%.1f, %.1f, %.1f hearts in 3 s)" % [plain, faster, slower])
	GameState.max_hearts = GameState.STARTING_HEARTS
	_check(GameState.current_bed == "" and not Saves.can_load(1), "it isn't a save point")
	GameState.beat_enemy(CELLAR, "RatGrey1")
	GameState.hearts = 3.5
	await _frames(half + 10)
	_check(GameState.hearts == 4.0 and GameState.is_enemy_beaten(CELLAR, "RatGrey1"), "and brings no enemies back")
	# No enemy may be placed within its attack distance.
	var room: Node = load("res://scenes/rooms/%s.tscn" % CELLAR).instantiate()
	(room.find_child("RatGrey1", true, false) as Node2D).position = beam.position + Vector2(-8.0 * TILE, 0)
	_check(SpawnRules.violations(room).any(func(v: Array) -> bool: return v[1] == "HealingBeam1"), "no enemy may be placed within its attack distance of one")
	room.free()
	GameState.new_game()


func _a_touch(at: Vector2, pressed: bool) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.position = at
	e.pressed = pressed
	return e


const KITCHEN := "test_world_kitchen"
const CELLAR := "test_world_cellar"
const WEST := "test_world_west"
const GARDEN := "test_world_garden"


func _go(id: String, at: Vector2) -> void:
	game.load_room(load(WorldData.room(id).scene))
	game.clear_enemies()
	player.place_at(at)
	await _frames(8)


## Jumps, and pounces at the top.
func _pounce() -> void:
	GameState.refill()
	Input.action_press(&"jump")
	await _frames(14)
	Input.action_release(&"jump")
	Input.action_press(&"move_down")
	await _tap(&"special")
	Input.action_release(&"move_down")


func _cracks() -> Array[Node]:
	return game.current_room.find_children("*", "CrackedFloor", true, false).filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())


## Pounce Slam and Thick Coat, and the rooms only they open.
func _new_ability_checks() -> void:
	WorldData.forget()
	GameState.new_game()
	GameState.difficulty = GameState.Difficulty.EASY
	# Zones with prickly plants have other hazards for floors and for walls
	# and ceilings, which always hurt.
	var soft_only := []
	for id: String in ["test_room", "test_park", "test_dark_forest"]:
		var room: Room = load("res://scenes/rooms/%s.tscn" % id).instantiate()
		var hard := {}
		var unknown := 0
		for s: Spikes in room.find_children("*", "Spikes", true, false):
			unknown += int(s.kind == "")
			if not s.kind in Spikes.PRICKLY:
				hard["floor" if is_zero_approx(s.rotation) else "wall"] = true
		if hard.size() < 2 or unknown > 0:
			soft_only.append(id)
		room.free()
	_check(soft_only.is_empty(), "the house, park and dark forest have hazards for floors and walls that Thick Coat doesn't soften %s" % str(soft_only))
	# Without Thick Coat, nothing gets the cat down the bramble tunnel, not
	# even every other ability.
	for a in GameState.ALL_ABILITIES:
		if a != GameState.THICK_COAT:
			GameState.unlock_ability(a)
	var ledge := Vector2(14 * TILE, 11 * TILE)
	var hits := [0]
	var count := func(now: float, _most: int) -> void: hits[0] += int(now < GameState.max_hearts)
	GameState.hearts_changed.connect(count)
	var furthest := INF
	for way: int in 3:
		await _go(WEST, ledge)
		player.facing = -1
		Input.action_press(&"move_left")
		Input.action_press(&"dash")
		await _frames(6)
		if way == 1:
			await _tap(&"jump")
		await _frames(4)
		if way > 0:
			await _tap(&"special")
		for i in 110:
			await _frames(1)
			furthest = minf(furthest, player.global_position.x)
		Input.action_release(&"move_left")
		Input.action_release(&"dash")
		await _frames(30)
	GameState.hearts_changed.disconnect(count)
	_check(game.current_room_id == WEST and furthest > 4 * TILE and hits[0] >= 3,
			"without Thick Coat the brambles turn the cat back, sprinting, jumping or lunging (as far as column %.1f)" % (furthest / TILE))
	var thorns: Array = game.current_room.find_children("*", "Spikes", true, false)
	var brambles: Array = thorns.filter(func(s: Spikes) -> bool: return s.kind == "Brambles")
	var bricks: Array = thorns.filter(func(s: Spikes) -> bool: return s.kind == "Bricks")
	var warns := func(s: Spikes) -> bool: return s._glow.visible and s.material != null and s.hazard_rect().has_area()
	_check(brambles.size() == 20 and bricks.size() == 4 and thorns.all(warns), "every hazard shows its telegraph")
	GameState.unlock_ability(GameState.THICK_COAT)
	_check(brambles.all(func(s: Spikes) -> bool: return s.is_harmless() and not s._glow.visible and s.material == null)
			and bricks.all(warns), "with it, the brambles lose theirs at once, and only them")
	await _go(WEST, ledge)
	GameState.refill()
	Input.action_press(&"move_left")
	var through := await _until_room(GARDEN, 300)
	Input.action_release(&"move_left")
	await _frames(20)
	_check(through and GameState.hearts == GameState.max_hearts and player.is_on_floor(), "and the cat walks through them, unhurt, into the garden")
	# The way back, and hazards it can't pass.
	Input.action_press(&"move_right")
	var back := await _until_room(WEST, 200)
	await _frames(90)
	Input.action_release(&"move_right")
	_check(back and player.global_position.x > 11 * TILE and GameState.hearts == GameState.max_hearts, "and back out again")
	await _go(GARDEN, Vector2(37 * TILE, 20 * TILE))
	Input.action_press(&"move_right")
	await _frames(40)
	Input.action_release(&"move_right")
	_check(GameState.hearts == GameState.max_hearts - 1, "but broken railings still hurt")
	GameState.refill()
	await _go(GARDEN, Vector2(36 * TILE, 20 * TILE))
	await _hold(&"move_left", 70)
	_check(GameState.hearts == GameState.max_hearts and player.global_position.x < 30 * TILE, "nettles don't")
	GameState.clear_abilities()
	var nettles: Array = game.current_room.find_children("*", "Spikes", true, false)
	_check(nettles.all(warns), "losing it, they all hurt again")

	# Rooms are baked with their tiles' places in the zone's sheet, so those
	# mustn't move when the sheet's built again (tools/build_zone_tileset.gd).
	var house: Dictionary = (load("res://resources/tilesets/house_tileset.tres") as TileSet).get_meta(&"tiles")
	_check(house.get("Bookshelf_Left") == Vector2i(0, 0) and house.get("Worktop_Single") == Vector2i(6, 14), "the house's tiles are where rooms were baked with them (%s)" % str(house.get("Worktop_Single")))
	# The light in cracked floors: a colour chosen for every zone's floors, and
	# each floor in the game finds its own.
	var unlit := []
	for file in DirAccess.get_files_at("res://resources/tilesets"):
		var floors := {}
		for tile_name: String in (load("res://resources/tilesets/" + file) as TileSet).get_meta(&"tiles", {}):
			if tile_name.ends_with("_01_0"):
				floors["%s/%s" % [file.trim_suffix("_tileset.tres"), tile_name.get_slice("_", 0)]] = true
		unlit.append_array(floors.keys().filter(func(f: String) -> bool: return not CrackedFloor.GLOWS.has(f)))
	_check(unlit.is_empty(), "every kind of floor has a colour for the light in its cracks %s" % str(unlit))
	var lights := {}
	for id: String in ["test_room", "test_barn", KITCHEN, CELLAR]:
		var room: Node = load("res://scenes/rooms/%s.tscn" % id).instantiate()
		add_child(room)
		for c: CrackedFloor in room.find_children("*", "CrackedFloor", true, false):
			lights[c.floor_type()] = c._glow
		room.free()
	_check(lights == {"house/Ground": CrackedFloor.Glow.SILVER, "barn/Ground": CrackedFloor.Glow.SILVER, "house/Quarry": CrackedFloor.Glow.YELLOW,
			"basement/Ground": CrackedFloor.Glow.YELLOW}, "cracked floors are lit yellow or silver to suit the floor %s" % str(lights))

	# Pounce Slam. A plain Pounce only shakes a cracked floor.
	var over := Vector2(8.5 * TILE, 16 * TILE)
	await _go(KITCHEN, over)
	await _pounce()
	await _frames(40)
	_check(game.current_room_id == KITCHEN and _cracks().size() == 1 and player.is_on_floor(), "a plain Pounce doesn't break a cracked floor")
	var bystander := await _slam_victim()
	_check(bystander == 0, "nor does it hurt what's beside it")
	GameState.unlock_ability(GameState.POUNCE_SLAM)
	bystander = await _slam_victim()
	_check(bystander == player.slam_damage and not player.slam_hitbox.active, "a Pounce Slam's shockwave hurts an enemy beside it (%d)" % bystander)
	await _go(KITCHEN, over)
	await _pounce()
	var down := await _until_room(CELLAR, 90)
	await _frames(60)
	_check(down and player.is_on_floor() and player.global_position.y > 20 * TILE, "it smashes the cracked floor, and the cat goes on down into the cellar")
	_check(GameState.snapshot().flags.size() == 1, "which is saved")
	# One slam goes through two.
	await _go(CELLAR, Vector2(29.5 * TILE, 10 * TILE))
	var before := _cracks().size()
	await _pounce()
	await _frames(60)
	_check(before == 2 and _cracks().is_empty() and player.global_position.y > 21 * TILE, "one slam goes through one cracked floor after another")
	# Back up the ladder, onto the kitchen's floor.
	await _go(CELLAR, Vector2(8 * TILE + 8, 22 * TILE))
	Input.action_press(&"move_up")
	var up := await _until_room(KITCHEN, 400)
	Input.action_release(&"move_up")
	await _frames(70)
	_check(up and player.is_on_floor() and absf(player.global_position.y - 16 * TILE) < 1.5 and _cracks().is_empty(),
			"the ladder leads back up through the hole, still there (%s)" % str(player.global_position / TILE))
	# Coming up under one that's whole (a debug jump, say) clears it.
	GameState.new_game()
	await _go(CELLAR, Vector2(8 * TILE + 8, 22 * TILE))
	Input.action_press(&"move_up")
	up = await _until_room(KITCHEN, 400)
	Input.action_release(&"move_up")
	await _frames(70)
	_check(up and player.is_on_floor() and _cracks().is_empty(), "even with the floor above still whole")
	# Their shrines, and what the banner shows.
	for s: Array in [["test_world_attic", "PounceSlamShrine", 2], ["test_world_up", "ThickCoatShrine", 3]]:
		await _go(s[0], Vector2(3 * TILE, 22 * TILE))
		var shrine := game.current_room.find_child(s[1], true, false) as AbilityShrine
		player.place_at(shrine.global_position)
		var banner: AbilityBanner = game.hud.banner
		for i in 20:
			await _frames(1)
			if banner.showing:
				break
		await _frames(20)
		var band := banner.band_rect()
		var pictures := banner.picture_rects()
		var fits: bool = pictures.size() == int(s[2]) * 2 and pictures.all(func(r: Rect2) -> bool: return band.encloses(r))
		for i in pictures.size():
			for other: Rect2 in banner.content_rects() + pictures.slice(i + 1):
				fits = fits and not pictures[i].intersects(other)
		_check(banner.showing and GameState.has_ability(StringName(shrine.ability)) and fits, "%s: the banner pictures what it works on (%d)" % [s[1], pictures.size() / 2])
		await _frames(roundi(AbilityBanner.MIN_TIME * 60))
		await _tap_action(&"jump")
		await _frames(roundi(AbilityBanner.FADE * 60) + 4)
	GameState.new_game()


## What a Pounce onto the hub's floor takes off an enemy standing 34 px away.
func _slam_victim() -> int:
	await _go("test_world_hub", Vector2(25 * TILE, 22 * TILE))
	var enemy := (load("res://scenes/enemies/bestiary_enemy.tscn") as PackedScene).instantiate() as BestiaryEnemy
	enemy.creature_id = "bonepile_grave"  # it sits still, and takes a beating
	game.current_room.get_node("Entities").add_child(enemy)
	enemy.global_position = player.global_position + Vector2(-34, 0)
	await _frames(10)
	var was := enemy.health
	player.facing = 1
	await _pounce()
	await _frames(45)
	var lost := was - enemy.health
	enemy.queue_free()
	return lost


## Damaged saves, and the title screen's slots.
func _slot_checks() -> void:
	GameState.new_game()
	GameState.difficulty = GameState.Difficulty.NORMAL
	for i: int in [1, 3]:
		Saves.begin(i)
		_check(Saves.save_now(), "slot %d saves" % i)
	Saves.end()
	_check(Saves.used_slots()[0] == 3 and Saves.used_slots().size() == 2, "the last played comes first %s" % str(Saves.used_slots()))
	# A file cut short, one from a newer game, and one with nonsense in it.
	var good := FileAccess.get_file_as_string(Saves.path(1))
	var put := func(text: String) -> void:
		var f := FileAccess.open(Saves.path(2), FileAccess.WRITE)
		f.store_string(text)
		f.close()
	put.call(good.left(good.length() / 2))
	_check(Saves.read(2).has("broken") and not Saves.can_load(2) and not Saves.resume(2), "a damaged save isn't loaded")
	put.call(good.replace("\"version\": 1", "\"version\": 99"))
	_check(Saves.read(2).has("broken"), "nor one from a newer version")
	GameState.restore({"abilities": ["fly", 3, "dash"], "rooms": ["nowhere"], "beds": 7, "bed": "nowhere", "max_hearts": "lots", "flags": {"a": 2}})
	_check(GameState.has_ability(&"dash") and GameState.visited_rooms.is_empty() and GameState.current_bed == ""
			and GameState.max_hearts == GameState.STARTING_HEARTS and not GameState.has_world_flag("a"), "what makes no sense in one is left out")
	var title: TitleScreen = load("res://scenes/main/title.tscn").instantiate()
	title.change_scene = false
	var started := []
	title.started.connect(func(path: String) -> void: started.append(path))
	var picks := []
	title.slots.picked.connect(func(slot: int, resume: bool) -> void: picks.append([slot, resume]))
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	layer.add_child(title)
	await _frames(3)
	var texts := func(menu: MenuList) -> Array: return menu.options.map(func(o: TitleOption) -> String: return o.text)
	var last := title.menu.options[-1]
	_check(texts.call(title.menu)[0] == "Continue" and title.menu.selected == 0 and title.menu.position.y + last.position.y + last.size.y <= title.size.y,
			"with a saved game, the title offers Continue first %s" % str([texts.call(title.menu), title.menu.position.y + last.position.y + last.size.y, title.size.y]))
	await _tap_action(&"nav_ok")
	var rows: Array = texts.call(title.slots.list)
	_check(title.slots.visible and not title.menu.visible and rows == ["3  Test World  Normal  0:00", "1  Test World  Normal  0:00", "Back"], "it lists the saved games %s" % str(rows))
	await _tap_action(&"nav_back")
	_check(not title.slots.visible and title.menu.visible and title.menu.enabled and picks.is_empty(), "Back leaves it")
	title.menu.select(1)
	await _tap_action(&"nav_ok")
	rows = texts.call(title.slots.list)
	_check(rows.size() == 4 and rows[1] == "2  Can't be read" and title.slots.list.selected == 0, "New Game lists every slot %s" % str(rows))
	await _tap_action(&"nav_down")
	await _tap_action(&"nav_ok")
	_check(title.slots.is_asking() and title.slots.list.selected == 0 and picks.is_empty(), "one with something in it asks first, keeping it by default")
	await _tap_action(&"nav_ok")
	_check(not title.slots.is_asking() and title.slots.list.selected == 1 and picks.is_empty(), "kept, it's back to the slots")
	Saves.erase(2)
	await _tap_action(&"nav_back")
	await _tap_action(&"nav_ok")
	_check(title.slots.list.selected == 1, "an empty slot is selected if there is one")
	await _tap_action(&"nav_ok")
	await _frames(30)
	_check(picks == [[2, false]] and started == [WorldData.START[WorldData.STORY]], "and picking it starts there %s" % str(picks))
	layer.queue_free()
	WorldData.use(WorldData.TEST)
	for i in Saves.SLOTS:
		Saves.erase(i + 1)
	await _frames(2)


func _binding_checks() -> void:
	var saved := Bindings.current.duplicate(true)
	var draft := Bindings.DEFAULTS.duplicate(true)
	var path := "user://test_bindings.cfg"
	_check(Bindings.validate(draft) == "", "defaults are complete and unique per pool")
	var problem := Bindings.assign(draft, 0, "jump", 0, KEY_J)
	_check("unbound" in problem and draft[0].attack == [-1,KEY_X], "a conflict clears only the occupied slot")
	_check(Bindings.save(draft, path) != "" and Bindings.current == saved, "secondary alone cannot satisfy a primary or modify live bindings")
	Bindings.assign(draft, 0, "attack", 0, KEY_SPACE)
	_check(Bindings.validate(draft) == "" and draft[0].nav_ok.has(KEY_SPACE), "character and menu can share a key")
	for device in 2:
		for reserved in ["nav_ok","nav_back"]:
			for input in draft[device][reserved]:
				if input == Bindings.EMPTY:
					continue
				var before := draft.duplicate(true)
				problem = Bindings.assign(draft, device, "nav_next", 0, input)
				_check("first" in problem and draft == before, "protected menu input requires reassignment first")
	Bindings.assign(draft, 0, "nav_back", 0, KEY_G)
	Bindings.assign(draft, 0, "nav_next", 0, KEY_ESCAPE)
	Bindings.assign(draft, 1, "nav_back", 0, JOY_BUTTON_RIGHT_STICK)
	Bindings.assign(draft, 1, "nav_next", 0, JOY_BUTTON_B)
	draft[1].sticks = [true,true]
	draft[2] = [1,0,2,3]
	draft.button_size = 2
	GameState.set_debug_controls(true)
	_check(Bindings.save(draft, path) == "" and GameState.debug_controls, "save while debugging keeps debug enabled")
	var config := ConfigFile.new()
	_check(config.load(path) == OK and config.get_value("controls","layout") == draft, "all devices round trip together")
	var button := InputEventJoypadButton.new()
	button.pressed = true
	button.button_index = JOY_BUTTON_B
	_check(button.is_action_pressed("nav_next") and not button.is_action_pressed("dash"), "debug leaves menu inputs alone")
	GameState.set_debug_controls(false)
	_check(button.is_action_pressed("dash") and not button.is_action_pressed("nav_back"), "debug restores the saved gameplay pool")
	var axis := InputEventJoypadMotion.new()
	axis.axis = JOY_AXIS_RIGHT_Y
	axis.axis_value = 1.0
	_check(axis.is_action_pressed("nav_down") and axis.is_action_pressed("move_down") and not axis.is_action_pressed("look_down"),
			"swapping sticks moves axes as a group")
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_SPACE
	_check(key.is_action_pressed("attack") and key.is_action_pressed("nav_ok") and not key.is_action_pressed("jump"),
			"live menu and gameplay actions are independent")
	GameState.touch_controls = true
	await _hint_key()
	_check(game.touch.button_scale() == 1.5 and game.touch.button_center(0).distance_to(game.touch.button_center(2)) == 96,
			"large widens the button diamond by 50 percent")
	await _touch(0, game.touch.button_center(0) + Vector2(25,0), true)
	_check(Input.is_action_pressed("attack") and not Input.is_action_pressed("jump"), "swapped virtual button executes its new action")
	await _touch(0, game.touch.button_center(0), false)
	GameState.touch_controls = false
	game.touch._sync_visibility()
	Bindings.current = saved
	Bindings.apply()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await _hint_key()
	game.set_paused(true)
	var map: MapScreen = game.hud.map_screen
	var options := map.options
	options.open(map.menu)
	await _tap_action("nav_next")
	var editor := options.editor
	_check(editor.device == Bindings.KEYBOARD and not editor.touch_available, "opens on active device with touchscreen disabled")
	editor.click(Vector2(520,100))
	_check(editor.device == Bindings.KEYBOARD, "disabled touch page rejects taps")
	editor.click(Vector2(350,275))
	await _press_button(JOY_BUTTON_B)
	_check(editor.remaining > 0 and editor.device == Bindings.KEYBOARD, "other devices do not take over capture")
	await _hint_key()
	_check(editor.draft[0].jump[0] == KEY_H and Bindings.current == saved, "capture edits the draft only")
	await _tap_action("nav_back")
	_check(editor.confirm and options.visible, "back asks before discarding")
	await _tap_action("nav_ok")
	_check(not editor.confirm and editor.draft[0].jump[0] == KEY_H, "keep editing preserves draft")
	editor.click(Vector2(100,100))
	editor.click(Vector2(350,170))
	editor.click(Vector2(330,100))
	editor.click(Vector2(520,330))
	_check(editor.draft[0] == saved[0] and editor.draft[1].sticks[0], "defaults only reset the shown device")
	editor.touch_available = true
	editor.click(Vector2(520,100))
	editor.click(Vector2(554,208))
	_check(editor.draft.button_size == 1 and Bindings.current.button_size == 0, "medium size stays staged until save")
	editor.click(Vector2(520,330))
	_check(editor.draft.button_size == 0, "touch defaults restore small")
	editor.click(Vector2(320,257))
	editor.click(Vector2(192,200))
	_check(editor.draft[2] == [1,0,2,3] and Bindings.current == saved, "touch swaps preview only")
	editor.click(Vector2(100,100))
	editor.click(Vector2(350,197))
	await _press_button(JOY_BUTTON_B)
	_check(editor.draft[1].move_up[0] == JOY_BUTTON_B and editor.error and "unbound" in editor.message,
			"B can be captured with a visible conflict warning")
	editor.click(Vector2(100,330))
	_check(editor.error and "primary" in editor.message and Bindings.current == saved, "invalid save stays in editor")
	editor.click(Vector2(350,197))
	editor.tick(7.0)
	_check(editor.remaining == 0 and editor.draft[1].move_up[0] == JOY_BUTTON_B, "timeout cancels capture")
	await _tap_action("nav_back")
	await _tap_action("nav_right")
	await _tap_action("nav_ok")
	_check(not options.visible and get_tree().paused and Bindings.current == saved, "discard returns to map with live bindings intact")
	game.set_paused(false)


# --- NPCs and quests --------------------------------------------------------------

const HALL := "test_world_down"
const LINEN := "test_world_linen"


func _npc(id: String) -> Npc:
	return game.current_room.find_child("Npc" + id.to_pascal_case(), true, false) as Npc


## Into the test world's `room`, its enemies gone, the cat beside `beside`
## (an NPC or a thing).
func _visit(room: String, beside := "") -> void:
	game.load_room(load("res://scenes/rooms/test_world_%s.tscn" % room))
	game.clear_enemies()
	await _frames(4)
	if beside != "":
		var thing := game.current_room.find_child(beside, true, false) as Node2D
		player.place_at(thing.global_position + Vector2(-18, 0))
	await _frames(20)


## Presses on through a conversation, taking the last reply or the `picks`
## first (by their place), and the banner after it. Returns what was said.
func _talk_through(picks: Array = []) -> Array:
	var said := []
	var box: DialogueBox = game.hud.dialogue
	await _tap(&"move_up")
	for i in 400:
		if not box.showing:
			break
		if box.phase == DialogueBox.Phase.SAYING:
			if said.is_empty() or said[-1] != box.text():
				said.append(box.text())
			await _tap_action(&"jump")
		elif box.phase == DialogueBox.Phase.CHOOSING and box.list.enabled:
			box.list.select(picks.pop_front() if not picks.is_empty() else 0)
			await _tap_action(&"nav_ok")
		else:
			await _frames(1)
	await _frames(3)
	return said


func _close_banner() -> bool:
	var banner: QuestBanner = game.hud.quest_banner
	await _frames(4)
	var shown := banner.showing and get_tree().paused
	await _frames(roundi(QuestBanner.MIN_TIME * 60.0) + 2)
	await _tap_action(&"jump")
	await _frames(20)
	return shown and not banner.showing and not get_tree().paused


## Whether a single jump from (x, floor row `from`), straight up or going
## `way`, lands on the platform whose top is row `to`.
func _jumps_to(room: String, x: int, from: int, to: int, way := &"") -> bool:
	await _visit(room)
	GameState.clear_abilities()
	player.place_at(Vector2(x * TILE + 8, from * TILE))
	await _frames(10)
	Input.action_press(&"jump")
	if way != &"":
		Input.action_press(way)
	await _frames(26)
	if way != &"":
		Input.action_release(way)
	await _frames(4)
	Input.action_release(&"jump")
	await _frames(30)
	return absf(player.global_position.y - to * TILE) < 2.0


func _quest_checks() -> void:
	WorldData.forget()
	GameState.new_game()
	GameState.difficulty = GameState.Difficulty.EASY
	Saves.begin(1)
	var box: DialogueBox = game.hud.dialogue
	var banner: QuestBanner = game.hud.quest_banner
	banner.forget()
	# Where everyone is, and what's over their heads.
	await _visit("hub")
	_check(_npc("barnaby").visible and _npc("barnaby").mark_kind() == "offer" and not _npc("pip").visible,
			"Barnaby's by the fire with a quest to give; Pip isn't there yet")
	_check(not _npc("barnaby").prompt_shows(), "no prompt from across the room")
	await _visit("hub", "NpcBarnaby")
	await _hint_key()
	_check(_npc("barnaby").prompt_shows() and _npc("barnaby")._prompt.text == "W: talk", "up close, it says how to talk (%s)" % _npc("barnaby")._prompt.text)
	# Scratching: a word, no harm, and nothing to bounce off.
	var energy := GameState.energy
	player.facing = 1
	await _tap(&"attack")
	await _frames(12)
	_check(_npc("barnaby").is_popping() and _npc("barnaby")._anim == "react" and _npc("barnaby").visible and GameState.energy == energy, "scratched, he only grumbles")
	player.global_position = _npc("barnaby").global_position + Vector2(0, -52)
	Input.action_press(&"move_down")
	await _tap(&"attack")
	var rose := false
	for i in 20:
		await _frames(1)
		rose = rose or player.velocity.y < -50.0
	Input.action_release(&"move_down")
	_check(not rose, "the cat can't pogo off him")
	# A conversation: the game held, each press a step; "not now" leaves the
	# offer open, and he's brief about it next time.
	await _visit("hub", "NpcBarnaby")
	await _frames(80)
	var at := player.global_position
	await _tap(&"move_up")
	_check(box.showing and get_tree().paused and box.phase == DialogueBox.Phase.SAYING and player.facing == 1, "up starts a conversation, the game held still, the cat facing him")
	await _frames(20)
	var part := int(box._typed)
	await _tap_action(&"jump")
	_check(part > 3 and part < box._letters() and box.is_typed() and box.text().begins_with("Oh. A cat."), "it's typed out; a press finishes the line")
	await _tap_action(&"pause")
	_check(box.showing and not game.hud.map_screen.visible and box.text().begins_with("I'm Barnaby"), "pause goes on too, rather than opening the map")
	var rects := [box.line_rect()]
	while box.phase == DialogueBox.Phase.SAYING:
		await _tap_action(&"jump")
	rects.append_array([box.line_rect(), box.choices_rect()])
	var on_screen := rects.all(func(r: Rect2) -> bool: return Rect2(Vector2.ZERO, box.size).encloses(r))
	_check(on_screen and not (rects[1] as Rect2).intersects(rects[2]), "the bubbles stay on the screen, clear of each other %s" % str(rects))
	await _tap_action(&"nav_ok")
	_check(box.phase == DialogueBox.Phase.CHOOSING, "a press straight away doesn't pick a reply")
	await _frames(20)
	await _tap_action(&"nav_down")
	_check(box.list.selected == 1 and box.list.options.size() == 3, "replies are chosen like a menu's")
	await _tap_action(&"nav_ok")
	_check(box.phase == DialogueBox.Phase.SAYING and box.text() == "There was.", "and he answers the one picked (%s)" % box.text())
	for i in 200:
		if box.phase == DialogueBox.Phase.CHOOSING and box.list.enabled:
			break
		if box.phase == DialogueBox.Phase.SAYING:
			await _tap_action(&"jump")
		else:
			await _frames(1)
	await _tap_action(&"nav_back")
	while box.showing:
		await _tap_action(&"jump")
		await _frames(2)
	await _frames(5)
	_check(not get_tree().paused and Quests.is_available("introduction") and _npc("barnaby").mark_kind() == "offer"
			and player.global_position.distance_to(at) < 2.0 and player.is_on_floor(), "back is \"not now\": the offer stays open, and the cat hasn't jumped")
	_check(Talks.lines("barnaby", Talks.pick("barnaby")).size() == 1, "asked again, he's brief")
	await _frames(15)
	await _talk_through([0])
	_check(Quests.state("introduction") == Quests.ACTIVE and game.hud.notes.current() == "New quest: A Proper Introduction", "taken, the quest's begun, and a notice says so (%s)" % game.hud.notes.current())
	_check(_npc("barnaby").mark_kind() == "" and Talks.pick("barnaby").id == "going", "nothing over his head now; he has a word on the way there")
	# Room for one press at a time: held up doesn't talk again.
	await _frames(20)
	Input.action_press(&"move_up")
	await _frames(40)
	_check(box.showing, "up talks to him again")
	box._start_closing()
	await _frames(30)
	_check(not box.showing, "but held on, up doesn't start another")
	Input.action_release(&"move_up")
	# Pip: the room and the talk, and the quest ends there.
	await _visit("pantry", "NpcPip")
	_check(Quests.is_objective_done("introduction", "pantry") and _npc("pip").mark_kind() == "ready", "in the pantry, that part's done, and Pip can finish it")
	var marks: Array = Quests.marked_rooms("introduction")
	_check(marks == [["test_world_pantry", "npcs", "pip"]] and game.hud.map_screen.quest_marks().size() == 1, "the map marks who's next, in a room it's been to")
	await _talk_through()
	_check(Quests.state("introduction") == Quests.DONE and Quests.milestones.has("house_welcome"), "talking to Pip finishes it, and the story moves on")
	await _frames(3)
	var inside := banner.content_rects().all(func(r: Rect2) -> bool: return banner.band_rect().grow(1.0).encloses(r))
	_check(banner.showing and inside, "a banner says what it gave, all of it inside the band")
	_check(await _close_banner(), "a press puts it away and the game goes on")
	# Someone who's never been introduced: another run's Pip won't talk.
	_check(Quests.state("crumbs") == Quests.AVAILABLE and Quests.state("attic") == Quests.AVAILABLE, "two more quests open up")
	# Cheese: one already picked up counts.
	var energy_was := GameState.max_energy
	await _visit("kitchen")
	var cheese := game.current_room.find_children("*", "QuestItem", true, false)[0] as QuestItem
	player.place_at(cheese.global_position)
	await _frames(20)
	_check(Quests.items.get("cheese") == 1 and game.current_room.find_children("*", "QuestItem", true, false).is_empty(), "touching the cheese picks it up")
	await _visit("kitchen")
	_check(game.current_room.find_children("*", "QuestItem", true, false).is_empty(), "and it's gone for good")
	await _visit("pantry", "NpcPip")
	await _talk_through([0, 0])
	_check(Quests.state("crumbs") == Quests.ACTIVE and Quests.progress("crumbs", QuestData.steps("crumbs")[0].objectives[0]) == [1, 3], "the piece found before counts toward the three")
	# Rats: the optional part counts from now, in the rooms' own enemies.
	GameState.revive_enemies()
	var beaten := 0
	for round in 6:
		if Quests.is_objective_done("crumbs", "rats"):
			break
		GameState.revive_enemies()
		game.load_room(load("res://scenes/rooms/test_world_kitchen.tscn"))
		await _frames(3)
		beaten += game.current_room.find_children("RatGrey*", "BestiaryEnemy", true, false).size()
		game.clear_enemies()
		await _frames(3)
	_check(Quests.is_objective_done("crumbs", "rats") and beaten >= 5 and beaten <= 6, "five rats beaten does the extra (%d)" % beaten)
	for room: String in ["pantry", "down"]:
		await _visit(room)
		player.place_at((game.current_room.find_children("*", "QuestItem", true, false)[0] as Node2D).global_position)
		await _frames(20)
	_check(Quests.current_step("crumbs").get("id") == "return" and not Quests.items.has("nothing"), "with all three, on to the next step")
	await _visit("pantry", "NpcPip")
	var stamina_was := GameState.max_stamina
	await _talk_through()
	_check(Quests.state("crumbs") == Quests.DONE and not Quests.items.has("cheese") and GameState.max_energy == energy_was + 25.0
			and GameState.max_stamina == stamina_was + 5.0, "Pip takes the cheese: more energy, and stamina for the extra")
	_check(_npc("pip").visible, "Pip stays till the cat's gone")
	await _close_banner()
	await _visit("pantry")
	var gone := not _npc("pip").visible
	await _visit("hub")
	_check(gone and _npc("pip").visible, "then lives by Barnaby's sofa")
	# Mrs. Tulk hears a meow.
	await _visit("kitchen", "NpcMrsTulk")
	var said := await _talk_through([0, 0])
	_check(said.has("Mrow!") and Quests.state("attic") == Quests.ACTIVE, "Mrs. Tulk hears a meow, and the cat takes the job %s" % str(said.slice(2, 6)))
	# The door's shut till it's done; the Duke, once beaten, stays beaten.
	await _visit("down")
	var door := game.current_room.find_children("*", "QuestDoor", true, false)[0] as QuestDoor
	player.place_at(Vector2(4 * TILE, 22 * TILE))
	await _hold(&"move_left", 60)
	_check(not door.is_open and (game.hud as Hud).caption.current() != "" and game.current_room_id == HALL and player.global_position.x > TILE, "the linen room's door is locked, and says so")
	game.load_room(load("res://scenes/rooms/test_world_attic.tscn"))
	await _frames(4)
	_check(Quests.current_step("attic").get("id") == "duke", "in the attic, the Duke's next")
	var duke := game.current_room.find_child("AtticDuke", true, false) as BestiaryEnemy
	_check(duke != null and duke.rank == Enemy.Rank.ULTRA and duke.size_scale == 2.0 and duke.max_health == 6, "he's an ultra rat, twice the size")
	_check(game.hud.map_screen.quest_marks().size() == 1, "and marked on the map now the attic's been found")
	GameState.god_mode = true
	player.place_at(Vector2(16 * TILE, 9 * TILE))
	var from := duke.global_position
	await _frames(120)
	_check(is_instance_valid(duke) and duke.global_position.distance_to(from) > 8.0 and duke.global_position.y < 23 * TILE, "he goes for the cat, and stays in the room")
	GameState.god_mode = false
	duke._die()
	await _frames(90)
	GameState.revive_enemies()
	await _visit("attic")
	_check(Quests.state("attic") == Quests.READY and game.current_room.find_child("AtticDuke", true, false) == null, "beaten, he never comes back, though the others do")
	await _visit("kitchen", "NpcMrsTulk")
	_check(_npc("mrs_tulk").mark_kind() == "ready", "Mrs. Tulk's waiting to hear")
	await _talk_through()
	_check(Quests.gear.has("bell_collar") and GameState.has_world_flag("door:linen_room"), "a collar, and the door's unlocked")
	await _close_banner()
	await _visit("down")
	player.place_at(Vector2(3 * TILE, 22 * TILE))
	Input.action_press(&"move_left")
	var through := await _until_room(LINEN, 120)
	Input.action_release(&"move_left")
	_check(through, "and the cat can walk through it into the linen room")
	await _frames(20)
	stamina_was = GameState.max_stamina
	player.place_at((game.current_room.find_children("*", "QuestItem", true, false)[0] as Node2D).global_position)
	await _frames(8)
	_check(GameState.max_stamina == stamina_was + 5.0 and banner.showing and not Quests.items.has("cream"), "the cream there is an upgrade, taken at once")
	await _close_banner()
	# Unfinished Song: started by an item, no NPC till the piano's played.
	var hearts_was := GameState.max_hearts
	await _visit("west")
	_check(not _npc("ottoline").visible, "nobody's at the piano")
	player.place_at((game.current_room.find_children("*", "QuestItem", true, false)[0] as Node2D).global_position)
	await _frames(10)
	_check(Quests.state("song") == Quests.ACTIVE, "finding half a tune starts a quest")
	await _visit("stairwell")
	player.place_at((game.current_room.find_children("*", "QuestItem", true, false)[0] as Node2D).global_position)
	await _frames(10)
	# Half way through: saved and loaded, it's all as it was.
	await _frames(3)
	var before := Quests.snapshot()
	Saves.save_now()
	GameState.new_game()
	_check(Quests.begun([Quests.DONE]).is_empty() and Quests.items.is_empty(), "a new game has none of it")
	Saves.resume(1)
	_check(JSON.stringify(Quests.snapshot(), "", true) == JSON.stringify(before, "", true) and Quests.current_step("song").get("id") == "play", "a saved game has it all back")
	await _visit("west", "MusicPiano")
	await _tap(&"move_up")
	await _frames(70)
	_check(_npc("ottoline").visible and _npc("ottoline").modulate.a > 0.9 and Quests.current_step("song").get("id") == "listen", "played, Miss Ottoline appears")
	await _visit("west", "NpcOttoline")
	await _talk_through()
	_check(Quests.state("song") == Quests.DONE and GameState.max_hearts == hearts_was + 1, "and gives the cat a heart")
	await _close_banner()
	# The journal.
	await _tap_action(&"pause")
	var map: MapScreen = game.hud.map_screen
	await _tap_action(&"nav_down")
	await _tap_action(&"nav_ok")
	_check(map.journal.visible and map.journal.ids.size() == 4 and not map.menu.visible, "the journal has every quest")
	await _tap_action(&"nav_down")
	await _tap_action(&"nav_next")
	_check(map.journal.page == 1 and map.journal.ids == ["song_top", "song_bottom", "bell_collar"], "and what's in the bag %s" % str(map.journal.ids))
	await _tap_action(&"nav_back")
	_check(not map.journal.visible and map.visible and map.menu.is_visible_in_tree() and get_tree().paused, "back goes to the map")
	await _tap_action(&"pause")
	# Done first, asked after: it all counts.
	GameState.new_game()
	banner.forget()
	GameState.set_world_flag("foe:attic_duke")
	GameState.visit_room("test_world_attic")
	GameState.visit_room(PANTRY)
	Quests._begin("attic")
	Quests._begin("introduction")
	Quests._touch()
	_check(Quests.state("attic") == Quests.READY and Quests.is_objective_done("introduction", "pantry") and not Quests.is_objective_done("introduction", "pip"),
			"what was done before a quest began counts, but for talking")
	# An older save, and a damaged one.
	var old := GameState.snapshot()
	old.erase("quests")
	GameState.restore(old)
	var clean := Quests.begun([Quests.ACTIVE, Quests.READY, Quests.DONE]).is_empty()
	old["quests"] = {"begun": {"gone": {"state": "done"}, "crumbs": {"state": "active", "step": 99, "done": 3}, "song": 7}, "items": {"cheese": -2, "gold": 5}, "gear": "x", "milestones": [4]}
	GameState.restore(old)
	_check(clean and Quests.begun([Quests.ACTIVE]) == ["crumbs"] and Quests.step_index("crumbs") == 1 and Quests.items.is_empty() and Quests.gear.is_empty(),
			"saves from before quests load, and what makes no sense is left out")
	# The debug controls.
	GameState.new_game()
	await _visit("hub")
	Quests.debug_quest = "crumbs"
	for i in 3:
		await _press_key(KEY_F5)
	await _frames(2)
	var stepped := Quests.state("crumbs") == Quests.DONE
	await _close_banner()
	await _press_key(KEY_F7)
	_check(stepped and Quests.state("crumbs") == Quests.LOCKED, "F5 steps a quest through to its end, F7 forgets it")
	await _press_key(KEY_F6)
	_check(Quests.debug_quest == "attic", "F6 goes to the next")
	# On a touchscreen: a tap goes on, once; a tap on a reply picks it.
	await _visit("hub", "NpcBarnaby")
	await _tap(&"move_up")
	await _frames(5)
	await _touch(0, Vector2(500, 300), true)
	await _touch(0, Vector2(500, 300), false)
	_check(box.showing and box.is_typed() and box.text().begins_with("Oh. A cat."), "a tap finishes the line, and only that")
	box._start_closing()
	await _frames(20)
	# Everything can be reached with a plain jump.
	var reach := []
	for r: Array in [["down", 29, 22, 18], ["kitchen", 31, 16, 12], ["pantry", 12, 11, 8], ["west", 13, 22, 18], ["linen", 7, 11, 7], ["stairwell", 4, 20, 24, &"move_right"]]:
		if not await _jumps_to(r[0], r[1], r[2], r[3], r[4] if r.size() > 4 else &""):
			reach.append(r)
	_check(reach.is_empty(), "each item is a single jump away %s" % str(reach))
	game.hud.notes.clear()
	banner.forget()
	Saves.end()
	Saves.erase(1)
	GameState.new_game()


## Drafts stay out of the game; and the world editor's simulator
## (tools/quest_sim.py) goes by the game's rules: put in the same states, both
## should find the same quests, NPCs and conversations.
func _quest_sim_checks() -> void:
	var left := QuestData.without_drafts(
			{"quests": {"a": {"title": "A"}, "b": {"title": "B", "draft": true}}},
			{"x": {"sprite": {"scale": 2}, "draft": true}, "y": {"look": "x", "talks": [{"id": "one"}, {"id": "two", "draft": true}]}})
	_check(left.data.quests.keys() == ["a"] and left.npcs.keys() == ["y"] and left.npcs.y.talks.size() == 1 and left.npcs.y.sprite.scale == 2,
			"draft quests, NPCs and conversations are left out; an NPC can borrow another's look")
	await _visit("hub")
	var nobody: Npc = load("res://scenes/world/npc.tscn").instantiate()
	nobody.npc_id = "not_in_the_game"
	game.current_room.add_child(nobody)
	await _frames(3)
	_check(not is_instance_valid(nobody), "someone who's a draft isn't there, though their room has a place for them")
	if OS.execute("python3", ["--version"]) != 0:
		print("  (python3 not found: the simulator not compared)")
		return
	# The game's own quests, and then some with every kind of objective,
	# reward and condition there is.
	_check(_simulator_agrees(300, 9, ""), "the editor's simulator agrees with the game")
	var every := _every_type()
	QuestData.use(every.data, every.npcs)
	_check(_simulator_agrees(600, 10, EVERY_TYPE), "and about every kind of objective, reward and condition")
	GameState.new_game()
	QuestData.use()
	GameState.coat = 0
	game.hud.quest_banner.forget()
	game.hud.notes.clear()
	GameState.new_game()


const EVERY_TYPE := "res://tests/quest_types.json"


func _every_type() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(EVERY_TYPE))


## Puts the game in `count` made-up states and has the simulator say how each
## stands, by the quests in `model` (or the game's).
func _simulator_agrees(count: int, seed_: int, model: String) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var heard := []
	for npc: String in QuestData.npcs():
		for talk: Dictionary in QuestData.npc(npc).talks:
			heard.append("%s/%s" % [npc, talk.id])
	var some := func(from: Array, share: float) -> Array: return from.filter(func(_x: Variant) -> bool: return rng.randf() < share)
	var flags := []
	for id: String in QuestData._all().get("foes", {}):
		flags.append("foe:" + id)
	for id: String in QuestData._all().get("spots", {}):
		flags.append("spot:" + id)
	for id: String in QuestData._all().get("breakables", {}):
		flags.append("broke:" + id)
	flags.append("cracked:test_world_kitchen:7,16")
	flags.append("rested:test_world_hub")
	var cases := []
	for i in count:
		var begun := {}
		var rests := rng.randi() % 3
		for id: String in QuestData.quests():
			var quest_state: String = ["", Quests.ACTIVE, Quests.ACTIVE, Quests.READY, Quests.DONE][rng.randi() % 5]
			if quest_state == Quests.READY and not QuestData.quest(id).has("hand_in"):
				quest_state = Quests.DONE
			if quest_state == "":
				continue
			var steps := QuestData.steps(id)
			var step := rng.randi() % steps.size() if quest_state == Quests.ACTIVE else steps.size()
			var done := {}
			var counts := {}
			for n in mini(step + 1, steps.size()):
				for o: Dictionary in steps[n].objectives:
					if n < step or rng.randf() < 0.3:
						done[o.id] = true
					elif o.type == "defeat":
						counts[o.id] = rng.randi() % int(o.count)
			begun[id] = {"state": quest_state, "step": step, "done": done, "counts": counts}
			if quest_state == Quests.DONE:
				begun[id].rests = rng.randi() % (rests + 1)
		var items := {}
		for id: String in some.call(QuestData.item_ids(), 0.4):
			items[id] = 1 + rng.randi() % 3
		var stones: Array = some.call(QuestData.milestones().keys(), 0.3)
		var rooms: Array = some.call(WorldData.rooms().keys(), 0.4)
		var abilities: Array = some.call(GameState.ALL_ABILITIES, 0.4)
		var set_flags: Array = some.call(flags, 0.4)
		var beds: Array = some.call(WorldData.rooms().keys().filter(WorldData.has_bed), 0.4)
		var gear: Array = some.call(QuestData._all().get("equipment", {}).keys(), 0.3)
		var was_heard := {}
		for what: String in some.call(heard, 0.4):
			was_heard[what] = rng.randi() % (rests + 1)
		GameState.new_game()
		GameState.rests = rests
		GameState.coat = rng.randi() % 2
		for id: String in beds:
			GameState.found_beds[id] = true
		for id: String in rooms:
			GameState.visited_rooms[id] = true
		for id: StringName in abilities:
			GameState._abilities[id] = true
		for id: String in set_flags:
			GameState._world_flags[id] = true
		var as_set := func(list: Array) -> Dictionary:
			var out := {}
			for x: Variant in list:
				out[String(x)] = true
			return out
		var start := {"begun": begun, "items": items, "milestones": as_set.call(stones), "abilities": as_set.call(abilities),
				"rooms": as_set.call(rooms), "flags": as_set.call(set_flags), "heard": was_heard, "gear": as_set.call(gear),
				"beds": as_set.call(beds), "rests": rests, "cat": Quests.CATS[GameState.coat], "owed": []}
		start = start.duplicate(true)
		Quests.restore({"begun": begun, "items": items, "gear": gear, "milestones": stones, "heard": was_heard})
		var stand := {"quests": {}, "npcs": {}, "open": {}, "milestones": Quests.milestones.keys(), "gear": Quests.gear.keys(),
				"flags": GameState._world_flags.keys(), "owed": Quests.owed.duplicate(true), "options": Quests.options().size()}
		for list: String in ["milestones", "gear", "flags"]:
			(stand[list] as Array).sort()
		for id: String in QuestData.quests():
			stand.quests[id] = [Quests.state(id), Quests.step_index(id)]
			stand.open[id] = Quests.open_objectives(id).map(func(o: Dictionary) -> Array: return [o.id] + Quests.progress(id, o))
		for npc: String in QuestData.npcs():
			stand.npcs[npc] = [Quests.npc_room(npc), Talks.mark(npc), Talks.pick(npc).get("id", "")]
		cases.append({"state": start, "game": stand})
	var path := ProjectSettings.globalize_path("user://quest_sim_cases.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(cases, "", false))
	file.close()
	var said := []
	var code := OS.execute("python3", [ProjectSettings.globalize_path("res://tools/quest_sim.py"), "compare", path] + ([ProjectSettings.globalize_path(model)] if model else []), said, true)
	DirAccess.remove_absolute(path)
	print("  ", "".join(said).strip_edges())
	return code == 0


## Objectives, rewards and conditions beyond the plain ones: "The Rounds" in
## the test world, done as a player would, and the rest by what they change.
func _quest_type_checks() -> void:
	GameState.new_game()
	Saves.begin(1)
	var banner: QuestBanner = game.hud.quest_banner
	var notes: QuestNotes = game.hud.notes
	var coat := GameState.coat
	banner.forget()
	notes.clear()
	Quests._begin("introduction")
	Quests._complete("introduction")
	Quests._touch()
	banner.forget()
	await _visit("hub", "NpcBarnaby")
	_check(_npc("barnaby").mark_kind() == "offer", "introduced, Barnaby has another quest")
	await _talk_through([0])
	_check(Quests.state("rounds") == Quests.ACTIVE and Quests.progress("rounds", _objective("rounds", "rooms")) == [1, 8], "rooms already seen count (%s)" % str(Quests.progress("rounds", _objective("rounds", "rooms"))))
	# Exploring: rooms of the house, but not the cellar; beds anywhere.
	GameState.visit_room("test_world_cellar")
	var not_house: int = Quests.progress("rounds", _objective("rounds", "rooms"))[0]
	notes.clear()
	await _frames(3)
	GameState.visit_room("test_world_kitchen")
	await _frames(3)
	_check(not_house == 1 and notes.current() == "Look into rooms of the house: 2 of 8", "each new one's counted, in that zone only (%s)" % notes.current())
	for room: String in ["pantry", "east_a", "east_b", "up", "west"]:
		GameState.visit_room("test_world_" + room)
	GameState.find_bed("test_world_attic")
	GameState.find_bed("test_world_attic")
	_check(Quests.current_step("rounds").id == "walk" and Quests.progress("rounds", _objective("rounds", "beds")) == [1, 2], "a bed counts once")
	GameState.visit_room("test_world_attic")
	_check(Quests.current_step("rounds").id == "look" and Quests.open_objectives("rounds").size() == 2, "eight rooms, and on: the extra can still be done")
	GameState.find_bed("test_world_hub")
	_check(Quests.is_objective_done("rounds", "beds"), "and is")
	# A spot: each shelf of the hall's a jump from the last, and only the top
	# one does it.
	var reach := []
	for c: Array in [[26, 22, 18, &""], [28, 18, 14, &"move_right"], [31, 14, 10, &""], [30, 10, 6, &""]]:
		if not await _jumps_to("down", c[0], c[1], c[2], c[3]):
			reach.append(c)
	_check(reach.is_empty() and Quests.current_step("rounds").id == "look", "the hall can be climbed with single jumps, and no shelf but the top's enough %s" % str(reach))
	var marks: Array = Quests.marked_rooms("rounds")
	_check(marks == [[HALL, "spots", "hall_top"]] and game.hud.map_screen.quest_marks().size() == 1, "the map marks the spot")
	_check(await _jumps_to("down", 31, 6, 3) and Quests.current_step("rounds").id == "tidy", "at the top, that's it")
	# Any one of these: the journal has them together, and the notice both.
	var journal := Journal.lines("rounds", Quests.current_step("rounds").objectives)
	_check(journal.size() == 3 and journal[0][0].is_empty() and journal[1][1] > 0.0, "the journal has \"any one of these\" over both ways")
	_check(QuestNotes.ways(_objective("rounds", "rats"), Quests.current_step("rounds").objectives) == "Pounce on rats, or Defeat spiders in the house", "and the notice names both")
	# How an enemy's beaten: a scratch isn't a pounce.
	GameState.god_mode = true
	GameState.revive_enemies()
	for move: String in ["scratch", "pounce", "pounce"]:
		game.load_room(load("res://scenes/rooms/test_world_kitchen.tscn"))
		await _frames(3)
		var rat := game.current_room.find_child("RatGrey1", true, false) as BestiaryEnemy
		for enemy in game.current_room.find_children("*", "BestiaryEnemy", true, false):
			if enemy != rat:
				enemy.free()
		rat.health = 1
		rat.global_position.x = 40.0 * TILE  # clear of the shelf over it
		GameState.enemies_frozen = true
		rat.apply_freeze()
		GameState.refill()
		if move == "pounce":
			player.place_at(rat.global_position + Vector2(0, -64))
			await _frames(1)
			Input.action_press(&"move_down")
			await _tap(&"special")
			await _frames(30)
			Input.action_release(&"move_down")
		else:
			player.place_at(rat.global_position + Vector2(-34, 0))
			player.facing = 1
			await _frames(6)
			await _tap(&"attack")
			await _frames(12)
		_check(not is_instance_valid(rat) or (rat.dead and rat.struck_by == StringName(move)), "the rat's beaten with a %s" % move)
		if move == "scratch":
			_check(Quests.progress("rounds", _objective("rounds", "rats")) == [0, 2], "which doesn't count: it has to be pounced on")
		GameState.enemies_frozen = false
		GameState.revive_enemies()
	GameState.god_mode = false
	_check(Quests.state("rounds") == Quests.READY and not Quests.is_objective_done("rounds", "spiders"), "two pounces do it, without the spiders")
	_check(Journal.lines("rounds", QuestData.steps("rounds")[2].objectives) == [[_objective("rounds", "rats"), 0.0]], "and the journal drops the other way")
	# A reward to choose: asked after the banner, and still after a reload.
	await _visit("hub", "NpcBarnaby")
	await _talk_through()
	_check(Quests.state("rounds") == Quests.DONE and Quests.options().size() == 3 and GameState.stamina_regen_multiplier == 1.0, "handed in, there's a reward to choose")
	var undecided: Dictionary = JSON.parse_string(JSON.stringify(GameState.snapshot()))
	await _close_banner()
	await _frames(4)
	var inside := banner.content_rects().all(func(r: Rect2) -> bool: return banner.band_rect().grow(1.0).encloses(r))
	_check(banner.showing and banner.list != null and banner.list.options.size() == 3 and (banner.list.options[1] as ReplyList.Line).on_dark and get_tree().paused and inside, "it's asked about, all of it inside the band")
	await _tap_action(&"nav_ok")
	_check(banner.showing and Quests.options().size() == 3, "a press straight away doesn't pick one")
	await _frames(40)
	await _tap_action(&"nav_back")
	await _tap_action(&"pause")
	_check(banner.showing and Quests.options().size() == 3 and not game.hud.map_screen.visible, "nor is there any going back")
	await _tap_action(&"nav_down")
	await _tap_action(&"jump")
	await _frames(20)
	_check(not banner.showing and not get_tree().paused and is_equal_approx(GameState.stamina_cost_multiplier, 0.9) and GameState.stamina_regen_multiplier == 1.0
			and Quests.owed.is_empty(), "down and a press takes the second, and only that")
	GameState.restore(undecided)
	await _frames(4)
	_check(banner.showing and banner.list != null and GameState.stamina_cost_multiplier == 1.0, "a game saved with it still to choose asks again")
	await _frames(40)
	var option := banner.list.options[0]
	await _touch(0, option.get_global_rect().get_center(), true)
	await _touch(0, option.get_global_rect().get_center(), false)
	await _frames(20)
	_check(not banner.showing and GameState.stamina_regen_multiplier == 1.25, "and a tap takes the one tapped")
	# The bonus: a map of the cellar's zone, fainter than where it's been.
	GameState.visited_rooms.erase("test_world_cellar")
	_check(game.hud.map_screen.shown_rooms().has("test_world_cellar") and not game.hud.map_screen.shown_rooms().has("test_world_garden")
			and MapScreen.strength("test_world_cellar") < 1.0 and not Quests.fits({"room": "test_world_cellar"}), "the cellar's on the map, fainter, though it's not been visited")
	# Rested since, and which cat.
	var before := Quests.fits({"rested": "rounds"})
	GameState.use_bed("test_world_hub")
	_check(not before and Quests.fits({"rested": "rounds"}) and not Quests.fits({"rested": "crumbs"}), "after a rest, it's been rested since")
	Quests.hear("barnaby", "counted")
	_check(Talks.pick("barnaby").id == "slept" and not Quests.fits({"rested": "barnaby/counted"}), "and Barnaby has something new to say")
	Quests.hear("barnaby", "slept")
	GameState.select_coat(0)
	var to_sam: String = Talks.pick("barnaby").id
	GameState.select_coat(1)
	_check(to_sam == "ginger" and Talks.pick("barnaby").id == "tuxedo", "with a word for each cat")
	GameState.select_coat(coat)
	var saved := GameState.snapshot()
	GameState.restore(JSON.parse_string(JSON.stringify(saved)))
	_check(GameState.rests == 1 and GameState.revealed_rooms.has("test_world_cellar") and Quests.fits({"rested": "rounds"}) and not Quests.fits({"rested": "barnaby/slept"}), "all of which is saved")
	saved.quests.heard = saved.quests.heard.keys()
	saved.quests.owed = [["rounds", 0], ["rounds", 4], ["gone", 0], 3]
	GameState.restore(saved)
	_check(Quests.has_heard("barnaby", "counted") and Quests.owed == [["rounds", 0]], "older saves load, and what makes no sense is left out")
	GameState.new_game()
	banner.forget()
	# The rest of what an enemy beaten can have to be.
	var kitchen := {"room": "test_world_kitchen", "rank": Enemy.Rank.ELITE, "move": "scratch_down"}
	var right := [{}, {"room": "test_world_kitchen"}, {"zone": "house"}, {"rank": "elite"}, {"with": "scratch"}, {"with": "scratch_down"}]
	var wrong := [{"room": "test_world_up"}, {"zone": "park"}, {"rank": "ultra"}, {"with": "scratch_up"}, {"with": "pounce"}]
	var counts := func(limits: Dictionary) -> bool: return Quests.counts_for(limits.merged({"creature": "rat"}), "rat_grey", kitchen)
	_check(right.all(counts) and not wrong.any(counts) and Quests.is_move("slam", "pounce") and not Quests.is_move("pounce", "slam"), "enemies can have to be somewhere, of a rank, or beaten one way")
	# Changing the world, with the cat there and later.
	await _visit("kitchen")
	var floor_: CrackedFloor = game.current_room.find_child("CrackedFloor1", true, false)
	Quests.give({"type": "world", "flag": "cracked:test_world_kitchen:7,16", "text": ""})
	var broke := floor_.is_smashed()
	await _visit("kitchen")
	_check(broke and game.current_room.find_child("CrackedFloor1", true, false) == null, "a quest can break a cracked floor, for good")
	game.load_room(load("res://scenes/rooms/test_sewer.tscn"))
	await _frames(4)
	var valve: Valve = null
	for v: Valve in game.current_room.find_children("*", "Valve", true, false):
		if v.kind == Valve.Kind.DRAIN:
			valve = v
	var water: Water = valve.get_node(valve.target)
	Quests.give({"type": "world", "flag": valve._flag_key(), "text": ""})
	await _frames(20)
	var draining := water.level < 1.0 or valve.is_turned()
	await _frames(150)
	_check(draining and water.is_drained() and valve.is_turned(), "and drain a pool while the cat watches")
	Quests.give({"type": "bed", "room": "test_world_attic", "closed": true})
	var closed := GameState.closed_beds.has("test_world_attic")
	Quests.give({"type": "bed", "room": "test_world_attic"})
	_check(closed and not GameState.closed_beds.has("test_world_attic"), "or close a bed to fast travel, and open it")
	# Two choices in one quest, an ability among them; done one of a few ways.
	var every := _every_type()
	QuestData.use(every.data, every.npcs)
	GameState.new_game()
	Quests._touch()
	Quests.reach_spot("ledge")
	for room: String in ["hub", "up", "west", "cellar"]:
		GameState.visit_room("test_world_" + room)
	_check(Quests.current_step("look").get("id") == "ways" and Quests.can_finish("look", _objective("look", "ann")), "several ways, one of them talking")
	Quests.add_item("yarn", 2)
	Quests.finish_objective("look", "yarn")
	_check(Quests.is_let_off("look", _objective("look", "floor"), Quests.current_step("look").objectives) and not Quests.items.has("yarn"), "a delivery's one way")
	Quests.beat("rat_grey", "", {"room": "test_world_kitchen", "move": &"pounce"})
	Quests.beat("rat_grey", "", {"room": "test_world_kitchen", "move": &"slam"})
	_check(Quests.state("look") == Quests.READY and Talks.pick("ann").id != "way", "with one of each done it's ready, and the others don't matter")
	await _visit("hub")
	Quests.hand_in("look")
	await _close_banner()
	await _frames(44)
	_check(banner.showing and Quests.owed.size() == 2, "two rewards to choose, one after the other")
	banner.list.choose()
	await _frames(30)
	var shown: bool = game.hud.banner.showing
	await _frames(60)
	await _tap_action(&"jump")
	await _frames(60)
	_check(shown and GameState.has_ability(&"dash") and banner.showing and Quests.owed.size() == 1, "the ability chosen gets its own banner, then the second's asked")
	banner.list.choose()
	await _frames(20)
	_check(not banner.showing and not get_tree().paused and Quests.is_available("after"), "and that's all; a quest done is one of the ways to the next")
	GameState.new_game()
	QuestData.use()
	banner.forget()
	notes.clear()
	Saves.end()
	Saves.erase(1)
	GameState.new_game()


## A quest's objective, by its id.
func _objective(quest: String, id: String) -> Dictionary:
	for s: Dictionary in QuestData.steps(quest):
		for o: Dictionary in s.objectives:
			if o.id == id:
				return o
	return {}


## Walks to `col` (in tiles) on the level.
func _walk_to(col: float, frames := 300) -> bool:
	var x := col * TILE
	for i in frames:
		var off := x - player.global_position.x
		if absf(off) < 4.0:
			break
		var way: StringName = &"move_right" if off > 0.0 else &"move_left"
		Input.action_press(way)
		await _frames(1)
		Input.action_release(way)
	await _frames(12)
	return absf(player.global_position.x - x) < 12.0


## A single jump to `col`, steered on the way. True if it lands on `row`.
func _leap_to(col: float, row: int) -> bool:
	var x := col * TILE
	Input.action_press(&"jump")
	for i in 90:
		var off := x - player.global_position.x
		var way: StringName = &"" if absf(off) < 4.0 else &"move_right" if off > 0.0 else &"move_left"
		if way != &"":
			Input.action_press(way)
		await _frames(1)
		if way != &"":
			Input.action_release(way)
		if i == 24:
			Input.action_release(&"jump")
		if i > 8 and player.is_on_floor():
			break
	Input.action_release(&"jump")
	await _frames(6)
	return player.is_on_floor() and absf(player.global_position.y - row * TILE) < 2.0


## Up, a shelf at a time: [[column, row], ...]. The first it can't get to, or [].
func _climb(steps: Array) -> Array:
	for s: Array in steps:
		if not await _leap_to(s[0], s[1]):
			return s + [player.global_position / TILE]
	return []


func _until(what: Callable, frames: int) -> bool:
	for i in frames:
		if what.call():
			return true
		await _frames(1)
	return false


## The introduction, played from the start as a player would, by the buttons
## alone: Biscuit's three vases, the lessons on the way, and out.
func _intro_checks() -> void:
	var cues := {}
	var record := func(key: String) -> void: cues[key] = true
	game.sound.cue_played.connect(record)
	WorldData.use(WorldData.STORY)
	QuestData.use()
	GameState.new_game()
	GameState.difficulty = GameState.Difficulty.EASY
	var hud: Hud = game.hud
	var banner: QuestBanner = hud.quest_banner
	banner.forget()
	hud.notes.clear()
	var house: Array = WorldData.rooms().keys().filter(func(id: String) -> bool: return id.begins_with("house_") or id == "alley_yard")
	_check(house.size() == 11 and not WorldData.has_room("test_world_hub") and QuestData.npc("barnaby").is_empty(), "the story's world has only its own rooms and people")
	ControlHints.scheme = ControlHints.Scheme.KEYBOARD
	ControlHints.changed.emit()
	var foes := []
	for id: String in house:
		var room: Node = load(WorldData.room(id).scene).instantiate()
		for foe: Node in room.find_children("*", "Enemy", true, false) + room.find_children("*", "Spikes", true, false):
			foes.append([id, foe.get("foe_id")])
		room.free()
	_check(foes == [["house_kitchen", "crumbs"]], "Crumbs is all that can hurt the cat in the introduction %s" % str(foes))
	# The parlour.
	game.start_room = load(WorldData.START[WorldData.STORY])
	game.load_room(game.start_room)
	Saves.begin(1)
	await _frames(20)
	# Bored.
	_check(game.current_room_id == "house_parlour" and Quests.state("toys") == Quests.ACTIVE, "it starts in the parlour, with a quest of the cat's own")
	var said := await _think_through()
	_check(said.size() >= 3 and said[-1].contains("toys") and not get_tree().paused, "the cat says it's bored, and wants its toys %s" % str(said))
	await _frames(90)
	_check(not hud.dialogue.showing and Quests.thought().is_empty(), "the once")
	_check(hud.lesson.current() == "WASD / Arrows: move", "and there's how to move (%s)" % hud.lesson.current())
	# Things to look at: they shimmer till they have been.
	_check(game.sound.theme == "normal" and game.sound.surface() == "carpet", "the parlour starts with the House theme and carpet underfoot")
	var window := game.current_room.find_child("Window", true, false) as WorldObject
	_check(window._shimmer != null and not window._shimmer._on.is_empty(), "the window shimmers")
	await _walk_to(6.5)
	await _tap(&"move_up")
	await _frames(20)
	_check(window.saying().begins_with("Shut.") and hud.caption.box().position.y < 80.0 and hud.lesson.current() == "", "it's shut, and it says so at the top of the screen")
	_check(window._shimmer == null and GameState.has_world_flag("used:window"), "and it doesn't shimmer any more")
	await _frames(20)
	await _tap(&"move_up")
	await _frames(2)
	_check(window.saying().begins_with("A bird."), "looked at again, there's something else to say")
	await _until(func() -> bool: return hud.caption.current() == "", 400)
	_check(window.saying() == "", "and it goes by itself")
	game.load_room(game.start_room)
	await _frames(20)
	_check((game.current_room.find_child("Window", true, false) as WorldObject)._shimmer == null and (game.current_room.find_child("Sofa", true, false) != null), "coming back, that one's still done with")
	var fresh: Dictionary = JSON.parse_string(JSON.stringify(GameState.snapshot()))
	var dull := []
	var near := 0
	for id: String in house:
		var things: Dictionary = WorldData.room(id).get("objects", {})
		if id in ["house_parlour", "house_study", "house_conservatory", "house_music", "house_hall"]:
			near += things.size()
			if things.size() < 5:
				dull.append(id)
		game.load_room(load(WorldData.room(id).scene))
		await _frames(2)
		for thing: Node in game.current_room.find_children("*", "WorldObject", true, false):
			if not (thing as WorldObject)._info.has("says") or ((thing as WorldObject)._shimmer != null and (thing as WorldObject)._shimmer._on.is_empty() and thing.object_id != "yard_fence"):
				dull.append(thing.object_id)
	_check(dull.is_empty() and near >= 28, "there's plenty to look at near the start (%d), and all of it shimmers %s" % [near, str(dull)])
	GameState.restore(fresh)
	game.load_room(game.start_room)
	await _frames(20)
	await _walk_to(17.0)
	_check(hud.lesson.current().begins_with("Space: jump"), "then how to jump")
	_check(not GameState.has_ability(&"double_jump"), "with no abilities yet")
	# Not to be broken yet, by anything.
	var firm := []
	for v: Array in [["house_nursery", "BlueVase", Vector2(26.0, 9.0)], ["house_landing", "LandingVase", Vector2(12.6, 20.0)], ["house_gallery", "Urn", Vector2(46.6, 18.0)]]:
		game.load_room(load(WorldData.room(v[0]).scene))
		player.place_at(v[2] * TILE)
		player.facing = 1
		await _frames(20)
		if v[1] == "BlueVase":
			await _scratch_up()
		else:
			await _tap(&"attack")
		await _frames(8)
		if hud.caption.current() != QuestData.breakable(v[1].to_snake_case()).early:
			firm.append([v[1], hud.caption.current()])
		await _frames(50)
		if _breakable(v[1]) == null or _breakable(v[1]).falling:
			firm.append(v[1])
	_check(firm.is_empty(), "the vases can't be scratched over before Crumbs is seen to, and say why %s" % str(firm))
	player.place_at(Vector2(52.0, 14.0) * TILE)
	await _frames(20)
	await _onto_the_urn()
	await _frames(60)
	_check(_breakable("Urn") != null and not GameState.has_world_flag("broke:urn"), "nor the urn pounced on")
	# The toys, every one by single jumps. The parlour's, on the mantelpiece.
	game.load_room(game.start_room)
	await _frames(20)
	hud.notes.clear()
	await _walk_to(25.0)
	await _leap_to(22.6, 0)
	await _walk_to(23.5)
	_check(absf(player.global_position.y - (22 * TILE - 52)) < 3.0 and Quests.items.has("toy_feather"), "the mantelpiece is a jump up, and there's the feather (%.1f)" % (player.global_position.y / TILE))
	await _frames(4)
	_check(hud.notes.current() == "Found: The feather on a stick (1 of 5)", "one of five (%s)" % hud.notes.current())
	# The music room, over it.
	var stuck := await _climb([[17.6, 15], [13.6, 11], [8.6, 7], [9.5, 3]])
	_check(stuck.is_empty(), "the shelves up to the music room are single jumps %s" % str(stuck))
	Input.action_press(&"jump")
	var up := await _until_room("house_music", 90)
	Input.action_release(&"jump")
	await _until(player.is_on_floor, 120)
	_check(up, "and through")
	await _walk_to(13.4)
	up = await _leap_to(16.4, 19) or absf(player.global_position.y - (22 * TILE - 48)) < 3.0
	stuck = await _climb([[20.0, 15], [24.6, 11], [20.0, 8]])
	_check(up and stuck.is_empty() and Quests.items.has("toy_yarn"), "off the piano, and up to the wool %s" % str(stuck))
	await _walk_to(8.6)
	_check(await _until_room("house_parlour", 200), "back down through the floor")
	# The study, and the conservatory.
	player.place_at(Vector2(4, 22) * TILE)
	Input.action_press(&"move_left")
	var study := await _until_room("house_study", 200)
	Input.action_release(&"move_left")
	_check(study, "the study's the other way")
	await _frames(20)
	_check(hud.lesson.current() == "Esc: the map, and your journal", "and there's the map to know about (%s)" % hud.lesson.current())
	await _walk_to(9.4)
	stuck = await _climb([[6.4, 18], [10.4, 14], [5.6, 10]])
	_check(stuck.is_empty() and Quests.items.has("toy_mouse"), "up the bookshelves to the mouse %s" % str(stuck))
	player.place_at(Vector2(3, 22) * TILE)
	Input.action_press(&"move_left")
	var glass := await _until_room("house_conservatory", 200)
	Input.action_release(&"move_left")
	await _walk_to(33.6)
	stuck = await _climb([[30.6, 18], [26.0, 14], [19.6, 11]])
	await _walk_to(18.6)
	_check(glass and stuck.is_empty() and Quests.items.has("toy_fish"), "and past it, the fish %s" % str(stuck))
	_check(Quests.state("toys") == Quests.ACTIVE and Quests.state("crumbs") == Quests.LOCKED, "four of five")
	game.load_room(game.start_room)
	await _frames(20)
	await _walk_to(17.0)
	# Biscuit.
	# Biscuit.
	Input.action_press(&"move_right")
	var hall := await _until_room("house_hall", 400)
	Input.action_release(&"move_right")
	_check(hall, "the hall's next door")
	await _walk_to(12.4)
	_check(_npc("biscuit").mark_kind() == "" and Talks.pick("biscuit").id == "about_toys", "Biscuit has a word on where to look")
	await _walk_to(21.6)
	stuck = await _climb([[24.0, 18], [19.6, 14]])
	_check(stuck.is_empty() and Quests.items.size() == 5 and Quests.state("toys") == Quests.DONE, "the last of them, up the shelves %s" % str(stuck))
	_check(await _close_banner(), "with a banner")
	said = await _think_through()
	_check(said.any(func(s: String) -> bool: return s.contains("still bored")) and said[-1].contains("bother the dog"), "the cat's still bored, and thinks of the dog %s" % str(said))
	var half: Dictionary = JSON.parse_string(JSON.stringify(GameState.snapshot()))
	GameState.restore(half)
	_check(Quests.thought().is_empty() and Quests.items.size() == 5, "saved and loaded, it's thought already")
	player.place_at(Vector2(12.4, 22) * TILE)
	await _frames(20)
	_check(_npc("biscuit").mark_kind() == "offer" and _npc("biscuit").prompt_shows(), "Biscuit has something to say")
	await _talk_through([0, 1])
	_check(Quests.state("crumbs") == Quests.AVAILABLE and Quests.state("three_vases") == Quests.LOCKED, "it can be turned down")
	await _frames(20)
	await _talk_through([0])
	_check(Quests.state("crumbs") == Quests.ACTIVE, "or taken on: a rat to see to first")
	await _frames(20)
	said = await _talk_through()
	_check(said.size() > 0 and said[0].contains("kitchen"), "he says where it is")
	# Crumbs, down in the kitchen.
	await _walk_to(33.0)
	cues.erase("land")
	var kitchen := await _until_room("house_kitchen", 120)
	await _until(player.is_on_floor, 120)
	_check(kitchen, "the stairs go down to the kitchen")
	_check(game.sound.theme == "tense", "Crumbs triggers tense music")
	await _walk_to(13.6)
	for drops in 3:
		if player.global_position.y < 21.0 * TILE:
			Input.action_press(&"move_down")
			await _tap(&"jump")
			Input.action_release(&"move_down")
			await _frames(16)
			await _until(player.is_on_floor, 120)
	_check(player.global_position.y > 17.0 * TILE and hud.lesson.current().begins_with("J: scratch\nIn the air"), "down to the floor, with a word on scratching (%s)" % str([hud.lesson.current(), player.global_position / TILE]))
	_check(game.sound.surface() == "stone" and cues.has("land"), "the kitchen quarry floor gets the padded landing")
	var beaten := false
	for i in 1500:
		var rat: Array = game.current_room.find_children("*", "Enemy", true, false).filter(func(e: Enemy) -> bool: return e.foe_id == "crumbs" and not e.is_queued_for_deletion())
		if GameState.has_world_flag("foe:crumbs") or rat.is_empty():
			beaten = true
			break
		var off: float = rat[0].global_position.x - player.global_position.x
		if absf(off) < 40.0:
			player.facing = 1 if off > 0.0 else -1
			await _tap(&"attack")
			await _frames(8)
		else:
			Input.action_press(&"move_right" if off > 0.0 else &"move_left")
			await _frames(2)
			Input.action_release(&"move_right")
			Input.action_release(&"move_left")
	await _frames(4)
	_check(beaten and GameState.hearts > 0.0 and Quests.state("crumbs") == Quests.READY, "Crumbs can be beaten with scratches (%.1f hearts left)" % GameState.hearts)
	_check(game.sound.theme == "normal" and cues.has("hit"), "scratching Crumbs scores a hit and defeating him restores exploration music")
	_check(not Quests.fits(QuestData.breakable("urn").when), "the vases still wait for Biscuit to hear of it")
	await _walk_to(14.6)
	stuck = await _climb([[18.0, 18], [13.0, 14], [18.0, 10], [16.6, 6], [12.5, 3]])
	_check(stuck.is_empty(), "back up to the hall is single jumps %s" % str(stuck))
	await _walk_to(10.0)
	Input.action_press(&"jump")
	var back := await _until_room("house_hall", 90)
	Input.action_release(&"jump")
	await _until(player.is_on_floor, 120)
	_check(back, "and through")
	player.place_at(_npc("biscuit").global_position + Vector2(-20, 0))
	await _frames(20)
	_check(_npc("biscuit").mark_kind() == "ready", "Biscuit's to be told")
	await _talk_through()
	await _close_banner()
	_check(Quests.state("crumbs") == Quests.DONE and Quests.state("three_vases") == Quests.AVAILABLE and _npc("biscuit").mark_kind() == "offer", "and has something else to say")
	await _frames(20)
	await _talk_through()
	_check(Quests.state("three_vases") == Quests.ACTIVE and Quests.open_objectives("three_vases").size() == 3, "Bad Cat: three vases, all at once")
	# In any order, he says which is next.
	var before: Dictionary = JSON.parse_string(JSON.stringify(GameState.snapshot()))
	var wrong := []
	for order: Array in [["urn", "blue_vase", "landing_vase"], ["blue_vase", "landing_vase", "urn"], ["landing_vase", "urn", "blue_vase"], ["landing_vase", "blue_vase", "urn"]]:
		GameState.restore(before)
		for v: String in order:
			var left := ["landing_vase", "blue_vase", "urn"].filter(func(b: String) -> bool: return not GameState.has_world_flag("broke:" + b))
			var talk := Talks.pick("biscuit")
			for times in 2:
				if talk.get("id") != {"blue_vase": "hint_blue", "landing_vase": "hint_green", "urn": "hint_urn"}[left[0]]:
					wrong.append([order, v, talk.get("id")])
				Quests.hear("biscuit", talk.id)
				talk = Talks.pick("biscuit")
			Quests.break_thing(v)
		if Quests.current_step("three_vases").get("id") != "next" or Talks.pick("biscuit").id != "whats_next":
			wrong.append([order, "next"])
	_check(wrong.is_empty(), "the vases go in any order, and Biscuit hints at the next one left, every time he's asked %s" % str(wrong))
	GameState.restore(before)
	hud.notes.clear()
	banner.forget()
	game.load_room(load(WorldData.room("house_hall").scene))
	player.place_at(_npc("biscuit").global_position + Vector2(-20, 0))
	await _frames(20)
	# Upstairs.
	said = await _talk_through()
	_check(said.any(func(s: String) -> bool: return s.contains("linen cupboard")), "Biscuit has a hint for the green one")
	await _walk_to(22.5)
	stuck = await _climb([[25.0, 18], [20.0, 14], [25.0, 10], [20.0, 6], [26.0, 3]])
	_check(stuck.is_empty(), "the shelves up to the landing are single jumps %s" % str(stuck))
	await _walk_to(25.6)
	Input.action_press(&"jump")
	var landing := await _until_room("house_landing", 90)
	Input.action_release(&"jump")
	await _until(player.is_on_floor, 120)
	_check(landing and game.current_room_id == "house_landing", "and through to the landing")
	# The bed.
	await _walk_to(20.5)
	_check(hud.lesson.current().begins_with("W at a cat bed: rest"), "the bed's explained (%s)" % hud.lesson.current())
	await _walk_to(19.5)
	await _tap(&"move_up")
	await _until(func() -> bool: return player.is_asleep() and not game.crossing, 300)
	_check(player.is_asleep() and GameState.current_bed == "house_landing", "and rested in")
	await _frames(40)
	await _tap(&"move_right")
	await _until(func() -> bool: return player.state == Player.State.NORMAL, 200)
	# The linen cupboard, through the hatch.
	await _walk_to(22.6)
	stuck = await _climb([[29.5, 33], [32.5, 29], [28.0, 25], [32.5, 21], [29.0, 18], [24.5, 15]])
	_check(stuck.is_empty(), "single jumps to the upper floor %s" % str(stuck))
	await _walk_to(12.2)
	_check(hud.lesson.current().begins_with("Hold S and press Space: drop"), "how to drop through a hatch (%s)" % hud.lesson.current())
	Input.action_press(&"move_down")
	await _tap(&"jump")
	Input.action_release(&"move_down")
	await _until(player.is_on_floor, 90)
	await _frames(20)
	_check(absf(player.global_position.y - 20 * TILE) < 2.0, "through it, into the cupboard (%.1f)" % (player.global_position.y / TILE))
	await _walk_to(12.6)
	_check(hud.lesson.current().begins_with("J: scratch\nWith W"), "with a word on scratching (%s)" % hud.lesson.current())
	hud.notes.clear()
	player.facing = 1
	await _tap(&"attack")
	await _frames(10)
	var vase := _breakable("LandingVase")
	_check(vase != null and vase.falling, "scratched, it goes over")
	var broke := await _until(func() -> bool: return GameState.has_world_flag("broke:landing_vase"), 90)
	await _frames(4)
	_check(broke and _breakable("LandingVase") == null and Quests.is_objective_done("three_vases", "green") and Quests.current_step("three_vases").id == "vases", "and smashes on the floor")
	_check(hud.notes.current().contains("green one"), "somebody heard (%s)" % hud.notes.current())
	await _walk_to(9.5)
	stuck = await _climb([[10.4, 18], [11.0, 15]])
	_check(stuck.is_empty(), "and there's a way back out %s" % str(stuck))
	# Along to the nursery, and up to the blue one.
	var asked: Dictionary = Talks.pick("biscuit")
	_check(asked.id == "hint_blue", "the blue one's next")
	game.load_room(load(WorldData.room("house_landing").scene))
	_check(_breakable("LandingVase") == null, "the green one stays broken")
	player.place_at(Vector2(29.0, 18.0) * TILE)
	await _frames(20)
	stuck = await _climb([[36.0, 15]])
	Input.action_press(&"move_right")
	var nursery := await _until_room("house_nursery", 200)
	Input.action_release(&"move_right")
	_check(stuck.is_empty() and nursery, "the nursery's along from the upper floor %s" % str(stuck))
	await _walk_to(10.6)
	stuck = await _climb([[13.6, 29], [19.8, 25], [22.8, 21], [20.0, 17], [14.0, 13], [18.6, 9]])
	_check(stuck.is_empty(), "up through the nursery, a jump at a time %s" % str(stuck))
	await _walk_to(26.0)
	player.facing = 1
	await _scratch_up()
	broke = await _until(func() -> bool: return GameState.has_world_flag("broke:blue_vase"), 90)
	_check(broke and Quests.is_objective_done("three_vases", "blue"), "the blue one goes too")
	# Down again, for the last of it.
	game.load_room(load(WorldData.room("house_hall").scene))
	player.place_at(_npc("biscuit").global_position + Vector2(-20, 0))
	await _frames(20)
	said = await _talk_through()
	_check(said.any(func(s: String) -> bool: return s.contains("Deep voices")), "the urn's left, and an odd thing to say")
	await _walk_to(33.0)
	await _until_room("house_kitchen", 120)
	await _until(player.is_on_floor, 120)
	_check(game.current_room.find_children("*", "Enemy", true, false).is_empty(), "Crumbs doesn't come back")
	# The tea chests: a scratch won't, a pounce will.
	await _walk_to(17.0)
	await _until(player.is_on_floor, 60)
	if player.global_position.y < 9.0 * TILE:
		Input.action_press(&"move_down")
		await _tap(&"jump")
		Input.action_release(&"move_down")
		await _frames(30)
	await _walk_to(20.0)
	stuck = await _climb([[22.8, 9]])
	await _walk_to(26.0)
	var chests := _breakable("TeaChests")
	_check(stuck.is_empty() and absf(player.global_position.y - 9 * TILE) < 2.0 and hud.lesson.current() == "Jump, then hold S and press K: Pounce", "onto the tea chests, and how to pounce (%s) %s" % [hud.lesson.current(), str(stuck)])
	Input.action_press(&"move_down")
	await _tap(&"attack")
	Input.action_release(&"move_down")
	await _frames(20)
	_check(is_instance_valid(chests) and not chests.is_broken, "a scratch does nothing to them")
	await _pounce()
	await _until(func() -> bool: return GameState.has_world_flag("broke:tea_chests"), 60)
	await _frames(60)
	_check(GameState.has_world_flag("broke:tea_chests") and player.global_position.y > 11.0 * TILE, "a pounce goes through (%.1f)" % (player.global_position.y / TILE))
	player.place_at(Vector2(26.5 * TILE, 22 * TILE))
	await _frames(6)
	stuck = await _climb([[25.0, 18], [27.0, 14], [25.0, 12], [22.8, 9]])
	_check(stuck.is_empty(), "the shaft can be climbed back up %s" % str(stuck))
	player.place_at(Vector2(26.5 * TILE, 22 * TILE))
	await _walk_to(53.0)
	stuck = await _climb([[50.0, 18], [44.5, 14], [48.5, 10], [44.5, 6], [50.0, 3]])
	_check(stuck.is_empty(), "up to the dining room, a jump at a time %s" % str(stuck))
	await _walk_to(51.0)
	Input.action_press(&"jump")
	var dining := await _until_room("house_dining", 90)
	Input.action_release(&"jump")
	await _until(player.is_on_floor, 120)
	_check(dining, "and in")
	await _walk_to(35.0)
	Input.action_press(&"move_right")
	var gallery := await _until_room("house_gallery", 300)
	Input.action_release(&"move_right")
	_check(gallery, "and on to the long gallery")
	await _walk_to(25.8)
	stuck = await _climb([[23.0, 19]])
	_check(absf(player.global_position.y - (22 * TILE - 52)) < 3.0, "onto the display case (%.1f)" % (player.global_position.y / TILE))
	stuck = await _climb([[23.0, 15], [27.0, 11]])
	await _walk_to(29.5)
	await _tap(&"move_up")
	await _frames(2)
	_check(stuck.is_empty() and hud.caption.current().contains("scratched it out"), "there's something up there to look at %s" % str(stuck))
	await _walk_to(34.0)
	await _until(player.is_on_floor, 120)
	stuck = await _climb([[37.5, 20], [41.6, 18]])
	_check(stuck.is_empty(), "up the steps %s" % str(stuck))
	# The urn.
	await _walk_to(46.6)
	player.facing = 1
	await _tap(&"attack")
	await _frames(20)
	_check(_breakable("Urn") != null and not GameState.has_world_flag("broke:urn"), "the urn only rocks when it's scratched")
	await _leap_to(51.6, 18)
	stuck = await _climb([[53.0, 14]])
	await _onto_the_urn()
	broke = await _until(func() -> bool: return GameState.has_world_flag("broke:urn"), 60)
	_check(stuck.is_empty() and broke and Quests.current_step("three_vases").id == "next" and not Quests.milestones.has("thrown_out"), "from above, it goes, and that's all three %s" % str(stuck))
	await _frames(90)
	_check(not game.crossing, "nothing comes of it yet")
	# What's next?
	game.load_room(load(WorldData.room("house_hall").scene))
	player.place_at(_npc("biscuit").global_position + Vector2(-20, 0))
	await _frames(20)
	_check(_npc("biscuit").mark_kind() == "ready", "Biscuit has the last of it")
	said = await _talk_through()
	_check(said.size() > 2 and said[0].ends_with("What's next?") and said[1].contains("out of my hair") and said[-1].begins_with("WOOF!"), "what's next is that he tells on the cat %s" % str(said))
	_check(Quests.state("three_vases") == Quests.DONE and Quests.milestones.has("thrown_out"), "and that's the quest done")
	# A game left just then picks up where it was: about to be caught.
	var between: Dictionary = JSON.parse_string(JSON.stringify(GameState.snapshot()))
	_check(await _close_banner(), "with a banner")
	await _until(func() -> bool: return game.crossing, 200)
	await _frames(4)
	var scene := _thrown_out()
	_check(scene != null and get_tree().paused, "and then the cat's caught")
	_check(game.sound.theme == "energetic", "the chase cue takes over while the tree is paused")
	for cue in ["jump", "run_carpet", "land", "scratch_side", "meow", "vase", "ball", "feather", "pickup", "chest", "pounce", "impact", "grunt", "defeat", "accepted", "complete", "alarm"]:
		_check(cues.has(cue), "intro plays " + cue)
	game.sound.cue_played.disconnect(record)
	await _tap_action(&"pause")
	_check(scene.t < 1.0 and not hud.map_screen.visible, "a press in its first moment doesn't skip it")
	await _until(func() -> bool: return game.current_room_id == "alley_yard", 900)
	_check(scene.t >= ThrownOut.BLACK and scene.t > 11.0, "carried off, and thrown out")
	await _until(func() -> bool: return not game.crossing and not get_tree().paused, 200)
	_check(not hud.card.showing and GameState.current_bed == "alley_yard" and Saves.read(1).run.bed == "alley_yard", "and up again in the yard, saved there")
	_check(game.sound.theme.is_empty(), "the House music and ambience end in the alley")
	_check(Quests.state("low_voices") == Quests.ACTIVE, "there are voices to look into")
	said = await _think_through()
	_check(said.size() == 3 and said[-1].contains("Low voices"), "and the cat says so %s" % str(said))
	_check(not get_tree().paused and player.state == Player.State.NORMAL, "the cat can have a look round")
	await _walk_to(33.0)
	await _tap(&"move_up")
	await _frames(2)
	_check((game.current_room.find_child("YardFence", true, false) as WorldObject).saying().begins_with("Something moved"), "there's something past the fence")
	await _frames(60)
	_check(not game.crossing and game.current_room_id == "alley_yard", "and it's only the once")
	# Loaded.
	Saves.resume(1)
	game.go_to_bed()
	await _frames(4)
	_check(WorldData.world == WorldData.STORY and game.current_room_id == "alley_yard" and player.is_asleep(), "a loaded game wakes in the yard")
	_check(Saves.describe(1).contains("Alley"), "and says so in the menu (%s)" % Saves.describe(1))
	GameState.restore(between)
	game.go_to_bed()
	await _frames(20)
	await _tap(&"move_right")
	await _until(func() -> bool: return game.crossing, 300)
	await _frames(40)
	await _tap_action(&"jump")
	await _until(func() -> bool: return not game.crossing and not get_tree().paused, 200)
	_check(game.current_room_id == "alley_yard" and not hud.card.showing, "one saved before the scene goes on to it, and a press skips it")
	await _maggie_checks()
	# What's not to be got at yet, with the cat as it is.
	GameState.new_game()
	var early := []
	for g: Array in [["house_parlour", 35.0, 15, 9], ["house_landing", 8.5, 15, 9], ["house_landing", 33.0, 15, 4], ["house_dining", 22.0, 14, 4], ["house_dining", 33.0, 18, 5]]:
		game.load_room(load(WorldData.room(g[0]).scene))
		player.place_at(Vector2(g[1] * TILE, g[2] * TILE))
		await _frames(6)
		var low := player.global_position.y
		var peak := low - await _jump_peak(false)
		if peak <= g[3] * TILE:
			early.append(g)
	_check(early.is_empty(), "the gallery, the attic stairs and the high shelves are out of a single jump's reach %s" % str(early))
	# The editor's simulator, by the story's own quests.
	if OS.execute("python3", ["--version"]) == 0:
		OS.set_environment("CAT_WORLD", "story")
		_check(_simulator_agrees(200, 4, ""), "the simulator agrees about the story's quests")
		OS.set_environment("CAT_WORLD", "test")
		GameState.new_game()
		GameState.coat = 0
	# Every line of a lesson, whatever's being played with.
	var scheme := ControlHints.scheme
	var wide := []
	for s: int in ControlHints.Scheme.values():
		ControlHints.scheme = s as ControlHints.Scheme
		for id: String in ["walk", "jump", "scratch", "fight", "map", "rest", "drop", "pounce", "urn"]:
			for line in Lesson.words(QuestData.lesson(id).text).split("\n"):
				if line.length() > 74 or line.contains("{"):
					wide.append(line)
	ControlHints.scheme = scheme
	_check(wide.is_empty(), "lessons fit the screen on keyboard, gamepad and touch %s" % str(wide))
	Saves.end()
	Saves.erase(1)
	banner.forget()
	hud.notes.clear()
	WorldData.use(WorldData.TEST)
	QuestData.use()
	GameState.new_game()


## Maggie, in the nursery: baby talk, and her three toys.
func _maggie_checks() -> void:
	var reactions := {}
	var record_maggie := func(key: String) -> void: reactions[key] = true
	game.sound.cue_played.connect(record_maggie)
	var hud: Hud = game.hud
	GameState.new_game()
	hud.quest_banner.forget()
	hud.notes.clear()
	var places := {"SquashyBear": "house_landing", "SquashyDuck": "house_kitchen", "SquashyPenguin": "house_study"}
	var toy := func(id: String) -> QuestItem: return game.current_room.find_child("Item%s_*" % id, true, false) as QuestItem
	# Not there till she's asked, even walked right through.
	var early := []
	for id: String in places:
		game.load_room(load(WorldData.room(places[id]).scene))
		await _frames(4)
		var it: QuestItem = toy.call(id)
		player.place_at(it.global_position)
		await _frames(12)
		if it.visible or it.here or Quests.items.has(id.to_snake_case()):
			early.append(id)
	_check(early.is_empty() and Quests.state("baby_talk") == Quests.AVAILABLE, "her toys aren't about before she's asked for them %s" % str(early))
	game.load_room(load(WorldData.room("house_nursery").scene))
	player.place_at(Vector2(4, 33) * TILE)
	await _frames(20)
	var kid := _npc("maggie")
	_check(kid.mark_kind() == "offer" and kid.here, "Maggie's in the nursery, with something to say")
	await _tap(&"attack")
	await _walk_to(7.2)
	await _frames(12)
	await _tap(&"move_up")
	await _frames(4)
	var box := hud.dialogue
	_check(box.showing and box.text() == "Kih-kah! Kih-kah! (It's the cat! It's the cat!)" and box._said[0] == 1, "it's baby talk, with what it means under it (%s)" % box.text())
	await _talk_through([0, 1])
	_check(Quests.state("baby_talk") == Quests.AVAILABLE, "a cat can say no")
	await _frames(20)
	await _talk_through([0])
	_check(Quests.state("baby_talk") == Quests.ACTIVE and kid.mark_kind() == "", "or go and look for them")
	await _frames(20)
	var said := await _talk_through()
	_check(said.size() == 3 and said[1].contains("where the pans are"), "she says again where they went %s" % str(said))
	# One that's in the room as it's asked for turns up there and then.
	var asked: Dictionary = JSON.parse_string(JSON.stringify(GameState.snapshot()))
	GameState.new_game()
	game.load_room(load(WorldData.room("house_kitchen").scene))
	player.place_at(Vector2(4, 22) * TILE)
	await _frames(6)
	var duck: QuestItem = toy.call("SquashyDuck")
	var hidden := not duck.visible
	Quests.start("baby_talk")
	await _frames(40)
	_check(hidden and duck.visible and duck.modulate.a > 0.95, "one turns up if the cat's there as she asks")
	GameState.restore(asked)
	# Each by a jump at most.
	hud.notes.clear()
	game.load_room(load(WorldData.room("house_kitchen").scene))
	player.place_at(Vector2(8.6, 22) * TILE)
	await _frames(20)
	await _leap_to(11.4, 19)
	_check(Quests.items.has("squashy_duck") and hud.notes.current() == "Found: The squashy duck (1 of 3)", "the duck's in the sink (%s)" % hud.notes.current())
	game.load_room(load(WorldData.room("house_study").scene))
	player.place_at(Vector2(28.6, 22) * TILE)
	await _frames(20)
	await _leap_to(31.4, 19)
	_check(Quests.items.has("squashy_penguin"), "the penguin's with the goldfish")
	# She'll have them as they come.
	game.load_room(load(WorldData.room("house_nursery").scene))
	player.place_at(Vector2(7.2, 33) * TILE)
	await _frames(20)
	kid = _npc("maggie")
	_check(kid.mark_kind() == "part" and kid._art() == "maggie", "she can be given two of them, and has none yet")
	await _talk_through()
	await _frames(20)
	await _talk_through()
	_check(Quests.is_objective_done("baby_talk", "duck") and Quests.is_objective_done("baby_talk", "penguin") and Quests.items.is_empty(), "given, they're out of the bag")
	game.load_room(load(WorldData.room("house_landing").scene))
	player.place_at(Vector2(11.0, 15) * TILE)
	await _frames(20)
	Input.action_press(&"move_down")
	await _tap(&"jump")
	Input.action_release(&"move_down")
	await _until(player.is_on_floor, 90)
	await _walk_to(8.4)
	_check(Quests.items.has("squashy_bear"), "the bear's in the clean sheets")
	game.load_room(load(WorldData.room("house_nursery").scene))
	player.place_at(Vector2(7.2, 33) * TILE)
	await _frames(20)
	kid = _npc("maggie")
	await _talk_through()
	_check(Quests.state("baby_talk") == Quests.READY and kid.mark_kind() == "ready" and kid._art() == "maggie_toys", "with all three, she's holding them")
	var hearts := GameState.max_hearts
	await _frames(20)
	said = await _talk_through()
	_check(await _close_banner() and Quests.state("baby_talk") == Quests.DONE and GameState.max_hearts == hearts + 1, "and the cat's the best one: one more heart %s" % str(said))
	game.sound.cue_played.disconnect(record_maggie)
	for key in ["babble", "plush", "heart"]:
		_check(reactions.has(key), "Baby Talk plays " + key)
	Quests.break_thing("blue_vase")
	_check(Talks.pick("maggie").id == "crash", "she saw what happened to the vase")
	# Everything she says fits a bubble.
	var long := []
	var todo: Array = []
	for talk: Dictionary in QuestData.npc("maggie").talks:
		todo.append_array(talk.lines + talk.get("again", []) + talk.get("accept", {}).get("then", []) + talk.get("decline", {}).get("then", []))
	while not todo.is_empty():
		var line: Dictionary = todo.pop_back()
		for reply: Dictionary in line.get("replies", []):
			todo.append_array(reply.then)
		if line.has("means") and DialogueBox.paginate(line.text)[0].size() + DialogueBox.paginate("(%s)" % line.means)[0].size() > DialogueBox.MAX_LINES:
			long.append(line.text)
	_check(long.is_empty(), "what she means always fits under what she says %s" % str(long))


func _breakable(id: String) -> Breakable:
	var thing := game.current_room.find_child(id, true, false) as Breakable
	return thing if thing != null and not thing.is_queued_for_deletion() else null


## The cat talking to itself: waits for it, and presses on through. Returns
## what was said.
func _think_through() -> Array:
	var out := []
	var box: DialogueBox = game.hud.dialogue
	await _until(func() -> bool: return box.showing, 300)
	for i in 400:
		if not box.showing:
			break
		if box.phase == DialogueBox.Phase.SAYING and (out.is_empty() or out[-1] != box.text()):
			out.append(box.text())
		await _tap_action(&"jump")
	await _frames(3)
	return out


func _scratch_up() -> void:
	Input.action_press(&"move_up")
	await _tap(&"attack")
	Input.action_release(&"move_up")


## From the shelf beside the long gallery's urn: a jump, and a pounce on it.
func _onto_the_urn() -> void:
	GameState.refill()
	Input.action_press(&"jump")
	Input.action_press(&"move_left")
	await _until(func() -> bool: return player.global_position.x < 49.9 * TILE, 60)
	Input.action_release(&"jump")
	Input.action_release(&"move_left")
	Input.action_press(&"move_down")
	await _tap(&"special")
	Input.action_release(&"move_down")


func _thrown_out() -> ThrownOut:
	var found := game.find_children("*", "ThrownOut", true, false)
	return found[0] as ThrownOut if not found.is_empty() else null


## Act 1 as far as it's built (docs/design/act-1.md): the rooms' rules, the way
## through them played jump by jump, and where it stops for now.
func _act1_checks() -> void:
	WorldData.use(WorldData.STORY)
	QuestData.use()
	if game.hud.dialogue.showing:  # the cat, still thinking in the parlour
		await _think_through()
	GameState.new_game()
	GameState.difficulty = GameState.Difficulty.EASY
	ControlHints.scheme = ControlHints.Scheme.KEYBOARD
	ControlHints.changed.emit()
	var hud: Hud = game.hud
	hud.quest_banner.forget()
	hud.notes.clear()
	Quests.reach_milestone("thrown_out")
	GameState.set_world_flag("scene:thrown_out")
	hud.quest_banner.forget()
	var near := []
	for id: String in WorldData.rooms():
		if id.begins_with("house_"):
			continue
		var room: Node = load(WorldData.room(id).scene).instantiate()
		near.append_array(SpawnRules.violations(room))
		room.free()
	_check(near.is_empty(), "no enemy's too near a way in, or a bed %s" % str(near))
	game.load_room(load(WorldData.room("alley_yard").scene))
	Saves.begin(1)
	await _frames(10)
	var said := await _think_through()
	_check(Quests.state("low_voices") == Quests.ACTIVE and said.size() == 3 and said[0].begins_with("Out"), "out in the yard, there are voices to look into")
	await _walk_to(38.0)
	Input.action_press(&"move_right")
	_check(await _until_room("alley_bins", 120), "the yard's open, on to Bin Lane")
	Input.action_release(&"move_right")
	if not _can_reach():
		print("  (python3 with numpy not found: the way through Act 1 not played)")
		return
	_check(await _play_route("alley_bins", "W38", "E38", "alley_row"), "over the warehouse and through the skip, to Cobbler's Row")
	_check(await _play_route("alley_row", "W38", "N75", "alley_tenements"), "up over the shops, to the tenements")
	_check(await _play_route("alley_tenements", "S70", "W8", "alley_dead_end"), "back and forth to the top, and the dead end")
	await _ambush_checks()
	await _walk_to(26.0, 900)
	await _tap(&"move_up")
	await _frames(4)
	_check(Quests.state("low_voices") == Quests.DONE and Quests.milestones.has("met_eyes"), "that's who's talking")
	_check(await _close_banner(), "with a banner")
	_check(not hud.card.showing, "they're heard out first")
	await _until(func() -> bool: return hud.card.showing, 900)
	_check(hud.card.showing and get_tree().paused, "and that's as far as it goes, for now")
	_check(GameState.room_seconds.get("alley_tenements", 0.0) > 5.0 and Saves.read(1).run.seconds.has("alley_row"), "with how long each room took, saved %s" % str(GameState.room_seconds))
	await _tap_action(&"nav_ok")
	_check(hud.card.showing, "a press straight away doesn't choose")
	await _frames(60)
	await _tap_action(&"nav_down")
	await _tap_action(&"nav_ok")
	await _frames(6)
	_check(not hud.card.showing and not get_tree().paused and player.state == Player.State.NORMAL, "the cat can stay for a look round")
	await _frames(120)
	_check(not hud.card.showing, "and it's only the once")
	_check(await _play_route("alley_dead_end", "E17", "S10", "alley_bins"), "the hole in the ground drops back into Bin Lane")
	game.load_room(load(WorldData.room("alley_dead_end").scene))
	await _walk_to(66.0)
	await _frames(60)
	_check(not (game.current_room.find_children("*", "Ambush", true, false)[0] as Ambush).is_on(), "the fight's only the once")
	await _latch_checks()
	GameState.new_game()
	GameState.set_world_flag("scene:thrown_out")
	Quests.reach_milestone("met_eyes")
	hud.quest_banner.forget()
	game.load_room(load(WorldData.room("alley_dead_end").scene))
	await _until(func() -> bool: return hud.card.showing, 300)
	var exits := []
	game.exit_to_title_scene = false
	game.exited.connect(func() -> void: exits.append(true), CONNECT_ONE_SHOT)
	await _frames(60)
	await _tap_action(&"nav_ok")
	await _frames(6)
	_check(exits.size() == 1 and not get_tree().paused, "or it's back to the title")
	WorldData.use(WorldData.TEST)
	QuestData.use()
	GameState.new_game()


## The dead end's four waves: shut in, one wave after another, and out. Dying puts
## it all back; beating it is for good.
func _ambush_checks() -> void:
	var hud: Hud = game.hud
	var ambush := game.current_room.find_children("*", "Ambush", true, false)[0] as Ambush
	var sizes := range(1, ambush.waves() + 1).map(func(n: int) -> int: return ambush.foes.filter(func(f: Dictionary) -> bool: return f.wave == n).size())
	_check(sizes.size() == 4 and sizes.min() >= 2 and sizes.max() <= 4, "four waves, of two to four %s" % str(sizes))
	await _frames(60)
	_check(ambush.phase == Ambush.Phase.WAITING, "nothing starts while the cat's in the way in")
	await _walk_to(71.0)
	_check(ambush.is_on() and hud.caption.current().contains("shut"), "well inside, it does")
	await _until(func() -> bool: return ambush.phase == Ambush.Phase.FIGHTING, 200)
	_check(ambush.left().size() == sizes[0] and hud.notes.current() == "Wave 1 of 4", "the first wave comes (%s)" % hud.notes.current())
	# They come for it, wherever it is. (Standing still, it's hit.)
	GameState.refill()
	await _until(func() -> bool: return GameState.hearts < GameState.max_hearts, 900)
	_check(GameState.hearts < GameState.max_hearts, "they come for the cat")
	GameState.god_mode = true
	player.place_at(Vector2(74, 21) * TILE)
	await _hold(&"move_right", 90)
	_check(game.current_room_id == "alley_dead_end" and player.global_position.x < 78.0 * TILE, "there's no way back")
	game.clear_enemies()
	await _until(func() -> bool: return ambush.wave == 2 and ambush.phase == Ambush.Phase.FIGHTING, 300)
	_check(ambush.left().size() == sizes[1], "beaten, the second comes")
	# Dying calls it off.
	GameState.god_mode = false
	GameState.damage(99.0)
	player._die()
	await _frames(4)
	_check(not ambush.is_on() and ambush.left().is_empty(), "the cat dies, and it's called off")
	await _until(func() -> bool: return player.state == Player.State.NORMAL and player.is_on_floor(), 300)
	await _frames(60)
	_check(ambush.phase == Ambush.Phase.WAITING and player.global_position.x > 72.0 * TILE and not ambush.is_over(), "it's back by the way in, with it all to do again")
	GameState.god_mode = true
	await _walk_to(70.0)
	for n in range(1, 5):
		await _until(func() -> bool: return ambush.wave == n and ambush.phase == Ambush.Phase.FIGHTING, 400)
		_check(ambush.wave == n and ambush.left().size() == sizes[n - 1], "wave %d" % n)
		if n == 4:
			player.place_at(Vector2(39, 21) * TILE)
			await _hold(&"move_left", 60)
			_check(player.global_position.x > 38.0 * TILE, "or on")
		game.clear_enemies()
	await _until(func() -> bool: return ambush.phase == Ambush.Phase.OVER, 300)
	_check(ambush.is_over() and Saves.read(1).run.flags.has("ambush:alley_dead_end"), "after the last, it's won, and saved")
	GameState.god_mode = false
	await _frames(60)
	player.place_at(Vector2(39, 21) * TILE)
	await _hold(&"move_left", 60)
	_check(player.global_position.x < 36.0 * TILE, "and the way on's open")


## A door bolted on one side: only a scratch from there opens it.
func _latch_checks() -> void:
	QuestData._all().get("doors", {})["latch_test"] = {"locked": "Shut, from this side.", "latch": "right"}
	var caption: Caption = game.hud.caption
	for again in 2:
		game.load_room(load(WorldData.room("alley_dead_end").scene))
		var door := (load("res://scenes/world/quest_door.tscn") as PackedScene).instantiate() as QuestDoor
		door.door_id = "latch_test"
		door.size_cells = Vector2i(1, 4)
		door.position = Vector2(57, 17) * TILE
		game.current_room.add_child(door)
		if again == 1:
			_check(door.is_open, "and it's still open when the cat's back")
			break
		player.place_at(Vector2(54, 21) * TILE)
		await _frames(10)
		await _hold(&"move_right", 40)
		await _tap(&"attack")
		await _frames(20)
		_check(not door.is_open and caption.current() == "Shut, from this side." and player.global_position.x < 57.0 * TILE, "a latched door's shut from the wrong side, scratched or not")
		player.place_at(Vector2(61, 21) * TILE)
		await _frames(10)
		await _hold(&"move_left", 60)
		_check(not door.is_open and caption.current() == QuestDoor.BOLTED, "the bolt's on the other")
		await _tap(&"attack")
		await _frames(60)
		_check(door.is_open and GameState.has_world_flag("door:latch_test"), "a scratch there opens it")
		await _hold(&"move_left", 60)
		_check(player.global_position.x < 57.0 * TILE, "and the cat's through")
	QuestData._all().get("doors", {}).erase("latch_test")


func _can_reach() -> bool:
	return OS.execute("python3", ["-c", "import numpy"]) == 0


## Plays the way through `room` that tools/reach.py finds from where the cat is
## (or portal `from`, if it's not in there) to another portal, by the buttons, with its enemies gone. Whether it comes out in `into`.
## A jump that comes down somewhere else (the cat's a shade quicker than the
## tool reckons) is planned again from there, but never one that cost a heart.
func _play_route(room: String, from: String, to: String, into: String, again := 3) -> bool:
	if game.current_room_id != room:
		game.load_room(load(WorldData.room(room).scene), StringName("Portal" + from))
	game.clear_enemies()
	await _frames(40)
	await _until(func() -> bool: return player.is_on_floor(), 200)
	var said := []
	var at := "%d,%d" % [floori(player.global_position.x / TILE), roundi(player.global_position.y / TILE) - 1]
	if OS.execute("python3", [ProjectSettings.globalize_path("res://tools/reach.py"), room, "--skill", "exact", "--at", at, "--route", to], said) != 0:
		return false
	var moves: Variant = JSON.parse_string("".join(said))
	var hearts := GameState.hearts
	if moves == null:
		print("  no way through ", room, " from ", at)
		return false
	for move: Dictionary in moves:
		var way := signf(float(move.get("run", 0.0)))
		if move.do == "walk":
			if move.to.has("portal"):
				await _press_until_out(&"move_left" if String(move.to.portal).begins_with("W") else &"move_right", room)
				break
			await _walk_near(float(move.to.x))
			continue
		await _walk_near(float(move.from) - way * 10.0)
		_steer(way)
		if way != 0.0:
			await _until(func() -> bool: return (player.global_position.x - float(move.from)) * way >= -1.0, 60)
		var feet := player.global_position.y
		var dropping: bool = move.do == "fall" and way == 0.0 and fmod(float(move.feet), 16.0) == 1.0
		if dropping:
			Input.action_press(&"move_down")
		if move.do == "jump" or dropping:
			Input.action_press(&"jump")
		for frame in 420:
			if dropping and frame == 3:
				Input.action_release(&"move_down")
			_steer(float(move.first) if frame < float(move.change) else float(move.after))
			if frame == int(move.cut):
				Input.action_release(&"jump")
			await _frames(1)
			if game.crossing or game.current_room_id != room or (frame > 6 and player.is_on_floor()):
				break
		Input.action_release(&"jump")
		_steer(0.0)
		if game.crossing or game.current_room_id != room:
			break
		await _frames(4)
		if move.to.has("portal") or absf(player.global_position.y - float(move.to.y)) > 4.0 or GameState.hearts < hearts:
			if again > 0 and GameState.hearts >= hearts:
				return await _play_route(room, from, to, into, again - 1)
			print("  %s: from (%.0f, %.0f) to (%.0f, %.0f), not %s, by %s" % [room, move.from, feet, player.global_position.x, player.global_position.y, str(move.to), str(move)])
			return false
	return await _until_room(into, 90)


func _steer(way: float) -> void:
	for pair: Array in [[&"move_left", way < 0.0], [&"move_right", way > 0.0]]:
		if pair[1]:
			Input.action_press(pair[0])
		else:
			Input.action_release(pair[0])


func _walk_near(x: float) -> void:
	for i in 200:
		var off := x - player.global_position.x
		if absf(off) < 3.0:
			break
		_steer(signf(off) if absf(off) > 12.0 or i % 3 == 0 else 0.0)
		await _frames(1)
	_steer(0.0)
	await _until(func() -> bool: return absf(player.velocity.x) < 1.0, 20)


func _press_until_out(action: StringName, room: String) -> void:
	Input.action_press(action)
	await _until(func() -> bool: return game.crossing or game.current_room_id != room, 200)
	Input.action_release(action)
