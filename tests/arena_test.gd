extends Node

var failures := 0


func check(ok: bool, label: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + label)
	if not ok:
		failures += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func press(device: int, button: JoyButton, count := 3) -> void:
	for down in [true,false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.device = device
		e.pressed = down
		Input.parse_input_event(e)
		await frames(count if down else 2)


func _ready() -> void:
	var before := GameState.snapshot()
	var arena = load("res://scenes/main/arena.tscn").instantiate()
	add_child(arena)
	for zone in arena.ROOMS:
		var room := load("res://scenes/rooms/duel_%s.tscn" % zone).instantiate() as Room
		check(room.size_tiles == Vector2i(40,23) and room.find_children("*","Spikes",true,false).size() == 4, zone + " is one viewport with four hazards")
		room.free()
	await frames(5)
	await press(4,JOY_BUTTON_A)
	await press(4,JOY_BUTTON_A)
	check(arena.devices == [4], "one controller cannot join twice")
	await press(2,JOY_BUTTON_A)
	check(arena.devices == [4,2], "join order determines Sam and Rosie")
	await frames(195)
	var a: Player = arena.cats[0]
	var b: Player = arena.cats[1]
	check(not a.camera.enabled and not b.camera.enabled and a.fixed_coat == 0 and b.fixed_coat == 1, "fixed screen and distinct cats")
	check(a.stats.hearts == 9 and b.stats.hearts == 9 and a.stats._abilities.keys() == [GameState.DASH], "nine hearts and only Dash")
	await press(4,JOY_BUTTON_DPAD_RIGHT,15)
	check(a.position.x > 100 and b.position.x == 552,"controller 4 moves only Sam")
	a.place_at(Vector2(300,348))
	b.place_at(Vector2(334,348))
	await frames(6)
	await press(4,JOY_BUTTON_X)
	await frames(12)
	check(b.stats.hearts == 8.5 and a.stats.hearts == 9,"scratch costs half a heart with no self hit")
	await frames(100)
	b.place_at(Vector2(324,348))
	await frames(5)
	await press(2,JOY_BUTTON_Y)
	await frames(5)
	check(a.stats.hearts == 8 and b.stats.hearts == 8.5 and b.stats.energy < a.stats.energy,"special costs one heart and uses only Rosie's energy")
	await frames(100)
	arena.spawn_in = 0
	await frames(2)
	check(arena.drop >= 0 and arena.spawn_in > 14.9 and arena.spawn_in <= 20,"random drop and 15-20 second interval")
	arena.drop = 0
	a.place_at(arena.spot)
	await frames(3)
	check(a.stats.has_ability(GameState.DOUBLE_JUMP) and not b.stats.has_ability(GameState.DOUBLE_JUMP),"only the collector gets the upgrade")
	await press(2,JOY_BUTTON_START)
	var left: float = arena.remaining[0]
	await frames(30)
	check(arena.phase == arena.Phase.PAUSED and arena.remaining[0] == left,"pause holds upgrade timer")
	await press(2,JOY_BUTTON_A)
	await frames(875)
	check(a.stats.has_ability(GameState.DOUBLE_JUMP),"upgrade remains before 15 seconds")
	await frames(35)
	check(not a.stats.has_ability(GameState.DOUBLE_JUMP) and a.stats.has_ability(GameState.DASH),"upgrade expires leaving Dash")
	b.stats.damage(9)
	await frames(4)
	check(arena.result == "SAM WINS","knockout ends the duel")
	await press(4,JOY_BUTTON_A)
	check(arena.cats[1].stats.hearts == 9 and arena.devices == [4,2],"rematch restores health with the same seats")
	arena._connection(4, false)
	check(arena.phase == arena.Phase.JOIN and arena.devices == [2], "disconnect returns to join screen")
	arena._join(-1)
	await frames(190)
	check(arena.cats[1].fixed_coat == 1 and arena.cats[0].stats.energy == 50, "keyboard can join a gamepad")
	arena.queue_free()
	await frames(3)
	check(not InputMap.has_action("duel_0_attack") and before == GameState.snapshot(),"no arena bindings or campaign changes left behind")
	get_tree().quit(int(failures > 0))
