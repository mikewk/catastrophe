class_name WorldData
extends RefCounted
## The world as the game sees it: data/world.json, written by tools/world.py
## from tools/world/world.json and the room maps (see that script). Every
## room's scene, zone, place on the world grid (in tiles) and size, and
## every portal (an opening in a room's edge) with where it leads.
##
## A portal is named by its side and where its run starts: N<col> (top),
## S<col> (bottom), W<row> (left), E<row> (right); e.g. "E12".

const PATH := "res://data/world.json"
const TILE := 16.0

static var _rooms := {}
static var _loaded := false


static func rooms() -> Dictionary:
	if not _loaded:
		_loaded = true
		var text := FileAccess.get_file_as_string(PATH)
		var data: Variant = JSON.parse_string(text) if text != "" else null
		if data is Dictionary:
			_rooms = data.get("rooms", {})
		else:
			push_warning("No world data at %s (run python3 tools/world.py build)" % PATH)
	return _rooms


static func has_room(id: String) -> bool:
	return rooms().has(id)


static func room(id: String) -> Dictionary:
	return rooms().get(id, {})


## The room's rectangle on the world grid, in tiles.
static func rect(id: String) -> Rect2i:
	var r := room(id)
	if r.is_empty():
		return Rect2i()
	return Rect2i(int(r.pos[0]), int(r.pos[1]), int(r.size[0]), int(r.size[1]))


static func portals(id: String) -> Dictionary:
	return room(id).get("portals", {})


## The portal on `side` of the room whose opening takes in the cell `along`
## that edge (a row for W / E, a column for N / S), or "" if none does.
## `slack` cells either side count too, for a cat partly past the opening.
static func portal_at(id: String, side: String, along: float, slack := 0.5) -> String:
	var ps := portals(id)
	for pid: String in ps:
		var p: Dictionary = ps[pid]
		if p.side == side and along >= p.start - slack and along < p.start + p.length + slack:
			return pid
	return ""


## Where a portal leads: [room id, portal id], or [] if nowhere.
static func target(id: String, portal_id: String) -> Array:
	var p: Dictionary = portals(id).get(portal_id, {})
	var to: Variant = p.get("to")
	return to if to is Array else []


## For tests: forget what was loaded, so the next call reads the file again.
static func reload() -> void:
	_loaded = false
	_rooms = {}
