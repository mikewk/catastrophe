#!/usr/bin/env python3
"""Generates the Dark Forest zone's art: mossy forest-floor tiles, crumbling
ruin ledges, tree-trunk, root and ruin back walls, rotten-log soft blocks,
sticky sap and bramble hazards, the thorn wall, pressure root, hive and bee
art, props and the parallax background layers.

    python3 tools/art/dark_forest_art.py     (needs Pillow: pip install pillow)

then rebuild the tileset and re-bake rooms that use it:

    godot --headless --import
    godot --headless --script res://tools/build_zone_tileset.gd -- dark_forest
    godot --headless res://tools/bake_room.tscn -- test_dark_forest

Like the other zones, everything is drawn at half size (8x8 tiles) and shown
at 2x. The look is set by STYLE and PALETTE: an ancient, overgrown forest at
night, fairy-tale spooky, deep moonlit blues and mist, with the odd glow of
eyes and will-o'-wisps. Drawing is seeded, so a rerun with the same settings
gives the same pixels.

Output:
  assets/tilesets/dark_forest/Tiles/       8x8 tiles, one PNG per tile
  assets/tilesets/dark_forest/Props/       decorations, named for decor files
  assets/tilesets/dark_forest/SoftBlocks/  rotten logs (Dig breaks them)
  assets/tilesets/dark_forest/Hazards/     sticky sap (floors) and brambles
                                           (walls, ceilings), pointing up
  assets/tilesets/dark_forest/Mechanics/   thorn wall, pressure root, hive, bee
  assets/backgrounds/dark_forest/          Sky, Far and Mid parallax layers
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from pixelkit import (CLEAR, block, ellipse, glow, hline, line, mix, new, ordered_gradient,  # noqa: E402
                      paste, px, rect, save, shade, speckle, vline)

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
ZONE = os.path.join(ROOT, "assets/tilesets/dark_forest")
TILES = os.path.join(ZONE, "Tiles")
PROPS = os.path.join(ZONE, "Props")
SOFT = os.path.join(ZONE, "SoftBlocks")
HAZARDS = os.path.join(ZONE, "Hazards")
MECHANICS = os.path.join(ZONE, "Mechanics")
BACKGROUNDS = os.path.join(ROOT, "assets/backgrounds/dark_forest")

STYLE = {
    "seed": 67,
    # Chance of a moonlit moss highlight on a top surface pixel.
    "moss": 0.45,
    # How strong the mist bands are (alpha, 0-255).
    "mist_alpha": 60,
}

PALETTE = {
    "outline": (10, 12, 20),
    # Forest floor: dark earth, moss lit by the moon.
    "e1": (22, 24, 32), "e2": (34, 34, 44), "e3": (48, 46, 56),
    "moss1": (34, 62, 58), "moss2": (52, 92, 82), "moss3": (96, 140, 130),
    # Bark and wood.
    "bark1": (28, 26, 34), "bark2": (44, 40, 50), "bark3": (64, 58, 70), "bark4": (88, 80, 92),
    "rot1": (52, 40, 40), "rot2": (74, 56, 52), "rot3": (98, 76, 66), "fungus": (170, 150, 120),
    # Old stone.
    "st1": (44, 50, 64), "st2": (62, 70, 86), "st3": (86, 96, 112), "st4": (120, 130, 146),
    # Hazards.
    "sap1": (120, 74, 24), "sap2": (170, 112, 34), "sap3": (220, 160, 60),
    "bramble1": (40, 28, 44), "bramble2": (66, 44, 70), "thorn": (150, 140, 160),
    # Thorn wall.
    "vine1": (26, 40, 36), "vine2": (40, 62, 52), "vine3": (60, 88, 72), "spike": (170, 170, 186),
    # Lights in the dark.
    "moon": (226, 234, 246), "eye": (240, 214, 90), "eye2": (180, 240, 120),
    "wisp": (150, 220, 255), "root_glow": (120, 220, 170),
    # Pressure root: light brown so it stands out against the dark floor.
    "lroot1": (96, 66, 42), "lroot2": (150, 108, 68), "lroot3": (190, 146, 96), "lroot4": (226, 190, 140),
    # Bees and hives.
    "hive1": (120, 92, 46), "hive2": (162, 126, 62), "hive3": (196, 160, 84),
    "bee": (236, 190, 40), "bee_dark": (30, 26, 20), "wing": (220, 230, 240),
    # Animals.
    "owl1": (70, 60, 56), "owl2": (104, 90, 80), "raven": (20, 20, 30), "raven2": (50, 52, 70),
    "cap": (150, 44, 60), "cap2": (190, 70, 84), "stalk": (196, 186, 170),
    # Night sky and forest, furthest first.
    "sky_top": (8, 12, 30), "sky_bottom": (30, 44, 74), "star": (200, 210, 240),
    "far": (24, 34, 56), "far2": (30, 42, 66), "mist": (120, 140, 170),
    "mid": (16, 22, 36), "mid2": (22, 30, 46),
}
P = PALETTE
OUT = P["outline"]


def bx(img, x, y, w, h, fill, light=None, dark=None):
    block(img, x, y, w, h, fill, light, dark, OUT)


# --- Tiles ---------------------------------------------------------------------------

UP, RIGHT, DOWN, LEFT = 1, 2, 4, 8


def ground_tile(mask, variant):
    """Dark forest earth threaded with roots, moss on top catching the
    moonlight, roots hanging out underneath."""
    rng = random.Random(STYLE["seed"] * 1000 + mask * 10 + variant)
    img = new(8, 8)
    rect(img, 0, 0, 8, 8, P["e2"])
    speckle(img, rng, 6, [P["e1"], P["e3"]])
    x = rng.randrange(8)
    for y in range(8):  # a root running through
        if variant in (1, 3):
            px(img, x, y, P["bark2"])
            x = max(0, min(7, x + rng.choice((-1, 0, 1))))
    if variant == 2:
        rect(img, rng.randrange(1, 6), rng.randrange(2, 6), 2, 2, P["st1"])  # buried stone
    if mask & LEFT:
        vline(img, 0, 0, 7, OUT)
    if mask & RIGHT:
        vline(img, 7, 0, 7, OUT)
    if mask & DOWN:
        hline(img, 0, 7, 7, OUT)
        for xx in range(1, 7):
            if rng.random() < 0.35:
                px(img, xx, 7, P["bark2"])  # root ends dangling
    if mask & UP:
        hline(img, 0, 7, 0, P["moss2"])
        hline(img, 0, 7, 1, P["moss1"])
        for xx in range(8):
            if rng.random() < STYLE["moss"]:
                px(img, xx, 0, P["moss3"])
            if rng.random() < 0.3:
                px(img, xx, 2, P["moss1"])
        if mask & LEFT:
            px(img, 0, 0, OUT)
        if mask & RIGHT:
            px(img, 7, 0, OUT)
    return img


def ruin_ledge(kind):
    """A crumbling stone ledge from some old ruin: the top two pixels are
    the one-way collision (it's stable, it only looks old)."""
    rng = random.Random(STYLE["seed"] + sum(map(ord, kind)))
    img = new(8, 8)
    hline(img, 0, 7, 0, P["st4"])  # moonlit edge
    hline(img, 0, 7, 1, P["st3"])
    hline(img, 0, 7, 2, P["st2"])
    hline(img, 0, 7, 3, P["st1"])
    hline(img, 0, 7, 4, OUT)
    px(img, rng.randrange(1, 7), 1, P["moss2"])
    left = kind in ("Left", "Single")
    right = kind in ("Right", "Single")
    if left:  # broken-off end
        vline(img, 0, 0, 4, OUT)
        px(img, 1, 4, P["st1"])
        px(img, 1, 5, P["st1"])
    if right:
        vline(img, 7, 0, 4, OUT)
        px(img, 6, 4, P["st1"])
        px(img, 5, 5, P["st1"])
    if not left and not right:
        vline(img, 4, 1, 3, OUT)  # a crack between blocks
        px(img, 2, 5, P["moss1"])  # moss dripping off
    return img


def wallpaper(name, variant):
    rng = random.Random(STYLE["seed"] * 77 + sum(map(ord, name)) + variant)
    img = new(8, 8)
    if name == "Trunks":  # crowded tree trunks, bark furrows running down
        for x in range(8):
            c = (P["bark1"], P["bark2"], P["bark2"], P["bark1"])[(x + variant) % 4]
            vline(img, x, 0, 7, c)
        for _ in range(3):
            px(img, rng.randrange(8), rng.randrange(8), P["bark3"])
        if variant == 2:
            px(img, 3, 4, P["moss1"])
        return img
    if name == "Roots":  # a tangle of roots
        rect(img, 0, 0, 8, 8, P["e1"])
        for _ in range(3):
            x0, y0 = rng.randrange(8), 0
            x1, y1 = rng.randrange(8), 7
            line(img, x0, y0, x1, y1, P["bark2"])
        px(img, rng.randrange(8), rng.randrange(8), P["bark3"])
        return img
    if name == "Ruins":  # old stone wall, moss creeping over it
        rect(img, 0, 0, 8, 8, P["e1"])
        for row in range(2):
            shift = 0 if row == 0 else 4
            for col in range(-1, 2):
                x = col * 8 + shift
                c = rng.choice((P["st1"], P["st2"], P["st1"]))
                rect(img, x, row * 4, 7, 3, c)
        for _ in range(3 + variant):
            px(img, rng.randrange(8), rng.randrange(8), P["moss1"])
        return img
    raise ValueError(name)


def make_tiles():
    for mask in range(16):
        for v in range(4):
            save(ground_tile(mask, v), TILES, "Ground_%02d_%d" % (mask, v))
    for kind in ("Left", "Middle", "Right", "Single"):
        save(ruin_ledge(kind), TILES, "Ledge_" + kind)
    for name in ("Trunks", "Roots", "Ruins"):
        for v in range(3):
            save(wallpaper(name, v), TILES, "%s_Tile%d" % (name, v))


# --- Soft blocks -----------------------------------------------------------------------

def rotten_log(variant):
    """A section of rotten log, end-on or side-on, soft enough to dig through."""
    rng = random.Random(STYLE["seed"] + 500 + variant)
    img = new(8, 8)
    if variant == 0:  # end-on: rings and a soft, punky middle
        ellipse(img, 0, 0, 8, 8, P["rot2"], OUT)
        ellipse(img, 2, 2, 4, 4, P["rot3"])
        px(img, 3, 3, P["rot1"])
        px(img, 4, 4, P["rot1"])
    else:  # side-on, bark peeling off
        bx(img, 0, 1, 8, 6, P["rot2"], P["rot3"], P["rot1"])
        for x in range(1, 7, 2):
            px(img, x, 3 + (x // 2) % 2, P["rot1"])
        if variant == 2:
            px(img, 2, 0, P["fungus"])  # bracket fungus
            px(img, 3, 0, P["fungus"])
    for _ in range(2):
        px(img, rng.randrange(1, 7), rng.randrange(1, 7), P["moss1"])
    return img


def make_soft_blocks():
    for v in range(3):
        save(rotten_log(v), SOFT, "Log_%d" % (v + 1))


# --- Hazards -----------------------------------------------------------------------------

def sap(variant):
    """Sticky amber sap welling up in a bog: glossy blobs, drawn on the
    bottom edge."""
    img = new(8, 8)
    hline(img, 0, 7, 7, P["sap1"])
    hline(img, 0, 7, 6, P["sap2"])
    blobs = ((1, 4, 3), (5, 3, 3)) if variant == 0 else ((0, 3, 3), (4, 4, 4))
    for x, y, w in blobs:
        ellipse(img, x, y, w, 4, P["sap2"])
        px(img, x + 1, y, P["sap3"])  # glint
    px(img, 3 if variant == 0 else 6, 2, P["sap3"])  # a bubble
    return img


def brambles(variant):
    """Dark, thorny bramble stems arching out of a surface."""
    img = new(8, 8)
    arcs = ((0, 7, 3, 1, 7, 6), (3, 7, 6, 2, 8, 5)) if variant == 0 else ((0, 6, 2, 2, 5, 7), (4, 7, 7, 1, 8, 4))
    for x0, y0, x1, y1, x2, y2 in arcs:
        line(img, x0, y0, x1, y1, P["bramble2"])
        line(img, x1, y1, x2, y2, P["bramble1"])
        px(img, x1, max(0, y1 - 1), P["thorn"])
    for x, y in ((1, 5), (2, 3), (5, 2), (6, 4)) if variant == 0 else ((1, 4), (3, 2), (6, 2), (7, 4)):
        px(img, x, y, P["thorn"])
    hline(img, 0, 7, 7, P["bramble1"])
    return img


def crystals(variant):
    """Jagged void crystals grown out of the old stone, glowing at the edges:
    for walls and ceilings (and floors) that Thick Coat is no help with."""
    img = new(8, 8)
    dark, mid, light, hot = (52, 26, 84), (104, 56, 158), (170, 112, 226), (232, 206, 255)
    spikes = ((1, 3, 2), (4, 0, 3), (7, 4, 1)) if variant == 0 else ((0, 4, 1), (3, 1, 2), (6, 2, 2))
    for x, top, half in spikes:
        for y in range(top, 8):
            w = min(half, (y - top + 1) // 2)
            for dx in range(-w, w + 1):
                px(img, x + dx, y, light if dx < 0 else (mid if dx == 0 else dark))
        px(img, x, top, hot)
        px(img, x, min(7, top + 1), hot)
    hline(img, 0, 7, 7, dark)
    return img


def make_hazards():
    for v in range(2):
        save(crystals(v), HAZARDS, "Crystals_%d" % (v + 1))
        save(sap(v), HAZARDS, "Sap_%d" % (v + 1))
        save(brambles(v), HAZARDS, "Brambles_%d" % (v + 1))


# --- Mechanics ---------------------------------------------------------------------------

def thorn_wall(top):
    """A wall of woven thorny vines, tiled to fill the wall; the top row has
    spiky tips."""
    rng = random.Random(STYLE["seed"] + (701 if top else 700))
    img = new(8, 8)
    rect(img, 0, 0, 8, 8, P["vine1"])
    for i in range(3):  # woven vines
        y0 = rng.randrange(8)
        line(img, 0, y0, 7, (y0 + 4) % 8, P["vine2"])
        line(img, 0, 7 - y0, 7, (11 - y0) % 8, P["vine3"])
    for x, y in ((1, 2), (4, 5), (6, 1), (2, 6)):
        px(img, x, y, P["spike"])  # thorns
    if top:
        for x in range(0, 8, 2):
            vline(img, x, 0, 1, CLEAR)
            px(img, x + 1, 0, P["spike"])
    return img


def pressure_root(pressed):
    """A gnarled, light brown root humped over the ground (16x5 here,
    standing on the floor) so it shows up against the dark earth, with
    glowing knots. Pressed, it lies flat and the knots glow brighter."""
    img = new(16, 5)
    if pressed:
        hline(img, 0, 15, 2, P["lroot4"])
        hline(img, 0, 15, 3, P["lroot3"])
        hline(img, 0, 15, 4, P["lroot1"])
        for x in (4, 11):
            px(img, x, 3, P["root_glow"])
            px(img, x, 2, (190, 255, 220))
        for x in (1, 7, 14):  # bark grain
            px(img, x, 3, P["lroot2"])
        return img
    for x in range(16):
        h = int(3 - abs(x - 7.5) // 2.5)  # a long, low hump
        vline(img, x, 4 - h, 4, P["lroot3"])
        px(img, x, 4 - h, P["lroot4"])  # moonlit top
        px(img, x, 4, P["lroot2"])
    for x in (3, 9, 12):  # bark grain
        px(img, x, 3, P["lroot2"])
    px(img, 0, 4, P["lroot1"])
    px(img, 15, 4, P["lroot1"])
    px(img, 5, 2, P["root_glow"])  # the knots
    px(img, 10, 2, P["root_glow"])
    px(img, 6, 2, (70, 150, 120))
    return img


def hive():
    """A papery wild hive hanging under a branch (12x14)."""
    img = new(12, 14)
    hline(img, 0, 11, 0, P["bark2"])  # the branch it hangs from
    vline(img, 6, 1, 2, P["bark2"])
    for i, w in enumerate((6, 9, 11, 11, 10, 8, 6, 4)):
        y = 2 + i * 3 // 2
        x = 6 - w // 2
        hline(img, x, x + w - 1, y, (P["hive2"], P["hive3"], P["hive1"])[i % 3])
        if i % 2 == 0:
            hline(img, x, x + w - 1, y + 1, P["hive1"])
    rect(img, 5, 9, 2, 2, P["bee_dark"])  # entrance
    return img


def bee():
    img = new(3, 3)
    px(img, 0, 1, P["bee"])
    px(img, 1, 1, P["bee_dark"])
    px(img, 2, 1, P["bee"])
    px(img, 1, 0, P["wing"])
    return img


def make_mechanics():
    save(thorn_wall(False), MECHANICS, "ThornWall")
    save(thorn_wall(True), MECHANICS, "ThornWallTop")
    save(pressure_root(False), MECHANICS, "Root")
    save(pressure_root(True), MECHANICS, "RootPressed")
    save(hive(), MECHANICS, "Hive")
    save(bee(), MECHANICS, "Bee")


# --- Props -------------------------------------------------------------------------------

def faced_tree():
    """A gnarled old trunk with a sleepy, grumpy face in the bark."""
    img = new(26, 48)
    for y in range(48):
        w = 14 + (3 if y > 40 else 0) + int(2 * math.sin(y / 5.0))
        x0 = 13 - w // 2
        hline(img, x0, x0 + w - 1, y, P["bark2"])
        px(img, x0, y, P["bark1"])
        px(img, x0 + w - 1, y, P["bark3"])  # moonlit edge
        if y % 4 == 0:
            px(img, x0 + 3 + (y // 4) % 5, y, P["bark1"])  # furrows
    line(img, 6, 45, 0, 47, P["bark2"])  # roots
    line(img, 20, 45, 25, 47, P["bark2"])
    line(img, 9, 4, 2, 0, P["bark2"])  # broken branches
    line(img, 17, 6, 24, 1, P["bark2"])
    # The face: heavy brows, glinting eyes, a knot of a mouth.
    hline(img, 8, 11, 16, P["bark1"])
    hline(img, 15, 18, 16, P["bark1"])
    px(img, 10, 18, P["eye"])
    px(img, 16, 18, P["eye"])
    ellipse(img, 11, 24, 5, 4, P["bark1"])
    px(img, 13, 21, P["bark3"])  # nose bump
    return img


def stump():
    img = new(18, 12)
    bx(img, 2, 3, 14, 9, P["bark2"], P["bark3"], P["bark1"])
    ellipse(img, 2, 0, 14, 6, P["rot3"], OUT)
    ellipse(img, 6, 1, 6, 3, P["rot1"])  # hollow
    line(img, 1, 11, 4, 8, P["bark2"])
    line(img, 16, 11, 14, 8, P["bark2"])
    px(img, 14, 5, P["fungus"])
    return img


def toadstool_ring():
    rng = random.Random(STYLE["seed"] + 51)
    img = new(30, 8)
    for x in range(1, 29, 5):
        h = rng.randrange(3, 6)
        vline(img, x + 1, 8 - h, 7, P["stalk"])
        hline(img, x, x + 2, 8 - h - 1, P["cap"])
        px(img, x + 1, 8 - h - 2, P["cap2"])
        px(img, x, 8 - h - 1, (240, 230, 220))  # white spot
    return img


def eyes():
    """A pair of glowing eyes in the dark; put EyeGlow on the same cell."""
    img = new(7, 2)
    for x in (0, 5):
        px(img, x, 0, P["eye"])
        px(img, x + 1, 0, P["eye"])
        px(img, x, 1, shade(P["eye"], -60))
        px(img, x + 1, 1, shade(P["eye"], -60))
    return img


def owl():
    img = new(10, 12)
    ellipse(img, 1, 2, 8, 10, P["owl2"], OUT)
    for x in (2, 6):  # big round eyes
        rect(img, x, 4, 2, 2, P["eye"])
        px(img, x + 1, 5, OUT)
    px(img, 4, 6, P["sap3"])  # beak
    px(img, 1, 1, P["owl2"])  # ear tufts
    px(img, 8, 1, P["owl2"])
    hline(img, 0, 9, 11, P["bark2"])  # the branch it sits on
    return img


def raven():
    img = new(12, 8)
    ellipse(img, 2, 2, 8, 5, P["raven"])
    rect(img, 0, 1, 3, 3, P["raven"])
    px(img, 0, 2, P["raven2"])  # beak
    px(img, 1, 1, P["eye"])
    hline(img, 9, 11, 3, P["raven"])  # tail
    px(img, 4, 3, P["raven2"])
    vline(img, 5, 7, 7, P["bark3"])
    return img


def wisp():
    img = new(8, 10)
    ellipse(img, 2, 3, 4, 5, P["wisp"])
    px(img, 3, 4, (235, 250, 255))
    vline(img, 4, 0, 2, mix(P["wisp"], (0, 0, 0), 0.3))  # trailing flame
    px(img, 3, 1, P["wisp"])
    return img


def hanging_vines():
    rng = random.Random(STYLE["seed"] + 52)
    img = new(16, 24)
    for x in range(0, 16, 3):
        length = rng.randrange(10, 24)
        for y in range(length):
            px(img, x + (y // 6) % 2, y, P["vine2"] if y % 4 else P["vine3"])
    return img


def mist():
    """A long low band of mist, see-through (put it along the ground)."""
    img = new(64, 10)
    for y in range(10):
        for x in range(64):
            t = 1.0 - abs(y - 5) / 5.0
            t *= 0.6 + 0.4 * math.sin(x / 7.0)
            a = int(STYLE["mist_alpha"] * max(0.0, t))
            if a > 4 and (x + y) % 2 == 0:
                img.putpixel((x, y), P["mist"] + (a,))
    return img


def make_props():
    props = {
        "FacedTree": faced_tree(),
        "Stump": stump(),
        "ToadstoolRing": toadstool_ring(),
        "Eyes": eyes(),
        "EyeGlow": glow(16, 8, P["eye"], 40),
        "Owl": owl(),
        "Raven": raven(),
        "Wisp": wisp(),
        "WispGlow": glow(32, 32, P["wisp"], 70),
        "HangingVines": hanging_vines(),
        "Mist": mist(),
    }
    for name, img in props.items():
        save(img, PROPS, name)


# --- Background layers ---------------------------------------------------------------

def make_sky():
    rng = random.Random(STYLE["seed"] + 20)
    img = new(320, 180)
    ordered_gradient(img, P["sky_top"], P["sky_bottom"])
    for _ in range(50):
        px(img, rng.randrange(320), rng.randrange(110), P["star"])
    paste(img, glow(90, 90, P["moon"], 60), 200, 10)
    ellipse(img, 230, 40, 30, 30, P["moon"])
    ellipse(img, 238, 48, 6, 5, (196, 206, 224))  # craters
    ellipse(img, 246, 58, 4, 4, (196, 206, 224))
    save(img, BACKGROUNDS, "Sky")


def tree_line(img, rng, base, color, color2, trunk_w, crown):
    """A row of tall, ragged conifers and bare trees, tiling left to right."""
    x = 0
    while x < img.width:
        h = rng.randrange(crown // 2, crown)
        if rng.random() < 0.6:  # conifer
            for i in range(h):
                half = 1 + i * 8 // h + (1 if i % 5 == 0 else 0)
                hline(img, x - half, x + half, base - h + i, color)
        else:  # bare tree
            vline(img, x, base - h, base, color)
            for b in range(3):
                by = base - h + b * h // 4 + 4
                line(img, x, by, x + rng.choice((-1, 1)) * rng.randrange(4, 10), by - 6, color)
        rect(img, x - trunk_w // 2, base - 4, trunk_w, img.height - base + 4, color2)
        x += rng.randrange(8, 18)
    rect(img, 0, base, img.width, img.height - base, color)


def make_far():
    rng = random.Random(STYLE["seed"] + 21)
    img = new(320, 240)
    tree_line(img, rng, 200, P["far"], P["far2"], 2, 70)
    for y in range(170, 200):  # mist between the far trees
        for x in range(320):
            if (x + y) % 3 == 0:
                a = int(30 * (1 - abs(y - 186) / 16))
                if a > 0:
                    c = img.getpixel((x, y))
                    img.putpixel((x, y), tuple(mix(c[:3], P["mist"], a / 100)) + (max(c[3], a * 3),))
    save(img, BACKGROUNDS, "Far")


def make_mid():
    rng = random.Random(STYLE["seed"] + 22)
    img = new(320, 300)
    x = 0
    while x < 320:  # thick, twisted trunks
        w = rng.randrange(6, 12)
        for y in range(20, 300):
            wob = int(2 * math.sin(y / 13.0 + x))
            hline(img, x + wob, x + wob + w, y, P["mid"] if y % 9 else P["mid2"])
        for _ in range(2):  # branches reaching across the top
            by = rng.randrange(20, 80)
            line(img, x + w // 2, by, x + w // 2 + rng.choice((-1, 1)) * rng.randrange(14, 30), by - 14, P["mid"])
        if rng.random() < 0.3:  # a pair of eyes watching from the dark
            ey = rng.randrange(150, 260)
            px(img, x + w + 4, ey, P["eye"])
            px(img, x + w + 7, ey, P["eye"])
        x += w + rng.randrange(26, 50)
    rect(img, 0, 280, 320, 20, P["mid"])
    save(img, BACKGROUNDS, "Mid")


def make_backgrounds():
    make_sky()
    make_far()
    make_mid()


if __name__ == "__main__":
    make_tiles()
    make_soft_blocks()
    make_hazards()
    make_mechanics()
    make_props()
    make_backgrounds()
    print("Dark Forest art written to assets/tilesets/dark_forest and assets/backgrounds/dark_forest")
