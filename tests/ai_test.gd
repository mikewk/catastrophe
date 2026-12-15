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
	print("\n%d check(s) failed" % _failures.size() if _failures else "\nAll checks passed")
	get_tree().quit(1 if _failures else 0)


## Left Trigger respawns; holding right or left while pressing View changes
## type.
func _control_checks() -> void:
	var before: Enemy = arena.enemies[0]
	_joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _frames(2)
	_joy_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_check(arena.enemies.size() == 3 and arena.enemies[0] != before, "Left Trigger respawns the enemies")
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


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_failures.append(what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
