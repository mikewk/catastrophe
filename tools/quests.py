#!/usr/bin/env python3
"""Checks the quests and NPCs (data/quests.json, data/npcs/<id>.json) against
each other, the rooms' decor files (tools/rooms/) and the game's art, so a
mistyped id shows up here rather than as a quest that can't be finished.

  python3 tools/quests.py check     # what's wrong; also the tools' self-tests

It looks for: names of quests, items, NPCs, rooms, objects, doors, named
enemies, milestones, abilities or equipment that don't exist or aren't placed
in any room; needs that go round in circles; quests nobody offers or takes
in; objectives by talking with no conversation to do them; items there aren't
enough of; conversations with no way to be had, replies too long for the
bubble; NPCs in reach of a bed, a ladder or each other, or too near an enemy;
art that's missing.

Anything marked `"draft": true` (a quest, an NPC, a conversation) isn't in the
game, so what's wrong with it is only counted, not failed. A quest's own
conversations are drafts while it is.

Edit it all in the world editor (python3 tools/world_editor.py), which shows
these as you go. What the files hold is described in
docs/design/npcs-and-quests.md.
"""
import copy
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import quest_files  # noqa: E402

STATES = ["locked", "available", "active", "ready", "done", "begun", "not_begun", "not_done"]
WHEN = ["quest", "step", "milestone", "no_milestone", "ability", "item", "room", "flag", "equipment", "quests_done", "heard", "rested", "cat", "any", "none"]
KINDS = ["hand_in", "objective", "offer", "during"]
OBJECTIVES = {"item": ["item"], "deliver": ["item", "npc"], "defeat": ["creature", "count"], "foe": ["foe"],
              "room": ["room"], "spot": ["spot"], "break": ["breakable"], "explore": ["what", "count"], "talk": ["npc"], "use": []}
# How an enemy has to be beaten (`with`; Quests.is_move).
MOVES = ["scratch", "scratch_down", "scratch_up", "pounce", "slam", "spin", "dash_attack"]
CATS = ["sam", "rosie"]
# What a lesson's words can name (Lesson.words).
CONTROLS = ["move", "up", "down", "jump", "attack", "special", "pause"]
REWARDS = {"max_heart": [], "max_energy": [], "max_stamina": [], "stamina_regen": [], "stamina_cost": [], "ability": ["id"], "equipment": ["id"], "item": ["id"],
           "milestone": ["id"], "open": ["door", "text"], "fast_travel": [], "reveal": [], "world": ["flag", "text"], "bed": ["room"], "choice": ["of"]}
MOODS = ["plain", "happy", "cross"]
REPLY_LETTERS = 26
SLOTS = ["hat", "collar", "boots"]
NPC_KINDS = ["cat", "mouse", "dog", "human", "spirit"]
ID = re.compile(r"^[a-z][a-z0-9_]*$")


# What something without it's told it needs.
NEEDS = {"title": "a title", "name": "a name", "about": "a few words on what it's about", "start": "something to start it", "steps": "a step",
         "kind": "a kind", "places": "somewhere to live", "talks": "something to say"}


def listed(v):
    return v if isinstance(v, list) else [] if v is None else [v]


def dicts(v):
    """The dictionaries in a list (a half-written file may have anything)."""
    return [x for x in v if isinstance(x, dict)] if isinstance(v, list) else []


def all_rewards(box):
    """A quest's (or an item's) rewards, with what there is to choose from."""
    out = [r for key in ("rewards", "bonus", "gives") for r in dicts(box.get(key))]
    return out + [x for r in out if r.get("type") == "choice" for x in dicts(r.get("of"))]


def quest_of(talk):
    for k in KINDS:
        if talk.get(k):
            return str(talk[k]).split("/")[0]
    return ""


