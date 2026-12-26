#!/usr/bin/env python3
"""Whether the story's rooms open up as they should: tools/reach.py, for all of
them at once, across their links.

    python3 tools/gates.py          # what tools/world/gates.json asks for; fails if it isn't so
    python3 tools/gates.py play     # as a player would go: what each ability found opens
    python3 tools/gates.py from dash,wall_jump   # everywhere those get to

tools/world/gates.json says:

    start    [room, column, row]: where the cat sets out (the yard; the House is
             left out, since its furniture can be climbed and reach.py can't tell)
    reach    for some sets of abilities, what must be within comfortable reach:
             rooms, and items as "item:<id>"
    gates    what must be out of reach without an ability, however good the player
             and whatever else has been found: a room, an item, or a way out of a room
             as "<room>:<portal>"

It also fails if the cat could get somewhere it can't get back to the start from.
A latched door opens once the cat's been on its bolt's side. Doors that a quest
opens stay shut. Results are kept in .godot/reach, so only what's changed is worked
out again. Needs numpy.
"""
import hashlib
import json
import os
import pickle
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import reach  # noqa: E402
import world  # noqa: E402

GATES = os.path.join(world.ROOT, "tools", "world", "gates.json")
KEEP = os.path.join(world.ROOT, ".godot", "reach")
FOUND = {"1": "dash", "3": "wall_jump", "5": "dig"}  # ability pickups in a map


def read(path):
    with open(path) as f:
        return f.read()


class World:
    def __init__(self):
        self.rooms = json.loads(read(world.OUTPUT))["rooms"]
        self.doors = json.loads(read(os.path.join(world.DATA, "quests.json"))).get("doors", {})
        self.tool = hashlib.sha1(read(reach.__file__).encode()).hexdigest()
        self.made = {}
        self.things = {id: self._things(id) for id in self.rooms}

    def _things(self, id):
        """The room's items and abilities: [(what, column, row)]."""
        out = []
        for line in self._decor(id):
            p = line.split("#")[0].split()
            if len(p) >= 4 and p[0] == "item":
                out.append(("item:" + p[1], int(p[2]), int(p[3])))
            elif len(p) >= 4 and p[0] == "shrine":
                out.append(("ability:" + p[1], int(p[2]), int(p[3])))
        for r, row in enumerate(world.load_map(id)):
            out += [("ability:" + FOUND[ch], c, r) for c, ch in enumerate(row) if ch in FOUND]
        return out

    @staticmethod
    def _decor(id):
        path = os.path.join(world.ROOMS_DIR, id + ".decor.txt")
        return read(path).splitlines() if os.path.exists(path) else []

    def room(self, id, has, skill, opened):
        """reach.Room, kept from last time if nothing it's made from has changed."""
        opened = sorted(set(opened) & set(reach.find_doors(id)))
        shapes = [line for line in self._decor(id) if line.startswith(("Ladder", "door"))]
        key = hashlib.sha1(json.dumps([self.tool, world.load_map(id), shapes, sorted(has), skill, opened]).encode()).hexdigest()
        if key not in self.made:
            path = os.path.join(KEEP, key)
            try:
                with open(path, "rb") as f:
                    self.made[key] = pickle.load(f)
            except (OSError, EOFError, pickle.UnpicklingError, AttributeError):
                made = reach.Room(id, has, skill, opened)
                made.tries = made.fatal = None  # big, and done with
                self.made[key] = made
                os.makedirs(KEEP, exist_ok=True)
                with open(path + ".new", "wb") as f:
                    pickle.dump(made, f)
                os.replace(path + ".new", path)
        return self.made[key]

    def explore(self, start, has, skill="careful"):
        """Everywhere the cat can get to: {"rooms": set, "things": set, "outs":
        set of "<room>:<portal>", "stuck": ways in that there's no way back to
        the start from}."""
        opened = set()
        while True:
            ways, todo = {}, [(start[0], None)]
            things, bolts = set(), set()
            while todo:
                at = todo.pop()
                if at in ways:
                    continue
                id, by = at
                room = self.room(id, has, skill, opened)
                begin = room.starts(by) if by else room.start_at(start[1], start[2])
                if not begin:
                    raise SystemExit("gates.json: the cat can't stand at %s" % start)
                places, outs = room.reach(begin)
                cells = room.cells(places)
                for what, c, r in self.things[id]:
                    if any((c + dc, r + dr) in cells for dc in (-1, 0, 1) for dr in (0, 1, 2, 3)):
                        things.add(what)
                for door, box in reach.find_doors(id).items():
                    if self._unbolts(door, box, cells):
                        bolts.add(door)
                if by:
                    outs = outs | {by}  # it can turn round, where it can stand
                    if room.portals[by]["side"] == "N" and by not in room.reach(begin)[1]:
                        outs = outs - {by}
                ways[at] = {}
                for out in outs:
                    to = self.rooms[id]["portals"][out].get("to")
                    if to:
                        ways[at][out] = tuple(to)
                        todo.append(tuple(to))
            if bolts <= opened:
                break
            opened |= bolts
        home = {(start[0], None)} | {at for at in ways if at[0] == start[0]}
        grew = True
        while grew:
            grew = False
            for at, outs in ways.items():
                if at not in home and any(to in home for to in outs.values()):
                    home.add(at)
                    grew = True
        return {"rooms": {id for id, _ in ways}, "things": things, "doors": opened,
                "outs": {"%s:%s" % (at[0], out) for at, outs in ways.items() for out in outs},
                "stuck": sorted("%s:%s" % at for at in ways if at not in home)}

    def _unbolts(self, door, box, cells):
        x, y, w, h = box
        side = self.doors.get(door, {}).get("latch")
        near = {"left": [(x - 1 - d, r) for d in (0, 1) for r in range(y, y + h)],
                "right": [(x + w + d, r) for d in (0, 1) for r in range(y, y + h)],
                "above": [(c, y - 1) for c in range(x, x + w)],
                "below": [(c, r) for c in range(x - 1, x + w + 1) for r in range(y + h, y + h + 5)]}
        return any(cell in cells for cell in near.get(side, []))


