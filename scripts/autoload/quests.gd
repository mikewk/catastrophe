extends Node
## The run's quests, autoloaded as `Quests`: how far each has got, the quest
## items the cat's carrying, the equipment it owns, and the story's
## milestones. Saved with the run (GameState.snapshot). What the quests are
## is QuestData's.
##
## A quest is LOCKED until what it `needs` is so, then AVAILABLE; it starts
## by talking to an NPC, picking up an item, coming into a room, or by
## itself. While it's ACTIVE its steps go one after another, a step's
## objectives in any order. With every step done it's READY to hand in to an
## NPC, or, with nobody to hand it in to, DONE at once. Quests can't be
## failed or missed.
##
## Things already done count when a quest starts: named enemies beaten, rooms
## visited, spots reached, things broken, beds found, items held, world flags. Talking, using
## things and beating so many of a kind of enemy count only from then on.

## Anything here has changed (NPCs, their icons, doors and the journal look
## again).
signal changed
signal started(id: String)
## An objective's got further, or is done.
signal progressed(id: String, objective: Dictionary)
## On to the next step (or, with them all done, ready to hand in).
signal stepped(id: String)
## Done, and the cat's been given `gains` (rewards, as in data/quests.json).
signal completed(id: String, gains: Array)
signal item_gained(id: String)
## One of the rewards on offer has been picked.
signal chosen(id: String, reward: Dictionary)
## The cat's broken something (a Breakable).
signal thing_broken(id: String)

const LOCKED := "locked"
const AVAILABLE := "available"
const ACTIVE := "active"
const READY := "ready"
const DONE := "done"

## What GameState's world flags for named enemies, picked-up items, doors,
## spots and things broken start with.
const FOE_FLAG := "foe:"
const ITEM_FLAG := "item:"
const DOOR_FLAG := "door:"
const SPOT_FLAG := "spot:"
const BREAK_FLAG := "broke:"
## And for things to use that have been, once (they stop shimmering).
const USED_FLAG := "used:"
## What the cat's thought to itself is noted as heard from ("self/<quest>_start").
const SELF := "self"

## Quests begun: id -> {state, step, done: {objective: true}, counts:
## {objective: n}, rests: how often the cat had rested when it was done}.
var _begun := {}
## Quest items held: id -> how many.
var items := {}
## Equipment owned (it does nothing until equipment's built): id -> true.
var gear := {}
## The story's milestones reached: id -> true.
var milestones := {}
## Conversations had ("<npc>/<conversation>"): the next time, they're brief.
## Each with how often the cat had rested, the first time.
var heard := {}
## Who's gone by another id in older saves: what they said still counts.
const RENAMED := {"biscuit": "izzy", "small_one": "maggie"}
## Rewards still to be picked from a few (type "choice"): [quest, which of its
## choices, from 0]. The QuestBanner asks.
var owed: Array[Array] = []
## The quest the debug controls work on.
var debug_quest := ""

var _settling := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.progress_changed.connect(_settle)
	GameState.room_visited.connect(_on_explored.bind("rooms"))
	GameState.bed_found.connect(_on_explored.bind("beds"))


## A new game's: none begun.
func reset() -> void:
	_begun.clear()
	items.clear()
	gear.clear()
	milestones.clear()
	heard.clear()
	owed.clear()
	changed.emit()


# --- How things stand -----------------------------------------------------------

func state(id: String) -> String:
	if _begun.has(id):
		return _begun[id].state
	return AVAILABLE if QuestData.quests().has(id) and fits(QuestData.quest(id).get("needs", {})) else LOCKED


func is_available(id: String) -> bool:
	return state(id) == AVAILABLE


## Quests begun, those in `states`, in the order data/quests.json has them.
func begun(states: Array) -> Array:
	return QuestData.quests().keys().filter(func(id: String) -> bool: return _begun.has(id) and _begun[id].state in states)


## The step an active quest's on, {} otherwise.
func current_step(id: String) -> Dictionary:
	if state(id) != ACTIVE:
		return {}
	var all := QuestData.steps(id)
	return all[mini(int(_begun[id].step), all.size() - 1)]


## The step's number, from 0 (past the last once they're all done).
func step_index(id: String) -> int:
	return int(_begun[id].step) if _begun.has(id) else 0


func is_objective_done(id: String, objective: String) -> bool:
	return _begun.has(id) and _begun[id].done.has(objective)


