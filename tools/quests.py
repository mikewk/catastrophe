#!/usr/bin/env python3
"""Checks the quests and NPCs (data/quests.json, data/npcs/<id>.json) against
each other, the rooms' decor files (tools/rooms/) and the game's art, so a
mistyped id shows up here rather than as a quest that can't be finished.

  python3 tools/quests.py check

It looks for: names of quests, items, NPCs, rooms, objects, doors, named
enemies, milestones, abilities or equipment that don't exist or aren't placed
in any room; needs that go round in circles; quests nobody offers or takes
in; objectives by talking with no conversation to do them; items there aren't
enough of; conversations with no way to be had, replies too long for the
bubble; NPCs in reach of a bed, a ladder or each other; art that's missing.
What the files hold is described in docs/design/npcs-and-quests.md.
"""
import json
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
STATES = ["locked", "available", "active", "ready", "done", "begun", "not_begun", "not_done"]
WHEN = ["quest", "step", "milestone", "no_milestone", "ability", "item", "room", "flag"]
KINDS = ["hand_in", "objective", "offer", "during"]
OBJECTIVES = {"item": ["item"], "deliver": ["item", "npc"], "defeat": ["creature", "count"], "foe": ["foe"],
              "room": ["room"], "talk": ["npc"], "use": []}
REWARDS = {"max_heart": [], "max_energy": [], "max_stamina": [], "ability": ["id"], "equipment": ["id"], "item": ["id"],
           "milestone": ["id"], "open": ["door", "text"], "fast_travel": []}
MOODS = ["plain", "happy", "cross"]
REPLY_LETTERS = 26
SLOTS = ["hat", "collar", "boots"]


def listed(v):
    return v if isinstance(v, list) else [] if v is None else [v]


