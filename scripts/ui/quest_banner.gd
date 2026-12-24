class_name QuestBanner
extends Control
## Says what a finished quest has given the cat (or an upgrade that's been
## picked up): a band across the screen like the AbilityBanner's, the game
## held still until a press. They wait their turn, and for any conversation
## or crossing to be over. An ability given has the AbilityBanner after it.

const MIN_TIME := 0.6
const FADE := 0.2
const PADDING := 9.0
const ROW := 20.0
const GOLD := Color(1.0, 0.85, 0.4)

var showing := false
## The game (its crossings and conversations come first).
var game: Node
## Each waiting: [heading, title, rewards, icon].
var _waiting: Array[Array] = []
var _gains: Array = []
var _time := 0.0
var _closing := 0.0
var _band := Rect2()
var _pictures: Array[Array] = []


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	add_to_group(&"quest_banner")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Quests.completed.connect(func(id: String, gains: Array) -> void:
			announce("QUEST COMPLETE", QuestData.quest(id).title, gains))


func announce(heading: String, title: String, gains: Array, icon := "") -> void:
	_waiting.append([heading, title, gains, icon])


func forget() -> void:
	_waiting.clear()


func _open(heading: String, title: String, gains: Array, icon: String) -> void:
	for child in get_children():
		child.queue_free()
	_pictures.clear()
	_gains = gains
	var rows := gains.filter(func(g: Dictionary) -> bool: return QuestData.reward_text(g) != "")
	var tall := 10.0 + 6.0 + 18.0 + (10.0 + ROW * rows.size() if rows else 0.0) + 14.0
	var token := QuestData.icon(icon) if icon != "" else null
	if token:
		tall += 38.0
	_band = Rect2(0.0, roundf(size.y / 2.0 - tall / 2.0 - PADDING), size.x, tall + 2.0 * PADDING)
	var y := _band.position.y + PADDING
	if token:
		_pictures.append([token, Rect2(size.x / 2.0 - 16.0, y, 32.0, 32.0)])
		y += 38.0
	_line(heading, 8, GOLD, y)
	y += 16.0
	_line(title.to_upper(), 16, Color.WHITE, y)
	y += 18.0
	if rows:
		y += 10.0
		for g: Dictionary in rows:
			var picture := QuestData.reward_icon(g)
			var label := _line(QuestData.reward_text(g), 8, Color(1, 1, 1, 0.92), y + 4.0, 22.0 if picture else 0.0)
			if picture:
				_pictures.append([picture, Rect2(label.position.x - 22.0, y, 16.0, 16.0)])
			y += ROW
	_line(ControlHints.pick("Press ", "Press ", "Tap to go on") + ("" if ControlHints.scheme == ControlHints.Scheme.TOUCH else ControlHints.binding(&"jump", true)),
			8, Color(0.7, 0.85, 1.0, 0.8), y + 5.0)
	_time = 0.0
	_closing = 0.0
	showing = true
	visible = true
	modulate.a = 0.0
	get_tree().paused = true
	queue_redraw()


func _line(text: String, px: int, colour: Color, y: float, side := 0.0) -> PixelText:
	var label := PixelText.new(text, px, colour)
	label.position = Vector2(roundf((size.x - label.size.x + side) / 2.0), roundf(y))
	add_child(label)
	return label


## The band and what's on it, in the screen (for checking the layout).
func band_rect() -> Rect2:
	return _band


func content_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for child in get_children():
		if child is PixelText and not child.is_queued_for_deletion():
			out.append(Rect2(child.position, child.size))
	for p in _pictures:
		out.append(p[1])
	return out


func _process(delta: float) -> void:
	if not showing:
		if not _waiting.is_empty() and not get_tree().paused and not (game != null and game.crossing):
			_open.callv(_waiting.pop_front())
		return
	_time += delta
	if _closing > 0.0:
		_closing -= delta
		modulate.a = clampf(_closing / FADE, 0.0, 1.0)
		if _closing <= 0.0:
			_done()
		return
	modulate.a = clampf(_time / FADE, 0.0, 1.0)


func _done() -> void:
	showing = false
	visible = false
	get_tree().paused = false
	for g: Dictionary in _gains:
		if g.type == "ability":
			var banner := get_tree().get_first_node_in_group(&"ability_banner") as AbilityBanner
			if banner != null:
				banner.show_ability(StringName(str(g.id)), AbilityShrine.TOKENS.get(g.id))


func close() -> void:
	if showing and _closing <= 0.0:
		_closing = FADE


func _input(event: InputEvent) -> void:
	if not showing:
		return
	ControlHints.observe(event)
	var press: bool = (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed
	for action: StringName in [&"jump", &"attack", &"nav_ok", &"nav_back", &"pause", &"special"]:
		if event.is_action_pressed(action):
			press = true
	if press and _time >= MIN_TIME:
		close()
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction \
			or event is InputEventScreenTouch or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()


func _draw() -> void:
	draw_rect(_band, Color(0.03, 0.02, 0.06, 0.82))
	for y in [_band.position.y, _band.end.y - 1.0]:
		draw_rect(Rect2(0.0, y, size.x, 1.0), Color(GOLD, 0.8))
	for p in _pictures:
		draw_texture_rect(p[0], p[1], false)