class Checker:
    """Checks a model (quest_files.load_model). `problems` are dicts: what it's
    in (`kind`, `id`, and `sub`, a conversation), `where` and `what` to say,
    and whether that's a `draft`."""

    def __init__(self, model, context):
        self.model, self.context = model, context
        self.data, self.npcs = model["data"], model["npcs"]
        self.placed = quest_files.placed(model)
        self.quests = self.data.get("quests", {})
        self.problems = []
        self.scope = ("", "", "")

    # --- Drafts ---

    def is_draft(self, quest):
        return bool(self.quests.get(quest, {}).get("draft"))

    def is_draft_npc(self, npc):
        return bool(self.npcs.get(npc, {}).get("draft"))

    def _in_draft(self):
        kind, id, sub = self.scope
        if kind == "quest":
            return self.is_draft(id)
        if kind == "npc":
            if self.is_draft_npc(id):
                return True
            for t in dicts(self.npcs.get(id, {}).get("talks")):
                if sub and t.get("id") == sub:
                    return bool(t.get("draft")) or self.is_draft(quest_of(t))
        return False

    def bad(self, where, what):
        kind, id, sub = self.scope
        self.problems.append({"kind": kind, "id": id, "sub": sub, "where": where, "what": what, "draft": self._in_draft()})

    def known(self, where, kind, id, table):
        if not isinstance(id, str) or id not in table:
            self.bad(where, "no %s chosen" % kind if id in (None, "") else "no %s called %r" % (kind, id))
            return False
        return True

    def section(self, name):
        return self.data.get(name, {})

    def steps(self, quest):
        return dicts(self.quests.get(quest, {}).get("steps"))

    def objectives(self, quest):
        return [o for s in self.steps(quest) for o in dicts(s.get("objectives"))]

    # --- Pieces ---

    def when(self, where, when):
        if not isinstance(when, dict):
            return self.bad(where, "a condition is {...}")
        for key in when:
            if key not in WHEN:
                self.bad(where, "unknown condition %r" % key)
        for q, state in when.get("quest", {}).items():
            self.known(where, "quest", q, self.quests)
            if state not in STATES:
                self.bad(where, "unknown quest state %r" % state)
        for q, step in when.get("step", {}).items():
            if self.known(where, "quest", q, self.quests):
                self.known(where, "step of %s" % q, step, [s.get("id") for s in self.steps(q)])
        for m in listed(when.get("milestone")) + listed(when.get("no_milestone")):
            self.known(where, "milestone", m, self.section("milestones"))
        for a in listed(when.get("ability")):
            self.known(where, "ability", a, self.context["abilities"])
        for i in when.get("item", {}):
            self.known(where, "item", i, self.section("items"))
        for r in listed(when.get("room")):
            self.known(where, "room", r, self.context["rooms"])
        for e in listed(when.get("equipment")):
            self.known(where, "equipment", e, self.section("equipment"))
        for f in listed(when.get("flag")):
            self.flag(where, f)
        for t in listed(when.get("heard")):
            self.conversation(where, t)
        for r in listed(when.get("rested")):
            if "/" in str(r):
                self.conversation(where, r)
            else:
                self.known(where, "quest", r, self.quests)
        if "cat" in when and when["cat"] not in CATS:
            self.bad(where, "the cat is one of %s" % ", ".join(CATS))
        if "quests_done" in when:
            n = when["quests_done"]
            if not isinstance(n, int) or isinstance(n, bool) or n < 1:
                self.bad(where, "how many quests done is a whole number, 1 or more")
            elif n > len(self.quests):
                self.bad(where, "waits for %d quests done, and there are %d" % (n, len(self.quests)))
        for key in ("any", "none"):
            if key in when and not dicts(when[key]):
                self.bad(where, "%r needs a condition in it" % key)
            for w in dicts(when.get(key)):
                if not w:
                    self.bad(where, "a condition in %r is empty" % key)
                self.when(where, w)
        return None

    def conversation(self, where, name):
        npc, _, id = str(name).partition("/")
        if self.known(where, "NPC", npc, self.npcs):
            self.known(where, "conversation of %s" % npc, id, [t.get("id") for t in dicts(self.npcs[npc].get("talks"))])

    def flag(self, where, flag):
        """A world flag that something sets."""
        kind, _, id = str(flag).partition(":")
        table = {"foe": "foes", "door": "doors", "spot": "spots", "broke": "breakables"}.get(kind)
        if kind == "rested":
            if self.known(where, "room", id, self.context["rooms"]) and not self.context["rooms"][id].get("bed"):
                self.bad(where, "%s has no bed to rest in" % id)
        elif table:
            self.known(where, {"foe": "named enemy"}.get(kind, kind), id, self.section(table))
        elif kind != "item" and flag not in self.context.get("switches", {}):
            self.bad(where, "nothing chosen to have changed" if not flag else "nothing in the world sets the flag %r" % flag)

    def zone(self, where, zone):
        return self.known(where, "zone", zone, {r.get("zone") for r in self.context["rooms"].values()})

    def reward(self, where, r):
        kind = r.get("type")
        if kind not in REWARDS:
            return self.bad(where, "unknown reward %r" % kind)
        for key in REWARDS[kind]:
            if not r.get(key):
                return self.bad(where, "its %s reward needs %r" % (kind.replace("_", " "), key))
        if kind == "choice":
            of = dicts(r["of"])
            if not 2 <= len(of) <= 4:
                self.bad(where, "a choice is of 2 to 4 rewards, not %d" % len(of))
            for x in of:
                if x.get("type") == "choice":
                    self.bad(where, "a choice can't have another in it")
                elif x.get("type") == "milestone" and not x.get("text"):
                    self.bad(where, "a milestone to choose needs its text")
                else:
                    self.reward(where, x)
            return None
        if kind == "world":
            if r["flag"] not in self.context.get("switches", {}):
                self.bad(where, "no valve or cracked floor %r" % r["flag"])
        elif kind == "bed":
            if self.known(where, "room", r["room"], self.context["rooms"]) and not self.context["rooms"][r["room"]].get("bed"):
                self.bad(where, "%s has no bed" % r["room"])
        elif kind == "reveal":
            if bool(r.get("zone")) == bool(r.get("room")):
                self.bad(where, "a map is of a zone, or of rooms")
            elif r.get("zone"):
                self.zone(where, r["zone"])
            for room in listed(r.get("room")):
                self.known(where, "room", room, self.context["rooms"])
        if kind == "stamina_cost" and isinstance(r.get("amount"), (int, float)) and r["amount"] > 90:
            self.bad(where, "moves can't take more than 90% less stamina")
        if "amount" in r and (not isinstance(r["amount"], (int, float)) or r["amount"] <= 0):
            self.bad(where, "its %s reward needs an amount above 0" % kind)
        tables = {"ability": self.context["abilities"], "equipment": self.section("equipment"),
                  "item": self.section("items"), "milestone": self.section("milestones")}
        if kind in tables:
            self.known(where, kind, r["id"], tables[kind])
        elif kind == "open" and self.known(where, "door", r["door"], self.section("doors")) and r["door"] not in self.placed["door"]:
            self.bad(where, "door %r isn't in any room" % r["door"])
        return None

    def talks(self, kind):
        """Everyone's conversations of a kind that are in the game (or would
        be, once their quest is)."""
        return [(n, t) for n, npc in self.npcs.items() if not npc.get("draft")
                for t in dicts(npc.get("talks")) if t.get(kind) and not t.get("draft")]

    def someone(self, where, npc):
        """Whether an NPC exists and isn't a draft."""
        if not self.known(where, "NPC", npc, self.npcs):
            return False
        if self.is_draft_npc(npc):
            self.bad(where, "%s is a draft, so isn't in the game" % npc)
            return False
        return True

    def quest(self, id, q):
        if not ID.match(id):
            self.bad(id, "an id is small letters, digits and _")
        for key in ("title", "about", "start", "steps"):
            if not q.get(key):
                self.bad(id, "needs %s" % NEEDS[key])
        self.when(id, q.get("needs", {}))
        for n, state in q.get("needs", {}).get("quest", {}).items():
            if self.is_draft(n) and state in ("done", "begun", "active", "ready", "available"):
                self.bad(id, "waits for %r, which is a draft" % n)
        start = q.get("start") or {}
        if "npc" in start:
            if self.someone(id, start["npc"]) and start["npc"] not in [n for n, t in self.talks("offer") if t["offer"] == id]:
                self.bad(id, "%s has no conversation offering it" % start["npc"])
        elif "item" in start:
            if self.known(id, "item", start["item"], self.section("items")) and start["item"] not in self.placed["item"]:
                self.bad(id, "it starts with %r, which isn't in any room" % start["item"])
        elif "room" in start:
            self.known(id, "room", start["room"], self.context["rooms"])
        elif start and not start.get("auto"):
            self.bad(id, "nothing starts it")
        for key, lines in (q.get("thinks") or {}).items():
            if key not in ("start", "done"):
                self.bad(id, "the cat thinks at the start, or once it's done, not at %r" % key)
            self.lines(id, lines)
            if not lines or any("replies" in line for line in dicts(lines)):
                self.bad(id, "what the cat thinks is just lines")
        seen, step_ids = set(), set()
        for step in self.steps(id):
            if step.get("id") in step_ids or not step.get("id"):
                self.bad(id, "each step needs an id of its own")
            step_ids.add(step.get("id"))
            if all(o.get("optional") for o in dicts(step.get("objectives"))):
                self.bad(id, "step %r needs an objective%s" % (step.get("id"), " that isn't optional" if step.get("objectives") else ""))
            for o in dicts(step.get("objectives")):
                self.objective(id, o, seen)
            groups = [o["either"] for o in dicts(step.get("objectives")) if o.get("either")]
            for g in sorted(set(map(str, groups))):
                if list(map(str, groups)).count(g) < 2:
                    self.bad(id, "step %r: %r is the only way there is, so it isn't one of a few" % (step.get("id"), g))
        hand_in = q.get("hand_in")
        if hand_in and self.someone(id, hand_in) and hand_in not in [n for n, t in self.talks("hand_in") if t["hand_in"] == id]:
            self.bad(id, "%s has no conversation taking it in" % hand_in)
        if not q.get("rewards"):
            self.bad(id, "needs a reward")
        extras = any(o.get("optional") for o in self.objectives(id))
        if bool(q.get("bonus")) != extras:
            self.bad(id, "it has a bonus but no optional objective to earn it" if q.get("bonus") else "it has an optional objective but no bonus for it")
        for r in dicts(q.get("rewards")) + dicts(q.get("bonus")):
            self.reward(id, r)

    def objective(self, id, o, seen):
        where = "%s/%s" % (id, o.get("id"))
        if not o.get("id") or o["id"] in seen:
            self.bad(where, "each objective needs an id of its own")
        seen.add(o.get("id"))
        if o.get("either") and o.get("optional"):
            self.bad(where, "it's optional, or one of a few ways, not both")
        if not o.get("text"):
            self.bad(where, "needs its words for the journal")
        kind = o.get("type")
        if kind not in OBJECTIVES:
            return self.bad(where, "unknown objective type %r" % kind)
        for key in OBJECTIVES[kind]:
            if not o.get(key):
                return self.bad(where, "its %s isn't chosen" % key)
        if o.get("zone") and kind in ("defeat", "explore") and not self.zone(where, o["zone"]):
            return None
        if "count" in o and (not isinstance(o["count"], int) or o["count"] < 1):
            return self.bad(where, "how many is a whole number, 1 or more")
        if "item" in o and self.known(where, "item", o["item"], self.section("items")):
            here = len(self.placed["item"].get(o["item"], []))
            if here < o.get("count", 1):
                self.bad(where, "asks for %d of %r, but the rooms have %d" % (o.get("count", 1), o["item"], here))
        if "npc" in o and self.someone(where, o["npc"]):
            if (o["npc"], where) not in [(n, t["objective"]) for n, t in self.talks("objective")]:
                self.bad(where, "%s has no conversation doing it" % o["npc"])
        if kind == "room":
            self.known(where, "room", o["room"], self.context["rooms"])
        elif kind == "defeat":
            self.defeat(where, o)
        elif kind == "explore":
            if o["what"] not in ("rooms", "beds"):
                return self.bad(where, "explores rooms or beds, not %r" % o["what"])
            there = [r for r in self.context["rooms"].values() if o.get("zone", r.get("zone")) == r.get("zone") and (o["what"] == "rooms" or r.get("bed"))]
            if len(there) < o["count"]:
                self.bad(where, "asks for %d %s, but there are %d" % (o["count"], o["what"], len(there)))
        elif kind == "spot" and self.known(where, "spot", o["spot"], self.section("spots")) and o["spot"] not in self.placed["spot"]:
            self.bad(where, "spot %r isn't in any room" % o["spot"])
        elif kind == "break" and self.known(where, "breakable", o["breakable"], self.section("breakables")) and o["breakable"] not in self.placed["breakable"]:
            self.bad(where, "breakable %r isn't in any room" % o["breakable"])
        elif kind == "foe" and self.known(where, "named enemy", o["foe"], self.section("foes")) and o["foe"] not in self.placed["foe"]:
            self.bad(where, "named enemy %r isn't in any room" % o["foe"])
        elif kind == "use":
            if not o.get("object") and not o.get("flag"):
                self.bad(where, "what to use isn't chosen")
            if o.get("object") and self.known(where, "object", o["object"], self.section("objects")) and o["object"] not in self.placed["object"]:
                self.bad(where, "object %r isn't in any room" % o["object"])
            if o.get("flag"):
                self.flag(where, o["flag"])
        return None

    def defeat(self, where, o):
        """So many of a kind of enemy: there have to be some of them, and as
        strong, where they're asked for. (They come back when the cat rests,
        so one's enough.)"""
        if not any(c.startswith(o["creature"]) for c in self.context["creatures"]):
            return self.bad(where, "no creature starting with %r" % o["creature"])
        if o.get("rank", "elite") not in quest_files.RANKS[1:]:
            return self.bad(where, "a rank to beat is elite or ultra, not %r" % o["rank"])
        if o.get("with", MOVES[0]) not in MOVES:
            return self.bad(where, "no move called %r" % o["with"])
        if o.get("room") and o.get("zone"):
            return self.bad(where, "in a room, or in a zone, not both")
        if o.get("room") and not self.known(where, "room", o["room"], self.context["rooms"]):
            return None
        least = quest_files.RANKS.index(o.get("rank", "normal"))
        for room, info in self.context["rooms"].items():
            if o.get("room", room) == room and o.get("zone", info.get("zone")) == info.get("zone"):
                if any(e["id"].startswith(o["creature"]) and quest_files.RANKS.index(e.get("rank", "normal")) >= least for e in self.context["enemies"].get(room, [])):
                    return None
        return self.bad(where, "there's no %s%s%s to beat (named enemies don't come back, so don't count)" % (
            o["rank"] + " " if o.get("rank") else "", o["creature"], " in " + (o.get("room") or o.get("zone")) if o.get("room") or o.get("zone") else ""))

    def lines(self, where, lines):
        for line in dicts(lines):
            if "replies" in line:
                if not 2 <= len(line["replies"]) <= 4:
                    self.bad(where, "2 to 4 replies, not %d" % len(line["replies"]))
                for r in dicts(line["replies"]):
                    self.a_reply(where, r)
            elif not line.get("text"):
                self.bad(where, "a line is empty")
            if line.get("mood", "plain") not in MOODS:
                self.bad(where, "unknown mood %r" % line["mood"])
            self.letters(where, line.get("text", "") + line.get("means", ""))
            if line.get("means") and line.get("who") == "cat":
                self.bad(where, "what a line means is for what others say, not the cat")

    def letters(self, where, text):
        for ch in sorted(set(str(text))):
            if ord(ch) > 126:
                self.bad(where, "%r may not be in the bubble's font: use plain letters and quotes" % ch)

    def a_reply(self, where, r):
        if not r.get("text") or len(r["text"]) > REPLY_LETTERS:
            self.bad(where, "a reply is empty" if not r.get("text") else "a reply of 1 to %d letters, not %r" % (REPLY_LETTERS, r["text"]))
        self.letters(where, r.get("text", ""))
        self.lines(where, r.get("then", []))

    def npc(self, id, npc):
        if not ID.match(id):
            self.bad(id, "an id is small letters, digits and _")
        for key in ("name", "kind", "places", "talks"):
            if not npc.get(key):
                self.bad(id, "needs %s" % NEEDS[key])
        if npc.get("kind") and npc["kind"] not in NPC_KINDS:
            self.bad(id, "unknown kind %r" % npc["kind"])
        if npc.get("look"):
            self.known(id, "NPC to look like", npc["look"], self.npcs)
        elif not npc.get("sprite"):
            self.bad(id, "no 'sprite' (or 'look', someone else's to borrow)")
        places = [p.get("room") for p in dicts(npc.get("places"))]
        for p in dicts(npc.get("places")):
            self.when(id, p.get("when", {}))
            if self.known(id, "room", p.get("room"), self.context["rooms"]) and p["room"] not in self.placed["npc"].get(id, {}):
                self.bad(id, "has a place in %s, but isn't put anywhere in it" % p["room"])
        for room in self.placed["npc"].get(id, {}):
            if room not in places:
                self.bad(id, "put in %s, but its places don't have it" % room)
        ids = set()
        for t in dicts(npc.get("talks")):
            self.scope = ("npc", id, t.get("id") or "")
            self.talk(id, t, ids)
        self.scope = ("npc", id, "")
        small = [t for t in dicts(npc.get("talks")) if not any(t.get(k) for k in KINDS) and not t.get("draft")]
        if not any(not t.get("when") for t in small):
            self.bad(id, "needs small talk with no conditions, so there's always something to say")
        self.picture(id, npc.get("look", id), "")
        self.picture(id, npc.get("look", id), "_head")
        if npc.get("later"):
            self.when(id, npc["later"].get("when", {}))
            if npc["later"].get("art") and npc["later"].get("when"):
                self.picture(id, npc["later"]["art"], "")
            else:
                self.bad(id, "`later` needs its `art`, and `when` it's drawn that way")

    def talk(self, id, t, ids):
        where = "%s/%s" % (id, t.get("id"))
        if not t.get("id") or t["id"] in ids:
            self.bad(where, "each conversation needs an id of its own")
        ids.add(t.get("id"))
        self.when(where, t.get("when", {}))
        self.lines(where, t.get("lines", []))
        self.lines(where, t.get("again", []))
        if not t.get("lines"):
            self.bad(where, "nothing's said")
        kinds = [k for k in KINDS if k in t]
        if len(kinds) > 1:
            self.bad(where, "one of %s, not several" % ", ".join(kinds))
        if t.get("last") and kinds:
            self.bad(where, "only small talk can be kept for last")
        for k in kinds:
            quest = str(t[k]).split("/")[0]
            if not self.known(where, "quest", quest, self.quests):
                continue
            if k == "objective" and str(t[k]).split("/")[-1] not in [o.get("id") for o in self.objectives(quest)
                                                                     if o.get("type") in ("talk", "deliver") and o.get("npc") == id]:
                self.bad(where, "%s isn't something done by talking to %s" % (t[k], id))
            if k == "offer":
                if (self.quests[quest].get("start") or {}).get("npc") != id:
                    self.bad(where, "%s doesn't start with %s" % (quest, id))
                for a in ("accept", "decline"):
                    self.a_reply(where + " " + a, t.get(a) or {})
            if k == "hand_in" and self.quests[quest].get("hand_in") != id:
                self.bad(where, "%s isn't handed in to %s" % (quest, id))

    def circles(self):
        """Quests that need each other done, round and round."""
        def asks(when):  # any state at all: the game looks one up to know the other
            when = when if isinstance(when, dict) else {}
            return list(when.get("quest", {})) + list(when.get("step", {})) + [q for k in ("any", "none") for w in dicts(when.get(k)) for q in asks(w)]

        def needs(q):
            return asks(self.quests.get(q, {}).get("needs", {}))
        for q in self.quests:
            self.scope = ("quest", q, "")
            seen, todo = set(), needs(q)
            while todo:
                n = todo.pop()
                if n == q:
                    self.bad(q, "what it needs needs it, so it can never start")
                    break
                if n not in seen:
                    seen.add(n)
                    todo += needs(n)

    def rooms(self):
        """NPCs, objects, beds and ladders all take up: none in reach of
        another (an NPC's reach, and a bed's, is under 3 tiles together).
        And no enemy within its attack distance of an NPC (SpawnRules)."""
        for room, things in self.model["placed"].items():
            self.scope = ("room", room, "")
            spots = [("%s %s" % (t["kind"], t["id"]), t["x"], t["y"]) for t in things if t["kind"] in ("npc", "object")]
            spots += [(d["name"], d["x"], d["y"]) for d in self.context["decor"].get(room, []) if d["name"] in ("bed", "Ladder")]
            for i, (a, ax, ay) in enumerate(spots):
                for b, bx, by in spots[i + 1:]:
                    if "npc" in (a.split()[0], b.split()[0]) and abs(ay - by) <= 2 and abs(ax - bx) < 3:
                        self.bad(room, "%s and %s are within 3 tiles of each other" % (a, b))
            tiles = self.context["rooms"].get(room, {}).get("tiles")
            for t in things:
                if tiles and not (0 <= t["x"] < tiles[0] and 0 <= t["y"] < tiles[1]):
                    self.bad(room, "%s %s is outside it" % (t["kind"], t["id"]))
            for enemy, npc, d, least in quest_files.too_near(self.context, room, things):
                self.bad(room, "%s is %d px from %s; at least %d, clear of its attacks" % (enemy, d, npc, least))

    def picture(self, id, name, suffix):
        if self.context.get("art") is not None and name + suffix not in self.context["art"]:
            self.bad(id, "assets/npcs/%s%s.png is missing (draw it in tools/art/npc_art.py, or borrow another's)" % (name, suffix))

    def run(self):
        for id, q in self.quests.items():
            self.scope = ("quest", id, "")
            self.quest(id, q)
        for id, npc in self.npcs.items():
            self.scope = ("npc", id, "")
            self.npc(id, npc)
        for kind, table in (("item", "items"), ("equipment", "equipment")):
            for id, item in self.section(table).items():
                self.scope = (kind, id, "")
                if not ID.match(id):
                    self.bad(id, "an id is small letters, digits and _")
                for key in ("name", "about"):
                    if not item.get(key):
                        self.bad(id, "needs %s" % NEEDS[key])
                for r in dicts(item.get("gives")):
                    if r.get("type") == "choice":
                        self.bad(id, "only a quest can give a choice")
                    self.reward(id, r)
                if kind == "equipment" and item.get("slot") not in SLOTS:
                    self.bad(id, "its slot is one of %s" % ", ".join(SLOTS))
                self.picture(id, "icons/" + item.get("icon", id), "")
                self.when(id, item.get("when", {}))
        for id, f in self.section("foes").items():
            self.scope = ("foe", id, "")
            if not f.get("name"):
                self.bad(id, "needs a name")
            self.known(id, "creature", f.get("creature"), self.context["creatures"])
        for id, b in self.section("breakables").items():
            self.scope = ("breakable", id, "")
            if not b.get("name"):
                self.bad(id, "needs a name")
            if b.get("art") not in self.context.get("breakable_art", [b.get("art")]):
                self.bad(id, "there's no picture assets/breakables/%s.png" % b.get("art"))
            if b.get("with", MOVES[0]) not in MOVES:
                self.bad(id, "no move called %r" % b["with"])
            if b.get("solid") and b.get("with") != "pounce":
                self.bad(id, "something solid is broken with a pounce")
            self.letters(id, b.get("sturdy", "") + b.get("early", "") + b.get("shout", ""))
            self.when(id, b.get("when", {}))
        for id, l in self.section("lessons").items():
            self.scope = ("lesson", id, "")
            if not l.get("text"):
                self.bad(id, "needs its words")
            for name in re.findall(r"\{(\w*)\}", l.get("text", "")):
                if name not in CONTROLS:
                    self.bad(id, "no control called {%s}: %s" % (name, ", ".join(CONTROLS)))
            self.letters(id, l.get("text", "").replace("\n", " "))
            self.when(id, l.get("when", {}))
        for id, d in self.section("doors").items():
            self.scope = ("door", id, "")
            if d.get("latch", "left") not in ("left", "right", "above", "below"):
                self.bad(id, "its latch is on the left, right, above or below, not %r" % d["latch"])
        # Nothing placed that isn't in the data.
        for kind, table in (("item", self.section("items")), ("object", self.section("objects")), ("door", self.section("doors")),
                            ("spot", self.section("spots")), ("breakable", self.section("breakables")), ("lesson", self.section("lessons")), ("foe", self.section("foes")), ("npc", self.npcs)):
            for id in self.placed[kind]:
                self.scope = ("room", next(iter(self.placed[kind][id])) if kind != "item" else self.placed[kind][id][0][0], "")
                self.known(self.scope[1], kind, id, table)
        self.circles()
        self.rooms()
        return ["%s: %s" % (p["where"], p["what"]) for p in self.problems if not p["draft"]]

    def notes(self):
        """What isn't wrong, but may not be meant."""
        out = []
        used = {(r.kind, r.id) for r in quest_files.references(self.model)}
        opened = {r.get("door") for q in self.quests.values() if not q.get("draft") for r in all_rewards(q)}
        for id in self.placed["door"]:
            if id not in opened and not self.section("doors").get(id, {}).get("latch"):
                out.append({"kind": "door", "id": id, "what": "nothing in the game opens this door"})
        for id, item in self.section("items").items():
            if id not in self.placed["item"] and ("item", id) not in used:
                out.append({"kind": "item", "id": id, "what": "isn't in any room, quest or reward"})
        for id in self.section("foes"):
            if id not in self.placed["foe"]:
                out.append({"kind": "foe", "id": id, "what": "isn't in any room"})
        for id in self.placed["spot"]:
            if len(self.placed["spot"][id]) == 1 and [r.kind for r in quest_files.references(self.model) if (r.kind, r.id) == ("spot", id)] == ["spot"]:
                out.append({"kind": "spot", "id": id, "what": "nothing asks the cat to reach it"})
        for id in self.section("lessons"):
            if id not in self.placed["lesson"]:
                out.append({"kind": "lesson", "id": id, "what": "isn't in any room"})
        for id in self.section("milestones"):
            if ("milestone", id) not in used:
                out.append({"kind": "milestone", "id": id, "what": "nothing reaches or asks about it"})
        return out