class Checker:
    def __init__(self, data, npcs, placed, abilities, creatures, rooms, art=None):
        self.data, self.npcs, self.placed = data, npcs, placed
        self.abilities, self.creatures, self.rooms, self.art = abilities, creatures, rooms, art
        self.quests = data.get("quests", {})
        self.problems = []

    def bad(self, where, what):
        self.problems.append("%s: %s" % (where, what))

    def known(self, where, kind, id, table):
        if id not in table:
            self.bad(where, "no %s called %r" % (kind, id))
            return False
        return True

    def steps(self, quest):
        return self.quests.get(quest, {}).get("steps", [])

    def when(self, where, when):
        for key in when:
            if key not in WHEN:
                self.bad(where, "unknown condition %r" % key)
        for q, state in when.get("quest", {}).items():
            self.known(where, "quest", q, self.quests)
            if state not in STATES:
                self.bad(where, "unknown quest state %r" % state)
        for q, step in when.get("step", {}).items():
            if self.known(where, "quest", q, self.quests):
                self.known(where, "step of %s" % q, step, [s["id"] for s in self.steps(q)])
        for m in listed(when.get("milestone")) + listed(when.get("no_milestone")):
            self.known(where, "milestone", m, self.data.get("milestones", {}))
        for a in listed(when.get("ability")):
            self.known(where, "ability", a, self.abilities)
        for i in when.get("item", {}):
            self.known(where, "item", i, self.data.get("items", {}))
        for r in listed(when.get("room")):
            self.known(where, "room", r, self.rooms)

    def reward(self, where, r):
        kind = r.get("type")
        if kind not in REWARDS:
            return self.bad(where, "unknown reward %r" % kind)
        for key in REWARDS[kind]:
            if key not in r:
                self.bad(where, "a %s reward needs %r" % (kind, key))
        if kind == "ability":
            self.known(where, "ability", r.get("id"), self.abilities)
        elif kind == "equipment":
            self.known(where, "equipment", r.get("id"), self.data.get("equipment", {}))
        elif kind == "item":
            self.known(where, "item", r.get("id"), self.data.get("items", {}))
        elif kind == "milestone":
            self.known(where, "milestone", r.get("id"), self.data.get("milestones", {}))
        elif kind == "open" and self.known(where, "door", r.get("door"), self.data.get("doors", {})) and r["door"] not in self.placed["door"]:
            self.bad(where, "door %r isn't in any room" % r["door"])

    def talks(self, kind):
        return [(n, t) for n, npc in self.npcs.items() for t in npc.get("talks", []) if t.get(kind)]

    def quest(self, id, q):
        for key in ("title", "about", "start", "steps"):
            if not q.get(key):
                self.bad(id, "no %r" % key)
        self.when(id, q.get("needs", {}))
        start = q.get("start", {})
        offers = [n for n, t in self.talks("offer") if t["offer"] == id]
        if "npc" in start:
            self.known(id, "NPC", start["npc"], self.npcs)
            if start["npc"] not in offers:
                self.bad(id, "%s has no conversation offering it" % start["npc"])
        elif "item" in start:
            if self.known(id, "item", start["item"], self.data["items"]) and start["item"] not in self.placed["item"]:
                self.bad(id, "it starts with %r, which isn't in any room" % start["item"])
        elif "room" in start:
            self.known(id, "room", start["room"], self.rooms)
        elif not start.get("auto"):
            self.bad(id, "nothing starts it")
        seen, step_ids = set(), set()
        for step in q.get("steps", []):
            if step.get("id") in step_ids or not step.get("id"):
                self.bad(id, "each step needs an id of its own")
            step_ids.add(step.get("id"))
            if all(o.get("optional") for o in step.get("objectives", [])):
                self.bad(id, "step %r asks for nothing (or only extras)" % step.get("id"))
            for o in step.get("objectives", []):
                self.objective(id, o, seen)
        hand_in = q.get("hand_in")
        if hand_in and self.known(id, "NPC", hand_in, self.npcs) and hand_in not in [n for n, t in self.talks("hand_in") if t["hand_in"] == id]:
            self.bad(id, "%s has no conversation taking it in" % hand_in)
        if not q.get("rewards"):
            self.bad(id, "no rewards")
        extras = any(o.get("optional") for s in q.get("steps", []) for o in s["objectives"])
        if bool(q.get("bonus")) != extras:
            self.bad(id, "a bonus goes with optional objectives, and they with it")
        for r in q.get("rewards", []) + q.get("bonus", []):
            self.reward(id, r)

    def objective(self, id, o, seen):
        where = "%s/%s" % (id, o.get("id"))
        if not o.get("id") or o["id"] in seen:
            self.bad(where, "each objective needs an id of its own")
        seen.add(o.get("id"))
        if not o.get("text"):
            self.bad(where, "no text")
        kind = o.get("type")
        if kind not in OBJECTIVES:
            return self.bad(where, "unknown objective type %r" % kind)
        for key in OBJECTIVES[kind]:
            if key not in o:
                self.bad(where, "a %s objective needs %r" % (kind, key))
                return None
        if "item" in o and self.known(where, "item", o["item"], self.data.get("items", {})):
            here = len(self.placed["item"].get(o["item"], []))
            if here < o.get("count", 1):
                self.bad(where, "asks for %d of %r, but the rooms have %d" % (o.get("count", 1), o["item"], here))
        if "npc" in o and self.known(where, "NPC", o["npc"], self.npcs):
            if (o["npc"], where) not in [(n, t["objective"]) for n, t in self.talks("objective")]:
                self.bad(where, "%s has no conversation doing it" % o["npc"])
        if kind == "room":
            self.known(where, "room", o["room"], self.rooms)
        elif kind == "defeat" and not any(c.startswith(o["creature"]) for c in self.creatures):
            self.bad(where, "no creature starting with %r" % o["creature"])
        elif kind == "foe" and self.known(where, "named enemy", o["foe"], self.data.get("foes", {})) and o["foe"] not in self.placed["foe"]:
            self.bad(where, "named enemy %r isn't in any room" % o["foe"])
        elif kind == "use":
            if "object" not in o and "flag" not in o:
                self.bad(where, "a use objective needs an 'object' or a world 'flag'")
            if "object" in o and self.known(where, "object", o["object"], self.data.get("objects", {})) and o["object"] not in self.placed["object"]:
                self.bad(where, "object %r isn't in any room" % o["object"])
        return None

    def lines(self, where, lines):
        for line in lines:
            if "replies" in line:
                if not 2 <= len(line["replies"]) <= 4:
                    self.bad(where, "2 to 4 replies, not %d" % len(line["replies"]))
                for r in line["replies"]:
                    self.a_reply(where, r)
            elif not line.get("text"):
                self.bad(where, "a line with no text")
            if line.get("mood", "plain") not in MOODS:
                self.bad(where, "unknown mood %r" % line["mood"])
            for ch in str(line.get("text", "")):
                if ord(ch) > 126:
                    self.bad(where, "%r isn't in the bubble's font for certain: use plain letters" % ch)

    def a_reply(self, where, r):
        if not r.get("text") or len(r["text"]) > REPLY_LETTERS:
            self.bad(where, "a reply of 1 to %d letters, not %r" % (REPLY_LETTERS, r.get("text")))
        self.lines(where, r.get("then", []))

    def npc(self, id, npc):
        for key in ("name", "kind", "sprite", "places", "talks"):
            if not npc.get(key):
                self.bad(id, "no %r" % key)
        places = [p.get("room") for p in npc.get("places", [])]
        for p in npc.get("places", []):
            self.known(id, "room", p.get("room"), self.rooms)
            self.when(id, p.get("when", {}))
            if p.get("room") not in self.placed["npc"].get(id, {}):
                self.bad(id, "has a place in %s, but no npc line in its decor file" % p.get("room"))
        for room in self.placed["npc"].get(id, {}):
            if room not in places:
                self.bad(id, "placed in %s, but its places don't have it" % room)
        ids = set()
        for t in npc.get("talks", []):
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
            for k in kinds:
                quest = t[k].split("/")[0]
                if not self.known(where, "quest", quest, self.quests):
                    continue
                if k == "objective" and t[k].split("/")[-1] not in [o["id"] for s in self.steps(quest) for o in s["objectives"]
                                                                   if o["type"] in ("talk", "deliver") and o.get("npc") == id]:
                    self.bad(where, "%s isn't something done by talking to %s" % (t[k], id))
                if k == "offer":
                    if self.quests[quest].get("start", {}).get("npc") != id:
                        self.bad(where, "%s doesn't start with %s" % (quest, id))
                    for a in ("accept", "decline"):
                        self.a_reply(where + " " + a, t.get(a, {}))
                if k == "hand_in" and self.quests[quest].get("hand_in") != id:
                    self.bad(where, "%s isn't handed in to %s" % (quest, id))
        small = [t for t in npc.get("talks", []) if not any(k in t for k in KINDS)]
        if not any(not t.get("when") for t in small):
            self.bad(id, "needs small talk with no `when`, so there's always something to say")

    def circles(self):
        """Quests that need each other done, round and round."""
        def needs(q):
            return [k for k, v in self.quests.get(q, {}).get("needs", {}).get("quest", {}).items() if v in ("done", "begun", "active", "ready")]
        for q in self.quests:
            seen, todo = set(), needs(q)
            while todo:
                n = todo.pop()
                if n == q:
                    self.bad(q, "can never start: what it needs needs it")
                    break
                if n not in seen:
                    seen.add(n)
                    todo += needs(n)

    def spacing(self):
        """NPCs, objects, beds and ladders all take up: none in reach of
        another (an NPC's reach, and a bed's, is under 3 tiles together)."""
        for room, spots in self.placed["spots"].items():
            for i, (a, ax, ay) in enumerate(spots):
                for b, bx, by in spots[i + 1:]:
                    if "npc" not in (a.split()[0], b.split()[0]) or abs(ay - by) > 2:
                        continue
                    if abs(ax - bx) < 3:
                        self.bad(room, "%s and %s are within 3 tiles of each other" % (a, b))

    def pictures(self):
        if self.art is None:
            return
        need = ["icons/%s" % i for t in ("items", "equipment") for i in self.data.get(t, {})]
        need += [n + s for n in self.npcs for s in ("", "_head")]
        for name in need:
            if not os.path.exists(os.path.join(self.art, name + ".png")):
                self.bad("art", "assets/npcs/%s.png is missing (tools/art/npc_art.py)" % name)

    def run(self):
        for id, q in self.quests.items():
            self.quest(id, q)
        for id, npc in self.npcs.items():
            self.npc(id, npc)
        for id, item in self.data.get("items", {}).items():
            for key in ("name", "about"):
                if not item.get(key):
                    self.bad(id, "no %r" % key)
            for r in item.get("gives", []):
                self.reward(id, r)
        for id, e in self.data.get("equipment", {}).items():
            if e.get("slot") not in SLOTS:
                self.bad(id, "its slot is one of %s" % ", ".join(SLOTS))
        for id, f in self.data.get("foes", {}).items():
            self.known(id, "creature", f.get("creature"), self.creatures)
        # Nothing placed that isn't in the data.
        for kind, table in (("item", "items"), ("object", "objects"), ("door", "doors"), ("foe", "foes")):
            for id in self.placed[kind]:
                self.known("rooms", kind, id, self.data.get(table, {}))
        for id in self.placed["npc"]:
            self.known("rooms", "NPC", id, self.npcs)
        self.circles()
        self.spacing()
        self.pictures()
        return self.problems


