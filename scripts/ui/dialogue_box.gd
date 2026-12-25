class_name DialogueBox
extends Control
## A conversation between the cat and an NPC (Game.talk opens it with what
## Talks.pick chose), the game held still. Each line's typed out in a bubble
## pointing at whoever's speaking, their head animated inside it; a press
## finishes the line, another goes on. The cat's replies are chosen in a
## bubble of its own, the NPC's line kept above it. A quest's offer ends with
## a choice of taking it or "not now".
##
## A line can have what it `means` under it, in another colour: baby talk,
## say, that the cat follows perfectly well.
##
## The cat can talk to itself too (`think`), with nobody else there.
##
## Someone who doesn't understand the cat ("understands": false, people)
## hears a meow: the reply says what the cat means, and they answer what
## they think it said.

signal finished
signal speaking(id: String, expression: String)

const FONT := preload("res://assets/fonts/PressStart2P.ttf")
const CREAM := Color("fbf4e2")
const INK := Color("33283a")
const MEANING := Color("7a4f9a")
const NAME_TAG := Color("33283a")
const HEAD_BACK := {"cat": Color("e6d2b0"), "mouse": Color("d9dcb8"), "dog": Color("cfd8c4"), "human": Color("e0c4c8"), "spirit": Color("4a6c92")}
const HEAD := 24.0
const HEAD_SCALE := 2.0
const PAD := 6.0
const LINE := 12.0
const MAX_LINES := 4
## The text's width: 27 letters.
const TEXT := 216.0
## Letters a second, and how long the last of a sentence is dwelt on.
const SPEED := 42.0
const DWELL := {".": 7, "!": 7, "?": 7, ",": 3, ":": 3}
const MOODS := ["plain", "happy", "cross"]
const MARGIN := 4.0
## Choosing starts this long after the replies come up, so a press meant for
## the line before doesn't pick one.
const SETTLE := 0.25
const CLOSE := 0.1
const MEOWS := ["Mrow!", "Meow?", "Mrrp.", "Miaow!", "Mew."]

enum Phase { SAYING, CHOOSING, CLOSING }

var showing := false
var npc: Npc
var cat: Player
var talk := {}
var phase := Phase.SAYING
var list: ReplyList
## Whose line it is ("npc" or "cat"), its mood and words, broken into pages of
## lines.
var speaker := "npc"
var mood := "plain"
var _pages: Array[PackedStringArray] = []
## How many lines of each page are what was said; any more are what it means.
var _said: Array[int] = []
var _page := 0
var _typed := 0.0
var _hold := 0.0
var _queue: Array = []
var _choices: Array = []
var _time := 0.0
var _wait := 0.0
var _meow := 0
var _coat: Sprite2D
## The NPC's head sheet (held, so it stays loaded while it's drawn).
var _face: Texture2D
## How the NPC's line stands while the cat's choosing.
var _asked: Array = []


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The cat's head is a sprite of its own, for its eyes' colour.
	_coat = Sprite2D.new()
	_coat.centered = false
	_coat.scale = Vector2.ONE * HEAD_SCALE
	_coat.region_enabled = true
	add_child(_coat)


func open(with: Npc, player: Player, conversation: Dictionary) -> void:
	npc = with
	talk = conversation
	_face = load(Npc.HEADS % QuestData.look(npc.npc_id))
	_queue = Talks.lines(npc.npc_id, talk).duplicate()
	if Talks.kind(talk) == "offer":
		_queue.append({"offer": true})
	npc.set_talking(true)
	_begin(player)


## The cat says `lines` to itself; `id` is what they're noted as (Quests.thought).
func think(player: Player, id: String, lines: Array) -> void:
	npc = null
	talk = {"id": id}
	_queue = lines.map(func(line: Dictionary) -> Dictionary: return line.merged({"who": "cat"}))
	_begin(player)


func _begin(player: Player) -> void:
	cat = player
	showing = true
	visible = true
	get_tree().paused = true
	_coat.texture = load(Npc.HEADS % ["sam", "rosie"][GameState.coat])
	_coat.material = GameState.coat_materials[GameState.coat]
	_asked = []
	_next()


