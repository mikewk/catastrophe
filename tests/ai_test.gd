extends Node
## Checks enemy behaviours in the AI arena (tools/rooms/test_arena), one
## enemy at a time, by type.
##   godot --headless res://tests/ai_test.tscn

const TILE := 16
## The arena floor's surface (the bottom of map row 29) and a clear stretch.
const FLOOR_Y := 30 * TILE

var game: Node
var arena: MobArena
var player: Player
var _failures: Array[String] = []


func _ready() -> void:
	game = load("res://scenes/main/game.tscn").instantiate()
	game.start_room = load("res://scenes/rooms/test_arena.tscn")
	add_child(game)
	player = game.player
	await _frames(10)
	arena = game.current_room.get_node("MobArena")
	_check(arena.current_type() == "slime" and arena.enemies.size() == 3, "the arena starts with the three slimes")
	await _control_checks()
	await _slime_checks()
	arena.next_type()
	await _frames(2)
	await _ooze_checks()
	arena.next_type()
	await _frames(2)
	await _cube_checks()
	arena.next_type()
	await _frames(2)
	await _bat_checks()
	arena.next_type()
	await _frames(2)
	await _ghost_checks()
	print("\n%d check(s) failed" % _failures.size() if _failures else "\nAll checks passed")
	get_tree().quit(1 if _failures else 0)


## Left Trigger adds a set; holding right or left while pressing View changes
## type.
func _control_checks() -> void:
	# Simulated input can land a few frames late: wait for it.
	_joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	for i in 30:
		await _frames(1)
		if arena.enemies.size() > 3:
			break
	_joy_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _frames(5)
	_check(arena.enemies.size() == 6, "Left Trigger spawns another set (%d enemies)" % arena.enemies.size())
	arena.respawn()
	await _frames(1)
	_check(arena.enemies.size() == 3, "and F5's respawn clears back to one set")
	_joy_button(JOY_BUTTON_BACK)
	await _frames(1)
	_check(arena.current_type() == "slime", "View on its own doesn't change type")
	Input.action_press(&"move_right")
	_joy_button(JOY_BUTTON_BACK)
	await _frames(2)  # Input events are handled on the next frame.
	Input.action_release(&"move_right")
	_check(arena.current_type() == "ooze", "right + View goes to the next type (%s)" % arena.current_type())
	Input.action_press(&"move_left")
	_joy_button(JOY_BUTTON_BACK)
	await _frames(2)  # Input events are handled on the next frame.
	Input.action_release(&"move_left")
	_check(arena.current_type() == "slime", "left + View goes back (%s)" % arena.current_type())