def placed_in(rooms_dir):
    """What the decor files place: {kind: {id: {room: [cells]}}}, items as a
    flat list of places, and "spots": {room: [(what, x, y)]} that take up."""
    out = {"npc": {}, "item": {}, "object": {}, "door": {}, "foe": {}, "spots": {}}
    for name in sorted(os.listdir(rooms_dir)):
        if not name.endswith(".decor.txt"):
            continue
        room = name[:-len(".decor.txt")]
        with open(os.path.join(rooms_dir, name)) as f:
            for line in f:
                p = line.split("#")[0].split()
                if not p:
                    continue
                if p[0] in ("npc", "object", "door"):
                    out[p[0]].setdefault(p[1], {})[room] = [int(p[2]), int(p[3])]
                elif p[0] == "item":
                    out["item"].setdefault(p[1], []).append([room, int(p[2]), int(p[3])])
                elif p[0] == "enemy" and "named" in p:
                    out["foe"].setdefault(p[p.index("named") + 1], {})[room] = [int(p[2]), int(p[3])]
                if p[0] in ("npc", "object"):
                    out["spots"].setdefault(room, []).append(("%s %s" % (p[0], p[1]), int(p[2]), int(p[3])))
                elif p[0] in ("bed", "Ladder"):
                    out["spots"].setdefault(room, []).append((p[0], int(p[1]), int(p[2])))
    return out