## Whether an objective needn't be done after all: it's one of a few any of
## which will do (they have the same `either`), and another of them's done.
func is_let_off(id: String, o: Dictionary, among: Array) -> bool:
	return o.has("either") and not is_objective_done(id, o.id) and among.any(func(other: Dictionary) -> bool:
			return other.get("either", "") == o.either and is_objective_done(id, other.id))


## Objectives of the step it's on, and any optional ones from steps before.
func open_objectives(id: String) -> Array:
	if not _begun.has(id) or _begun[id].state not in [ACTIVE, READY]:
		return []
	var out := []
	var all := QuestData.steps(id)
	for i in mini(step_index(id) + 1, all.size()):
		for o: Dictionary in all[i].objectives:
			if (i == step_index(id) and not is_let_off(id, o, all[i].objectives)) or o.get("optional", false):
				out.append(o)
	return out


## How far an objective's got: [so many, of how many].
func progress(id: String, o: Dictionary) -> Array:
	var need := int(o.get("count", 1))
	if is_objective_done(id, o.id):
		return [need, need]
	match o.type:
		"item", "deliver":
			return [mini(items.get(o.item, 0), need), need]
		"defeat":
			return [mini(int(_begun[id].counts.get(o.id, 0)), need), need]
		"explore":
			return [mini(found(o).size(), need), need]
	return [0, need]


## What an "explore" objective counts: rooms the cat's been in, or whose beds
## it's found (`what`), in a `zone` or anywhere.
static func found(o: Dictionary) -> Array:
	var seen: Dictionary = GameState.found_beds if o.what == "beds" else GameState.visited_rooms
	return seen.keys().filter(func(room: String) -> bool: return not o.has("zone") or WorldData.room(room).get("zone", "") == o.zone)


## Whether everything in `when` is so. Its keys (all optional):
##   quest         {quest: state, ...}; also "begun" (active, ready or done),
##                 "not_begun" and "not_done"
##   step          {quest: the id of the step it's on, ...}
##   milestone     one reached, or a list; no_milestone: not reached
##   ability       one found, or a list
##   item          {item: how many held, ...}
##   room          one visited, or a list
##   flag          a world flag that's set, or a list
##   equipment     a piece owned, or a list
##   quests_done   how many quests are done, at least
##   heard         a conversation had ("npc/conversation"), or a list
##   rested        the cat's rested since a quest was done, or since a
##                 conversation was first had ("npc/conversation"), or a list
##   cat           which it's playing as: "sam" or "rosie"
##   any           a list of these: at least one of them is so
##   none          a list of these: not one of them is
func fits(when: Dictionary) -> bool:
	for id: String in when.get("quest", {}):
		var now := state(id)
		var want: String = when.quest[id]
		var ok := now == want
		match want:
			"begun": ok = _begun.has(id)
			"not_begun": ok = not _begun.has(id)
			"not_done": ok = now != DONE
		if not ok:
			return false
	for id: String in when.get("step", {}):
		if current_step(id).get("id", "") != when.step[id]:
			return false
	for id: String in _listed(when.get("milestone")):
		if not milestones.has(id):
			return false
	for id: String in _listed(when.get("no_milestone")):
		if milestones.has(id):
			return false
	for id: String in _listed(when.get("ability")):
		if not GameState.has_ability(StringName(id)):
			return false
	for id: String in when.get("item", {}):
		if items.get(id, 0) < int(when.item[id]):
			return false
	for id: String in _listed(when.get("room")):
		if not GameState.visited_rooms.has(id):
			return false
	for id: String in _listed(when.get("flag")):
		if not GameState.has_world_flag(id):
			return false
	for id: String in _listed(when.get("equipment")):
		if not gear.has(id):
			return false
	if begun([DONE]).size() < int(when.get("quests_done", 0)):
		return false
	for id: String in _listed(when.get("heard")):
		if not heard.has(id):
			return false
	for id: String in _listed(when.get("rested")):
		if not has_rested_since(id):
			return false
	if when.has("cat") and when.cat != CATS[GameState.coat]:
		return false
	if when.has("any") and not (when["any"] as Array).any(fits):
		return false
	return not (when.get("none", []) as Array).any(fits)


## The coats, by the names conditions have for them.
const CATS := ["sam", "rosie"]