def got(found):
    return found["rooms"] | found["things"] | found["outs"]


def check(it, rules):
    bad = []
    for ask in rules["reach"]:
        found = it.explore(rules["start"], ask["with"])
        names = " and ".join(ask["with"]) or "no abilities"
        for what in ask["get"]:
            if what not in got(found):
                bad.append("with %s, the cat can't get to %s" % (names, what))
        for way in found["stuck"]:
            bad.append("with %s, there's no way back from %s" % (names, way))
    for gate in rules["gates"]:
        rest = [a for a in reach.ABILITIES if a != gate["needs"]]
        found = it.explore(rules["start"], rest, "perfect")
        for what in gate["shut"]:
            if what in got(found):
                bad.append("%s can be got to without %s" % (what, gate["needs"]))
    return bad


def play(it, rules):
    has, before = [], set()
    while True:
        found = it.explore(rules["start"], has)
        new = found["rooms"] | {t for t in found["things"] if t.startswith("item:")}
        print("%s: %s" % (" + ".join(has) or "To begin with", ", ".join(sorted(new - before)) or "nothing more"))
        before = new
        more = [t.split(":")[1] for t in sorted(found["things"]) if t.startswith("ability:")]
        more = [a for a in more if a in reach.ABILITIES and a not in has]
        if not more:
            return
        has = has + more[:1]


def main():
    it, rules = World(), json.loads(read(GATES))
    if sys.argv[1:2] == ["play"]:
        play(it, rules)
    elif sys.argv[1:2] == ["from"]:
        found = it.explore(rules["start"], [a for a in "".join(sys.argv[2:3]).split(",") if a])
        print("\n".join(sorted(got(found))))
    else:
        bad = check(it, rules)
        for line in bad:
            print("  " + line)
        print("Gates OK (%d rooms)" % len([r for r in it.rooms if not r.startswith("house_")]) if not bad else "%d problem(s) with the gates" % len(bad))
        sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
