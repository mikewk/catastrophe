#!/usr/bin/env python3
"""The world: where every room sits, and how their portals link.

Portals are the openings in a room's outer edge: a run of open cells along
its top, bottom, left or right border in its text map (tools/rooms/<id>.txt;
corners never count). Each is named by its side and where its run starts:
  N<col> top, S<col> bottom (counted from the left), W<row> left, E<row> right
  (counted from the top), e.g. "E12" is an opening on the right edge whose top
  cell is row 12.

The source is tools/world/world.json (edited by hand or with
tools/world_editor.py):
  {
    "rooms": {"<room id>": {"zone": "house", "pos": [x, y]}, ...},
    "links": [["<room>:<portal>", "<room>:<portal>"], ...]
  }
`pos` is where the room's top-left tile sits on the world grid, in tiles.
A portal links by itself to the portal it faces in the room right beside it
(rooms touching edge to edge, the openings overlapping); `links` override
that, pairing two portals both ways, whatever rooms they're in.

From it, `build` writes data/world.json, which the game reads: every room's
scene, zone, position and size, and every portal's span and target. Don't
edit that file; rebuild it.

  python3 tools/world.py build   # write data/world.json
  python3 tools/world.py check   # report problems; fails if data/world.json is stale
"""
import json
import os
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
ROOMS_DIR = os.path.join(ROOT, "tools", "rooms")
SOURCE = os.path.join(ROOT, "tools", "world", "world.json")
OUTPUT = os.path.join(ROOT, "data", "world.json")

# Cells that close an edge: solid ground and soft blocks. Anything else on
# the border (open air, platforms, water...) is an opening.
CLOSED = set("#S")
SIDES = "NSWE"
OPPOSITE = {"N": "S", "S": "N", "W": "E", "E": "W"}
ZONES = ["alley", "basement", "sewer", "house", "barn", "rooftop", "park", "dark_forest"]


def map_ids():
    """Every room with a text map."""
    return sorted(f[:-4] for f in os.listdir(ROOMS_DIR)
                  if f.endswith(".txt") and not f.endswith((".hint.txt", ".decor.txt")))


def load_map(room_id):
    """The room's text map as rows of equal width (short rows padded open)."""
    with open(os.path.join(ROOMS_DIR, room_id + ".txt")) as f:
        rows = [r.rstrip("\n") for r in f if r.strip("\n") != ""]
    width = max(len(r) for r in rows)
    return [r.ljust(width) for r in rows]


def find_portals(rows):
    """The openings in a map's border: {id: {side, start, length}}."""
    h, w = len(rows), len(rows[0])
    edges = {
        "N": [rows[0][x] for x in range(1, w - 1)],
        "S": [rows[h - 1][x] for x in range(1, w - 1)],
        "W": [rows[y][0] for y in range(1, h - 1)],
        "E": [rows[y][w - 1] for y in range(1, h - 1)],
    }
    portals = {}
    for side, cells in edges.items():
        run = None
        for i, ch in enumerate(cells + ["#"]):
            if ch not in CLOSED:
                if run is None:
                    run = i
            elif run is not None:
                start = run + 1  # past the corner
                portals["%s%d" % (side, start)] = {"side": side, "start": start, "length": i - run}
                run = None
    return portals


def load_source(path=SOURCE):
    with open(path) as f:
        return json.load(f)


def span(room, portal):
    """A portal's cells on the world grid: (fixed coordinate, first, last).
    For N / S the fixed coordinate is the row just outside the room; for W / E
    the column just outside it. The span runs along the edge."""
    x, y = room["pos"]
    w, h = room["size"]
    s, n = portal["start"], portal["length"]
    side = portal["side"]
    if side == "N":
        return (y - 1, x + s, x + s + n - 1)
    if side == "S":
        return (y + h, x + s, x + s + n - 1)
    if side == "W":
        return (x - 1, y + s, y + s + n - 1)
    return (x + w, y + s, y + s + n - 1)


def edge_line(room, side):
    """The row or column of the room's own border on that side (world tiles)."""
    x, y = room["pos"]
    w, h = room["size"]
    return {"N": y, "S": y + h - 1, "W": x, "E": x + w - 1}[side]


