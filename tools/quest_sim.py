"""Plays quests without the game: how each stands, what every NPC would say,
and what doing something changes. It follows scripts/autoload/quests.gd and
scripts/quests/talks.gd rule for rule (change one, change the other; the smoke
tests' "quest_sim" section compares them).

A state is plain data, so the world editor can hold one and change any of it:
  begun       {quest: {"state", "step", "done": {objective: true}, "counts": {objective: n}}}
  items       {item: how many}
  milestones, abilities, rooms, flags, heard, gear    {id: true}
"""
import copy
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import quest_files  # noqa: E402
from quests import KINDS, dicts, listed, quest_of  # noqa: E402

SETS = ("milestones", "abilities", "rooms", "flags", "heard", "gear")


def new_state():
    return dict({"begun": {}, "items": {}}, **{k: {} for k in SETS})


class Sim:
    def __init__(self, model, state=None, drafts=False):
        """`drafts`: as if every draft were in the game."""
        self.model, self.s = model, copy.deepcopy(state) if state else new_state()
        for k, v in new_state().items():
            self.s.setdefault(k, v)
        self.quests = {k: v for k, v in model["data"].get("quests", {}).items() if drafts or not v.get("draft")}
        self.npcs = {}
        for id, npc in model["npcs"].items():
            if drafts or not npc.get("draft"):
                self.npcs[id] = dict(npc, talks=[t for t in dicts(npc.get("talks")) if drafts or not t.get("draft")])
        self.s["begun"] = {k: v for k, v in self.s["begun"].items() if k in self.quests}
        self.log = []

    # --- How things stand (quests.gd) ---

    def state(self, q):
        if q in self.s["begun"]:
            return self.s["begun"][q]["state"]
        return "available" if q in self.quests and self.fits(self.quests[q].get("needs", {})) else "locked"

    def steps(self, q):
        return dicts(self.quests.get(q, {}).get("steps"))

    def step_index(self, q):
        return int(self.s["begun"].get(q, {}).get("step", 0))

    def current_step(self, q):
        steps = self.steps(q)
        return steps[min(self.step_index(q), len(steps) - 1)] if self.state(q) == "active" and steps else {}

    def is_done(self, q, o):
        return bool(self.s["begun"].get(q, {}).get("done", {}).get(o))

    def open_objectives(self, q):
        if self.s["begun"].get(q, {}).get("state") not in ("active", "ready"):
            return []
        i = self.step_index(q)
        return [o for n, s in enumerate(self.steps(q)[:i + 1]) for o in dicts(s.get("objectives")) if n == i or o.get("optional")]

    def progress(self, q, o):
        need = int(o.get("count", 1))
        if self.is_done(q, o.get("id")):
            return [need, need]
        if o.get("type") in ("item", "deliver"):
            return [min(self.s["items"].get(o.get("item"), 0), need), need]
        if o.get("type") == "defeat":
            return [min(int(self.s["begun"][q].get("counts", {}).get(o.get("id"), 0)), need), need]
        return [0, need]

    def fits(self, when):
        s = self.s
        for q, want in when.get("quest", {}).items():
            now, begun = self.state(q), q in s["begun"]
            if not {"begun": begun, "not_begun": not begun, "not_done": now != "done"}.get(want, now == want):
                return False
        if any(self.current_step(q).get("id", "") != step for q, step in when.get("step", {}).items()):
            return False
        if any(s["items"].get(i, 0) < int(n) for i, n in when.get("item", {}).items()):
            return False
        if any(m in s["milestones"] for m in listed(when.get("no_milestone"))):
            return False
        return all(x in s[table] for key, table in (("milestone", "milestones"), ("ability", "abilities"), ("room", "rooms"), ("flag", "flags"))
                   for x in listed(when.get(key)))

    def npc_room(self, npc):
        for p in dicts(self.npcs.get(npc, {}).get("places")):
            if self.fits(p.get("when", {})):
                return p.get("room", "")
        return ""

    # --- What's said (talks.gd) ---

    def can_finish(self, q, o):
        return not self.is_done(q, o["id"]) and (o["type"] != "deliver" or self.s["items"].get(o["item"], 0) >= int(o.get("count", 1)))

    def talk_fits(self, t):
        if not self.fits(t.get("when", {})):
            return False
        q, kind = quest_of(t), next((k for k in KINDS if t.get(k)), "")
        if kind == "hand_in":
            return self.state(q) == "ready"
        if kind == "offer":
            return self.state(q) == "available"
        if kind == "during":
            return self.state(q) in ("active", "ready")
        if kind == "objective":
            return any(self.can_finish(q, o) for o in dicts(self.current_step(q).get("objectives")) if o.get("id") == t["objective"].split("/")[-1])
        return True

    def pick(self, npc):
        """The conversation an NPC has now, or None."""
        fit = [t for t in self.npcs.get(npc, {}).get("talks", []) if self.talk_fits(t)]
        for k in ("hand_in", "objective", "offer"):
            for t in fit:
                if t.get(k):
                    return t
        ordered = [t for t in fit if t.get("during")] + [t for t in fit if not any(t.get(k) for k in KINDS)]
        fresh = [t for t in ordered if "%s/%s" % (npc, t.get("id")) not in self.s["heard"]]
        return (fresh or ordered or [None])[0]

    def lines(self, npc, t):
        again = t.get("again")
        return again if again and "%s/%s" % (npc, t.get("id")) in self.s["heard"] else t.get("lines", [])

    def mark(self, npc):
        t = self.pick(npc) or {}
        if t.get("hand_in"):
            return "ready"
        if t.get("offer"):
            return "offer"
        if t.get("objective"):
            q, _, id = t["objective"].partition("/")
            if self.quests[q].get("hand_in") or self.step_index(q) < len(self.steps(q)) - 1:
                return "part"
            others = [o for o in self.current_step(q)["objectives"] if not o.get("optional") and not self.is_done(q, o["id"]) and o["id"] != id]
            return "part" if others else "ready"
        return ""

    # --- What happens ---

    def say(self, text):
        self.log.append(text)

    def title(self, q):
        return self.quests[q].get("title") or q

    def begin(self, q):
        self.s["begun"][q] = {"state": "active", "step": 0, "done": {}, "counts": {}}
        self.say("Began: %s" % self.title(q))

    def settle(self):
        """Moves everything on as far as it'll go."""
        again = True
        while again:
            again = False
            for q in list(self.s["begun"]):
                again = self._move_on(q) or again
            for q, info in self.quests.items():
                how = info.get("start") or {}
                if (how.get("auto") or (how.get("item") and how["item"] in self.s["items"])) and self.state(q) == "available":
                    self.begin(q)
                    again = True

    def _met(self, q, o):
        kind = o.get("type")
        if kind in ("item", "defeat"):
            have, need = self.progress(q, o)
            return have >= need
        if kind == "foe":
            return "foe:%s" % o.get("foe") in self.s["flags"]
        if kind == "room":
            return o.get("room") in self.s["rooms"]
        return kind == "use" and bool(o.get("flag")) and o["flag"] in self.s["flags"]

    def _move_on(self, q):
        b, moved = self.s["begun"][q], False
        if b["state"] not in ("active", "ready"):
            return False
        for o in self.open_objectives(q):
            if not self.is_done(q, o.get("id")) and self._met(q, o):
                self._mark(q, o)
                moved = True
        step = self.current_step(q)
        if b["state"] == "ready" or not step:
            return moved
        if any(not self.is_done(q, o.get("id")) and not o.get("optional") for o in dicts(step.get("objectives"))):
            return moved
        b["step"] = int(b["step"]) + 1
        if b["step"] < len(self.steps(q)):
            self.say("%s: on to step %d" % (self.title(q), b["step"] + 1))
        elif self.quests[q].get("hand_in"):
            b["state"] = "ready"
            self.say("%s: ready to hand in" % self.title(q))
        else:
            self._complete(q)
        return True

    def _mark(self, q, o):
        self.s["begun"][q].setdefault("done", {})[o["id"]] = True
        self.say("Done: %s" % (o.get("text") or o["id"]))

    def _complete(self, q):
        self.s["begun"][q]["state"] = "done"
        self.say("Finished: %s" % self.title(q))
        gains = dicts(self.quests[q].get("rewards"))
        extras = [o for s in self.steps(q) for o in dicts(s.get("objectives")) if o.get("optional")]
        if extras and all(self.is_done(q, o["id"]) for o in extras):
            gains = gains + dicts(self.quests[q].get("bonus"))
        for r in gains:
            self.give(r)

    def give(self, r):
        kind, id = r.get("type"), r.get("id")
        if kind in ("ability", "equipment", "milestone"):
            self.s[{"ability": "abilities", "equipment": "gear", "milestone": "milestones"}[kind]][id] = True
        elif kind == "item":
            self.s["items"][id] = self.s["items"].get(id, 0) + int(r.get("count", 1))
        elif kind == "open":
            self.s["flags"]["door:%s" % r.get("door")] = True
        self.say("Given: %s" % " ".join(str(v) for v in r.values()))

    # --- Things to do (each settles) ---

    def talk(self, npc, id, accepted=False):
        """Has a conversation to its end."""
        t = next(t for t in self.npcs[npc]["talks"] if t.get("id") == id)
        if t.get("offer") and accepted and self.state(t["offer"]) == "available":
            self.begin(t["offer"])
        self.s["heard"]["%s/%s" % (npc, id)] = True
        if t.get("objective"):
            self.finish(*t["objective"].split("/"))
        elif t.get("hand_in") and self.state(t["hand_in"]) == "ready":
            self._complete(t["hand_in"])
        self.settle()

    def finish(self, q, id):
        """An objective done by talking."""
        for o in dicts(self.current_step(q).get("objectives")):
            if o.get("id") == id and self.can_finish(q, o):
                if o["type"] == "deliver":
                    self.s["items"][o["item"]] = self.s["items"].get(o["item"], 0) - int(o.get("count", 1))
                    if self.s["items"][o["item"]] <= 0:
                        del self.s["items"][o["item"]]
                self._mark(q, o)

    def do(self, q, id):
        """Goes and does an objective, whatever it is."""
        for o in self.open_objectives(q):
            if o.get("id") != id or self.is_done(q, id):
                continue
            kind, need = o.get("type"), int(o.get("count", 1))
            if kind in ("item", "deliver"):
                self.s["items"][o["item"]] = max(self.s["items"].get(o["item"], 0), need)
            if kind == "defeat":
                self.s["begun"][q].setdefault("counts", {})[id] = need
            elif kind == "foe":
                self.s["flags"]["foe:%s" % o["foe"]] = True
            elif kind == "room":
                self.s["rooms"][o["room"]] = True
            elif kind == "use":
                if o.get("flag"):
                    self.s["flags"][o["flag"]] = True
                if o.get("object"):
                    self._mark(q, o)
            elif kind in ("talk", "deliver"):
                self.finish(q, id)
        self.settle()

    def enter(self, room):
        self.s["rooms"][room] = True
        self.settle()
        for q, info in self.quests.items():
            if (info.get("start") or {}).get("room") == room and self.state(q) == "available":
                self.begin(q)
        self.settle()

    def set_quest(self, q, state, step=0):
        """Puts a quest at a state, by hand: the steps before it done."""
        if state in ("locked", "available"):
            self.s["begun"].pop(q, None)
            return
        steps = self.steps(q)
        upto = min(max(int(step), 0), max(len(steps) - 1, 0)) if state == "active" else len(steps)
        done = {o["id"]: True for s in steps[:upto] for o in dicts(s.get("objectives")) if not o.get("optional")}
        self.s["begun"][q] = {"state": state, "step": upto, "done": done, "counts": {}}

    def view(self):
        """All of it, for the editor to show."""
        out = {"quests": {}, "npcs": {}, "log": self.log}
        for q in self.quests:
            step = self.current_step(q)
            out["quests"][q] = {"state": self.state(q), "step": self.step_index(q), "steps": [s.get("id") for s in self.steps(q)],
                                "stepId": step.get("id", ""),
                                "objectives": [{"id": o.get("id"), "text": o.get("text", ""), "done": self.is_done(q, o.get("id")),
                                                "optional": bool(o.get("optional")), "progress": self.progress(q, o)} for o in self.open_objectives(q)]}
        for n in self.npcs:
            t = self.pick(n)
            out["npcs"][n] = {"room": self.npc_room(n), "mark": self.mark(n), "talk": t and t.get("id"), "kind": t and next((k for k in KINDS if t.get(k)), ""),
                              "again": bool(t and t.get("again") and "%s/%s" % (n, t.get("id")) in self.s["heard"]),
                              "lines": self.lines(n, t) if t else []}
        return out