def load():
    with open(os.path.join(ROOT, "data", "quests.json")) as f:
        data = json.load(f)
    npcs = {}
    folder = os.path.join(ROOT, "data", "npcs")
    for name in sorted(os.listdir(folder)):
        if name.endswith(".json"):
            with open(os.path.join(folder, name)) as f:
                npcs[name[:-5]] = json.load(f)
    with open(os.path.join(ROOT, "scripts", "autoload", "game_state.gd")) as f:
        abilities = re.findall(r'^const [A-Z_]+ := &"(\w+)"', f.read(), re.M)
    with open(os.path.join(ROOT, "BESTIARY", "creatures.json")) as f:
        creatures = set(re.findall(r'"id":\s*"(\w+)"', f.read()))
    with open(os.path.join(ROOT, "data", "world.json")) as f:
        rooms = json.load(f)["rooms"]
    return data, npcs, placed_in(os.path.join(ROOT, "tools", "rooms")), abilities, creatures, rooms


def selftest():
    """The checker itself: a mistake of each kind is caught."""
    import copy
    base = list(load())
    out = []

    def expect(what, words, change):
        args = copy.deepcopy(base)
        change(args)
        problems = Checker(*args).run()
        if not any(words in p for p in problems):
            out.append("self-test: %s isn't caught" % what)
    expect("a quest that needs itself", "can never start", lambda a: a[0]["quests"]["introduction"].update(needs={"quest": {"crumbs": "done"}}))
    expect("a missing item", "no item called", lambda a: a[0]["quests"]["crumbs"]["steps"][0]["objectives"][0].update(item="chese"))
    expect("too few items", "the rooms have", lambda a: a[0]["quests"]["crumbs"]["steps"][0]["objectives"][0].update(count=9))
    expect("an unknown reward", "unknown reward", lambda a: a[0]["quests"]["song"]["rewards"].append({"type": "max_hart"}))
    expect("nobody to take it in", "taking it in", lambda a: a[0]["quests"]["attic"].update(hand_in="pip"))
    expect("a long reply", "a reply of", lambda a: a[1]["pip"]["talks"][2]["accept"].update(text="x" * 40))
    expect("an NPC not placed", "no npc line", lambda a: a[2]["npc"].pop("pip"))
    return out


def main(argv):
    if (argv[1] if len(argv) > 1 else "check") != "check":
        print(__doc__)
        return 2
    args = load()
    problems = Checker(*args, art=os.path.join(ROOT, "assets", "npcs")).run() or selftest()
    print("== quests")
    for p in problems:
        print("  FAIL:", p)
    if not problems:
        print("  %d quests and %d NPCs, all in order" % (len(args[0]["quests"]), len(args[1])))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