## Whether the cat's rested since a quest was done, or since a conversation
## ("npc/conversation") was first had. Not if it's yet to be.
func has_rested_since(what: String) -> bool:
	var then := -1
	if what.contains("/"):
		then = heard.get(what, -1)
	elif state(what) == DONE:
		then = _begun[what].get("rests", 0)
	return then >= 0 and GameState.rests > then


static func _listed(value: Variant) -> Array:
	return value if value is Array else ([] if value == null else [value])


## What the cat has to say to itself, if anything: {id, lines}. A quest's
## `thinks` has what it thinks once it's begun ("start") and once it's done
## ("done"). Each is thought once, then noted (hear, as from SELF).
func thought() -> Dictionary:
	for id: String in _begun:
		var thinks: Dictionary = QuestData.quest(id).get("thinks", {})
		var when := "done" if _begun[id].state == DONE else "start"
		if thinks.has(when) and not has_heard(SELF, "%s_%s" % [id, when]):
			return {"id": "%s_%s" % [id, when], "lines": thinks[when]}
	return {}


# --- What happens ----------------------------------------------------------------

## Starts a quest, if it's there to be started.
func start(id: String) -> bool:
	if not is_available(id):
		return false
	_begin(id)
	_touch()
	return true


func _begin(id: String) -> void:
	_begun[id] = {"state": ACTIVE, "step": 0, "done": {}, "counts": {}}
	started.emit(id)


## Hands in a quest that's ready.
func hand_in(id: String) -> void:
	if state(id) == READY:
		_complete(id)
		_touch()


## An objective done by talking to its NPC (or bringing them something, which
## goes).
func finish_objective(id: String, objective: String) -> void:
	for o: Dictionary in current_step(id).get("objectives", []):
		if o.id != objective or is_objective_done(id, objective) or not can_finish(id, o):
			continue
		if o.type == "deliver":
			take_item(o.item, int(o.get("count", 1)))
		_mark_done(id, o)
		_touch()
		return


## Whether talking now would do it (there's enough to deliver).
func can_finish(id: String, o: Dictionary) -> bool:
	return not is_objective_done(id, o.id) and not is_let_off(id, o, current_step(id).get("objectives", [])) and (o.type != "deliver" or items.get(o.item, 0) >= int(o.get("count", 1)))


func add_item(id: String, count := 1) -> void:
	items[id] = int(items.get(id, 0)) + count
	item_gained.emit(id)
	_touch()


func take_item(id: String, count := 1) -> void:
	items[id] = int(items.get(id, 0)) - count
	if items[id] <= 0:
		items.erase(id)


## Something in the world's been used (a WorldObject).
func use_object(object: String) -> void:
	_for_open(func(id: String, o: Dictionary) -> void:
			if o.type == "use" and o.get("object", "") == object:
				_mark_done(id, o))
	_touch()


## The cat's come to a marked spot (a QuestSpot).
func reach_spot(spot: String) -> void:
	if not GameState.has_world_flag(SPOT_FLAG + spot):
		GameState.set_world_flag(SPOT_FLAG + spot)
		_touch()


## The cat's broken something (a Breakable).
func break_thing(thing: String) -> void:
	if not GameState.has_world_flag(BREAK_FLAG + thing):
		thing_broken.emit(thing)
		GameState.set_world_flag(BREAK_FLAG + thing)
		_touch()


## Somewhere new, or a bed that's not been found before.
func _on_explored(room: String, what: String) -> void:
	_for_open(func(id: String, o: Dictionary) -> void:
			if o.type == "explore" and o.what == what and found(o).has(room) and progress(id, o)[0] < int(o.count):
				progressed.emit(id, o))


## Whether an enemy beaten is one a "defeat" objective's after. `how` is what's
## known of it: the `room` it was in, its `rank` and the `move` that did it.
static func counts_for(o: Dictionary, creature_id: String, how: Dictionary) -> bool:
	if not creature_id.begins_with(o.creature):
		return false
	var room: String = how.get("room", "")
	if o.get("room", room) != room or (o.has("zone") and WorldData.room(room).get("zone", "") != o.zone):
		return false
	if o.has("rank") and int(how.get("rank", 0)) < {"elite": Enemy.Rank.ELITE, "ultra": Enemy.Rank.ULTRA}[o.rank]:
		return false
	return not o.has("with") or is_move(how.get("move", ""), o.with)


## Whether a `move` (Hitbox.move) is what's `wanted`: "scratch" is any of
## them, and "pounce" takes in its slam.
static func is_move(move: String, wanted: String) -> bool:
	return move == wanted or (wanted == "scratch" and move.begins_with("scratch")) or (wanted == "pounce" and move == "slam")


