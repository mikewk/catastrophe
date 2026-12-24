extends Node
## Saved games, autoloaded as `Saves`: one file for each of three slots
## (user://story_saves/slot_<n>.json), holding a run's progress (what
## GameState.snapshot gives), its play time and when it was last saved.
## What's the player's rather than a run's (coat, eyes, controls) is saved
## apart, by GameState and Bindings.
##
## A run is saved when the cat rests in a cat bed (Game.rest) and by itself
## as it makes progress: an ability found, a room entered, a bed found, the
## world changed (GameState.progress_changed). Loading always starts at the
## last bed rested in, or where a new game starts if there hasn't been one.
##
## Only a game started in a slot is saved (begin); the test rooms aren't.

const SLOTS := 3
## The save format; one from a newer version of the game isn't touched.
const VERSION := 1
const DIR := "user://story_saves"
const TEST_DIR := "user://test_saves"

## The slot being played (1-3), or 0 for a game that isn't saved.
var slot := 0
## Seconds played in this run (not counting pauses).
var play_time := 0.0
var _dir := DIR
var _wanted := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The automated suites keep clear of the player's own saves.
	for arg in OS.get_cmdline_args():
		if arg.begins_with("res://tests/"):
			_dir = TEST_DIR
			for i in SLOTS:
				erase(i + 1)
	GameState.progress_changed.connect(request)


func _physics_process(delta: float) -> void:
	if slot > 0 and not get_tree().paused:
		play_time += delta


## Saves asked for during a frame are written together at its end.
func _process(_delta: float) -> void:
	if _wanted:
		save_now()


## Something worth saving has happened: it's saved at the end of the frame.
func request() -> void:
	_wanted = slot > 0


## Starts playing in `slot_number`: a new run, or (resuming) one just
## restored, `seconds` long so far.
func begin(slot_number: int, seconds := 0.0) -> void:
	slot = slot_number
	play_time = seconds
	_wanted = false


## Done with the run (back to the title screen): saved a last time.
func end() -> void:
	save_now()
	slot = 0


func path(slot_number: int) -> String:
	return "%s/slot_%d.json" % [_dir, slot_number]


## Writes the run to its slot now. False if it couldn't be written (or
## there's no slot).
func save_now() -> bool:
	_wanted = false
	if slot <= 0:
		return false
	var data := {
		"version": VERSION,
		"saved_at": Time.get_unix_time_from_system(),
		"play_time": play_time,
		"run": GameState.snapshot(),
	}
	DirAccess.make_dir_recursive_absolute(_dir)
	# Written beside the old one, then put in its place: if the game's closed
	# half way, one of the two is still whole.
	var fresh := path(slot) + ".new"
	var file := FileAccess.open(fresh, FileAccess.WRITE)
	var ok := file != null and file.store_string(JSON.stringify(data, "\t"))
	if file != null:
		file.close()
	ok = ok and DirAccess.rename_absolute(fresh, path(slot)) == OK
	if not ok:
		push_warning("Couldn't save the game in slot %d" % slot)
	return ok


## What's saved in a slot: {} if it's empty; {"broken": true} if there's a
## file that can't be read (damaged, or from a newer version of the game).
func read(slot_number: int) -> Dictionary:
	var found := false
	for file: String in [path(slot_number), path(slot_number) + ".new"]:
		if not FileAccess.file_exists(file):
			continue
		found = true
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(file)) != OK or not json.data is Dictionary:
			continue
		var data: Dictionary = json.data
		var version: Variant = data.get("version")
		if (version is float or version is int) and version >= 1 and version <= VERSION and data.get("run") is Dictionary:
			return data
	return {"broken": true} if found else {}


## Whether a slot has a run that can be gone on with.
func can_load(slot_number: int) -> bool:
	return read(slot_number).has("run")


## The slots with a run in them, the last played first.
func used_slots() -> Array[int]:
	var when := {}
	for i in SLOTS:
		var data := read(i + 1)
		if data.has("run"):
			when[i + 1] = float(data.get("saved_at", 0.0))
	var out: Array[int] = []
	out.assign(when.keys())
	out.sort_custom(func(a: int, b: int) -> bool: return when[a] > when[b])
	return out


## Whether every slot is empty (nothing would be lost by a new game).
func all_empty() -> bool:
	for i in SLOTS:
		if not read(i + 1).is_empty():
			return false
	return true


## Puts a slot's run back into GameState and goes on playing it. False if
## it can't be.
func resume(slot_number: int) -> bool:
	var data := read(slot_number)
	if not data.has("run"):
		return false
	GameState.restore(data.run)
	begin(slot_number, _number(data.get("play_time"), 0.0))
	return true


func erase(slot_number: int) -> void:
	for file: String in [path(slot_number), path(slot_number) + ".new"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)


## A slot in a line, for a menu: "1  House  Hard  1:05" (the zone it'll
## start in, or "Test World", the difficulty, hours and minutes played).
func describe(slot_number: int) -> String:
	var data := read(slot_number)
	if data.is_empty():
		return "%d  Empty" % slot_number
	if data.has("broken"):
		return "%d  Can't be read" % slot_number
	var run: Dictionary = data.run
	# (The zone's the one its bed's in, if its world's the one that's loaded.)
	var zone: String = WorldData.room(str(run.get("bed", ""))).get("zone", "house")
	var where: String = "Test World" if GameState.world_of(run) == WorldData.TEST else MapScreen.ZONE_NAMES.get(zone, "House")
	var minutes := int(_number(data.get("play_time"), 0.0) / 60.0)
	return "%d  %s  %s  %d:%02d" % [slot_number, where,
			GameState.DIFFICULTY_NAMES[GameState.difficulty_from(run.get("difficulty"))], minutes / 60, minutes % 60]


static func _number(value: Variant, fallback: float) -> float:
	return float(value) if (value is float or value is int) and is_finite(value) else fallback
