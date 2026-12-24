class_name Talks
extends RefCounted
## Which conversation an NPC has next. Each NPC's are listed in its file
## (data/npcs/<id>.json, "talks"), and the first that fits is had, taking
## them in this order:
##   hand_in    a quest it's ready to be given
##   objective  one that does an objective ("<quest>/<objective>")
##   offer      a quest it has to give
##   during     a word on a quest under way
##   (none)     small talk
## Any can have a `when` too (Quests.fits). Of the last two, ones not heard
## yet come first; heard again, a conversation's cut down to its `again`.
## Small talk marked `last` is only had when there's nothing else at all.

const KINDS := ["hand_in", "objective", "offer", "during"]


## The kind of conversation it is: one of KINDS, or "" for small talk.
static func kind(talk: Dictionary) -> String:
	for k: String in KINDS:
		if talk.has(k):
			return k
	return ""


## The quest it's about, or "".
static func quest_of(talk: Dictionary) -> String:
	return String(talk.get(kind(talk), "")).get_slice("/", 0)


static func fits(talk: Dictionary) -> bool:
	if not Quests.fits(talk.get("when", {})):
		return false
	var quest := quest_of(talk)
	match kind(talk):
		"hand_in":
			return Quests.state(quest) == Quests.READY
		"offer":
			return Quests.is_available(quest)
		"during":
			return Quests.state(quest) in [Quests.ACTIVE, Quests.READY]
		"objective":
			for o: Dictionary in Quests.current_step(quest).get("objectives", []):
				if o.id == String(talk.objective).get_slice("/", 1):
					return Quests.can_finish(quest, o)
			return false
	return true


## The conversation `npc` has now, or {} if it's got nothing to say.
static func pick(npc: String) -> Dictionary:
	var open: Array = QuestData.npc(npc).get("talks", []).filter(fits)
	for k: String in ["hand_in", "objective", "offer"]:
		for talk: Dictionary in open:
			if kind(talk) == k:
				return talk
	var heard := {}
	for k: String in ["during", ""]:
		for talk: Dictionary in open:
			if kind(talk) != k or talk.get("last", false):
				continue
			if not Quests.has_heard(npc, talk.id):
				return talk
			if heard.is_empty():
				heard = talk
	if heard.is_empty():
		for talk: Dictionary in open:
			if talk.get("last", false) and kind(talk) == "":
				return talk
	return heard


## What's said: all of it the first time, its `again` (if it has one) after.
static func lines(npc: String, talk: Dictionary) -> Array:
	return talk.again if talk.has("again") and Quests.has_heard(npc, talk.id) else talk.lines


## What shows over an NPC: "offer" (it has a quest to give), "ready" (one can
## be finished with it), "part" (it has a part in one), or "".
static func mark(npc: String) -> String:
	var talk := pick(npc)
	match kind(talk) if not talk.is_empty() else "":
		"hand_in":
			return "ready"
		"offer":
			return "offer"
		"objective":
			# The last thing the quest needs?
			var quest := quest_of(talk)
			if QuestData.quest(quest).has("hand_in") or Quests.step_index(quest) < QuestData.steps(quest).size() - 1:
				return "part"
			var objectives: Array = Quests.current_step(quest).objectives
			var mine: Dictionary = objectives.filter(func(o: Dictionary) -> bool: return o.id == String(talk.objective).get_slice("/", 1))[0]
			for o: Dictionary in objectives:
				if o == mine or o.get("optional", false) or Quests.is_objective_done(quest, o.id) or Quests.is_let_off(quest, o, objectives):
					continue
				if not mine.has("either") or o.get("either", "") != mine.either:
					return "part"
			return "ready"
	return ""
