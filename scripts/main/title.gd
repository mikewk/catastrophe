class_name TitleScreen
extends Control
## The opening menu: the Catastrophe logo over shots of the early zones
## (crossfading from one to the next), and the options (a MenuList: up /
## down on the stick, D-pad, arrows or W / S choose, A / Enter / Space or a
## click picks).
##
## - Continue (once there's a saved game): picks one to go on with (SlotMenu,
##   the last played first), starting in the last cat bed rested in.
## - New Game: straight into slot 1 while there are no saved games, or else
##   picks a slot to start in (SlotMenu); then the story's introduction. The
##   debug controls work as ever, but LB / RB and F4 don't switch test rooms:
##   the world isn't one of them.
## - Arena opens local multiplayer. Testing holds both developer modes.
## - Test Rooms: the AI arena with every ability, the test rooms a press of
##   F4 / RB away.

## Picking an option that starts the game: the room it starts in.
signal started(room_path: String)

const GAME := "res://scenes/main/game.tscn"
const TEST_ROOM := "res://scenes/rooms/test_arena.tscn"
const SHOTS := [
	preload("res://assets/ui/title/bg_alley.png"),
	preload("res://assets/ui/title/bg_basement.png"),
	preload("res://assets/ui/title/bg_sewer.png"),
]
const LOGO := preload("res://assets/ui/title/logo.png")
const LOGO_GLOW := preload("res://assets/ui/title/logo_glow.png")
const LOGO_CRACKS := preload("res://assets/ui/title/logo_cracks.png")
const LOGO_SCALE := 2
const LOGO_TOP := 34.0
## Each shot shows this long, then fades into the next.
const SHOT_TIME := 7.0
const FADE_TIME := 1.5
const MENU_TOP := 214.0
const MENU_GAP := 28.0
## Closer together, with Continue there too.
const MENU_GAP_FULL := 22.0

## Off (for tests), picking an option only emits `started`.
@export var change_scene := true

var menu: MenuList
## The menu's entries; Difficulty shows the setting ("Difficulty: Easy") and
## picking it (or left / right on it) steps to the next.
var entries: Array[String] = ["New Game", "Arena", "Testing", "Difficulty", "Options"]
var testing := MenuList.new(["Test World", "Test Rooms", "Back"], 16, 34)
var slots := SlotMenu.new()
var options := OptionsMenu.new()
## The version number under the logo's right end ("v0.1.00": the project's
## application/config/version, bumped by tools/export_web.sh each build).
var version_label: PixelText
## True once an option's been picked and the screen is fading out.
var leaving := false
## The world a new game's to be in.
var _world := WorldData.STORY
var _shots: Array[TextureRect] = []
var _shot := 0
var _shot_clock := 0.0
var _glow: TextureRect
var _cracks: TextureRect
var _motes: TitleMotes
var _fade: ColorRect
var _time := 0.0


func _ready() -> void:
	WorldData.use(WorldData.STORY)  # (it may have been left in the test world)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# The shots, in a layer of their own under everything else.
	var shots := Control.new()
	shots.name = "Shots"
	shots.set_anchors_preset(Control.PRESET_FULL_RECT)
	shots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shots)
	for tex: Texture2D in SHOTS:
		var shot := TextureRect.new()
		shot.texture = tex
		shot.set_anchors_preset(Control.PRESET_FULL_RECT)
		shot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shot.modulate.a = 0.0
		shots.add_child(shot)
		_shots.append(shot)
	_shots[0].modulate.a = 1.0
	# Darkened, so the logo and the menu stand out.
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.02, 0.08, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	# The logo: its glow, the letters, the cracks' light, and void motes.
	var logo_at := Vector2(roundf((size_or_viewport().x - LOGO.get_width() * LOGO_SCALE) / 2.0), LOGO_TOP)
	_glow = _logo_layer(LOGO_GLOW, logo_at)
	_logo_layer(LOGO, logo_at)
	_cracks = _logo_layer(LOGO_CRACKS, logo_at)
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	version_label = PixelText.new("v" + version if version != "" else "")
	add_child(version_label)
	var logo_right := logo_at.x + LOGO.get_width() * LOGO_SCALE
	version_label.position = Vector2(logo_right - version_label.size.x - 40.0, LOGO_TOP + LOGO.get_height() * LOGO_SCALE - 26.0).round()
	_motes = TitleMotes.new()
	_motes.area = Rect2(logo_at + Vector2(LOGO.get_width() * 0.42, 12.0) * LOGO_SCALE,
			Vector2(LOGO.get_width() * 0.55, LOGO.get_height() - 24.0) * LOGO_SCALE)
	add_child(_motes)
	# The menu.
	if not Saves.used_slots().is_empty():
		entries.push_front("Continue")
	menu = MenuList.new(entries, 16, MENU_GAP if entries.size() < 6 else MENU_GAP_FULL)
	add_child(menu)
	add_child(testing)
	testing.position = Vector2(roundf((size_or_viewport().x - testing.size.x) / 2.0), MENU_TOP)
	testing.hide()
	testing.chosen.connect(_testing_chosen)
	add_child(options)
	add_child(slots)
	slots.picked.connect(func(slot: int, resume: bool) -> void: _start(WorldData.START[_world], false, slot, resume))
	menu.position = Vector2(roundf((size_or_viewport().x - menu.size.x) / 2.0), MENU_TOP)
	menu.chosen.connect(func(_i: int) -> void: choose())
	_show_difficulty()
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)


