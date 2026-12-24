class_name WorldData
extends RefCounted
## The world as the game sees it: data/world.json, written by tools/world.py
## from tools/world/world.json and the room maps (see that script).
##
## There are two, quite apart: the "story", and the "test" world (the title
## menu's Test World), whose rooms, quests and NPCs are in data/test/. One's
## loaded at a time (use), and a saved game says which it's in.
##
## Every room's scene, zone, cat bed (if it has one), box on the world grid
## (position and size in world cells, the map's grid) and size in tiles, and
## every portal (an opening in a room's edge) with its opening in the room's
## tiles, its span on the box's edge in cells (`world`), where it leads and
## the way its link runs on the map (`route`).
##
## World cells and a room's tiles aren't in step: a room's box needn't be
## true to its size, so world coordinates only ever place rooms and their
## portals on the map (and link them); inside a room, it's tiles.
##
## A portal is named by its side and where its run starts: N<col> (top),
## S<col> (bottom), W<row> (left), E<row> (right); e.g. "E12".

const STORY := "story"
const TEST := "test"
## Where a new game starts in each.
const START := {
	STORY: "res://scenes/rooms/house_parlour.tscn",
	TEST: "res://scenes/rooms/test_world_hub.tscn",
}
## Which one's loaded.
static var world := STORY
## A tile in px (inside rooms).
const TILE := 16.0

static var _rooms := {}
static var _loaded := false


## Where a world's files are.
static func folder() -> String:
	return "res://data/" if world == STORY else "res://data/test/"


## Loads the other world (and its quests), if it isn't the one that's loaded.
static func use(name: String) -> void:
	if name != world and START.has(name):
		world = name
		forget()
		QuestData.use()


static func rooms() -> Dictionary:
	if not _loaded:
		_loaded = true
		var text := FileAccess.get_file_as_string(folder() + "world.json")
		var data: Variant = JSON.parse_string(text) if text != "" else null
		if data is Dictionary:
			_rooms = data.get("rooms", {})
		else:
			push_warning("No world data in %s (run python3 tools/world.py build)" % folder())
	return _rooms


static func has_room(id: String) -> bool:
	return rooms().has(id)


static func room(id: String) -> Dictionary:
	return rooms().get(id, {})


## What the room's called ("name" in tools/world/world.json), or its zone.
static func room_name(id: String) -> String:
	var r := room(id)
	return r.get("name", String(r.get("zone", "")).capitalize())


## Whether it's one of the test world's rooms (whichever's loaded).
static func in_test_world(id: String) -> bool:
	return id.begins_with("test_world_")


## The room's size in tiles.
static func tiles(id: String) -> Vector2i:
	var r := room(id)
	return Vector2i(int(r.tiles[0]), int(r.tiles[1])) if not r.is_empty() else Vector2i.ZERO


## The room's box on the world grid, in world cells.
static func rect(id: String) -> Rect2i:
	var r := room(id)
	if r.is_empty():
		return Rect2i()
	return Rect2i(int(r.pos[0]), int(r.pos[1]), int(r.size[0]), int(r.size[1]))


static func portals(id: String) -> Dictionary:
	return room(id).get("portals", {})


## Whether a room has a cat bed (a save point), and where it is: its cell in
## the room's tiles (its middle, along the floor it stands on).
static func has_bed(id: String) -> bool:
	return room(id).get("bed") is Array


static func bed(id: String) -> Vector2i:
	var at: Array = room(id).get("bed", [0, 0])
	return Vector2i(int(at[0]), int(at[1]))


## Where a room's bed is on the world grid (in cells): the same relative
## spot in its box as in the room.
static func bed_point(id: String) -> Vector2:
	var r := rect(id)
	return Vector2(r.position) + (Vector2(bed(id)) + Vector2.ONE * 0.5) / Vector2(tiles(id)) * Vector2(r.size)


## Where something the baker's placed is: its room's id, or "" if it's in none.
## `kind` is what it is: "npcs" (which may be in several: the first),
## "objects", "spots" or "foes" (named enemies).
static func room_with(kind: String, id: String) -> String:
	for r: String in rooms():
		if room(r).get(kind, {}).has(id):
			return r
	return ""


## Where it is on the world grid (in cells), as bed_point.
static func thing_point(r: String, kind: String, id: String) -> Vector2:
	var at: Array = room(r).get(kind, {}).get(id, [0, 0])
	var box := rect(r)
	return Vector2(box.position) + (Vector2(float(at[0]), float(at[1])) + Vector2.ONE * 0.5) / Vector2(tiles(r)) * Vector2(box.size)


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


## A portal's middle on the world grid (in cells), on its box's edge.
static func portal_point(id: String, portal_id: String) -> Vector2:
	var r := rect(id)
	var p: Dictionary = portals(id).get(portal_id, {})
	if p.is_empty():
		return Vector2(r.position)
	var mid := (float(p.world[0]) + float(p.world[1])) / 2.0
	match p.side:
		"N":
			return Vector2(r.position.x + mid, r.position.y)
		"S":
			return Vector2(r.position.x + mid, r.end.y)
		"W":
			return Vector2(r.position.x, r.position.y + mid)
	return Vector2(r.end.x, r.position.y + mid)


## The way the map draws a portal's link, round the rooms: points on the
## world grid (in cells) from this portal's middle to its target's, in
## straight runs with right-angled bends. Empty if it leads nowhere.
static func route(id: String, portal_id: String) -> PackedVector2Array:
	var out := PackedVector2Array()
	var p: Dictionary = portals(id).get(portal_id, {})
	var pts: Variant = p.get("route")
	if pts is Array:
		for pt: Array in pts:
			out.append(Vector2(float(pt[0]), float(pt[1])))
	return out


## Whether a portal's route found no way round the rooms, and so is the
## straight line between the two portals (which the map dashes over rooms).
static func route_direct(id: String, portal_id: String) -> bool:
	return bool(portals(id).get(portal_id, {}).get("route_direct", false))


## Where a portal leads: [room id, portal id], or [] if nowhere.
static func target(id: String, portal_id: String) -> Array:
	var p: Dictionary = portals(id).get(portal_id, {})
	var to: Variant = p.get("to")
	return to if to is Array else []


## Forgets what was loaded, so the next call reads the file again. (Not
## called "reload": from outside, WorldData.reload() is the script's own
## Script.reload, which puts every static back as it was, `world` too.)
static func forget() -> void:
	_loaded = false
	_rooms = {}
