#!/usr/bin/env python3
"""Draws a rough picture of a room from its text map and decor file, the way
tools/bake_room.gd paints generated zones, so a room's art can be checked
without Godot. Only the basement's crates and cobwebs are drawn of the zone
mechanics; for the real thing use tools/room_snapshot.tscn. Parallax layers are drawn as they'd look with the camera at the
bottom-left of the room; enemies and the spawn point are marked with boxes.

    python3 tools/art/preview_room.py test_basement out.png
"""

import math
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
TILE = 16
SCALE = 2
VIEW_H = 360

# Mirrors ZONE_ART and BACKGROUNDS in tools/bake_room.gd.
ZONES = {
    "house": {
        "platform": "Bookshelf", "rail": "",
        "soft": ("SoftBlocks/Boxes_%d", 3), "pit": ("Hazards/Bricks_%d", 2),
        "floor": ("Hazards/Bricks_%d", 2), "wall": ("Hazards/Cactus_%d", 2),
        "backgrounds": [("Sky", 0.0), ("Far", 0.15), ("Mid", 0.35)],
    },
    "alley": {
        "platform": "Grate", "rail": "Rail",
        "soft": ("SoftBlocks/Boxes_%d", 3), "pit": ("Hazards/Nails_%d", 2),
        "floor": ("Hazards/Glass_%d", 2), "wall": ("Hazards/Glass_%d", 2),
        "backgrounds": [("Sky", 0.0), ("Far", 0.15), ("Mid", 0.35)],
    },
    "basement": {
        "platform": "Shelf", "rail": "",
        "soft": ("SoftBlocks/Boxes_%d", 3), "pit": ("Hazards/Jars_%d", 2),
        "floor": ("Hazards/Jars_%d", 2), "wall": ("Hazards/Glass_%d", 2),
        "backgrounds": [("Back", 0.0), ("Far", 0.15), ("Mid", 0.35)],
    },
    "sewer": {
        "platform": "Pipe", "rail": "",
        "soft": ("SoftBlocks/Boxes_%d", 3), "pit": ("Hazards/Slime_%d", 2),
        "floor": ("Hazards/Slime_%d", 2), "wall": ("Hazards/SlimeDrip_%d", 2),
        "backgrounds": [("Back", 0.0), ("Far", 0.15), ("Mid", 0.35)],
    },
}


def cell_hash(x, y):
    n = (x * 73856093) ^ (y * 19349663)
    return abs(n) % 9973


class Map:
    def __init__(self, lines):
        self.lines = lines
        self.w = max(len(l) for l in lines)
        self.h = len(lines)

    def ch(self, x, y):
        if 0 <= y < self.h and 0 <= x < len(self.lines[y]):
            return self.lines[y][x]
        return None

    def solid(self, x, y):
        if x < 0 or y < 0 or x >= self.w or y >= self.h:
            return True
        return self.ch(x, y) == "#"


def load(path, cache={}):
    if path not in cache:
        img = Image.open(path).convert("RGBA")
        cache[path] = img.resize((img.width * SCALE, img.height * SCALE), Image.NEAREST)
    return cache[path]


def piece(left, right):
    if not left and not right:
        return "Single"
    if not left:
        return "Left"
    if not right:
        return "Right"
    return "Middle"


def hazard_angle(m, x, y):
    if m.ch(x, y + 1) == "#":
        return 0
    if m.ch(x, y - 1) == "#":
        return 180
    if m.ch(x - 1, y) == "#":
        return 90  # points right
    if m.ch(x + 1, y) == "#":
        return -90
    return 0


def in_pit(m, x, y):
    ends = []
    for d in (-1, 1):
        cx = x
        while m.ch(cx + d, y) in ("^", "!") and m.solid(cx + d, y + 1):
            cx += d
        ends.append(m.solid(cx + d, y))
    return ends[0] and ends[1]


