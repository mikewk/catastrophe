class_name QuestData
extends RefCounted
## What quests, quest items, named enemies and NPCs there are, read from
## data/quests.json and data/npcs/<id>.json (written by hand; see
## docs/design/npcs-and-quests.md for their format, and check them with
## `python3 tools/quests.py check`). How far the cat's got with them is
## Quests' business.

const PATH := "res://data/quests.json"
const NPC_DIR := "res://data/npcs/"
const ICONS := "res://assets/npcs/icons/%s.png"

static var _data := {}
static var _npcs := {}


static func _all() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_data = parsed
		else:
			push_error("No quest data at %s" % PATH)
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


static func object(id: String) -> Dictionary:
	return _all().get("objects", {}).get(id, {})


static func npcs() -> Dictionary:
	if _npcs.is_empty():
		for file in DirAccess.get_files_at(NPC_DIR):
			if file.ends_with(".json"):
				var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(NPC_DIR + file))
				if parsed is Dictionary:
					_npcs[file.get_basename()] = parsed
				else:
					push_error("Can't read %s%s" % [NPC_DIR, file])
	return _npcs


static func npc(id: String) -> Dictionary:
	return npcs().get(id, {})


static func npc_name(id: String) -> String:
	return npc(id).get("name", id.capitalize())


## The picture of an item, a piece of equipment or a kind of reward, or null.
static func icon(id: String) -> Texture2D:
	var path := ICONS % id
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
		"open", "milestone":
			return reward.get("text", "")
		"fast_travel":
			return "Fast travel between beds"
	return ""


## The picture for a reward, or null.
static func reward_icon(reward: Dictionary) -> Texture2D:
	match reward.get("type", ""):
		"equipment", "item":
			return icon(reward.id)
	return icon(reward.get("type", ""))