func _joy_axis(axis: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	Input.parse_input_event(e)


func _joy_button(button: JoyButton) -> void:
	for pressed in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = pressed
		Input.parse_input_event(e)


## Just one creature in the arena, at map column `x`, with the cat at `cat_x`.
func _solo(id: String, x: int, cat_x: int) -> BestiaryEnemy:
	arena.respawn()
	await _frames(2)
	var keep: BestiaryEnemy = null
	for e in arena.enemies:
		if e.creature_id == id:
			keep = e
		else:
			e.queue_free()
	keep.global_position = Vector2(x * TILE + 8, FLOOR_Y)
	keep._home = keep.global_position
	_put_cat(cat_x)
	await _frames(2)
	return keep


func _put_cat(x: int) -> void:
	player.global_position = Vector2(x * TILE + 8, FLOOR_Y)
	player.velocity = Vector2.ZERO
	GameState.refill()


func _slime_checks() -> void:
	# Green, with the cat far away: hops about near home, never far.
	var green := await _solo("slime_green", 48, 4)
	var hopped := false
	var wander := 0.0
	for i in 180:
		await _frames(1)
		hopped = hopped or green.ai.state == SlimeAI.State.AIR
		wander = maxf(wander, absf(green.global_position.x - green._home.x))
	_check(hopped and wander < 72.0, "a green slime hops back and forth on its own (strays %d px)" % wander)
	# Cat 4 tiles away: it closes in and lunges.
	green = await _solo("slime_green", 48, 44)
	var start := absf(green.global_position.x - player.global_position.x)
	var lunged := false
	for i in 240:
		await _frames(1)
		_put_cat(44)
		lunged = lunged or green.ai.state == SlimeAI.State.CROUCH
	var now := absf(green.global_position.x - player.global_position.x)
	_check(now < start - 16.0 or lunged, "it hops toward a cat within 5 tiles (%d px -> %d px)" % [start, now])
	_check(lunged, "and crouches to lunge")
	# Cat 8 tiles away: green ignores it, blood comes for it.
	green = await _solo("slime_green", 48, 40)
	for i in 120:
		await _frames(1)
		_put_cat(40)
	_check(not green.ai._hunting, "a green slime doesn't notice a cat 8 tiles away")
	var blood := await _solo("slime_blood", 48, 40)
	start = absf(blood.global_position.x - player.global_position.x)
	for i in 150:
		await _frames(1)
		_put_cat(40)
	now = absf(blood.global_position.x - player.global_position.x)
	_check(blood.ai._hunting and now < start - 32.0, "a blood slime does, and comes for it (%d px -> %d px)" % [start, now])
	# Blood follows the cat up onto the 3-tile step (map columns 24-29).
	blood = await _solo("slime_blood", 33, 27)
	player.global_position = Vector2(27 * TILE + 8, 27 * TILE)
	var up := false
	for i in 300:
		await _frames(1)
		player.global_position = Vector2(27 * TILE + 8, 27 * TILE)
		player.velocity = Vector2.ZERO
		GameState.refill()
		if blood.is_on_floor() and blood.global_position.y < FLOOR_Y - 32.0:
			up = true
			break
	_check(up, "a blood slime jumps up onto a ledge to follow the cat")
	# Void: sinks when the cat comes near, can't be hit under the floor,
	# comes up close to the cat.
	var void_slime := await _solo("slime_void", 48, 44)
	var sank := false
	for i in 200:
		await _frames(1)
		_put_cat(44)
		if void_slime.ai.state == SlimeAI.State.UNDER:
			sank = true
			break
	_check(sank and void_slime.hurtbox.invulnerable and not void_slime.contact_hitbox.active,
			"a void slime sinks into the floor when the cat comes near, and can't be hit there")
	var rose := false
	for i in 180:
		await _frames(1)
		_put_cat(44)
		if void_slime.ai.state == SlimeAI.State.RISE:
			rose = true
			break
	var gap := absf(void_slime.global_position.x - player.global_position.x)
	_check(rose and gap < 24.0 and not void_slime.hurtbox.invulnerable,
			"then comes up under or beside the cat (%d px away), hittable again" % gap)
	_check(void_slime.knockback_resistance > 0.5, "and is hard to knock back")
	# Ranks scale stats.
	arena.cycle_rank()
	arena.cycle_rank()
	await _frames(2)
	var ultra: BestiaryEnemy = arena.enemies[0]
	_check(ultra.rank == Enemy.Rank.ULTRA and ultra.max_health == 9 and ultra.contact_hitbox.damage == 2,
			"ultra rank: triple health, double damage (%d HP, %d damage)" % [ultra.max_health, ultra.contact_hitbox.damage])
	arena.cycle_rank()


func _ooze_checks() -> void:
	_check(arena.current_type() == "ooze" and arena.enemies.size() == 2, "the oozes come next")
	# Rank table: 2 health; elite and ultra 4.
	var rot := await _solo("ooze_rot", 48, 4)
	_check(rot.max_health == 2, "an ooze has 2 health (%d)" % rot.max_health)
	# Rot crawls round the room: along the floor and up a wall onto the ceiling.
	rot.global_position = Vector2(74 * TILE + 8, FLOOR_Y)
	rot.ai._attach(rot.global_position, Vector2.UP, Vector2.RIGHT)
	var climbed := false
	var ceiling := false
	var trail := false
	for i in 1500:
		await _frames(1)
		_put_cat(4)
		climbed = climbed or absf(rot.ai._n.x) > 0.5
		trail = trail or arena.get_children().any(func(n: Node) -> bool: return n is RotTrail)
		if rot.ai._n.y > 0.5:
			ceiling = true
			break
	_check(climbed and ceiling, "ooze_rot creeps along the floor, up a wall and onto a ceiling")
	_check(trail, "leaving a trail of rot")
	var sting: RotTrail = null
	for n in arena.get_children():
		if n is RotTrail:
			sting = n
	_check(sting != null and is_equal_approx(sting.cat_damage(), 0.5), "that stings for half a heart")
	# Under it on the ceiling, the cat gets dropped on.
	var dropped := false
	for i in 120:
		await _frames(1)
		player.global_position = Vector2(rot.ai._feet.x, FLOOR_Y)
		player.velocity = Vector2.ZERO
		if rot.ai.state == OozeAI.State.FALL:
			dropped = true
			break
	_check(dropped, "on the ceiling, it drops when the cat walks underneath")
	var landed := false
	for i in 240:
		await _frames(1)
		if rot.ai.state == OozeAI.State.CRAWL:
			landed = true
			break
	_check(landed and rot.ai._n == Vector2.UP, "and creeps on from where it lands")
	# When it dies, its trail goes too.
	rot.health = 1
	var blow := Hitbox.new()
	blow.damage = 1
	rot._on_hit_received(blow)
	blow.free()
	await _frames(30)
	_check(not arena.get_children().any(func(n: Node) -> bool: return n is RotTrail and is_instance_valid(n) and not n.is_queued_for_deletion()),
			"ooze_rot's trail disappears when it dies")
	# Half a heart off the cat.
	GameState.refill()
	var hearts := GameState.hearts
	GameState.damage(0.5)
	_check(GameState.hearts == hearts - 0.5, "the cat can lose half a heart (%.1f left)" % GameState.hearts)
	GameState.refill()
	# Brine keeps its distance and spits; its glob leaves a slowing puddle.
	var brine := await _solo("ooze_brine", 44, 46)
	var start := absf(brine.global_position.x - player.global_position.x)
	var spat := false
	var puddle := false
	for i in 300:
		await _frames(1)
		_put_cat(46)
		spat = spat or arena.get_children().any(func(n: Node) -> bool: return n is BrineGlob)
		puddle = puddle or arena.get_children().any(func(n: Node) -> bool: return n is BrinePuddle)
	var gap := absf(brine.global_position.x - player.global_position.x)
	_check(gap > start + 24.0, "ooze_brine backs off from a cat that's close (%d px -> %d px)" % [start, gap])
	_check(spat, "and spits brine at it")
	_check(puddle, "which leaves a puddle")
	# Ultra: 4 health, faster at everything.
	arena.rank = Enemy.Rank.ULTRA
	var ultra := await _solo("ooze_brine", 44, 4)
	_check(ultra.max_health == 4 and is_equal_approx(ultra.ai.speed_scale, 1.4) and is_equal_approx(ultra.ai.ability_rate, 1.4),
			"an ultra ooze has 4 health, moves and spits 40% faster")
	arena.rank = Enemy.Rank.NORMAL


func _cube_checks() -> void:
	_check(arena.current_type() == "cube" and arena.enemies.size() == 1, "then the cube")
	var cube := await _solo("cube_gel", 50, 4)
	_check(cube.max_health == 4 and cube.knockback_resistance >= 0.9, "a cube has 4 health and barely moves when hit")
	# It sits still until it sees the cat, then slides after it.
	var x0 := cube.global_position.x
	await _frames(60)
	_check(absf(cube.global_position.x - x0) < 1.0, "it sits still with the cat out of sight")
	_put_cat(44)
	for i in 90:
		await _frames(1)
		_put_cat(44)
	_check(cube.global_position.x < x0 - 8.0, "and slides toward a cat within 8 tiles (moved %d px)" % (x0 - cube.global_position.x))
	# Standing on its top is safe.
	cube = await _solo("cube_gel", 50, 4)
	player.global_position = cube.global_position + Vector2(0.0, -cube.art_size.y - 2.0)
	player.velocity = Vector2.ZERO
	await _frames(30)
	_check(not player.is_held() and player.is_on_floor() and player.global_position.y < cube.global_position.y - 10.0,
			"the cat can stand on its top")
	# Its sides engulf: half a heart at once, then half every 0.5 s for 1.5 s.
	cube = await _solo("cube_gel", 50, 4)
	await _frames(10)
	GameState.refill()
	var hearts := GameState.hearts
	player.global_position = cube.global_position + Vector2(-cube.art_size.x / 2.0 - 4.0, 0.0)
	player.velocity = Vector2.ZERO
	await _frames(3)
	_check(player.is_held() and GameState.hearts == hearts - 0.5, "touching its side, the cat is engulfed and loses half a heart")
	var held := 0
	while player.is_held() and held < 400:
		await _frames(1)
		held += 1
	_check(absf(held / 60.0 - 1.5) < 0.1, "it's held for 1.5 s (%.2f s)" % (held / 60.0))
	_check(GameState.hearts == hearts - 2.0, "losing half a heart each 0.5 s (%.1f of %.1f left)" % [GameState.hearts, hearts])
	_check(player.velocity.y < -100.0, "then it's spat out upward")
	# Mashing jump gets out sooner: 0.1 s a press.
	cube = await _solo("cube_gel", 50, 4)
	await _frames(10)
	GameState.refill()
	player._invulnerable_timer = 0.0  # just spat out of the last one
	player.global_position = cube.global_position + Vector2(-cube.art_size.x / 2.0 - 4.0, 0.0)
	await _frames(3)
	_check(player.is_held(), "engulfed again")
	held = 0
	while player.is_held() and held < 400:
		if held % 4 == 0:
			Input.action_press(&"jump")
		elif held % 4 == 2:
			Input.action_release(&"jump")
		await _frames(1)
		held += 1
	Input.action_release(&"jump")
	_check(held / 60.0 < 1.1, "mashing jump breaks out sooner (%.2f s)" % (held / 60.0))
	# It's big enough to hide the whole cat.
	_check(cube.art_size.x >= 40.0 and cube.art_size.y >= 34.0, "a cube is big enough to hold the cat (%dx%d)" % [cube.art_size.x, cube.art_size.y])
	# For 1.5 s after the cat hits it, its sides don't engulf.
	cube = await _solo("cube_gel", 50, 4)
	await _frames(10)
	cube.ai._slam_cd = 99.0
	player._invulnerable_timer = 0.0
	cube._on_hit_received(player.scratch_hitbox)
	var hit_at := 0
	var grabbed_after := -1
	var faded := true
	var flips := 0
	var last_a := 0.0
	var rising := false
	for i in 150:
		player.global_position = cube.global_position + Vector2(-cube.art_size.x / 2.0 - 4.0, 0.0)
		player.velocity = Vector2.ZERO
		await _frames(1)
		hit_at += 1
		if player.is_held():
			grabbed_after = hit_at
			break
		var a := cube.sprite.self_modulate.a
		var warn_from := int((CubeAI.P.grace - CubeAI.P.warn) * 60.0)
		if hit_at > 2 and hit_at < warn_from - 2:
			faded = faded and a < 0.7
		if hit_at > warn_from + 2:  # the warning at the end: count the pulses
			if (a > last_a) != rising:
				flips += 1
				rising = a > last_a
		last_a = a
	_check(grabbed_after > 0 and absf(grabbed_after / 60.0 - 1.5) < 0.1,
			"after the cat hits it, it can't engulf for 1.5 s (%.2f s)" % (grabbed_after / 60.0))
	_check(faded and flips >= 4, "it's translucent meanwhile, pulsing at the end (%d turns)" % flips)
	cube.ai._let_go()
	# The slam: a swell over 1.5 s with the cat close, then the cat under it
	# is dragged in and engulfed (the usual engulf damage).
	cube = await _solo("cube_gel", 50, 46)
	cube.ai._slam_cd = 0.0
	GameState.refill()
	player._invulnerable_timer = 0.0
	var away := cube.art_size.x / 2.0 + 20.0  # under the slam, clear of its sides
	var swelled := false
	var slammed := false
	var side_grab := false
	for i in 300:
		player.global_position = Vector2(cube.global_position.x - away, FLOOR_Y)
		player.velocity = Vector2.ZERO
		await _frames(1)
		swelled = swelled or cube.ai.state == CubeAI.State.SWELL
		if player.is_held():
			slammed = swelled and absf(cube.ai._pull_from.x) > cube.art_size.x / 2.0
			side_grab = not slammed
			break
	_check(swelled and slammed and not side_grab, "with the cat close, it swells up and slams, catching the cat")
	_check(GameState.hearts == GameState.max_hearts - 0.5, "the slam engulfs for the usual half heart (%.1f left)" % GameState.hearts)
	await _frames(15)
	_check(player.is_held() and absf(player.global_position.x - cube.global_position.x) < 2.0,
			"and drags the cat inside")
	cube.ai._let_go()
	# Ranks: elite holds 3 s, ultra 6 s and moves 50% faster, and never gives up.
	arena.rank = Enemy.Rank.ULTRA
	cube = await _solo("cube_gel", 50, 4)
	_check(cube.max_health == 6 and is_equal_approx(cube.ai.hold_time, 6.0) and is_equal_approx(cube.ai.speed_scale, 1.5) and cube.ai.relentless,
			"an ultra cube has 6 health, holds for 6 s, moves 50% faster and doesn't stop chasing")
	arena.rank = Enemy.Rank.ELITE
	cube = await _solo("cube_gel", 50, 4)
	_check(cube.max_health == 6 and is_equal_approx(cube.ai.hold_time, 3.0), "an elite one has 6 health and holds for 3 s")
	arena.rank = Enemy.Rank.NORMAL
	GameState.refill()


## A lone bat at column x, at flying height; a brown one finds its roost
## from there.
func _bat(id: String, x: int, cat_x: int) -> BestiaryEnemy:
	var bat := await _solo(id, x, cat_x)
	bat.global_position = Vector2(x * TILE + 8, FLOOR_Y - 48)
	bat.velocity = Vector2.ZERO
	if id == "bat_brown":
		bat.ai._find_roost()
	else:
		bat.ai._center = bat.global_position
	await _frames(1)
	return bat


func _bat_checks() -> void:
	_check(arena.current_type() == "bat" and arena.enemies.size() == 2, "then the bats")
	# bat_brown hangs asleep from the platform above it until the cat is
	# within 7 tiles across and in view.
	var brown := await _bat("bat_brown", 16, 4)
	_check(brown.max_health == 2, "bat_brown has 2 health")
	_check(brown.ai.state == BatAI.State.SLEEP and brown.global_position.y < FLOOR_Y - 120.0 and brown.ai.squash.y < 0.0,
			"it hangs upside down from the platform above it (%d px up)" % (FLOOR_Y - brown.global_position.y))
	for i in 60:
		_put_cat(6)  # 10 tiles across
		await _frames(1)
	_check(brown.ai.state == BatAI.State.SLEEP, "it sleeps with the cat 10 tiles away")
	_put_cat(10)  # 6 tiles across
	await _frames(3)
	_check(brown.ai.state in [BatAI.State.DROP, BatAI.State.FLUTTER], "and wakes with the cat 6 tiles away")
	var d0 := brown.global_position.distance_to(player.global_position)
	var windup := 0
	var dived := false
	var hearts := GameState.hearts
	var bitten := false
	for i in 480:
		_put_cat(10)
		player._invulnerable_timer = 0.0
		hearts = GameState.hearts
		await _frames(1)
		if brown.ai.state == BatAI.State.WINDUP:
			windup += 1
		if brown.ai.state == BatAI.State.DIVE:
			dived = true
		if GameState.hearts < hearts:
			bitten = true
		if dived and bitten:
			break
	_check(brown.global_position.distance_to(player.global_position) < d0, "it flutters toward the cat")
	_check(absf(windup / 60.0 - 1.0) < 0.05, "winds up for 1 s (%.2f s)" % (windup / 60.0))
	_check(dived and bitten, "then dives, biting the cat")
	# Out of view behind the pillar, it gives up and goes back to sleep.
	var slept := false
	for i in 720:
		_put_cat(60)
		await _frames(1)
		if brown.ai.state == BatAI.State.SLEEP:
			slept = true
			break
	_check(slept and brown.global_position.distance_to(brown.ai._roost) < 1.0, "losing the cat, it flies home and sleeps")
	# bat_void circles, then teleports near the cat, warns, and darts.
	var bat := await _bat("bat_void", 48, 4)
	_check(bat.max_health == 3, "bat_void has 3 health")
	var far := 0.0
	for i in 120:
		await _frames(1)
		far = maxf(far, bat.global_position.distance_to(bat.ai._center))
	_check(bat.ai.state == BatAI.State.CIRCLE and far < 30.0, "it circles where it is with the cat far away")
	# With the cat near (any height) and in view: a 0.6 s teleport wind-up
	# with a dark purple aura and a swirl that follows the cat for 0.4 s,
	# then stays put and thickens.
	bat.global_position = Vector2(48 * TILE + 8, FLOOR_Y - 230)  # far above the cat
	bat.ai._center = bat.global_position
	bat.ai._cd = 0.0
	var channel := 0
	var moved_early := 0.0
	var moved_late := 0.0
	var last := Vector2.ZERO
	var dark_aura := true
	var first_i := 0.0
	var last_i := 0.0
	var start_dist := 0.0
	var lock_dist := 0.0
	var start_dir := 0.0
	var start_vec := Vector2.ZERO
	var turned := 0.0
	var chase_frames := int(BatAI.VOID.chase * 60.0)
	var cat_x := 44.0 * TILE + 8.0
	for i in 200:
		cat_x += 1.0  # the cat walks along
		player.global_position = Vector2(cat_x, FLOOR_Y)
		player.velocity = Vector2.ZERO
		player._invulnerable_timer = 5.0
		await _frames(1)
		if bat.ai.state == BatAI.State.CHANNEL:
			var swirl: VoidSwirl = bat.ai._swirl
			var from_cat := swirl.global_position.distance_to(_cat_center_at(cat_x))
			if channel == 0:
				first_i = swirl.intensity
				start_dist = from_cat
				var to_swirl := swirl.global_position - _cat_center_at(cat_x)
				var to_bat: Vector2 = bat.ai._center_of_bat() - _cat_center_at(cat_x)
				start_dir = rad_to_deg(absf(to_swirl.angle_to(to_bat)))
				start_vec = to_swirl
			elif channel < chase_frames - 2:
				moved_early += swirl.global_position.distance_to(last)
			if channel == chase_frames:
				lock_dist = from_cat
				turned = rad_to_deg(absf(start_vec.angle_to(swirl.global_position - _cat_center_at(cat_x))))
			elif channel > chase_frames + 2:
				moved_late += swirl.global_position.distance_to(last)
			last = swirl.global_position
			last_i = swirl.intensity
			dark_aura = dark_aura and bat.ai.charge_color().v < 0.6
			channel += 1
		elif channel > 0:
			break
	_check(channel > 0, "bat_void engages a cat far below it")
	_check(absf(channel / 60.0 - BatAI.VOID.channel) < 0.05 and dark_aura,
			"winding up its teleport for %.1f s with a dark aura (%.2f s)" % [BatAI.VOID.channel, channel / 60.0])
	_check(start_dir < 2.0, "the swirl starts straight between the cat and the bat (%.0f degrees off)" % start_dir)
	_check(moved_early > 5.0 and moved_late < 0.5, "the swirl follows the cat, then stays put (moved %d px, then %.1f)" % [moved_early, moved_late])
	_check(turned > 15.0, "it chases the cat rather than keeping its angle (turned %.0f degrees)" % turned)
	_check(absf(start_dist - BatAI.VOID.portal_start) < 3.0 and absf(lock_dist - BatAI.VOID.portal_close) < 3.0,
			"closing in from %d to %d px from the cat (%d -> %d px)" % [BatAI.VOID.portal_start, BatAI.VOID.portal_close, start_dist, lock_dist])
	_check(last_i > first_i + 0.5, "and thickens until it goes (%.2f -> %.2f)" % [first_i, last_i])
	_check(bat.ai.state == BatAI.State.WARN and bat.ai._center_of_bat().distance_to(last) < 2.0, "it appears in the swirl")
	# The warning hover, then the dart: missing the cat, it hits the floor
	# and is stunned.
	var warned := 0
	var stunned := false
	for i in 300:
		_put_cat(44)
		player._invulnerable_timer = 5.0
		await _frames(1)
		if bat.ai.state == BatAI.State.WARN:
			warned += 1
		if bat.ai.state == BatAI.State.STUN:
			stunned = true
			break
	_check(absf((warned + 1) / 60.0 - BatAI.VOID.warn) < 0.05,
			"it hovers there for %.1f s as a warning (%.2f s)" % [BatAI.VOID.warn, (warned + 1) / 60.0])
	_check(stunned, "then darts; missing the cat it hits the floor and is stunned")
	_check(is_equal_approx(BatAI.VOID.dart_time, 2.0), "a dart lasts at most 2 s")
	# Hitting the cat first ends the dart: no stun.
	bat = await _bat("bat_void", 48, 4)
	bat.ai._cd = 0.0
	player._invulnerable_timer = 0.0
	var bit := false
	for i in 300:
		_put_cat(44)
		await _frames(1)
		if GameState.hearts < GameState.max_hearts:
			bit = true
			await _frames(30)
			break
	_check(bit and bat.ai.state == BatAI.State.CIRCLE, "biting the cat ends its dart, without a stun (%s)" % BatAI.State.keys()[bat.ai.state])
	# A hit costs a heart and half the starting energy.
	bat = await _bat("bat_void", 48, 4)
	GameState.refill()
	player._invulnerable_timer = 0.0
	player.global_position = bat.global_position + Vector2(0.0, 6.0)
	await _frames(3)
	_check(GameState.hearts == GameState.max_hearts - 1.0 and absf(GameState.energy - (GameState.max_energy - 25.0)) < 1.0,
			"its bite costs a heart and 25 energy (%.1f hearts, %.0f energy)" % [GameState.hearts, GameState.energy])
	# Stunned: it drops, takes double damage, then flies again after 2 s.
	_put_cat(4)
	bat.ai._dir = Vector2.DOWN
	bat.ai._stun()
	var y0 := bat.global_position.y
	await _frames(30)
	_check(bat.global_position.y > y0 + 10.0 and not bat.contact_hitbox.active, "a stunned bat drops, harmless")
	var before := bat.health
	bat._on_hit_received(player.scratch_hitbox)
	_check(before - bat.health == 2 * player.scratch_hitbox.damage, "and takes double damage (%d)" % (before - bat.health))
	var stun := 30
	while bat.ai.state == BatAI.State.STUN and stun < 300:
		await _frames(1)
		stun += 1
	_check(absf(stun / 60.0 - 2.0) < 0.1 and bat.flying, "for 2 s, then it flies again (%.2f s)" % (stun / 60.0))
	# Ranks: elite and ultra move 50% faster with double health; an ultra's
	# bites heal it.
	arena.rank = Enemy.Rank.ELITE
	brown = await _bat("bat_brown", 16, 4)
	_check(brown.max_health == 4 and is_equal_approx(brown.ai.speed_scale, 1.5) and not brown.ai.heals,
			"an elite bat_brown has 4 health and moves 50% faster")
	arena.rank = Enemy.Rank.ULTRA
	bat = await _bat("bat_void", 48, 4)
	_check(bat.max_health == 6 and is_equal_approx(bat.ai.speed_scale, 1.5), "an ultra bat_void has 6 health and moves 50% faster")
	bat.health = 3
	bat.ai._on_bite(player)
	_check(bat.health == 4, "and its bites heal it")
	arena.rank = Enemy.Rank.NORMAL
	GameState.refill()


## A lone ghost at column x, floating at the cat's height.
func _ghost(id: String, x: int, cat_x: int) -> BestiaryEnemy:
	var g := await _solo(id, x, cat_x)
	g.global_position = Vector2(x * TILE + 8, FLOOR_Y)
	g.velocity = Vector2.ZERO
	g.ai.state = GhostAI.State.IDLE  # forget the cat from before the move
	await _frames(1)
	return g


func _ghost_checks() -> void:
	_check(arena.current_type() == "ghost" and arena.enemies.size() == 2, "then the ghosts")
	# They notice the cat from 2/3 of the screen away (but not much further).
	var pale := await _ghost("ghost_pale", 34, 4)  # 30 tiles: too far
	pale.ai._fade_timer = 99.0
	await _frames(20)
	_check(pale.ai.state == GhostAI.State.IDLE, "a ghost doesn't notice a cat 30 tiles away")
	pale = await _ghost("ghost_pale", 30, 4)  # 26 tiles
	pale.ai._fade_timer = 99.0
	await _frames(5)
	_check(pale.ai.state == GhostAI.State.FOLLOW, "but notices one 26 tiles away (2/3 of the screen)")
	# Through terrain: from beyond the pillar to the cat.
	pale = await _ghost("ghost_pale", 64, 50)
	pale.ai._fade_timer = 99.0
	for i in 360:
		_put_cat(50)
		player.facing = -1  # facing away
		await _frames(1)
	_check(pale.global_position.x < 57 * TILE, "ghost_pale drifts straight through the pillar to the cat")
	# Half speed while the cat faces it.
	pale = await _ghost("ghost_pale", 30, 10)
	pale.ai._fade_timer = 99.0
	await _frames(40)
	var speeds := []
	for facing in [-1, 1]:  # away (the ghost is to the right), then toward it
		var x0 := pale.global_position.x
		for i in 60:
			_put_cat(10)
			player.facing = facing
			await _frames(1)
		speeds.append(absf(pale.global_position.x - x0))
	_check(speeds[0] > 30.0 and absf(speeds[1] / speeds[0] - 0.5) < 0.15,
			"it follows at a moderate pace, half as fast while the cat faces it (%d, %d px/s)" % speeds)
	# Vanishing: flickers out over 0.5 s, gone 1-3 s, back over 0.5 s, then at
	# least 5 s before the next. It can't hit or be hit meanwhile.
	pale = await _ghost("ghost_pale", 30, 4)
	pale.ai._fade_timer = 0.0
	var times := {GhostAI.Fade.FADING_OUT: 0, GhostAI.Fade.HIDDEN: 0, GhostAI.Fade.FADING_IN: 0}
	var turns := 0
	var last_a := 1.0
	var falling := true
	var untouchable := true
	for i in 360:
		_put_cat(4)
		await _frames(1)
		var f: int = pale.ai.fade
		if f == GhostAI.Fade.SHOWN:
			if times[GhostAI.Fade.FADING_IN] > 0:
				break
			continue
		times[f] += 1
		untouchable = untouchable and pale.hurtbox.invulnerable and not pale.contact_hitbox.active
		var a := pale.sprite.self_modulate.a
		if f == GhostAI.Fade.FADING_OUT and (a < last_a) != falling:
			turns += 1
			falling = a < last_a
		last_a = a
	_check(absf(times[GhostAI.Fade.FADING_OUT] / 60.0 - 0.5) < 0.05 and turns >= 4,
			"ghost_pale flickers out over 0.5 s (%.2f s, %d flickers)" % [times[GhostAI.Fade.FADING_OUT] / 60.0, turns])
	var gone: float = times[GhostAI.Fade.HIDDEN] / 60.0
	_check(gone >= 0.95 and gone <= 3.05, "stays gone 1-3 s (%.2f s)" % gone)
	_check(absf(times[GhostAI.Fade.FADING_IN] / 60.0 - 0.5) < 0.05, "and fades back in over 0.5 s")
	_check(untouchable, "it can't hit or be hit while fading or gone")
	_check(pale.ai.fade == GhostAI.Fade.SHOWN and pale.ai._fade_timer >= 4.9 and not pale.hurtbox.invulnerable,
			"then it stays at least 5 s (%.1f s)" % pale.ai._fade_timer)
	# Pit spikes don't hurt a ghost floating over them.
	var spikes: Node2D = null
	for n in get_tree().get_nodes_in_group(&"hazards"):
		if n is Spikes and n.hurts_enemies:
			spikes = n
	if spikes:
		pale.ai._fade_timer = 99.0
		var hp := pale.health
		for i in 30:
			pale.global_position = spikes.global_position
			await _frames(1)
		_check(pale.health == hp, "and pit spikes don't hurt it")
	# ghost_void: slow; in reach it stops and winds up for 2 s, showing the
	# blast area, then a ring of flame hits the cat (1 heart).
	var g := await _ghost("ghost_void", 30, 4)
	await _frames(30)
	var x0 := g.global_position.x
	for i in 60:
		_put_cat(4)
		await _frames(1)
	var slow := absf(g.global_position.x - x0)
	_check(slow > 10.0 and slow < speeds[0] * 0.7, "ghost_void follows slowly (%d px/s)" % slow)
	g = await _ghost("ghost_void", 30, 27)  # 48 px away: in reach
	player._invulnerable_timer = 0.0
	var wound := 0
	var shown_area := false
	var grows: Array[float] = []
	var hit_at := -1
	for i in 240:
		_put_cat(27)
		player._invulnerable_timer = 0.0 if hit_at < 0 else 5.0
		var hearts := GameState.hearts
		await _frames(1)
		if g.ai.state == GhostAI.State.WINDUP:
			wound += 1
			var blast: GhostBlast = g.ai._blast
			shown_area = shown_area or (blast != null and is_equal_approx(blast.radius, 64.0) and blast._ripple_rect.visible)
			if blast:
				grows.append(blast._ripple.get_shader_parameter(&"grow"))
		if GameState.hearts < hearts and hit_at < 0:
			hit_at = i
			_check(GameState.hearts == hearts - 1.0, "the ring costs 1 heart")
		if hit_at >= 0 and i > hit_at + 30:
			break
	_check(absf(wound / 60.0 - 2.0) < 0.05, "it stops and winds up for 2 s (%.2f s)" % (wound / 60.0))
	_check(shown_area, "showing the whole blast area (64 px round it)")
	_check(grows.size() > 14 and grows[0] < 0.3 and grows[5] > grows[0] and grows[5] < 0.99 and grows[12] > 0.99,
			"the telegraph spreads out from the ghost over the first 0.2 s (%.2f, %.2f, %.2f)" % [grows[0], grows[5], grows[12]])
	_check(hit_at >= 0, "then the ring of flame hits the cat")
	# A cat beyond the blast's reach is safe.
	g = await _ghost("ghost_void", 30, 30)
	g.global_position.x = 30 * TILE + 8
	var safe := true
	for i in 200:
		player.global_position = Vector2(g.global_position.x - 84.0, FLOOR_Y)
		player.velocity = Vector2.ZERO
		player._invulnerable_timer = 0.0
		GameState.refill()
		g.velocity = Vector2.ZERO
		if g.ai.state == GhostAI.State.FOLLOW and g.ai._cd <= 0.0:
			g.ai._follow_void(player, 30.0, 0.016)  # wind up anyway
		var hearts := GameState.hearts
		await _frames(1)
		g.global_position.x = 30 * TILE + 8
		safe = safe and GameState.hearts == hearts
	_check(safe, "a cat just outside the blast's reach isn't hit")
	# Ranks.
	arena.rank = Enemy.Rank.ELITE
	pale = await _ghost("ghost_pale", 30, 4)
	_check(is_equal_approx(pale.ai.speed_scale, 1.25) and _pale_hide(pale) == [2.0, 4.0],
			"an elite ghost_pale moves 25% faster and vanishes for 2-4 s")
	g = await _ghost("ghost_void", 30, 4)
	_check(is_equal_approx(g.ai.speed_scale, 1.25) and is_equal_approx(g.ai.blast_radius, 80.0),
			"an elite ghost_void moves 25% faster with a 25% bigger blast")
	arena.rank = Enemy.Rank.ULTRA
	pale = await _ghost("ghost_pale", 30, 4)
	player.facing = 1 if pale.global_position.x > player.global_position.x else -1  # looking at it
	_check(is_equal_approx(pale.ai.speed_scale, 1.5) and pale.ai._gaze(player) == 1.0,
			"an ultra ghost_pale moves 50% faster and the cat's gaze doesn't slow it")
	g = await _ghost("ghost_void", 30, 4)
	_check(is_equal_approx(g.ai.speed_scale, 1.5) and is_equal_approx(g.ai.windup, 1.0) and is_equal_approx(g.ai.blast_radius, 48.0),
			"an ultra ghost_void moves 50% faster, winds up in 1 s, with a 25% smaller blast")
	arena.rank = Enemy.Rank.NORMAL
	GameState.refill()


func _pale_hide(g: BestiaryEnemy) -> Array:
	return [GhostAI.PALE.hide_min[g.rank], GhostAI.PALE.hide_max[g.rank]]


## Where a bat aims at a cat standing at x (on the floor).
func _cat_center_at(x: float) -> Vector2:
	return Vector2(x, FLOOR_Y - 10.0)


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_failures.append(what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
