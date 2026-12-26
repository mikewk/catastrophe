#!/usr/bin/env python3
"""Where the cat can get to in a room, from each way in, with a given set of
abilities. It reads the room's text map, so it can be run before baking.

    python3 tools/reach.py alley_bins                    # with no abilities
    python3 tools/reach.py alley_bins --with wall_jump   # or dash, dig: a,b,c
    python3 tools/reach.py alley_bins --from W38 --map   # draw what's reached

It plays thousands of jumps at once, a frame at a time, with the cat's own
numbers (scripts/player/player.gd): every place it can stand, running or not,
jump held or let go early, steering or not. From those it works out which ways
out each way in leads to.

By default it's a little worse than the cat (`--skill careful`), so what it says
can be reached is comfortable (`--skill exact` is the cat just as it is, for the
tests to play). `--skill perfect` is a little better than the
cat: use it to show that something can NOT be reached.

It knows ground, platforms, hazards, water, soft blocks (dig), pulley crates
(dash), wall jumps and ladders. It takes doors as shut. It doesn't know furniture's tops, moving
things or bouncing off enemies: keep those away from anything that's gated.
Needs numpy.
"""
import argparse
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import world  # noqa: E402

T = 16.0
HALF, TALL = 10.0, 18.0  # the cat's body
FPS = 60.0
RUN, SPRINT, WALL_PUSH = 150.0, 260.0, 170.0
AIR_ACCEL, AIR_DECEL = 1000.0, 600.0
GRAVITY = 2.0 * 72.0 / 0.36 ** 2
JUMP, WALL_JUMP = (2.0 * GRAVITY * 72.0) ** 0.5, (2.0 * GRAVITY * 64.0) ** 0.5
FALL, MAX_FALL, CUT = 1.6, 420.0, 0.45
# How fast, how high, how near a hazard it dares go (px it keeps clear; less than
# nothing, it brushes it), and the run-up it needs for a running jump (px).
SKILL = {"careful": (0.96, 0.96, 3.0, 12.0), "exact": (1.0, 1.0, 2.0, 12.0), "perfect": (1.03, 1.03, -3.0, 0.0)}
LADDER_ROWS = 6
SLIDE = 0.05  # seconds at its landing speed: how far it goes on before it stops
ABILITIES = ("dash", "wall_jump", "dig")


def find_doors(name):
    """The room's locked and latched doors: {id: (x, y, w, h)}, in cells."""
    path = os.path.join(world.ROOMS_DIR, name + ".decor.txt")
    out = {}
    if os.path.exists(path):
        with open(path) as f:
            for line in f:
                p = line.split("#")[0].split()
                if len(p) >= 6 and p[0] == "door":
                    out[p[1]] = tuple(int(v) for v in p[2:6])
    return out