func _next() -> void:
	if _queue.is_empty():
		_start_closing()
		return
	var beat: Dictionary = _queue.pop_front()
	if beat.has("replies"):
		_choose(beat.replies)
	elif beat.has("offer"):
		_choose([talk.accept, talk.decline])
	else:
		_say(beat.get("who", "npc"), beat.text, beat.get("mood", "plain"), beat.get("means", ""))


func _say(who: String, text: String, how: String, means := "") -> void:
	if who == "npc" and npc != null:
		speaking.emit(npc.npc_id, how)
	phase = Phase.SAYING
	speaker = who
	mood = how
	_pages = paginate(text)
	_said.assign(_pages.map(func(page: PackedStringArray) -> int: return page.size()))
	if means != "":
		var meaning := paginate("(%s)" % means)
		if meaning.size() == 1 and _pages[-1].size() + meaning[0].size() <= MAX_LINES:
			_pages[-1].append_array(meaning[0])
		else:
			_pages.append_array(meaning)
			for page in meaning:
				_said.append(0)
	_page = 0
	_typed = 0.0
	_hold = 0.0
	_asked = []
	queue_redraw()


## Text broken into lines that fit, and those into pages.
static func paginate(text: String) -> Array[PackedStringArray]:
	var pages: Array[PackedStringArray] = [PackedStringArray()]
	var line := ""
	var letters := int(TEXT / 8.0)
	for word in text.split(" ", false):
		var longer := word if line == "" else line + " " + word
		if longer.length() > letters and line != "":
			_put_line(pages, line)
			line = word
		else:
			line = longer
	_put_line(pages, line)
	return pages


static func _put_line(pages: Array[PackedStringArray], line: String) -> void:
	if pages[-1].size() >= MAX_LINES:
		pages.append(PackedStringArray())
	pages[-1].append(line)


func _choose(replies: Array) -> void:
	phase = Phase.CHOOSING
	if speaker == "npc" and not _pages.is_empty():
		_asked = [_pages[_page], mood, _said[_page]]
	speaker = "cat"
	mood = "plain"
	_choices = replies
	npc.set_speaking(false)
	list = ReplyList.new(replies.map(func(r: Dictionary) -> String: return r.text), 8, 15.0)
	list.enabled = false
	_wait = SETTLE
	add_child(list)
	list.chosen.connect(_on_chosen)
	_place_list()
	queue_redraw()


func _on_chosen(i: int) -> void:
	var reply: Dictionary = _choices[i]
	list.enabled = false
	list.hide()
	list.queue_free()
	list = null
	var after: Array = reply.get("then", []).duplicate()
	if not QuestData.npc(npc.npc_id).get("understands", true):
		after.push_front({"who": "cat", "text": MEOWS[_meow % MEOWS.size()], "mood": "happy"})
		_meow += 1
	_queue = after + _queue
	if reply == talk.get("accept"):
		Quests.start(talk.offer)
	_next()


## The press that goes on: finishes the line, or the next page, or line.
func advance() -> void:
	if phase != Phase.SAYING:
		return
	if not is_typed():
		_typed = _letters()
	elif _page < _pages.size() - 1:
		_page += 1
		_typed = 0.0
	else:
		_next()
	queue_redraw()


func is_typed() -> bool:
	return _typed >= _letters()


func _letters() -> int:
	var n := 0
	for line in _pages[_page]:
		n += line.length()
	return n


## What's being said, a page as one line (for tests).
func text() -> String:
	return " ".join(_pages[_page]) if not _pages.is_empty() else ""


func _start_closing() -> void:
	phase = Phase.CLOSING
	_wait = CLOSE
	if npc != null:
		npc.set_speaking(false)


func _finish() -> void:
	showing = false
	visible = false
	get_tree().paused = false
	if npc == null:
		Quests.hear(Quests.SELF, talk.id)
		finished.emit()
		return
	npc.set_talking(false)
	var kind := Talks.kind(talk)
	Quests.hear(npc.npc_id, talk.id)
	if kind == "objective":
		Quests.finish_objective(Talks.quest_of(talk), String(talk.objective).get_slice("/", 1))
	elif kind == "hand_in":
		Quests.hand_in(talk.hand_in)
	npc._look_again()
	finished.emit()


