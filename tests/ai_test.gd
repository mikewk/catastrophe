extends Node
## Checks enemy behaviours in the AI arena (tools/rooms/test_arena), one
## enemy at a time, by type, and the arena's debug controls.
##   godot --headless res://tests/ai_test.tscn                 everything
##   godot --headless res://tests/ai_test.tscn -- bat ghost    some sections

const TILE := 16
## The arena floor's surface (the bottom of map row 29) and a clear stretch.
const FLOOR_Y := 30 * TILE

var game: Node
var arena: MobArena
var player: Player
var _failures: Array[String] = []


## The sections, in order: the debug controls, then one per enemy type
## (the arena switches to that type first). Run some with
##   godot --headless res://tests/ai_test.tscn -- bat ghost
const SECTIONS := ["controls", "slime", "ooze", "cube", "bat", "ghost", "wisp", "spider", "beetle",
		"rat", "grub", "snake", "hand", "crow", "skull", "skeleton", "bonepile", "shade", "mimic", "eye",
		"fungus", "jelly", "imp"]


func _ready() -> void:
	var pick := TestSections.pick(SECTIONS)
	if pick.listed:
		get_tree().quit(0)
		return
	if not pick.ok:
		_failures.append("unknown section")
	game = load("res://scenes/main/game.tscn").instantiate()
	game.start_room = load("res://scenes/rooms/test_arena.tscn")
	add_child(game)
	player = game.player
	await _frames(10)
	arena = game.current_room.get_node("MobArena")
	_check(arena.current_type() == "slime" and arena.enemies.size() == 3, "the arena starts with the three slimes")
	var checks := {
		"controls": _control_checks, "slime": _slime_checks, "ooze": _ooze_checks, "cube": _cube_checks,
		"bat": _bat_checks, "ghost": _ghost_checks, "wisp": _wisp_checks, "spider": _spider_checks,
		"beetle": _beetle_checks, "rat": _rat_checks, "grub": _grub_checks, "snake": _snake_checks,
		"hand": _hand_checks, "crow": _crow_checks, "skull": _skull_checks,
		"skeleton": _skeleton_checks, "bonepile": _bonepile_checks,
		"shade": _shade_checks, "mimic": _mimic_checks, "eye": _eye_checks,
		"fungus": _fungus_checks, "jelly": _jelly_checks, "imp": _imp_checks,
	}
	for section: String in pick.run:
		print("-- ", section)
		if section != "controls":
			arena.rank = Enemy.Rank.NORMAL
			arena.set_type(section)
			await _frames(2)
		await checks[section].call()
	print("\n%d check(s) failed" % _failures.size() if _failures else "\nAll checks passed")
	for f in _failures:
		print("  FAIL: ", f)
	get_tree().quit(1 if _failures else 0)


## The controller's debug controls: off to start (and the help text with
## them); View turns them on. Then Left Trigger adds a set, Right Trigger
## defeats everything and refills the cat, the D-pad changes type (left /
## right) and rank (up / down), and neither the D-pad nor Right Trigger moves
## or dashes the cat. View again turns them off.
func _control_checks() -> void:
	GameState.set_debug_controls(false)
	arena.rank = Enemy.Rank.NORMAL
	arena.set_type("slime")
	await _frames(2)
	var hud: Hud = game.hud
	_check(not GameState.debug_controls and not hud.hint.visible and not arena._info.visible,
			"debug controls are off to start, with no help text showing")
	_check(GameState.has_all_abilities(), "starting in the AI arena, the cat has every ability")
	# R3 (debug controls on) toggles every ability off, then on again.
	_joy_button(JOY_BUTTON_RIGHT_STICK)
	await _frames(1)
	var ignored := GameState.has_all_abilities()
	GameState.set_debug_controls(true)
	_joy_button(JOY_BUTTON_RIGHT_STICK)
	await _frames(1)
	var none := GameState.ALL_ABILITIES.all(func(a: StringName) -> bool: return not GameState.has_ability(a))
	_joy_button(JOY_BUTTON_RIGHT_STICK)
	await _frames(1)
	_check(ignored and none and GameState.has_all_abilities(), "with the debug controls on, R3 turns every ability off, and on again")
	GameState.set_debug_controls(false)
	await _frames(1)
	_check(not _name_labels().is_empty() and _name_labels().all(func(l: Label) -> bool: return not l.visible),
			"and no names over the enemies' heads")
	await _pull_trigger(JOY_AXIS_TRIGGER_LEFT)
	_joy_button(JOY_BUTTON_DPAD_RIGHT)
	await _frames(3)
	_check(arena.enemies.size() == 3 and arena.current_type() == "slime", "with them off, Left Trigger and the D-pad do nothing to the arena")
	_check(_has_pad(&"move_right", JOY_BUTTON_DPAD_RIGHT) and _has_axis(&"dash", JOY_AXIS_TRIGGER_RIGHT),
			"and the D-pad moves the cat, Right Trigger dashes")
	_joy_button(JOY_BUTTON_BACK)
	await _frames(3)
	_check(GameState.debug_controls and hud.hint.visible and arena._info.visible, "View turns them on, with the help text at the top and bottom")
	_check(_name_labels().all(func(l: Label) -> bool: return l.visible), "and the enemies' names over their heads")
	_check(not _has_pad(&"move_right", JOY_BUTTON_DPAD_RIGHT) and not _has_axis(&"dash", JOY_AXIS_TRIGGER_RIGHT),
			"and takes the D-pad and Right Trigger off moving and dashing")
	await _pull_trigger(JOY_AXIS_TRIGGER_LEFT)
	_check(arena.enemies.size() == 6, "Left Trigger spawns another set (%d enemies)" % arena.enemies.size())
	_check(_name_labels().size() == 6 and _name_labels().all(func(l: Label) -> bool: return l.visible), "named too")
	GameState.damage(1.0)
	await _pull_trigger(JOY_AXIS_TRIGGER_RIGHT)
	await _frames(3)
	var alive := arena.enemies.filter(func(e: Enemy) -> bool: return is_instance_valid(e) and not e.dead)
	_check(alive.is_empty() and GameState.hearts == GameState.max_hearts, "Right Trigger defeats every enemy and refills the cat")
	for pair in [[JOY_BUTTON_DPAD_RIGHT, "ooze"], [JOY_BUTTON_DPAD_LEFT, "slime"]]:
		_joy_button(pair[0])
		await _frames(3)
		_check(arena.current_type() == pair[1], "D-pad %s: type %s" % ["right" if pair[0] == JOY_BUTTON_DPAD_RIGHT else "left", arena.current_type()])
	var ranks := []
	for b in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
		_joy_button(b)
		await _frames(3)
		ranks.append(Enemy.Rank.keys()[arena.rank].to_lower())
	_check(ranks == ["elite", "ultra", "ultra", "elite"], "D-pad up and down rank them up and down, stopping at ultra (%s)" % ", ".join(ranks))
	arena.respawn()
	await _frames(1)
	_check(arena.enemies.size() == 3, "and F5's respawn clears back to one set")
	# L3 switches the spawn points to the platforms (one each) and back.
	var floor_at := arena.enemies.map(func(e: Enemy) -> Vector2: return e.global_position)
	_joy_button(JOY_BUTTON_LEFT_STICK)
	await _frames(2)
	var plats := arena.spawn_points(true)
	var on: Array = arena.enemies.map(func(e: Enemy) -> Vector2: return e.global_position)
	var heights := {}
	for v: Vector2 in on:
		heights[Vector2(snappedf(v.x, 1.0), snappedf(v.y, 1.0))] = true
	_check(arena.on_platforms and arena.enemies.size() == 3 and plats.size() == 5
			and on.all(func(v: Vector2) -> bool: return v.y < FLOOR_Y - 60.0) and heights.size() == 3
			and absf(on[0].x - plats[0].position.x) < 1.0 and absf(on[1].x - plats[1].position.x) < 1.0,
			"L3 switches to the platforms' spawn points, each subtype on a platform of its own (lowest first)")
	_check(arena._info.text.contains("platforms"), "the help line says so")
	_key(KEY_F12)
	await _frames(2)
	_check(not arena.on_platforms and arena.enemies.size() == 3
			and arena.enemies.map(func(e: Enemy) -> Vector2: return e.global_position) == floor_at, "F12 switches back to the floor's")
	# B freezes the enemies, X is god mode, Y shows hitboxes; they stay on with
	# the debug controls off, and the HUD says which are on.
	_check(not _has_pad(&"dash", JOY_BUTTON_B) and not _has_pad(&"attack", JOY_BUTTON_X) and not _has_pad(&"special", JOY_BUTTON_Y),
			"B, X and Y stop dashing, scratching and specials while the debug controls are on")
	arena.set_type("rat")
	await _frames(5)
	var rat: Enemy = arena.enemies[0]
	_joy_button(JOY_BUTTON_B)
	await _frames(3)
	var at := rat.global_position
	await _frames(60)
	_check(GameState.enemies_frozen and rat.global_position == at and rat.process_mode == Node.PROCESS_MODE_DISABLED,
			"B freezes every enemy where it is")
	arena.spawn_set()
	await _frames(2)
	_check(arena.enemies.all(func(e: Enemy) -> bool: return e.process_mode == Node.PROCESS_MODE_DISABLED), "including ones spawned while frozen")
	# Still hittable: a real scratch from the cat lands on a frozen rat.
	var target: Enemy = arena.enemies[arena.enemies.size() - 1]
	target.max_health = 10
	target.health = 10
	player.global_position = target.global_position + Vector2(-14.0, 0.0)
	player.velocity = Vector2.ZERO
	player.facing = 1
	await _frames(3)
	var hp := target.health
	# The scratch button is a debug button just now: scratch the keyboard way.
	Input.action_press(&"attack")
	await _frames(2)
	Input.action_release(&"attack")
	await _frames(10)
	_check(target.health < hp and target.process_mode == Node.PROCESS_MODE_DISABLED,
			"a frozen enemy can still be hit (%d -> %d health)" % [hp, target.health])
	_joy_button(JOY_BUTTON_X)
	await _frames(3)
	GameState.refill()
	GameState.damage(2.0)
	_check(GameState.god_mode and GameState.hearts == GameState.max_hearts, "X is god mode: the cat takes no damage")
	_joy_button(JOY_BUTTON_Y)
	await _frames(3)
	_check(GameState.show_hitboxes and get_tree().debug_collisions_hint, "Y shows the hitboxes and collision shapes")
	var toggles: Label = hud.get_node("DebugToggles")
	_check(toggles.visible and "FROZEN" in toggles.text and "GOD" in toggles.text and "HITBOXES" in toggles.text,
			"and the HUD shows which toggles are on (%s)" % toggles.text)
	_joy_button(JOY_BUTTON_BACK)
	await _frames(3)
	_check(not GameState.debug_controls and GameState.enemies_frozen and GameState.god_mode and GameState.show_hitboxes and toggles.visible,
			"they stay on with the debug controls off")
	_check(_has_pad(&"dash", JOY_BUTTON_B) and _has_pad(&"attack", JOY_BUTTON_X) and _has_pad(&"special", JOY_BUTTON_Y),
			"and B, X and Y dash, scratch and use specials again")
	rat._die()
	await _frames(90)
	_check(not is_instance_valid(rat), "a frozen enemy that's killed still dies and goes")
	for key in [KEY_F9, KEY_F10, KEY_F11]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.pressed = true
		Input.parse_input_event(e)
		await _frames(2)
	await _frames(2)
	_check(not GameState.enemies_frozen and not GameState.god_mode and not GameState.show_hitboxes and not toggles.visible
			and arena.enemies.all(func(e) -> bool: return not is_instance_valid(e) or e.process_mode == Node.PROCESS_MODE_INHERIT),
			"F9, F10 and F11 toggle them too (here, off again)")
	_joy_button(JOY_BUTTON_BACK)
	await _frames(3)
	_joy_button(JOY_BUTTON_BACK)
	await _frames(3)
	_check(not GameState.debug_controls and not hud.hint.visible and _has_pad(&"move_right", JOY_BUTTON_DPAD_RIGHT)
			and _has_axis(&"dash", JOY_AXIS_TRIGGER_RIGHT), "View again turns them off and gives the D-pad and Right Trigger back")
	_check(_name_labels().all(func(l: Label) -> bool: return not l.visible), "and hides the names again")
	arena.rank = Enemy.Rank.NORMAL
	arena.set_type("slime")
	await _frames(2)


## A full pull and release of a trigger (simulated input can land a few
## frames late, so it waits).
func _pull_trigger(axis: JoyAxis) -> void:
	_joy_axis(axis, 1.0)
	await _frames(6)
	_joy_axis(axis, 0.0)
	await _frames(4)


func _name_labels() -> Array:
	return get_tree().get_nodes_in_group(MobArena.NAME_LABELS).filter(func(l: Node) -> bool:
		return is_instance_valid(l) and not l.is_queued_for_deletion())


func _has_pad(action: StringName, button: JoyButton) -> bool:
	return InputMap.action_get_events(action).any(func(e: InputEvent) -> bool:
		return e is InputEventJoypadButton and e.button_index == button)


func _has_axis(action: StringName, axis: JoyAxis) -> bool:
	return InputMap.action_get_events(action).any(func(e: InputEvent) -> bool:
		return e is InputEventJoypadMotion and e.axis == axis)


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