def resolve(source):
    """Rooms with their portals and where each leads, and a list of problems.
    Returns (rooms, problems); rooms is what data/world.json holds."""
    problems = []
    rooms = {}
    for rid, info in sorted(source.get("rooms", {}).items()):
        path = os.path.join(ROOMS_DIR, rid + ".txt")
        if not os.path.exists(path):
            problems.append("%s: no map tools/rooms/%s.txt" % (rid, rid))
            continue
        rows = load_map(rid)
        zone = info.get("zone", "")
        if zone not in ZONES:
            problems.append("%s: unknown zone %r" % (rid, zone))
        rooms[rid] = {
            "scene": "res://scenes/rooms/%s.tscn" % rid,
            "zone": zone,
            "pos": list(info.get("pos", [0, 0])),
            "size": [len(rows[0]), len(rows)],
            "portals": {pid: dict(p, to=None, link="none") for pid, p in find_portals(rows).items()},
        }
        if not os.path.exists(os.path.join(ROOT, "scenes", "rooms", rid + ".tscn")):
            problems.append("%s: not baked (scenes/rooms/%s.tscn missing)" % (rid, rid))

    # Rooms mustn't overlap on the world grid.
    ids = list(rooms)
    for i, a in enumerate(ids):
        for b in ids[i + 1:]:
            ra, rb = rooms[a], rooms[b]
            if (ra["pos"][0] < rb["pos"][0] + rb["size"][0] and rb["pos"][0] < ra["pos"][0] + ra["size"][0]
                    and ra["pos"][1] < rb["pos"][1] + rb["size"][1] and rb["pos"][1] < ra["pos"][1] + ra["size"][1]):
                problems.append("%s and %s overlap" % (a, b))

    # Overrides first.
    overridden = set()
    for pair in source.get("links", []):
        ends = []
        for end in pair:
            rid, _, pid = end.partition(":")
            if rid not in rooms or pid not in rooms[rid]["portals"]:
                problems.append("link %s <-> %s: %s isn't a portal" % (pair[0], pair[1], end))
                ends = None
                break
            ends.append((rid, pid))
        if not ends:
            continue
        for (rid, pid) in ends:
            if (rid, pid) in overridden:
                problems.append("%s:%s is in more than one link" % (rid, pid))
        (ra, pa), (rb, pb) = ends
        rooms[ra]["portals"][pa].update(to=[rb, pb], link="override")
        rooms[rb]["portals"][pb].update(to=[ra, pa], link="override")
        overridden.update(ends)

    # Then the rest link to whatever opening they face, edge to edge.
    for rid, room in rooms.items():
        for pid, p in room["portals"].items():
            if (rid, pid) in overridden:
                continue
            line, first, last = span(room, p)
            best, best_overlap = None, 0
            for oid, other in rooms.items():
                if oid == rid:
                    continue
                if edge_line(other, OPPOSITE[p["side"]]) != line:
                    continue
                for qid, q in other["portals"].items():
                    if q["side"] != OPPOSITE[p["side"]] or (oid, qid) in overridden:
                        continue
                    _, qa, qb = span(other, q)
                    overlap = min(last, qb) - max(first, qa) + 1
                    if overlap > best_overlap:
                        best, best_overlap = (oid, qid), overlap
            if best:
                p.update(to=list(best), link="auto")
            else:
                problems.append("%s:%s leads nowhere" % (rid, pid))
    # Auto links should pair up both ways.
    for rid, room in rooms.items():
        for pid, p in room["portals"].items():
            if p["link"] == "auto":
                oid, qid = p["to"]
                back = rooms[oid]["portals"][qid]["to"]
                if back != [rid, pid]:
                    problems.append("%s:%s leads to %s:%s, which leads to %s" % (
                        rid, pid, oid, qid, "%s:%s" % tuple(back) if back else "nowhere"))
    return rooms, problems


def generated(rooms):
    return {
        "_note": "Generated by tools/world.py from tools/world/world.json and the room maps. Don't edit; rebuild.",
        "rooms": rooms,
    }


def build():
    rooms, problems = resolve(load_source())
    os.makedirs(os.path.dirname(OUTPUT), exist_ok=True)
    with open(OUTPUT, "w") as f:
        json.dump(generated(rooms), f, indent=1, sort_keys=True)
        f.write("\n")
    return rooms, problems


def check():
    """Problems in the world, and whether data/world.json is up to date."""
    rooms, problems = resolve(load_source())
    try:
        with open(OUTPUT) as f:
            current = json.load(f)
    except (OSError, ValueError):
        current = None
    stale = current != json.loads(json.dumps(generated(rooms)))
    return problems, stale


def main(argv):
    cmd = argv[1] if len(argv) > 1 else "check"
    if cmd == "build":
        rooms, problems = build()
        portals = sum(len(r["portals"]) for r in rooms.values())
        print("Wrote %s: %d rooms, %d portals" % (os.path.relpath(OUTPUT, ROOT), len(rooms), portals))
        for p in problems:
            print("  warning:", p)
        return 0
    if cmd == "check":
        problems, stale = check()
        for p in problems:
            print("  problem:", p)
        if stale:
            print("  data/world.json is out of date: run python3 tools/world.py build")
        if not problems and not stale:
            print("World OK")
        return 1 if (problems or stale) else 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