def step(model, state, action, drafts=True):
    """One thing done in the editor's simulator. Returns {state, view}."""
    sim = Sim(model, state, drafts)
    kind = (action or {}).get("do")
    if kind == "talk":
        sim.talk(action["npc"], action["talk"], action.get("accepted", False))
    elif kind == "objective":
        sim.do(action["quest"], action["id"])
    elif kind == "quest":
        sim.set_quest(action["quest"], action["state"], action.get("step", 0))
        sim.settle()
    elif kind == "enter":
        sim.enter(action["room"])
    elif kind == "item":
        sim.s["items"][action["item"]] = max(int(action["count"]), 0)
        if not sim.s["items"][action["item"]]:
            del sim.s["items"][action["item"]]
        sim.settle()
    elif kind == "set" and action["table"] in SETS:
        if action["on"]:
            sim.s[action["table"]][action["id"]] = True
        else:
            sim.s[action["table"]].pop(action["id"], None)
        sim.settle()
    return {"state": sim.s, "view": sim.view()}


def play_through(model, drafts=False):
    """Does everything there is to do, over and over, till nothing changes.
    Every ability's to hand, and every item placed in a room is found."""
    sim = Sim(model, None, drafts)
    for t in (t for things in model["placed"].values() for t in things if t["kind"] == "item"):
        if not model["data"].get("items", {}).get(t["id"], {}).get("gives"):
            sim.s["items"][t["id"]] = sim.s["items"].get(t["id"], 0) + 1
    everywhere = {p.get("room") for n in sim.npcs.values() for p in dicts(n.get("places"))} | set(model["placed"])
    everywhere |= {(q.get("start") or {}).get("room") for q in sim.quests.values()} - {None}
    was = None
    while was != sim.s:
        was = copy.deepcopy(sim.s)
        for room in sorted(filter(None, everywhere)):
            sim.enter(room)
        for n in sim.npcs:
            t = sim.pick(n) if sim.npc_room(n) else None
            if t:
                sim.talk(n, t["id"], True)
        for q in list(sim.s["begun"]):
            for o in sim.open_objectives(q):
                if o.get("type") not in ("talk", "deliver", "item"):
                    sim.do(q, o["id"])
    return sim


