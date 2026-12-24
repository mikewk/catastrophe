class_name QuestData
extends RefCounted
## What quests, quest items, named enemies and NPCs there are, read from
## data/quests.json and data/npcs/<id>.json (written by hand; see
## docs/design/npcs-and-quests.md for their format, and check them with
## `python3 tools/quests.py check`, or edit them in tools/world_editor.py).
## How far the cat's got with them is Quests' business. (The test world's are
## in data/test/: see WorldData.use.)
##
## Anything marked `"draft": true` (a quest, an NPC, one conversation) is
## unfinished, and isn't in the game: it's dropped here, as it's read.

const ICONS := "res://assets/npcs/icons/%s.png"

static var _data := {}
static var _npcs := {}


static func _all() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(WorldData.folder() + "quests.json"))
		if parsed is Dictionary:
			_data = without_drafts(parsed, {}).data
		else:
			push_error("No quest data in %s" % WorldData.folder())
			_data = {"quests": {}}
	return _data


static func quests() -> Dictionary:
	return _all().get("quests", {})


static func quest(id: String) -> Dictionary:
	return quests().get(id, {})


static func steps(id: String) -> Array:
	return quest(id).get("steps", [])


static func item(id: String) -> Dictionary:
	return _all().get("items", {}).get(id, {})


static func item_ids() -> Array:
	return _all().get("items", {}).keys()


static func has_item(id: String) -> bool:
	return _all().get("items", {}).has(id)


static func equipment(id: String) -> Dictionary:
	return _all().get("equipment", {}).get(id, {})


static func has_equipment(id: String) -> bool:
	return _all().get("equipment", {}).has(id)


static func milestones() -> Dictionary:
	return _all().get("milestones", {})


static func foe(id: String) -> Dictionary:
	return _all().get("foes", {}).get(id, {})


static func door(id: String) -> Dictionary:
	return _all().get("doors", {}).get(id, {})


static func breakable(id: String) -> Dictionary:
	return _all().get("breakables", {}).get(id, {})


static func lesson(id: String) -> Dictionary:
	return _all().get("lessons", {}).get(id, {})


static func object(id: String) -> Dictionary:
	return _all().get("objects", {}).get(id, {})


## The choices of reward a quest gives, those of its bonus last.
static func choices(id: String) -> Array:
	return (quest(id).get("rewards", []) + quest(id).get("bonus", [])).filter(func(r: Dictionary) -> bool: return r.get("type", "") == "choice")


## The rooms a "reveal" reward puts on the map: a `room` (or a list), or all
## of a `zone`'s.
static func revealed(reward: Dictionary) -> Array:
	if reward.has("zone"):
		return WorldData.rooms().keys().filter(func(id: String) -> bool: return WorldData.room(id).get("zone", "") == reward.zone)
	var room: Variant = reward.get("room", [])
	return room if room is Array else [room]


static func npcs() -> Dictionary:
	if _npcs.is_empty():
		for file in DirAccess.get_files_at((WorldData.folder() + "npcs/")):
			if file.ends_with(".json"):
				var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string((WorldData.folder() + "npcs/") + file))
				if parsed is Dictionary:
					_npcs[file.get_basename()] = parsed
				else:
					push_error("Can't read %s%s" % [(WorldData.folder() + "npcs/"), file])
		_npcs = without_drafts({}, _npcs).npcs
	return _npcs


## Puts others in place of the game's own, for tests; with nothing given, the
## game's are read again.
static func use(data := {}, everyone := {}) -> void:
	var left := without_drafts(data.duplicate(true), everyone.duplicate(true))
	_data = left.data
	_npcs = left.npcs


## The same with no drafts: {data, npcs}. An NPC that borrows another's
## `look` gets its sprite too (a draft's look can still be borrowed).
static func without_drafts(data: Dictionary, everyone: Dictionary) -> Dictionary:
	var quests_left := {}
	for id: String in data.get("quests", {}):
		if not data.quests[id].get("draft", false):
			quests_left[id] = data.quests[id]
	if data.has("quests"):
		data.quests = quests_left
	var npcs_left := {}
	for id: String in everyone:
		var who: Dictionary = everyone[id]
		if who.get("draft", false):
			continue
		who.talks = who.get("talks", []).filter(func(t: Dictionary) -> bool: return not t.get("draft", false))
		if who.has("look") and everyone.has(who.look):
			who.sprite = everyone[who.look].get("sprite", {})
		npcs_left[id] = who
	return {"data": data, "npcs": npcs_left}


static func npc(id: String) -> Dictionary:
	return npcs().get(id, {})


static func npc_name(id: String) -> String:
	return npc(id).get("name", id.capitalize())


## Whose art an NPC is drawn with: its own, or the one whose `look` it
## borrows (until it has some).
static func look(id: String) -> String:
	return npc(id).get("look", id)


## The picture of an item, a piece of equipment or a kind of reward, or null.
## An item or piece of equipment can borrow another's (`icon`).
static func icon(id: String) -> Texture2D:
	var info := item(id) if has_item(id) else equipment(id)
	var path := ICONS % info.get("icon", id)
	return load(path) if ResourceLoader.exists(path) else null


## A reward in a few words: "Max energy +25".
static func reward_text(reward: Dictionary) -> String:
	match reward.get("type", ""):
		"max_heart":
			return "One more heart"
		"max_energy":
			return "Max energy +%d" % int(reward.get("amount", 25))
		"max_stamina":
			return "Max stamina +%d" % int(reward.get("amount", 5))
		"ability":
			return GameState.ability_display_name(StringName(str(reward.id)))
		"equipment":
			return equipment(reward.id).get("name", reward.id)
		"item":
			return item(reward.id).get("name", reward.id)
		"stamina_regen":
			return "Stamina returns %d%% faster" % int(reward.get("amount", 25))
		"stamina_cost":
			return "Moves take %d%% less stamina" % int(reward.get("amount", 10))
		"open", "milestone", "world":
			return reward.get("text", "")
		"reveal":
			var where: String = String(reward.zone).capitalize() if reward.has("zone") else ", ".join(revealed(reward).map(WorldData.room_name))
			return reward.get("text", "On the map: " + where)
		"bed":
			return reward.get("text", "%s the bed: %s" % ["No travel to" if reward.get("closed", false) else "Travel to", WorldData.room_name(reward.room)])
		"fast_travel":
			return "Fast travel between beds"
	return ""


## The picture for a reward, or null.
static func reward_icon(reward: Dictionary) -> Texture2D:
	match reward.get("type", ""):
		"equipment", "item":
			return icon(reward.id)
	return icon(reward.get("type", ""))