def draft_broken(model, context):
    """Marks what's broken as a draft, so the game never has it: a quest, a
    conversation of small talk, or a whole NPC. What that breaks in turn (a
    quest whose giver's now a draft) becomes one too. Returns the model, what
    was marked ([kind, id, conversation]) and the problems that can't be put
    aside this way (items, rooms...)."""
    model = copy.deepcopy(model)
    marked = []
    while True:
        checker = Checker(model, context)
        checker.run()
        left, new = [], False
        for p in checker.problems:
            if p["draft"]:
                continue
            target, name = None, None
            if p["kind"] == "quest":
                target, name = model["data"]["quests"][p["id"]], ["quest", p["id"], ""]
            elif p["kind"] == "npc" and p["sub"]:
                talk = next(t for t in model["npcs"][p["id"]]["talks"] if t.get("id") == p["sub"])
                quest = quest_of(talk)
                if quest in model["data"]["quests"]:
                    target, name = model["data"]["quests"][quest], ["quest", quest, ""]
                else:
                    target, name = talk, ["npc", p["id"], p["sub"]]
            elif p["kind"] == "npc":
                target, name = model["npcs"][p["id"]], ["npc", p["id"], ""]
            if target is None:
                left.append(p)
            elif not target.get("draft"):
                target["draft"] = True
                marked.append(name)
                new = True
        if not new:
            return model, marked, left


