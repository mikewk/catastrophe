"""Reads and writes everything quests are made of, as one model: for the
checker (tools/quests.py), the simulator (tools/quest_sim.py) and the world
editor (tools/world_editor.py).

  data     data/quests.json
  npcs     {id: data/npcs/<id>.json}
  placed   {room: [{"kind", "id", "x", "y", ...}]}: the npc, item, object,
           door, spot and named enemy lines of the rooms' decor files
           (tools/rooms/<room>.decor.txt)

Files are written back in the layout they're kept in by hand (short things on
one line), and only if they've changed; a decor file has just its own lines
touched. Only Python's standard library is used.
"""
import contextlib
import copy
import hashlib
import io
import json
import math
import os
import re
import shutil
import subprocess

import world

ROOT = world.ROOT
# The story's, or the test world's with `--world test` (world.take_world).
QUESTS = os.path.join(world.DATA, "quests.json")
NPCS = os.path.join(world.DATA, "npcs")
ART = os.path.join(ROOT, "assets", "npcs")
SCENES = os.path.join(ROOT, "scenes", "rooms")
SECTIONS = {"item": "items", "equipment": "equipment", "foe": "foes", "door": "doors", "object": "objects", "spot": "spots", "breakable": "breakables", "lesson": "lessons", "milestone": "milestones",
            "quest": "quests"}
