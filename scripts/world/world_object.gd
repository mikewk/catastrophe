class_name WorldObject
extends Interactable
## A thing in the world the cat can use by pressing up at it (data/quests.json,
## "objects"): the music room's piano. Quests can ask for it (an objective of
## type "use"). Some only have something to be said about them ("says", a
## line at a time: the front door's "Locked."). It goes over a decoration, which it doesn't draw itself.
##
## Placed by a room's decor file: `object <id> x y [width in px]`.

const NOTE_TIME := 1.6
const NOTE_COLOURS := [Color("ffe08a"), Color("ffc0c8"), Color("bfe6ff"), Color("d8c0ff")]

@export var object_id := ""
@export var width := 48.0

var _info := {}
## Each note rising from it: [age, x, colour].
var _notes: Array[Array] = []
var _top: Node2D
var _said := 0
var _words: PixelText
var _words_left := 0.0


func _ready() -> void:
	_info = QuestData.object(object_id)
	reach = width / 2.0
	lift = 64.0
	super()
	_top = Node2D.new()
	_top.z_index = 3
	_top.draw.connect(_draw_notes)
	add_child(_top)


func action_name() -> String:
	return _info.get("prompt", "use")


func use(_by: Player) -> void:
	if _info.get("effect", "") == "notes":
		for i in 6:
			_notes.append([-0.16 * i, randf_range(-width, width) * 0.4, NOTE_COLOURS[i % NOTE_COLOURS.size()]])
	var says: Array = _info.get("says", [])
	if not says.is_empty():
		_say(says[_said % says.size()])
		_said += 1
	Quests.use_object(object_id)


func _say(text: String) -> void:
	if _words != null:
		_words.queue_free()
	_words = PixelText.new(text, 8, Color.WHITE)
	_words.z_index = 5
	add_child(_words)
	_words_left = 2.4
	var bounds := room().get_bounds()
	var x := clampf(-_words.size.x / 2.0, bounds.position.x + 4.0 - global_position.x, bounds.end.x - 4.0 - _words.size.x - global_position.x)
	_words.position = Vector2(roundf(x), -lift - 16.0)


## What it's saying, or "" (for tests).
func saying() -> String:
	return _words.text if _words != null else ""


func _process(delta: float) -> void:
	if _words_left > 0.0:
		_words_left -= delta
		if _words_left <= 0.0:
			_words.queue_free()
			_words = null
	if _notes.is_empty():
		return
	for note in _notes:
		note[0] += delta
	_notes = _notes.filter(func(n: Array) -> bool: return n[0] < NOTE_TIME)
	_top.queue_redraw()


## Little quavers drifting up, swaying, fading.
func _draw_notes() -> void:
	for note in _notes:
		if note[0] < 0.0:
			continue
		var t: float = note[0] / NOTE_TIME
		var at := Vector2(note[1] + sin(t * 7.0 + note[1]) * 5.0, -36.0 - t * 46.0).round()
		for part: Array in [[Color(0.1, 0.07, 0.12, 1.0 - t), 1.0], [Color(note[2], 1.0 - t), 0.0]]:
			for r: Rect2 in [Rect2(at, Vector2(4, 3)), Rect2(at + Vector2(3, -7), Vector2(1, 8)), Rect2(at + Vector2(4, -7), Vector2(2, 2))]:
				_top.draw_rect(r.grow(part[1]), part[0])