func _process(delta: float) -> void:
	if not showing:
		return
	_time += delta
	match phase:
		Phase.SAYING:
			if _hold > 0.0:
				_hold -= delta * SPEED
			elif not is_typed():
				var was := int(_typed)
				_typed = minf(_typed + SPEED * delta, _letters())
				if int(_typed) > was and not is_typed():
					_hold = DWELL.get(_letter(int(_typed) - 1), 0)
			if speaker == "npc" and npc != null:
				npc.set_speaking(not is_typed() and _hold <= 0.0)
		Phase.CHOOSING:
			if _wait > 0.0:
				_wait -= delta
				if _wait <= 0.0:
					list.enabled = true
		Phase.CLOSING:
			_wait -= delta
			if _wait <= 0.0:
				_finish()
				return
	queue_redraw()


func _letter(i: int) -> String:
	for line in _pages[_page]:
		if i < line.length():
			return line[i]
		i -= line.length()
	return ""


func _input(event: InputEvent) -> void:
	if not showing:
		return
	ControlHints.observe(event)
	var touch := event is InputEventScreenTouch
	# A mouse made up from a touch: the touch has been dealt with.
	var made_up := event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION
	if phase == Phase.CHOOSING:
		# The list takes the menu's own actions, and taps as clicks.
		if Bindings.pressed(event, "nav_back") or event.is_action_pressed(&"pause"):
			get_viewport().set_input_as_handled()
			if _choices[-1] == talk.get("decline") and list.enabled:
				list.select(_choices.size() - 1)
				list.choose()
		elif event.is_action_pressed(&"jump") and not event.is_action_pressed(&"nav_ok"):
			get_viewport().set_input_as_handled()
			list.choose()
		return
	var press: bool = (touch and event.pressed) or (event is InputEventMouseButton and event.pressed and not made_up)
	for action: StringName in [&"jump", &"attack", &"special", &"nav_ok", &"nav_back", &"pause"]:
		if event.is_action_pressed(action):
			press = true
	if touch or event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
	if press:
		advance()


# --- Drawing ----------------------------------------------------------------------

## The top of the speaker's head, on the screen.
func _head_of(who: String) -> Vector2:
	var at := npc.head_point() if who == "npc" else cat.global_position + Vector2(cat.facing * 8.0, -30.0)
	return (cat.get_canvas_transform() * at).round()


## A bubble's place over a speaker, `h` tall, its bottom at `bottom` if given.
func _bubble(who: String, h: float, bottom := INF) -> Rect2:
	var w := PAD * 3.0 + HEAD * HEAD_SCALE + TEXT
	var at := _head_of(who)
	if who == "cat" and npc != null:
		# Over both their heads: the cat's bubble mustn't hide a tall face.
		at.y = minf(at.y, _head_of("npc").y)
	var y := at.y - 12.0 - h if bottom == INF else bottom - h
	return Rect2(Vector2(clampf(at.x - w / 2.0, MARGIN, size.x - MARGIN - w), clampf(y, MARGIN + 8.0, size.y - MARGIN - h)).round(), Vector2(w, h))


static func _height(rows: float) -> float:
	return PAD * 2.0 + maxf(HEAD * HEAD_SCALE, rows)


## Where the bubble with the cat's choices goes.
func choices_rect() -> Rect2:
	var h := _height(_choices.size() * 15.0)
	var r := _bubble("cat", h)
	if not _asked.is_empty():
		# Room above it for what was asked.
		r.position.y = maxf(r.position.y, MARGIN * 2.0 + 20.0 + _height((_asked[0] as PackedStringArray).size() * LINE))
		r.position.y = minf(r.position.y, size.y - MARGIN - h)
	return r


## The bubble with the line being said (or, while choosing, that was).
func line_rect() -> Rect2:
	if phase == Phase.CHOOSING and not _asked.is_empty():
		return _bubble("npc", _height((_asked[0] as PackedStringArray).size() * LINE), choices_rect().position.y - 12.0)
	return _bubble(speaker, _height(_pages[_page].size() * LINE))


func _place_list() -> void:
	var r := choices_rect()
	list.position = (r.position + Vector2(PAD * 2.0 + HEAD * HEAD_SCALE - 2.0, (r.size.y - list.size.y) / 2.0)).round()


