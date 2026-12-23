#!/usr/bin/env python3
"""Generates the Basement zone's art: concrete ground tiles, wooden shelf
platforms, back walls (cinder block, bare brick, wood panelling), cardboard
soft blocks, broken-jar and glass hazards, props, the pulley crate and
cobwebs, and the parallax background layers.

    python3 tools/art/basement_art.py          (needs Pillow: pip install pillow)

then rebuild the tileset and re-bake rooms that use it:

    godot --headless --script res://tools/build_zone_tileset.gd -- basement
    godot --headless res://tools/bake_room.tscn -- test_basement

Like the other zones, everything is drawn at half size (8x8 tiles) and shown
at 2x. The look is set by STYLE and PALETTE: a dim, dusty, unfinished
basement in browns and greys, with warm pools of light under bare bulbs.
Drawing is seeded, so a rerun with the same settings gives the same pixels.

Output:
  assets/tilesets/basement/Tiles/       8x8 tiles, one PNG per tile (the tileset)
  assets/tilesets/basement/Props/       decorations, named for decor files
  assets/tilesets/basement/SoftBlocks/  cardboard box blocks (Dig breaks them)
  assets/tilesets/basement/Hazards/     broken jars (floors) and glass shards
                                        (walls and ceilings), drawn pointing up
  assets/tilesets/basement/Mechanics/   pulley crate, rope, pulley wheel, cobwebs
  assets/backgrounds/basement/          Back, Far and Mid parallax layers
"""

import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from pixelkit import (CLEAR, block, ellipse, glow, hline, line, mix, new, ordered_gradient,  # noqa: E402
                      paste, portal_side, px, rect, save, shade, speckle, vline)

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
ZONE = os.path.join(ROOT, "assets/tilesets/basement")
TILES = os.path.join(ZONE, "Tiles")
PROPS = os.path.join(ZONE, "Props")
SOFT = os.path.join(ZONE, "SoftBlocks")
HAZARDS = os.path.join(ZONE, "Hazards")
MECHANICS = os.path.join(ZONE, "Mechanics")
BACKGROUNDS = os.path.join(ROOT, "assets/backgrounds/basement")

STYLE = {
    "seed": 11,
    # Chance of a dust speck on top surfaces, and of a stain on a wall tile.
    "dust": 0.5,
    "stains": 0.2,
    # How bright the light under a bulb is (alpha, 0-255).
    "glow_alpha": 70,
    "pool_alpha": 60,
}

# Dim and dusty: browns and greys, with the warm yellow of bare bulbs as the
# only bright colour.
PALETTE = {
    "outline": (24, 20, 20),
    # Concrete, warm greys.
    "c1": (46, 42, 40), "c2": (60, 56, 52), "c3": (76, 71, 66), "c4": (94, 88, 81),
    "c5": (116, 109, 99), "c6": (140, 132, 119), "dust": (160, 150, 132),
    # Wood.
    "w1": (50, 35, 26), "w2": (70, 50, 35), "w3": (92, 66, 46), "w4": (116, 85, 58),
    "w5": (140, 106, 74),
    # Metal.
    "m1": (44, 46, 48), "m2": (62, 64, 66), "m3": (84, 86, 86), "m4": (110, 111, 108),
    "m5": (140, 140, 134),
    "copper1": (92, 56, 36), "copper2": (126, 80, 50), "copper3": (160, 108, 70),
    "rust": (104, 62, 40),
    # Light.
    "bulb": (255, 226, 150), "bulb_hot": (255, 248, 214), "light": (255, 206, 120),
    "fire": (226, 120, 44), "fire_hot": (255, 190, 90),
    # Cardboard.
    "card1": (92, 71, 48), "card2": (118, 92, 62), "card3": (142, 112, 78),
    "tape": (166, 148, 112), "marker": (38, 32, 30),
    # Jars and glass (greenish jar glass), and what was in them.
    "jar": (96, 112, 98), "jar_light": (150, 168, 150), "jar_dark": (62, 74, 66),
    "lid": (138, 120, 70), "jam": (112, 36, 40), "jam_light": (150, 60, 58),
    "pickle": (96, 106, 46), "peach": (176, 112, 52),
    "shard_dark": (78, 92, 84), "shard": (122, 140, 128), "shard_light": (186, 204, 190),
    # Back walls, kept darker than the play area.
    "cinder": [(66, 63, 60), (62, 59, 57), (70, 66, 62), (58, 56, 54)], "cinder_mortar": (46, 44, 43),
    "brick": [(78, 50, 42), (72, 47, 40), (84, 55, 45), (68, 45, 39)], "brick_mortar": (48, 41, 39),
    "panel": [(72, 50, 35), (66, 46, 32), (78, 55, 38)], "panel_groove": (40, 28, 21),
    # Fabric (dust sheets, rugs) and the odd muted colour.
    "sheet1": (118, 112, 100), "sheet2": (142, 136, 122), "sheet3": (164, 158, 142),
    "red": (110, 44, 40), "green": (52, 78, 52), "blue": (54, 64, 84),
    # Cobwebs: pale and partly see-through.
    "web": (206, 202, 192, 200), "web_faint": (180, 176, 166, 120),
    # Background layers, darkest (furthest) first.
    "back_top": (20, 17, 16), "back_bottom": (32, 27, 24),
    "far_wall": (28, 24, 22), "far_wall_seam": (24, 21, 19),
    "far": (40, 35, 31), "far_detail": (50, 44, 39),
    "mid": (50, 44, 40), "mid_detail": (60, 53, 48), "mid_light": (72, 63, 55),
}
P = PALETTE
OUT = P["outline"]