# What's placed as a block of cells, from its top left, and how big if it doesn't say.
BLOCKS = {"door": (1, 4), "spot": (3, 2), "lesson": (6, 4)}
RANKS = ["normal", "elite", "ultra"]
TILE = 16


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def write(path, text):
    """In one go, so a file's never left half written."""
    with open(path + ".new", "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    os.replace(path + ".new", path)


# What a decor line of the same name puts in a room (named enemies apart).
PLACED = ("npc", "item", "object", "door", "spot", "breakable", "lesson")


# --- Decor files ------------------------------------------------------------------

def decor_path(room):
    return os.path.join(world.ROOMS_DIR, room + ".decor.txt")


def parse_line(line):
    """What a decor line places that's a quest's business, or None."""
    p = line.split("#")[0].split()
    if len(p) >= 4 and p[0] in PLACED:
        t = {"kind": p[0], "id": p[1], "x": int(p[2]), "y": int(p[3])}
        if p[0] == "object" and len(p) > 4:
            t["width"] = float(p[4]) if "." in p[4] else int(p[4])
        if p[0] in BLOCKS:
            t["w"], t["h"] = (int(p[4]), int(p[5])) if len(p) > 5 else BLOCKS[p[0]]
        if p[0] == "breakable" and len(p) > 5:
            t["dx"], t["dy"] = int(p[4]), int(p[5])
        return t
    if len(p) >= 7 and p[0] == "enemy" and p[5] == "named":
        return {"kind": "foe", "id": p[6], "x": int(p[2]), "y": int(p[3]), "creature": p[1], "rank": p[4]}
    return None


def line_for(t):
    if t["kind"] == "foe":
        return "enemy %s %d %d %s named %s" % (t["creature"], t["x"], t["y"], t.get("rank", "ultra"), t["id"])
    out = "%s %s %d %d" % (t["kind"], t["id"], t["x"], t["y"])
    if t["kind"] == "object" and t.get("width"):
        out += " %s" % t["width"]
    if t["kind"] in BLOCKS:
        out += " %d %d" % (t.get("w", BLOCKS[t["kind"]][0]), t.get("h", BLOCKS[t["kind"]][1]))
    if t["kind"] == "breakable" and (t.get("dx") or t.get("dy")):
        out += " %d %d" % (t.get("dx", 0), t.get("dy", 0))
    return out


def with_things(text, things):
    """A decor file's text with its quest lines made `things`: those that
    match a line keep it, a changed one is rewritten where it is, the rest go,
    and new ones are added at the end."""
    left = [dict(t) for t in things]
    lines = text.split("\n")
    old = [(i, parse_line(line)) for i, line in enumerate(lines)]
    old = [(i, t) for i, t in old if t]
    keep = {}
    for i, t in old:
        for n in left:
            if line_for(n) == line_for(t):
                keep[i] = lines[i]
                left.remove(n)
                break
    for i, t in old:  # moved: the same thing, elsewhere
        if i not in keep:
            n = next((n for n in left if (n["kind"], n["id"]) == (t["kind"], t["id"])), None)
            if n:
                keep[i] = line_for(n)
                left.remove(n)
    gone = {i for i, _ in old} - set(keep)
    out = [keep.get(i, line) for i, line in enumerate(lines) if i not in gone]
    while out and out[-1] == "":
        out.pop()
    return "\n".join(out + [line_for(n) for n in left]) + "\n"


def placed(model):
    """The model's placements by what they are: {kind: {id: {room: [x, y]}}},
    items as {id: [[room, x, y], ...]}, since there can be several."""
    out = {kind: {} for kind in PLACED + ("foe",)}
    for room, things in model["placed"].items():
        for t in things:
            if t["kind"] == "item":
                out["item"].setdefault(t["id"], []).append([room, t["x"], t["y"]])
            else:
                out[t["kind"]].setdefault(t["id"], {})[room] = [t["x"], t["y"]]
    return out


# --- Loading ------------------------------------------------------------------------

def npc_ids():
    return sorted(f[:-5] for f in os.listdir(NPCS) if f.endswith(".json"))


def world_rooms():
    """The rooms with a map that are in the world being worked on."""
    rooms = world.load_source().get("rooms", {})
    return [r for r in world.map_ids() if r in rooms]


def load_model():
    things = {}
    for room in world_rooms():
        if os.path.exists(decor_path(room)):
            found = [t for t in map(parse_line, read(decor_path(room)).split("\n")) if t]
            if found:
                things[room] = found
    return {"data": json.loads(read(QUESTS)), "npcs": {n: json.loads(read(os.path.join(NPCS, n + ".json"))) for n in npc_ids()},
            "placed": things}


def load_context():
    """What quests are checked against that isn't theirs to change."""
    source = world.load_source()
    context = {"rooms": {}, "decor": {}, "enemies": {}, "threats": load_threats()}
    context["abilities"] = re.findall(r'^const [A-Z_]+ := &"(\w+)"', read(os.path.join(ROOT, "scripts", "autoload", "game_state.gd")), re.M)
    context["breakable_art"] = sorted(f[:-4] for f in os.listdir(os.path.join(ROOT, "assets", "breakables")) if f.endswith(".png"))
    context["creatures"] = sorted(set(re.findall(r'"id":\s*"(\w+)"', read(os.path.join(ROOT, "BESTIARY", "creatures.json")))))
    context["art"] = sorted(os.path.relpath(os.path.join(folder, f), ART)[:-4].replace(os.sep, "/")
                            for folder, _, files in os.walk(ART) for f in files if f.endswith(".png"))
    for room, info in source.get("rooms", {}).items():
        rows = world.load_map(room)
        context["rooms"][room] = {"name": info.get("name", room), "zone": info.get("zone", ""), "tiles": [len(rows[0]), len(rows)]}
        props, enemies = [], []
        if os.path.exists(decor_path(room)):
            for line in read(decor_path(room)).split("\n"):
                p = line.split("#")[0].split()
                if len(p) >= 4 and p[0] == "enemy" and "named" not in p:
                    enemies.append({"id": p[1], "x": int(p[2]), "y": int(p[3]), "rank": p[4] if len(p) > 4 else "normal"})
                elif len(p) >= 3 and p[0] not in COMMANDS and re.match(r"^-?\d+$", p[1]) and re.match(r"^-?\d+$", p[2]):
                    offset = [float(p[3]), float(p[4])] if len(p) >= 5 else [0, 0]
                    props.append({"name": p[0], "x": int(p[1]), "y": int(p[2]), "dx": offset[0], "dy": offset[1]})
        context["decor"][room], context["enemies"][room] = props, enemies
        context["rooms"][room]["bed"] = bool(world.find_beds(room))
    context["switches"] = load_switches()
    return context


def load_switches():
    """What in the world's rooms stays changed once the cat's changed it:
    valves and cracked floors, from the baked rooms, by the world flag that
    says it has been: {flag: {"room", "kind", "x", "y"}} (Valve and
    CrackedFloor, _flag_key)."""
    out = {}
    for room in world.load_source().get("rooms", {}):
        path = os.path.join(SCENES, room + ".tscn")
        if not os.path.exists(path):
            continue
        text = read(path)
        kinds = {m[1]: m[0] for m in re.findall(r'^\[ext_resource type="PackedScene".*?path="res://scenes/world/(valve|cracked_floor)\.tscn" id="(\w+)"\]', text, re.M)}
        for node in text.split("\n[node ")[1:]:
            m = re.match(r'name="(\w+)".*instance=ExtResource\("(\w+)"\)\]', node)
            at = re.search(r"^position = Vector2\(([-\d.]+), ([-\d.]+)\)", node, re.M)
            if not m or m.group(2) not in kinds:
                continue
            x, y = (float(at.group(1)), float(at.group(2))) if at else (0.0, 0.0)
            if kinds[m.group(2)] == "valve":
                drains = bool(re.search(r"^kind = 1$", node, re.M))
                out["res://scenes/rooms/%s.tscn:%s" % (room, m.group(1))] = {"room": room, "kind": "drain" if drains else "gate", "x": int(x // TILE), "y": int(y // TILE) - 1}
            else:
                out["cracked:%s:%d,%d" % (room, x // TILE, y // TILE)] = {"room": room, "kind": "floor", "x": int(x // TILE), "y": int(y // TILE)}
    return out


def zones_and_beds():
    """{room: {"zone", "bed": whether it has one}}, for the simulator."""
    return {room: {"zone": info.get("zone", ""), "bed": bool(world.find_beds(room))} for room, info in world.load_source().get("rooms", {}).items()}


# Decor lines that aren't decorations (beds are kept: they take up).
COMMANDS = {"tileset", "background", "wallpaper", "ground", "platform", "wind", "bees", "path", "enemy", "spawn", "hazard", "shrine", "sun", "ambush", "shut", "wave",
            *PLACED}


def stamp():
    """A fingerprint of every file the model's read from: if it's changed
    since, someone else has edited them."""
    h = hashlib.sha256()
    paths = [QUESTS] + [os.path.join(NPCS, n + ".json") for n in npc_ids()]
    paths += [decor_path(r) for r in world.map_ids() if os.path.exists(decor_path(r))]
    for p in paths:
        h.update(p.encode() + b"\0")
        with open(p, "rb") as f:
            h.update(f.read())
    return h.hexdigest()


# --- Enemies near NPCs (scripts/enemies/spawn_rules.gd) -------------------------------

FLYING = ("bat_", "crow_", "ghost_", "imp_", "wisp_", "eye_", "skull_", "shade_", "wraith_")


def load_threats():
    text = read(os.path.join(ROOT, "scripts", "enemies", "spawn_rules.gd"))
    out = {m[0]: json.loads(m[1]) for m in re.findall(r'^\t"(\w+)": (\{.*\}),$', text, re.M)}
    out["?"] = json.loads(re.search(r"^const UNKNOWN := (\{.*\})$", text, re.M).group(1))
    return out


def _time_to_hit(t, rank, d):
    scale = t["rank_speed"][rank] if "rank_speed" in t else [1.0, 1.15, 1.3][rank]
    move, best = t["move"] * scale, float("inf")
    if d <= t["reach"]:
        best = t["windup"]
    elif move > 0:
        best = (d - t["reach"]) / move + t["windup"]
    if "range" in t:
        approach = 0.0 if d <= t["range"] else (d - t["range"]) / move if move > 0 else float("inf")
        best = min(best, approach + t["shot_windup"] + min(d, t["range"]) / (t["shot"] * scale))
    return best


def keep_off(threats, creature, rank):
    """The nearest an enemy may be put to an NPC, px (SpawnRules
    min_bed_distance; the baker has the last word)."""
    t, r = threats.get(creature, threats["?"]), RANKS.index(rank) if rank in RANKS else 0
    d = 6.0 * TILE
    while _time_to_hit(t, r, d) < 1.0 and d < 1000.0:
        d += 2.0
    attack = t["attack"][r] if isinstance(t["attack"], list) else t["attack"]
    return max(d, attack + 1.0)


def too_near(context, room, things):
    """[[enemy, npc, how far, the least allowed], ...] for a room."""
    out = []
    enemies = [(e["id"], e["id"], e) for e in context["enemies"].get(room, [])]
    enemies += [(t["id"], t["creature"], t) for t in things if t["kind"] == "foe"]
    for name, creature, e in enemies:
        least = keep_off(context["threats"], creature, e.get("rank", "normal"))
        lift = 56 if creature.startswith(FLYING) else 0
        for t in things:
            if t["kind"] == "npc":
                d = (((e["x"] - t["x"]) * TILE) ** 2 + ((e["y"] - t["y"]) * TILE - lift) ** 2) ** 0.5
                if d < least:
                    out.append([name, t["id"], int(d), math.ceil(least)])
    return out


# --- Who mentions what ------------------------------------------------------------------

class Ref:
    """A mention of something by its id, and how to change it."""

    def __init__(self, kind, id, label, put):
        self.kind, self.id, self.label, self.put = kind, id, label, put


def _dicts(v):
    return [x for x in v if isinstance(x, dict)] if isinstance(v, list) else []


def _set(box, key):
    return lambda new: box.__setitem__(key, new)


def _rekey(box, old):
    """Renames a key, keeping its place."""
    def put(new):
        items = [(new if k == old else k, v) for k, v in box.items()]
        box.clear()
        box.update(items)
    return put


def _part(box, key, i):
    """Changes one side of "quest/objective"."""
    def put(new):
        parts = str(box[key]).split("/")
        parts[i] = new
        box[key] = "/".join(parts)
    return put


def _when_refs(when, label):
    if not isinstance(when, dict):
        return
    for q in list(when.get("quest", {})):
        yield Ref("quest", q, label, _rekey(when["quest"], q))
    for q, s in list(when.get("step", {}).items()):
        yield Ref("quest", q, label, _rekey(when["step"], q))
        # The key may have been renamed by then.
        yield Ref("step", "%s/%s" % (q, s), label, lambda new, w=when["step"], s=s: w.update({k: new for k, v in w.items() if v == s}))
    for part in ("any", "none"):
        for w in _dicts(when.get(part)):
            yield from _when_refs(w, label)
    for key in ("heard", "rested"):
        v = when.get(key)
        for i, x in enumerate(v if isinstance(v, list) else [v] if v else []):
            box, at = (v, i) if isinstance(v, list) else (when, key)
            if "/" in str(x):
                yield Ref("npc", str(x).split("/")[0], label, _part(box, at, 0))
                yield Ref("talk", str(x), label, _part(box, at, 1))
            else:
                yield Ref("quest", x, label, _set(box, at))
    for key, kind in (("milestone", "milestone"), ("no_milestone", "milestone"), ("ability", "ability"), ("room", "room"), ("equipment", "equipment")):
        v = when.get(key)
        for i, x in enumerate(v if isinstance(v, list) else [v] if v else []):
            yield Ref(kind, x, label, _set(v, i) if isinstance(v, list) else _set(when, key))
    for i in list(when.get("item", {})):
        yield Ref("item", i, label, _rekey(when["item"], i))
    v = when.get("flag")
    for i, x in enumerate(v if isinstance(v, list) else [v] if v else []):
        kind, _, id = str(x).partition(":")
        if kind in FLAG_KINDS and id:
            put = _set(v, i) if isinstance(v, list) else _set(when, "flag")
            yield Ref(FLAG_KINDS[kind], id, label, lambda new, put=put, flag=kind: put("%s:%s" % (flag, new)))


# World flags that are about a thing: what they start with, and its kind.
FLAG_KINDS = {"foe": "foe", "door": "door", "spot": "spot", "broke": "breakable", "rested": "room"}


def _reward_refs(rewards, label):
    for r in _dicts(rewards):
        if r.get("type") in ("equipment", "item", "milestone", "ability") and r.get("id"):
            yield Ref(r["type"], r["id"], label, _set(r, "id"))
        elif r.get("type") == "open" and r.get("door"):
            yield Ref("door", r["door"], label, _set(r, "door"))
        elif r.get("type") == "choice":
            yield from _reward_refs(r.get("of"), label)
        elif r.get("room"):
            v = r["room"]
            for i, x in enumerate(v if isinstance(v, list) else [v]):
                yield Ref("room", x, label, _set(v, i) if isinstance(v, list) else _set(r, "room"))


def _lesson_refs(data):
    for id, x in data.get("lessons", {}).items():
        yield from _when_refs(x.get("when"), "Lesson: %s" % id)
    for id, x in data.get("breakables", {}).items():
        yield from _when_refs(x.get("when"), "Thing to break: %s" % (x.get("name") or id))


def references(model):
    """Every mention of a quest, step, objective, item, NPC... by anything
    else, as Refs. Where a thing is itself defined isn't one."""
    data = model["data"]
    yield from _lesson_refs(data)
    for id, q in data.get("quests", {}).items():
        name = "Quest: %s" % (q.get("title") or id)
        yield from _when_refs(q.get("needs"), name + ", what it needs")
        start = q.get("start") or {}
        for kind in ("npc", "item", "room"):
            if start.get(kind):
                yield Ref(kind, start[kind], name + ", how it starts", _set(start, kind))
        for s in _dicts(q.get("steps")):
            for o in _dicts(s.get("objectives")):
                for kind in ("item", "npc", "room", "object", "foe", "spot", "breakable"):
                    if o.get(kind):
                        yield Ref(kind, o[kind], "%s, \"%s\"" % (name, o.get("text") or o.get("id")), _set(o, kind))
        if q.get("hand_in"):
            yield Ref("npc", q["hand_in"], name + ", who it's handed in to", _set(q, "hand_in"))
        yield from _reward_refs(q.get("rewards"), name + ", rewards")
        yield from _reward_refs(q.get("bonus"), name + ", bonus")
    for id, item in data.get("items", {}).items():
        yield from _reward_refs(item.get("gives"), "Item: %s, what it gives" % (item.get("name") or id))
        yield from _when_refs(item.get("when"), "Item: %s, when it's there" % (item.get("name") or id))
    for table, kind in (("items", "item"), ("equipment", "equipment")):
        for id, item in data.get(table, {}).items():
            if item.get("icon"):
                yield Ref("icon", item["icon"], "%s's picture" % (item.get("name") or id), _set(item, "icon"))
    for id, npc in model["npcs"].items():
        who = npc.get("name") or id
        if npc.get("look"):
            yield Ref("npc", npc["look"], "%s borrows their look" % who, _set(npc, "look"))
        yield from _when_refs((npc.get("later") or {}).get("when"), "When %s looks different" % who)
        for p in _dicts(npc.get("places")):
            yield Ref("room", p.get("room"), "Where %s lives" % who, _set(p, "room"))
            yield from _when_refs(p.get("when"), "Where %s lives" % who)
        for t in _dicts(npc.get("talks")):
            label = "%s's conversation \"%s\"" % (who, t.get("id"))
            yield from _when_refs(t.get("when"), label)
            for k in ("offer", "hand_in", "during", "objective"):
                if t.get(k):
                    quest = str(t[k]).split("/")[0]
                    yield Ref("quest", quest, label, _part(t, k, 0))
                    if k == "objective":
                        yield Ref("objective", str(t[k]), label, _part(t, k, 1))
    for room, things in model["placed"].items():
        for t in things:
            yield Ref(t["kind"], t["id"], "Put in %s" % room, _set(t, "id"))


def uses(model, kind, id):
    """What mentions it, each place once."""
    out = []
    for r in references(model):
        if (r.kind, r.id) == (kind, id) and r.label not in out:
            out.append(r.label)
    return out


# --- Changing ids ---------------------------------------------------------------------------

ID = re.compile(r"^[a-z][a-z0-9_]*$")


def _home(model, kind, id):
    """Where a thing's defined: the dictionary it's a key of, or, for a step,
    objective or conversation, its own."""
    if kind == "npc":
        return model["npcs"]
    if kind in SECTIONS:
        return model["data"].setdefault(SECTIONS[kind], {})
    owner, _, part = id.partition("/")
    if kind == "talk":
        return next(t for t in model["npcs"][owner]["talks"] if t.get("id") == part)
    steps = model["data"]["quests"][owner]["steps"]
    if kind == "step":
        return next(s for s in steps if s.get("id") == part)
    return next(o for s in steps for o in s["objectives"] if o.get("id") == part)


def _siblings(model, kind, id):
    if kind == "npc" or kind in SECTIONS:
        return set(_home(model, kind, id))
    owner = id.split("/")[0]
    if kind == "talk":
        return {t.get("id") for t in model["npcs"][owner]["talks"]}
    steps = model["data"]["quests"][owner]["steps"]
    return {s.get("id") for s in steps} if kind == "step" else {o.get("id") for s in steps for o in s["objectives"]}


def rename(model, kind, id, new):
    """The model with a thing's id changed, there and everywhere it's
    mentioned. For a step, objective or conversation `id` is "owner/id"."""
    model = copy.deepcopy(model)
    if not ID.match(new):
        raise ValueError("An id is small letters, digits and _, starting with a letter")
    if new in _siblings(model, kind, id):
        raise ValueError("There's already one called %s" % new)
    refs = [r for r in references(model) if (r.kind, r.id) == (kind, id)]
    home = _home(model, kind, id)
    if kind == "npc" or kind in SECTIONS:
        # Its art's still called what it was.
        if kind == "npc" and not home[id].get("look"):
            home[id]["look"] = id
        if kind in ("item", "equipment") and not home[id].get("icon"):
            home[id]["icon"] = id
        for r in refs:
            if r.kind != "npc" or r.label != "%s borrows their look" % (home[id].get("name") or id):
                r.put(new)
        _rekey(home, id)(new)
    else:
        for r in refs:
            r.put(new)
        home["id"] = new
    return model


def delete(model, kind, id):
    """The model without a thing, where it was put in rooms, and (for a quest)
    the conversations that were its own. Other mentions are left, for the
    checker to point at."""
    model = copy.deepcopy(model)
    if kind == "npc" or kind in SECTIONS:
        _home(model, kind, id).pop(id)
        if kind in PLACED + ("foe",):
            for room in list(model["placed"]):
                model["placed"][room] = [t for t in model["placed"][room] if (t["kind"], t["id"]) != (kind, id)]
        if kind == "quest":
            for npc in model["npcs"].values():
                npc["talks"] = [t for t in npc.get("talks", []) if not any(str(t.get(k, "")).split("/")[0] == id for k in ("offer", "hand_in", "during", "objective"))]
    return model


# --- Writing ---------------------------------------------------------------------------------

ORDER = {
    "top": ["milestones", "items", "equipment", "foes", "doors", "objects", "spots", "breakables", "lessons", "quests"],
    "quest": ["title", "draft", "about", "needs", "start", "thinks", "steps", "hand_in", "rewards", "bonus"],
    "step": ["id", "objectives"],
    "objective": ["id", "type", "either", "item", "creature", "rank", "foe", "spot", "breakable", "what", "room", "zone", "object", "flag", "count", "with", "npc", "text", "optional", "hint"],
    "reward": ["type", "id", "door", "flag", "room", "zone", "closed", "amount", "count", "text", "of"],
    "npc": ["name", "draft", "kind", "look", "understands", "sprite", "later", "places", "scratched", "talks"],
    "talk": ["id", "draft", "offer", "hand_in", "objective", "during", "when", "last", "lines", "again", "accept", "decline"],
    "thing": ["name", "slot", "icon", "art", "about", "creature", "size", "prompt", "effect", "says", "locked", "latch", "bolt", "with", "sturdy", "early", "solid", "shout", "gives", "text", "when"],
    "line": ["who", "text", "means", "mood", "replies", "then"],
    "place": ["when", "room"],
}
# A list of short things stays on one line up to this long.
INLINE = 92


def ordered(d, kind):
    order = ORDER[kind]
    keys = sorted(d, key=lambda k: order.index(k) if k in order else len(order))
    return {k: d[k] for k in keys}


def _in(v):
    """On one line, its keys in order."""
    if isinstance(v, dict):
        kind = "line" if "text" in v and "type" not in v and "id" not in v else "reward" if "type" in v and "text" not in v else None
        if kind:
            v = ordered(v, kind)
        return "{" + ", ".join("%s: %s" % (json.dumps(k, ensure_ascii=False), _in(x)) for k, x in v.items()) + "}"
    if isinstance(v, list):
        return "[" + ", ".join(_in(x) for x in v) + "]"
    return json.dumps(v, ensure_ascii=False)


def _block(pairs, depth, brackets="{}"):
    """`pairs`: ready-made strings, one a line."""
    tab = "\t" * (depth + 1)
    if not pairs:
        return brackets
    return brackets[0] + "\n" + ",\n".join(tab + p for p in pairs) + "\n" + "\t" * depth + brackets[1]


def _keyed(d, depth, how):
    return _block(["%s: %s" % (json.dumps(k, ensure_ascii=False), how(k, v, depth + 1)) for k, v in d.items()], depth)


def _list(v, depth, how=None):
    """On one line if there's just one or it's short, else one a line."""
    how = how or (lambda x, _d: _in(x))
    one = _in(v)
    if not any("replies" in x or x.get("type") == "choice" for x in _dicts(v)) and (len(v) <= 1 or len(one) <= INLINE):
        return one
    return _block([how(x, depth + 1) for x in v], depth, "[]")


def _line(v, depth):
    if "replies" not in v:
        return _in(v)
    inner = _block([_in(r) for r in v["replies"]], depth, "[]")
    rest = {k: x for k, x in v.items() if k != "replies"}
    return "{" + "".join("%s: %s, " % (json.dumps(k), _in(x)) for k, x in rest.items()) + '"replies": ' + inner + "}"


def _reward(r, depth):
    """A choice has a line for each of what there is to choose from."""
    if r.get("type") != "choice" or not _dicts(r.get("of")):
        return _in(r)
    return '{"type": "choice", "of": ' + _block([_in(ordered(x, "reward")) for x in r["of"]], depth, "[]") + "}"


def _quest(_k, q, depth):
    def step(s, d):
        return _keyed(ordered(s, "step"), d, lambda k, v, dd: _block([_in(ordered(o, "objective")) for o in v], dd, "[]") if k == "objectives" else _in(v))

    def part(k, v, d):
        if k == "steps":
            return _block([step(s, d + 1) for s in v], d, "[]")
        if k == "thinks":
            return _keyed(v, d, lambda _k, lines, dd: _block([_line(x, dd + 1) for x in lines], dd, "[]"))
        if k in ("rewards", "bonus"):
            return _list([ordered(r, "reward") for r in v], d, _reward)
        return _in(v)
    return _keyed(ordered(q, "quest"), depth, part)


def quests_text(data):
    def section(name, table, depth):
        if name == "quests":
            return _keyed(table, depth, _quest)
        if name in ("items", "equipment"):
            return _keyed(table, depth, lambda _k, v, d: _keyed(ordered(v, "thing"), d, lambda _kk, x, _d: _in(x)))
        return _keyed(table, depth, lambda _k, v, _d: _in(ordered(v, "thing") if isinstance(v, dict) else v))
    return _keyed(ordered(data, "top"), 0, section) + "\n"


def npc_text(npc):
    def talk(t, depth):
        def part(k, v, d):
            return _list(v, d, _line) if k in ("lines", "again") else _in(v)
        return _keyed(ordered(t, "talk"), depth, part)

    def part(k, v, d):
        if k == "talks":
            return _block([talk(t, d + 1) for t in v], d, "[]")
        if k == "places":
            return _list([ordered(p, "place") for p in v], d) if len(v) < 2 else _block([_in(ordered(p, "place")) for p in v], d, "[]")
        return _in(v)
    return _keyed(ordered(npc, "npc"), 0, part) + "\n"


def tidy(model):
    """Without what says nothing: empty conditions, lists, false flags."""
    model = copy.deepcopy(model)

    def prune(d, keys):
        for k in keys:
            if k in d and d[k] in ({}, [], "", None, False):
                del d[k]
    for q in model["data"].get("quests", {}).values():
        for k in ("start", "done"):
            prune(q.get("thinks") or {}, [k])
        prune(q, ["needs", "draft", "thinks", "hand_in", "bonus"])
        for s in _dicts(q.get("steps")):
            for o in _dicts(s.get("objectives")):
                prune(o, ["optional", "hint", "either", "room", "zone", "rank", "with"])
    for table in ("items", "equipment"):
        for item in model["data"].get(table, {}).values():
            prune(item, ["gives", "icon", "when"])
    for table in ("breakables", "lessons"):
        for thing in model["data"].get(table, {}).values():
            prune(thing, ["when", "early"])
    for npc in model["npcs"].values():
        prune(npc, ["draft", "look", "scratched", "later"])
        if npc.get("understands") is True:
            del npc["understands"]
        for p in _dicts(npc.get("places")):
            prune(p, ["when"])
        for t in _dicts(npc.get("talks")):
            prune(t, ["draft", "when", "last", "again"])
            for line in _all_lines(t):
                if line.get("mood") == "plain":
                    del line["mood"]
                prune(line, ["mood", "means"])
                if line.get("who") == "npc":
                    del line["who"]
    model["placed"] = {r: t for r, t in model["placed"].items() if t}
    return model


def _all_lines(talk):
    todo = [x for k in ("lines", "again") for x in _dicts(talk.get(k))]
    todo += [x for k in ("accept", "decline") for x in _dicts((talk.get(k) or {}).get("then"))]
    while todo:
        line = todo.pop()
        yield line
        for r in _dicts(line.get("replies")):
            todo += _dicts(r.get("then"))


def save(model):
    """Writes what's changed. Returns the paths written (from the root), and
    the rooms whose placements did."""
    model = tidy(model)
    for npc in model["npcs"]:  # they name files
        if not ID.match(npc):
            raise ValueError("%r can't be an NPC's id" % npc)
    for room in model["placed"]:
        if room not in world.map_ids():
            raise ValueError("No room called %r" % room)
    texts = {QUESTS: quests_text(model["data"])}
    texts.update({os.path.join(NPCS, n + ".json"): npc_text(npc) for n, npc in model["npcs"].items()})
    rooms = []
    for room in world_rooms():
        path = decor_path(room)
        old = read(path) if os.path.exists(path) else ""
        things = model["placed"].get(room, [])
        was = [line_for(t) for t in map(parse_line, old.split("\n")) if t]
        if sorted(was) != sorted(map(line_for, things)):
            texts[path] = with_things(old, things)
            rooms.append(room)
    written = []
    for path, text in texts.items():
        if not os.path.exists(path) or read(path) != text:
            write(path, text)
            written.append(os.path.relpath(path, ROOT))
    for n in npc_ids():
        if n not in model["npcs"]:
            os.remove(os.path.join(NPCS, n + ".json"))
            written.append("data/npcs/%s.json (deleted)" % n)
    return written, rooms


# --- Baking rooms -------------------------------------------------------------------------------

def unbaked(model=None):
    """Rooms whose scene doesn't have what their decor file puts in them."""
    out = []
    model = model or load_model()
    for room in world_rooms():
        path = os.path.join(SCENES, room + ".tscn")
        if not os.path.exists(path):
            continue
        want = sorted([t["kind"], t["id"], t["x"] * TILE + (0 if t["kind"] in BLOCKS else TILE // 2) + t.get("dx", 0), (t["y"] + (0 if t["kind"] in BLOCKS else 1)) * TILE + t.get("dy", 0)]
                      for t in model["placed"].get(room, []))
        have = []
        for node in read(path).split("\n[node ")[1:]:
            m = re.search(r'^(npc|item|object|door|spot|breakable|lesson|foe)_id = "(\w+)"', node, re.M)
            at = re.search(r"^position = Vector2\(([-\d.]+), ([-\d.]+)\)", node, re.M)
            if m:
                x, y = (float(at.group(1)), float(at.group(2))) if at else (0.0, 0.0)
                have.append([m.group(1), m.group(2), x, y])
        if want != sorted(have):
            out.append(room)
    return out


def godot():
    """The Godot to bake with ($GODOT, or godot on the PATH, or a Mac's
    Applications), or None."""
    tries = [os.environ.get("GODOT") or "godot", "godot4", "/Applications/Godot.app/Contents/MacOS/Godot"]
    return next(filter(None, map(shutil.which, tries)), None)


def build_world():
    with contextlib.redirect_stdout(io.StringIO()):
        world.build()


def bake(room):
    """Bakes a room's scene. Returns what went wrong, or ""."""
    exe = godot()
    if exe is None:
        return "Godot isn't on the PATH (or set GODOT to it)"
    try:
        run = subprocess.run([exe, "--headless", "--path", ROOT, "res://tools/bake_room.tscn", "--", room],
                             capture_output=True, text=True, timeout=180)
    except subprocess.TimeoutExpired:
        return "Godot took too long"
    if run.returncode == 0 and "Baked" in run.stdout:
        return ""
    errors = [line.split("ERROR: ", 1)[1] for line in (run.stdout + run.stderr).splitlines()
              if "ERROR: " in line and "resources still in use" not in line and "leaked" not in line]
    return "; ".join(errors[:3]) or "the baker stopped (code %d)" % run.returncode


def save_and_bake(model, rooms_to_bake=()):
    """Saves, rebuilds the world's data and bakes the rooms that changed (and
    any others given). All or nothing: if the baker refuses a room, every file
    is put back as it was. Returns {written, baked, refused: {room: why},
    waiting: rooms to bake by hand, with no Godot here}."""
    paths = [QUESTS, world.OUTPUT] + [os.path.join(NPCS, n + ".json") for n in set(npc_ids()) | set(model["npcs"])]
    paths += [decor_path(r) for r in world.map_ids()] + [os.path.join(SCENES, r + ".tscn") for r in world.map_ids()]
    before = {p: read(p) if os.path.exists(p) else None for p in paths}
    out = {"written": [], "baked": [], "refused": {}, "waiting": []}

    def put_back():
        for p, text in before.items():
            if text is None:
                if os.path.exists(p):
                    os.remove(p)
            elif not os.path.exists(p) or read(p) != text:
                write(p, text)
    try:
        out["written"], rooms = save(model)
        if rooms:
            build_world()
        for room in sorted(set(rooms) | set(rooms_to_bake)):
            if godot() is None:
                out["waiting"].append(room)
                continue
            why = bake(room)
            if why:
                out["refused"][room] = why
            else:
                out["baked"].append(room)
    except BaseException:
        put_back()
        raise
    if out["refused"]:
        put_back()
        out["written"], out["baked"] = [], []
    return out


# --- An example, for the self-tests ---------------------------------------------------------------

def example():
    """A small world of two rooms, two NPCs and two quests: (model, context)."""
    say = {"text": "Hello."}
    offer = {"accept": {"text": "All right."}, "decline": {"text": "Not now."}}
    model = {
        "data": {
            "milestones": {"met": "They've met"},
            "items": {"yarn": {"name": "Yarn", "about": "Red."}},
            "spots": {"shelf": {"name": "The shelf"}},
            "breakables": {"vase": {"name": "A vase", "art": "vase_blue"}},
            "lessons": {"hop": {"text": "{jump}: jump", "when": {"none": [{"flag": "broke:vase"}]}}},
            "quests": {
                "hello": {"title": "Hello", "about": "Meet Bo.", "start": {"npc": "ann"},
                          "steps": [{"id": "meet", "objectives": [{"id": "bo", "type": "talk", "npc": "bo", "text": "Talk to Bo"}]}],
                          "rewards": [{"type": "milestone", "id": "met"}]},
                "fetch": {"title": "Fetch", "about": "Find the yarn.", "needs": {"quest": {"hello": "done"}}, "start": {"npc": "bo"},
                          "steps": [{"id": "find", "objectives": [{"id": "yarn", "type": "item", "item": "yarn", "count": 2, "text": "Find the yarn"}]}],
                          "hand_in": "ann", "rewards": [{"type": "max_energy", "amount": 25}]},
            },
        },
        "npcs": {
            "ann": {"name": "Ann", "kind": "cat", "sprite": {}, "look": "ann", "places": [{"room": "one"}], "talks": [
                dict({"id": "ask", "offer": "hello", "lines": [say]}, **offer),
                {"id": "thanks", "hand_in": "fetch", "lines": [say]},
                {"id": "idle", "lines": [say]}]},
            "bo": {"name": "Bo", "kind": "mouse", "look": "bo", "places": [{"room": "two"}], "talks": [
                {"id": "met", "objective": "hello/bo", "lines": [say]},
                dict({"id": "ask", "offer": "fetch", "lines": [say]}, **offer),
                {"id": "found", "when": {"step": {"fetch": "find"}, "item": {"yarn": 1}}, "lines": [say]},
                {"id": "idle", "lines": [say]}]},
        },
        "placed": {
            "one": [{"kind": "npc", "id": "ann", "x": 5, "y": 10}, {"kind": "item", "id": "yarn", "x": 12, "y": 10},
                    {"kind": "spot", "id": "shelf", "x": 30, "y": 2, "w": 3, "h": 2},
                    {"kind": "breakable", "id": "vase", "x": 5, "y": 10, "dx": 2, "dy": -8}, {"kind": "lesson", "id": "hop", "x": 1, "y": 1, "w": 4, "h": 9}],
            "two": [{"kind": "npc", "id": "bo", "x": 5, "y": 10}, {"kind": "item", "id": "yarn", "x": 9, "y": 10}],
        },
    }
    context = {
        "rooms": {"one": {"name": "One", "zone": "house", "tiles": [40, 12], "bed": True}, "two": {"name": "Two", "zone": "house", "tiles": [40, 12]}},
        "switches": {"cracked:one:3,11": {"room": "one", "kind": "floor", "x": 3, "y": 11}},
        "abilities": ["dash"], "creatures": ["rat_grey"], "art": None, "decor": {"one": [{"name": "bed", "x": 20, "y": 10, "dx": 0, "dy": 0}]},
        "enemies": {"two": [{"id": "rat_grey", "x": 32, "y": 10, "rank": "normal"}]},
        "threats": {"rat_grey": {"attack": 96.0, "move": 150.0, "reach": 12.0, "windup": 0.0}, "?": {"attack": 1.0, "move": 0.0, "reach": 0.0, "windup": 0.0}},
    }
    return model, context


def out_of_step(model):
    """Rooms that need baking."""
    stale = unbaked(model)
    return ["%s: not baked since what's put in it changed (save in the editor, or bake it)" % r for r in stale]


def selftest():
    out = []

    def expect(ok, what):
        if not ok:
            out.append("self-test: " + what)
    # Written and read again, everything's as it was.
    model = load_model()
    expect(json.loads(quests_text(model["data"])) == model["data"], "data/quests.json isn't written back the same")
    for n, npc in model["npcs"].items():
        expect(json.loads(npc_text(npc)) == npc, "data/npcs/%s.json isn't written back the same" % n)
    # Renaming reaches every mention.
    m, _ = example()
    for kind, id, new in (("quest", "hello", "greet"), ("npc", "bo", "beau"), ("item", "yarn", "wool"), ("milestone", "met", "friends"),
                          ("objective", "hello/bo", "say_hi"), ("step", "fetch/find", "search")):
        r = rename(m, kind, id, new)
        left = [x.label for x in references(r) if (x.kind, x.id) == (kind, id) and "look" not in x.label]
        full = id.split("/")[0] + "/" + new if "/" in id else new
        expect(not left and len(uses(r, kind, full)) == len([u for u in uses(m, kind, id) if "look" not in u]), "renaming the %s %s misses %s" % (kind, id, left))
    expect(rename(m, "npc", "bo", "beau")["npcs"]["beau"]["look"] == "bo", "a renamed NPC loses its art")
    for new in ("fetch", "Bad Id", "../x"):
        try:
            rename(m, "quest", "hello", new)
            expect(False, "an id of %r is allowed" % new)
        except ValueError:
            pass
    # However deep it is, too.
    m["npcs"]["ann"]["talks"][2]["when"] = {"any": [{"heard": ["bo/idle", "bo/met"]}, {"none": [{"rested": "bo/idle", "item": {"yarn": 1}}, {"flag": "spot:shelf"}]}]}
    m["data"]["quests"]["fetch"]["rewards"].append({"type": "choice", "of": [{"type": "max_heart"}, {"type": "item", "id": "yarn"}]})
    r = rename(rename(rename(rename(m, "npc", "bo", "beau"), "talk", "beau/idle", "hum"), "item", "yarn", "wool"), "spot", "shelf", "ledge")
    expect(r["npcs"]["ann"]["talks"][2]["when"] == {"any": [{"heard": ["beau/hum", "beau/met"]}, {"none": [{"rested": "beau/hum", "item": {"wool": 1}}, {"flag": "spot:ledge"}]}]}
           and r["data"]["quests"]["fetch"]["rewards"][1]["of"][1]["id"] == "wool" and r["placed"]["one"][-3]["id"] == "ledge", "renaming misses what's inside an any, a none or a choice")
    m, _ = example()
    d = delete(m, "quest", "hello")
    expect([t["id"] for t in d["npcs"]["bo"]["talks"]] == ["ask", "found", "idle"] and uses(d, "quest", "hello"), "deleting a quest should take its conversations and leave other mentions")
    # A decor file: only its own lines change.
    text = "# A room\nSofa 3 4\nnpc ann 5 10\n# yarn here\nitem yarn 12 10\nenemy rat_grey 1 2 ultra named duke\n"
    things = [t for t in map(parse_line, text.split("\n")) if t]
    expect(with_things(text, things) == text, "a decor file isn't left alone")
    things[0]["x"] = 7
    things.pop(1)
    things.append({"kind": "door", "id": "attic", "x": 0, "y": 1, "w": 1, "h": 4})
    expect(with_things(text, things) == "# A room\nSofa 3 4\nnpc ann 7 10\n# yarn here\nenemy rat_grey 1 2 ultra named duke\ndoor attic 0 1 1 4\n",
           "a decor file's lines aren't changed in place")
    return out
