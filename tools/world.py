#!/usr/bin/env python3
"""The world: where every room sits, and how their portals link.

Portals are the openings in a room's outer edge: a run of open cells along
its top, bottom, left or right border in its text map (tools/rooms/<id>.txt;
corners never count). Each is named by its side and where its run starts:
  N<col> top, S<col> bottom (counted from the left), W<row> left, E<row> right
  (counted from the top), e.g. "E12" is an opening on the right edge whose top
  cell is row 12.

The world is a grid of world cells (a cell is about a quarter of a screen:
CELL_TILES tiles), and the map is drawn from it. Each room is a box on that
grid, at a position and of a size in world cells. A room's box needn't be
true to its size in tiles (a big room can be drawn small), so world
coordinates say where rooms are and how they link, never where anything is
inside a room. Each portal sits on its box's edge at the same relative spot
as in the room (its `world` span along that edge, in whole cells).

The source is tools/world/world.json (edited by hand or with
tools/world_editor.py):
  {
    "rooms": {"<room id>": {"zone": "house", "pos": [x, y], "size": [w, h]}, ...},
    "links": [["<room>:<portal>", "<room>:<portal>"], ...]
  }
`pos` is the box's top-left cell; `size` its width and height in cells (left
out, it's worked out from the room's size in tiles: default_size). A portal
links by itself to the facing portal of the next room that way: the nearest
room beyond that edge that its span reaches (overlapping across), if that
room has a facing portal lined up with it on the grid; nothing otherwise.
`links` override that, pairing two portals both ways, whatever rooms
they're in.

From it, `build` writes data/world.json, which the game reads: every room's
scene, zone, box, size in tiles, cat bed and what quests are about there
(NPCs, things to use, named enemies), and every portal's opening (in the
room's tiles), its span on the box's edge, its target, and the route the
map draws its link along (`route`, see route_links). Don't edit that file;
rebuild it.

  python3 tools/world.py build   # write data/world.json
  python3 tools/world.py check   # report problems; fails if data/world.json is stale
                                 # (and runs the self-test of the rules)
"""
import heapq
import json
import math
import os
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
ROOMS_DIR = os.path.join(ROOT, "tools", "rooms")
WORLDS = ["story", "test"]


def paths(name):
    """The world file it's edited in, and the folder of what the game reads:
    the story's in data/, the test world's in data/test/."""
    if name not in WORLDS:
        raise SystemExit("No world called %r: story or test" % name)
    story = name == "story"
    return (os.path.join(ROOT, "tools", "world", "world.json" if story else "test_world.json"),
            os.path.join(ROOT, "data") if story else os.path.join(ROOT, "data", "test"))


def take_world(argv):
    """Which world a command's about: `--world test` (taken out of argv), or
    CAT_WORLD in the environment, or the story's."""
    if "--world" in argv:
        i = argv.index("--world")
        name = argv[i + 1] if i + 1 < len(argv) else ""
        paths(name)
        os.environ["CAT_WORLD"] = name
        del argv[i:i + 2]
    return os.environ.get("CAT_WORLD") or "story"


WORLD = take_world(sys.argv)
SOURCE, DATA = paths(WORLD)
OUTPUT = os.path.join(DATA, "world.json")

# Cells that close an edge: solid ground, soft blocks and cracked floor. Anything else on
# the border (open air, platforms, water...) is an opening.
CLOSED = set("#SK")
SIDES = "NSWE"
OPPOSITE = {"N": "S", "S": "N", "W": "E", "E": "W"}
ZONES = ["alley", "basement", "sewer", "house", "barn", "rooftop", "park", "dark_forest"]
# How many of a room's tiles make one world cell by default (a quarter of a
# 640x368 screen): a one-screen room is a 4x2 box.
CELL_TILES = (10.0, 11.5)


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


def find_beds(room_id):
    """Where the room's cat beds are: the cells of its decor file's
    `bed x y` lines."""
    path = os.path.join(ROOMS_DIR, room_id + ".decor.txt")
    if not os.path.exists(path):
        return []
    with open(path) as f:
        lines = [line.split() for line in f]
    return [[int(p[1]), int(p[2])] for p in lines if len(p) >= 3 and p[0] == "bed"]