def bx(img, x, y, w, h, fill, light=None, dark=None):
    """Outlined box in this zone's outline colour."""
    block(img, x, y, w, h, fill, light, dark, OUT)


# --- Tiles ---------------------------------------------------------------------------

# Exposed sides of a ground tile, as bits of its 4-neighbour mask (same as the
# alley, so the room baker picks tiles the same way).
UP, RIGHT, DOWN, LEFT = 1, 2, 4, 8


def ground_tile(mask, variant):
    """Poured concrete: a board-formed seam across the middle and grit, with
    a worn, dusty top surface, dark sides and a timber sill underneath."""
    rng = random.Random(STYLE["seed"] * 1000 + mask * 10 + variant)
    img = new(8, 8)
    rect(img, 0, 0, 8, 8, P["c3"])
    hline(img, 0, 7, 3, P["c2"])  # form-board seam, lines up across tiles
    hline(img, 0, 7, 4, P["c4"])
    speckle(img, rng, 6, [P["c2"], P["c4"], P["c1"]])
    if variant == 1:
        rect(img, rng.randrange(0, 6), 5, 2, 2, P["c2"])  # chipped patch
    if variant == 2:
        px(img, rng.randrange(8), rng.randrange(8), P["rust"])  # old fixing
    if variant == 3:  # a crack running down
        x = rng.randrange(2, 6)
        for y in range(1, 8):
            px(img, x, y, P["c1"])
            x = max(0, min(7, x + rng.choice((-1, 0, 1))))
    if mask & LEFT:
        vline(img, 0, 0, 7, OUT)
        vline(img, 1, 0, 7, P["c2"])
    if mask & RIGHT:
        vline(img, 7, 0, 7, OUT)
        vline(img, 6, 0, 7, P["c2"])
    if mask & DOWN:
        hline(img, 0, 7, 7, OUT)
        hline(img, 0, 7, 6, P["w2"])
        hline(img, 0, 7, 5, P["w3"])
        if mask & LEFT:
            px(img, 0, 5, OUT)
            px(img, 0, 6, OUT)
        if mask & RIGHT:
            px(img, 7, 5, OUT)
            px(img, 7, 6, OUT)
    if mask & UP:
        hline(img, 0, 7, 0, P["c6"])
        hline(img, 0, 7, 1, P["c5"])
        hline(img, 0, 7, 2, P["c2"])
        for x in range(8):
            if rng.random() < STYLE["dust"] * 0.3:
                px(img, x, 0, P["dust"])
        if mask & LEFT:
            px(img, 0, 0, OUT)
            px(img, 0, 1, OUT)
        if mask & RIGHT:
            px(img, 7, 0, OUT)
            px(img, 7, 1, OUT)
    return img