func _draw() -> void:
	_coat.visible = false
	if not showing or phase == Phase.CLOSING:
		return
	if phase == Phase.CHOOSING:
		if not _asked.is_empty():
			_draw_line(line_rect(), "npc", _asked[1], _asked[0], _asked[2], 99999, false)
		var r := choices_rect()
		_draw_bubble(r, "cat")
		_draw_head(r, "cat", "plain", false)
		return
	var box := line_rect()
	_draw_line(box, speaker, mood, _pages[_page], _said[_page], int(_typed), true)
	if is_typed() and fmod(_time, 0.8) < 0.5:
		# A little arrow: there's more, or that's all.
		var at := box.end - Vector2(11.0, 9.0)
		for i in 3:
			draw_rect(Rect2(at + Vector2(i, i), Vector2(6.0 - 2.0 * i, 1.0)), INK)


func _draw_line(box: Rect2, who: String, how: String, lines: PackedStringArray, said: int, letters: int, live: bool) -> void:
	_draw_bubble(box, who, live)
	_draw_head(box, who, how, live and not is_typed() and _hold <= 0.0)
	var x := box.position.x + PAD * 2.0 + HEAD * HEAD_SCALE
	var y := box.position.y + roundf((box.size.y - lines.size() * LINE) / 2.0) + 10.0
	for i in lines.size():
		var line := lines[i]
		var colour := INK if i < said else MEANING
		draw_string(FONT, Vector2(x, y), line.left(maxi(letters, 0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, colour if live else Color(colour, 0.75))
		letters -= line.length()
		y += LINE


## Cream, inked round, corners cut, a tail to the speaker, their name on top.
func _draw_bubble(r: Rect2, who: String, tail := true) -> void:
	for ring: Array in [[1.0, INK], [0.0, CREAM]]:
		var g: Rect2 = r.grow(ring[0])
		draw_rect(Rect2(g.position + Vector2(2, 0), g.size - Vector2(4, 0)), ring[1])
		draw_rect(Rect2(g.position + Vector2(0, 2), g.size - Vector2(0, 4)), ring[1])
		draw_rect(g.grow(-1.0), ring[1])
	var at := _head_of(who)
	if tail and at.y > r.end.y + 3.0:
		var x := clampf(at.x, r.position.x + 10.0, r.end.x - 10.0)
		var long := minf(at.y - r.end.y - 2.0, 9.0)
		for i in int(long):
			var half := roundf(5.0 * (1.0 - i / long))
			draw_rect(Rect2(x - half - 1.0, r.end.y + i, half * 2.0 + 2.0, 1.0), INK)
			draw_rect(Rect2(x - half, r.end.y + i - (0.0 if i else 1.0), half * 2.0, 1.0 + (0.0 if i else 1.0)), CREAM)
	if who == "npc":
		var label := npc.display_name()
		var w := label.length() * 8.0 + 8.0
		var tag := Rect2(r.position + Vector2(8.0, -9.0), Vector2(w, 13.0))
		draw_rect(tag, NAME_TAG)
		draw_string(FONT, tag.position + Vector2(4.0, 11.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, CREAM)


## The head, in a tinted window: blinking now and then, its mouth going while
## its line's typed.
func _draw_head(r: Rect2, who: String, how: String, speaking: bool) -> void:
	var at := Vector2(r.position.x + PAD, r.position.y + roundf((r.size.y - HEAD * HEAD_SCALE) / 2.0))
	var window := Rect2(at, Vector2.ONE * HEAD * HEAD_SCALE)
	var kind: String = "cat" if who == "cat" else QuestData.npc(npc.npc_id).get("kind", "cat")
	draw_rect(window, HEAD_BACK.get(kind, HEAD_BACK.cat))
	var column := 0
	if speaking:
		column = [2, 3, 0, 3][int(_time * 9.0) % 4]
	elif fmod(_time + (1.3 if who == "cat" else 0.0), 3.1) < 0.12:
		column = 1
	var source := Rect2(Vector2(column, maxi(MOODS.find(how), 0)) * HEAD, Vector2.ONE * HEAD)
	if who == "cat":
		_coat.visible = true
		_coat.position = at
		_coat.region_rect = source
	else:
		draw_texture_rect_region(_face, window, source)