class Room:
    def __init__(self, name, abilities=(), skill="careful", opened=()):
        self.name = name
        self.has = set(abilities)
        self.speed, self.spring, self.clear, self.run_up = SKILL[skill]
        rows = world.load_map(name)
        self.rows = rows
        self.grid = np.array([list(r) for r in rows])
        self.h, self.w = self.grid.shape
        solid = "#KG" + ("" if "dig" in self.has else "S") + ("" if "dash" in self.has else "C")
        self.solid = np.isin(self.grid, list(solid))
        for id, (x, y, w, h) in find_doors(name).items():
            if id not in opened:
                self.solid[y:y + h, x:x + w] = True
        self.one_way = np.isin(self.grid, list("-F"))
        self.stings = self._hazards()
        self.portals = world.find_portals(rows)
        self.ladders = self._ladders()
        self._places()
        self._fly()

    def _hazards(self):
        """The box in each cell that hurts, from the cell's corner (left, top,
        right, bottom): a hazard only stings near its base (spikes.tscn), and
        faces away from the ground it's on; water's all of it."""
        out = np.full((self.h, self.w, 4), -99.0)
        solid = np.pad(self.solid, 1)
        for r, c in np.argwhere(np.isin(self.grid, list("^!"))):
            if solid[r + 2, c + 1]:
                box = (1, 9, 15, 15)
            elif solid[r, c + 1]:
                box = (1, 1, 15, 7)
            elif solid[r + 1, c]:
                box = (1, 1, 7, 15)
            else:
                box = (9, 1, 15, 15)
            out[r, c] = box
        out[self.grid == "~"] = (0, 0, 16, 16)
        return out

    def stung(self, x, feet):
        """Whether a cat at (x, feet) touches a hazard, or comes within
        `clear` px of one. (Its body for this is 18 x 16, 1 px off the ground.)"""
        out = np.zeros(x.shape, bool)
        wide, low, high = 9.0 + self.clear, -1.0 + self.clear, -17.0 - self.clear
        for dx in (-wide, 0.0, wide):
            for dy in np.linspace(high, low, 5):
                px, py = x + dx, feet + dy
                c = np.clip((px // T).astype(int), 0, self.w - 1)
                r = np.clip((py // T).astype(int), 0, self.h - 1)
                box = self.stings[r, c]
                lx, ly = px - c * T, py - r * T
                out |= (lx > box[..., 0]) & (lx < box[..., 2]) & (ly > box[..., 1]) & (ly < box[..., 3])
        return out

    def _ladders(self):
        path = os.path.join(world.ROOMS_DIR, self.name + ".decor.txt")
        out = np.zeros((self.h, self.w), bool)
        if os.path.exists(path):
            for line in open(path):
                p = line.split("#")[0].split()
                if len(p) >= 3 and p[0] == "Ladder":
                    x, y = int(p[1]), int(p[2])
                    out[max(y - LADDER_ROWS + 1, 0):y + 1, x] = True
        return out

    def at(self, what, x, y):
        """`what` at the pixels (x, y); past the edges it's as it is at them."""
        c = np.clip((x // T).astype(int), 0, self.w - 1)
        r = np.clip((y // T).astype(int), 0, self.h - 1)
        return what[r, c]

    def hits(self, what, x, feet, inset=0.01):
        """Whether a body standing at (x, feet) overlaps `what`."""
        out = np.zeros(x.shape, bool)
        for dx in (-HALF + inset, 0.0, HALF - inset):
            for dy in (-TALL + inset, -TALL / 2.0, -inset):
                out |= self.at(what, x + dx, feet + dy)
        return out

    def _places(self):
        """Everywhere the cat can stand (a cell, its feet on the bottom of it),
        and, with Wall Jump, hang on a wall. Numbered: `place[id]`."""
        cols, rows = np.meshgrid(np.arange(self.w), np.arange(self.h))
        x, feet = cols * T + T / 2.0, (rows + 1) * T
        below = np.zeros_like(self.solid)
        below[:-1] = (self.solid | self.one_way)[1:]
        clear = ~self.hits(self.solid, x, feet) & ~self.stung(x, feet)
        # Next to a wall the body's pushed out of it: try nudged spots too.
        nudge = np.zeros_like(x)
        for dx in (-2.0, 2.0, -5.0, 5.0):
            ok = ~self.hits(self.solid, x + dx, feet) & ~self.stung(x + dx, feet)
            nudge = np.where(~clear & ok, dx, nudge)
            clear |= ok
        self.stand = np.where(below & clear & ~self.solid, 0, -1)
        ids = np.argwhere(self.stand == 0)
        self.stand[tuple(ids.T)] = np.arange(len(ids))
        self.place = [("on", int(c), int(r)) for r, c in ids]
        self.px = [float(x[r, c] + nudge[r, c]) for r, c in ids]
        self.py = [float(feet[r, c]) for r, c in ids]
        self.wall = {}
        if "wall_jump" in self.has:
            for side in (-1, 1):
                ids = np.full((self.h, self.w), -1)
                for r in range(self.h):
                    for c in range(1, self.w - 1):
                        if self.solid[r, c] or not self.solid[r, c + side]:
                            continue
                        wx = c * T + (HALF if side < 0 else T - HALF)
                        f = np.array([(r + 1) * T])
                        if self.hits(self.solid, np.array([wx]), f)[0] or self.stung(np.array([wx]), f)[0]:
                            continue
                        ids[r, c] = len(self.place)
                        self.place.append(("wall", c, r))
                        self.px.append(wx)
                        self.py.append(float(f[0]))
                self.wall[side] = ids

    def _can_run_up(self, x, feet, d):
        """Whether there's room to be running by x, heading `d`."""
        at = np.array([x - self.run_up * d])
        f = np.array([feet])
        held = any((self.at(self.solid, at + dx, f + 1.0) | self.at(self.one_way, at + dx, f + 1.0))[0]
                   for dx in (-HALF + 1.0, HALF - 1.0))
        return held and not self.hits(self.solid, at, f)[0] and not self.stung(at, f)[0]

    def _tries(self):
        """Every start and way of moving to try: columns of the source, x, feet,
        vx, vy, steer first, steer after, the frame that changes at, the frame
        jump's let go at, top speed, frames of input lock."""
        out = []
        never = 9999
        speeds = [RUN * self.speed] + ([SPRINT * self.speed] if "dash" in self.has else [])
        jump, leap = -JUMP * self.spring ** 0.5, -WALL_JUMP * self.spring ** 0.5
        for i, (kind, c, r) in enumerate(self.place):
            x, y = self.px[i], self.py[i]
            if kind == "on":
                runs = {d: self._can_run_up(x, y, d) for d in (-1, 1)}
                on_thin = r + 1 < self.h and not self.solid[r + 1, c]
                for top in speeds:
                    for d in (-1, 1):
                        for off in (0.0, 6.0 * d) if runs[d] else ():
                            for cut in (never, 14, 7):
                                out.append((i, x + off, y, top * d, jump, d, d, never, cut, top, 0))
                            for change in (5, 10, 15, 20):
                                out.append((i, x + off, y, top * d, jump, d, 0, change, never, top, 0))
                                out.append((i, x + off, y, top * d, jump, d, -d, change, never, top, 0))
                        for change in (0, 6, 12, 18, 24):  # up first, then across
                            out.append((i, x, y, 0.0, jump, 0, d, change, never, top, 0))
                        for change in (4, 12, never) if runs[d] else ():  # off the edge
                            out.append((i, x + 6.0 * d, y, top * d, 0.0, d, 0, change, never, top, 0))
                            out.append((i, x + 6.0 * d, y, top * d, 0.0, d, -d, change, never, top, 0))
                out.append((i, x, y, 0.0, jump, 0, 0, never, never, RUN, 0))
                if on_thin:
                    for d in (-1, 0, 1):
                        out.append((i, x, y + 1.0, 0.0, 0.0, d, d, never, never, RUN, 0))
            else:
                side = -1 if self.wall[-1][r, c] == i else 1
                top = RUN * self.speed
                for d1, d2, change in ((-side, -side, never), (side, side, never), (-side, 0, 20), (-side, side, 20)):
                    out.append((i, x, y, -side * WALL_PUSH * self.speed, leap, d1, d2, change, never, top, 12))
                out.append((i, x, y, 0.0, 0.0, side, side, never, never, top, 0))
                out.append((i, x, y, 0.0, 0.0, -side, -side, never, never, top, 0))
        # Coming in by a portal in the air: numbered after the places.
        self.air_from = {}
        for pid, p in self.portals.items():
            i = len(self.place) + len(self.air_from)
            self.air_from[pid] = i
            mid = (p["start"] + p["length"] / 2.0) * T
            for d in (-1, 0, 1):
                if p["side"] == "N":
                    for at in np.arange(p["start"] * T + HALF + 1, (p["start"] + p["length"]) * T - HALF, 8.0):
                        out.append((i, at, TALL, 0.0, 60.0, d, d, never, never, RUN, 0))
                elif p["side"] in "WE":
                    x = 12.0 if p["side"] == "W" else self.w * T - 12.0
                    out.append((i, x, mid + TALL, d * RUN, 0.0, d, d, never, never, RUN, 0))
        return np.array(out)

    def _fly(self):
        """Play every try to its end. `leads[i]` is the places, and portals (by
        their id), that place i leads to."""
        tries = self.tries = self._tries()
        n = len(self.place) + len(self.air_from)
        # {where it leads: the try that got there, or None for a walk or a climb}
        self.leads = [{} for _ in range(n)]
        self.fatal = np.zeros(len(tries), bool)  # the tries that end in a hazard
        num = np.arange(len(tries))
        src = tries[:, 0].astype(int)
        x, y, vx, vy = (tries[:, k].copy() for k in range(1, 5))
        first, after, change, cut, top, lock = (tries[:, k].copy() for k in range(5, 11))
        # Tries that start inside something are the nudged ones: leave them out.
        keep = ~self.hits(self.solid, x, y - 0.01)
        dt = 1.0 / FPS
        ignore_thin = np.where((vy == 0.0) & (y % T == 1.0), 12, 0)
        for frame in range(420):
            num, src, x, y, vx, vy, first, after, change, cut, top, lock, ignore_thin = (
                a[keep] for a in (num, src, x, y, vx, vy, first, after, change, cut, top, lock, ignore_thin))
            if not len(src):
                break
            keep = np.ones(len(src), bool)
            steer = np.where(frame >= change, after, first)
            steer = np.where(frame < lock, 0, steer)
            goal = steer * top
            rate = np.where(steer != 0, AIR_ACCEL, AIR_DECEL) * dt
            rate = np.where(frame < lock, 0.0, rate)
            vx = vx + np.clip(goal - vx, -rate, rate)
            vy = np.minimum(vy + GRAVITY * np.where(vy > 0, FALL, 1.0) * dt, MAX_FALL)
            vy = np.where((frame == cut) & (vy < 0), vy * CUT, vy)
            # Across, then up or down, as the cat's body does.
            nx = x + vx * dt
            hit = self.hits(self.solid, nx, y - 0.01)
            right = vx > 0
            edge = np.where(right, np.floor((nx + HALF) / T) * T - HALF, np.ceil((nx - HALF) / T) * T + HALF)
            nx = np.where(hit, np.where(np.abs(edge - x) < 8.0, edge, x), nx)
            touching = np.where(hit, np.where(right, 1, -1), 0)
            vx = np.where(hit, 0.0, vx)
            x = nx
            ny = y + vy * dt
            up = (vy < 0) & self.hits(self.solid, x, ny)
            vy = np.where(up, 0.0, vy)
            ny = np.where(up, y, ny)
            down = vy >= 0
            row = np.floor((ny - 0.01) / T)
            line = row * T
            crossing = down & (y <= line + 0.02) & (ny > line)
            lands = np.zeros(len(x), bool)
            col = np.zeros(len(x))
            for dx in (-HALF + 0.5, HALF - 0.5, 0.0):
                here = self.at(self.solid, x + dx, line + 1.0) | (self.at(self.one_way, x + dx, line + 1.0) & (frame >= ignore_thin))
                here &= crossing & (row < self.h) & (row > 0)
                col = np.where(here, (x + dx) // T, col)
                lands |= here
            y = np.where(lands, line, ny)
            dead = self.stung(x, y)
            if self.run_up > 0.0:  # it slides a little as it lands
                dead |= lands & self.stung(x + vx * SLIDE, y)
            self.fatal[num[dead]] = True
            # Out by a portal: the body's middle past the edge.
            mid = y - TALL / 2.0
            out = (x < 0) | (x > self.w * T) | (mid < 0) | (mid > self.h * T)
            for k in np.flatnonzero(out & ~dead):
                side = "W" if x[k] < 0 else "E" if x[k] > self.w * T else "N" if mid[k] < 0 else "S"
                along = (mid[k] if side in "WE" else x[k]) / T
                for pid, p in self.portals.items():
                    if p["side"] == side and p["start"] <= along <= p["start"] + p["length"]:
                        self.leads[src[k]].setdefault(pid, int(num[k]))
            done = lands & ~dead & ~out
            rows_, cols_ = (row[done] - 1).astype(int), np.clip(col[done].astype(int), 0, self.w - 1)
            to = self.stand[np.clip(rows_, 0, self.h - 1), cols_]
            self._note(src[done], to, num[done])
            for side, ids in self.wall.items():
                on = (touching == side) & ~dead & ~out & ~lands
                if on.any():
                    cc = np.clip((x[on] // T).astype(int), 0, self.w - 1)
                    rr = np.clip(((y[on] - 2.0) // T).astype(int), 0, self.h - 1)
                    self._note(src[on], ids[rr, cc], num[on])
            keep = ~(lands | dead | out)
        self._walk()

    def _note(self, here, there, tried):
        """Notes that each `tried` leads from `here` to `there`."""
        if len(here):
            _, at = np.unique(here * 1000003 + there, return_index=True)
            for k in at:
                if there[k] >= 0:
                    self.leads[here[k]].setdefault(int(there[k]), int(tried[k]))

    def _walk(self):
        """Steps along the ground, out at the sides, and up and down ladders."""
        for i, (kind, c, r) in enumerate(self.place):
            if kind != "on":
                continue
            for d in (-1, 1):
                if 0 <= c + d < self.w and self.stand[r, c + d] >= 0:
                    self.leads[i][int(self.stand[r, c + d])] = None
            for pid, p in self.portals.items():
                if p["side"] in "WE" and c == (0 if p["side"] == "W" else self.w - 1) \
                        and p["start"] <= r < p["start"] + p["length"]:
                    self.leads[i][pid] = None
            if self.ladders[r, c] or (r + 1 < self.h and self.ladders[r + 1, c]):
                for step in (-1, 1):
                    k = r
                    while 0 <= k + step < self.h and (self.ladders[k + step, c] or self.ladders[min(k + step + 1, self.h - 1), c]):
                        k += step
                        for cc in (c - 1, c, c + 1):
                            if 0 <= cc < self.w and self.stand[k, cc] >= 0:
                                self.leads[i].setdefault(int(self.stand[k, cc]), None)

    def starts(self, pid):
        """Where the cat is once it's come in by portal `pid`."""
        p = self.portals[pid]
        cells = range(p["start"], p["start"] + p["length"])
        out = [self.air_from[pid]]
        if p["side"] in "WE":
            c = 0 if p["side"] == "W" else self.w - 1
            out += [int(self.stand[r, c]) for r in cells if self.stand[r, c] >= 0]
        elif p["side"] == "S":  # it hops out onto the floor beside
            for c in (p["start"] - 2, p["start"] + p["length"] + 1):
                for r in range(self.h - 1, max(self.h - 9, 0), -1):
                    if 0 <= c < self.w and self.stand[r, c] >= 0:
                        out.append(int(self.stand[r, c]))
                        break
        return out

    def start_at(self, c, r):
        """The place at a cell, or None: for a default spawn, or a bed."""
        i = self.stand[r, c]
        return [int(i)] if i >= 0 else None

    def reach(self, starts):
        """(places, portals) that can be got to from those places."""
        seen, out, todo = set(starts), set(), list(starts)
        while todo:
            for j in self.leads[todo.pop()]:
                if isinstance(j, str):
                    out.add(j)
                elif j not in seen:
                    seen.add(j)
                    todo.append(j)
        return seen, out

    def route(self, starts, goal):
        """How to get from those places to a portal (its id) or a cell (c, r):
        the moves, each a dict, for the tests to play in the game. The way with
        the fewest jumps. None if there's no way."""
        import heapq
        if not isinstance(goal, str):
            goal = int(self.stand[goal[1], goal[0]])
        todo, came, best = [(0, k, i) for k, i in enumerate(starts)], {i: None for i in starts}, {i: 0 for i in starts}
        n = len(todo)
        while todo:
            cost, _, i = heapq.heappop(todo)
            if i == goal:
                break
            if isinstance(i, str) or cost > best[i]:
                continue
            for j, tried in self.leads[i].items():
                step = cost + (1 if tried is None else 25)
                if step < best.get(j, 1 << 30):
                    best[j], came[j] = step, (i, tried)
                    n += 1
                    heapq.heappush(todo, (step, n, j))
        else:
            return None
        moves, at = [], goal
        while came[at] is not None:
            i, tried = came[at]
            to = {"portal": at} if isinstance(at, str) else {"x": self.px[at], "y": self.py[at], "wall": self.place[at][0] == "wall"}
            if tried is None:
                move = {"do": "walk"}
            else:
                t = [float(v) for v in self.tries[tried]]
                move = {"do": "jump" if t[4] < -1.0 else "fall", "from": t[1], "feet": t[2], "run": t[3], "first": t[5],
                        "after": t[6], "change": t[7], "cut": t[8]}
            moves.append(dict(move, to=to))
            at = i
        return moves[::-1]

    def danger(self, places):
        """The share of all the jumps and drops from those places that end in a
        hazard: how much the room's hazards matter, rather than just being there."""
        tried = np.isin(self.tries[:, 0].astype(int), [i for i in places if i < len(self.place)])
        return float(self.fatal[tried].mean()) if tried.any() else 0.0

    def cells(self, places):
        return {self.place[i][1:] for i in places if i < len(self.place) and self.place[i][0] == "on"}

    def draw(self, places):
        """The map, with `.` wherever's reached and `x` where it can stand but
        doesn't get to."""
        got = self.cells(places)
        lines = []
        for r, line in enumerate(self.rows):
            lines.append("".join(
                ch if ch != " " or self.stand[r, c] < 0 else ("." if (c, r) in got else "x")
                for c, ch in enumerate(line)))
        return "\n".join(lines)


def main():
    ap = argparse.ArgumentParser(description="Where the cat can get to in a room.")
    ap.add_argument("room")
    ap.add_argument("--with", dest="has", default="", help="abilities: dash,wall_jump,dig")
    ap.add_argument("--from", dest="start", help="a portal's id (all of them, one by one, if left out)")
    ap.add_argument("--at", metavar="C,R", help="start from this cell instead (with --route)")
    ap.add_argument("--skill", choices=SKILL, default="careful")
    ap.add_argument("--map", action="store_true", help="draw what's reached")
    ap.add_argument("--route", metavar="PORTAL or C,R", help="print the way there from --from or --at, as JSON")
    args = ap.parse_args()
    has = [a for a in args.has.split(",") if a]
    for a in has:
        if a not in ABILITIES:
            ap.error("no such ability here: %s (%s)" % (a, ", ".join(ABILITIES)))
    room = Room(args.room, has, args.skill)
    if args.route:
        if not args.start and not args.at:
            ap.error("--route needs --from or --at")
        goal = tuple(int(v) for v in args.route.split(",")) if "," in args.route else args.route
        starts = room.start_at(*(int(v) for v in args.at.split(","))) if args.at else room.starts(args.start)
        print(json.dumps(room.route(starts, goal) if starts else None))
        return
    for pid in [args.start] if args.start else room.portals:
        places, out = room.reach(room.starts(pid))
        got = room.cells(places)
        total = int((room.stand >= 0).sum())
        print("%s from %s: out by %s; stands on %d of %d cells; %d%% of jumps end in a hazard" % (
            args.room, pid, ", ".join(sorted(out - {pid})) or "nothing else", len(got), total,
            round(room.danger(places) * 100.0)))
        if args.map:
            print(room.draw(places))


if __name__ == "__main__":
    main()