def unreachable(model):
    """Quests in the game that playing it through never finishes."""
    model = copy.deepcopy(model)
    abilities = {a for n in list(model["npcs"].values()) for t in dicts(n.get("talks")) + dicts(n.get("places")) for a in listed(t.get("when", {}).get("ability"))}
    abilities |= {a for q in model["data"].get("quests", {}).values() for a in listed(q.get("needs", {}).get("ability"))}
    sim = play_through(model) if not abilities else _with(model, abilities)
    return [q for q in sim.quests if sim.state(q) != "done"]


def _with(model, abilities):
    """As play_through, with these abilities: given by a quest of its own."""
    model["data"]["quests"]["_abilities"] = {"title": "", "start": {"auto": True}, "steps": [{"id": "s", "objectives": [{"id": "o", "type": "defeat", "count": 1}]}],
                                             "rewards": [{"type": "ability", "id": a} for a in abilities]}
    return play_through(model)


def compare(path):
    """Checks the simulator against the game: `path` has states the game was
    put in and how it then stood (the smoke tests' "quest_sim" section)."""
    with open(path, encoding="utf-8") as f:
        cases = json.load(f)
    model, wrong = quest_files.load_model(), 0
    for case in cases:
        sim = Sim(model, case["state"])
        sim.settle()
        mine = {"quests": {q: [sim.state(q), sim.step_index(q)] for q in sim.quests}, "milestones": sorted(sim.s["milestones"]),
                "npcs": {n: [sim.npc_room(n), sim.mark(n), (sim.pick(n) or {}).get("id", "")] for n in sim.npcs}}
        game = case["game"]
        game["quests"] = {q: [s, int(n)] for q, (s, n) in game["quests"].items()}
        if mine != game:
            wrong += 1
            if wrong <= 3:
                print("From", json.dumps(case["state"]))
                for part in mine:
                    if mine[part] != game[part]:
                        print("  game:     ", game[part], "\n  simulator:", mine[part])
    print("%d states compared, %d differ" % (len(cases), wrong))
    return 1 if wrong or not cases else 0