def shelf(kind):
    """A wooden shelf board: the plank is the top three pixels (the one-way
    collision is the top two), with a steel bracket under each end."""
    img = new(8, 8)
    hline(img, 0, 7, 0, P["w5"])
    hline(img, 0, 7, 1, P["w4"])
    hline(img, 0, 7, 2, OUT)
    px(img, 2, 1, P["w3"])  # grain
    px(img, 6, 1, P["w3"])
    left = kind in ("Left", "Single")
    right = kind in ("Right", "Single")
    if left:
        vline(img, 0, 0, 2, OUT)
        vline(img, 1, 3, 7, P["m3"])
        for i in range(4):
            px(img, 2 + i // 2, 3 + i, P["m2"])
    if right:
        vline(img, 7, 0, 2, OUT)
        vline(img, 6, 3, 7, P["m3"])
        for i in range(4):
            px(img, 5 - i // 2, 3 + i, P["m2"])
    if not left and not right:
        px(img, 3, 0, P["dust"])
    return img


def running_bond(rng, w, h, colors, mortar, stains):
    """8x8 of rectangular blocks w x h (mortar included) in running bond,
    tiling seamlessly."""
    img = new(8, 8)
    rect(img, 0, 0, 8, 8, mortar)
    for row in range(8 // h):
        shift = 0 if row % 2 == 0 else w // 2
        for col in range(-1, 8 // w + 1):
            x = col * w + shift
            c = rng.choice(colors)
            if rng.random() < stains:
                c = shade(c, -10)
            rect(img, x, row * h, w - 1, h - 1, c)
            hline(img, x, x + w - 2, row * h, shade(c, 8))
    return img


def wallpaper(name, variant):
    rng = random.Random(STYLE["seed"] * 77 + sum(map(ord, name)) + variant)
    if name == "CinderBlock":
        img = running_bond(rng, 8, 4, P["cinder"], P["cinder_mortar"], STYLE["stains"])
        speckle(img, rng, 6, [P["cinder_mortar"], shade(P["cinder"][0], 6)])  # pitted face
        if variant == 2:  # damp stain bleeding down
            x = rng.randrange(1, 6)
            for y in range(rng.randrange(3, 8)):
                px(img, x, y, shade(P["cinder"][1], -12))
                px(img, x + 1, y, shade(P["cinder"][1], -8))
        return img
    if name == "Brick":
        img = running_bond(rng, 8, 4, P["brick"], P["brick_mortar"], STYLE["stains"] + 0.1)
        if variant == 1:  # efflorescence, the white bloom on old basement brick
            for _ in range(3):
                px(img, rng.randrange(8), rng.randrange(8), (96, 88, 82))
        return img
    if name == "WoodPanel":
        img = new(8, 8)
        for i in range(2):
            c = P["panel"][(variant + i) % 3]
            rect(img, i * 4, 0, 4, 8, c)
            vline(img, i * 4, 0, 7, P["panel_groove"])
            vline(img, i * 4 + 1, 0, 7, shade(c, 8))
        if variant == 1:  # a knot
            px(img, 2, rng.randrange(2, 6), P["w1"])
        speckle(img, rng, 2, [shade(P["panel"][0], -8)])
        return img
    if name == "PortalCeiling":  # a hole up through the boards: joists in the dark
        k = (0.8, 0.6, 0.38)[variant]
        dark = (14, 11, 11)
        rect(img := new(8, 8), 0, 0, 8, 8, mix(P["w1"], dark, k))
        hline(img, 0, 7, 2, mix(P["w3"], dark, k))
        hline(img, 0, 7, 3, mix(P["w2"], dark, k))
        vline(img, 5, 4, 7, mix(P["w3"], dark, k))
        px(img, 2, 6, mix(P["c4"], dark, k))
        return img
    raise ValueError(name)


def make_tiles():
    for mask in range(16):
        for v in range(4):
            save(ground_tile(mask, v), TILES, "Ground_%02d_%d" % (mask, v))
    for kind in ("Left", "Middle", "Right", "Single"):
        save(shelf(kind), TILES, "Shelf_" + kind)
    for name in ("CinderBlock", "Brick", "WoodPanel", "PortalCeiling"):
        for v in range(3):
            save(wallpaper(name, v), TILES, "%s_Tile%d" % (name, v))
    for v in range(2):  # the shadow of a way out (a portal) in either side
        save(portal_side((14, 11, 11), v), TILES, "PortalSide_Tile%d" % v)
        save(portal_side((14, 11, 11), v, right=True), TILES, "PortalSideRight_Tile%d" % v)


# --- Soft blocks -----------------------------------------------------------------------

def cardboard(img, x, y, w, h, rng, flap=False, label=False):
    bx(img, x, y, w, h, P["card2"], P["card3"], P["card1"])
    vline(img, x + w // 2, y + 1, y + min(3, h - 2), P["tape"])
    hline(img, x + 1, x + w - 2, y + 1, mix(P["card3"], P["dust"], 0.6))  # dusty top
    if flap:
        hline(img, x + 1, x + w // 2 - 1, y - 1, P["card3"])
        px(img, x, y - 1, OUT)
    if label and w >= 6 and h >= 5:  # marker scrawl ("XMAS", "MISC"...)
        lx = x + 1 + rng.randrange(max(1, w - 5))
        for i in range(rng.randrange(2, 4)):
            px(img, lx + i, y + h - 3, P["marker"])
    if rng.random() < 0.5:
        px(img, x + 1 + rng.randrange(max(1, w - 2)), y + h - 2, P["card1"])


def make_soft_blocks():
    """Soft blocks fill one 16x16 cell, so each is 8x8 here."""
    for v in range(3):
        rng = random.Random(STYLE["seed"] + 500 + v)
        img = new(8, 8)
        if v == 0:
            cardboard(img, 0, 0, 8, 8, rng, label=True)
        elif v == 1:
            cardboard(img, 0, 4, 8, 4, rng)
            cardboard(img, 0, 0, 7, 4, rng)
            rect(img, 7, 0, 1, 4, OUT)
        else:
            cardboard(img, 0, 1, 8, 7, rng, flap=True, label=True)
            px(img, 7, 1, OUT)
        save(img, SOFT, "Boxes_%d" % (v + 1))


# --- Hazards -----------------------------------------------------------------------------
#
# Drawn pointing up from the bottom edge (the side they're fixed to); the game
# turns them for walls and ceilings. Only the lower part of the cell hurts.

def shards(img, tris):
    """Glass triangles: lit on their left edge, dark on their right."""
    for (ax, ay), (bxx, by), (tx, ty) in tris:
        for y in range(ty, ay + 1):
            t = (y - ty) / max(1, ay - ty)
            left = round(tx + (ax - tx) * t)
            right = round(tx + (bxx - tx) * t)
            for x in range(min(left, right), max(left, right) + 1):
                c = P["shard"]
                if x == min(left, right):
                    c = P["shard_light"]
                elif x == max(left, right) and right != left:
                    c = P["shard_dark"]
                px(img, x, y, c)
        px(img, tx, ty, P["shard_light"])


def broken_jar(variant):
    """A smashed preserve jar: spilled jam, the jar's jagged bottom and loose
    shards."""
    img = new(8, 8)
    jam = P["jam"] if variant == 0 else P["peach"]
    hline(img, 0, 7, 7, shade(jam, -30))
    hline(img, 1, 6, 6, jam)
    px(img, 2, 6, shade(jam, 30))
    if variant == 0:
        # Jar base on the left, with jagged teeth, and a shard on the right.
        rect(img, 1, 4, 4, 3, P["jar_dark"])
        for x, top in ((1, 1), (2, 3), (3, 2), (4, 4)):
            vline(img, x, top, 4, P["jar"])
            px(img, x, top, P["shard_light"])
        rect(img, 2, 5, 2, 1, jam)
        shards(img, [((5, 7), (7, 7), (6, 3))])
    else:
        # Jar on its side, neck snapped off, lid lying beside it.
        rect(img, 0, 4, 5, 3, P["jar_dark"])
        hline(img, 0, 4, 4, P["jar"])
        px(img, 1, 5, P["jar_light"])
        for y, x in ((2, 5), (3, 4), (4, 6)):
            px(img, x, y, P["shard_light"])
            px(img, x, y + 1, P["shard"])
        shards(img, [((5, 7), (7, 7), (7, 2))])
        hline(img, 0, 2, 7, P["lid"])
    return img


def glass(variant):
    img = new(8, 8)
    hline(img, 0, 7, 7, P["c2"])
    if variant == 0:
        shards(img, [((0, 6), (2, 6), (1, 2)), ((2, 6), (5, 6), (4, 1)), ((5, 6), (7, 6), (6, 3))])
    else:
        shards(img, [((0, 6), (3, 6), (0, 2)), ((3, 6), (5, 6), (4, 3)), ((5, 6), (7, 6), (7, 1))])
    return img


def make_hazards():
    for v in range(2):
        save(broken_jar(v), HAZARDS, "Jars_%d" % (v + 1))
        save(glass(v), HAZARDS, "Glass_%d" % (v + 1))


# --- Mechanics ---------------------------------------------------------------------------

def crate(cells_w, cells_h):
    """The pulley crate: a heavy, banded crate with a lifting ring on top.
    One map cell is 8 pixels here."""
    w, h = cells_w * 8, cells_h * 8
    rng = random.Random(STYLE["seed"] + 700 + w)
    img = new(w, h)
    bx(img, 0, 0, w, h, P["w3"], P["w4"], P["w2"])
    for y in range(3, h - 2, 3):  # planks
        hline(img, 1, w - 2, y, P["w2"])
    for x in range(1, w - 1):  # diagonal brace
        y = round(1 + (h - 3) * (1 - x / (w - 1)))
        px(img, x, y, P["w4"])
        px(img, x, y + 1, P["w2"])
    for x in (0, w - 3):  # steel corner bands with rivets
        rect(img, x, 0, 3, h, P["m2"])
        vline(img, x, 0, h - 1, OUT)
        vline(img, x + 2, 0, h - 1, OUT)
        vline(img, x + 1, 0, h - 1, P["m3"])
        for y in range(2, h - 1, 4):
            px(img, x + 1, y, P["m5"])
    hline(img, 0, w - 1, 0, OUT)
    rect(img, w // 2 - 1, 0, 2, 1, P["m4"])  # lifting eye
    # Stencilled "HEAVY" mark: a few lighter strokes in the middle.
    sx = w // 2 - 3
    for i in range(6):
        if i != 3:
            px(img, sx + i, h // 2, shade(P["w4"], 10))
    speckle(img, rng, w // 3, [P["w2"], shade(P["w3"], 6)], (3, 1, w - 6, h - 2))
    return img


def rope():
    """Two pixels wide, tiles vertically: a twisted hemp rope."""
    img = new(2, 8)
    for y in range(8):
        px(img, 0, y, P["w4"] if y % 4 < 2 else P["w3"])
        px(img, 1, y, P["w3"] if y % 4 < 2 else P["w5"])
    return img


def pulley():
    """Ceiling plate, a fork and the wheel the rope runs over. 10x8, hung
    from the top edge."""
    img = new(10, 8)
    bx(img, 1, 0, 8, 2, P["m3"], P["m4"])
    vline(img, 2, 2, 4, P["m2"])
    vline(img, 7, 2, 4, P["m2"])
    ellipse(img, 2, 2, 6, 6, P["m3"], OUT)
    px(img, 4, 4, P["m5"])
    px(img, 5, 5, P["m1"])
    hline(img, 3, 6, 2, P["w4"])  # rope over the top of the wheel
    return img


def cobweb(variant):
    """8x8, see-through. Spokes from a centre plus a couple of rings."""
    rng = random.Random(STYLE["seed"] + 800 + variant)
    img = new(8, 8)
    cx, cy = [(3, 3), (4, 3), (3, 4)][variant]
    ends = [(0, 0), (7, 0), (0, 7), (7, 7), (cx, 0), (0, cy), (7, cy), (cx, 7)]
    for ex, ey in ends:
        if rng.random() < 0.85:
            line(img, cx, cy, ex, ey, P["web_faint"])
    for r in (1, 3):
        for ex, ey in ends:
            x = cx + round((ex - cx) * r / 4)
            y = cy + round((ey - cy) * r / 4)
            px(img, x, y, P["web"])
    px(img, cx, cy, P["web"])
    if variant == 2:  # a little wrapped-up fly
        px(img, 5, 5, (60, 56, 52))
    return img


def make_mechanics():
    for w in (2, 3, 4):
        save(crate(w, 2), MECHANICS, "Crate_%dx2" % w)
    save(rope(), MECHANICS, "Rope")
    save(pulley(), MECHANICS, "Pulley")
    for v in range(3):
        save(cobweb(v), MECHANICS, "Cobweb_%d" % (v + 1))


# --- Props -------------------------------------------------------------------------------

def furnace():
    img = new(22, 30)
    body, light, dark = (72, 76, 68), (88, 92, 82), (56, 60, 54)
    rect(img, 8, 0, 5, 8, P["m2"])  # flue up to the ceiling
    vline(img, 8, 0, 7, P["m3"])
    bx(img, 0, 7, 22, 23, body, light, dark)
    hline(img, 1, 20, 14, dark)  # panel seam
    for y in range(9, 13):  # louvres
        hline(img, 3, 18, y, dark if y % 2 else light)
    bx(img, 7, 18, 8, 5, P["m1"])  # burner window
    hline(img, 8, 13, 21, P["fire"])
    for x in (9, 11, 13):
        px(img, x, 20, P["fire_hot"])
    px(img, 10, 21, P["fire_hot"])
    rect(img, 17, 17, 2, 2, P["m4"])  # dial
    px(img, 18, 17, P["red"])
    hline(img, 1, 20, 28, dark)
    return img


def water_heater():
    img = new(12, 30)
    for x in (3, 8):  # pipes out of the top
        vline(img, x, 0, 4, P["copper2"])
        px(img, x, 2, P["copper3"])
    bx(img, 0, 4, 12, 26, P["m4"], P["m5"], P["m3"])
    hline(img, 1, 10, 6, P["m5"])  # rounded top
    for x in range(1, 11):
        if x % 3 == 0:
            vline(img, x, 8, 26, shade(P["m4"], -6))
    rect(img, 3, 12, 6, 4, (150, 136, 100))  # faded label
    hline(img, 4, 7, 13, P["c3"])
    rect(img, 4, 22, 4, 3, P["m2"])  # gas valve
    px(img, 5, 22, P["red"])
    speckle(img, random.Random(STYLE["seed"] + 21), 6, [P["rust"]], (1, 20, 10, 9))
    return img


def pipe(length, vertical, copper):
    c1, c2, c3 = (P["copper1"], P["copper2"], P["copper3"]) if copper else (P["m2"], P["m3"], P["m4"])
    if vertical:
        img = new(4, length)
        rect(img, 1, 0, 2, length, c2)
        vline(img, 1, 0, length - 1, c3)
        vline(img, 3, 0, length - 1, c1)
        vline(img, 0, 0, length - 1, OUT)
        for y in range(6, length, 12):  # couplings
            hline(img, 0, 3, y, c1)
            hline(img, 0, 3, y + 1, c3)
        return img
    img = new(length, 4)
    rect(img, 0, 1, length, 2, c2)
    hline(img, 0, length - 1, 1, c3)
    hline(img, 0, length - 1, 3, c1)
    hline(img, 0, length - 1, 0, OUT)
    for x in range(6, length, 12):
        vline(img, x, 0, 3, c1)
        vline(img, x + 1, 0, 3, c3)
    return img


def pipe_elbow(copper):
    c1, c2, c3 = (P["copper1"], P["copper2"], P["copper3"]) if copper else (P["m2"], P["m3"], P["m4"])
    img = new(8, 8)
    rect(img, 0, 1, 6, 3, c2)  # comes in from the left...
    hline(img, 0, 5, 1, c3)
    rect(img, 3, 1, 3, 7, c2)  # ...and turns down
    vline(img, 3, 3, 7, c3)
    vline(img, 6, 1, 7, c1)
    hline(img, 0, 6, 0, OUT)
    hline(img, 0, 2, 4, c1)
    return img


def duct():
    img = new(32, 8)
    bx(img, 0, 0, 32, 8, P["m4"], P["m5"], P["m3"])
    for x in (8, 16, 24):
        vline(img, x, 1, 6, P["m3"])
        vline(img, x + 1, 1, 6, P["m5"])
    hline(img, 1, 30, 4, shade(P["m4"], -6))
    return img


def fuse_box():
    img = new(9, 12)
    bx(img, 0, 0, 9, 11, P["m3"], P["m4"], P["m2"])
    rect(img, 2, 2, 5, 6, P["m1"])  # door ajar shows the breakers
    for y in (3, 5, 7):
        hline(img, 3, 5, y, P["m4"])
    vline(img, 4, 11, 11, P["m2"])  # conduit down
    return img


def meter():
    img = new(7, 9)
    bx(img, 0, 2, 7, 7, P["m3"], P["m4"], P["m2"])
    ellipse(img, 1, 0, 5, 5, P["c6"], OUT)
    px(img, 3, 2, P["red"])
    return img


def workbench():
    rng = random.Random(STYLE["seed"] + 31)
    img = new(30, 16)
    rect(img, 0, 3, 30, 3, P["w4"])  # top
    hline(img, 0, 29, 3, P["w5"])
    hline(img, 0, 29, 6, OUT)
    for x in (1, 26):  # legs
        rect(img, x, 7, 3, 9, P["w3"])
        vline(img, x, 7, 15, P["w4"])
    hline(img, 4, 25, 11, P["w2"])  # lower shelf
    hline(img, 4, 25, 12, OUT)
    rect(img, 22, 0, 5, 3, P["m3"])  # vise
    hline(img, 21, 27, 2, P["m2"])
    # Stuff on the bench: a can, a rag, scattered screws.
    rect(img, 4, 0, 3, 3, P["m4"])
    hline(img, 9, 13, 2, P["red"])
    for _ in range(3):
        px(img, rng.randrange(14, 20), 2, P["m5"])
    rect(img, 6, 9, 5, 2, P["card2"])  # box on the lower shelf
    return img


def pegboard():
    img = new(22, 13)
    bx(img, 0, 0, 22, 13, P["w4"], P["w5"], P["w3"])
    for y in range(2, 12, 2):
        for x in range(2, 21, 2):
            px(img, x, y, P["w2"])
    # Hammer, saw, wrench and a coil of wire.
    vline(img, 3, 3, 10, P["w2"])
    rect(img, 2, 3, 3, 2, P["m3"])
    for i in range(6):
        hline(img, 7, 8 + i, 4 + i, P["m4"])
    vline(img, 7, 3, 10, P["w2"])
    vline(img, 15, 4, 10, P["m3"])
    rect(img, 14, 3, 3, 2, P["m3"])
    ellipse(img, 17, 5, 4, 4, CLEAR, P["copper2"])
    return img


def paint_can(x0, img, h, col):
    bx(img, x0, img.height - h, 5, h, P["m4"], P["m5"], P["m3"])
    hline(img, x0 + 1, x0 + 3, img.height - h + 2, col)
    px(img, x0 + 1, img.height - h + 3, col)  # drip


def paint_cans():
    img = new(12, 8)
    paint_can(0, img, 6, P["blue"])
    paint_can(6, img, 6, (120, 120, 100))
    bx(img, 3, 0, 5, 3, P["m4"], P["m5"])  # one stacked on top
    hline(img, 4, 6, 1, P["green"])
    return img


def single_paint_can():
    img = new(5, 6)
    paint_can(0, img, 6, P["red"])
    return img


def toolbox():
    img = new(10, 8)
    bx(img, 0, 2, 10, 6, P["red"], shade(P["red"], 18), shade(P["red"], -18))
    hline(img, 1, 8, 4, shade(P["red"], -22))
    hline(img, 3, 6, 0, OUT)
    px(img, 3, 1, OUT)
    px(img, 6, 1, OUT)
    px(img, 5, 5, P["m5"])
    return img


def stepladder():
    img = new(12, 23)
    for i in range(23):  # front legs splay out
        px(img, 3 - i // 8, i, P["w4"])
        px(img, 8 + i // 8, i, P["w4"])
        px(img, 4 - i // 8, i, P["w3"])
    for y in (6, 11, 16, 21):
        hline(img, 3 - y // 8, 8 + y // 8, y, P["w5"])
    bx(img, 2, 0, 8, 2, P["w4"], P["w5"])
    return img


def sheet_shape(w, h, profile, rng):
    """A dust sheet thrown over furniture: `profile(x)` gives the height of
    the hidden shape at column x. Folds hang down from the high points."""
    img = new(w, h)
    for x in range(w):
        top = h - profile(x)
        vline(img, x, top, h - 1, P["sheet2"])
        px(img, x, top, P["sheet3"])
        if x == 0 or x == w - 1:
            vline(img, x, top, h - 1, P["sheet1"])
    for _ in range(w // 3):  # folds
        x = rng.randrange(1, w - 1)
        top = h - profile(x) + 2
        vline(img, x, top, h - 2, P["sheet1"])
    hline(img, 0, w - 1, h - 1, P["sheet1"])  # hem
    for x in range(0, w, 3):
        px(img, x, h - 1, OUT)
    speckle(img, rng, w // 2, [P["dust"]], (0, 0, w, h // 2))
    return img


def sheet_chair():
    def armchair(x):
        if x < 3 or x > 12:
            return 9  # arms
        return 14 if x < 5 else 7  # back, then seat
    return sheet_shape(16, 14, armchair, random.Random(STYLE["seed"] + 41))


def sheet_wardrobe():
    return sheet_shape(14, 28, lambda x: 28 if 1 <= x <= 12 else 24, random.Random(STYLE["seed"] + 42))


def jar(img, x, y, contents):
    bx(img, x, y + 1, 3, 4, P["jar_dark"])
    rect(img, x + 1, y + 2, 1, 2, contents)
    hline(img, x, x + 2, y, P["lid"])


def jar_shelf():
    rng = random.Random(STYLE["seed"] + 43)
    img = new(16, 22)
    for x in (0, 15):
        vline(img, x, 0, 21, P["w2"])
    for y in (0, 7, 14, 21):
        hline(img, 0, 15, y, P["w4"])
    for row, y in enumerate((2, 9, 16)):
        x = 1
        while x < 13:
            if rng.random() < 0.8:
                jar(img, x, y, rng.choice((P["jam"], P["pickle"], P["peach"])))
            x += 4
    return img


def jars():
    img = new(10, 6)
    jar(img, 0, 1, P["jam"])
    jar(img, 4, 0, P["pickle"])
    jar(img, 7, 1, P["peach"])
    return img


def xmas_box():
    rng = random.Random(STYLE["seed"] + 44)
    img = new(12, 11)
    cardboard(img, 0, 3, 12, 8, rng, flap=True, label=True)
    for x in range(1, 11):  # tinsel spilling over the edge
        px(img, x, 2 + (x % 2), P["green"] if x % 3 else (150, 140, 90))
    ellipse(img, 7, 0, 3, 3, P["red"])
    px(img, 8, 0, P["c6"])
    return img


def bike():
    img = new(22, 14)
    for cx in (5, 17):  # wheels
        ellipse(img, cx - 5, 3, 11, 11, CLEAR, P["m1"])
        ellipse(img, cx - 4, 4, 9, 9, CLEAR, P["m3"])
        px(img, cx, 8, P["m5"])
    frame = (78, 100, 118)  # faded blue paint
    line(img, 5, 8, 10, 8, frame)
    line(img, 10, 8, 8, 3, frame)
    line(img, 8, 3, 15, 3, frame)
    line(img, 15, 3, 10, 8, frame)
    line(img, 15, 3, 17, 8, frame)
    line(img, 8, 3, 5, 8, frame)
    hline(img, 6, 9, 1, P["m1"])  # saddle
    vline(img, 8, 2, 3, P["m3"])
    line(img, 15, 3, 16, 0, P["m3"])  # handlebars
    hline(img, 15, 18, 0, P["m3"])
    return img


def trunk():
    img = new(15, 10)
    bx(img, 0, 1, 15, 9, P["w2"], P["w3"], P["w1"])
    hline(img, 1, 13, 4, OUT)
    for x in (3, 11):  # straps
        vline(img, x, 1, 9, P["m2"])
    rect(img, 6, 4, 3, 2, P["lid"])  # latch
    speckle(img, random.Random(STYLE["seed"] + 45), 5, [P["dust"]], (1, 1, 13, 2))
    return img


def rolled_rug():
    img = new(20, 5)
    bx(img, 0, 0, 20, 5, P["red"], shade(P["red"], 16), shade(P["red"], -16))
    for x in range(3, 18, 4):
        vline(img, x, 1, 3, (130, 108, 70))
    ellipse(img, 16, 0, 4, 5, shade(P["red"], -10), OUT)
    return img


def box_stack():
    rng = random.Random(STYLE["seed"] + 5)
    img = new(16, 19)
    cardboard(img, 0, 11, 16, 8, rng, label=True)
    cardboard(img, 1, 5, 11, 7, rng, flap=True)
    cardboard(img, 9, 1, 6, 5, rng)
    return img


def single_box():
    img = new(8, 7)
    cardboard(img, 0, 1, 8, 6, random.Random(STYLE["seed"] + 6), flap=True, label=True)
    return img


def bulb():
    """A bare bulb on its cord. Its anchor (bottom) is the bulb, so put it in
    the cell under the ceiling and nudge it up; the cord runs off the top."""
    img = new(3, 12)
    vline(img, 1, 0, 7, P["m1"])
    rect(img, 0, 7, 3, 1, P["m3"])  # socket
    rect(img, 0, 8, 3, 3, P["bulb"])
    px(img, 1, 9, P["bulb_hot"])
    px(img, 1, 11, P["bulb"])
    return img


def stairs():
    """Wooden stairs climbing to the right (up to the house), with a rail."""
    img = new(40, 42)
    steps = 7
    for i in range(steps):
        x, y = 4 + i * 5, 36 - i * 6
        rect(img, x, y, 6, 2, P["w4"])  # tread
        hline(img, x, x + 5, y, P["w5"])
        rect(img, x, y + 2, 1, 4, P["w2"])  # riser
    line(img, 3, 41, 39, 0, P["w3"])  # stringer
    line(img, 4, 41, 39, 1, P["w2"])
    line(img, 2, 26, 36, -8, P["w3"])  # handrail
    for i in range(0, steps, 2):
        x = 5 + i * 5
        vline(img, x, 28 - x, 36 - i * 6, P["w2"])  # baluster up to the rail
    return img


def basement_window():
    img = new(14, 9)
    bx(img, 0, 0, 14, 8, P["w2"], P["w3"], P["w1"])
    rect(img, 2, 2, 10, 4, (96, 100, 96))  # dirty daylight
    for i in range(4):
        px(img, 3 + i, 5 - i, (130, 134, 126))
    hline(img, 2, 11, 5, (70, 72, 66))  # grime along the bottom
    vline(img, 7, 1, 6, P["w2"])
    hline(img, 0, 13, 8, P["c5"])  # sill
    return img


def web_corner(flip):
    """A decorative cobweb strung across an upper corner (no effect in game)."""
    img = new(10, 10)
    for i in range(10):
        px(img, i, 0, P["web_faint"])
        px(img, 0, i, P["web_faint"])
    for k in (3, 6, 9):
        line(img, k, 0, 0, k, P["web"])
    line(img, 0, 0, 7, 7, P["web_faint"])
    if flip:
        img = img.transpose(0)  # Image.FLIP_LEFT_RIGHT
    return img


def make_props():
    props = {
        "Furnace": furnace(),
        "WaterHeater": water_heater(),
        "PipeV": pipe(32, True, False),
        "PipeH": pipe(32, False, False),
        "CopperPipeV": pipe(32, True, True),
        "CopperPipeH": pipe(32, False, True),
        "PipeElbow": pipe_elbow(False),
        "CopperPipeElbow": pipe_elbow(True),
        "Duct": duct(),
        "FuseBox": fuse_box(),
        "Meter": meter(),
        "Workbench": workbench(),
        "Pegboard": pegboard(),
        "PaintCans": paint_cans(),
        "PaintCan": single_paint_can(),
        "Toolbox": toolbox(),
        "Stepladder": stepladder(),
        "SheetChair": sheet_chair(),
        "SheetWardrobe": sheet_wardrobe(),
        "JarShelf": jar_shelf(),
        "Jars": jars(),
        "XmasBox": xmas_box(),
        "Bike": bike(),
        "Trunk": trunk(),
        "RolledRug": rolled_rug(),
        "BoxStack": box_stack(),
        "Box": single_box(),
        "Bulb": bulb(),
        # Warm light: a haze around a bulb and a pool on the floor under it.
        # Put BulbGlow on the same cell as its Bulb, LightPool on the floor.
        "BulbGlow": glow(48, 40, P["light"], STYLE["glow_alpha"]),
        "LightPool": glow(36, 6, P["light"], STYLE["pool_alpha"], falloff=1.0),
        "Stairs": stairs(),
        "BasementWindow": basement_window(),
        "WebCornerL": web_corner(False),
        "WebCornerR": web_corner(True),
    }
    for name, img in props.items():
        save(img, PROPS, name)


# --- Background layers ---------------------------------------------------------------

def make_back():
    """Fixed, furthest layer: the dark of the basement's far reaches."""
    img = new(320, 180)
    ordered_gradient(img, P["back_top"], P["back_bottom"])
    save(img, BACKGROUNDS, "Back")


def storage_row(img, rng, ground, fill, detail, light, tall):
    """Silhouettes of the basement's depths, left to right, tiling at the
    layer's width: shelving units, box piles, support posts."""
    w = img.width
    x = 0
    while x < w:
        kind = rng.random()
        uw = rng.randrange(16, 30)
        if w - (x + uw) < 18:
            uw = w - x
        if kind < 0.45:  # shelving unit with boxes on it
            top = ground - rng.randrange(tall // 2, tall)
            for sx in (x + 1, x + uw - 2):
                vline(img, sx, top, ground - 1, detail)
            for sy in range(top, ground, 10):
                hline(img, x + 1, x + uw - 2, sy, detail)
                cx = x + 2
                while cx < x + uw - 5:  # boxes and tins along each shelf
                    bw = rng.randrange(3, 8)
                    bh = rng.randrange(3, 8)
                    if rng.random() < 0.8:
                        rect(img, cx, sy - bh, bw, bh, fill)
                        hline(img, cx, cx + bw - 1, sy - bh, detail)
                    cx += bw + 1
        elif kind < 0.9:  # a heap of boxes and junk
            cx = x + 2
            while cx < x + uw - 4:
                bw = rng.randrange(5, 11)
                bh = rng.randrange(4, 12)
                rect(img, cx, ground - bh, bw, bh, fill)
                hline(img, cx, cx + bw - 1, ground - bh, detail)
                if rng.random() < 0.5:
                    bw2 = max(3, bw - 3)
                    rect(img, cx + 1, ground - bh - 5, bw2, 5, fill)
                cx += bw + rng.randrange(0, 3)
        # Every unit gets a support post on its left edge, up to the joists.
        if rng.random() < 0.5:
            vline(img, x, 0, ground - 1, detail)
            vline(img, x + 1, 0, ground - 1, fill)
            if light:
                vline(img, x + 2, 0, ground - 1, light)
        x += uw
    rect(img, 0, ground, w, img.height - ground, fill)  # the floor running back


def joists(img, y, fill, detail):
    """Floor joists of the house above, seen end-on, along the top of a layer."""
    rect(img, 0, 0, img.width, y, fill)
    for x in range(0, img.width, 10):
        rect(img, x, y, 4, 5, fill)
        hline(img, x, x + 3, y + 5, detail)


def far_wall(img, ground, fill, seam):
    """The far wall: big dim blocks behind everything in the Far layer."""
    rect(img, 0, 0, img.width, ground, fill)
    for row, y in enumerate(range(ground - 1, 0, -8)):
        hline(img, 0, img.width - 1, y, seam)
        for x in range((row % 2) * 8, img.width, 16):
            vline(img, x, max(0, y - 7), y, seam)


def make_backgrounds():
    rng = random.Random(STYLE["seed"] + 30)
    make_back()
    far = new(320, 240)
    far_wall(far, 228, P["far_wall"], P["far_wall_seam"])
    storage_row(far, rng, 228, P["far"], P["far_detail"], None, 70)
    joists(far, 6, P["far"], P["far_detail"])
    paste(far, glow(60, 44, P["light"], 26), 140, 150)  # a far-off bulb
    save(far, BACKGROUNDS, "Far")
    mid = new(320, 300)
    storage_row(mid, rng, 288, P["mid"], P["mid_detail"], P["mid_light"], 110)
    joists(mid, 10, P["mid"], P["mid_detail"])
    for x in range(0, 320, 64):  # pipes hanging under the joists
        hline(mid, x, x + 40, 18, P["mid_light"])
        hline(mid, x, x + 40, 19, P["mid_detail"])
    save(mid, BACKGROUNDS, "Mid")


if __name__ == "__main__":
    make_tiles()
    make_soft_blocks()
    make_hazards()
    make_mechanics()
    make_props()
    make_backgrounds()
    print("Basement art written to assets/tilesets/basement and assets/backgrounds/basement")