def selftest():
    """The checker itself: a mistake of each kind is caught. On a small world
    of its own (quest_files.example), whatever's in the game's."""
    out = []

    def expect(what, words, change):
        m, c = quest_files.example()
        change(m)
        if not any(words in p for p in Checker(m, c).run()):
            out.append("self-test: %s isn't caught" % what)
    fine = Checker(*quest_files.example()).run()
    if fine:
        out.append("self-test: the example should be in order: %s" % fine)

    def quest(m):
        return m["data"]["quests"]
    expect("a quest that needs itself", "can never start", lambda m: quest(m)["hello"].update(needs={"quest": {"fetch": "done"}}))
    expect("a missing item", "no item called", lambda m: quest(m)["fetch"]["steps"][0]["objectives"][0].update(item="yran"))
    expect("too few items", "the rooms have", lambda m: quest(m)["fetch"]["steps"][0]["objectives"][0].update(count=9))
    expect("an unknown reward", "unknown reward", lambda m: quest(m)["hello"]["rewards"].append({"type": "max_hart"}))
    expect("nobody to take it in", "taking it in", lambda m: quest(m)["fetch"].update(hand_in="bo"))
    expect("a long reply", "a reply of", lambda m: m["npcs"]["ann"]["talks"][0]["accept"].update(text="x" * 40))
    expect("an NPC not placed", "isn't put anywhere", lambda m: m["placed"].update(one=[t for t in m["placed"]["one"] if t["id"] != "ann"]))
    expect("waiting for a draft", "which is a draft", lambda m: quest(m)["hello"].update(draft=True))
    def objective(**o):
        return lambda m: quest(m)["fetch"]["steps"][0]["objectives"].append(dict({"id": "more", "text": "More"}, **o))

    def needs(**w):
        return lambda m: quest(m)["hello"].update(needs=w)

    def reward(**r):
        return lambda m: quest(m)["hello"]["rewards"].append(r)
    expect("a spot there isn't", "no spot called", objective(type="spot", spot="ledge"))
    expect("a spot in no room", "isn't in any room", lambda m: (objective(type="spot", spot="shelf")(m), m["placed"]["one"].pop(-3)))
    expect("a breakable there isn't", "no breakable called", objective(type="break", breakable="vaze"))
    expect("a breakable waiting for what isn't", "no quest called", lambda m: m["data"]["breakables"]["vase"].update({"when": {"quest": {"fetsh": "done"}}}))
    expect("an item waiting for what isn't", "no quest called", lambda m: m["data"]["items"]["yarn"].update({"when": {"quest": {"fetsh": "begun"}}}))
    expect("someone drawn differently, but not when", "`later` needs", lambda m: m["npcs"]["ann"].update({"later": {"art": "bo"}}))
    expect("someone drawn differently when nothing's so", "no quest called", lambda m: m["npcs"]["ann"].update({"later": {"art": "bo", "when": {"quest": {"fetsh": "done"}}}}))
    expect("what the cat means", "not the cat", lambda m: m["npcs"]["ann"]["talks"][-1].update({"lines": [{"who": "cat", "text": "Mew.", "means": "Hello."}]}))
    expect("a picture there isn't", "no move called", lambda m: m["data"]["breakables"]["vase"].update({"with": "bite"}))
    expect("a control there isn't", "no control called", lambda m: m["data"]["lessons"]["hop"].update(text="{leap}: jump"))
    expect("a rest with no bed", "no bed to rest in", objective(type="use", flag="rested:two"))
    expect("too many rooms to find", "but there are 2", objective(type="explore", what="rooms", count=3))
    expect("too many beds to find", "but there are 1", objective(type="explore", what="beds", zone="house", count=2))
    expect("an enemy that's not there", "to beat", objective(type="defeat", creature="rat", count=1, room="one"))
    expect("an enemy that's not so strong", "no elite rat", objective(type="defeat", creature="rat", count=1, rank="elite"))
    expect("a move there isn't", "no move called", objective(type="defeat", creature="rat", count=1, **{"with": "bite"}))
    expect("only one of a few", "the only way", objective(type="room", room="one", either="way"))
    expect("optional, and one of a few", "not both", objective(type="room", room="one", either="way", optional=True))
    expect("a flag nothing sets", "nothing in the world sets", objective(type="use", flag="cracked:one:9,9"))
    expect("a conversation there isn't", "no conversation of ann", needs(heard="ann/hum"))
    expect("a mistake inside an any", "no milestone called", needs(any=[{"milestone": "mett"}, {"cat": "sam"}]))
    expect("an empty any", "needs a condition in it", needs(none=[]))
    expect("another cat", "the cat is one of", needs(cat="tom"))
    expect("more quests than there are", "there are 2", needs(quests_done=3))
    expect("a choice of one", "2 to 4 rewards", reward(type="choice", of=[{"type": "max_heart"}]))
    expect("a mistake in a choice", "no item called", reward(type="choice", of=[{"type": "max_heart"}, {"type": "item", "id": "yran"}]))
    expect("a map of nothing", "a map is of a zone", reward(type="reveal"))
    expect("a bed there isn't", "has no bed", reward(type="bed", room="two"))
    expect("a floor there isn't", "no valve or cracked floor", reward(type="world", flag="cracked:one:9,9", text="x"))
    # And all of them put right are in order.
    m, c = quest_files.example()
    for change in (objective(id="a", type="spot", spot="shelf"), objective(id="e", type="break", breakable="vase"), objective(id="f", type="use", flag="rested:one"), objective(id="b", type="explore", what="rooms", count=2, either="way"),
                   objective(id="c", type="defeat", creature="rat", count=1, room="two", either="way", **{"with": "pounce"}),
                   objective(id="d", type="use", flag="cracked:one:3,11"),
                   needs(any=[{"cat": "sam"}, {"rested": "ann/idle"}], none=[{"heard": "ann/idle", "quests_done": 2}]),
                   reward(type="choice", of=[{"type": "stamina_regen", "amount": 25}, {"type": "stamina_cost", "amount": 10}]),
                   reward(type="reveal", zone="house"), reward(type="bed", room="one", closed=True), reward(type="world", flag="cracked:one:3,11", text="x")):
        change(m)
    fine = Checker(m, c).run()
    if fine:
        out.append("self-test: one of each should be in order: %s" % fine)
    expect("an NPC by a bed", "within 3 tiles", lambda m: m["placed"]["one"][0].update(x=19))
    expect("an NPC by an enemy", "clear of its attacks", lambda m: m["placed"]["two"][0].update(x=28))
    # Drafts: a broken quest is put aside, with what depends on it, and then
    # nothing in the game is wrong.
    m, c = quest_files.example()
    quest(m)["hello"]["rewards"] = []
    drafted, marked, left = draft_broken(m, c)
    if marked != [["quest", "hello", ""], ["quest", "fetch", ""]] or left or Checker(drafted, c).run():
        out.append("self-test: a broken quest isn't put aside whole: %s %s" % (marked, left))
    return out


def main(argv):
    if (argv[1] if len(argv) > 1 else "check") != "check":
        print(__doc__)
        return 2
    import quest_sim
    model, context = quest_files.load_model(), quest_files.load_context()
    checker = Checker(model, context)
    problems = checker.run() + quest_files.out_of_step(model) + selftest() + quest_files.selftest() + quest_sim.selftest()
    print("== quests")
    for p in problems:
        print("  FAIL:", p)
    stuck = quest_sim.unreachable(model) if not problems else []
    for q in stuck:
        print("  note: %s: playing through, it never gets done" % q)
    if not problems:
        drafts = sum(1 for q in model["data"]["quests"].values() if q.get("draft")) + sum(1 for n in model["npcs"].values() if n.get("draft"))
        print("  %d quests and %d NPCs, all in order%s" % (len(model["data"]["quests"]), len(model["npcs"]),
                                                          " (%d of them drafts)" % drafts if drafts else ""))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