## The cat's beaten an enemy placed in a room of the world (`how`: see
## counts_for).
func beat(creature_id: String, foe_id := "", how := {}) -> void:
	_for_open(func(id: String, o: Dictionary) -> void:
			if o.type == "defeat" and counts_for(o, creature_id, how):
				_begun[id].counts[o.id] = int(_begun[id].counts.get(o.id, 0)) + 1
				if progress(id, o)[0] < int(o.count):
					progressed.emit(id, o))
	if foe_id != "":
		GameState.set_world_flag(FOE_FLAG + foe_id)
	_touch()


## Every open objective not yet done, of every quest under way.
func _for_open(what: Callable) -> void:
	for id: String in _begun.keys():
		for o: Dictionary in open_objectives(id):
			if not is_objective_done(id, o.id):
				what.call(id, o)


## The cat's come into a room: quests that start there do.
func enter_room(room: String) -> void:
	for id: String in QuestData.quests():
		if room != "" and QuestData.quest(id).get("start", {}).get("room", "") == room and is_available(id):
			_begin(id)
			_touch()


func reach_milestone(id: String) -> void:
	milestones[id] = true


func hear(npc: String, conversation: String) -> void:
	var what := "%s/%s" % [npc, conversation]
	if not heard.has(what):
		heard[what] = GameState.rests
	GameState.progress_changed.emit()


func has_heard(npc: String, conversation: String) -> bool:
	return heard.has("%s/%s" % [npc, conversation])


## Something here's changed: see what follows, tell everyone, save.
func _touch() -> void:
	if not _settling:
		_settle()
		changed.emit()
		GameState.progress_changed.emit()


## Moves every quest on as far as it'll go.
func _settle() -> void:
	if _settling:
		return
	_settling = true
	var moved := false
	var again := true
	while again:
		again = false
		for id: String in _begun.keys():
			again = _move_on(id) or again
		for id: String in QuestData.quests():
			var how: Dictionary = QuestData.quest(id).get("start", {})
			if (how.get("auto", false) or items.has(how.get("item", ""))) and is_available(id):
				_begin(id)
				again = true
		moved = moved or again
	_settling = false
	if moved:
		changed.emit()
		GameState.progress_changed.emit()


func _move_on(id: String) -> bool:
	var q: Dictionary = _begun[id]
	if q.state not in [ACTIVE, READY]:
		return false
	var moved := false
	for o: Dictionary in open_objectives(id):
		if not q.done.has(o.id) and _is_met(id, o):
			_mark_done(id, o)
			moved = true
	if q.state == READY:
		return moved
	for o: Dictionary in current_step(id).objectives:
		if not q.done.has(o.id) and not o.get("optional", false) and not is_let_off(id, o, current_step(id).objectives):
			return moved
	q.step = int(q.step) + 1
	if q.step < QuestData.steps(id).size():
		stepped.emit(id)
	elif QuestData.quest(id).has("hand_in"):
		q.state = READY
		stepped.emit(id)
	else:
		_complete(id)
	return true


## Whether an objective's met by how things are (those done by doing
## something are marked as it's done).
func _is_met(id: String, o: Dictionary) -> bool:
	match o.type:
		"item", "defeat", "explore":
			var p := progress(id, o)
			return p[0] >= p[1]
		"foe":
			return GameState.has_world_flag(FOE_FLAG + o.foe)
		"room":
			return GameState.visited_rooms.has(o.room)
		"spot":
			return GameState.has_world_flag(SPOT_FLAG + o.spot)
		"break":
			return GameState.has_world_flag(BREAK_FLAG + o.breakable)
		"use":
			return o.has("flag") and GameState.has_world_flag(o.flag)
	return false


func _mark_done(id: String, o: Dictionary) -> void:
	_begun[id].done[o.id] = true
	progressed.emit(id, o)


func _complete(id: String) -> void:
	_begun[id].state = DONE
	_begun[id].rests = GameState.rests
	var gains: Array = QuestData.quest(id).get("rewards", []).duplicate()
	if has_done_extras(id):
		gains.append_array(QuestData.quest(id).get("bonus", []))
	var choices := 0
	for r: Dictionary in gains:
		if r.type == "choice":
			owed.append([id, choices])
			choices += 1
		else:
			give(r)
	completed.emit(id, gains)