def main():
    name, out = sys.argv[1], sys.argv[2]
    lines = open(os.path.join(ROOT, "tools/rooms", name + ".txt")).read().split("\n")
    lines = [l for l in lines if l]
    m = Map(lines)
    style, background, papers, decor = None, None, [], []
    grounds, platforms = [], []  # (name, x0, y0, x1, y1), later lines win
    for raw in open(os.path.join(ROOT, "tools/rooms", name + ".decor.txt")):
        line = raw.split("#")[0].strip()
        if not line:
            continue
        p = line.split()
        if p[0] == "tileset":
            style = p[1]
        elif p[0] == "background":
            background = p[1]
        elif p[0] in ("wallpaper", "ground", "platform"):
            area = (p[1], int(p[2]), int(p[3]), int(p[4]), int(p[5]))
            {"wallpaper": papers, "ground": grounds, "platform": platforms}[p[0]].append(area)
        else:
            off = (float(p[3]), float(p[4])) if len(p) >= 5 else (0.0, 0.0)
            decor.append((p[0], int(p[1]), int(p[2]), off))
    z = ZONES[style]
    zone_dir = os.path.join(ROOT, "assets/tilesets", style)
    tiles = os.path.join(zone_dir, "Tiles")
    W, H = m.w * TILE, m.h * TILE
    img = Image.new("RGBA", (W, H), (0, 0, 0, 255))

    # Parallax, with the camera at the bottom of the room.
    if background:
        cam_y = max(0, H - VIEW_H)
        for layer, scroll in z["backgrounds"]:
            tex = load(os.path.join(ROOT, "assets/backgrounds", background, layer + ".png"))
            if scroll == 0:
                for ty in range(0, H, tex.height):  # fixed to the screen: fill
                    for tx in range(0, W, tex.width):
                        img.alpha_composite(tex, (tx, ty))
                continue
            # The baker keeps the layer's bottom at the screen's bottom when
            # the camera is lowest, which is where this picture is taken.
            top = cam_y + VIEW_H - tex.height
            for tx in range(0, W, tex.width):
                img.alpha_composite(tex, (tx, top))

    def material(areas, x, y, fallback):
        for a in reversed(areas):
            if a[1] <= x <= a[3] and a[2] <= y <= a[4]:
                return a[0]
        return fallback

    def tile(name, cx, cy):
        img.alpha_composite(load(os.path.join(tiles, name + ".png")), (cx * TILE, cy * TILE))

    for y in range(m.h):
        for x in range(m.w):
            v = cell_hash(x, y)
            paper = material(papers, x, y, "none")
            if paper != "none":  # "none" is a hole, e.g. for a window
                tile("%s_Tile%d" % (paper, v % 3), x, y)
    for y in range(m.h):
        for x in range(m.w):
            v = cell_hash(x, y)
            if m.solid(x, y) and m.ch(x, y) == "#":
                mask = 0
                mask |= 1 if not m.solid(x, y - 1) else 0
                mask |= 2 if not m.solid(x + 1, y) else 0
                mask |= 4 if not m.solid(x, y + 1) else 0
                mask |= 8 if not m.solid(x - 1, y) else 0
                ground = material(grounds, x, y, "Ground")
                tile("%s_%02d_%d" % (ground, mask, v % 3 if v % 13 else 3), x, y)
            elif m.ch(x, y) == "-":
                pc = piece(m.ch(x - 1, y) == "-", m.ch(x + 1, y) == "-")
                tile(material(platforms, x, y, z["platform"]) + "_" + pc, x, y)
                if z["rail"] and not m.solid(x, y - 1) and m.ch(x, y - 1) != "-":
                    tile(z["rail"] + "_" + pc, x, y - 1)

    # Decorations: bottom-centre on the bottom of their cell.
    for asset, cx, cy, (dx, dy) in decor:
        path = os.path.join(zone_dir, "Props", asset + ".png")
        if not os.path.exists(path):
            print("No decoration called", asset)
            continue
        tex = load(path)
        px = int(cx * TILE + TILE / 2 - tex.width / 2 + dx)
        py = int((cy + 1) * TILE - tex.height + dy)
        img.alpha_composite(tex, (px, py))

    # Entities.
    d = ImageDraw.Draw(img)
    mech = os.path.join(zone_dir, "Mechanics")
    seen = set()
    for y in range(m.h):
        for x in range(m.w):
            c = m.ch(x, y)
            v = cell_hash(x, y)
            if c == "S":
                tex = load(os.path.join(zone_dir, (z["soft"][0] % (v % z["soft"][1] + 1)) + ".png"))
                img.alpha_composite(tex, (x * TILE, y * TILE))
            elif c in ("^", "!"):
                ang = hazard_angle(m, x, y)
                key = "wall" if ang else ("pit" if in_pit(m, x, y) else "floor")
                tex = load(os.path.join(zone_dir, (z[key][0] % (v % z[key][1] + 1)) + ".png"))
                img.alpha_composite(tex.rotate(-ang), (x * TILE, y * TILE))
            elif c == "W" and os.path.isdir(mech):
                tex = load(os.path.join(mech, "Cobweb_%d.png" % (v % 3 + 1)))
                img.alpha_composite(tex, (x * TILE, y * TILE))
            elif c == "C" and (x, y) not in seen:
                x1, y1 = x, y
                while m.ch(x1 + 1, y) == "C":
                    x1 += 1
                while m.ch(x, y1 + 1) == "C":
                    y1 += 1
                for yy in range(y, y1 + 1):
                    for xx in range(x, x1 + 1):
                        seen.add((xx, yy))
                cw, chh = x1 - x + 1, y1 - y + 1
                shaft = 0
                yy = y - 1
                while yy >= 0 and not m.solid(x, yy) and m.ch(x, yy) != "-":
                    shaft += 1
                    yy -= 1
                if os.path.isdir(mech):
                    pul = load(os.path.join(mech, "Pulley.png"))
                    rope = load(os.path.join(mech, "Rope.png"))
                    mid = x * TILE + cw * TILE // 2
                    ptop = (y - shaft) * TILE
                    img.alpha_composite(pul, (mid - pul.width // 2, ptop))
                    for ry in range(ptop + 10, y * TILE, rope.height):
                        img.alpha_composite(rope.crop((0, 0, rope.width, min(rope.height, y * TILE - ry))), (mid - 2, ry))
                    crate = os.path.join(mech, "Crate_%dx%d.png" % (cw, chh))
                    if os.path.exists(crate):
                        img.alpha_composite(load(crate), (x * TILE, y * TILE))
            elif c in "PR123456E":
                col = {"P": (80, 220, 120), "R": (220, 80, 80)}.get(c, (220, 200, 80))
                d.rectangle([x * TILE - 2, y * TILE, x * TILE + 18, y * TILE + 15], outline=col)
                d.text((x * TILE + 4, y * TILE + 2), c, fill=col)
    img.save(out)
    print("Wrote", out, img.size)


if __name__ == "__main__":
    main()
