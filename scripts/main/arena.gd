extends Node2D
## Local duel. The camera never follows either cat. All positions are viewport pixels.
enum Phase { JOIN, COUNTDOWN, FIGHT, PAUSED, RESULT }
const ROOMS := ["rooftop", "barn", "alley"]
const NAMES := ["SAM", "ROSIE"]
const COLORS := [Color("ffad61"), Color("84dfff")]
const POWERS := [&"double_jump", &"wall_jump", &"pounce_slam", &"reach"]
const LABELS := ["Double Jump", "Wall Jump", "Pounce Slam", "Long Scratch"]
const SPOTS := [Vector2(320, 262), Vector2(104,134), Vector2(536,134), Vector2(320,134)]
const FONT := preload("res://assets/fonts/PressStart2P.ttf")
const CAT := preload("res://scenes/player/player.tscn")
const INK := Color("121529")
const GOLD := Color("ffe08b")
const KEYBOARD := -1
var phase := Phase.JOIN
var devices: Array[int] = []
var cats: Array[Player] = []
var board: Node2D
var overlay := Node2D.new()
var timer := 0.0
var clock := 0.0
var spawn_in := 0.0
var drop := -1
var spot := Vector2.ZERO
var buff := [-1, -1]
var remaining := [0.0, 0.0]
var zone := ""
var result := ""


func _ready() -> void:
	overlay.z_index = 100
	overlay.draw.connect(_paint)
	add_child(overlay)
	Input.joy_connection_changed.connect(_connection)


func _connection(device: int, connected: bool) -> void:
	if connected or device not in devices:
		return
	_clear_board()
	devices.erase(device)
	phase = Phase.JOIN


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if phase == Phase.JOIN and Rect2(239,315,162,43).has_point(event.position):
			get_tree().change_scene_to_file("res://scenes/main/title.tscn")
		return
	if not (event is InputEventJoypadButton or event is InputEventKey or event is InputEventJoypadMotion):
		return
	get_viewport().set_input_as_handled()
	var device := KEYBOARD if event is InputEventKey else event.device
	var ok := Bindings.pressed(event, "nav_ok")
	var back := Bindings.pressed(event, "nav_back")
	if phase == Phase.JOIN:
		if back:
			get_tree().change_scene_to_file("res://scenes/main/title.tscn")
		elif ok:
			_join(device)
	elif phase == Phase.FIGHT:
		if event.is_action_pressed("pause"):
			board.process_mode = PROCESS_MODE_DISABLED
			phase = Phase.PAUSED
	elif phase in [Phase.RESULT, Phase.PAUSED]:
		if phase == Phase.PAUSED and event is InputEventJoypadButton and event.is_action_pressed("pause"):
			phase = Phase.FIGHT
			board.process_mode = PROCESS_MODE_INHERIT
		elif back:
			get_tree().change_scene_to_file("res://scenes/main/title.tscn")
		elif ok and device in devices:
			if phase == Phase.RESULT:
				_start_round()
			else:
				phase = Phase.FIGHT
				board.process_mode = PROCESS_MODE_INHERIT


func _join(device: int) -> void:
	if device in devices or devices.size() >= 2:
		return
	devices.append(device)
	if devices.size() == 2:
		_start_round()


func _exit_tree() -> void:
	_release_actions()


func _release_actions() -> void:
	for cat in cats:
		for action: StringName in cat.input_actions.values():
			if InputMap.has_action(action):
				InputMap.erase_action(action)


func _clear_board() -> void:
	_release_actions()
	cats.clear()
	if board != null:
		remove_child(board)
		board.queue_free()
		board = null


func _start_round() -> void:
	_clear_board()
	board = Node2D.new()
	add_child(board)
	zone = ROOMS.pick_random()
	var room := (load("res://scenes/rooms/duel_%s.tscn" % zone) as PackedScene).instantiate() as Room
	# 23 rows cover 368 px. Crop four pixels of each solid outer border.
	room.position.y = -4
	board.add_child(room)
	for i in 2:
		var cat := CAT.instantiate() as Player
		cat.fixed_coat = i
		cat.stats = GameState.get_script().new()
		cat.stats.max_hearts = 9
		cat.stats.hearts = 9
		cat.add_child(cat.stats)
		_bind(cat, devices[i], i)
		cat.position = Vector2(88 if i == 0 else 552, 348)
		cat.facing = 1 if i == 0 else -1
		board.add_child(cat)
		cat.camera.enabled = false
		cat.camera.process_mode = PROCESS_MODE_DISABLED
		cat.hurtbox.collision_layer = 16 | (1 << (20 + i))
		for hit: Hitbox in [cat.scratch_hitbox, cat.spin_hitbox, cat.dash_attack_hitbox, cat.pounce_hitbox, cat.slam_hitbox]:
			hit.collision_mask = 1 << (21 - i)
			hit.heart_damage = 0.5 if hit == cat.scratch_hitbox else 1.0
		cats.append(cat)
		_clear_buff(i)
	board.process_mode = PROCESS_MODE_DISABLED
	drop = -1
	spawn_in = randf_range(15,20)
	timer = 3.0
	phase = Phase.COUNTDOWN


## Copy current bindings with a device filter. One keyboard is one input source.
func _bind(cat: Player, device: int, index: int) -> void:
	for action: StringName in Bindings.CHARACTER:
		var id := StringName("duel_%d_%s" % [index, action])
		cat.input_actions[action] = id
		InputMap.add_action(id, InputMap.action_get_deadzone(action))
		for original in InputMap.action_get_events(action):
			if (original is InputEventKey) != (device == KEYBOARD):
				continue
			var copy := original.duplicate() as InputEvent
			if device != KEYBOARD:
				copy.device = device
			InputMap.action_add_event(id, copy)