## What the cat has to pick from now: the rewards of the first choice it's
## owed ([] if there's none).
func options() -> Array:
	return QuestData.choices(owed[0][0])[owed[0][1]].of if not owed.is_empty() else []


## Picks one of them, which it's given.
func choose(which: int) -> void:
	var reward: Dictionary = options()[which]
	var id: String = owed.pop_front()[0]
	give(reward)
	chosen.emit(id, reward)
	_touch()


## Whether every optional objective's done (and there were some).
func has_done_extras(id: String) -> bool:
	var extras := 0
	for s: Dictionary in QuestData.steps(id):
		for o: Dictionary in s.objectives:
			if o.get("optional", false):
				extras += 1
				if not is_objective_done(id, o.id):
					return false
	return extras > 0


## Gives the cat one reward (from a quest, or an item that's one itself), but
## for a "choice", which it's asked about (`owed`).
func give(reward: Dictionary) -> void:
	match reward.type:
		"max_heart":
			GameState.add_max_heart()
		"max_energy":
			GameState.add_max_energy(float(reward.get("amount", 25)))
		"max_stamina":
			GameState.add_max_stamina(float(reward.get("amount", 5)))
		"stamina_regen":
			GameState.add_stamina_regen_bonus(float(reward.get("amount", 25)) / 100.0)
		"stamina_cost":
			GameState.add_stamina_cost_reduction(float(reward.get("amount", 10)) / 100.0)
		"ability":
			GameState.unlock_ability(StringName(str(reward.id)))
		"equipment":
			gear[reward.id] = true
		"item":
			items[reward.id] = int(items.get(reward.id, 0)) + int(reward.get("count", 1))
		"milestone":
			reach_milestone(reward.id)
		"open":
			GameState.set_world_flag(DOOR_FLAG + reward.door)
		"fast_travel":
			GameState.set_fast_travel(true)
		"reveal":
			GameState.reveal_rooms(QuestData.revealed(reward))
		"world":
			GameState.set_world_flag(reward.flag)
		"bed":
			GameState.set_bed_closed(reward.room, reward.get("closed", false))


# --- NPCs -------------------------------------------------------------------------

## The room an NPC's in now ("" for nowhere): the first of its places whose
## `when` is so.
func npc_room(id: String) -> String:
	for place: Dictionary in QuestData.npc(id).get("places", []):
		if fits(place.get("when", {})):
			return place.room
	return ""


## The rooms the map marks for a quest: where the NPC, thing, named enemy or
## spot an objective's about is. (Only in rooms the map shows.)
func marked_rooms(id: String) -> Array:
	var out := []
	if state(id) == READY:
		out.append([npc_room(QuestData.quest(id).hand_in), "npcs", QuestData.quest(id).hand_in])
	elif state(id) == ACTIVE:
		for o: Dictionary in current_step(id).objectives:
			if is_objective_done(id, o.id) or is_let_off(id, o, current_step(id).objectives):
				continue
			match o.type:
				"talk", "deliver":
					out.append([npc_room(o.npc), "npcs", o.npc])
				"use":
					if o.has("object"):
						out.append([WorldData.room_with("objects", o.object), "objects", o.object])
				"foe":
					out.append([WorldData.room_with("foes", o.foe), "foes", o.foe])
				"spot":
					out.append([WorldData.room_with("spots", o.spot), "spots", o.spot])
				"break":
					out.append([WorldData.room_with("breakables", o.breakable), "breakables", o.breakable])
	return out.filter(func(m: Array) -> bool: return m[0] != "")


# --- Saving -----------------------------------------------------------------------

func snapshot() -> Dictionary:
	return {
		"begun": _begun.duplicate(true),
		"items": items.duplicate(),
		"gear": gear.keys(),
		"milestones": milestones.keys(),
		"heard": heard.duplicate(),
		"owed": owed.duplicate(true),
	}