def find_things(room_id):
    """What quests are about in the room, from its decor file, each at its
    cell: {"npcs": {id: [x, y]}, "objects": ..., "spots": ..., "breakables": ...,
    "foes": (named enemies) ...},
    leaving out any there are none of."""
    path = os.path.join(ROOMS_DIR, room_id + ".decor.txt")
    out = {}
    if os.path.exists(path):
        with open(path) as f:
            for line in f:
                p = line.split("#")[0].split()
                if len(p) >= 4 and p[0] in ("npc", "object"):
                    out.setdefault(p[0] + "s", {})[p[1]] = [int(p[2]), int(p[3])]
                elif len(p) >= 4 and p[0] == "breakable":
                    out.setdefault("breakables", {})[p[1]] = [int(p[2]), int(p[3])]
                elif len(p) >= 6 and p[0] == "spot":  # its middle, along the bottom
                    out.setdefault("spots", {})[p[1]] = [int(p[2]) + int(p[4]) // 2, int(p[3]) + int(p[5]) - 1]
                elif len(p) >= 7 and p[0] == "enemy" and p[5] == "named":
                    out.setdefault("foes", {})[p[6]] = [int(p[2]), int(p[3])]
    return out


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


def default_size(tiles):
    """A room's box in world cells, from its size in tiles."""
    return [max(1, int(round(tiles[0] / CELL_TILES[0]))), max(1, int(round(tiles[1] / CELL_TILES[1])))]


def world_span(tiles, size, portal):
    """A portal's span along its box's edge, in whole cells from the box's
    corner: (first, end). It covers at least the same share of the edge as
    the opening does of the room's side."""
    across = tiles[0] if portal["side"] in "NS" else tiles[1]
    cells = size[0] if portal["side"] in "NS" else size[1]
    a = math.floor(portal["start"] / across * cells + 1e-9)
    b = math.ceil((portal["start"] + portal["length"]) / across * cells - 1e-9)
    a = min(max(a, 0), cells - 1)
    b = min(max(b, a + 1), cells)
    return [a, b]


def world_line(room, portal):
    """Where a portal is in world cells: (side, edge, first, end). For N / S
    the edge is the row of the box's top / bottom line and the span runs
    along x; for W / E the edge is a column line and the span runs along y."""
    x, y = room["pos"]
    w, h = room["size"]
    a, b = portal["world"]
    side = portal["side"]
    if side == "N":
        return (y, x + a, x + b)
    if side == "S":
        return (y + h, x + a, x + b)
    if side == "W":
        return (x, y + a, y + b)
    return (x + w, y + a, y + b)


def next_room(rooms, rid, portal):
    """The next room the portal looks into: the nearest whose box lies past
    that edge and reaches across the portal's span. None if there's none."""
    room = rooms[rid]
    edge, first, end = world_line(room, portal)
    side = portal["side"]
    best, best_gap = None, None
    for oid, other in rooms.items():
        if oid == rid:
            continue
        ox, oy = other["pos"]
        ow, oh = other["size"]
        if side in "WE":
            if not (oy < end and first < oy + oh):
                continue
            gap = ox - edge if side == "E" else edge - (ox + ow)
        else:
            if not (ox < end and first < ox + ow):
                continue
            gap = oy - edge if side == "S" else edge - (oy + oh)
        if gap < 0:
            continue
        if best_gap is None or gap < best_gap:
            best, best_gap = oid, gap
    return best


def resolve(source, maps=None):
    """Rooms with their portals and where each leads, and a list of problems.
    Returns (rooms, problems); rooms is what data/world.json holds. `maps`
    ({id: rows}) stands in for the map files (the self-test's made-up rooms)."""
    problems = []
    rooms = {}
    for rid, info in sorted(source.get("rooms", {}).items()):
        if maps is not None:
            rows = maps.get(rid)
            if rows is None:
                problems.append("%s: no map" % rid)
                continue
        else:
            path = os.path.join(ROOMS_DIR, rid + ".txt")
            if not os.path.exists(path):
                problems.append("%s: no map tools/rooms/%s.txt" % (rid, rid))
                continue
            rows = load_map(rid)
        zone = info.get("zone", "")
        if zone not in ZONES:
            problems.append("%s: unknown zone %r" % (rid, zone))
        tiles = [len(rows[0]), len(rows)]
        size = [int(v) for v in info.get("size", default_size(tiles))]
        if size[0] < 1 or size[1] < 1:
            problems.append("%s: its box must be at least 1x1" % rid)
            size = [max(1, size[0]), max(1, size[1])]
        portals = {}
        for pid, p in find_portals(rows).items():
            portals[pid] = dict(p, world=world_span(tiles, size, p), to=None, link="none")
        rooms[rid] = {
            "scene": "res://scenes/rooms/%s.tscn" % rid,
            "zone": zone,
            "pos": [int(v) for v in info.get("pos", [0, 0])],
            "size": size,
            "tiles": tiles,
            "portals": portals,
        }
        # What it's called, on the fast travel map.
        if info.get("name"):
            rooms[rid]["name"] = str(info["name"])
        # Its cat bed (a save point), if it has one: the map marks it, and a
        # saved game starts there. One a room: a bed goes by its room's id.
        beds = find_beds(rid) if maps is None else []
        if beds:
            rooms[rid]["bed"] = beds[0]
        # What the map marks for quests.
        if maps is None:
            rooms[rid].update(find_things(rid))
        if len(beds) > 1:
            problems.append("%s: more than one bed" % rid)
        # Two openings on one side squeezed into the same cells of the box.
        for side in SIDES:
            spans = sorted(p["world"] for p in portals.values() if p["side"] == side)
            for (a0, b0), (a1, b1) in zip(spans, spans[1:]):
                if a1 < b0:
                    problems.append("%s: two %s portals share a spot on its box (make the box bigger)" % (rid, side))
        if maps is None and not os.path.exists(os.path.join(ROOT, "scenes", "rooms", rid + ".tscn")):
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

    # Then the rest link to the facing portal of the next room that way,
    # lined up on the grid.
    for rid, room in rooms.items():
        for pid, p in room["portals"].items():
            if (rid, pid) in overridden:
                continue
            oid = next_room(rooms, rid, p)
            best, best_overlap = None, 0
            if oid is not None:
                _, first, end = world_line(room, p)
                other = rooms[oid]
                for qid, q in other["portals"].items():
                    if q["side"] != OPPOSITE[p["side"]] or (oid, qid) in overridden:
                        continue
                    _, qa, qb = world_line(other, q)
                    overlap = min(end, qb) - max(first, qa)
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


# Routing the map's link lines (route_links). The routes run on a grid of
# quarter cells, in steps of ROUTE_STEP.
ROUTE_STEP = 4
OUT = {"N": (0, -1), "S": (0, 1), "W": (-1, 0), "E": (1, 0)}
# Costs, in quarter cells of length: each bend; each step a quarter cell from
# a box (squeezed against it); each step along a stretch another route
# already runs on; each crossing of another route.
BEND_COST = 6
NEAR_COST = 1
SHARED_COST = 8
CROSS_COST = 4
# How far past the two ends' boxes a route first looks for its way (in
# quarter cells), and how much further each time it finds none.
ROUTE_MARGIN = 24


def _portal_point(room, portal):
    """A portal's middle on its box's edge, in quarter cells."""
    edge, first, end = world_line(room, portal)
    mid = (first + end) * ROUTE_STEP // 2
    edge *= ROUTE_STEP
    return (mid, edge) if portal["side"] in "NS" else (edge, mid)


def _plan_route(start, start_dir, goal, goal_dir, blocked, near, used_edges, used_points, window):
    """The cheapest path of steps on the grid from `start` (leaving in
    `start_dir`) to `goal` (arriving in `goal_dir`), inside `window`
    (x0, y0, x1, y1), or None."""
    x0, y0, x1, y1 = window
    gx, gy = goal

    def h(p):
        return abs(p[0] - gx) + abs(p[1] - gy)

    first = (start, start_dir)
    best = {first: 0}
    came = {}
    heap = [(h(start), 0, 0, start, start_dir)]
    counter = 0
    while heap:
        _, cost, _, p, d = heapq.heappop(heap)
        if best.get((p, d), None) != cost:
            continue
        if p == goal:
            path = [p]
            state = (p, d)
            while state in came:
                state = came[state]
                path.append(state[0])
            return path[::-1], cost
        for nd in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if nd == (-d[0], -d[1]):
                continue
            q = (p[0] + nd[0], p[1] + nd[1])
            if not (x0 <= q[0] <= x1 and y0 <= q[1] <= y1) or (q in blocked and q != goal):
                continue
            step = 1
            if nd != d:
                step += BEND_COST
            if q == goal and nd != goal_dir:
                step += BEND_COST  # it turns again, into the portal
            if q in near:
                step += NEAR_COST
            if (min(p, q), max(p, q)) in used_edges:
                step += SHARED_COST
            axes = used_points.get(q)
            if axes and ("v" if nd[0] else "h") in axes:
                step += CROSS_COST
            nc = cost + step
            if nc < best.get((q, nd), 1 << 60):
                best[(q, nd)] = nc
                came[(q, nd)] = (p, d)
                counter += 1
                heapq.heappush(heap, (nc + h(q), nc, counter, q, nd))
    return None


def _simplify(points):
    """Drops the points in the middle of straight runs."""
    out = [points[0]]
    for i in range(1, len(points) - 1):
        a, b, c = out[-1], points[i], points[i + 1]
        if (a[0] == b[0] == c[0]) or (a[1] == b[1] == c[1]):
            continue
        out.append(b)
    out.append(points[-1])
    return out


def route_links(rooms):
    """The way each link's line runs on the map, round the rooms: a path of
    straight runs and right-angled bends from portal to portal, through the
    gaps between the boxes, never across one. Each portal that leads
    somewhere gets `route` (the points, in world cells, from its own middle
    to its target's) and `route_direct` (true when no way round was found:
    the route is then the straight line between the two, which the map
    dashes where it crosses a room).

    A route leaves its portal straight out, half a cell, and comes into the
    other the same way; between, it keeps to the grid of quarter cells,
    preferring few bends, keeping off the boxes' edges where there's room,
    and keeping off the stretches other routes run on (so lines don't merge)
    and, a little, from crossing them. Every room's box counts, visited or
    not, so the routes don't change as the map fills in. Links are routed
    shortest first, so the short ones get the plain ways."""
    blocked, near = set(), set()
    xs, ys = [], []
    for room in rooms.values():
        bx, by = room["pos"][0] * ROUTE_STEP, room["pos"][1] * ROUTE_STEP
        bw, bh = room["size"][0] * ROUTE_STEP, room["size"][1] * ROUTE_STEP
        xs += [bx, bx + bw]
        ys += [by, by + bh]
        for x in range(bx - 1, bx + bw + 2):
            for y in range(by - 1, by + bh + 2):
                if bx <= x <= bx + bw and by <= y <= by + bh:
                    blocked.add((x, y))
                else:
                    near.add((x, y))
    near -= blocked
    links = []
    for rid in sorted(rooms):
        for pid in sorted(rooms[rid]["portals"]):
            p = rooms[rid]["portals"][pid]
            p.pop("route", None)
            p.pop("route_direct", None)
    for rid in sorted(rooms):
        for pid in sorted(rooms[rid]["portals"]):
            p = rooms[rid]["portals"][pid]
            if not p["to"]:
                continue
            oid, qid = p["to"]
            if (rid, pid) > (oid, qid) and rooms[oid]["portals"][qid]["to"] == [rid, pid]:
                continue  # routed from the other end
            q = rooms[oid]["portals"][qid]
            a, b = _portal_point(rooms[rid], p), _portal_point(rooms[oid], q)
            links.append((abs(a[0] - b[0]) + abs(a[1] - b[1]), rid, pid, oid, qid, a, b))
    links.sort()
    # Every portal's way straight out is kept for its own link.
    legs = {}
    for _, rid, pid, oid, qid, a, b in links:
        for room_id, port_id, at in ((rid, pid, a), (oid, qid, b)):
            d = OUT[rooms[room_id]["portals"][port_id]["side"]]
            legs[(room_id, port_id)] = [(at[0] + d[0] * i, at[1] + d[1] * i) for i in range(ROUTE_STEP // 2 + 1)]
    used_edges, used_points = set(), {}

    def take(path):
        for u, v in zip(path, path[1:]):
            used_edges.add((min(u, v), max(u, v)))
            axis = "h" if u[1] == v[1] else "v"
            used_points.setdefault(u, set()).add(axis)
            used_points.setdefault(v, set()).add(axis)

    for _, rid, pid, oid, qid, a, b in links:
        others = set()
        for key, leg in legs.items():
            if key not in ((rid, pid), (oid, qid)):
                for u, v in zip(leg, leg[1:]):
                    others.add((min(u, v), max(u, v)))
        leg_a, leg_b = legs[(rid, pid)], legs[(oid, qid)]
        d_a = OUT[rooms[rid]["portals"][pid]["side"]]
        d_b = OUT[rooms[oid]["portals"][qid]["side"]]
        path = None
        if a != b and leg_a[-1] not in blocked and leg_b[-1] not in blocked:
            s, g = leg_a[-1], leg_b[-1]
            margin = ROUTE_MARGIN
            lo_x, hi_x = min(xs) - ROUTE_MARGIN, max(xs) + ROUTE_MARGIN
            lo_y, hi_y = min(ys) - ROUTE_MARGIN, max(ys) + ROUTE_MARGIN
            ends = [rooms[rid], rooms[oid]]
            while path is None:
                wx0 = max(lo_x, min(r["pos"][0] for r in ends) * ROUTE_STEP - margin)
                wy0 = max(lo_y, min(r["pos"][1] for r in ends) * ROUTE_STEP - margin)
                wx1 = min(hi_x, max(r["pos"][0] + r["size"][0] for r in ends) * ROUTE_STEP + margin)
                wy1 = min(hi_y, max(r["pos"][1] + r["size"][1] for r in ends) * ROUTE_STEP + margin)
                found = _plan_route(s, d_a, g, (-d_b[0], -d_b[1]), blocked, near,
                                    used_edges | others, used_points, (wx0, wy0, wx1, wy1))
                if found:
                    path = leg_a[:-1] + found[0] + leg_b[::-1][1:]
                elif (wx0, wy0, wx1, wy1) == (lo_x, lo_y, hi_x, hi_y):
                    break
                margin *= 2
        direct = path is None
        if direct:
            path = [a, b]
        else:
            take(path)
        points = [[x / ROUTE_STEP, y / ROUTE_STEP] for x, y in _simplify(path)]
        rooms[rid]["portals"][pid].update(route=points, route_direct=direct)
        if rooms[oid]["portals"][qid]["to"] == [rid, pid]:
            rooms[oid]["portals"][qid].update(route=points[::-1], route_direct=direct)
    return rooms


def routed(source, maps=None):
    """resolve, and then route_links: what data/world.json holds."""
    rooms, problems = resolve(source, maps)
    return route_links(rooms), problems


def generated(rooms):
    return {
        "_note": "Generated by tools/world.py from tools/world/%s and the room maps. Don't edit; rebuild." % os.path.basename(SOURCE),
        "rooms": rooms,
    }


def build():
    rooms, problems = routed(load_source())
    os.makedirs(os.path.dirname(OUTPUT), exist_ok=True)
    with open(OUTPUT, "w") as f:
        json.dump(generated(rooms), f, indent=1, sort_keys=True)
        f.write("\n")
    return rooms, problems


def check():
    """Problems in the world, and whether data/world.json is up to date."""
    rooms, problems = routed(load_source())
    try:
        with open(OUTPUT) as f:
            current = json.load(f)
    except (OSError, ValueError):
        current = None
    stale = current != json.loads(json.dumps(generated(rooms)))
    return problems, stale


def _box(w, h, openings):
    """A made-up room map: walls round the edge, with these openings
    [(side, first, last), ...]."""
    g = [["#" if x in (0, w - 1) or y in (0, h - 1) else " " for x in range(w)] for y in range(h)]
    for side, a, b in openings:
        for i in range(a, b + 1):
            if side == "N": g[0][i] = " "
            if side == "S": g[h - 1][i] = " "
            if side == "W": g[i][0] = " "
            if side == "E": g[i][w - 1] = " "
    return ["".join(r) for r in g]


def selftest():
    """Checks the rules on made-up rooms. Returns a list of failures."""
    fails = []

    def expect(ok, what):
        if not ok:
            fails.append(what)

    maps = {
        "a": _box(40, 23, [("E", 4, 6), ("E", 18, 21)]),
        "b": _box(40, 12, [("W", 4, 6)]),
        "c": _box(40, 11, [("W", 6, 9)]),
        "far": _box(40, 23, [("W", 4, 6)]),
        "wall": _box(20, 23, []),
    }
    # Boxes default from tiles: a one-screen room is 4x2; portals sit at the
    # same relative spot, in whole cells.
    expect(default_size([40, 23]) == [4, 2] and default_size([80, 34]) == [8, 3] and default_size([12, 5]) == [1, 1],
           "default box sizes")
    rooms, problems = resolve({"rooms": {"a": {"zone": "house", "pos": [0, 0]},
                                         "b": {"zone": "house", "pos": [6, 0]},
                                         "c": {"zone": "house", "pos": [6, 1]}}, "links": []}, maps)
    expect(rooms["a"]["portals"]["E4"]["world"] == [0, 1] and rooms["a"]["portals"]["E18"]["world"] == [1, 2],
           "portal spans on the box edge")
    # Links reach across a gap to the next room that way, lined up.
    expect(rooms["a"]["portals"]["E4"]["to"] == ["b", "W4"] and rooms["a"]["portals"]["E18"]["to"] == ["c", "W6"]
           and not problems, "links across a gap to the next room that way: %s" % problems)
    # A nearer room in the way, with nothing facing, blocks the link.
    rooms, problems = resolve({"rooms": {"a": {"zone": "house", "pos": [0, 0]},
                                         "wall": {"zone": "house", "pos": [5, 0]},
                                         "far": {"zone": "house", "pos": [10, 0]}}, "links": []}, maps)
    expect(rooms["a"]["portals"]["E4"]["to"] is None and any("a:E4 leads nowhere" in p for p in problems),
           "a nearer room in the way blocks the link")
    # Not lined up: nothing.
    rooms, problems = resolve({"rooms": {"a": {"zone": "house", "pos": [0, 0]},
                                         "b": {"zone": "house", "pos": [6, 5]}}, "links": []}, maps)
    expect(rooms["a"]["portals"]["E4"]["to"] is None, "rooms not lined up don't link")
    # A box too small for two openings on one side is a problem; a link set
    # by hand goes anywhere.
    rooms, problems = resolve({"rooms": {"a": {"zone": "house", "pos": [0, 0], "size": [1, 1]},
                                         "far": {"zone": "house", "pos": [0, 9]}},
                               "links": [["a:E4", "far:W4"]]}, maps)
    expect(any("share a spot" in p for p in problems), "two portals squeezed into one spot")
    expect(rooms["a"]["portals"]["E4"]["to"] == ["far", "W4"] and rooms["far"]["portals"]["W4"]["link"] == "override",
           "a link set by hand")
    # Boxes mustn't overlap.
    rooms, problems = resolve({"rooms": {"a": {"zone": "house", "pos": [0, 0]},
                                         "b": {"zone": "house", "pos": [2, 1]}}, "links": []}, maps)
    expect(any("overlap" in p for p in problems), "overlapping boxes")
    # The map's link lines go round the rooms: a link set by hand past a room
    # in the way bends round it, never across a box, leaving and coming in
    # straight.
    rooms, problems = routed({"rooms": {"a": {"zone": "house", "pos": [0, 0]},
                                        "wall": {"zone": "house", "pos": [5, -1], "size": [2, 4]},
                                        "far": {"zone": "house", "pos": [8, 0]},
                                        "b": {"zone": "house", "pos": [0, 4]}},
                              "links": [["a:E4", "far:W4"]]}, maps)
    route = rooms["a"]["portals"]["E4"].get("route")
    expect(route and not rooms["a"]["portals"]["E4"]["route_direct"] and _route_clear(rooms, route)
           and route[0] == [4.0, 0.5] and route[1] == [4.5, 0.5] and route[-1] == [8.0, 0.5] and route[-2] == [7.5, 0.5]
           and rooms["far"]["portals"]["W4"]["route"] == route[::-1], "a route round a room in the way: %s" % route)
    # Boxes touching leave no way round: the route is the straight line.
    rooms, problems = routed({"rooms": {"a": {"zone": "house", "pos": [0, 0]},
                                        "far": {"zone": "house", "pos": [4, 0]}}, "links": []}, maps)
    p = rooms["a"]["portals"]["E4"]
    expect(p["to"] == ["far", "W4"] and p["route"] == [[4.0, 0.5], [4.0, 0.5]], "touching boxes: %s" % p.get("route"))
    # Walled in, with a room right in front of the far portal: no way round,
    # so the straight line, marked.
    walls = {"n": [-1, -2, 13, 2], "s": [-1, 2, 13, 2], "w": [-3, -2, 2, 6], "e": [12, -2, 2, 6]}
    world_src = {"rooms": {"a": {"zone": "house", "pos": [1, 0]}, "far": {"zone": "house", "pos": [7, 0]},
                           "mid": {"zone": "house", "pos": [6, 0], "size": [1, 1]}},
                 "links": [["a:E4", "far:W4"]]}
    for k, (x, y, w, h) in walls.items():
        world_src["rooms"]["wall_" + k] = {"zone": "house", "pos": [x, y], "size": [w, h]}
        maps["wall_" + k] = maps["wall"]
    maps["mid"] = maps["wall"]
    rooms, problems = routed(world_src, maps)
    p = rooms["a"]["portals"]["E4"]
    expect(p["route_direct"] and p["route"] == [[5.0, 0.5], [7.0, 0.5]], "no way round: a straight line (%s)" % p.get("route"))
    return fails


def _route_clear(rooms, route):
    """Whether a route runs in straight runs and right angles, and never
    across or along a box (but for its two ends)."""
    pts = [(int(x * ROUTE_STEP), int(y * ROUTE_STEP)) for x, y in route]
    steps = []
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        if ax != bx and ay != by:
            return False
        n = max(abs(bx - ax), abs(by - ay))
        steps += [(ax + (bx - ax) * i // n, ay + (by - ay) * i // n) for i in range(n)]
    steps.append(pts[-1])
    for x, y in steps[1:-1]:
        for room in rooms.values():
            bx, by = room["pos"][0] * ROUTE_STEP, room["pos"][1] * ROUTE_STEP
            if bx <= x <= bx + room["size"][0] * ROUTE_STEP and by <= y <= by + room["size"][1] * ROUTE_STEP:
                return False
    return True


def main(argv):
    cmd = argv[1] if len(argv) > 1 else "check"
    if cmd == "build":
        rooms, problems = build()
        portals = sum(len(r["portals"]) for r in rooms.values())
        print("Wrote %s: %d rooms, %d portals" % (os.path.relpath(OUTPUT, ROOT), len(rooms), portals))
        for p in problems:
            print("  warning:", p)
        return 0
    if cmd == "selftest":
        fails = selftest()
        for f in fails:
            print("  FAIL:", f)
        print("Self-test OK" if not fails else "%d self-test failure(s)" % len(fails))
        return 1 if fails else 0
    if cmd == "check":
        fails = selftest()
        for f in fails:
            print("  self-test FAIL:", f)
        problems, stale = check()
        for p in problems:
            print("  problem:", p)
        if stale:
            print("  %s is out of date: run python3 tools/world.py build%s" % (os.path.relpath(OUTPUT, ROOT), "" if WORLD == "story" else " --world " + WORLD))
        if not problems and not stale:
            print("World OK (%s)" % WORLD)
        return 1 if (problems or stale or fails) else 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