func _clear_buff(i: int) -> void:
	var stats := cats[i].stats
	stats.clear_abilities()
	stats.unlock_ability(GameState.DASH)
	stats.set_scratch_range_modifier(&"duel", 0.0)
	remaining[i] = 0.0
	buff[i] = -1


func _collect(i: int) -> void:
	_clear_buff(i)
	buff[i] = drop
	remaining[i] = 15.0
	if POWERS[drop] == &"reach":
		cats[i].stats.set_scratch_range_modifier(&"duel", 0.5)
	else:
		cats[i].stats.unlock_ability(POWERS[drop])
	drop = -1


func _physics_process(delta: float) -> void:
	clock += delta
	overlay.queue_redraw()
	if phase == Phase.COUNTDOWN:
		timer -= delta
		if timer <= 0:
			board.process_mode = PROCESS_MODE_INHERIT
			phase = Phase.FIGHT
		return
	if phase != Phase.FIGHT:
		return
	if cats[0].stats.hearts <= 0 or cats[1].stats.hearts <= 0:
		result = "DRAW" if cats[0].stats.hearts == cats[1].stats.hearts else NAMES[int(cats[0].stats.hearts <= 0)] + " WINS"
		board.process_mode = PROCESS_MODE_DISABLED
		phase = Phase.RESULT
		return
	for i in 2:
		if buff[i] >= 0:
			remaining[i] -= delta
			if remaining[i] <= 0:
				_clear_buff(i)
	spawn_in -= delta
	if spawn_in <= 0:
		spawn_in = randf_range(15,20)
		drop = randi_range(0, POWERS.size() - 1)
		spot = SPOTS.pick_random()
	if drop >= 0:
		var d0 := (cats[0].position - Vector2(0,9)).distance_to(spot)
		var d1 := (cats[1].position - Vector2(0,9)).distance_to(spot)
		if minf(d0,d1) < 24:
			_collect(randi_range(0,1) if d0 == d1 else int(d1 < d0))


func _label(line: String, x: float, y: float, px := 8, color := Color.WHITE) -> void:
	var at := Vector2(x - FONT.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x / 2, y).round()
	overlay.draw_string(FONT, at + Vector2(1,2), line, HORIZONTAL_ALIGNMENT_LEFT,-1,px,INK)
	overlay.draw_string(FONT, at, line, HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)


func _paint() -> void:
	if phase == Phase.JOIN:
		overlay.draw_rect(Rect2(0,0,640,360), INK)
		_label("ARENA",320,52,24,GOLD)
		_label("Press OK on two different controllers",320,78)
		for i in 2:
			var x := 182 + i * 276
			var ready := i < devices.size()
			var box := Rect2(x-118,101,236,178)
			overlay.draw_rect(box, Color("25304a"))
			overlay.draw_rect(box, COLORS[i] if ready else Color("44516e"),false,3)
			var frames: SpriteFrames = GameState.COATS[i]
			var tex := frames.get_frame_texture(&"idle",int(clock*6) % frames.get_frame_count(&"idle"))
			overlay.draw_texture_rect(tex,Rect2(x-80,92,-160 if i==0 else 160,128),false)
			_label(NAMES[i],x,224,16,COLORS[i])
			var status := "Waiting for P%d" % (i+1)
			if ready:
				status = "Ready  /  " + ("Keyboard" if devices[i]==KEYBOARD else "Pad %d" % (devices[i]+1))
			_label(status,x,256,8,GOLD if ready else Color.WHITE)
		_label("First to join plays Sam. A keyboard can fill one slot.",320,308)
		overlay.draw_rect(Rect2(241,318,158,34),Color("303d5b"))
		_label("B / Esc   Back",320,339,8,GOLD)
		return
	overlay.draw_rect(Rect2(0,0,640,36),Color("111529ee"))
	for i in 2:
		var x := 12 + 416*i
		_label(NAMES[i],x+23,15,8,COLORS[i])
		for n in 9:
			var at := Vector2(x+54+n*17,5)
			var fill := clampf(cats[i].stats.hearts-n,0,1)
			for y in 6:
				var width: int = [10,14,14,10,6,2][y]
				var start := at+Vector2((14-width)/2,y*2)
				overlay.draw_rect(Rect2(start,Vector2(width,2)),Color("583448"))
				overlay.draw_rect(Rect2(start,Vector2(width*fill,2)),Color("ff596e"))
			overlay.draw_rect(Rect2(at+Vector2(6,0),Vector2(2,2)),INK)
		overlay.draw_rect(Rect2(x,23,202,5), Color("394760"))
		overlay.draw_rect(Rect2(x,23,202*cats[i].stats.energy/cats[i].stats.max_energy,5),COLORS[i])
		if buff[i]>=0:
			_label("%s  %ds" % [LABELS[buff[i]],ceili(remaining[i])],x+101,47,8,GOLD)
	_label(zone.to_upper(),320,21,8,GOLD)
	if drop >= 0:
		var center := spot+Vector2(0,roundf(3*sin(clock*4)))
		overlay.draw_circle(center,12,INK)
		overlay.draw_arc(center,11,0,TAU,16,GOLD,2)
		_label("+",center.x,center.y+6,16,GOLD)
		_label(LABELS[drop],center.x,center.y-17,8,GOLD)
	if phase != Phase.FIGHT:
		overlay.draw_rect(Rect2(0,134,640,88),Color("111529ec"))
		if phase == Phase.COUNTDOWN:
			_label(str(ceili(timer)),320,190,28,GOLD)
		else:
			_label(result if phase == Phase.RESULT else "PAUSED",320,172,20,GOLD)
			_label("OK   %s       Back   Title" % ("Rematch" if phase==Phase.RESULT else "Resume"),320,203)
