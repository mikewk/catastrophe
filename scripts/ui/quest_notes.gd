class_name QuestNotes
extends Control
## Short notices at the top of the screen, one after another, while the game
## goes on: a quest begun, something found, an objective done, what's next.
## They wait while the game's held still.

const SHOW := 2.4
const HURRIED := 1.3  # with more waiting
const FADE := 0.2
const TOP := 44.0
## The most letters that fit after "Next: ".
const LONGEST := 64

var _waiting: Array[Array] = []
var _label: PixelText
var _icon: Texture2D
var _left := 0.0
var _shown := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Quests.started.connect(func(id: String) -> void: add("New quest: " + QuestData.quest(id).title, "mark_offer", id))
	Quests.completed.connect(func(id: String, _gains: Array) -> void: _forget(id))
	Quests.stepped.connect(_on_stepped)
	Quests.progressed.connect(_on_progressed)
	Quests.item_gained.connect(_on_item)
	# Somebody heard that.
	Quests.thing_broken.connect(func(id: String) -> void:
			if QuestData.breakable(id).has("shout"):
				add("\"%s\"" % QuestData.breakable(id).shout))


## `quest`: which it's about, if it's out of date once that's moved on.
func add(text: String, icon := "", quest := "") -> void:
	_waiting.append([text, icon, quest])


## Once a quest's done, what was still to be said about it is old news.
func _forget(quest: String) -> void:
	_waiting = _waiting.filter(func(n: Array) -> bool: return n[2] != quest)


## What's showing, or "" (for tests).
func current() -> String:
	return _label.text if _label != null else ""


func clear() -> void:
	_waiting.clear()
	_left = 0.0


func _on_stepped(id: String) -> void:
	_waiting = _waiting.filter(func(n: Array) -> bool: return n[2] != id or n[1] == "mark_offer")
	if Quests.state(id) == Quests.READY:
		add("Go back to " + QuestData.npc_name(QuestData.quest(id).hand_in), "mark_ready", id)
		return
	var all: Array = Quests.current_step(id).objectives
	for o: Dictionary in all:
		if not o.get("optional", false) and not Quests.is_objective_done(id, o.id) and not Quests.is_let_off(id, o, all):
			add("Next: " + ways(o, all), "mark_part", id)
			return


## An objective's words, or, if it's one of a few any of which will do, all of
## theirs (or how many, if that's too long for a line).
static func ways(o: Dictionary, among: Array) -> String:
	if not o.has("either"):
		return o.text
	var texts := among.filter(func(other: Dictionary) -> bool: return other.get("either", "") == o.either).map(func(other: Dictionary) -> String: return other.text)
	var line := ", or ".join(texts)
	return line if line.length() <= LONGEST else "any one of %d things" % texts.size()


func _on_progressed(id: String, o: Dictionary) -> void:
	var p := Quests.progress(id, o)
	if p[0] < p[1]:
		add("%s: %d of %d" % [o.text, p[0], p[1]], "mark_part", id)
	elif o.type in ["defeat", "foe", "spot", "break", "explore"] or o.has("flag"):
		add("Done: " + o.text, "mark_part")


func _on_item(id: String) -> void:
	var text := "Found: " + String(QuestData.item(id).get("name", id))
	for quest: String in Quests.begun([Quests.ACTIVE]):
		for o: Dictionary in Quests.open_objectives(quest):
			if o.type == "item" and o.item == id and int(o.get("count", 1)) > 1:
				text += " (%d of %d)" % Quests.progress(quest, o)
			elif o.type in ["item", "deliver"] and o.item == id and int(o.get("count", 1)) == 1:
				# One of a few different things: how many of them there are now.
				var things := (Quests.current_step(quest).get("objectives", []) as Array).filter(func(other: Dictionary) -> bool: return other.type == o.type)
				if things.size() > 1:
					text += " (%d of %d)" % [things.filter(func(other: Dictionary) -> bool: return Quests.progress(quest, other)[0] >= int(other.get("count", 1))).size(), things.size()]
	add(text, "icons/" + QuestData.item(id).get("icon", id))


func _process(delta: float) -> void:
	if get_tree().paused:
		visible = false
		return
	visible = true
	_left -= delta
	_shown += delta
	if _left <= 0.0:
		if _label != null:
			_label.queue_free()
			_label = null
			queue_redraw()
		if _waiting.is_empty():
			return
		var next: Array = _waiting.pop_front()
		_label = PixelText.new(next[0], 8, Color.WHITE)
		var path := "res://assets/npcs/%s.png" % next[1]
		_icon = load(path) if next[1] != "" and ResourceLoader.exists(path) else null
		var side := _icon.get_width() + 5.0 if _icon else 0.0
		_label.position = Vector2(roundf((size.x - _label.size.x + side) / 2.0), TOP)
		add_child(_label)
		_left = SHOW
		_shown = 0.0
		queue_redraw()
	if not _waiting.is_empty():
		_left = minf(_left, HURRIED)
	modulate.a = clampf(minf(_shown, _left) / FADE, 0.0, 1.0)


func _draw() -> void:
	if _label == null:
		return
	var side := _icon.get_width() + 5.0 if _icon else 0.0
	var r := Rect2(_label.position.x - side - 7.0, TOP - 5.0, _label.size.x + side + 14.0, 20.0)
	draw_rect(r, Color(0.03, 0.02, 0.06, 0.72))
	draw_rect(Rect2(r.position.x, r.end.y - 1.0, r.size.x, 1.0), Color(1.0, 0.85, 0.4, 0.7))
	if _icon:
		draw_texture(_icon, Vector2(r.position.x + 6.0, r.get_center().y - _icon.get_height() / 2.0).round())