func _key(key: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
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
			var blast: AreaBlast = g.ai._blast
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


## A lone wisp at column x, at flying height.
func _wisp(id: String, x: int, cat_x: int) -> BestiaryEnemy:
	var w := await _solo(id, x, cat_x)
	w.global_position = Vector2(x * TILE + 8, FLOOR_Y - 40)
	w.velocity = Vector2.ZERO
	w.ai._center = w.ai._middle()
	w.ai._unseen = 99.0
	w.ai.state = WispAI.State.DRIFT
	await _frames(1)
	return w


func _wisp_checks() -> void:
	_check(arena.current_type() == "wisp" and arena.enemies.size() == 2, "then the wisps")
	# wisp_arcane drifts in a figure-eight on its own.
	var w := await _wisp("wisp_arcane", 48, 4)
	var lo := Vector2(INF, INF)
	var hi := -lo
	for i in 360:
		_put_cat(4)
		await _frames(1)
		var m: Vector2 = w.ai._middle() - w.ai._center
		lo = lo.min(m)
		hi = hi.max(m)
	var size := hi - lo
	_check(w.max_health == 2 and size.x > 25.0 and size.x < 60.0 and size.y > 6.0 and size.y < 30.0,
			"wisp_arcane (2 health) drifts in a lazy figure-eight (%dx%d px)" % [size.x, size.y])
	# With the cat in range: charges up and fires a homing orb (half a heart).
	w = await _wisp("wisp_arcane", 48, 54)
	w.ai._cd = 0.0
	player._invulnerable_timer = 0.0
	var charged := false
	var orb: ArcaneOrb = null
	var hit := false
	for i in 300:
		_put_cat(54)
		var hearts := GameState.hearts
		await _frames(1)
		charged = charged or (w.ai.state == WispAI.State.CHARGE and w.ai.charge() > 0.5)
		if orb == null and not w.ai._orbs.is_empty():
			orb = w.ai._orbs[0]
		if GameState.hearts == hearts - 0.5:
			hit = true
			break
	_check(charged and orb != null, "with the cat in range it charges up and fires an orb")
	_check(hit, "the orb homes in on the cat for half a heart")
	# A scratch pops an orb; on its own it fizzles out after 2 s.
	var o := ArcaneOrb.new()
	o.speed = 0.0
	arena.add_child(o)
	o.global_position = Vector2(10 * TILE, FLOOR_Y - 200)
	(o.get_child(1) as Hurtbox).receive_hit(player.scratch_hitbox)
	await _frames(2)
	_check(o.is_popped(), "a scratch pops an orb")
	o = ArcaneOrb.new()
	o.speed = 0.0
	arena.add_child(o)
	o.global_position = Vector2(10 * TILE, FLOOR_Y - 200)
	await _frames(110)
	var alive_at_1_8 := not o.is_popped()
	await _frames(15)
	_check(alive_at_1_8 and (not is_instance_valid(o) or o.is_popped()), "and an orb fizzles out after 2 s")
	# It keeps its distance: a cat coming close pushes it back.
	w = await _wisp("wisp_arcane", 48, 46)
	w.ai._cd = 99.0
	var d0: float = w.ai._center.distance_to(player.global_position)
	for i in 120:
		_put_cat(46)
		await _frames(1)
	_check(w.ai._center.distance_to(player.global_position) > d0 + 20.0, "and backs off from a cat that comes close")
	# A normal one stays put with the cat further off; an elite follows.
	w = await _wisp("wisp_arcane", 48, 56)
	w.ai._cd = 99.0
	var c0: Vector2 = w.ai._center
	for i in 120:
		_put_cat(56)
		await _frames(1)
	_check(w.ai._center.distance_to(c0) < 1.0, "a normal one doesn't follow the cat")
	arena.rank = Enemy.Rank.ELITE
	w = await _wisp("wisp_arcane", 48, 56)
	w.ai._cd = 99.0
	d0 = w.ai._center.distance_to(player.global_position)
	for i in 120:
		_put_cat(56)
		await _frames(1)
	_check(w.max_health == 4 and w.ai._center.distance_to(player.global_position) < d0 - 20.0 and is_equal_approx(WispAI.ARCANE.orb_speed[1], 67.5),
			"an elite (4 health) slowly follows the cat, with orbs 50% faster")
	arena.rank = Enemy.Rank.ULTRA
	w = await _wisp("wisp_arcane", 48, 54)
	w.ai._cd = 0.0
	for i in 200:
		_put_cat(54)
		player._invulnerable_timer = 5.0  # the orbs can't hurt it
		player.global_position.y = FLOOR_Y
		await _frames(1)
		if w.ai._orbs.size() > 0:
			break
	_check(w.max_health == 6 and is_equal_approx(WispAI.ARCANE.cast_every[2], 1.5), "an ultra (6 health) casts twice as fast")
	var lasting: ArcaneOrb = w.ai._orbs[0] if not w.ai._orbs.is_empty() else null
	if lasting:
		lasting.speed = 0.0
		lasting.target = null
		lasting.velocity = Vector2.ZERO
	await _frames(200)
	_check(lasting != null and is_instance_valid(lasting) and not lasting.is_popped(), "its orbs outlast 2 s")
	w._die()
	await _frames(2)
	_check(lasting == null or not is_instance_valid(lasting) or lasting.is_popped(), "until it dies")
	_check(WispAI.ARCANE.max_orbs == 8, "and it has at most 8 out")
	arena.rank = Enemy.Rank.NORMAL
	# wisp_ember drifts in; close, it flares 1 s (slowing to a quarter), the
	# telegraph spreading out, then bursts: 2 hearts, embers, and it's gone.
	var e := await _wisp("wisp_ember", 50, 45)
	_check(e.max_health == 1, "wisp_ember has 1 health")
	player._invulnerable_timer = 0.0
	var flare := 0
	var moved_before := 0.0
	var moved_flaring := 0.0
	var last: Vector2 = e.global_position
	var grew: Array[float] = []
	GameState.refill()
	for i in 400:
		player.global_position = Vector2(45 * TILE + 8, FLOOR_Y)
		player.velocity = Vector2.ZERO
		var hearts := GameState.hearts
		await _frames(1)
		if not is_instance_valid(e) or e.dead:
			break
		var step: float = e.global_position.distance_to(last)
		last = e.global_position
		if e.ai.state == WispAI.State.FLARE:
			flare += 1
			moved_flaring += step
			if e.ai._blast:
				grew.append(e.ai._blast._ripple.get_shader_parameter(&"grow"))
		elif flare == 0 and i > 20:
			moved_before = maxf(moved_before, step)
	await _frames(20)
	var lost := GameState.max_hearts - GameState.hearts
	_check(absf(flare / 60.0 - 1.0) < 0.05, "wisp_ember flares up for 1 s once close (%.2f s)" % (flare / 60.0))
	_check(flare > 0 and moved_flaring / flare < moved_before * 0.45, "slowing right down meanwhile")
	_check(grew.size() > 20 and grew[0] < 0.3 and grew[20] > 0.99, "its telegraph spreads out to the blast's reach")
	_check(lost == 2.0, "the burst costs 2 hearts (%.1f)" % lost)
	var sparks := get_tree().get_nodes_in_group(&"_none")
	sparks = arena.get_children().filter(func(n): return n is EmberSpark)
	_check(sparks.size() >= 3 and (not is_instance_valid(e) or e.dead), "leaves embers on the floor, and the wisp dies")
	var dying: bool = is_instance_valid(e) and e.sprite.animation == &"death"
	for i in 120:
		if not is_instance_valid(e):
			break
		await _frames(1)
	_check(dying and not is_instance_valid(e), "playing its death animation, then it's gone")
	# An ember on the floor stings (half a heart).
	await _frames(60)
	var spark: EmberSpark = null
	for sp in arena.get_children():
		if sp is EmberSpark and sp._landed:
			spark = sp
	GameState.refill()
	player._invulnerable_timer = 0.0
	if spark:
		player.global_position = spark.global_position
		await _frames(3)
	_check(spark != null and GameState.hearts == GameState.max_hearts - 0.5, "and an ember stings for half a heart")
	# It comes in at full speed, however close it gets.
	e = await _wisp("wisp_ember", 50, 45)
	var slowest := INF
	for i in 300:
		player.global_position = Vector2(45 * TILE + 8, FLOOR_Y)
		player.velocity = Vector2.ZERO
		player._invulnerable_timer = 5.0
		await _frames(1)
		if e.ai.state != WispAI.State.DRIFT:
			break
		if i > 15:
			slowest = minf(slowest, e.velocity.length())
	_check(slowest >= WispAI.EMBER.speed[0] * 0.98, "wisp_ember keeps its full speed all the way to the cat (%.0f px/s at slowest)" % slowest)
	e.queue_free()
	# Killed while flaring: no burst.
	e = await _wisp("wisp_ember", 50, 4)
	for sp in arena.get_children():
		if sp is EmberSpark:
			sp.queue_free()
	e.ai._flare()
	await _frames(20)
	e._die()
	GameState.refill()
	player._invulnerable_timer = 0.0
	for i in 60:
		player.global_position = Vector2(50 * TILE + 8, FLOOR_Y)
		await _frames(1)
	var none := arena.get_children().filter(func(n): return n is EmberSpark).is_empty()
	_check(GameState.hearts == GameState.max_hearts and none, "killed while flaring, it doesn't burst")
	# Ranks.
	arena.rank = Enemy.Rank.ELITE
	e = await _wisp("wisp_ember", 30, 4)
	_check(e.max_health == 4 and is_equal_approx(e.ai.blast_radius, 48.0) and is_equal_approx(WispAI.EMBER.speed[1], 45.0),
			"an elite wisp_ember: 4 health, 50% faster, a 50% bigger blast")
	arena.rank = Enemy.Rank.ULTRA
	e = await _wisp("wisp_ember", 30, 4)
	_check(e.max_health == 2 and is_equal_approx(WispAI.EMBER.speed[2], 75.0) and is_equal_approx(WispAI.EMBER.flare_speed[2], 1.0),
			"an ultra: 2 health, 150% faster, not slowed while flaring")
	_check(is_equal_approx(WispAI.EMBER.trigger, 1.08), "wisp_ember starts flaring 20% further out than before")
	e.ai._flare()
	player._invulnerable_timer = 5.0
	for i in 70:
		player.global_position = Vector2(4 * TILE + 8, FLOOR_Y)
		await _frames(1)
	var dim: bool = is_instance_valid(e) and not e.dead and e.sprite.self_modulate.v < 0.6
	_check(dim, "survives its burst, dimmed")
	var again := 0
	while is_instance_valid(e) and e.ai._cd > 0.0 and again < 120:
		await _frames(1)
		again += 1
	_check(is_instance_valid(e) and absf((again + 10) / 60.0 - 1.0) < 0.1 and e.sprite.self_modulate == Color.WHITE,
			"and can flare again 1 s later")
	arena.rank = Enemy.Rank.NORMAL
	for sp in arena.get_children():
		if sp is EmberSpark:
			sp.queue_free()
	GameState.refill()


## A lone spider_venom on the floor at column x.
func _venom(x: int, cat_x: int) -> BestiaryEnemy:
	var v := await _solo("spider_venom", x, cat_x)
	v.ai._attach(Vector2(x * TILE + 8, FLOOR_Y), Vector2.UP, Vector2.LEFT)
	await _frames(1)
	return v


func _spider_checks() -> void:
	_check(arena.current_type() == "spider" and arena.enemies.size() == 2, "then the spiders")
	# spider_black hangs from the platform above it on a thread.
	var s := await _solo("spider_black", 16, 6)
	s.global_position = Vector2(16 * TILE + 8, FLOOR_Y - 20)
	s.ai._find_anchor()
	for i in 30:
		_put_cat(6)
		await _frames(1)
	_check(s.max_health == 3 and s.ai.state == SpiderAI.State.HANG and s.global_position.y < FLOOR_Y - 120.0 and is_instance_valid(s.ai._thread),
			"spider_black (3 health) hangs on a thread from the platform above")
	# With the cat underneath it drops to the cat's height, bites, climbs back.
	player._invulnerable_timer = 0.0
	var dropped := 0
	var lowest := -INF
	var bit := false
	var back := false
	for i in 300:
		_put_cat(16)
		player._invulnerable_timer = 0.0 if not bit else 5.0
		var hearts := GameState.hearts
		await _frames(1)
		if s.ai.state == SpiderAI.State.DROP:
			dropped += 1
		lowest = maxf(lowest, s.global_position.y + s.art_size.y)
		if GameState.hearts == hearts - 1.0:
			bit = true
		if bit and s.ai.state == SpiderAI.State.HANG:
			back = true
			break
	_check(dropped > 0 and absf(lowest - FLOOR_Y) < 12.0, "with the cat under it, it drops to the cat's height (%d px above the floor)" % (FLOOR_Y - lowest))
	_check(bit, "and bites (1 heart)")
	_check(back, "then climbs back up")
	var normal_drop := dropped
	# Hit on the way down, it gives up the attack and goes back up, harmless.
	await _frames(90)
	player._invulnerable_timer = 0.0
	var cancelled := false
	var bit_anyway := false
	for i in 200:
		_put_cat(16)
		var hearts := GameState.hearts
		if s.ai.state == SpiderAI.State.DROP and not cancelled:
			player.global_position = s.global_position + Vector2(-20.0, 0.0)
			s._on_hit_received(player.scratch_hitbox)
			cancelled = s.ai.state == SpiderAI.State.CLIMB and not s.contact_hitbox.active
			_put_cat(16)
		await _frames(1)
		bit_anyway = bit_anyway or (cancelled and GameState.hearts < hearts)
		if cancelled and s.ai.state == SpiderAI.State.HANG:
			break
	_check(cancelled and not bit_anyway and s.ai.state == SpiderAI.State.HANG and s.contact_hitbox.active,
			"hit while dropping, spider_black climbs back without biting")
	# A hit sets it swinging.
	player.global_position = s.global_position + Vector2(-30.0, 0.0)
	s._on_hit_received(player.scratch_hitbox)
	var swung := 0.0
	for i in 20:
		await _frames(1)
		swung = maxf(swung, s.ai._angle)
	await _frames(240)
	_check(swung > 0.15 and absf(s.ai._angle) < 0.05, "a hit sets it swinging, then it settles (%.0f degrees)" % rad_to_deg(swung))
	# Elite: drops 50% faster.
	arena.rank = Enemy.Rank.ELITE
	s = await _solo("spider_black", 16, 6)
	s.global_position = Vector2(16 * TILE + 8, FLOOR_Y - 20)
	s.ai._find_anchor()
	await _frames(5)
	dropped = 0
	for i in 200:
		_put_cat(16)
		await _frames(1)
		if s.ai.state == SpiderAI.State.DROP:
			dropped += 1
		elif dropped > 0:
			break
	_check(s.max_health == 4 and absf(float(dropped) / normal_drop - 0.667) < 0.12,
			"an elite (4 health) drops 50%% faster (%d vs %d frames)" % [dropped, normal_drop])
	# Ultra: steers toward the cat as it drops, up to 20 degrees.
	arena.rank = Enemy.Rank.ULTRA
	s = await _solo("spider_black", 16, 6)
	s.global_position = Vector2(16 * TILE + 8, FLOOR_Y - 20)
	s.ai._find_anchor()
	await _frames(5)
	var widest := 0.0
	for i in 120:
		player.global_position = Vector2(s.ai._anchor.x + 38.0, FLOOR_Y)
		player.velocity = Vector2.ZERO
		player._invulnerable_timer = 5.0
		await _frames(1)
		widest = maxf(widest, s.ai._angle)
	_check(s.max_health == 6 and widest > deg_to_rad(12.0) and widest <= deg_to_rad(20.5),
			"an ultra (6 health) steers toward the cat as it drops (%.0f degrees)" % rad_to_deg(widest))
	arena.rank = Enemy.Rank.NORMAL
	# spider_venom crawls toward the cat.
	var v := await _venom(50, 44)
	v.ai._cd = 99.0
	v.ai._spit_cd = 99.0
	var x0 := v.global_position.x
	for i in 120:
		_put_cat(44)
		await _frames(1)
	_check(v.max_health == 3 and v.global_position.x < x0 - 30.0, "spider_venom (3 health) crawls toward the cat")
	# The cat gone, it paces near home, its body keeping up with it (no jumps).
	var jump := 0.0
	var went := {-1: false, 1: false}
	var last_pos := v.global_position
	for i in 480:
		_put_cat(4)
		await _frames(1)
		jump = maxf(jump, v.global_position.distance_to(last_pos))
		if v.global_position.x != last_pos.x:
			went[int(signf(v.global_position.x - last_pos.x))] = true
		last_pos = v.global_position
	_check(jump < 3.0 and went[-1] and went[1] and v.global_position.distance_to(v.ai._feet) < 0.5,
			"with the cat gone it paces to and fro, without jumping about (%.1f px at most)" % jump)
	# Up a wall to reach it: the pillar, with the cat on top.
	v = await _venom(53, 4)
	v.ai._cd = 99.0
	v.ai._spit_cd = 99.0
	var on_wall := false
	var on_ceiling := false
	var on_top := false
	for i in 600:
		player.global_position = Vector2(57 * TILE + 16, 20 * TILE)
		player.velocity = Vector2.ZERO
		player._invulnerable_timer = 5.0
		v.ai._unseen = 0.0  # it knows where the cat is
		await _frames(1)
		on_wall = on_wall or absf(v.ai._n.x) > 0.9
		on_ceiling = on_ceiling or v.ai._n.y > 0.5
		if v.ai._n.y < -0.9 and v.ai._feet.y < 20 * TILE + 2:
			on_top = true
			break
	_check(on_wall and on_top and not on_ceiling, "it climbs a wall to reach the cat on a ledge")
	_check(not v.ai._can_cling(Vector2.DOWN), "a normal one can't cling to ceilings")
	# From a few tiles off: a crouch (green aura), then a leap; its bite
	# poisons: half a heart, then a heart over 3 s, the cat tinted green.
	v = await _venom(50, 47)
	v.ai._cd = 0.0
	v.ai._spit_cd = 99.0
	player._invulnerable_timer = 0.0
	var crouch := 0
	var green := true
	var leapt := false
	var bitten_at := -1
	for i in 300:
		_put_cat(47)
		player._invulnerable_timer = 0.0 if bitten_at < 0 else player._invulnerable_timer
		GameState.hearts = GameState.max_hearts if bitten_at < 0 else GameState.hearts
		await _frames(1)
		if v.ai.state == SpiderAI.State.CROUCH:
			crouch += 1
			green = green and v.ai.charge_color().g > 0.9 and v.ai.charge_color().r < 0.7
		leapt = leapt or v.ai.state == SpiderAI.State.LEAP
		if bitten_at < 0 and GameState.hearts < GameState.max_hearts:
			bitten_at = i
			break
	_check(absf(crouch / 60.0 - 0.6) < 0.05 and green, "spider_venom crouches 0.6 s with a green aura (%.2f s)" % (crouch / 60.0))
	_check(leapt and bitten_at >= 0 and GameState.hearts == GameState.max_hearts - 0.5, "then leaps and bites, half a heart")
	_check(player.is_poisoned() and player.get_node("Visual/Sprite").self_modulate != Color.WHITE, "poisoning the cat (tinted green)")
	v.queue_free()
	for i in 200:
		player.velocity = Vector2.ZERO
		await _frames(1)
		if not player.is_poisoned():
			break
	_check(GameState.hearts == GameState.max_hearts - 1.5, "the poison takes a heart more over 3 s (%.1f left)" % GameState.hearts)
	# A new bite starts the poison over rather than stacking.
	GameState.refill()
	player.poison(2, 1.5, 0.5)
	await _frames(60)
	player.poison(2, 1.5, 0.5)
	await _frames(200)
	_check(GameState.hearts == GameState.max_hearts - 1.0, "a new bite starts it over, no stacking (%.1f left)" % GameState.hearts)
	# Web blobs: a cobweb where it lands, staying until scratched.
	for w in get_tree().get_nodes_in_group(&"spider_webs"):
		w.queue_free()
	v = await _venom(50, 44)
	v.ai._cd = 99.0
	v.ai._spit_cd = 0.0
	for i in 200:
		_put_cat(44)
		player._invulnerable_timer = 5.0
		await _frames(1)
		v.ai._cd = 99.0
		if v.ai._spit_cd > 0.0 and i > 120:
			break
	var webs := get_tree().get_nodes_in_group(&"spider_webs")
	_check(webs.size() == 1, "it spits a web blob that leaves a cobweb (%d)" % webs.size())
	if webs.size() > 0:
		await _frames(300)
		var stays: bool = is_instance_valid(webs[0]) and not webs[0]._torn
		webs[0].tear()
		_check(stays, "which stays until scratched down")
	# Ranks.
	arena.rank = Enemy.Rank.ELITE
	v = await _venom(30, 4)
	_check(v.max_health == 5 and is_equal_approx(v.ai.speed_scale, 1.5) and v.ai._can_cling(Vector2.DOWN),
			"an elite spider_venom: 5 health, 50% faster, clings to ceilings")
	arena.rank = Enemy.Rank.ULTRA
	for w in get_tree().get_nodes_in_group(&"spider_webs"):
		w.queue_free()
	v = await _venom(50, 44)
	v.ai._cd = 99.0
	v.ai._spit_cd = 0.0
	for i in 200:
		_put_cat(44)
		player._invulnerable_timer = 5.0
		await _frames(1)
		v.ai._cd = 99.0
		if v.ai._spit_cd > 0.0 and i > 120:
			break
	webs = get_tree().get_nodes_in_group(&"spider_webs")
	_check(v.max_health == 6 and v.ai._can_cling(Vector2.DOWN) and SpiderAI.VENOM.leap_range[2] > SpiderAI.VENOM.leap_range[0] and webs.size() >= 2,
			"an ultra: 6 health, clings to ceilings, leaps from further, spits 2-3 blobs (%d webs)" % webs.size())
	for w in webs:
		w.queue_free()
	arena.rank = Enemy.Rank.NORMAL
	player.cure_poison()
	GameState.refill()
	# Put on a one-way platform (it used to get stuck there, turning on the
	# spot): it paces along the top, and with the cat about, walks off the
	# end and drops.
	var top := Vector2(9 * TILE + 8, 24 * TILE)
	var p := await _solo("spider_venom", 9, 76)
	p.global_position = top
	p._home = top
	p.ai._attach(top, Vector2.UP, Vector2.RIGHT)
	var lo := top.x
	var hi := top.x
	var stayed := true
	for i in 240:
		await _frames(1)
		lo = minf(lo, p.ai._feet.x)
		hi = maxf(hi, p.ai._feet.x)
		stayed = stayed and absf(p.ai._feet.y - top.y) < 1.0 and p.ai._feet.x > 6 * TILE and p.ai._feet.x < 14 * TILE
	_check(hi - lo > 20.0 and stayed, "on a one-way platform it paces along the top (%d px) and stays on it" % (hi - lo))
	GameState.god_mode = true
	_put_cat(18)
	var off_platform := false
	for i in 360:
		await _frames(1)
		if p.ai.state != SpiderAI.State.LEAP and absf(p.ai._feet.y - FLOOR_Y) < 2.0:
			off_platform = true
			break
	GameState.god_mode = false
	_check(off_platform, "with the cat below, it walks off the platform's end and drops to the floor")
	player.cure_poison()
	GameState.refill()


## A lone beetle with its middle at (x, y) in tiles (it starts over there).
func _beetle(id: String, x: int, y: float, cat_x: int) -> BestiaryEnemy:
	var b := await _solo(id, x, cat_x)
	b.global_position = Vector2(x * TILE + 8, y * TILE + 8 + b.art_size.y / 2.0)
	b.ai._started = false
	await _frames(2)
	return b


func _beetle_checks() -> void:
	_check(arena.current_type() == "beetle" and arena.enemies.size() == 2, "then the beetles")
	var map := WallMap.of(arena)
	# beetle_iron follows the loop set for it in the arena's decor file.
	var iron := await _solo("beetle_iron", 16, 4)
	var path: BeetlePath = get_tree().get_nodes_in_group(&"beetle_paths")[0]
	_check(iron.ai._loop and iron.ai._points == path.points, "beetle_iron takes the set path nearest it (a loop)")
	var visited := {}
	var on_paper := true
	var turned := 0.0
	var last_rot: float = iron.sprite.rotation
	for i in 1500:
		_put_cat(4)
		await _frames(1)
		on_paper = on_paper and map.fits(iron.ai._center, iron.ai._radius)
		turned += absf(angle_difference(last_rot, iron.sprite.rotation))
		last_rot = iron.sprite.rotation
		for k in path.points.size():
			if iron.ai._center.distance_to(path.points[k]) < 1.5:
				visited[k] = true
		if visited.size() == path.points.size() and iron.ai._index == 1:
			break
	_check(visited.size() == path.points.size(), "and goes round it (%d of %d corners)" % [visited.size(), path.points.size()])
	_check(on_paper and turned > PI, "staying on visible wallpaper, turning to face its way")
	_check(iron.z_index < 0, "drawn on the wall, behind the cat")
	# Elsewhere, with no path near: it paces there and back.
	iron = await _beetle("beetle_iron", 52, 27, 4)
	var xs := Vector2(INF, -INF)
	for i in 600:
		_put_cat(4)
		await _frames(1)
		xs = Vector2(minf(xs.x, iron.ai._center.x), maxf(xs.y, iron.ai._center.x))
	_check(not iron.ai._loop and xs.y - xs.x > 60.0, "with no path near it, it paces there and back (%d px)" % (xs.y - xs.x))
	# It can't be hurt: hits clang off it.
	var hp := iron.health
	iron._on_hit_received(player.scratch_hitbox)
	await _frames(1)
	_check(iron.health == hp and not iron.dead, "it can't be hurt")
	# A downward scratch from above pogos off it.
	iron.ai._points = PackedVector2Array([iron.ai._center, iron.ai._center])
	player.global_position = iron.ai._center + Vector2(0.0, -30.0)
	player.velocity = Vector2(0.0, 60.0)
	player._invulnerable_timer = 5.0
	Input.action_press(&"move_down")
	Input.action_press(&"attack")
	var pogo := false
	for i in 20:
		await _frames(1)
		Input.action_release(&"attack")
		if player.velocity.y < -player.pogo_velocity * 0.8:
			pogo = true
			break
	Input.action_release(&"move_down")
	_check(pogo and iron.health == hp, "a downward scratch pogos off it")
	# Touching it: half a heart, and back to safe ground like a hazard.
	await _frames(20)
	GameState.refill()
	_put_cat(46)
	await _frames(10)
	player._invulnerable_timer = 0.0
	player.global_position = iron.global_position
	await _frames(3)
	_check(GameState.hearts == GameState.max_hearts - 0.5 and player._hazard_pending, "touching it costs half a heart and sends the cat back to safe ground")
	await _frames(90)
	# Ranks.
	arena.rank = Enemy.Rank.ELITE
	iron = await _solo("beetle_iron", 16, 4)
	_check(is_equal_approx(iron.ai.speed_scale, 1.75), "an elite beetle_iron moves 75% faster")
	arena.rank = Enemy.Rank.ULTRA
	iron = await _solo("beetle_iron", 16, 4)
	_check(is_equal_approx(iron.ai.speed_scale, 2.5), "an ultra 150% faster")
	arena.rank = Enemy.Rank.NORMAL
	# beetle_venom potters about near home with the cat far off.
	var venom := await _beetle("beetle_venom", 50, 27, 4)  # 46 tiles away
	var home: Vector2 = venom.ai._home
	var strayed := 0.0
	var lower := false
	for i in 360:
		_put_cat(4)
		await _frames(1)
		strayed = maxf(strayed, venom.ai._center.distance_to(home))
		lower = lower or venom.ai._center.y > home.y + 1.0
		on_paper = on_paper and map.fits(venom.ai._center, venom.ai._radius)
	_check(venom.max_health == 3 and strayed > 4.0 and strayed <= 48.0 and not lower and on_paper,
			"beetle_venom (3 health) potters about near home on the wallpaper (%d px)" % strayed)
	# The cat within 20 tiles: it crawls closer.
	venom = await _beetle("beetle_venom", 50, 25, 34)  # 16 tiles
	venom.ai._cd = 99.0
	var d0: float = venom.ai._center.distance_to(player.global_position)
	for i in 240:
		_put_cat(34)
		await _frames(1)
	_check(venom.ai._center.distance_to(player.global_position) < d0 - 30.0, "with the cat within 20 tiles it crawls closer")
	# Close: it turns its back and sprays a cloud that poisons the cat.
	venom = await _beetle("beetle_venom", 50, 26, 47)
	venom.ai._cd = 0.0
	player._invulnerable_timer = 0.0
	var back_turned := false
	var cloud: VenomCloud = null
	for i in 200:
		_put_cat(47)
		GameState.hearts = GameState.max_hearts if cloud == null else GameState.hearts
		await _frames(1)
		if venom.ai.state == BeetleAI.State.SPRAY and not back_turned:
			var to_cat: Vector2 = player.global_position + Vector2(0, -12) - venom.ai._center
			back_turned = venom.ai._heading.dot(to_cat.normalized()) < -0.8
		for n in arena.get_children():
			if n is VenomCloud:
				cloud = n
		if cloud and player.is_poisoned():
			break
	_check(back_turned and cloud != null, "close, it turns its back on the cat and sprays a cloud of gas")
	_check(player.is_poisoned() and GameState.hearts == GameState.max_hearts - 0.5, "which poisons the cat (half a heart, then more)")
	player.cure_poison()
	var lasted := 0
	while is_instance_valid(cloud) and cloud.active or (is_instance_valid(cloud) and cloud.is_physics_processing()):
		await _frames(1)
		lasted += 1
		if lasted > 400:
			break
	_check(absf(lasted / 60.0 + 0.0 - 2.0) < 0.6, "the cloud lingers about 2 s (%.1f s after the spray)" % (lasted / 60.0))
	# Ranks.
	arena.rank = Enemy.Rank.ELITE
	venom = await _beetle("beetle_venom", 50, 26, 4)
	_check(BeetleAI.VENOM.cloud_life[1] == 4.0 and venom.max_health == 6 and BeetleAI.VENOM.spray_every[1] == 2.0,
			"an elite beetle_venom's cloud lingers 4 s, and it sprays every 2 s")
	arena.rank = Enemy.Rank.ULTRA
	venom = await _beetle("beetle_venom", 50, 26, 4)
	_check(is_equal_approx(venom.ai.speed_scale, 2.0) and BeetleAI.VENOM.cloud_life[2] == 4.0 and BeetleAI.VENOM.spray_every[2] == 1.0,
			"an ultra moves twice as fast, its cloud lingering 4 s, spraying every 1 s")
	arena.rank = Enemy.Rank.NORMAL
	for n in arena.get_children():
		if n is VenomCloud:
			n.queue_free()
	GameState.refill()


func _rat_checks() -> void:
	_check(arena.current_type() == "rat" and arena.enemies.size() == 2, "then the rats")
	# rat_grey scurries back and forth, stopping to sniff, and won't run off
	# the edge of the spiked pit.
	var rat := await _solo("rat_grey", 44, 4)
	var sniffed := false
	var went := {-1: false, 1: false}
	var fell := false
	var last_x := rat.global_position.x
	for i in 600:
		_put_cat(4)
		await _frames(1)
		sniffed = sniffed or rat.ai.state == RatAI.State.SNIFF
		if absf(rat.global_position.x - last_x) > 0.5:
			went[int(signf(rat.global_position.x - last_x))] = true
		last_x = rat.global_position.x
		fell = fell or rat.global_position.y > FLOOR_Y + 2.0
	_check(rat.max_health == 2 and sniffed and went[-1] and went[1] and not fell,
			"rat_grey (2 health) scurries back and forth, sniffing, and never falls off an edge")
	# The cat close: dash, bite, run off, back for more.
	rat = await _solo("rat_grey", 50, 46)
	player._invulnerable_timer = 0.0
	var bit := false
	var ran := 0.0
	var again := false
	var bit_x := 0.0
	for i in 400:
		_put_cat(46)
		var hearts := GameState.hearts
		player._invulnerable_timer = 0.0 if not bit else 0.3
		await _frames(1)
		if not bit and GameState.hearts < hearts:
			bit = true
			bit_x = rat.global_position.x
		if bit:
			ran = maxf(ran, absf(rat.global_position.x - bit_x))
			if ran > 30.0 and rat.ai.state == RatAI.State.DASH:
				again = true
				break
	_check(bit and ran >= 40.0 and again, "it dashes in to bite, runs off a few tiles (%d px), then comes back" % ran)
	# On the step, with the cat below: a normal one won't follow off the edge.
	rat = await _solo("rat_grey", 27, 33)
	rat.global_position.y = 27 * TILE
	var dropped := false
	for i in 240:
		_put_cat(33)
		player._invulnerable_timer = 5.0
		await _frames(1)
		dropped = dropped or rat.global_position.y > 27 * TILE + 4.0
	_check(not dropped, "a normal rat_grey won't follow the cat off an edge")
	arena.rank = Enemy.Rank.ELITE
	rat = await _solo("rat_grey", 27, 33)
	rat.global_position.y = 27 * TILE
	dropped = false
	for i in 240:
		_put_cat(33)
		player._invulnerable_timer = 5.0
		await _frames(1)
		dropped = dropped or rat.global_position.y > 27 * TILE + 20.0
	_check(rat.max_health == 4 and dropped, "an elite (4 health) does")
	# And jumps the 3-tile step to get at the cat.
	rat = await _solo("rat_grey", 33, 33)
	var up := false
	for i in 300:
		player.global_position = Vector2(26 * TILE + 8, 27 * TILE)
		player.velocity = Vector2.ZERO
		player._invulnerable_timer = 5.0
		await _frames(1)
		if rat.is_on_floor() and rat.global_position.y < 27 * TILE + 2.0:
			up = true
			break
	_check(up, "and jumps 3 tiles up the step after the cat")
	arena.rank = Enemy.Rank.ULTRA
	rat = await _solo("rat_grey", 44, 4)
	_check(rat.max_health == 6 and is_equal_approx(rat.ai.speed_scale, 1.2) and RatAI.GREY.jump[2] == 6, "an ultra: 6 health, 20% faster, jumps 6 tiles")
	arena.rank = Enemy.Rank.NORMAL
	# rat_plague chases the cat; its bite makes the cat sick (no energy
	# refill for 3 s).
	var plague := await _solo("rat_plague", 50, 46)
	player._invulnerable_timer = 0.0
	GameState.refill()
	var sick := false
	for i in 300:
		_put_cat(46)
		GameState.energy = 10.0 if not sick else GameState.energy
		player._invulnerable_timer = 0.0 if not sick else 5.0
		await _frames(1)
		if GameState.is_sick():
			sick = true
			break
	_check(plague.max_health == 3 and sick, "rat_plague (3 health) chases the cat and its bite makes it sick")
	player._invulnerable_timer = 10.0  # no more bites while we watch the energy
	var e0 := GameState.energy
	await _frames(150)
	var still := is_equal_approx(GameState.energy, e0) and GameState.is_sick()
	await _frames(50)
	_check(still and not GameState.is_sick() and GameState.energy > e0,
			"no energy refill for 3 s (%.1f -> %.1f, sick %s)" % [e0, GameState.energy, GameState.is_sick()])
	# It follows the cat off an edge, and jumps up after it.
	plague = await _solo("rat_plague", 27, 33)
	plague.global_position.y = 27 * TILE
	dropped = false
	for i in 300:
		_put_cat(33)
		player._invulnerable_timer = 5.0
		await _frames(1)
		dropped = dropped or plague.global_position.y > 27 * TILE + 20.0
	_check(dropped, "it follows the cat off an edge")
	up = false
	for i in 300:
		player.global_position = Vector2(26 * TILE + 8, 27 * TILE)
		player.velocity = Vector2.ZERO
		player._invulnerable_timer = 5.0
		await _frames(1)
		if plague.is_on_floor() and plague.global_position.y < 27 * TILE + 2.0:
			up = true
			break
	_check(up and RatAI.PLAGUE.jump[0] == 4, "and jumps up after it (up to 4 tiles)")
	# Dying, it bursts into flies that sting the cat and other enemies.
	plague = await _solo("rat_plague", 50, 4)
	var other: BestiaryEnemy = null
	arena.respawn()
	await _frames(2)
	for e in arena.enemies:
		if e.creature_id == "rat_plague":
			plague = e
		else:
			other = e
	plague.global_position = Vector2(50 * TILE + 8, FLOOR_Y)
	other.global_position = Vector2(50 * TILE + 8, FLOOR_Y)
	other.ai.set_physics_process(false)
	other.set_physics_process(false)
	other.contact_hitbox.deactivate()  # just a bystander
	other.max_health = 99
	other.health = 99  # (and one that won't die and drop a heart)
	_put_cat(4)
	await _frames(2)
	var other_hp := other.health
	plague._die()
	await _frames(2)
	var flies: FlyCloud = null
	for n in arena.get_children():
		if n is FlyCloud:
			flies = n
	GameState.refill()
	player._invulnerable_timer = 0.0
	player.global_position = Vector2(50 * TILE + 8, FLOOR_Y)
	await _frames(5)
	await _frames(50)
	_check(flies != null and GameState.hearts == GameState.max_hearts - 0.5,
			"rat_plague dies in a cloud of flies that stings the cat (half a heart; %.1f left)" % GameState.hearts)
	_check(other_hp - other.health >= 2, "and stings other enemies in it, again and again (%d damage)" % (other_hp - other.health))
	await _frames(90)
	_check(not is_instance_valid(flies) or not flies.active, "the flies are gone after 2 s")
	if is_instance_valid(other):
		other.set_physics_process(true)
	# Ranks.
	arena.rank = Enemy.Rank.ELITE
	plague = await _solo("rat_plague", 44, 4)
	_check(plague.max_health == 6 and is_equal_approx(plague.ai.speed_scale, 1.5) and RatAI.PLAGUE.jump[1] == 6, "an elite rat_plague: 6 health, 50% faster, jumps 6 tiles")
	arena.rank = Enemy.Rank.ULTRA
	plague = await _solo("rat_plague", 44, 4)
	_check(plague.max_health == 8 and is_equal_approx(plague.ai.speed_scale, 1.6) and RatAI.PLAGUE.jump[2] == 6, "an ultra: 8 health, 60% faster, jumps 6 tiles")
	arena.rank = Enemy.Rank.NORMAL
	# A hit from the cat stuns a rat for 0.1 s (times the cat's stun_length).
	rat = await _solo("rat_grey", 50, 4)
	rat.max_health = 10
	rat.health = 10  # so two hits don't kill it
	await _frames(10)
	player.global_position = rat.global_position + Vector2(-24.0, 0.0)
	rat._on_hit_received(player.scratch_hitbox)
	var stunned := 0
	while rat.ai.is_stunned() and stunned < 60:
		await _frames(1)
		stunned += 1
	player.stun_length = 2.0
	rat._on_hit_received(player.scratch_hitbox)
	var stunned_long := 0
	while rat.ai.is_stunned() and stunned_long < 60:
		await _frames(1)
		stunned_long += 1
	player.stun_length = 1.0
	var stun_frames := roundi(RatAI.STUN * 60.0)
	_check(absi(stunned - stun_frames) <= 1 and absi(stunned_long - 2 * stun_frames) <= 1,
			"a hit from the cat stuns a rat for %.2f s, longer with a bigger stun_length (%d, %d frames)" % [RatAI.STUN, stunned, stunned_long])
	# Stunned, it's harmless to touch.
	rat._on_hit_received(player.scratch_hitbox)
	GameState.refill()
	player._invulnerable_timer = 0.0
	player.global_position = rat.global_position
	await _frames(3)
	var harmless: bool = GameState.hearts == GameState.max_hearts and rat.ai.is_stunned()
	# It pulses meanwhile, in size and brightness.
	var sizes := Vector2(INF, -INF)
	var lights := Vector2(INF, -INF)
	while rat.ai.is_stunned():
		await _frames(1)
		sizes = Vector2(minf(sizes.x, rat.ai.squash.x), maxf(sizes.y, rat.ai.squash.x))
		lights = Vector2(minf(lights.x, rat.sprite.self_modulate.r), maxf(lights.y, rat.sprite.self_modulate.r))
	_check(sizes.y - sizes.x > 0.04 and lights.y - lights.x > 0.25 and rat.sprite.self_modulate == Color.WHITE,
			"a stunned rat pulses gently, then looks normal again")
	await _frames(5)
	_check(harmless and rat.contact_hitbox.active, "a stunned rat can't hurt the cat, and can again once it's over")
	var poked := await _solo("rat_grey", 50, 4)
	var hazard := Hitbox.new()
	hazard.is_hazard = true
	arena.add_child(hazard)
	poked._on_hit_received(hazard)
	_check(not poked.ai.is_stunned(), "other hits (a hazard) don't stun it")
	hazard.queue_free()
	# The cat dying ends the chase: after it respawns the rat forgets it.
	plague = await _solo("rat_plague", 20, 15)
	for i in 60:
		_put_cat(15)
		player._invulnerable_timer = 5.0
		await _frames(1)
	var was_chasing: bool = plague.ai.state == RatAI.State.CHASE
	player._die()
	await _frames(2)
	var forgot: bool = plague.ai.state != RatAI.State.CHASE and plague.ai.cat() == null
	await _frames(90)  # respawned at the spawn point, 15 tiles off
	var chased_again := false
	for i in 240:
		await _frames(1)
		chased_again = chased_again or plague.ai.state == RatAI.State.CHASE
	_check(was_chasing and forgot and not chased_again and player.state != Player.State.DEAD,
			"the cat dying ends the plague rat's chase, and it doesn't take it up again from far off")
	GameState.refill()


## A lone grub on the floor at column x, heading `dir`.
func _grub(id: String, x: int, cat_x: int, dir := 1.0) -> BestiaryEnemy:
	var g := await _solo(id, x, cat_x)
	g.ai._feet = Vector2(x * TILE + 8, FLOOR_Y)
	g.ai._n = Vector2.UP
	g.ai._d = Vector2(dir, 0.0)
	g.ai._started = true
	await _frames(1)
	return g


func _grub_checks() -> void:
	_check(arena.current_type() == "grub" and arena.enemies.size() == 2, "then the grubs")
	# grub_pale crawls slowly, up walls and over the top.
	var g := await _grub("grub_pale", 55, 4)
	var x0: float = g.ai._feet.x
	await _frames(60)
	var crawl: float = absf(g.ai._feet.x - x0)
	var on_wall := false
	var on_top := false
	for i in 900:
		_put_cat(4)
		await _frames(1)
		on_wall = on_wall or absf(g.ai._n.x) > 0.9
		if g.ai._n.y < -0.9 and g.ai._feet.y <= 20 * TILE + 1.0:
			on_top = true
			break
	_check(g.max_health == 3 and crawl > 8.0 and crawl < 16.0, "grub_pale (3 health) crawls slowly (%.0f px/s)" % crawl)
	_check(on_wall and on_top, "up a wall and onto the top")
	# And along a ceiling, upside down.
	g = await _grub("grub_pale", 4, 4)
	g.ai._feet = Vector2(70 * TILE + 8, 23 * TILE)
	g.ai._n = Vector2.DOWN
	g.ai._d = Vector2.RIGHT
	var held := true
	for i in 120:
		_put_cat(4)
		await _frames(1)
		held = held and g.ai._n.y > 0.9 and absf(g.ai._feet.y - 23 * TILE) < 1.0
	_check(held and absf(g.ai._feet.x - (70 * TILE + 8)) > 10.0, "and along a ceiling")
	# Seeing the cat ahead (within 8 tiles): three times as fast; not behind it, nor further off.
	g = await _grub("grub_pale", 44, 50)
	await _frames(5)
	var rush: bool = g.ai.rushing
	x0 = g.ai._feet.x
	await _frames(30)
	var rush_speed: float = (g.ai._feet.x - x0) * 2.0
	g = await _grub("grub_pale", 44, 50, -1.0)
	await _frames(5)
	var behind: bool = g.ai.rushing
	g = await _grub("grub_pale", 44, 55)  # 11 tiles
	await _frames(5)
	var too_far: bool = g.ai.rushing
	_check(rush and absf(rush_speed - 36.0) < 6.0 and not behind and not too_far,
			"seeing the cat ahead within 8 tiles it speeds up threefold (%.0f px/s), not with the cat behind or 11 tiles off" % rush_speed)
	# Rushing, it slows back down as soon as the cat's behind it.
	g = await _grub("grub_pale", 44, 50)
	await _frames(5)
	var was: bool = g.ai.rushing
	player.global_position = Vector2(40 * TILE + 8, FLOOR_Y)
	await _frames(2)
	_check(was and not g.ai.rushing, "and slows back down once the cat's behind it")
	# Out of view, it slows back down.
	g = await _grub("grub_pale", 52, 4)
	player.global_position = Vector2(60 * TILE + 8, FLOOR_Y)  # beyond the pillar
	await _frames(5)
	_check(not g.ai.rushing, "and doesn't with the cat out of view")
	# Half a heart on touch.
	GameState.refill()
	player._invulnerable_timer = 0.0
	player.global_position = g.global_position
	await _frames(3)
	_check(GameState.hearts == GameState.max_hearts - 0.5, "touching it costs half a heart")
	# Ranks.
	arena.rank = Enemy.Rank.ELITE
	g = await _grub("grub_pale", 44, 55)  # 11 tiles: in an elite's sight
	await _frames(5)
	x0 = g.ai._feet.x
	await _frames(20)
	var elite_rush: float = (g.ai._feet.x - x0) * 3.0
	_check(g.max_health == 6 and g.ai.rushing and absf(elite_rush - 72.0) < 8.0,
			"an elite (6 health) sees the cat 50%% further off, and rushes at 6x (%.0f px/s)" % elite_rush)
	arena.rank = Enemy.Rank.ULTRA
	g = await _grub("grub_pale", 44, 52)
	await _frames(5)
	x0 = g.ai._feet.x
	await _frames(20)
	var ultra_rush: float = (g.ai._feet.x - x0) * 3.0
	_check(g.max_health == 8 and is_equal_approx(g.ai.speed_scale, 1.5) and g.contact_hitbox.heart_damage == 1.0 and absf(ultra_rush - 108.0) < 10.0,
			"an ultra: 8 health, 50%% faster, rushes at 9x (%.0f px/s), 1 heart on touch" % ultra_rush)
	arena.rank = Enemy.Rank.NORMAL
	# grub_rot leaves puddles of rot as it goes.
	for n in get_tree().get_nodes_in_group(&"rot_puddles"):
		n.queue_free()
	var rot := await _grub("grub_rot", 46, 4)
	for i in 240:
		_put_cat(4)
		await _frames(1)
	var puddles := get_tree().get_nodes_in_group(&"rot_puddles")
	_check(rot.max_health == 2 and puddles.size() >= 1, "grub_rot (2 health) leaves puddles of rot (%d in 4 s)" % puddles.size())
	# A puddle slows the cat and stings half a heart a second.
	for n in puddles:
		n.queue_free()
	var puddle := RotPuddle.new()
	arena.add_child(puddle)
	puddle.global_position = Vector2(30 * TILE + 8, FLOOR_Y)
	await _frames(2)
	GameState.refill()
	player._invulnerable_timer = 0.0
	var slowed := false
	var flashed := false
	var immune := false
	for i in 130:
		player.global_position = Vector2(30 * TILE + 8, FLOOR_Y)
		player.velocity = Vector2.ZERO
		await _frames(1)
		slowed = slowed or player.is_in_web()
		if player.sting_flash() > 0.5 and not flashed:
			flashed = player.get_node("Visual/Sprite").self_modulate.g < 0.8
			immune = player.is_invulnerable()
	_check(slowed and GameState.hearts == GameState.max_hearts - 1.5,
			"a rot puddle slows the cat and stings half a heart a second (%.1f left after 2 s)" % GameState.hearts)
	_check(flashed and immune, "each sting flashes the cat red, with a short immunity after")
	_put_cat(4)
	await _frames(250)
	_check(not is_instance_valid(puddle), "it dries up after 4 s")
	# Dying, it leaves a trap puddle that grows to twice the size over 2 s,
	# lasts 4 s in all, and stops the cat jumping out.
	GameState.refill()
	rot = await _grub("grub_rot", 30, 4)
	rot._die()
	await _frames(3)
	var trap: RotPuddle = null
	for n in get_tree().get_nodes_in_group(&"rot_puddles"):
		if n.trap:
			trap = n
	_check(trap != null and absf(trap.current_width() - 32.0) < 4.0, "dying, grub_rot leaves a trap puddle")
	await _frames(62)
	var half_grown := trap.current_width() if trap else 0.0
	await _frames(62)
	var grown := trap.current_width() if trap else 0.0
	_check(half_grown > 40.0 and half_grown < 56.0 and absf(grown - 64.0) < 1.0,
			"which grows to twice the size over 2 s (%.0f, then %.0f px)" % [half_grown, grown])
	player.global_position = trap.global_position
	player.velocity = Vector2.ZERO
	await _frames(5)
	Input.action_press(&"jump")
	await _frames(2)
	var tugged: bool = player.trap_tug() > 0.0 and player.get_node("Visual/Sprite").animation == &"jump"
	await _frames(1)
	Input.action_release(&"jump")
	var stuck: bool = player.is_trapped() and player.is_in_web() and player.velocity.y >= -1.0
	_check(tugged, "trying to jump, the cat flashes and starts a jump it can't finish")
	_check(stuck and GameState.hearts == GameState.max_hearts, "the cat in it is slowed and can't jump out (and isn't stung)")
	_put_cat(4)
	await _frames(130)
	_check(not is_instance_valid(trap) or trap._fading, "and it's gone 4 s after the grub died")
	await _frames(30)
	_check(not player.is_trapped(), "and the cat's free again")
	_check(GrubAI.ROT.grow_time == [2.0, 1.0, 0.5] and GrubAI.ROT.trap_life == [4.0, 5.0, 6.0],
			"elite and ultra trap puddles grow in 1 s and 0.5 s, lasting 5 s and 6 s")
	arena.rank = Enemy.Rank.ELITE
	rot = await _grub("grub_rot", 30, 4)
	_check(rot.max_health == 4, "an elite grub_rot has 4 health")
	rot._die()
	await _frames(3)
	var elite_trap: RotPuddle = null
	for n in get_tree().get_nodes_in_group(&"rot_puddles"):
		if n.trap:
			elite_trap = n
	_check(elite_trap != null and elite_trap.sting == 0.5 and GrubAI.ROT.trap_sting[2] == 0.5,
			"elite and ultra trap puddles sting too, half a heart a second")
	arena.rank = Enemy.Rank.ULTRA
	rot = await _grub("grub_rot", 30, 4)
	_check(rot.max_health == 6, "an ultra 6")
	arena.rank = Enemy.Rank.NORMAL
	for n in get_tree().get_nodes_in_group(&"rot_puddles"):
		n.queue_free()
	GameState.refill()


func _snake_checks() -> void:
	_check(arena.current_type() == "snake" and arena.enemies.size() == 2, "then the snakes")
	# snake_venom sits coiled, swaying.
	var s := await _solo("snake_venom", 50, 4)
	var sway := Vector2(INF, -INF)
	for i in 120:
		_put_cat(4)
		await _frames(1)
		sway = Vector2(minf(sway.x, s.ai.squash.x), maxf(sway.y, s.ai.squash.x))
	_check(s.max_health == 3 and s.ai.state == SnakeAI.State.COILED and sway.y - sway.x > 0.04, "snake_venom (3 health) sits coiled, swaying")
	# With the cat within 8 tiles: it slithers toward it.
	s = await _solo("snake_venom", 52, 44)
	var x0 := s.global_position.x
	for i in 60:
		_put_cat(44)
		player._invulnerable_timer = 5.0
		await _frames(1)
	_check(s.global_position.x < x0 - 12.0, "with the cat within 8 tiles it slithers toward it")
	# Within 3 tiles in front: rattles 0.5 s (aura), strikes 2 tiles, snaps back; the bite poisons.
	s = await _solo("snake_venom", 50, 47)
	GameState.refill()
	player._invulnerable_timer = 0.0
	var rattle := 0
	var start_x := s.global_position.x
	var furthest := 0.0
	var bitten := false
	for i in 120:
		_put_cat(47)
		var hearts := GameState.hearts
		await _frames(1)
		if s.ai.state == SnakeAI.State.RATTLE:
			rattle += 1
			start_x = s.global_position.x
		if s.ai.state in [SnakeAI.State.STRIKE, SnakeAI.State.RECOIL]:
			furthest = maxf(furthest, absf(s.global_position.x - start_x))
		bitten = bitten or GameState.hearts < hearts
		if s.ai.state == SnakeAI.State.REST:
			break
	_check(absf(rattle / 60.0 - 0.5) < 0.05, "close in front, snake_venom rattles for 0.5 s (%.2f s)" % (rattle / 60.0))
	_check(furthest > 20.0 and absf(s.global_position.x - start_x) < 3.0, "then strikes forward (%.0f px) and snaps back" % furthest)
	_check(bitten and player.is_poisoned(), "its bite poisons the cat")
	player.cure_poison()
	# Ranks.
	arena.rank = Enemy.Rank.ELITE
	s = await _solo("snake_venom", 50, 4)
	_check(s.max_health == 6 and SnakeAI.VENOM.strike_time[1] < SnakeAI.VENOM.strike_time[0] / 1.4, "an elite snake_venom (6 health) strikes 50% faster")
	arena.rank = Enemy.Rank.ULTRA
	s = await _solo("snake_venom", 52, 49)
	var strikes := 0
	var was_striking := false
	start_x = s.global_position.x
	furthest = 0.0
	for i in 120:
		_put_cat(49)
		player._invulnerable_timer = 5.0
		await _frames(1)
		if s.ai.state == SnakeAI.State.RATTLE:
			start_x = s.global_position.x
		var striking: bool = s.ai.state == SnakeAI.State.STRIKE
		if striking and (not was_striking or s.ai._timer > SnakeAI.VENOM.strike_time[2] - 0.02):
			if not was_striking or s.ai._from_x != start_x:
				strikes += 1 if not was_striking else 0
		was_striking = striking
		if s.ai.state in [SnakeAI.State.STRIKE, SnakeAI.State.RECOIL]:
			furthest = maxf(furthest, absf(s.global_position.x - start_x))
		if s.ai.state == SnakeAI.State.REST:
			break
	_check(s.max_health == 8 and SnakeAI.VENOM.lunge[2] == 3 and SnakeAI.VENOM.strikes[2] == 2 and furthest > 80.0 and furthest < 100.0
			and absf(s.global_position.x - start_x) < 3.0,
			"an ultra (8 health) strikes twice, the second on from the first (%.0f px out), then snaps back" % furthest)
	arena.rank = Enemy.Rank.NORMAL
	# snake_void: rattles, then 4 orbs over 1 s at the cat (half a heart each).
	var v := await _solo("snake_void", 50, 47)
	GameState.refill()
	player._invulnerable_timer = 0.0
	var orbs: Array = []
	var first_at := -1
	var last_at := -1
	var hit := false
	for i in 150:
		_put_cat(47)
		var hearts := GameState.hearts
		await _frames(1)
		for n in arena.get_children():
			if n is VoidOrb and n not in orbs:
				orbs.append(n)
				if first_at < 0:
					first_at = i
				last_at = i
		if GameState.hearts == hearts - 0.5:
			hit = true
		if v.ai.state == SnakeAI.State.REST:
			break
	_check(v.max_health == 4 and orbs.size() == 4 and absf((last_at - first_at) / 60.0 - 1.0) < 0.05,
			"snake_void (4 health) fires 4 orbs over 1 s (%d over %.2f s)" % [orbs.size(), (last_at - first_at) / 60.0])
	_check(hit, "an orb costs the cat half a heart")
	# It casts with the cat up to 12 tiles in front: 11 tiles off it does,
	# 13 it doesn't (held still, so it can't slither closer).
	var cast_at := {}
	for gap in [11, 13]:
		v = await _solo("snake_void", 55, 55 - gap)
		v.ai.state = SnakeAI.State.COILED  # not a rattle begun where it spawned
		var cast_far := false
		for i in 90:
			_put_cat(55 - gap)
			player._invulnerable_timer = 5.0
			v.velocity.x = 0.0
			v.global_position.x = 55 * TILE + 8
			await _frames(1)
			if v.ai.state == SnakeAI.State.RATTLE:
				cast_far = true
				break
		cast_at[gap] = cast_far
	_check(cast_at[11] and not cast_at[13], "snake_void casts with the cat up to 12 tiles in front")
	_check(SnakeAI.VOID.range_scale.size() == 3 and SnakeAI.VENOM.range_scale.size() == 3, "each snake's ranges can be scaled by rank")
	# An orb flies straight, popping on a wall, or lasting 3 s.
	var o := VoidOrb.new()
	arena.add_child(o)
	o.global_position = Vector2(54 * TILE, FLOOR_Y - 60)
	o.velocity = Vector2(110.0, 0.0)
	await _frames(40)
	_check(not is_instance_valid(o) or o.is_popped(), "an orb pops on a wall")
	o = VoidOrb.new()
	arena.add_child(o)
	o.global_position = Vector2(46 * TILE, 8 * TILE)
	o.velocity = Vector2.ZERO
	await _frames(170)
	var alive := is_instance_valid(o) and not o.is_popped()
	await _frames(20)
	_check(alive and (not is_instance_valid(o) or o.is_popped()), "and lasts 3 s at most")
	# Ranks.
	arena.rank = Enemy.Rank.ELITE
	v = await _solo("snake_void", 50, 4)
	_check(v.max_health == 6 and SnakeAI.VOID.orb_speed[1] == 247.5 and SnakeAI.VOID.rest[1] == 2.0 * SnakeAI.VOID.rest[0],
			"an elite snake_void (6 health): orbs 2.25x as fast, resting twice as long between casts")
	arena.rank = Enemy.Rank.ULTRA
	v = await _solo("snake_void", 50, 4)
	o = VoidOrb.new()
	o.bounces = true
	o.life = SnakeAI.VOID.orb_life[2]
	arena.add_child(o)
	o.global_position = Vector2(54 * TILE, FLOOR_Y - 60)
	o.velocity = Vector2(110.0, 0.0)
	await _frames(40)
	_check(v.max_health == 8 and SnakeAI.VOID.bounces[2] and is_instance_valid(o) and not o.is_popped() and o.velocity.x < 0.0 and o.life == 4.0,
			"an ultra (8 health): orbs bounce off terrain and last 4 s")
	o.queue_free()
	v = await _solo("snake_void", 52, 47)
	var ultra_orbs: Array = []
	var first := -1
	var last := -1
	for i in 200:
		_put_cat(47)
		player._invulnerable_timer = 5.0
		await _frames(1)
		for n in arena.get_children():
			if n is VoidOrb and n not in ultra_orbs:
				ultra_orbs.append(n)
				first = i if first < 0 else first
				last = i
		if v.ai.state == SnakeAI.State.REST:
			break
	_check(ultra_orbs.size() == 6 and absf((last - first) / 60.0 - 1.0) < 0.05,
			"and fires 6 orbs over the same 1 s (%d over %.2f s)" % [ultra_orbs.size(), (last - first) / 60.0])
	arena.rank = Enemy.Rank.NORMAL
	for n in arena.get_children():
		if n is VoidOrb:
			n.queue_free()
	GameState.refill()


## A hand at map column `x` (hiding again from there), the cat at `cat_x`.
func _hand(id: String, x: int, cat_x: int) -> BestiaryEnemy:
	var h := await _solo(id, x, cat_x)
	h.ai._anchored = false
	h.ai._cd = 0.0
	await _frames(2)
	return h


func _hand_checks() -> void:
	_check(arena.current_type() == "hand" and arena.enemies.size() == 2, "then the hands")
	player.cure_poison()
	# hand_flesh hides up in the platform over column 16, fingertips showing.
	var h := await _hand("hand_flesh", 16, 4)
	await _frames(10)
	var tips: float = h.global_position.y - h.ai._surface
	_check(h.max_health == 3 and h.ai.state == HandAI.State.HIDDEN and h.ai.clip_mode == 2 and h.hurtbox.invulnerable
			and h.ai._surface < FLOOR_Y - 64.0 and tips > 0.0 and tips <= HandAI.TIPS + 0.5,
			"hand_flesh (3 health) hides in the platform above, only its fingertips out, and can't be hit")
	# The cat within a few tiles below: it drops and scuttles after it.
	var x0 := h.global_position.x
	var dropped := false
	var chased := false
	for i in 90:
		_put_cat(19)
		player._invulnerable_timer = 5.0
		await _frames(1)
		dropped = dropped or h.ai.state == HandAI.State.DROP
		chased = chased or (h.ai.state == HandAI.State.CHASE and h.is_on_floor() and h.global_position.x > x0 + 4.0)
		if h.ai.state == HandAI.State.RIDE:
			break
	_check(dropped and chased, "with the cat a few tiles off below, it drops and scuttles after it")
	# Catching it: on the cat's back, a quarter slower, half a heart every 2 s.
	_check(h.ai.state == HandAI.State.RIDE and player.rider_count() == 1, "catching the cat, it climbs on its back")
	player._invulnerable_timer = 0.0
	var hearts := GameState.hearts
	var stung_at := -1
	for i in 140:
		await _frames(1)
		if stung_at < 0 and GameState.hearts < hearts:
			stung_at = i
	_check(stung_at > 100 and stung_at < 130 and absf(hearts - GameState.hearts - 0.5) < 0.01,
			"and stings half a heart every 2 s (after %.2f s)" % (stung_at / 60.0))
	Input.action_press(&"move_right")
	await _frames(20)
	var vx := player.velocity.x
	Input.action_release(&"move_right")
	_check(absf(vx - player.run_speed * Player.RIDER_SLOW) < 2.0, "it slows the cat by a quarter (%.0f px/s)" % vx)
	# A jump throws it off: stunned 1 s, taking double damage.
	Input.action_press(&"jump")
	await _frames(2)
	Input.action_release(&"jump")
	_check(h.ai.state == HandAI.State.THROWN and player.rider_count() == 0 and not h.hurtbox.invulnerable, "a jump throws it off, stunned")
	var hp := h.health
	h._on_hit_received(player.scratch_hitbox)
	await _frames(1)
	_check(hp - h.health == player.scratch_hitbox.damage * 2, "and it takes double damage while stunned")
	await _frames(70)
	_check(h.ai.state != HandAI.State.THROWN, "for 1 s")
	# Losing the cat, it goes back up into hiding.
	h.ai._unseen = 99.0
	h.ai.state = HandAI.State.RETURN
	for i in 600:
		_put_cat(70)
		await _frames(1)
		if h.ai.state == HandAI.State.HIDDEN:
			break
	_check(h.ai.state == HandAI.State.HIDDEN and absf(h.global_position.x - x0) < 3.0, "losing the cat, it climbs back into hiding")
	# A one-way platform between it and the cat blocks its view: hiding in the
	# upper platform over column 13, it doesn't see the cat under the lower one.
	h = await _hand("hand_flesh", 13, 70)
	h.ai._anchored = true
	h.ai._anchor_x = 13 * TILE + 8
	h.ai._surface = 304.0 + HandAI.ONE_WAY_THICK
	h.ai._hide()
	var blocked := true
	for i in 30:
		_put_cat(13)
		player._invulnerable_timer = 5.0
		await _frames(1)
		blocked = blocked and h.ai.state == HandAI.State.HIDDEN
	_check(blocked and not h.ai._sees(player), "a one-way platform between it and the cat blocks its view")
	h.queue_free()
	# An up-scratch also throws it off.
	h = await _hand("hand_flesh", 16, 4)
	await _frames(5)
	h.ai._drop()
	await _frames(30)
	player.global_position = h.global_position
	await _frames(3)
	_check(h.ai.state == HandAI.State.RIDE, "(riding again)")
	Input.action_press(&"move_up")
	Input.action_press(&"attack")
	await _frames(2)
	Input.action_release(&"attack")
	Input.action_release(&"move_up")
	_check(h.ai.state == HandAI.State.THROWN, "an up-scratch throws it off too")
	await _frames(20)
	# Ranks.
	arena.rank = Enemy.Rank.ELITE
	h = await _hand("hand_flesh", 16, 4)
	_check(h.max_health == 6 and absf(h.ai.speed_scale - 1.5) < 0.01, "an elite hand_flesh (6 health) is 50% faster")
	arena.rank = Enemy.Rank.ULTRA
	h = await _hand("hand_flesh", 16, 4)
	await _frames(5)
	h.ai._drop()
	await _frames(30)
	player.global_position = h.global_position
	await _frames(3)
	player._invulnerable_timer = 5.0
	Input.action_press(&"jump")
	await _frames(2)
	Input.action_release(&"jump")
	var still_on: bool = h.ai.state == HandAI.State.RIDE
	await _frames(40)
	Input.action_press(&"jump")
	await _frames(2)
	Input.action_release(&"jump")
	_check(h.max_health == 6 and absf(h.ai.speed_scale - 2.0) < 0.01 and still_on and h.ai.state == HandAI.State.THROWN,
			"an ultra hand_flesh (6 health) is twice as fast and takes two jumps to throw off")
	await _frames(40)
	# Several ride at once, slowing the cat more each.
	arena.rank = Enemy.Rank.NORMAL
	arena.respawn()
	await _frames(2)
	var riders: Array[BestiaryEnemy] = []
	for e in arena.enemies:
		if e.creature_id != "hand_flesh":
			e.queue_free()
	arena.spawn_set()
	await _frames(2)
	for e in arena.enemies:
		if is_instance_valid(e) and e.creature_id == "hand_flesh":
			riders.append(e)
		elif is_instance_valid(e):
			e.queue_free()
	_put_cat(30)
	await _frames(2)
	for r in riders:
		r.ai._ride(player)
	_check(riders.size() == 2 and player.rider_count() == 2, "several can ride the cat at once")
	for r in riders:
		r.ai._let_go()
		r.queue_free()
	await _frames(2)
	# hand_grave lies buried, fingertips poking up, and can't be hit.
	player.cure_poison()
	GameState.refill()
	var g := await _hand("hand_grave", 33, 4)
	await _frames(5)
	_check(g.max_health == 2 and g.ai.state == HandAI.State.BURIED and g.ai.clip_mode == 1 and g.hurtbox.invulnerable
			and absf(g.ai._surface - FLOOR_Y) < 1.0 and absf(g.global_position.y - (FLOOR_Y + g.art_size.y - HandAI.TIPS)) < 0.5,
			"hand_grave (2 health) lies buried in the floor, fingertips up, and can't be hit")
	# Walking over it: it bursts up and grabs the cat's leg; pinned 1.5 s, half a heart every 0.5 s.
	player._invulnerable_timer = 0.0
	hearts = GameState.hearts
	player.global_position = Vector2(g.global_position.x - 40.0, FLOOR_Y)
	Input.action_press(&"move_right")
	var grabbed := false
	for i in 60:
		await _frames(1)
		if g.ai.state == HandAI.State.GRIP:
			grabbed = true
			break
	Input.action_release(&"move_right")
	_check(grabbed and player.is_pinned() and not g.hurtbox.invulnerable, "the cat walking over it, it bursts up and grabs its leg")
	var px := player.global_position.x
	Input.action_press(&"move_right")
	var held := 0
	var px_end := px
	for i in 120:
		await _frames(1)
		if g.ai.state == HandAI.State.GRIP:
			held += 1
			px_end = player.global_position.x
	Input.action_release(&"move_right")
	_check(absf(held / 60.0 - 1.5) < 0.06 and absf(px_end - px) < 1.0,
			"pinning it for 1.5 s (%.2f s)" % (held / 60.0))
	_check(absf(hearts - GameState.hearts - 1.5) < 0.01, "half a heart every 0.5 s (%.1f)" % (hearts - GameState.hearts))
	await _frames(20)
	_check(g.ai.state in [HandAI.State.SINK, HandAI.State.BURIED] and g.hurtbox.invulnerable and not player.is_pinned(), "then it sinks back down")
	_put_cat(4)
	await _frames(20)
	var gone: bool = g.ai.state == HandAI.State.BURIED and g.global_position.y - g.art_size.y > g.ai._surface
	await _frames(int(HandAI.GRAVE.rest * 60.0))
	_check(gone and absf(g.global_position.y - g.ai._buried_y(false)) < 0.5,
			"hiding completely while it waits to grab again, then its fingertips poke back up")
	# It rises at a cat over it: up to 1 tile beside it either way... wider and taller.
	player._invulnerable_timer = 5.0
	player.global_position = Vector2(g.global_position.x + 28.0, g.ai._surface - 180.0)
	player.velocity = Vector2.ZERO
	await _frames(1)
	var rose_high: bool = g.ai.state == HandAI.State.RISEN
	var stayed := true
	for i in 50:
		player.global_position = Vector2(g.global_position.x + 28.0, g.ai._surface - 150.0)
		player.velocity = Vector2.ZERO
		await _frames(1)
		stayed = stayed and g.ai.state == HandAI.State.RISEN
	_put_cat(4)
	await _frames(int(HandAI.GRAVE.risen_wait * 60.0) + 5)
	var sank: bool = g.ai.state in [HandAI.State.SINK, HandAI.State.BURIED]
	await _frames(int((HandAI.GRAVE.sink + HandAI.GRAVE.rest) * 60.0) + 15)
	player.global_position = Vector2(g.global_position.x + 34.0, g.ai._surface - 100.0)
	await _frames(1)
	var wide: bool = g.ai.state == HandAI.State.BURIED
	player.global_position = Vector2(g.global_position.x, g.ai._surface - 200.0)
	await _frames(1)
	var tall: bool = g.ai.state == HandAI.State.BURIED
	_check(rose_high and stayed and sank and wide and tall,
			"it rises at a cat up to 1.9 tiles across and 12 tiles above it, staying up while it's there")
	_put_cat(4)
	await _frames(2)
	# A jump breaks free at once.
	GameState.refill()
	g = await _hand("hand_grave", 33, 33)
	await _frames(3)
	_check(g.ai.state == HandAI.State.GRIP, "(grabbed again)")
	Input.action_press(&"jump")
	await _frames(2)
	Input.action_release(&"jump")
	_check(g.ai.state == HandAI.State.SINK and not player.is_pinned() and player.velocity.y < -100.0, "a jump breaks free at once")
	await _frames(40)
	# Up, it can be hit.
	g = await _hand("hand_grave", 33, 33)
	await _frames(3)
	hp = g.health
	g._on_hit_received(player.scratch_hitbox)
	await _frames(1)
	_check(g.health < hp, "it can be hit while it's up")
	# Ranks.
	arena.rank = Enemy.Rank.ELITE
	g = await _hand("hand_grave", 33, 4)
	_check(g.max_health == 4, "an elite hand_grave has 4 health")
	arena.rank = Enemy.Rank.ULTRA
	g = await _hand("hand_grave", 33, 4)
	await _frames(3)
	# A cat coming down on it: up it comes, and a downward scratch pogos off it.
	player.global_position = g.global_position + Vector2(0.0, -40.0)
	player.velocity = Vector2(0.0, 60.0)
	player._invulnerable_timer = 5.0
	Input.action_press(&"move_down")
	Input.action_press(&"attack")
	var pogo := false
	var rose := false
	for i in 30:
		await _frames(1)
		rose = rose or g.ai.state == HandAI.State.RISEN
		if player.velocity.y < -player.pogo_velocity * 0.8:
			pogo = true
			break
	Input.action_release(&"attack")
	Input.action_release(&"move_down")
	_check(rose and pogo and g.health == g.max_health and not g.dead, "an ultra rises at a cat coming down on it, and can be pogoed but not hurt")
	await _frames(1)
	_check(g.ai.state == HandAI.State.UNDER and g.hurtbox.invulnerable and g.global_position.y - g.art_size.y > g.ai._surface,
			"the hit sends it under, stunned, out of sight")
	await _frames(int(HandAI.GRAVE.stun_under * 60.0) - 20)
	_put_cat(33)
	await _frames(5)
	var still_under: bool = g.ai.state == HandAI.State.UNDER
	await _frames(30)
	_check(still_under and g.ai.state == HandAI.State.GRIP, "for 4 s, then it can grab again")
	_put_cat(4)
	await _frames(5)
	GameState.refill()


func _crow(id: String, x: int, cat_x: int) -> BestiaryEnemy:
	var c := await _solo(id, x, cat_x)
	await _frames(30)
	return c


func _crow_checks() -> void:
	_check(arena.current_type() == "crow" and arena.enemies.size() == 2, "then the crows")
	# crow_black perches on the ground, hopping and pecking.
	var c := await _crow("crow_black", 30, 4)
	var x0 := c.global_position.x
	var moved := 0.0
	var perched := true
	var pecks := 0
	for i in 900:
		_put_cat(4)
		await _frames(1)
		moved = maxf(moved, absf(c.global_position.x - x0))
		perched = perched and c.ai.state == CrowAI.State.PERCH and c.global_position.y > FLOOR_Y - 20.0
		pecks = c.ai.pecks
		if moved > 3.0 and pecks > 0:
			break
	_check(c.max_health == 1 and perched and moved > 3.0 and pecks > 0 and not c.contact_hitbox.active,
			"crow_black (1 health) perches on the ground, hopping about")
	# Two more about, 13 tiles off.
	c.global_position.x = 32 * TILE + 8
	var flock: Array[BestiaryEnemy] = [c]
	for x in [35, 45]:
		arena.spawn_set()
		await _frames(1)
		var more: BestiaryEnemy = arena.enemies[-2] if arena.enemies[-2].creature_id == "crow_black" else arena.enemies[-1]
		for e in arena.enemies.slice(-2):
			if e != more:
				e.queue_free()
		more.global_position = Vector2(x * TILE + 8, FLOOR_Y)
		flock.append(more)
	await _frames(30)
	_check(flock.all(func(e: BestiaryEnemy) -> bool: return e.ai.state == CrowAI.State.PERCH), "(with a few more perched about)")
	# The cat comes near: it caws, and they all take off to circle over it.
	_put_cat(50)
	var swoops := []
	var pecked := false
	var circled := false
	for i in 300:
		_put_cat(50)
		player._invulnerable_timer = 0.0
		await _frames(1)
		pecked = pecked or flock.any(func(e: BestiaryEnemy) -> bool: return e.ai._hit_this_swoop)
		for e in flock:
			if e.ai.state == CrowAI.State.SWOOP and e.ai._timer > CrowAI.BLACK.swoop_time - 0.01:
				swoops.append(i)
		circled = circled or flock.all(func(e: BestiaryEnemy) -> bool:
				return e.ai.state in [CrowAI.State.MURDER, CrowAI.State.SWOOP, CrowAI.State.BACK])
	_check(circled, "the cat coming near, it caws and every crow within 30 tiles flies up into the murder")
	var gaps := []
	for i in range(1, swoops.size()):
		gaps.append(swoops[i] - swoops[i - 1])
	_check(swoops.size() >= 3 and gaps.all(func(g: int) -> bool: return g >= 29),
			"they swoop one at a time, at least 0.5 s apart (%s frames)" % str(gaps))
	_check(pecked, "pecking the cat")
	# Hit while swooping: it breaks off.
	var swooper: BestiaryEnemy = null
	for i in 180:
		_put_cat(50)
		player._invulnerable_timer = 5.0
		await _frames(1)
		for e in flock:
			if e.ai.state == CrowAI.State.SWOOP and e.ai._timer < CrowAI.BLACK.swoop_time - 0.05 \
					and e.global_position.distance_to(player.global_position) > 24.0:
				swooper = e
		if swooper:
			break
	if swooper:
		swooper.max_health = 9
		swooper.health = 9
		swooper._on_hit_received(player.scratch_hitbox)
		await _frames(1)
	_check(swooper != null and swooper.ai.state in [CrowAI.State.BACK, CrowAI.State.MURDER] and not swooper.contact_hitbox.active, "hit while swooping, it breaks off and goes back up")
	# The cat 30+ tiles off: they settle on the ground.
	_put_cat(4)
	await _frames(1)
	_check(flock.all(func(e: BestiaryEnemy) -> bool: return e.ai.state == CrowAI.State.SETTLE), "(the cat's 30+ tiles off)")
	for i in 300:
		_put_cat(4)
		await _frames(1)
		if flock.all(func(e: BestiaryEnemy) -> bool: return e.ai.state == CrowAI.State.PERCH):
			break
	var settled := flock.filter(func(e: BestiaryEnemy) -> bool: return e.ai.state == CrowAI.State.PERCH)
	_check(settled.size() >= 1, "with the cat 30+ tiles off the murder settles, landing (%d of %d)" % [settled.size(), flock.size()])
	for e in flock:
		if is_instance_valid(e):
			e.queue_free()
	# The cat dying: they all settle.
	c = await _crow("crow_black", 30, 4)
	c.ai._caw()
	await _frames(30)
	c.ai.forget_cat()
	await _frames(1)
	_check(c.ai.state == CrowAI.State.SETTLE, "the murder settles when the cat dies")
	# Ranks.
	arena.rank = Enemy.Rank.ELITE
	c = await _crow("crow_black", 30, 4)
	var elite_hp := c.max_health
	arena.rank = Enemy.Rank.ULTRA
	c = await _crow("crow_black", 30, 4)
	_check(elite_hp == 2 and c.max_health == 4, "elite crow_black 2 health, ultra 4")
	arena.rank = Enemy.Rank.NORMAL
	# crow_plague flies straight, turning at walls, and does no harm to touch.
	var p := await _solo("crow_plague", 33, 4)
	p.global_position.y = FLOOR_Y - 40.0
	var y0 := p.global_position.y
	var dirs := {}
	var xs := Vector2(INF, -INF)
	for i in 600:
		_put_cat(70)
		await _frames(1)
		dirs[int(signf(p.velocity.x))] = true
		xs = Vector2(minf(xs.x, p.global_position.x), maxf(xs.y, p.global_position.x))
	var straight: bool = absf(p.global_position.y - y0) < 0.5 and absf(absf(p.velocity.x) - 40.0) < 0.5
	var turned: bool = dirs.has(1) and dirs.has(-1) and xs.x > 29 * TILE and xs.y < 57 * TILE
	_check(p.max_health == 4 and straight and turned, "crow_plague (4 health) flies back and forth in a line at 40 px/s, turning at walls")
	_check(not p.contact_hitbox.active, "it doesn't hurt to touch")
	# Its trail: plague clouds that last 2 s.
	var clouds := arena.get_children().filter(func(n: Node) -> bool: return n is PlagueCloud)
	_check(clouds.size() >= 6 and clouds.size() <= 12, "it leaves a trail of plague cloud that's gone in 2 s (%d puffs)" % clouds.size())
	# In it, the cat's stamina's locked out: no double jump, and a red hatch on the bar.
	var cloud: PlagueCloud = clouds[-1]
	player.global_position = cloud.global_position + Vector2(0.0, 10.0)
	player.velocity = Vector2.ZERO
	await _frames(3)
	_check(GameState.is_stamina_locked() and not GameState.try_spend_stamina(1.0), "touching it locks the cat's stamina out")
	await _frames(1)
	var tint: Color = player.get_node("Visual/Sprite").self_modulate
	_check(tint.is_equal_approx(preload("res://scripts/player/cat_visual.gd").PLAGUE_TINT) if not player.is_poisoned() else tint != Color.WHITE,
			"tinting the cat plague olive")
	_put_cat(70)
	await _frames(90)
	var locked_at_1_5: bool = GameState.is_stamina_locked()
	await _frames(40)
	_check(locked_at_1_5 and not GameState.is_stamina_locked(), "for 2 s")
	GameState.lock_stamina(2.0)
	player.global_position = Vector2(70 * TILE + 8, FLOOR_Y - 60.0)
	player.velocity = Vector2.ZERO
	GameState.unlock_ability(GameState.DOUBLE_JUMP)
	await _frames(2)
	player._air_jumps_used = 0
	player._coyote_timer = 0.0
	var vy := player.velocity.y
	Input.action_press(&"jump")
	await _frames(2)
	Input.action_release(&"jump")
	_check(player.velocity.y >= vy and player.tug_kind() == &"jump" and player.trap_tug() > 0.0,
			"a double jump while locked out doesn't happen: the cat flashes red and starts it")
	await _frames(130)
	# Level with the block's top it catches on the corner: it still turns
	# there, every time, facing the way it flies.
	var q := await _solo("crow_plague", 33, 4)
	q.global_position.y = 27 * TILE
	q.ai.speed_scale = 4.0
	var turns := 0
	var facing_ok := true
	var last_dir: float = q.ai._dir
	for i in 600:
		_put_cat(70)
		await _frames(1)
		if q.ai._dir != last_dir:
			turns += 1
			last_dir = q.ai._dir
		facing_ok = facing_ok and q.facing == int(signf(q.velocity.x)) and q.sprite.flip_h == (q.facing > 0)
	_check(turns >= 3 and facing_ok, "it turns at a corner it catches on too, and always faces the way it flies (%d turns)" % turns)
	q.queue_free()
	# Ranks.
	arena.rank = Enemy.Rank.ELITE
	p = await _solo("crow_plague", 33, 4)
	await _frames(10)
	var elite_speed := absf(p.velocity.x)
	arena.rank = Enemy.Rank.ULTRA
	p = await _solo("crow_plague", 33, 4)
	await _frames(10)
	_check(absf(elite_speed - 80.0) < 0.5 and absf(absf(p.velocity.x) - 120.0) < 0.5 and p.max_health == 4,
			"an elite crow_plague flies twice as fast, an ultra three times (%.0f, %.0f px/s)" % [elite_speed, absf(p.velocity.x)])
	arena.rank = Enemy.Rank.NORMAL
	GameState.refill()


## A skull at map column `x`, `up` px over the floor (bobbing there), the
## cat at `cat_x`.
func _skull(id: String, x: int, up: float, cat_x: int) -> BestiaryEnemy:
	var k := await _solo(id, x, cat_x)
	k.global_position = Vector2(x * TILE + 8, FLOOR_Y - up)
	k.ai._home = k.global_position
	k.ai.state = SkullAI.State.BOB
	k.velocity = Vector2.ZERO
	await _frames(1)
	return k


## Hits `k` with the cat's scratch, the cat facing `facing` and scratching
## `dir`.
func _scratch_at(k: BestiaryEnemy, facing: int, dir: Player.ScratchDir) -> void:
	player.facing = facing
	player.scratch_dir = dir
	k._on_hit_received(player.scratch_hitbox)
	await _frames(1)


func _skull_checks() -> void:
	_check(arena.current_type() == "skull" and arena.enemies.size() == 2, "then the skulls")
	# skull_ember bobs in place with no cat about.
	var k := await _skull("skull_ember", 12, 20.0, 70)
	var y0 := k.global_position.y
	var span := Vector2(INF, -INF)
	for i in 90:
		_put_cat(70)
		await _frames(1)
		span = Vector2(minf(span.x, k.global_position.y), maxf(span.y, k.global_position.y))
	_check(k.max_health == 4 and k.ai.state == SkullAI.State.BOB and span.y - span.x > 3.0 and span.y - span.x < 10.0
			and absf(k.global_position.x - (12 * TILE + 8)) < 1.0 and k.contact_hitbox.active,
			"skull_ember (4 health, hurts to touch) bobs in place")
	# Seeing the cat (within 8 tiles): a 0.5 s wind-up, then it launches at it.
	var wound := 0
	var charged := false
	_put_cat(6)
	for i in 60:
		_put_cat(6)
		player._invulnerable_timer = 5.0
		await _frames(1)
		if k.ai.state == SkullAI.State.WIND_UP:
			wound += 1
			charged = charged or k.ai.charge() > 0.5
		elif k.ai.state == SkullAI.State.FLY:
			break
	_check(absf(wound / 60.0 - 0.5) < 0.05 and charged and k.ai.state == SkullAI.State.FLY
			and absf(k.velocity.length() - 160.0) < 1.0 and k.velocity.x < -150.0,
			"seeing the cat, it winds up for 0.5 s (%.2f s) and launches straight at it at 160 px/s" % (wound / 60.0))
	# It flies on past the cat into the floor and ricochets off it.
	var bounced := false
	var trail := false
	var before := k.velocity
	for i in 90:
		player.global_position = Vector2(70 * TILE + 8, FLOOR_Y)
		await _frames(1)
		trail = trail or k.get_parent().get_children().any(func(n: Node) -> bool: return n is FireTrail)
		if k.ai._bounces == 1:
			bounced = k.velocity.y < -20.0 and absf(k.velocity.x - before.x) < 1.0 and absf(k.velocity.length() - 160.0) < 1.0
			break
	_check(bounced and trail, "trailing fire, it ricochets off what it hits (the floor), at full speed")
	# After its ricochets, the next wall: dazed for 1.5 s, then bobbing again.
	k.ai._bounces = SkullAI.EMBER.ricochets
	k.ai._timer = 10.0
	var dazed_for := 0
	var dim := false
	for i in 400:
		player.global_position = Vector2(70 * TILE + 8, FLOOR_Y)
		await _frames(1)
		if k.ai.state == SkullAI.State.DAZED:
			dazed_for += 1
			dim = dim or k.sprite.self_modulate.r < 0.8
		elif dazed_for > 0:
			break
	_check(dazed_for > 0 and absf(dazed_for / 60.0 - 1.5) < 0.05 and dim and k.ai.state == SkullAI.State.BOB,
			"after its ricochets it floats dazed (dimmed) for 1.5 s (%.2f s), then bobs again" % (dazed_for / 60.0))
	# It bounces off one-way platforms, from below and from above (the one
	# over column 16, its top at 304).
	k = await _skull("skull_ember", 16, 80.0, 70)
	k.ai._launch(Vector2.UP)
	var highest := INF
	var off_below := false
	for i in 40:
		_put_cat(70)
		await _frames(1)
		highest = minf(highest, k.global_position.y - k.art_size.y * 0.7)
		if k.ai._bounces == 1:
			off_below = k.velocity.y > 150.0
	_check(off_below and highest >= 304.0, "it bounces off the underside of a one-way platform (its top got to %.0f)" % highest)
	k = await _skull("skull_ember", 16, 200.0, 70)
	k.ai._launch(Vector2.DOWN)
	var lowest := -INF
	var off_above := false
	for i in 40:
		_put_cat(70)
		await _frames(1)
		lowest = maxf(lowest, k.global_position.y)
		if k.ai._bounces == 1:
			off_above = k.velocity.y < -150.0
	_check(off_above and lowest <= 305.0, "and off its top (its feet got to %.0f)" % lowest)
	# A flight lasts at most 1.5 s: then it's dazed, however few its ricochets.
	k = await _skull("skull_ember", 40, 120.0, 70)
	k.ai._launch(Vector2.RIGHT)
	var flew := 0
	for i in 150:
		_put_cat(70)
		player._invulnerable_timer = 5.0
		await _frames(1)
		k.ai._bounces = 0
		if k.ai.state == SkullAI.State.FLY:
			flew += 1
		else:
			break
	_check(absf(flew / 60.0 - 1.5) < 0.05 and k.ai.state == SkullAI.State.DAZED, "a flight lasts at most 1.5 s (%.2f s)" % (flew / 60.0))
	# Each ricochet starts a fresh 1.5 s leg: launched at the left wall from
	# close by, it ricochets quickly, then flies on 1.5 s more.
	k = await _skull("skull_ember", 4, 120.0, 70)
	k.ai._launch(Vector2.LEFT)
	var total := 0
	var after_bounce := -1
	for i in 200:
		_put_cat(70)
		await _frames(1)
		if k.ai.state != SkullAI.State.FLY:
			break
		total += 1
		if k.ai._bounces >= 1:
			after_bounce += 1
	_check(k.ai._bounces == 1 and total > 100 and absf(after_bounce / 60.0 - 1.5) < 0.05,
			"each ricochet starts a fresh 1.5 s leg (%.2f s in all, %.2f s after the ricochet)" % [total / 60.0, after_bounce / 60.0])
	_check(not k.get_parent().get_children().any(func(n: Node) -> bool: return n is EmberSpark), "(a normal one drops no sparks)")
	# Flying into the cat costs a heart.
	k = await _skull("skull_ember", 10, 16.0, 6)
	player._invulnerable_timer = 0.0
	var hearts := GameState.hearts
	var hit := false
	for i in 120:
		player.global_position = Vector2(6 * TILE + 8, FLOOR_Y)
		player.velocity = Vector2.ZERO
		await _frames(1)
		if GameState.hearts < hearts:
			hit = absf(hearts - GameState.hearts - 1.0) < 0.01
			break
	_check(hit, "flying into the cat costs it a heart")
	# Scratched mid-flight it's batted away along the scratch, harmless to the
	# cat, 2 damage to each enemy it hits, until a wall: then it's dazed.
	k = await _skull("skull_ember", 12, 20.0, 9)
	var other: BestiaryEnemy = null
	arena.spawn_set()
	await _frames(1)
	for e in arena.enemies:
		if is_instance_valid(e) and e != k:
			if other == null and e.creature_id == "skull_void":
				other = e
			else:
				e.queue_free()
	other.global_position = Vector2(20 * TILE + 8, FLOOR_Y - 20.0)
	other.ai._home = other.global_position
	other.max_health = 9
	other.health = 9
	_put_cat(9)
	for i in 60:
		_put_cat(9)
		player._invulnerable_timer = 5.0
		await _frames(1)
		if k.ai.state == SkullAI.State.FLY:
			break
	k.global_position.x = 12 * TILE + 8
	await _scratch_at(k, 1, Player.ScratchDir.SIDE)
	_check(k.ai.state == SkullAI.State.BATTED and k.velocity.x > 270.0 and absf(k.velocity.y) < 1.0
			and not k.contact_hitbox.active and k.health == 3, "a side scratch mid-flight bats it away, the way the cat faces")
	for i in 60:
		player._invulnerable_timer = 5.0
		await _frames(1)
		if k.ai.state != SkullAI.State.BATTED:
			break
	_check(other.health == 7, "hurting the enemies it hits (2 damage)")
	_check(k.ai.state == SkullAI.State.DAZED and k.global_position.x < 24 * TILE, "until it hits a wall, then it's dazed")
	other.queue_free()
	# An up-scratch bats it upward.
	k = await _skull("skull_ember", 10, 20.0, 7)
	for i in 60:
		_put_cat(7)
		player._invulnerable_timer = 5.0
		await _frames(1)
		if k.ai.state == SkullAI.State.FLY:
			break
	await _scratch_at(k, -1, Player.ScratchDir.UP)
	_check(k.ai.state == SkullAI.State.BATTED and k.velocity.y < -270.0, "an up-scratch bats it upward")
	# Not mid-flight, a scratch just hurts it.
	k = await _skull("skull_ember", 12, 20.0, 70)
	await _scratch_at(k, 1, Player.ScratchDir.SIDE)
	_check(k.ai.state == SkullAI.State.BOB and k.health == 3, "a hit while it bobs just hurts it")
	# Elite: sees further, flies faster.
	arena.rank = Enemy.Rank.ELITE
	k = await _skull("skull_ember", 18, 20.0, 7)
	var engaged := false
	for i in 30:
		_put_cat(7)
		player._invulnerable_timer = 5.0
		await _frames(1)
		engaged = engaged or k.ai.state != SkullAI.State.BOB
	for i in 40:
		_put_cat(7)
		player._invulnerable_timer = 5.0
		await _frames(1)
	_check(k.max_health == 6 and engaged and absf(k.velocity.length() - 240.0) < 1.0,
			"an elite (6 health) sees the cat 11 tiles off and flies 50%% faster (%.0f px/s)" % k.velocity.length())
	arena.rank = Enemy.Rank.NORMAL
	k = await _skull("skull_ember", 18, 20.0, 7)
	engaged = false
	for i in 30:
		_put_cat(7)
		await _frames(1)
		engaged = engaged or k.ai.state != SkullAI.State.BOB
	_check(not engaged, "(a normal one doesn't, from there)")
	# The elite drops fire sparks as it flies: 1.5 s, half a heart.
	arena.rank = Enemy.Rank.ELITE
	k = await _skull("skull_ember", 40, 120.0, 70)
	k.ai._launch(Vector2.RIGHT)
	for i in 30:
		_put_cat(70)
		await _frames(1)
	var sparks := k.get_parent().get_children().filter(func(n: Node) -> bool: return n is EmberSpark)
	var spark: EmberSpark = sparks[0] if not sparks.is_empty() else null
	_check(sparks.size() >= 3 and spark.life == 1.5 and spark.heart_damage == 0.5, "an elite drops fire sparks as it flies (%d in 0.5 s)" % sparks.size())
	var landed_at := -1
	for i in 150:
		await _frames(1)
		if landed_at < 0 and is_instance_valid(spark) and spark._landed:
			landed_at = i
		if landed_at >= 0 and (not is_instance_valid(spark) or not spark.active):
			_check(absf((i - landed_at) / 60.0 - 1.5) < 0.05, "falling to the floor and burning there 1.5 s (%.2f s)" % ((i - landed_at) / 60.0))
			break
	_check(landed_at >= 0 and (not is_instance_valid(spark) or not spark.active), "(then going out)")
	arena.rank = Enemy.Rank.NORMAL
	# Ultra: retargets at every ricochet, never stops.
	arena.rank = Enemy.Rank.ULTRA
	k = await _skull("skull_ember", 10, 20.0, 6)
	for i in 60:
		_put_cat(6)
		player._invulnerable_timer = 5.0
		await _frames(1)
		if k.ai.state == SkullAI.State.FLY:
			break
	player.global_position = Vector2(14 * TILE + 8, FLOOR_Y)
	var retargeted := false
	for i in 90:
		player.global_position = Vector2(14 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		await _frames(1)
		if k.ai._bounces >= 1:
			var to: Vector2 = (player.global_position + Vector2(0, -12)) - k.ai._middle()
			retargeted = k.velocity.normalized().dot(to.normalized()) > 0.95
			break
	k.ai._bounces = 20
	var stayed := true
	for i in 240:
		player.global_position = Vector2(14 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		await _frames(1)
		stayed = stayed and k.ai.state == SkullAI.State.FLY
	_check(k.max_health == 6 and absf(k.velocity.length() - 240.0) < 1.0 and retargeted and stayed,
			"an ultra flies 50% faster, turns at the cat at every ricochet and never stops")
	# It can't be hurt; batted, it flies until a wall, then bursts into a fireball and dies.
	k = await _skull("skull_ember", 5, 20.0, 70)
	await _scratch_at(k, -1, Player.ScratchDir.SIDE)
	_check(k.health == k.max_health and k.ai.state == SkullAI.State.BATTED and k.velocity.x < -270.0,
			"nothing hurts it, but a hit bats it away (even bobbing)")
	player.global_position = Vector2(3 * TILE + 8, FLOOR_Y)
	player.velocity = Vector2.ZERO
	player._invulnerable_timer = 0.0
	hearts = GameState.hearts
	var fireball := false
	for i in 40:
		player.global_position = Vector2(3 * TILE + 8, FLOOR_Y)
		player.velocity = Vector2.ZERO
		await _frames(1)
		fireball = fireball or k.get_parent().get_children().any(func(n: Node) -> bool: return n is AreaBlast)
		if not is_instance_valid(k) or k.dead:
			break
	await _frames(15)
	_check(fireball and (not is_instance_valid(k) or k.dead), "batted into a wall, it bursts into a fireball and dies")
	_check(absf(hearts - GameState.hearts - SkullAI.EMBER.fireball_hearts) < 0.01, "the fireball burns the cat (2 hearts)")
	# Batted into an enemy, it bursts there, hurting it.
	k = await _skull("skull_ember", 12, 20.0, 70)
	arena.spawn_set()
	await _frames(1)
	other = null
	for e in arena.enemies:
		if is_instance_valid(e) and e != k:
			if other == null and e.creature_id == "skull_void":
				other = e
			else:
				e.queue_free()
	other.global_position = Vector2(17 * TILE + 8, FLOOR_Y - 20.0)
	other.ai._home = other.global_position
	other.max_health = 20
	other.health = 20
	await _frames(1)
	await _scratch_at(k, 1, Player.ScratchDir.SIDE)
	for i in 40:
		await _frames(1)
		if not is_instance_valid(k) or k.dead:
			break
	await _frames(15)
	_check((not is_instance_valid(k) or k.dead) and other.health == 20 - SkullAI.EMBER.bat_damage - SkullAI.EMBER.fireball_damage,
			"batted into an enemy it bursts there, hurting it (%d damage)" % (20 - other.health))
	other.queue_free()
	arena.rank = Enemy.Rank.NORMAL
	GameState.refill()
	# skull_void drifts in place until the cat's within 20 tiles.
	var v := await _skull("skull_void", 30, 40.0, 55)
	var x0 := v.global_position.x
	for i in 60:
		_put_cat(55)
		await _frames(1)
	_check(v.max_health == 2 and v.ai.state == SkullAI.State.BOB and absf(v.global_position.x - x0) < 8.0 and not v.contact_hitbox.active,
			"skull_void (2 health, harmless to touch) drifts in place with the cat 25 tiles off")
	# Within 20 tiles: it drifts slowly after the cat, through terrain.
	for i in 60:
		_put_cat(49)
		await _frames(1)
	_check(v.ai.state == SkullAI.State.FOLLOW and absf(v.velocity.length() - 20.0) < 1.0 and v.velocity.x > 0.0 and v.collision_mask == 0,
			"with the cat within 20 tiles it drifts slowly after it (%.0f px/s), through terrain" % v.velocity.length())
	# Its aura: off for 2 s, then on for 4 s, off for 2 s...
	v = await _skull("skull_void", 30, 40.0, 40)
	v.ai._pause_in = 99.0
	var ons := []
	var offs := []
	var was_on := false
	var run := 0
	for i in 60 * 13:
		player.global_position = Vector2(40 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		v.ai._pause_in = 99.0
		await _frames(1)
		if v.ai._aura.on != was_on:
			(ons if was_on else offs).append(run)
			run = 0
			was_on = v.ai._aura.on
		run += 1
	_check(ons.size() >= 2 and ons.all(func(n: int) -> bool: return absf(n - 240) <= 2) and offs.size() >= 2
			and offs.all(func(n: int) -> bool: return absf(n - 120) <= 3),
			"its aura pulses on for 4 s and off for 2 s (on %s, off %s frames)" % [str(ons), str(offs)])
	# The cat inside it, while on: half a heart every 0.5 s.
	v.ai._aura.on = true
	v.ai._aura_timer = 9.0
	player.global_position = v.ai._middle() + Vector2(20.0, 12.0)
	player.velocity = Vector2.ZERO
	player._invulnerable_timer = 0.0
	await _frames(2)
	hearts = GameState.hearts
	for i in 61:
		player.global_position = v.ai._middle() + Vector2(20.0, 12.0)
		player.velocity = Vector2.ZERO
		v.ai._aura_timer = 9.0
		await _frames(1)
	var stung := hearts - GameState.hearts
	_check(absf(stung - 1.0) < 0.01, "the cat inside it is stung half a heart every 0.5 s (%.1f in 1 s)" % stung)
	player.global_position = v.ai._middle() + Vector2(48.0, 12.0)
	GameState.refill()
	await _frames(2)
	hearts = GameState.hearts
	for i in 40:
		player.global_position = v.ai._middle() + Vector2(48.0, 12.0)
		player.velocity = Vector2.ZERO
		v.ai._aura_timer = 9.0
		await _frames(1)
	_check(GameState.hearts == hearts, "but not outside it (it reaches 32 px)")
	# Now and then (every 8-10 s) it pauses for 2 s.
	_put_cat(40)
	v.ai._pause_in = 0.02
	await _frames(3)
	var paused := 0
	for i in 150:
		_put_cat(40)
		player._invulnerable_timer = 5.0
		await _frames(1)
		if v.ai.state == SkullAI.State.PAUSE:
			paused += 1
	_check(absf(paused / 60.0 - 2.0) < 0.06 and v.ai.state == SkullAI.State.FOLLOW and v.ai._pause_in > 7.5 and v.ai._pause_in <= 10.0,
			"now and then it pauses for 2 s (%.2f s), then again 8-10 s later" % (paused / 60.0))
	# The cat dying: it goes back to drifting, aura off.
	v.ai.forget_cat()
	_check(v.ai.state == SkullAI.State.BOB and not v.ai._aura.on, "it forgets the cat when the cat dies")
	# Ranks.
	arena.rank = Enemy.Rank.ELITE
	v = await _skull("skull_void", 30, 40.0, 40)
	var elite_ok: bool = v.max_health == 4 and absf(v.ai.speed_scale - 1.5) < 0.01
	arena.rank = Enemy.Rank.ULTRA
	v = await _skull("skull_void", 30, 40.0, 40)
	v.ai._pause_in = 0.02
	var never := true
	for i in 30:
		_put_cat(40)
		player._invulnerable_timer = 5.0
		await _frames(1)
		never = never and v.ai.state != SkullAI.State.PAUSE
	_check(elite_ok and v.max_health == 6 and absf(v.ai.speed_scale - 2.0) < 0.01 and never,
			"an elite void skull is 50% faster (4 health); an ultra twice as fast, never pausing (6 health)")
	arena.rank = Enemy.Rank.NORMAL
	GameState.refill()


## Every creature `id` in the arena now (spawned by others included).
func _all(id: String) -> Array:
	return arena.get_children().filter(func(n: Node) -> bool:
			return n is BestiaryEnemy and not n.dead and n.creature_id == id)


## Clears away bonepiles, bones and the like left in the arena.
func _sweep() -> void:
	for n in arena.get_children():
		if (n is BestiaryEnemy and not arena.enemies.has(n)) or n is BoneShot or n is DirtClod or n is FakeUrn \
				or n is EyeBeam or n is VenomPuddle or n is CurseBolt or n is SporeCloud or n is IceShard \
				or n is ImpShot or n is EnergyOrb or n is ImpPuff:
			n.queue_free()
	await _frames(1)


## Kills `e` outright (its death plays as usual).
func _kill(e: BestiaryEnemy) -> void:
	e.health = 1
	e.hurtbox.invulnerable = false
	e._on_hit_received(player.scratch_hitbox)
	await _frames(1)


func _skeleton_checks() -> void:
	_check(arena.current_type() == "skeleton" and arena.enemies.size() == 2, "then the skeletons")
	await _sweep()
	# skeleton_bone paces its whole platform (the one-way platform over
	# columns 6-13, its top at 384), end to end, never falling off.
	var k := await _solo("skeleton_bone", 9, 70)
	k.global_position = Vector2(9 * TILE + 8, 384.0)
	k.velocity = Vector2.ZERO
	var span := Vector2(INF, -INF)
	var stayed := true
	var turns := 0
	var last_dir: float = k.ai._patrol_dir
	for i in 60 * 14:
		_put_cat(70)
		await _frames(1)
		span = Vector2(minf(span.x, k.global_position.x), maxf(span.y, k.global_position.x))
		stayed = stayed and absf(k.global_position.y - 384.0) < 1.0
		if k.ai._patrol_dir != last_dir:
			turns += 1
			last_dir = k.ai._patrol_dir
		if turns >= 3:
			break
	_check(k.max_health == 3 and stayed and turns >= 3 and span.x < 6 * TILE + 12.0 and span.y > 14 * TILE - 12.0 and not k.contact_hitbox.active,
			"skeleton_bone (3 health, harmless to touch) paces its whole platform end to end without falling off (%.0f-%.0f px)" % [span.x, span.y])
	# Seeing the cat across the spike pit (columns 37-41), it walks to the
	# edge and waits there: it never drops in or jumps to reach it.
	k = await _solo("skeleton_bone", 35, 70)
	k.ai.state = SkeletonAI.State.PATROL
	var waited := true
	var went := false
	for i in 300:
		player.global_position = Vector2(42 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		await _frames(1)
		waited = waited and absf(k.global_position.y - FLOOR_Y) < 1.0 and k.velocity.y <= 0.5
		went = went or k.ai.state == SkeletonAI.State.CHASE
	_check(went and k.ai.state == SkeletonAI.State.CHASE and waited and k.global_position.x > 37 * TILE - 14.0 and k.global_position.x < 37 * TILE,
			"seeing the cat across a pit, it goes to the edge and waits there, never dropping in or jumping (%.0f px)" % k.global_position.x)
	# Hit, it's knocked away from the cat, whichever way it faces, even up
	# close (nearer the cat than the middle of the scratch).
	for facing in [-1, 1]:
		k = await _solo("skeleton_bone", 12, 70)
		k.ai.state = SkeletonAI.State.RECOVER
		k.ai._timer = 9.0
		k.max_health = 20
		k.health = 20
		k.facing = facing
		player.global_position = k.global_position + Vector2(-12.0, 0.0)
		player.facing = 1
		player.scratch_dir = Player.ScratchDir.SIDE
		player._position_scratch_hitbox()
		var x_hit := k.global_position.x
		k._on_hit_received(player.scratch_hitbox)
		for i in 15:
			await _frames(1)
		_check(k.global_position.x > x_hit + 8.0, "hit up close (facing %s), it's knocked away from the cat (%.0f px)"
				% ["away" if facing == 1 else "the cat", k.global_position.x - x_hit])
	# Knocked off an edge (the block's, 3 tiles up) it falls: 1 health for
	# every 2 tiles, rounded up (2 here).
	k = await _solo("skeleton_bone", 12, 70)
	k.global_position = Vector2(29 * TILE + 6, 27 * TILE)
	k.velocity = Vector2.ZERO
	k.ai.state = SkeletonAI.State.RECOVER
	k.ai._timer = 9.0
	await _frames(3)
	var on_block: bool = k.is_on_floor() and absf(k.global_position.y - 27 * TILE) < 1.0
	player.global_position = k.global_position + Vector2(-14.0, 0.0)
	player.facing = 1
	player._position_scratch_hitbox()
	k._on_hit_received(player.scratch_hitbox)
	var hp_after_hit := k.health
	var fell := false
	for i in 90:
		player.global_position = Vector2(26 * TILE, 27 * TILE)
		player.velocity = Vector2.ZERO
		player._invulnerable_timer = 5.0
		await _frames(1)
		if k.is_on_floor() and absf(k.global_position.y - FLOOR_Y) < 1.0:
			fell = true
			break
	await _frames(2)
	_check(on_block and fell and k.global_position.x > 30 * TILE, "knocked over the edge of the block, it topples off it")
	_check(hp_after_hit - k.health == 2, "falling 3 tiles costs it 2 health (%d)" % (hp_after_hit - k.health))
	# A fall of a tile or less doesn't hurt; 6 tiles costs 3 (a normal one dies).
	var fall_cost := func(drop: float) -> int:
		var f := await _solo("skeleton_bone", 12, 70)
		f.max_health = 20
		f.health = 20
		await _frames(2)
		f.global_position = Vector2(21 * TILE + 8, FLOOR_Y - drop)  # (clear of platforms)
		f.ai._fall_from = INF
		for i in 60:
			_put_cat(70)
			await _frames(1)
		return 20 - f.health
	var costs := [await fall_cost.call(15.0), await fall_cost.call(40.0), await fall_cost.call(96.0)]
	_check(costs == [0, 2, 3], "falls of 1, 2.5 and 6 tiles cost 0, 2 and 3 health (%s)" % str(costs))
	await _sweep()
	# Seeing the cat: it walks up to it, winds up for 0.5 s and swings (1 heart).
	k = await _solo("skeleton_bone", 12, 70)
	k.ai.state = SkeletonAI.State.PATROL
	player._invulnerable_timer = 0.0
	var hearts := GameState.hearts
	var chased := false
	var wound := 0
	var charged := false
	var hit := false
	for i in 300:
		player.global_position = Vector2(18 * TILE + 8, FLOOR_Y)
		player.velocity = Vector2.ZERO
		await _frames(1)
		chased = chased or (k.ai.state == SkeletonAI.State.CHASE and absf(k.velocity.x - 42.0) < 1.0)
		if k.ai.state == SkeletonAI.State.WIND_UP:
			wound += 1
			charged = charged or k.ai.charge() > 0.5
		if GameState.hearts < hearts:
			hit = absf(hearts - GameState.hearts - 1.0) < 0.01
			break
	_check(chased, "seeing the cat, it walks up to it")
	_check(absf(wound / 60.0 - 0.5) < 0.05 and charged and hit, "winds up for 0.5 s (%.2f s) and swings for a heart" % (wound / 60.0))
	# Killed, it collapses into a bonepile_bone, flagged a former skeleton.
	k = await _solo("skeleton_bone", 12, 70)
	var where := k.global_position
	await _kill(k)
	var pile: BestiaryEnemy = null
	for i in 120:
		await _frames(1)
		var piles := _all("bonepile_bone")
		if not piles.is_empty():
			pile = piles[0]
			break
	_check(pile != null and pile.global_position.distance_to(where) < 2.0 and pile.ai.former_skeleton and pile.get_meta(&"former_skeleton", false)
			and pile.rank == Enemy.Rank.NORMAL and not is_instance_valid(k),
			"killed, it collapses into a bonepile_bone where it fell, flagged a former skeleton")
	await _sweep()
	# Elite: lunges 2 tiles into its swing; ultra 3, with half the wind-up.
	var lunges := []
	var winds := []
	for rank in [Enemy.Rank.ELITE, Enemy.Rank.ULTRA]:
		arena.rank = rank
		k = await _solo("skeleton_bone", 12, 70)
		var from := 0.0
		var w := 0
		for i in 300:
			player.global_position = Vector2(17 * TILE + 8, FLOOR_Y)
			player.velocity = Vector2.ZERO
			player._invulnerable_timer = 5.0
			if k.ai.state == SkeletonAI.State.WIND_UP:
				w += 1
				from = k.global_position.x
				# (the cat steps back out of reach so the lunge isn't cut short)
			await _frames(1)
			if k.ai.state == SkeletonAI.State.RECOVER:
				break
		lunges.append(k.global_position.x - from)
		winds.append(w)
		_check(k.max_health == [4, 6][rank - 1] and absf(k.ai.speed_scale - [1.25, 1.5][rank - 1]) < 0.01,
				"an %s skeleton_bone has %d health and is %d%% faster" % [["elite", "ultra"][rank - 1], k.max_health, int((k.ai.speed_scale - 1.0) * 100.0)])
		if rank == Enemy.Rank.ULTRA:
			where = k.global_position
			await _kill(k)
			pile = null
			for i in 120:
				await _frames(1)
				if not _all("bonepile_bone").is_empty():
					pile = _all("bonepile_bone")[0]
					break
			_check(pile != null and pile.rank == Enemy.Rank.ULTRA and pile.max_health == 6, "an ultra collapses into an ultra bonepile_bone")
			await _sweep()
	_check(absf(lunges[0] - 32.0) < 3.0 and absf(lunges[1] - 48.0) < 3.0, "the elite lunges 2 tiles into its swing, the ultra 3 (%.0f, %.0f px)" % lunges)
	_check(absf(winds[1] / 60.0 - 0.25) < 0.05, "the ultra winds up half as long (%.2f s)" % (winds[1] / 60.0))
	arena.rank = Enemy.Rank.NORMAL
	# skeleton_cursed only takes notice of a cat it can see clearly: not over
	# the block between them, though it'd see the cat's head over it.
	var cc := await _solo("skeleton_cursed", 21, 70)
	var noticed := false
	for i in 60:
		player.global_position = Vector2(31 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		await _frames(1)
		noticed = noticed or cc.ai.state != SkeletonAI.State.PATROL
	var lenient: bool = cc.ai.cat_in_sight(SkeletonAI.CURSED.sight, SkeletonAI.CURSED.sight_up) != null
	_check(not noticed and lenient, "skeleton_cursed doesn't take notice of a cat it can't see clearly (behind the block)")
	for i in 30:
		player.global_position = Vector2(cc.global_position.x + 6 * TILE, FLOOR_Y) if cc.global_position.x < 18 * TILE else Vector2(cc.global_position.x - 6 * TILE, FLOOR_Y)
		player._invulnerable_timer = 5.0
		await _frames(1)
		noticed = noticed or cc.ai.state != SkeletonAI.State.PATROL
	_check(noticed, "but does, seeing it clearly")
	await _sweep()
	# skeleton_cursed keeps its distance.
	var c := await _solo("skeleton_cursed", 48, 70)
	for i in 30:
		player.global_position = Vector2(46 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		await _frames(1)
	var backed := c.global_position.x
	for i in 90:
		player.global_position = Vector2(46 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		await _frames(1)
	_check(c.max_health == 3 and c.ai.state in [SkeletonAI.State.KEEP_AWAY, SkeletonAI.State.THROW] and c.global_position.x > backed + 15.0,
			"skeleton_cursed (3 health) backs off a cat that comes close (%.0f px)" % (c.global_position.x - backed))
	await _sweep()
	# It throws its femur: out past the cat and back, through anything, half a heart each way.
	c = await _solo("skeleton_cursed", 30, 70)
	player._invulnerable_timer = 0.0
	hearts = GameState.hearts
	var bone: BoneShot = null
	var furthest := 0.0
	var came_back := false
	var hits := 0
	var last_hearts := hearts
	for i in 400:
		player.global_position = Vector2(36 * TILE + 8, FLOOR_Y)
		player.velocity = Vector2.ZERO
		if GameState.hearts < last_hearts:
			hits += 1
			last_hearts = GameState.hearts
			player._invulnerable_timer = 0.0
		await _frames(1)
		var bones := arena.get_children().filter(func(n: Node) -> bool: return n is BoneShot and n.mode == BoneShot.Mode.BOOMERANG)
		if bone == null and not bones.is_empty():
			bone = bones[0]
		if bone:
			if not is_instance_valid(bone) or not bone.active:
				came_back = true
				break
			furthest = maxf(furthest, bone.global_position.x - c.global_position.x)
	_check(bone != null and furthest > 6.0 * TILE + 20.0 and came_back, "it throws a femur that flies out past the cat (%.0f px) and comes back" % furthest)
	_check(hits == 2 and absf(hearts - GameState.hearts - 1.0) < 0.01, "hitting the cat on the way out and on the way back (half a heart each; %d hits)" % hits)
	# Thrown straight at the cat: up at a cat above it.
	await _sweep()
	c = await _solo("skeleton_cursed", 30, 70)
	var above := Vector2(36 * TILE + 8, FLOOR_Y - 50.0)
	var aimed: BoneShot = null
	var closest := INF
	for i in 300:
		player.global_position = above
		player.velocity = Vector2.ZERO
		player._invulnerable_timer = 5.0
		await _frames(1)
		if aimed == null:
			for n in arena.get_children():
				if n is BoneShot and n.mode == BoneShot.Mode.BOOMERANG:
					aimed = n
		if aimed and is_instance_valid(aimed) and not aimed.returning:
			closest = minf(closest, aimed.global_position.distance_to(above + Vector2(0.0, -9.0)))
		elif aimed:
			break
	var want := (above + Vector2(0.0, -9.0) - aimed.origin).normalized() if aimed else Vector2.ZERO
	_check(aimed != null and aimed.aim.dot(want) > 0.999 and aimed.aim.y < -0.3 and closest < 8.0,
			"it throws straight at the cat, up at one above it (passing %.0f px from its middle)" % closest)
	await _sweep()
	# Elite: 2 bones out at once, 25% faster; ultra 3, homing on the way back.
	var most := []
	for rank in [Enemy.Rank.NORMAL, Enemy.Rank.ELITE, Enemy.Rank.ULTRA]:
		arena.rank = rank
		c = await _solo("skeleton_cursed", 30, 70)
		var n := 0
		for i in 360:
			player.global_position = Vector2(37 * TILE + 8, FLOOR_Y)
			player._invulnerable_timer = 5.0
			await _frames(1)
			n = maxi(n, c.ai._bones.size())
		most.append(n)
		if rank == Enemy.Rank.ULTRA:
			_check(c.max_health == 6 and c.ai._bones.all(func(b: BoneShot) -> bool: return b.homing > 0.0),
					"an ultra skeleton_cursed (6 health) throws bones that home on the cat on their way back")
		elif rank == Enemy.Rank.ELITE:
			_check(c.max_health == 4 and CURSED_FASTER(c), "an elite skeleton_cursed (4 health) throws 25% faster bones")
		await _sweep()
	_check(most == [1, 2, 3], "out at once: 1 bone, 2 for an elite, 3 for an ultra (%s)" % str(most))
	arena.rank = Enemy.Rank.NORMAL
	await _sweep()


func CURSED_FASTER(c: BestiaryEnemy) -> bool:
	return absf(SkeletonAI.CURSED.bone_speed[c.rank] - 1.25) < 0.01 and c.ai._bones.all(func(b: BoneShot) -> bool:
			return absf(b.time - (SkeletonAI.CURSED.bone_time + b.distance * SkeletonAI.CURSED.bone_time_per_px) / 1.25) < 0.01)


func _bonepile_checks() -> void:
	_check(arena.current_type() == "bonepile" and arena.enemies.size() == 2, "then the bonepiles")
	await _sweep()
	# bonepile_bone lies there with the cat far off.
	var p := await _solo("bonepile_bone", 30, 70)
	for i in 90:
		_put_cat(42)
		await _frames(1)
	_check(p.max_health == 2 and p.ai.state == BonepileAI.State.DORMANT and arena.get_children().all(func(n: Node) -> bool: return not n is BoneShot)
			and not p.contact_hitbox.active, "bonepile_bone (2 health, harmless to touch) lies still with the cat 12 tiles off")
	# The cat within a few tiles: its skull rises, and it lobs bones at the cat every 2 s.
	var lobs := []
	var landed_near := false
	player._invulnerable_timer = 5.0
	for i in 330:
		player.global_position = Vector2(34 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		await _frames(1)
		for n in arena.get_children():
			if n is BoneShot and not n.has_meta(&"seen"):
				n.set_meta(&"seen", true)
				lobs.append(i)
			if n is BoneShot and n._done and absf(n.global_position.x - player.global_position.x) < 12.0:
				landed_near = true
	var gaps := []
	for i in range(1, lobs.size()):
		gaps.append(lobs[i] - lobs[i - 1])
	_check(p.ai.state == BonepileAI.State.RISEN and lobs.size() >= 3 and lobs[0] < 70 and gaps.all(func(g: int) -> bool: return absf(g - 120) <= 2),
			"with the cat 4 tiles off its skull rises, and it lobs a bone at the cat every 2 s (%s)" % str(gaps))
	_check(landed_near, "landing on the cat")
	# A lobbed bone costs half a heart.
	player._invulnerable_timer = 0.0
	var hearts := GameState.hearts
	for i in 150:
		player.global_position = Vector2(34 * TILE + 8, FLOOR_Y)
		player.velocity = Vector2.ZERO
		await _frames(1)
		if GameState.hearts < hearts:
			break
	_check(absf(hearts - GameState.hearts - 0.5) < 0.01, "half a heart a bone")
	# The cat gone: it sinks back down.
	for i in 30:
		_put_cat(50)
		await _frames(1)
	_check(p.ai.state == BonepileAI.State.DORMANT, "the cat gone, it sinks back down")
	await _sweep()
	# Elite: 2 bones a volley every 1.5 s; ultra 3 every 1 s.
	for rank in [Enemy.Rank.ELITE, Enemy.Rank.ULTRA]:
		arena.rank = rank
		p = await _solo("bonepile_bone", 30, 70)
		var times := {}
		for i in 300:
			player.global_position = Vector2(34 * TILE + 8, FLOOR_Y)
			player._invulnerable_timer = 5.0
			await _frames(1)
			for n in arena.get_children():
				if n is BoneShot and not n.has_meta(&"seen"):
					n.set_meta(&"seen", true)
					times[i] = times.get(i, 0) + 1
		var frames := times.keys()
		var per: Array = times.values()
		var g := []
		for i in range(1, frames.size()):
			g.append(frames[i] - frames[i - 1])
		var every: float = BonepileAI.PILE.every[rank] * 60.0
		_check(p.max_health == [4, 6][rank - 1] and per.all(func(v: int) -> bool: return v == rank + 1) and g.all(func(x: int) -> bool: return absf(x - every) <= 2),
				"an %s bonepile_bone (%d health) lobs %d bones a volley every %.1f s (%s, gaps %s)" % [["elite", "ultra"][rank - 1], p.max_health, rank + 1, every / 60.0, str(per), str(g)])
		await _sweep()
	arena.rank = Enemy.Rank.NORMAL
	# bonepile_grave: with the cat near, it rattles and raises a skeleton_bone
	# out of the ground beside it every 4 s, up to 2.
	var g := await _solo("bonepile_grave", 33, 70)
	var raised := []
	var rose := false
	var rattled := false
	for i in 60 * 11:
		player.global_position = Vector2(36 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		await _frames(1)
		rattled = rattled or (g.ai.state == BonepileAI.State.RATTLE and g.ai.charge() > 0.5)
		for s in _all("skeleton_bone"):
			if not raised.has(s):
				raised.append(s)
				s.set_meta(&"at", i)
				s.set_meta(&"from", s.global_position)
				rose = rose or (s.ai.state == SkeletonAI.State.RISE and s.ai.clip_mode == 1 and s.hurtbox.invulnerable)
		for s in raised:
			if is_instance_valid(s) and s.ai.state == SkeletonAI.State.RISE and s.ai._timer < SkeletonAI.RISE_TIME / 2.0 and s.ai._timer > SkeletonAI.RISE_TIME / 2.0 - 0.02:
				# halfway up, half of it's still in the ground
				s.set_meta(&"halfway", s.global_position.y - FLOOR_Y)
	_check(g.max_health == 10 and rattled and raised.size() == 2 and rose and absf(raised[1].get_meta(&"at") - raised[0].get_meta(&"at") - 240) <= 3,
			"bonepile_grave (10 health) rattles and raises a skeleton_bone out of the ground every 4 s, up to 2")
	_check(raised.all(func(s: BestiaryEnemy) -> bool: return s.ai.raised and absf(absf(s.get_meta(&"from").x - g.global_position.x) - BonepileAI.GRAVE.beside) < 1.0),
			"beside it, one side then the other")
	_check(raised[0].get_meta(&"from").x != raised[1].get_meta(&"from").x, "(one each side)")
	_check(raised.all(func(r: BestiaryEnemy) -> bool: return absf(r.get_meta(&"halfway", 0.0) - r.art_size.y / 2.0) < 2.0) \
			and raised.all(func(r: BestiaryEnemy) -> bool: return is_instance_valid(r) and r.ai.state != SkeletonAI.State.RISE and r.is_on_floor()),
			"climbing up out of the ground over 0.6 s, then standing on it")
	# At its cap it throws a bone at the cat instead.
	var thrown := false
	for i in 300:
		player.global_position = Vector2(36 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		await _frames(1)
		thrown = thrown or arena.get_children().any(func(n: Node) -> bool: return n is BoneShot and n.mode == BoneShot.Mode.LOB)
	_check(thrown and _all("skeleton_bone").size() == 2, "at its cap it throws a bone at the cat instead")
	# A skeleton it raised crumbles away when killed (no pile); then it raises another.
	await _kill(raised[0])
	for i in 90:
		await _frames(1)
	_check(_all("bonepile_bone").is_empty(), "a skeleton it raised crumbles away when killed, leaving no pile")
	var more := false
	for i in 300:
		player.global_position = Vector2(36 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		await _frames(1)
		if _all("skeleton_bone").size() == 2:
			more = true
			break
	_check(more, "and it raises another in its place")
	# Broken, no more come.
	await _kill(g)
	for i in 60 * 5:
		player.global_position = Vector2(36 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		await _frames(1)
	_check(_all("skeleton_bone").size() <= 2 and _all("skeleton_cursed").is_empty(), "broken, it raises no more")
	for s in _all("skeleton_bone"):
		s.queue_free()
	await _sweep()
	# Ranks: elite cap 3, sometimes skeleton_cursed; ultra cap 6, half cursed.
	for rank in [Enemy.Rank.ELITE, Enemy.Rank.ULTRA]:
		arena.rank = rank
		g = await _solo("bonepile_grave", 30, 70)
		var cursed := 0
		seed(4242 + rank)  # the same draws every run: a fair sample, never a fluke
		for i in 200:
			g.ai._raise()
			cursed += 1 if _all("skeleton_cursed").size() > 0 else 0
			for s in _all("skeleton_cursed") + _all("skeleton_bone"):
				s.free()
		var share := cursed / 200.0
		_check(absf(share - BonepileAI.GRAVE.cursed[rank]) < 0.1 and BonepileAI.GRAVE.cap[rank] == [3, 6][rank - 1],
				"an %s bonepile_grave raises up to %d, %d%% of them skeleton_cursed (%.0f%% of 200)"
				% [["elite", "ultra"][rank - 1], BonepileAI.GRAVE.cap[rank], int(BonepileAI.GRAVE.cursed[rank] * 100.0), share * 100.0])
		g.ai._raised.clear()
		await _sweep()
	# The ultra raises faster the fewer it has out: 1 s for its first, slowing
	# evenly to 3 s for its 6th, then a bone every 3 s at its cap.
	arena.rank = Enemy.Rank.ULTRA
	g = await _solo("bonepile_grave", 33, 70)
	g.ai._timer = g.ai._interval() - BonepileAI.GRAVE.rattle
	var seen := {}
	var events := []
	for i in 60 * 19:
		player.global_position = Vector2(36 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		await _frames(1)
		for n in arena.get_children():
			if (n is BestiaryEnemy and n.creature_id.begins_with("skeleton")) or (n is BoneShot and n.mode == BoneShot.Mode.LOB):
				if not seen.has(n):
					seen[n] = true
					events.append([i, "bone" if n is BoneShot else "skeleton"])
	var raises := events.filter(func(e: Array) -> bool: return e[1] == "skeleton")
	var throws := events.filter(func(e: Array) -> bool: return e[1] == "bone")
	var raise_gaps := []
	for k in range(1, raises.size()):
		raise_gaps.append(snappedf((raises[k][0] - raises[k - 1][0]) / 60.0, 0.01))
	var throw_gaps := []
	for k in range(1, throws.size()):
		throw_gaps.append(snappedf((throws[k][0] - throws[k - 1][0]) / 60.0, 0.01))
	var want := [1.4, 1.8, 2.2, 2.6, 3.0]
	var ramp_ok := raises.size() == 6 and absf(raises[0][0] / 60.0 - 1.0) < 0.05
	for k in want.size():
		ramp_ok = ramp_ok and k < raise_gaps.size() and absf(raise_gaps[k] - want[k]) < 0.05
	_check(ramp_ok, "an ultra bonepile_grave raises its first after 1 s, then slower and slower to 3 s for its 6th (%.2f s, then %s)"
			% [raises[0][0] / 60.0 if not raises.is_empty() else -1.0, str(raise_gaps)])
	_check(throws.size() >= 2 and absf((throws[0][0] - raises[-1][0]) / 60.0 - 3.0) < 0.05 and throw_gaps.all(func(x: float) -> bool: return absf(x - 3.0) < 0.05),
			"then, at its cap, a bone every 3 s (%s)" % str(throw_gaps))
	for e in _all("skeleton_bone") + _all("skeleton_cursed"):
		e.queue_free()
	await _sweep()
	arena.rank = Enemy.Rank.NORMAL
	GameState.refill()


## A shade at map column `x`, `up` px over the floor, the cat at `cat_x`.
func _shade(id: String, x: int, up: float, cat_x: int) -> BestiaryEnemy:
	var k := await _solo(id, x, cat_x)
	k.global_position = Vector2(x * TILE + 8, FLOOR_Y - up)
	k.ai._home = k.global_position
	k.ai.state = ShadeAI.State.IDLE
	k.velocity = Vector2.ZERO
	await _frames(1)
	return k


func _shade_checks() -> void:
	_check(arena.current_type() == "shade" and arena.enemies.size() == 2, "then the shades")
	await _sweep()
	player.cure_curse()
	# shade_void: idles with the cat far off; harmless to touch, through terrain.
	var v := await _shade("shade_void", 30, 40.0, 70)
	for i in 30:
		_put_cat(70)
		await _frames(1)
	_check(v.max_health == 3 and v.ai.state == ShadeAI.State.IDLE and not v.contact_hitbox.active and v.collision_mask == 0,
			"shade_void (3 health, harmless to touch, through terrain) idles with the cat far off")
	# The cat in view within 10 tiles: it drifts to about 6 tiles off.
	for i in 60 * 6:
		player.global_position = Vector2(38 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		player.cure_curse()
		await _frames(1)
	var d := v.global_position.distance_to(player.global_position)
	_check(v.ai.state in [ShadeAI.State.KEEP_AWAY, ShadeAI.State.WIND_UP] and absf(d - 96.0) < 16.0, "seeing the cat, it keeps about 6 tiles off (%.0f px)" % d)
	await _sweep()
	# Every 4 s: a 1 s wind-up (violet aura), then a curse bolt.
	v = await _shade("shade_void", 32, 30.0, 70)
	var throws := []
	var wound := 0
	var charged := false
	for i in 60 * 10:
		player.global_position = Vector2(37 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		player.cure_curse()
		if v.ai.state == ShadeAI.State.WIND_UP:
			wound += 1
			charged = charged or v.ai.charge() > 0.5
		await _frames(1)
		for n in arena.get_children():
			if n is CurseBolt and not n.has_meta(&"seen"):
				n.set_meta(&"seen", true)
				throws.append(i)
				n.queue_free()  # (out of the way)
	var gaps := []
	for k in range(1, throws.size()):
		gaps.append(throws[k] - throws[k - 1])
	_check(throws.size() >= 2 and gaps.all(func(g: int) -> bool: return absf(g - 240) <= 2) and charged
			and absf(float(wound) / throws.size() / 60.0 - 1.0) < 0.1,
			"every 4 s it winds up for 1 s (violet aura) and throws a curse bolt (gaps %s)" % str(gaps))
	await _sweep()
	# A bolt: slow, homing, through terrain; no damage, but a 2 s curse.
	var bolt := CurseBolt.new()
	bolt.velocity = Vector2(40.0, 0.0)
	bolt.speed = 40.0
	arena.add_child(bolt)
	bolt.global_position = Vector2(22 * TILE, FLOOR_Y - 20.0)
	for i in 60 * 4:
		_put_cat(70)
		await _frames(1)
	_check(is_instance_valid(bolt) and not bolt._popped and bolt.global_position.x > 30 * TILE, "the bolt passes through terrain (through the block)")
	if is_instance_valid(bolt):
		bolt.queue_free()
	player._invulnerable_timer = 0.0
	var hearts := GameState.hearts
	bolt = CurseBolt.new()
	bolt.speed = 40.0
	arena.add_child(bolt)
	_put_cat(20)
	bolt.global_position = player.global_position + Vector2(-40.0, -10.0)
	bolt.target = player
	bolt.velocity = Vector2(40.0, 0.0)
	var cursed := false
	for i in 90:
		_put_cat(20)
		await _frames(1)
		if player.is_cursed():
			cursed = true
			break
	_check(cursed and GameState.hearts == hearts and not is_instance_valid(bolt) or (cursed and bolt._popped), "it curses the cat it hits, doing no damage")
	await _frames(1)
	var tint: Color = player.get_node("Visual/Sprite").self_modulate
	_check(tint.is_equal_approx(preload("res://scripts/player/cat_visual.gd").CURSE_TINT), "tinting the cat violet")
	# Cursed, left and right swap: pressing right walks it left.
	Input.action_press(&"move_right")
	await _frames(12)
	var vx := player.velocity.x
	Input.action_release(&"move_right")
	_check(vx < -50.0 and player.facing == -1, "cursed, pressing right walks it left (%.0f px/s)" % vx)
	# A second bolt while it's cursed does nothing.
	var left := player._curse_time
	_check(not player.curse(2.0) and absf(player._curse_time - left) < 0.001, "a cursed cat shrugs off another curse")
	await _frames(int(left * 60.0) + 3)
	Input.action_press(&"move_right")
	await _frames(12)
	vx = player.velocity.x
	Input.action_release(&"move_right")
	_check(not player.is_cursed() and vx > 50.0, "after 2 s it wears off")
	# A scratch pops a bolt.
	bolt = CurseBolt.new()
	arena.add_child(bolt)
	bolt.global_position = Vector2(20 * TILE, FLOOR_Y - 40.0)
	await _frames(1)
	(bolt.get_child(1) as Hurtbox).receive_hit(player.scratch_hitbox)
	await _frames(1)
	_check(not is_instance_valid(bolt) or bolt._popped, "a scratch pops a bolt")
	await _sweep()
	# Ranks: elite 4 health, 3 s curse, 50% faster bolts; ultra 6 health, two
	# bolts in a spread, and up and down swapped too.
	for rank in [Enemy.Rank.ELITE, Enemy.Rank.ULTRA]:
		arena.rank = rank
		v = await _shade("shade_void", 32, 30.0, 70)
		v.ai.state = ShadeAI.State.KEEP_AWAY
		v.ai._cast_in = 0.0
		var bolts := []
		for i in 120:
			player.global_position = Vector2(37 * TILE + 8, FLOOR_Y)
			player._invulnerable_timer = 5.0
			await _frames(1)
			bolts = arena.get_children().filter(func(n: Node) -> bool: return n is CurseBolt)
			if not bolts.is_empty():
				await _frames(1)
				bolts = arena.get_children().filter(func(n: Node) -> bool: return n is CurseBolt)
				break
		var n: int = [1, 2][rank - 1]
		var apart := absf(angle_difference(bolts[0].velocity.angle(), bolts[-1].velocity.angle())) if bolts.size() >= 2 else 0.0
		_check(v.max_health == [4, 6][rank - 1] and bolts.size() == n and bolts.all(func(b: CurseBolt) -> bool:
				return b.speed == 60.0 and b.curse_time == 3.0 and b.vertical == (rank == Enemy.Rank.ULTRA))
				and (n == 1 or apart > 0.3),
				"an %s shade_void (%d health) throws %d bolt%s, 50%% faster, cursing for 3 s%s" % [["elite", "ultra"][rank - 1],
				v.max_health, n, "" if n == 1 else "s in a spread", " and swapping up and down too" if rank == Enemy.Rank.ULTRA else ""])
		await _sweep()
	arena.rank = Enemy.Rank.NORMAL
	# The ultra's curse: a down-scratch in the air comes out up, and the
	# other way round; jumping's untouched.
	_put_cat(20)
	player.curse(3.0, true)
	player.global_position.y = FLOOR_Y - 60.0
	player.velocity = Vector2.ZERO
	await _frames(2)
	Input.action_press(&"move_down")
	Input.action_press(&"attack")
	await _frames(2)
	Input.action_release(&"attack")
	Input.action_release(&"move_down")
	var dir_was := player.scratch_dir
	player.cure_curse()
	_check(dir_was == Player.ScratchDir.UP, "under the ultra's curse, a down-scratch comes out up")
	await _frames(30)
	# shade_blood: idles until it sees the cat within 8 tiles.
	var b := await _shade("shade_blood", 30, 30.0, 70)
	for i in 30:
		_put_cat(70)
		await _frames(1)
	_check(b.max_health == 3 and b.ai.state == ShadeAI.State.IDLE and b.contact_hitbox.active, "shade_blood (3 health, 1 heart on touch) idles with the cat far off")
	# It follows the cat's exact path, 2 s behind: the cat walks a set route
	# (with a hop) and the shade retraces it.
	var route := func(t: float) -> Vector2:
		return Vector2(34 * TILE + 8 + t * 40.0, FLOOR_Y - maxf(0.0, sin(t * 3.0) * 30.0))
	var t := 0.0
	var off := 0.0
	var samples := 0
	for i in 60 * 7:
		player.global_position = route.call(t)
		player.velocity = Vector2.ZERO
		player._invulnerable_timer = 5.0
		await _frames(1)
		t += 1.0 / 60.0
		if t > 3.0 and t < 5.0:
			off = maxf(off, b.global_position.distance_to(route.call(t - 2.0)))
			samples += 1
	_check(b.ai.state == ShadeAI.State.FOLLOW and samples > 60 and off < 3.0,
			"spotting the cat, it follows its exact path 2 s behind (off by at most %.1f px)" % off)
	b.ai._update_tether()  # (as it is each frame drawn)
	var tether: Line2D = b.ai._tether
	var spaced := true
	if tether:
		for k in range(1, tether.points.size() - 1):
			var gap: float = tether.points[k].distance_to(tether.points[k - 1])
			spaced = spaced and gap <= ShadeAI.TETHER_STEP + 0.01 and gap > ShadeAI.TETHER_STEP * 0.8  # (along the path; a bit less across a bend)
	_check(tether != null and tether.visible and tether.points.size() > 10 and spaced
			and tether.points[0].distance_to(b.global_position + Vector2(0.0, -b.art_size.y / 2.0)) < 0.5
			and tether.points[-1].distance_to(player.global_position + Vector2(0.0, -b.art_size.y / 2.0)) < 0.5
			and (tether.material as ShaderMaterial).shader.resource_path.ends_with("blood_tether.gdshader"),
			"its tether: a cloud ribbon along the whole path from it to the cat, evenly spaced")
	# The cat standing still: it closes the gap at 1.5x speed, catches it
	# (1 heart) and drops back to 2 s behind.
	player._invulnerable_timer = 0.0
	hearts = GameState.hearts
	var still := player.global_position
	var caught_at := -1
	var lag_at_bite := 0.0
	var rates := []
	var last_play: float = b.ai._play
	for i in 150:
		player.global_position = still
		player.velocity = Vector2.ZERO
		await _frames(1)
		rates.append((b.ai._play - last_play) * 60.0)
		last_play = b.ai._play
		if caught_at < 0 and GameState.hearts < hearts:
			caught_at = i
			lag_at_bite = b.global_position.distance_to(player.global_position)
			break
	var rate0: float = rates.max() if not rates.is_empty() else 0.0
	var jolt := 0.0
	for k in range(1, rates.size() - 1):
		jolt = maxf(jolt, absf(rates[k] - rates[k - 1]))
	_check(jolt < 0.2, "easing into its closing speed (at most %.2fx faster from one frame to the next)" % jolt)
	_check(caught_at > 0 and absf(rate0 - 1.5) < 0.05 and lag_at_bite < 20.0 and absf(hearts - GameState.hearts - 1.0) < 0.01,
			"with the cat standing still it closes the gap at 1.5x speed (%.2fx) and bites (1 heart) when it reaches it (%.0f px off)" % [rate0, lag_at_bite])
	# Then, the cat walking on, it drops back to 2 s behind and follows on.
	var dropped := false
	for i in 60 * 3:
		player.global_position = route.call(t)
		t += 1.0 / 60.0
		player._invulnerable_timer = 5.0
		await _frames(1)
		dropped = dropped or b.ai._dropping_back
	var lag: float = b.ai._clock - b.ai._play
	_check(dropped and not b.ai._dropping_back and absf(lag - 2.0) < 0.1, "then drops back to 2 s behind (%.2f s)" % lag)
	# Standing still a moment, then walking on: it eases up to speed and back
	# down again.
	rates.clear()
	last_play = b.ai._play
	still = player.global_position
	for i in 60 * 2:
		if i < 50:
			player.global_position = still
		else:
			player.global_position = route.call(t)
			t += 1.0 / 60.0
		player._invulnerable_timer = 5.0
		await _frames(1)
		rates.append((b.ai._play - last_play) * 60.0)
		last_play = b.ai._play
	jolt = 0.0
	for k in range(1, rates.size()):
		jolt = maxf(jolt, absf(rates[k] - rates[k - 1]))
	_check(jolt < 0.2 and rates.max() > 1.25 and rates.max() <= 1.51 and absf(rates[-1] - 1.0) < 0.1,
			"stopping briefly, it eases up toward its 1.5x (%.2fx) and eases back down (%.2fx per frame at most)" % [rates.max(), jolt])
	for i in 120:
		player.global_position = route.call(t)
		t += 1.0 / 60.0
		player._invulnerable_timer = 5.0
		await _frames(1)
	# Hit, it loses the trail for 1 s, then catches back up at its closing speed.
	var held := b.global_position
	var lag_before: float = b.ai._clock - b.ai._play
	b._on_hit_received(player.scratch_hitbox)
	var froze := true
	for i in 55:
		player.global_position = route.call(t)
		t += 1.0 / 60.0
		player._invulnerable_timer = 5.0
		await _frames(1)
		froze = froze and b.global_position.distance_to(held) < 0.5
	await _frames(10)
	var lag_after: float = b.ai._clock - b.ai._play
	for i in 240:
		player.global_position = route.call(t)
		t += 1.0 / 60.0
		player._invulnerable_timer = 5.0
		await _frames(1)
	lag = b.ai._clock - b.ai._play
	_check(froze and lag_after > lag_before + 0.85 and absf(lag - 2.0) < 0.1, "a hit makes it lose the trail for 1 s, then it catches back up (%.2f s behind, then %.2f s)" % [lag_after, lag])
	# It never gives up: the cat 30 tiles away, it's still on the trail.
	for i in 60:
		_put_cat(4)
		player._invulnerable_timer = 5.0
		await _frames(1)
	_check(b.ai.state == ShadeAI.State.FOLLOW, "it never gives up the trail (the cat 30+ tiles off)")
	b.ai.forget_cat()
	await _frames(1)
	_check(b.ai.state == ShadeAI.State.IDLE and b.ai._path.is_empty() and not b.ai._tether.visible, "only the cat dying ends it (the tether goes too)")
	await _sweep()
	# Elite: 1.5 s behind, leaving a blood trail (half a heart, short-lived).
	arena.rank = Enemy.Rank.ELITE
	b = await _shade("shade_blood", 30, 30.0, 70)
	t = 0.0
	for i in 60 * 4:
		player.global_position = route.call(t)
		player.velocity = Vector2.ZERO
		player._invulnerable_timer = 5.0
		await _frames(1)
		t += 1.0 / 60.0
	lag = b.ai._clock - b.ai._play
	var drops := arena.get_children().filter(func(n: Node) -> bool: return n is BloodDrop)
	# (each resting on ground: the floor, or the pit's floor where it crossed the pit)
	var space := player.get_world_2d().direct_space_state
	var on_ground := drops.all(func(x: BloodDrop) -> bool:
			var ray := PhysicsRayQueryParameters2D.create(x.global_position + Vector2(0, -2), x.global_position + Vector2(0, 2), 1 | 64)
			return not space.intersect_ray(ray).is_empty() and x.global_position.y >= FLOOR_Y - 0.5)
	var apart := true
	for x in drops:
		for y in drops:
			if x != y and x.global_position.distance_to(y.global_position) < BloodDrop.WIDTH * 0.75 - 0.01:
				apart = false
	_check(b.max_health == 4 and absf(lag - 1.5) < 0.05 and drops.size() >= 3 and on_ground and apart
			and drops.all(func(x: BloodDrop) -> bool: return x.heart_damage == 0.5 and x.life == 1.2),
			"an elite shade_blood (4 health) follows 1.5 s behind (%.2f s), leaving short-lived blood puddles on the ground under its path (%d)" % [lag, drops.size()])
	# (each dripped: a drop fell from it, and the puddle formed where it
	# landed; the cat leading it along 4 tiles up, so the drops fall a way)
	var fell: BloodFall = null
	var falling_at := Vector2.ZERO
	var landed_ok := false
	var high := func(at: float) -> Vector2: return Vector2(20 * TILE + at * 40.0, FLOOR_Y - 64.0)
	t = 0.0
	for i in 60 * 4:
		player.global_position = high.call(t)
		player.velocity = Vector2.ZERO
		player._invulnerable_timer = 5.0
		await _frames(1)
		t += 1.0 / 60.0
		if falling_at == Vector2.ZERO:
			for n in arena.get_children():
				if n is BloodFall and n.global_position.y < n.ground_y - 8.0:
					fell = n
					falling_at = Vector2(n.global_position.x, n.ground_y)
					break
		elif not is_instance_valid(fell):
			landed_ok = arena.get_children().any(func(n: Node) -> bool:
					return n is BloodDrop and n.global_position.distance_to(falling_at) < 0.5)
			break
	_check(falling_at != Vector2.ZERO and landed_ok, "its blood drips: a drop falls to the ground, and the puddle forms where it lands")
	var elite_still := player.global_position
	var elite_peak := 0.0
	var elite_before: float = b.ai._play
	for i in 60:
		player.global_position = elite_still
		player._invulnerable_timer = 5.0
		await _frames(1)
		elite_peak = maxf(elite_peak, (b.ai._play - elite_before) * 60.0)
		elite_before = b.ai._play
	_check(absf(elite_peak - 1.75) < 0.05, "and closes the gap at 1.75x speed (%.2fx)" % elite_peak)
	await _sweep()
	# Ultra: can't be killed (a hit still loses it the trail), triple speed.
	arena.rank = Enemy.Rank.ULTRA
	b = await _shade("shade_blood", 30, 30.0, 70)
	t = 0.0
	for i in 60 * 3:
		player.global_position = route.call(t)
		player.velocity = Vector2.ZERO
		player._invulnerable_timer = 5.0
		await _frames(1)
		t += 1.0 / 60.0
	b._on_hit_received(player.scratch_hitbox)
	await _frames(1)
	_check(b.health == b.max_health and b.ai._freeze > 0.9, "an ultra shade_blood can't be hurt, but a hit still loses it the trail")
	await _frames(70)
	still = player.global_position
	var peak := 0.0
	var before: float = b.ai._play
	for i in 60:
		player.global_position = still
		player._invulnerable_timer = 5.0
		await _frames(1)
		peak = maxf(peak, (b.ai._play - before) * 60.0)
		before = b.ai._play
	var rate: float = peak
	_check(absf(rate - 2.0) < 0.05, "and closes the gap at 2x speed (%.2fx)" % rate)
	arena.rank = Enemy.Rank.NORMAL
	await _sweep()
	GameState.refill()


## A mimic at map column `x`, freshly disguised, the cat far off.
func _mimic(id: String, x: int) -> BestiaryEnemy:
	var m := await _solo(id, x, 70)
	m.ai._disguise()
	m.ai._rearm = 0.0
	m.velocity = Vector2.ZERO
	await _frames(1)
	return m


func _mimic_checks() -> void:
	_check(arena.current_type() == "mimic" and arena.enemies.size() == 2, "then the mimics")
	await _sweep()
	# mimic_wood: a plain chest, no label or health bar (even with the debug
	# controls on), harmless, twitching now and then (its tell).
	GameState.set_debug_controls(true)
	var m := await _solo("mimic_wood", 30, 70)
	var twitches := []
	for i in 60 * 17:
		_put_cat(70)
		await _frames(1)
		if m.ai._twitch > 0.0 and (twitches.is_empty() or i - twitches[-1] > 30):
			twitches.append(i)
	var label_hidden := m.get_children().all(func(n: Node) -> bool: return not (n is Label and n.visible))
	var gaps := []
	for k in range(1, twitches.size()):
		gaps.append(snappedf((twitches[k] - twitches[k - 1]) / 60.0, 0.1))
	_check(m.max_health == 4 and m.ai.state == MimicAI.State.DISGUISED and not m.sprite.visible and not m.health_bar.visible
			and label_hidden and not m.contact_hitbox.active, "mimic_wood (4 health) sits disguised as a chest, with no name label or health bar")
	_check(gaps.size() >= 1 and gaps.all(func(g: float) -> bool: return g >= 4.95 and g <= 8.05), "twitching every 5 to 8 s, its tell (%s s apart)" % str(gaps))
	GameState.set_debug_controls(false)
	# The cat within 3 tiles: it snaps open and lunges, biting (1 heart).
	m = await _mimic("mimic_wood", 12)
	player._invulnerable_timer = 0.0
	var hearts := GameState.hearts
	var woke := false
	var bit := false
	for i in 60:
		player.global_position = Vector2(14 * TILE + 8, FLOOR_Y)
		player.velocity = Vector2.ZERO
		await _frames(1)
		woke = woke or (m.ai.state == MimicAI.State.LUNGE and m.sprite.visible and m.contact_hitbox.active)
		if GameState.hearts < hearts:
			bit = absf(hearts - GameState.hearts - 1.0) < 0.01
			break
	_check(woke and bit, "the cat within 3 tiles, it snaps open and lunges with a bite (1 heart)")
	# It hops after the cat for 4 s, then settles back into a chest where it stops.
	var chased := 0
	var hopped := false
	for i in 60 * 6:
		player.global_position = Vector2(17 * TILE + 8, FLOOR_Y) if i < 60 else Vector2(21 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		await _frames(1)
		if m.ai.state == MimicAI.State.CHASE:
			chased += 1
			hopped = hopped or m.velocity.y < -100.0
		if m.ai.state == MimicAI.State.DISGUISED:
			break
	_check(hopped and absf(chased / 60.0 - 4.0) < 0.15 and m.ai.state == MimicAI.State.DISGUISED and not m.sprite.visible
			and m.global_position.x > 14 * TILE, "it hops after the cat for 4 s (%.2f s), then settles back into a chest where it stopped" % (chased / 60.0))
	# Hit while disguised, the hit lands and wakes it.
	m = await _solo("mimic_wood", 30, 70)
	m._on_hit_received(player.scratch_hitbox)
	await _frames(1)
	_check(m.health == 3 and m.ai.state == MimicAI.State.LUNGE, "a hit on the disguise lands and wakes it")
	await _sweep()
	# Ranks: elite 6 health, 50% faster, 6 s; ultra 8 health, twice as fast,
	# chasing until it loses sight of the cat.
	arena.rank = Enemy.Rank.ELITE
	m = await _solo("mimic_wood", 30, 70)
	var elite_ok: bool = m.max_health == 6 and absf(m.ai.speed_scale - 1.5) < 0.01 and MimicAI.WOOD.chase[1] == 6.0
	arena.rank = Enemy.Rank.ULTRA
	m = await _solo("mimic_wood", 12, 70)
	m._on_hit_received(player.scratch_hitbox)
	var kept := 0
	for i in 60 * 8:
		# (the cat in view for 7 s, then hidden behind the block)
		player.global_position = Vector2(15 * TILE + 8, FLOOR_Y) if i < 60 * 7 else Vector2(31 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		await _frames(1)
		if m.ai.state in [MimicAI.State.CHASE, MimicAI.State.LUNGE]:
			kept += 1
	_check(elite_ok and m.max_health == 8 and absf(m.ai.speed_scale - 2.0) < 0.01 and kept > 60 * 6.5 and m.ai.state != MimicAI.State.CHASE,
			"an elite mimic_wood (6 health) hops 50% faster and chases 6 s; an ultra (8 health) twice as fast, until it loses sight of the cat")
	arena.rank = Enemy.Rank.NORMAL
	await _sweep()
	# mimic_grave: an urn or headstone, twitching too.
	var g := await _mimic("mimic_grave", 12)
	_check(g.max_health == 3 and g.ai.state == MimicAI.State.DISGUISED and not g.sprite.visible and not g.contact_hitbox.active,
			"mimic_grave (3 health, harmless to touch) sits disguised as an urn or headstone")
	# The cat within 3 tiles: it rises, sprays 3 clods in a fan (half a heart
	# each), hops 4 to 6 tiles away and disguises itself again.
	var x0 := g.global_position.x
	var clods := []
	var angles := []
	var clod_hearts := []
	var rose := false
	for i in 60 * 4:
		player.global_position = Vector2(14 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		await _frames(1)
		rose = rose or g.ai.state == MimicAI.State.RISE
		for n in arena.get_children():
			if n is DirtClod and not clods.has(n):
				clods.append(n)
				angles.append(n.velocity.angle())
				clod_hearts.append(n.heart_damage)
		if g.ai.state == MimicAI.State.DISGUISED and rose:
			break
	var moved := absf(g.global_position.x - x0)
	_check(rose and clods.size() == 3 and angles.max() - angles.min() > 0.4 and clod_hearts.all(func(h: float) -> bool: return h == 0.5),
			"the cat within 3 tiles, it rises and sprays 3 clods of dirt in a fan")
	_check(g.ai.state == MimicAI.State.DISGUISED and moved >= 4.0 * TILE - 1.0 and moved <= 6.0 * TILE + 8.0 and g.global_position.x < x0,
			"then hops 4 to 6 tiles away (%.1f) and disguises itself again" % (moved / TILE))
	# A 2 s rest before it can ambush again.
	var again := -1
	for i in 60 * 3:
		player.global_position = g.global_position + Vector2(24.0, 0.0)
		player._invulnerable_timer = 5.0
		await _frames(1)
		if g.ai.state == MimicAI.State.RISE:
			again = i
			break
	_check(again >= 0 and absf(again / 60.0 - 2.0) < 0.1, "resting 2 s before it can ambush again (%.2f s)" % (again / 60.0))
	# Hit while disguised: it ambushes at once.
	g = await _solo("mimic_grave", 30, 70)
	g._on_hit_received(player.scratch_hitbox)
	await _frames(1)
	_check(g.health == 2 and g.ai.state == MimicAI.State.RISE, "a hit on the disguise sets off its ambush at once")
	await _sweep()
	# Ranks: elite 5 health, 5 clods; ultra 6 health, 5 clods, and a fake urn
	# where it ambushed that never twitches and bursts (1 heart) when touched.
	arena.rank = Enemy.Rank.ELITE
	g = await _solo("mimic_grave", 30, 70)
	g._on_hit_received(player.scratch_hitbox)
	for i in 40:
		_put_cat(70)
		await _frames(1)
	var elite_clods := arena.get_children().filter(func(n: Node) -> bool: return n is DirtClod).size()
	_check(g.max_health == 5 and elite_clods == 5, "an elite mimic_grave (5 health) sprays 5 clods")
	await _sweep()
	arena.rank = Enemy.Rank.ULTRA
	g = await _solo("mimic_grave", 30, 70)
	x0 = g.global_position.x
	g._on_hit_received(player.scratch_hitbox)
	var fake: FakeUrn = null
	for i in 60 * 4:
		player.global_position = Vector2(26 * TILE, 27 * TILE)  # (up on the block, out of reach)
		player._invulnerable_timer = 5.0
		await _frames(1)
		for n in arena.get_children():
			if n is FakeUrn:
				fake = n
		if fake:
			break
	_check(g.max_health == 6 and fake != null and absf(fake.global_position.x - x0) < 1.0 and g.ai.state == MimicAI.State.DISGUISED,
			"an ultra mimic_grave (6 health) leaves a fake urn where it ambushed when it disguises itself again")
	var fake_at := fake.global_position
	for i in 60 * 9:
		await _frames(1)
	_check(fake.global_position == fake_at and not "_twitch" in fake, "the fake never twitches (the real one does)")
	player._invulnerable_timer = 0.0
	hearts = GameState.hearts
	player.global_position = fake.global_position
	player.velocity = Vector2.ZERO
	for i in 20:
		player.global_position = fake.global_position
		await _frames(1)
	_check(absf(hearts - GameState.hearts - 1.0) < 0.01 and (not is_instance_valid(fake) or fake._burst), "touched, it bursts into a puff of dirt (1 heart)")
	arena.rank = Enemy.Rank.NORMAL
	await _sweep()
	GameState.refill()


## An eye at map column `x`, `up` px over the floor, the cat at `cat_x`.
func _eye(id: String, x: int, up: float, cat_x: int) -> BestiaryEnemy:
	var e := await _solo(id, x, cat_x)
	e.global_position = Vector2(x * TILE + 8, FLOOR_Y - up)
	e.ai._home = e.global_position
	e.velocity = Vector2.ZERO
	await _frames(1)
	return e


func _eye_checks() -> void:
	_check(arena.current_type() == "eye" and arena.enemies.size() == 3, "then the eyes")
	await _sweep()
	# The pools: every zone's types exist and can turn up anywhere; the AI
	# arena (no zone) calls on every finished type.
	var ids := {}
	for x in arena.subtypes.values():
		for id in x:
			ids[id] = true
	var pools_ok := ZonePools.POOLS.keys().size() == 8
	for zone in ZonePools.POOLS:
		pools_ok = pools_ok and ZonePools.POOLS[zone].all(func(id: String) -> bool: return ids.has(id) and ZonePools.MOBILE.has(id))
	var w := await _eye("eye_blood", 33, 90.0, 70)
	_check(pools_ok and ZonePools.zone_of(w) == "arena" and ZonePools.pool_for(w) == ZonePools.MOBILE,
			"each zone has a pool of types to call in; the AI arena uses every finished type")
	# eye_blood sweeps its cone back and forth; harmless to touch.
	var angles := []
	for i in 60 * 3:
		_put_cat(70)
		await _frames(1)
		angles.append(w.ai._angle)
	_check(w.max_health == 2 and not w.contact_hitbox.active and angles.max() - angles.min() > 1.0 and w.ai._cone.size() == 14,
			"eye_blood (2 health, harmless to touch) sweeps its cone back and forth (%.0f degrees)" % rad_to_deg(angles.max() - angles.min()))
	# Walls cut the cone short.
	var blocked := await _eye("eye_blood", 30, 30.0, 70)
	blocked.ai._clock = 0.0
	blocked.ai._angle = PI
	var cone: PackedVector2Array = blocked.ai._cone_points(PI, deg_to_rad(40.0), 8.0 * TILE)
	_check(cone[7].x >= 30 * TILE - 1.0, "walls cut its cone short (the block beside it)")
	await _sweep()
	# The cat in the cone for 0.75 s: spotted. It shrieks 1 s, marking where
	# 2 reinforcements will appear (2 to 3 tiles from the cat), then calls
	# them in at normal rank and rests 10 s.
	w = await _eye("eye_blood", 33, 90.0, 70)
	w.ai._clock = 0.0
	var cat_at := Vector2(33 * TILE + 8, FLOOR_Y)
	var spotted_at := -1
	var spots: Array = []
	var called: Array = []
	for i in 60 * 4:
		player.global_position = cat_at
		player.velocity = Vector2.ZERO
		player._invulnerable_timer = 5.0
		w.ai._clock = 0.0  # (holding its cone straight down on the cat)
		await _frames(1)
		if spotted_at < 0 and w.ai.state == EyeAI.State.ALARM:
			spotted_at = i
			spots = w.ai._spots.duplicate()
		if w.ai.state == EyeAI.State.REST:
			called = w.ai._called.duplicate()
			break
	_check(spotted_at >= 44 and spotted_at <= 48, "a cat in its cone for 0.75 s is spotted (%.2f s)" % (spotted_at / 60.0))
	_check(spots.size() == 2 and spots.all(func(p: Vector2) -> bool: return absf(absf(p.x - cat_at.x) - 40.0) <= 8.5 and absf(p.y - FLOOR_Y) < 1.0),
			"it marks 2 spots on the ground 2 to 3 tiles from the cat while it shrieks")
	_check(called.size() == 2 and called.all(func(e: BestiaryEnemy) -> bool: return e.rank == Enemy.Rank.NORMAL and ZonePools.MOBILE.has(e.creature_id)),
			"then 2 reinforcements appear there, normal rank, from its pool (%s)" % str(called.map(func(e: BestiaryEnemy) -> String: return e.creature_id)))
	var rest := 0
	for i in 60 * 11:
		player.global_position = cat_at
		player._invulnerable_timer = 5.0
		w.ai._clock = 0.0
		for e in called:
			if is_instance_valid(e):
				e.global_position = Vector2(70 * TILE, FLOOR_Y)  # (out of the way)
		await _frames(1)
		if w.ai.state == EyeAI.State.REST:
			rest += 1
	_check(absf(rest / 60.0 - 9.98) < 0.1 and w.ai.state == EyeAI.State.WATCH and w.ai._spotted == 0.0,
			"it rests 10 s, and won't call again while they're alive")
	for e in called:
		if is_instance_valid(e):
			e.queue_free()
	await _sweep()
	# Its own list overrides the zone's.
	w = await _eye("eye_blood", 33, 90.0, 70)
	w.reinforcements = PackedStringArray(["rat_grey"])
	w.ai._alarm(player)
	_put_cat(33)
	for i in 70:
		player._invulnerable_timer = 5.0
		await _frames(1)
	_check(w.ai._called.size() == 2 and w.ai._called.all(func(e: BestiaryEnemy) -> bool: return e.creature_id == "rat_grey"),
			"an eye_blood's own list of types overrides its zone's")
	await _sweep()
	# No room by the cat (right against the wall): near the eye instead.
	w = await _eye("eye_blood", 33, 90.0, 70)
	var far_spots: Array = w.ai._find_spots(player, 2)
	_check(far_spots.size() == 2, "(it always finds its spots)")
	await _sweep()
	# Ranks: elite 3 health, a 60-degree cone, 3 reinforcements; ultra 4
	# health, its cone follows the cat for 2 s, and it calls while they're alive.
	arena.rank = Enemy.Rank.ELITE
	w = await _eye("eye_blood", 33, 90.0, 70)
	var elite_ok: bool = w.max_health == 3 and absf(EyeAI.BLOOD.width[1] - deg_to_rad(60.0)) < 0.01 and EyeAI.BLOOD.calls[1] == 3
	arena.rank = Enemy.Rank.ULTRA
	w = await _eye("eye_blood", 33, 90.0, 70)
	w.ai._alarm(player)
	var followed := true
	for i in 100:
		player.global_position = Vector2(36 * TILE + 8, FLOOR_Y) + Vector2(i * 0.5, 0.0)
		player._invulnerable_timer = 5.0
		await _frames(1)
		var want: float = (player.global_position + Vector2(0, -10) - w.ai._middle()).angle()
		followed = followed and absf(angle_difference(w.ai._angle, want)) < 0.05
	_check(elite_ok and w.max_health == 4 and followed and EyeAI.BLOOD.call_while_alive[2],
			"an elite eye_blood (3 health) has a 60-degree cone and calls 3; an ultra (4 health) follows the cat with its cone for 2 s and calls while they're alive")
	for e in w.ai._called:
		if is_instance_valid(e):
			e.queue_free()
	arena.rank = Enemy.Rank.NORMAL
	await _sweep()
	# eye_void: notices the cat on screen in view, keeps 5 to 8 tiles off.
	var v := await _eye("eye_void", 46, 60.0, 70)
	for i in 60 * 6:
		player.global_position = Vector2(34 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		await _frames(1)
	var d: float = v.ai._middle().distance_to(player.global_position + Vector2(0, -10))
	_check(v.max_health == 3 and not v.contact_hitbox.active and v.ai.state != EyeAI.State.IDLE and d >= 5.0 * TILE - 6.0 and d <= 8.0 * TILE + 6.0,
			"eye_void (3 health, harmless) notices the cat 12 tiles off and keeps 5 to 8 tiles from it (%.1f)" % (d / TILE))
	await _sweep()
	# Every 3 s: a 1 s aiming line (fixed for its last 0.3 s), then a 0.6 s beam (1 heart).
	v = await _eye("eye_void", 40, 40.0, 70)
	v.ai.state = EyeAI.State.KEEP
	v.ai._cast_in = 0.0
	player._invulnerable_timer = 0.0
	var hearts := GameState.hearts
	var aim := 0
	var fixed_angle := INF
	var fixed_ok := true
	var beam_life := 0
	var aims_at := []
	for i in 60 * 7:
		player.global_position = Vector2(34 * TILE + 8, FLOOR_Y)
		player.velocity = Vector2.ZERO
		if GameState.hearts < hearts:
			player._invulnerable_timer = 5.0
		await _frames(1)
		if v.ai.state == EyeAI.State.AIM:
			if aim == 0:
				aims_at.append(i)
			aim += 1
			if v.ai._timer <= EyeAI.VOID.fixed:
				if fixed_angle == INF:
					fixed_angle = v.ai._angle
				fixed_ok = fixed_ok and absf(v.ai._angle - fixed_angle) < 0.0001
		else:
			if aim > 0 and aims_at.size() == 1:
				pass
			aim = 0 if v.ai.state != EyeAI.State.AIM else aim
		if arena.get_children().any(func(n: Node) -> bool: return n is EyeBeam):
			beam_life += 1
	_check(aims_at.size() >= 2 and absf(aims_at[1] - aims_at[0] - 180) <= 2 and fixed_ok,
			"every 3 s it takes aim for 1 s, its line fixed for the last 0.3 s")
	_check(beam_life >= 70 and absf(hearts - GameState.hearts - 1.0) < 0.01, "then fires its beam (0.6 s each; 1 heart)")
	await _sweep()
	# The beam: stopped by walls, not one-way platforms; the elite's goes through walls (1 s).
	var beam := EyeBeam.new()
	beam.angle = PI
	arena.add_child(beam)
	beam.global_position = Vector2(34 * TILE, FLOOR_Y - 30.0)
	await _frames(2)
	var stopped: bool = absf(beam.length - (34 * TILE - 30 * TILE)) < 2.0
	var down := EyeBeam.new()
	down.angle = PI / 2.0
	arena.add_child(down)
	down.global_position = Vector2(9 * TILE, 330.0)
	await _frames(2)
	var through_platform: bool = down.length > 384.0 - 330.0 + 20.0
	var wall := EyeBeam.new()
	wall.angle = PI
	wall.through_walls = true
	arena.add_child(wall)
	wall.global_position = Vector2(34 * TILE, FLOOR_Y - 30.0)
	await _frames(2)
	_check(stopped and through_platform and wall.length == wall.reach, "walls stop its beam, one-way platforms don't; an elite's goes through walls too")
	await _sweep()
	# It stops chasing once a wall's between them (a platform isn't enough).
	v = await _eye("eye_void", 34, 40.0, 70)
	v.ai.state = EyeAI.State.KEEP
	v.ai._cast_in = 9.0
	for i in 90:
		player.global_position = Vector2(26 * TILE, FLOOR_Y)  # (the block between them)
		player._invulnerable_timer = 5.0
		v.ai._cast_in = 9.0
		v.global_position = Vector2(34 * TILE + 8, FLOOR_Y - 10.0)
		await _frames(1)
	_check(v.ai.state == EyeAI.State.IDLE, "a wall between them, it gives up the chase")
	await _sweep()
	# Ranks: elite 5 health, a 1 s beam through walls; ultra 6 health, the beam sweeping up to 30 degrees at the cat.
	arena.rank = Enemy.Rank.ULTRA
	v = await _eye("eye_void", 40, 40.0, 70)
	v.ai._angle = PI
	v.ai._fire_beam()
	v.ai.state = EyeAI.State.FIRE
	v.ai._timer = 1.0
	v.ai._swept = 0.0
	var start: float = v.ai._beam.angle
	for i in 58:
		player.global_position = Vector2(40 * TILE + 8, FLOOR_Y - 200.0)  # (straight above it)
		player.velocity = Vector2.ZERO
		player._invulnerable_timer = 5.0
		await _frames(1)
	var swept: float = absf(angle_difference(start, v.ai._beam.angle)) if is_instance_valid(v.ai._beam) else 0.0
	_check(v.max_health == 6 and absf(swept - deg_to_rad(30.0)) < 0.02 and EyeAI.VOID.health[1] == 5 and EyeAI.VOID.beam[1] == 1.0,
			"an elite eye_void (5 health) beams for 1 s; an ultra (6 health) sweeps its beam up to 30 degrees toward the cat (%.0f)" % rad_to_deg(swept))
	arena.rank = Enemy.Rank.NORMAL
	await _sweep()
	# eye_venom: keeps 3 to 4 tiles from the cat, quickly.
	var n := await _eye("eye_venom", 44, 60.0, 70)
	for i in 60 * 4:
		player.global_position = Vector2(34 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		player.cure_poison()
		await _frames(1)
	d = n.ai._middle().distance_to(player.global_position + Vector2(0, -10))
	_check(n.max_health == 3 and d >= 3.0 * TILE - 6.0 and d <= 4.0 * TILE + 6.0, "eye_venom (3 health) keeps 3 to 4 tiles from the cat (%.1f)" % (d / TILE))
	# Every 2 s: a 30-degree cone aimed for 1 s, then a spray: poisoned, half a
	# heart every 0.5 s, 3 ticks.
	n.global_position = Vector2(34 * TILE + 8, FLOOR_Y) + Vector2(52.0, -30.0 + n.art_size.y / 2.0)
	n.ai.state = EyeAI.State.KEEP
	n.ai._cast_in = 0.0
	var poisoned_at := -1
	var aimed := false
	for i in 120:
		player.global_position = Vector2(34 * TILE + 8, FLOOR_Y)
		player._invulnerable_timer = 5.0
		await _frames(1)
		aimed = aimed or (n.ai.state == EyeAI.State.AIM and n.ai._cone.size() == 14)
		if poisoned_at < 0 and player.is_poisoned():
			poisoned_at = i
			break
	_check(aimed and poisoned_at >= 58 and poisoned_at <= 70 and player._poison_ticks == 3 and player._poison_amount == 0.5,
			"it aims a 30-degree cone for 1 s, then sprays: the cat's poisoned (3 ticks of half a heart)")
	player.cure_poison()
	await _sweep()
	# Elite: the spray leaves 3 s poison puddles on walls and floors; ultra 50% faster.
	arena.rank = Enemy.Rank.ELITE
	n = await _eye("eye_venom", 33, 40.0, 70)
	n.ai._angle = PI / 2.0
	n.ai._splash()
	var puddles := arena.get_children().filter(func(x: Node) -> bool: return x is VenomPuddle)
	_check(n.max_health == 4 and not puddles.is_empty() and puddles.all(func(x: VenomPuddle) -> bool: return x.life == 3.0),
			"an elite eye_venom's spray leaves poison puddles where it splashes (%d)" % puddles.size())
	player.global_position = puddles[0].global_position if not puddles.is_empty() else player.global_position
	player.cure_poison()
	await _frames(3)
	_check(player.is_poisoned(), "touching one poisons the cat")
	player.cure_poison()
	arena.rank = Enemy.Rank.ULTRA
	n = await _eye("eye_venom", 44, 60.0, 70)
	_check(n.max_health == 5 and absf(n.ai.speed_scale - 1.5) < 0.01, "an ultra eye_venom (5 health) moves 50% faster")
	arena.rank = Enemy.Rank.NORMAL
	await _sweep()
	GameState.refill()


## A fungus at map column `x` on the floor (rooted afresh), the cat far off.
func _fungus(id: String, x: int) -> BestiaryEnemy:
	var f := await _solo(id, x, 70)
	for other in _all(id):
		if other != f:
			other.queue_free()
	f.rotation = 0.0
	f.ai._root()
	f.ai.state = FungusAI.State.GROW
	f.ai._timer = 0.0
	await _frames(1)
	return f


func _fungus_checks() -> void:
	_fresh_cat()
	_check(arena.current_type() == "fungus" and arena.enemies.size() == 6, "then the fungi, each on the floor, a wall and a ceiling")
	await _sweep()
	# Rooted to the floor, a wall (facing away from it) and a ceiling (upside
	# down), with their health bars upright.
	var e: Array = arena.enemies
	var ok := true
	for i in [0, 1]:
		ok = ok and absf(e[i].rotation) < 0.01
	ok = ok and absf(angle_difference(e[2].rotation, -PI / 2.0)) < 0.01 and absf(angle_difference(e[4].rotation, PI / 2.0)) < 0.01
	ok = ok and absf(angle_difference(e[3].rotation, PI)) < 0.01 and absf(angle_difference(e[5].rotation, PI)) < 0.01
	ok = ok and e.all(func(f: BestiaryEnemy) -> bool: return absf(f.health_bar.global_rotation) < 0.01 and f.velocity == Vector2.ZERO)
	_check(ok and absf(e[2].global_position.x - 24 * TILE) < 1.0 and absf(e[3].global_position.y - 23 * TILE) < 1.0,
			"fungi root to the floor, a wall or a ceiling, facing away from it (health bars upright)")
	_check(e[2].ai.middle().x < 24 * TILE - 8.0 and e[3].ai.middle().y > 23 * TILE + 8.0, "sticking out from the wall and down from the ceiling")
	# fungus_blood: touching it is like spikes, a heart and back to safe ground.
	var b := await _fungus("fungus_blood", 16)
	_check(b.max_health == 4 and b.contact_hitbox.is_hazard and b.contact_hitbox.active and not b.immune,
			"fungus_blood (4 health): its touch is a hazard")
	_put_cat(10)
	await _frames(20)
	player._invulnerable_timer = 0.0
	var hearts := GameState.hearts
	player.global_position = b.global_position
	await _frames(45)
	_check(absf(hearts - GameState.hearts - 1.0) < 0.01 and absf(player.global_position.x - (10 * TILE + 8)) < 12.0,
			"touching it costs a heart and sends the cat back to safe ground")
	# Walking into it, the cat's sent back to a spot clear of it (not into it again).
	_put_cat(10)
	await _frames(20)
	player._invulnerable_timer = 0.0
	hearts = GameState.hearts
	Input.action_press(&"move_right")
	for i in 60:
		await _frames(1)
		if GameState.hearts < hearts:
			break
	Input.action_release(&"move_right")
	await _frames(60 * 2)
	_check(absf(hearts - GameState.hearts - 1.0) < 0.01 and b.global_position.x - player.global_position.x > 16.0,
			"walking into it, the cat's sent back clear of it, not into it again")
	# Hit: it flinches shut for 0.5 s, still a hazard; it can be killed.
	_put_cat(10)
	b._on_hit_received(player.scratch_hitbox)
	await _frames(2)
	var flinch: bool = b.ai.state == FungusAI.State.FLINCH and b.contact_hitbox.active and b.health == 3
	await _frames(30)
	_check(flinch and b.ai.state == FungusAI.State.GROW, "hit, it flinches shut for 0.5 s (still a hazard)")
	for i in 3:
		b._on_hit_received(player.scratch_hitbox)
		await _frames(1)
	_check(b.dead and not b.contact_hitbox.active, "and it can be killed, clearing the way")
	# Elite: 6 health, throbbing 50% bigger every 3 s.
	arena.rank = Enemy.Rank.ELITE
	b = await _fungus("fungus_blood", 16)
	b.ai._throb_clock = 0.0
	var biggest := 1.0
	var glow := 0.0
	for i in 60 * 4:
		await _frames(1)
		biggest = maxf(biggest, b.ai.throb_size())
		glow = maxf(glow, b.ai.charge())
	_check(b.max_health == 6 and absf(biggest - 1.5) < 0.01 and glow > 0.9, "an elite fungus_blood (6 health) throbs 50% bigger every 3 s, glowing first")
	# Ultra: can't be killed; a hit makes a harmless stump for 1 s; pogo.
	arena.rank = Enemy.Rank.ULTRA
	b = await _fungus("fungus_blood", 16)
	b.ai._throb_clock = 0.0
	var hp := b.health
	b.hurtbox.receive_hit(player.scratch_hitbox)
	await _frames(2)
	var stump: bool = b.ai.is_stump() and not b.contact_hitbox.active and not b.sprite.visible and b.health == hp
	_put_cat(10)
	await _frames(20)
	player._invulnerable_timer = 0.0
	hearts = GameState.hearts
	player.global_position = b.global_position
	await _frames(10)
	var passed := GameState.hearts == hearts
	_put_cat(10)
	await _frames(55)
	_check(stump and passed and not b.ai.is_stump() and b.contact_hitbox.active and b.sprite.visible,
			"an ultra fungus_blood can't be killed: a hit makes it a harmless stump for 1 s")
	player.global_position = b.global_position + Vector2(0.0, -40.0)
	player.velocity = Vector2(0.0, 60.0)
	player._invulnerable_timer = 5.0
	Input.action_press(&"move_down")
	Input.action_press(&"attack")
	var pogo := false
	for i in 20:
		await _frames(1)
		Input.action_release(&"attack")
		if player.velocity.y < -player.pogo_velocity * 0.8:
			pogo = true
			break
	Input.action_release(&"move_down")
	_check(pogo and not b.dead, "and a downward scratch pogos off it")
	arena.rank = Enemy.Rank.NORMAL
	await _frames(30)
	# fungus_rot: harmless to touch; the cat within 3 tiles, it swells 0.5 s
	# and puffs a spore cloud.
	var r := await _fungus("fungus_rot", 16)
	_check(r.max_health == 3 and not r.contact_hitbox.active, "fungus_rot (3 health) is harmless to touch")
	player.global_position = Vector2(16 * TILE + 8 + 36, FLOOR_Y)
	player._invulnerable_timer = 5.0
	var swell_at := -1
	var cloud: SporeCloud = null
	for i in 60:
		await _frames(1)
		if swell_at < 0 and r.ai.state == FungusAI.State.SWELL:
			swell_at = i
		if cloud == null:
			for n in arena.get_children():
				if n is SporeCloud:
					cloud = n
	_check(swell_at >= 0 and swell_at <= 2 and cloud != null and r.ai.is_refilling(), "with the cat within 3 tiles it swells, then puffs a spore cloud")
	_check(cloud and absf(cloud.radius - 32.0) < 0.1 and absf(cloud.life - 3.0) < 0.01, "about 4 tiles across, lasting 3 s")
	# In the cloud: drowsy, 40% slower; no damage.
	hearts = GameState.hearts
	player.global_position = Vector2(16 * TILE - 12, FLOOR_Y)
	Input.action_press(&"move_right")
	await _frames(15)
	var vx := player.velocity.x
	var drowsy := player.is_drowsy()
	Input.action_release(&"move_right")
	_check(drowsy and absf(vx - player.run_speed * player.drowsy_slow) < 3.0 and GameState.hearts == hearts,
			"in it the cat is drowsy, 40%% slower (%.0f px/s), unhurt" % vx)
	player.global_position = Vector2(30 * TILE, FLOOR_Y - 48.0)
	await _frames(12)
	_check(not player.is_drowsy(), "and wakes up just after leaving it")
	# It refills for 4 s before it can puff again.
	_put_cat(18)
	player._invulnerable_timer = 9.0
	var again := -1
	for i in 60 * 5:
		await _frames(1)
		if again < 0 and r.ai.state == FungusAI.State.SWELL:
			again = i
	_check(again > 60 * 3 - 30, "it refills for 4 s before it puffs again (%.2f s more)" % (again / 60.0))
	# A hit sets it off too.
	r = await _fungus("fungus_rot", 16)
	r._on_hit_received(player.scratch_hitbox)
	await _frames(2)
	_check(r.ai.state == FungusAI.State.SWELL, "a hit sets it off too")
	await _sweep_clouds()
	# Elite: 5 health, a 5 s cloud. Ultra: 6 health, and no energy refill in it.
	arena.rank = Enemy.Rank.ELITE
	r = await _fungus("fungus_rot", 16)
	r.ai._puff()
	await _frames(1)
	var elite_life: float = _clouds()[0].life if _clouds().size() == 1 else 0.0
	await _sweep_clouds()
	arena.rank = Enemy.Rank.ULTRA
	r = await _fungus("fungus_rot", 16)
	r.ai._puff()
	await _frames(1)
	GameState.energy = 10.0
	player.global_position = Vector2(16 * TILE + 8, FLOOR_Y)
	player._invulnerable_timer = 9.0
	await _frames(60)
	var sick_in := GameState.is_sick() and GameState.energy < 10.5
	player.global_position = Vector2(30 * TILE, FLOOR_Y - 48.0)
	await _frames(20)
	_check(r.max_health == 6 and absf(elite_life - 5.0) < 0.01 and absf(_clouds()[0].life - 5.0) < 0.01 and sick_in
			and not GameState.is_sick() and GameState.energy > 10.0,
			"elite (5 health) and ultra (6) clouds last 5 s; an ultra's stops the cat's energy refilling while it's inside")
	arena.rank = Enemy.Rank.NORMAL
	await _sweep_clouds()
	GameState.refill()


func _clouds() -> Array:
	return arena.get_children().filter(func(n: Node) -> bool: return n is SporeCloud and not n.is_spent())


func _sweep_clouds() -> void:
	for n in arena.get_children():
		if n is SporeCloud:
			n.queue_free()
	await _frames(1)


## A jelly at map column `x` on the floor, the cat at `cat_x`.
func _jelly(id: String, x: int, cat_x: int) -> BestiaryEnemy:
	var j := await _solo(id, x, cat_x)
	j.ai._home = j.global_position
	j.ai.state = JellyAI.State.GROUND
	j.ai._clock = 0.0
	j.ai._timer = 0.0
	j.velocity = Vector2.ZERO
	player._invulnerable_timer = 9.0
	await _frames(1)
	return j


func _jelly_checks() -> void:
	_fresh_cat()
	_check(arena.current_type() == "jelly" and arena.enemies.size() == 2, "then the jellies")
	await _sweep()
	await _frames(30)
	_check(arena.enemies.all(func(j: BestiaryEnemy) -> bool: return not j.flying and absf(j.global_position.y - FLOOR_Y) < 24.0),
			"jellies keep to the ground")
	# jelly_frost hops slowly toward a cat within 6 tiles; half a heart on touch.
	var f := await _jelly("jelly_frost", 8, 13)
	var x0 := f.global_position.x
	var hopped := false
	for i in 150:
		await _frames(1)
		player._invulnerable_timer = 9.0
		hopped = hopped or f.ai.state == JellyAI.State.AIR
	_check(f.max_health == 4 and absf(f.contact_hitbox.heart_damage - 0.5) < 0.01 and hopped and f.global_position.x - x0 > 8.0,
			"jelly_frost (4 health, half a heart on touch) hops toward a cat within 6 tiles (%.0f px)" % (f.global_position.x - x0))
	f = await _jelly("jelly_frost", 8, 40)
	var far := 0.0
	for i in 150:
		await _frames(1)
		far = maxf(far, absf(f.global_position.x - f.ai._home.x))
	_check(far <= 40.0, "with the cat away, it hops about near home (%.0f px)" % far)
	# Every 5 s: frost creeps over it 0.5 s, then a spiky shell 2 s, not moving.
	f = await _jelly("jelly_frost", 8, 40)
	f.ai._clock = 2.45
	await _frames(15)
	var frosting: bool = f.ai.charge() > 0.2 and not f.ai.is_spiky()
	await _frames(20)
	var spiky: bool = f.ai.is_spiky()
	var x := f.global_position.x
	var still := true
	var spiky_frames := 0
	for i in 150:
		await _frames(1)
		if f.ai.is_spiky():
			spiky_frames += 1
			still = still and absf(f.global_position.x - x) < 0.5
	_check(frosting and spiky and still and absf(spiky_frames / 60.0 - 2.0) < 0.2,
			"every 5 s frost creeps over it for 0.5 s, then it's a spiky shell for 2 s (%.2f s), not moving" % (spiky_frames / 60.0))
	# Spiky: a scratch still lands, but the cat takes half a heart back;
	# specials don't.
	f = await _jelly("jelly_frost", 8, 13)
	f.ai._clock = 3.1
	await _frames(2)
	player._invulnerable_timer = 0.0
	var hearts := GameState.hearts
	f.hurtbox.receive_hit(player.scratch_hitbox)
	await _frames(1)
	var thorned := absf(hearts - GameState.hearts - 0.5) < 0.01 and f.health == 3
	player._invulnerable_timer = 0.0
	hearts = GameState.hearts
	f.hurtbox.receive_hit(player.spin_hitbox)
	await _frames(1)
	var special_ok := GameState.hearts == hearts and f.health < 3
	_check(f.ai.is_spiky() and thorned, "a scratch on the spiky shell lands, but the cat takes half a heart back")
	_check(special_ok, "a special doesn't get stung")
	_check(absf(f.contact_hitbox.heart_damage - 0.5) < 0.01, "touching the shell costs half a heart too")
	f.ai._clock = 0.5
	f.ai._thaw()
	f.health = f.max_health
	await _frames(1)
	player._invulnerable_timer = 0.0
	hearts = GameState.hearts
	var hp := f.health
	f.hurtbox.receive_hit(player.scratch_hitbox)
	await _frames(1)
	_check(GameState.hearts == hearts and f.health < hp, "thawed, scratches don't sting")
	# Elite: 6 health, spiky 3 s of 5. Ultra: 8 health, a heart of thorns,
	# and it shatters into shards when it thaws.
	arena.rank = Enemy.Rank.ELITE
	f = await _jelly("jelly_frost", 8, 40)
	f.ai._clock = 1.9
	await _frames(12)
	var elite_spiky: bool = f.ai.is_spiky()
	arena.rank = Enemy.Rank.ULTRA
	f = await _jelly("jelly_frost", 8, 13)
	f.ai._clock = 2.1
	await _frames(2)
	player._invulnerable_timer = 0.0
	GameState.refill()
	hearts = GameState.hearts
	f.hurtbox.receive_hit(player.scratch_hitbox)
	await _frames(1)
	var heart_back := absf(hearts - GameState.hearts - 1.0) < 0.01
	_check(f.max_health == 8 and elite_spiky and heart_back, "elite (6 health) is spiky 3 s of every 5; an ultra's thorns (8 health) cost a heart")
	f.ai._clock = 4.98
	await _frames(3)
	var shards := arena.get_children().filter(func(n: Node) -> bool: return n is IceShard)
	_check(not f.ai.is_spiky() and shards.size() == 8 and shards.all(func(s: IceShard) -> bool: return absf(s.heart_damage - 0.5) < 0.01),
			"and its shell shatters into ice shards when it thaws (%d, half a heart each)" % shards.size())
	await _frames(100)
	arena.rank = Enemy.Rank.NORMAL
	GameState.refill()
	# jelly_venom: its touch poisons; killed, it splits 2, then 2 each: 7.
	var v := await _jelly("jelly_venom", 12, 40)
	player.cure_poison()
	player._invulnerable_timer = 0.0
	player.global_position = v.global_position
	await _frames(3)
	_check(v.max_health == 3 and player.is_poisoned(), "jelly_venom (3 health): its touch poisons")
	player.cure_poison()
	_put_cat(40)
	player._invulnerable_timer = 9.0
	var counts := await _split_all(v)
	_check(counts == [1, 2, 4], "killed, it splits into 2, and those into 2 tiny ones that don't split: 7 in all (%s)" % str(counts))
	GameState.refill()
	arena.rank = Enemy.Rank.ELITE
	v = await _jelly("jelly_venom", 12, 40)
	var hp_elite := v.max_health
	counts = await _split_all(v)
	_check(hp_elite == 4 and counts == [1, 3, 9], "elite (4 health) splits into 3 each time: 13 in all (%s)" % str(counts))
	arena.rank = Enemy.Rank.ULTRA
	v = await _jelly("jelly_venom", 12, 40)
	await _sweep()
	var hp_ultra := v.max_health
	counts = await _split_all(v)
	var puddles := arena.get_children().filter(func(n: Node) -> bool: return n is VenomPuddle)
	_check(hp_ultra == 6 and counts == [1, 3, 9] and puddles.size() == 9 and puddles.all(func(p: VenomPuddle) -> bool: return absf(p.life - 2.0) < 0.01),
			"ultra (6 health, into 3): its tiny ones leave a 2 s poison puddle when they pop (%d)" % puddles.size())
	arena.rank = Enemy.Rank.NORMAL
	await _sweep()
	player.cure_poison()
	GameState.refill()


## Kills a jelly_venom and then every split it makes, generation by
## generation. How many there were of each: the first, its splits, theirs.
## Splits checked on the way: half size and 2 health, then smaller and 1
## health, faster, briefly out of reach.
func _split_all(first: BestiaryEnemy) -> Array:
	var counts := [1]
	var gen := [first]
	var first_speed: float = first.ai._speed
	for g in [1, 2]:
		for j in gen:
			await _kill(j)
		await _frames(3)
		var next := _all("jelly_venom").filter(func(j: BestiaryEnemy) -> bool: return j.ai.generation == g)
		var ok := next.all(func(j: BestiaryEnemy) -> bool:
				return (j.max_health == [0, 2, 1][g] and absf(j.size_scale - JellyAI.VENOM.size[g]) < 0.01
						and j.hurtbox.invulnerable and j.ai._speed > first_speed))
		if not ok:
			_check(false, "split generation %d: sized %s, %s health, out of reach a moment, faster" % [g, JellyAI.VENOM.size[g], [0, 2, 1][g]])
		counts.append(next.size())
		await _frames(30)
		gen = next
	for j in gen:
		await _kill(j)
	await _frames(5)
	if not _all("jelly_venom").is_empty():
		counts.append(_all("jelly_venom").size())
	return counts


## An imp at map column `x`, `up` px over the floor, the cat at `cat_x`.
func _imp(id: String, x: int, up: float, cat_x: int) -> BestiaryEnemy:
	var m := await _solo(id, x, cat_x)
	m.global_position = Vector2(x * TILE + 8, FLOOR_Y - up)
	m.ai._home = m.global_position
	m.ai._target = m.global_position
	m.ai.state = ImpAI.State.FLIT if id == "imp_ember" else ImpAI.State.IDLE
	m.ai._rearm = 0.0
	m.velocity = Vector2.ZERO
	for d in m.ai.decoys:
		if is_instance_valid(d):
			d.global_position = m.global_position + Vector2(randf_range(-24.0, 24.0), -8.0)
	player._invulnerable_timer = 9.0
	await _frames(1)
	return m


func _imp_checks() -> void:
	_fresh_cat()
	_check(arena.current_type() == "imp" and arena.enemies.size() == 2, "then the imps")
	await _sweep()
	# imp_ember flits about near home.
	var m := await _imp("imp_ember", 12, 64.0, 70)
	var moved := 0.0
	var turns := 0
	var furthest := 0.0
	var last := m.global_position
	var last_v := Vector2.ZERO
	for i in 180:
		await _frames(1)
		moved += m.global_position.distance_to(last)
		last = m.global_position
		if absf(m.velocity.x) > 10.0:
			if last_v.x != 0.0 and signf(m.velocity.x) != signf(last_v.x):
				turns += 1  # darting back the other way
			last_v = m.velocity
		furthest = maxf(furthest, m.global_position.distance_to(m.ai._home))
	_check(m.max_health == 3 and not m.contact_hitbox.active and moved > 40.0 and turns >= 3 and furthest < 48.0,
			"imp_ember (3 health, harmless to touch) flits about near home (%.0f px, %d turns, within %.0f px)" % [moved, turns, furthest])
	# The cat in view within 8 tiles: it dives and snatches 25 energy (no
	# damage); no refill for 4 s; it flees with it.
	m = await _imp("imp_ember", 12, 64.0, 16)
	GameState.refill()
	var hearts := GameState.hearts
	var energy := GameState.energy
	var states := {}
	for i in 90:
		player.velocity = Vector2.ZERO
		await _frames(1)
		states[m.ai.state] = true
		if m.ai.state == ImpAI.State.FLEE:
			break
	_check(states.has(ImpAI.State.WIND) and states.has(ImpAI.State.DIVE) and m.ai.state == ImpAI.State.FLEE,
			"with the cat in view within 8 tiles it winds up and dives")
	_check(absf(energy - GameState.energy - 25.0) < 0.5 and GameState.hearts == hearts and GameState.is_sick()
			and absf(m.ai.carrying() - 25.0) < 0.5, "reaching the cat it snatches 25 energy (no damage), and the cat's energy won't refill")
	await _frames(60 * 3)
	var still_sick := GameState.is_sick()
	_check(still_sick and absf(energy - 25.0 - GameState.energy) < 0.5, "for 4 s")
	# Killed within 4 s: it drops the energy as an orb to pick up.
	await _kill(m)
	await _frames(2)
	var orbs := arena.get_children().filter(func(n: Node) -> bool: return n is EnergyOrb)
	_check(orbs.size() == 1 and absf(orbs[0].amount - 25.0) < 0.5, "killed within 4 s, it drops the energy as an orb")
	if orbs.size() == 1:
		var before := GameState.energy
		await _frames(60)
		player.global_position = orbs[0].global_position + Vector2(0.0, 8.0)
		await _frames(3)
		_check(GameState.energy - before > 24.0, "picking it up gives the energy back")
	# Not killed in time: the energy's gone, and it comes back for more.
	await _sweep()
	m = await _imp("imp_ember", 12, 64.0, 16)
	GameState.refill()
	var came_back := false
	var spent := false
	var phase := 0
	for i in 60 * 12:
		player.velocity = Vector2.ZERO
		_put_cat_keep(16)
		await _frames(1)
		if phase == 0 and m.ai.state == ImpAI.State.FLEE:
			phase = 1
		elif phase == 1 and m.ai.state != ImpAI.State.FLEE:
			spent = m.ai.carrying() == 0.0
			phase = 2
		elif phase == 2 and m.ai.state == ImpAI.State.WIND:
			came_back = true
			break
	_check(spent and came_back, "not killed in time, the energy's gone, and it comes back for more")
	# A cat with no energy to take: it bites instead (1 heart).
	m = await _imp("imp_ember", 12, 64.0, 16)
	GameState.refill()
	GameState.energy = 0.0
	GameState.sick_time = 5.0
	player._invulnerable_timer = 0.0
	hearts = GameState.hearts
	for i in 90:
		player.velocity = Vector2.ZERO
		await _frames(1)
		if GameState.hearts < hearts:
			break
	_check(absf(hearts - GameState.hearts - 1.0) < 0.01 and m.ai.carrying() == 0.0, "with no energy to take, the dive bites (1 heart)")
	GameState.refill()
	# Elite flees 50% faster (4 health); ultra (6 health) flings fireballs as it flees.
	var speeds := []
	for rank in [Enemy.Rank.NORMAL, Enemy.Rank.ELITE]:
		arena.rank = rank
		m = await _imp("imp_ember", 30, 96.0, 26)
		m.ai._carried = 25.0
		m.ai._carry_time = 4.0
		m.ai.state = ImpAI.State.FLEE
		await _frames(40)
		speeds.append(m.velocity.length())
	_check(m.max_health == 4 and absf(speeds[0] - 90.0) < 5.0 and absf(speeds[1] - 135.0) < 6.0,
			"an elite imp_ember (4 health) flees 50%% faster (%.0f vs %.0f px/s)" % [speeds[1], speeds[0]])
	arena.rank = Enemy.Rank.ULTRA
	m = await _imp("imp_ember", 30, 96.0, 26)
	m.ai._carried = 25.0
	m.ai._carry_time = 4.0
	m.ai.state = ImpAI.State.FLEE
	await _frames(60)
	var fire := arena.get_children().filter(func(n: Node) -> bool: return n is ImpShot and n.fire and not n.harmless)
	_check(m.max_health == 6 and fire.size() >= 1, "an ultra (6 health) flings fireballs back at the cat as it flees (%d)" % fire.size())
	arena.rank = Enemy.Rank.NORMAL
	await _sweep()
	GameState.refill()
	# imp_void: hovers 3 to 5 tiles from the cat and above it, throwing a
	# spark every 2 s (half a heart).
	var w := await _imp("imp_void", 12, 64.0, 18)
	var gaps := []
	var seen_sparks := {}
	for i in 60 * 4:
		_put_cat_keep(18)
		if i == 120:
			# (Settled on the side it's on: no switching sides, crossing over
			# the cat, while measuring.)
			var side := signf(w.global_position.x - player.global_position.x)
			w.ai._side = side
			w.ai._target = Vector2(side * 64.0, -36.0)
			w.ai._retarget = 99.0
		await _frames(1)
		if i > 180:
			gaps.append(Vector2(absf(w.global_position.x - player.global_position.x), player.global_position.y - w.global_position.y))
		for n in arena.get_children():
			if n is ImpShot and not n.harmless:
				seen_sparks[n] = true
	var sparks := seen_sparks.size()
	var near_ok := gaps.all(func(g: Vector2) -> bool: return g.x > 28.0 and g.x < 100.0 and g.y > 8.0)
	# The spots it picks: 3 to 5 tiles to one side, 1.5 to 3 above.
	var spots_ok := true
	for i in 50:
		w.ai._retarget = 0.0
		w.ai._hover_near(player, 0.0)
		var t: Vector2 = w.ai._target
		spots_ok = spots_ok and absf(t.x) >= 48.0 and absf(t.x) <= 80.0 and t.y <= -24.0 and t.y >= -48.0
	_check(w.max_health == 3 and w.ai.state == ImpAI.State.HOVER and near_ok and spots_ok and sparks >= 1,
			"imp_void (3 health) hovers 3 to 5 tiles from the cat, above it, throwing void sparks (%d)" % sparks)
	var shot := ImpShot.new()
	_check(absf(shot.heart_damage - 0.5) < 0.01 and not w.contact_hitbox.active, "half a heart each; harmless to touch")
	shot.free()
	# Every 6 s it splits off a decoy, keeping 1 at most.
	w.ai._decoy_cd = 0.05
	await _frames(6)
	var decoy: BestiaryEnemy = w.ai.decoys[0] if w.ai.decoys.size() == 1 else null
	_check(decoy != null and decoy.ai.is_decoy and decoy.max_health == 1 and decoy.creature_id == "imp_void" and decoy.ai.real == w,
			"every 6 s it splits off a decoy, an identical imp_void")
	w.ai._decoy_cd = 0.05
	await _frames(6)
	_check(w.ai.decoys.size() == 1, "keeping at most 1")
	if decoy:
		# The decoy throws too, but its sparks are harmless.
		decoy.ai._throw_cd = 0.01
		await _frames(2)
		var fakes := arena.get_children().filter(func(n: Node) -> bool: return n is ImpShot and n.harmless and not n.active)
		_check(fakes.size() >= 1, "the decoy moves and throws too, but its sparks do nothing")
		# The tells: blinks a beat apart, the decoy's shimmer, the real one's shadow.
		var first := {"real": -1, "decoy": -1}
		var was := {"real": true, "decoy": true}  # (only blinks that start while watching count)
		var shimmer := 0.0
		var real_shimmer := 0.0
		for i in 60 * 3:
			_put_cat_keep(18)
			await _frames(1)
			var now := {"real": w.ai.is_blinking(), "decoy": decoy.ai.is_blinking()}
			for k in now:
				if first[k] < 0 and now[k] and not was[k]:
					first[k] = i
			was = now
			shimmer = maxf(shimmer, decoy._flash_material.get_shader_parameter(&"shimmer"))
			real_shimmer = maxf(real_shimmer, w._flash_material.get_shader_parameter(&"shimmer"))
		var lag: int = (first.real - first.decoy + 150) % 150
		_check(first.real >= 0 and first.decoy >= 0 and lag >= 13 and lag <= 17, "the real one blinks a beat after its decoys (%d frames)" % lag)
		_check(shimmer > 0.5 and real_shimmer == 0.0, "decoys shimmer now and then; the real one doesn't")
		_check(w.ai.has_shadow() and not decoy.ai.has_shadow(), "only the real one casts a shadow")
		# One hit pops a decoy.
		await _kill(decoy)
		await _frames(30)
		_check(not is_instance_valid(decoy) or decoy.dead, "one hit pops a decoy")
	# Elite: 4 health and 2 decoys from the start, splitting off more to keep 2.
	arena.rank = Enemy.Rank.ELITE
	w = await _imp("imp_void", 12, 64.0, 18)
	await _frames(2)
	var start: int = w.ai.decoys.size()
	await _kill(w.ai.decoys[0])
	await _frames(2)
	var left: int = w.ai.decoys.filter(func(d) -> bool: return is_instance_valid(d) and not d.dead).size()
	w.ai.state = ImpAI.State.HOVER
	w.ai._decoy_cd = 0.05
	await _frames(6)
	_check(w.max_health == 4 and start == 2 and left == 1 and w.ai.decoys.size() == 2,
			"an elite imp_void (4 health) starts with 2 decoys, and splits off more to keep 2")
	# The real one dies: its decoys all pop.
	var mine: Array = w.ai.decoys.duplicate()
	await _kill(w)
	await _frames(2)
	_check(mine.all(func(d) -> bool: return not is_instance_valid(d) or d.dead), "killing the real one pops its decoys")
	# Ultra: 5 health, 3 decoys; hit, it swaps places with one.
	arena.rank = Enemy.Rank.ULTRA
	w = await _imp("imp_void", 12, 64.0, 18)
	await _frames(2)
	var spots := {}
	for d in w.ai.decoys:
		spots[d] = d.global_position
	var was := w.global_position
	w._on_hit_received(player.scratch_hitbox)
	await _frames(1)
	var swapped := false
	for d in spots:
		if is_instance_valid(d) and w.global_position.distance_to(spots[d]) < 6.0 and d.global_position.distance_to(was) < 6.0:
			swapped = true
	_check(w.max_health == 5 and spots.size() == 3 and swapped, "an ultra (5 health, 3 decoys) swaps places with a decoy when hit")
	arena.rank = Enemy.Rank.NORMAL
	await _sweep()
	GameState.refill()


## The cat free of anything an earlier section left on it (poison, a
## curse, drowsiness, sickness), so a section stands alone.
func _fresh_cat() -> void:
	player.cure_poison()
	player.cure_curse()
	player._drowsy_time = 0.0
	GameState.sick_time = 0.0
	GameState.refill()


## The cat at map column `x` on the floor, keeping its energy and the like
## (unlike _put_cat).
func _put_cat_keep(x: int) -> void:
	player.global_position = Vector2(x * TILE + 8, FLOOR_Y)
	player.velocity = Vector2.ZERO
	player._invulnerable_timer = maxf(player._invulnerable_timer, 1.0)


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