def selftest():
    out = []

    def expect(ok, what):
        if not ok:
            out.append("self-test: the simulator: " + what)
    model, _ = quest_files.example()
    sim = Sim(model)
    expect(sim.state("hello") == "available" and sim.state("fetch") == "locked" and sim.mark("ann") == "offer" and sim.pick("bo")["id"] == "idle", "how it starts")
    sim.talk("ann", "ask")
    expect(sim.state("hello") == "available", "declined, an offer stays")
    sim.talk("ann", "ask", True)
    expect(sim.state("hello") == "active" and sim.mark("bo") == "ready", "an offer taken")
    sim.talk("bo", "met")
    expect(sim.state("hello") == "done" and "met" in sim.s["milestones"] and sim.mark("bo") == "offer", "a quest finished opens the next")
    sim.talk("bo", "ask", True)
    sim.s["items"]["yarn"] = 1
    expect(sim.pick("bo")["id"] == "found", "a step and an item held")
    sim.do("fetch", "yarn")
    expect(sim.state("fetch") == "ready" and sim.mark("ann") == "ready", "collected, it's ready")
    sim.talk("ann", "thanks")
    expect(sim.state("fetch") == "done" and not unreachable(model), "handed in; and it can all be played through")
    model["npcs"]["ann"]["talks"].pop(1)
    expect(unreachable(model) == ["fetch"], "a quest nobody takes in is noticed")
    return out


if __name__ == "__main__":
    sys.exit(compare(sys.argv[2]) if len(sys.argv) == 3 and sys.argv[1] == "compare" else print(__doc__))