func size_or_viewport() -> Vector2:
	return get_viewport_rect().size


func _logo_layer(tex: Texture2D, at: Vector2) -> TextureRect:
	var layer := TextureRect.new()
	layer.texture = tex
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.size = tex.get_size() * LOGO_SCALE
	layer.position = at
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	return layer


func _process(delta: float) -> void:
	_time += delta
	# The void pulses; the cracks' light flickers.
	_glow.modulate.a = 0.75 + 0.25 * sin(_time * 2.0)
	var flicker := 0.85 + 0.15 * sin(_time * 7.3) * sin(_time * 3.1)
	_cracks.modulate = Color(flicker, flicker, flicker, 1.0)
	# The next shot, now and then.
	_shot_clock += delta
	if _shot_clock >= SHOT_TIME:
		_shot_clock = 0.0
		var from := _shots[_shot]
		_shot = (_shot + 1) % _shots.size()
		var to := _shots[_shot]
		to.get_parent().move_child(to, -1)  # the new one fades in over the old
		var tween := create_tween()
		tween.tween_property(to, ^"modulate:a", 1.0, FADE_TIME)
		tween.tween_callback(func() -> void: from.modulate.a = 0.0)


func current_shot() -> int:
	return _shot


## Picks the selected option.
func choose() -> void:
	if leaving:
		return
	match entries[menu.selected]:
		"Continue":
			slots.open(menu, true)
		"New Game":
			_new_run(WorldData.STORY)
		"Arena":
			if change_scene:
				get_tree().change_scene_to_file("res://scenes/main/arena.tscn")
		"Testing":
			menu.hide()
			testing.select(0)
			testing.show()
		"Options":
			options.open(menu)
		"Difficulty":
			step_difficulty(1)


func _new_run(which: String) -> void:
	_world = which
	if Saves.all_empty():
		_start(WorldData.START[_world], false, 1)
	else:
		slots.open(menu, false)


func _testing_chosen(i: int) -> void:
	testing.hide()
	menu.show()
	if i == 0:
		_new_run(WorldData.TEST)
	elif i == 1:
		_start(TEST_ROOM, true)


## Steps the difficulty setting (GameState.difficulty) by `step`, round.
func step_difficulty(step: int) -> void:
	GameState.difficulty = wrapi(GameState.difficulty + step, 0, GameState.DIFFICULTY_NAMES.size()) as GameState.Difficulty
	_show_difficulty()


func _show_difficulty() -> void:
	menu.set_label(entries.find("Difficulty"), "Difficulty: %s" % GameState.difficulty_name())


func _unhandled_input(event: InputEvent) -> void:
	if testing.visible:
		if Bindings.pressed(event, "nav_back"):
			get_viewport().set_input_as_handled()
			_testing_chosen(2)
		return
	# Left / right on Difficulty step it.
	if leaving or slots.visible or entries[menu.selected] != "Difficulty":
		return
	var step := 0
	if Bindings.pressed(event, "nav_left"):
		step = -1
	elif Bindings.pressed(event, "nav_right"):
		step = 1
	if step != 0:
		get_viewport().set_input_as_handled()
		step_difficulty(step)


## Fades out, then starts the game in `room_path` (with the test rooms a
## press of F4 / LB / RB away, or not), saved in slot `slot` (0: not saved),
## going on with the game there if `resume`.
func _start(room_path: String, test_rooms: bool, slot := 0, resume := false) -> void:
	leaving = true
	menu.enabled = false
	var tween := create_tween()
	tween.tween_property(_fade, ^"color:a", 1.0, 0.25)
	await tween.finished
	started.emit(room_path)
	if not change_scene:
		return
	var game: Game = (load(GAME) as PackedScene).instantiate()
	game.start_room = load(room_path)
	game.world = _world
	game.test_rooms = test_rooms
	game.save_slot = slot
	game.resume = resume
	get_tree().change_scene_to_node(game)