## Puts back what snapshot gave (a run saved before there were quests has
## none). What's no longer in the game is left out, and a quest whose steps
## have changed since carries on from the step it was on.
func restore(run: Variant) -> void:
	reset()
	if not run is Dictionary:
		return
	var saved: Variant = run.get("begun")
	if saved is Dictionary:
		for id: Variant in saved:
			var q: Variant = saved[id]
			if not QuestData.quests().has(id) or not q is Dictionary or q.get("state") not in [ACTIVE, READY, DONE]:
				continue
			var last := QuestData.steps(id).size()
			var entry := {"state": q.state, "step": clampi(_whole(q.get("step")), 0, last), "done": {}, "counts": {}}
			if entry.state == READY and not QuestData.quest(id).has("hand_in"):
				entry.state = ACTIVE
			if entry.state == ACTIVE:
				entry.step = mini(entry.step, last - 1)
			if q.get("done") is Dictionary:
				for o: Variant in q.done:
					entry.done[str(o)] = true
			if q.get("counts") is Dictionary:
				for o: Variant in q.counts:
					entry.counts[str(o)] = maxi(_whole(q.counts[o]), 0)
			if entry.state == DONE:
				entry.rests = maxi(_whole(q.get("rests")), 0)
			_begun[id] = entry
	saved = run.get("items")
	if saved is Dictionary:
		for id: Variant in saved:
			if QuestData.has_item(str(id)) and _whole(saved[id]) > 0:
				items[str(id)] = _whole(saved[id])
	for id: Variant in _listed(run.get("gear")):
		if QuestData.has_equipment(str(id)):
			gear[str(id)] = true
	for id: Variant in _listed(run.get("milestones")):
		if QuestData.milestones().has(id):
			milestones[id] = true
	saved = run.get("heard")  # a list in older saves, with no word of when
	for id: Variant in (saved.keys() if saved is Dictionary else _listed(saved)):
		var had := str(id)
		var npc := had.get_slice("/", 0)
		if RENAMED.has(npc):
			had = RENAMED[npc] + had.trim_prefix(npc)
		heard[had] = maxi(_whole(saved[id]), 0) if saved is Dictionary else 0
	for o: Variant in _listed(run.get("owed")):
		if o is Array and o.size() == 2 and state(str(o[0])) == DONE and _whole(o[1]) in range(QuestData.choices(str(o[0])).size()):
			owed.append([str(o[0]), _whole(o[1])])
	_settle()
	changed.emit()


static func _whole(value: Variant) -> int:
	return int(value) if (value is float or value is int) and is_finite(value) else 0


# --- Debug controls -----------------------------------------------------------------

## The quest the debug controls are on, and how it stands, in a line.
func debug_text() -> String:
	var id := debug_choice()
	var line := "%s: %s" % [QuestData.quest(id).get("title", id), state(id)]
	if state(id) == ACTIVE:
		line += " (step %d of %d)" % [step_index(id) + 1, QuestData.steps(id).size()]
	return line


func debug_choice() -> String:
	if not QuestData.quests().has(debug_quest):
		debug_quest = QuestData.quests().keys()[0]
	return debug_quest


func debug_pick(by: int) -> void:
	var all := QuestData.quests().keys()
	debug_quest = all[wrapi(all.find(debug_choice()) + by, 0, all.size())]


## Starts it (whatever it needs), does everything its step asks for, or
## hands it in.
func debug_step() -> void:
	var id := debug_choice()
	match state(id):
		LOCKED, AVAILABLE:
			_begin(id)
		ACTIVE:
			for o: Dictionary in current_step(id).objectives:
				if not is_objective_done(id, o.id) and not o.get("optional", false) and not is_let_off(id, o, current_step(id).objectives):
					_mark_done(id, o)
		READY:
			_complete(id)
	_touch()


## Forgets the quest, and what it's about: its items, its named enemies and
## spots, what its NPCs have said. (What it gave stays given.)
func debug_reset() -> void:
	var id := debug_choice()
	_begun.erase(id)
	owed.assign(owed.filter(func(o: Array) -> bool: return o[0] != id))
	var about: Array = [QuestData.quest(id).get("start", {}).get("item", "")]
	for s: Dictionary in QuestData.steps(id):
		for o: Dictionary in s.objectives:
			if o.type == "foe":
				GameState.clear_world_flags(FOE_FLAG + o.foe)
			elif o.type == "spot":
				GameState.clear_world_flags(SPOT_FLAG + o.spot)
			elif o.type == "break":
				GameState.clear_world_flags(BREAK_FLAG + o.breakable)
			about.append(o.get("item", ""))
	for item: String in about:
		if item != "":
			items.erase(item)
			GameState.clear_world_flags(ITEM_FLAG + item + ":")
	for npc: String in QuestData.npcs():
		for talk: Dictionary in QuestData.npc(npc).get("talks", []):
			if Talks.quest_of(talk) == id:
				heard.erase("%s/%s" % [npc, talk.id])
	_touch()
