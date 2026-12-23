#!/usr/bin/env python3
"""Generates the Park zone's art: lawn-topped ground tiles, tree-branch
platforms, hedge, garden-wall and trellis back walls, leaf-pile soft blocks,
nettle and bramble hazards, the pond, lily pad, mushroom, trampoline and
fountain-jet art, props and the parallax background layers.

    python3 tools/art/park_art.py          (needs Pillow: pip install pillow)

then rebuild the tileset and re-bake rooms that use it:

    godot --headless --import
    godot --headless --script res://tools/build_zone_tileset.gd -- park
    godot --headless res://tools/bake_room.tscn -- test_park

Like the other zones, everything is drawn at half size (8x8 tiles) and shown
at 2x. The look is set by STYLE and PALETTE: formal gardens on a spring
morning, fresh greens, pale stone, blossom and soft light. Drawing is
seeded, so a rerun with the same settings gives the same pixels.

Output:
  assets/tilesets/park/Tiles/       8x8 tiles, one PNG per tile (the tileset)
  assets/tilesets/park/Props/       decorations, named for decor files
  assets/tilesets/park/SoftBlocks/  leaf piles (Dig breaks them)
  assets/tilesets/park/Hazards/     stinging nettles (floors) and brambles
                                    (walls and ceilings), drawn pointing up
  assets/tilesets/park/Mechanics/   pond water, lily pads, mushrooms,
                                    trampolines and fountain jets
  assets/backgrounds/park/          Sky, Far and Mid parallax layers
"""

import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from pixelkit import (CLEAR, block, ellipse, glow, hline, line, mix, new, ordered_gradient,  # noqa: E402
                      paste, portal_side, px, rect, save, shade, speckle, vline)

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
ZONE = os.path.join(ROOT, "assets/tilesets/park")
TILES = os.path.join(ZONE, "Tiles")
PROPS = os.path.join(ZONE, "Props")
SOFT = os.path.join(ZONE, "SoftBlocks")
HAZARDS = os.path.join(ZONE, "Hazards")
MECHANICS = os.path.join(ZONE, "Mechanics")
BACKGROUNDS = os.path.join(ROOT, "assets/backgrounds/park")

STYLE = {
    "seed": 53,
    # Chance of a flower or daisy in the grass on a top surface pixel.
    "flowers": 0.12,
    # Pond water opacity (alpha, 0-255).
    "water_alpha": 190,
}

PALETTE = {
    "outline": (28, 36, 30),
    # Grass and leaves.
    "g1": (46, 92, 50), "g2": (70, 128, 60), "g3": (104, 164, 70), "g4": (150, 200, 92),
    "dark_leaf": (36, 70, 44),
    # Earth and gravel.
    "e1": (70, 50, 38), "e2": (96, 70, 50), "e3": (124, 94, 66), "gravel": (176, 164, 140),
    # Stone (paths, statues, balustrades).
    "st1": (126, 124, 116), "st2": (164, 160, 148), "st3": (200, 196, 182), "st4": (228, 224, 210),
    # Wood (branches, benches).
    "w1": (72, 50, 36), "w2": (98, 70, 48), "w3": (128, 94, 64),
    # Blossom and flowers.
    "blossom": (246, 190, 206), "blossom2": (226, 150, 176), "tulip": (220, 70, 70),
    "yellow": (246, 212, 80), "white": (246, 244, 236), "purple": (150, 110, 190),
    # Hazards.
    "nettle": (60, 112, 52), "nettle2": (84, 140, 64), "hair": (210, 226, 190),
    "thorn": (184, 168, 120), "bramble": (92, 58, 70), "bramble2": (122, 78, 88),
    # Leaves for leaf piles (last autumn's, mixed with spring green).
    "leaf_a": (176, 120, 58), "leaf_b": (150, 96, 48), "leaf_c": (120, 150, 66),
    # Water.
    "water": (70, 132, 150), "water_deep": (50, 100, 122), "water_light": (150, 200, 210),
    "foam": (226, 240, 240),
    # Mushrooms and trampolines.
    "cap": (206, 58, 52), "cap2": (236, 98, 80), "spot": (248, 240, 228), "stalk": (232, 220, 196),
    "mat": (40, 46, 60), "frame": (60, 110, 170), "spring": (170, 170, 176),
    # Metal (lamps, bins).
    "m1": (36, 44, 40), "m2": (56, 66, 60), "m3": (90, 100, 94),
    "lamp": (255, 238, 180),
    # Sky and far park, furthest first.
    "sky_top": (150, 196, 236), "sky_bottom": (220, 236, 240), "cloud": (250, 250, 246),
    "far": (150, 184, 150), "far2": (136, 172, 140), "glass": (196, 220, 220),
    "mid": (92, 140, 84), "mid2": (78, 124, 74), "trunk": (88, 74, 62),
}
P = PALETTE
OUT = P["outline"]


def bx(img, x, y, w, h, fill, light=None, dark=None):
    block(img, x, y, w, h, fill, light, dark, OUT)


# --- Tiles ---------------------------------------------------------------------------

UP, RIGHT, DOWN, LEFT = 1, 2, 4, 8


def ground_tile(mask, variant):
    """Garden earth with pebbles, and a lawn along the top with tufts and the
    odd daisy; roots poke out underneath."""
    rng = random.Random(STYLE["seed"] * 1000 + mask * 10 + variant)
    img = new(8, 8)
    rect(img, 0, 0, 8, 8, P["e2"])
    speckle(img, rng, 7, [P["e1"], P["e3"], P["gravel"]])
    if variant == 2:
        rect(img, rng.randrange(1, 6), rng.randrange(2, 6), 2, 2, P["st1"])  # buried stone
    if variant == 3:
        line(img, rng.randrange(0, 4), 3, rng.randrange(4, 8), 6, P["e1"])  # root
    if mask & LEFT:
        vline(img, 0, 0, 7, OUT)
    if mask & RIGHT:
        vline(img, 7, 0, 7, OUT)
    if mask & DOWN:
        hline(img, 0, 7, 7, OUT)
        for x in range(1, 7):
            if rng.random() < 0.3:
                px(img, x, 6, P["w1"])  # root ends
    if mask & UP:
        hline(img, 0, 7, 0, P["g4"])
        hline(img, 0, 7, 1, P["g3"])
        hline(img, 0, 7, 2, P["g2"])
        for x in range(8):
            if rng.random() < 0.4:
                px(img, x, 3, P["g1"])  # grass roots into the earth
            if rng.random() < STYLE["flowers"]:
                px(img, x, 0, rng.choice((P["white"], P["yellow"])))
        if mask & LEFT:
            vline(img, 0, 0, 3, P["g1"])
        if mask & RIGHT:
            vline(img, 7, 0, 3, P["g1"])
    return img


def branch(kind):
    """A tree branch to stand on: bark along the top (the top two pixels are
    the one-way collision), with leaves and blossom hanging below."""
    rng = random.Random(STYLE["seed"] + sum(map(ord, kind)))
    img = new(8, 8)
    hline(img, 0, 7, 0, P["w3"])
    hline(img, 0, 7, 1, P["w2"])
    hline(img, 0, 7, 2, P["w1"])
    for _ in range(5):  # leaves and blossom underneath
        x, y = rng.randrange(8), rng.randrange(3, 7)
        px(img, x, y, rng.choice((P["g2"], P["g3"], P["blossom"])))
    left = kind in ("Left", "Single")
    right = kind in ("Right", "Single")
    if left:  # the branch tapers to a twig
        px(img, 0, 0, CLEAR)
        px(img, 0, 2, CLEAR)
        px(img, 0, 1, P["w2"])
    if right:
        px(img, 7, 0, CLEAR)
        px(img, 7, 2, CLEAR)
        px(img, 7, 1, P["w2"])
        px(img, 6, 3, P["g3"])
    return img


def wallpaper(name, variant):
    rng = random.Random(STYLE["seed"] * 77 + sum(map(ord, name)) + variant)
    img = new(8, 8)
    if name == "Hedge":  # a clipped yew hedge, darker than the play area
        rect(img, 0, 0, 8, 8, P["g1"])
        for _ in range(16):
            px(img, rng.randrange(8), rng.randrange(8), rng.choice((P["dark_leaf"], P["g2"])))
        return img
    if name == "GardenWall":  # old brick garden wall, softened with moss
        rect(img, 0, 0, 8, 8, (130, 104, 92))
        for row in range(2):
            shift = 0 if row == 0 else 4
            for col in range(-1, 2):
                x = col * 8 + shift
                c = rng.choice(((170, 104, 84), (156, 96, 78), (182, 116, 92)))
                rect(img, x, row * 4, 7, 3, c)
        if variant == 1:
            for _ in range(3):
                px(img, rng.randrange(8), rng.randrange(8), P["g2"])
        return img
    if name == "Trellis":  # a wooden lattice with climbing roses
        rect(img, 0, 0, 8, 8, P["dark_leaf"])
        for i in range(8):
            px(img, i, i, P["w3"])
            px(img, 7 - i, i, P["w3"])
        for _ in range(4):
            px(img, rng.randrange(8), rng.randrange(8), P["g2"])
        if variant != 1:
            px(img, rng.randrange(1, 7), rng.randrange(1, 7), P["blossom2"])
        return img
    raise ValueError(name)


def make_tiles():
    for mask in range(16):
        for v in range(4):
            save(ground_tile(mask, v), TILES, "Ground_%02d_%d" % (mask, v))
    for kind in ("Left", "Middle", "Right", "Single"):
        save(branch(kind), TILES, "Branch_" + kind)
    for name in ("Hedge", "GardenWall", "Trellis"):
        for v in range(3):
            save(wallpaper(name, v), TILES, "%s_Tile%d" % (name, v))
    for v in range(2):  # the shadow of a way out (a portal) in either side
        save(portal_side(P["dark_leaf"], v), TILES, "PortalSide_Tile%d" % v)
        save(portal_side(P["dark_leaf"], v, right=True), TILES, "PortalSideRight_Tile%d" % v)


# --- Soft blocks -----------------------------------------------------------------------

def leaf_pile(variant):
    """A heap of leaves filling the cell (Dig scatters it)."""
    rng = random.Random(STYLE["seed"] + 500 + variant)
    img = new(8, 8)
    ellipse(img, -1, 0 if variant else 1, 10, 10, P["leaf_b"])
    for _ in range(28):
        x, y = rng.randrange(8), rng.randrange(1, 8)
        if img.getpixel((x, y))[3]:
            px(img, x, y, rng.choice((P["leaf_a"], P["leaf_b"], P["leaf_c"], P["leaf_a"])))
    for x in range(8):  # a dark edge where it meets the ground
        px(img, x, 7, P["e1"])
    if variant == 2:
        px(img, 4, 0, P["w2"])  # a twig sticking out
        px(img, 5, 1, P["w2"])
    return img


def make_soft_blocks():
    for v in range(3):
        save(leaf_pile(v), SOFT, "Leaves_%d" % (v + 1))


# --- Hazards -----------------------------------------------------------------------------

def nettles(variant):
    """A clump of stinging nettles: serrated leaves with fine stinging hairs."""
    img = new(8, 8)
    stems = (1, 4, 6) if variant == 0 else (2, 5)
    for i, x in enumerate(stems):
        top = 1 + (i + variant) % 2
        vline(img, x, top, 7, P["nettle"])
        for y in range(top + 1, 7, 2):  # paired leaves
            px(img, x - 1, y, P["nettle2"])
            px(img, x + 1, y, P["nettle2"])
            px(img, x - 1, y - 1, P["hair"])  # stinging hairs on the edges
        px(img, x, top - 1, P["hair"])
    return img


def brambles(variant):
    """Thorny bramble stems arching out of a surface, with hooked thorns."""
    img = new(8, 8)
    arcs = ((0, 7, 3, 1, 7, 6), (3, 7, 6, 2, 8, 5)) if variant == 0 else ((0, 6, 2, 2, 5, 7), (4, 7, 7, 1, 8, 4))
    for x0, y0, x1, y1, x2, y2 in arcs:
        line(img, x0, y0, x1, y1, P["bramble2"])
        line(img, x1, y1, x2, y2, P["bramble"])
        px(img, x1, y1 - 1 if y1 > 0 else y1, P["thorn"])
    for x, y in ((1, 5), (2, 3), (5, 2), (6, 4)) if variant == 0 else ((1, 4), (3, 2), (6, 2), (7, 4)):
        px(img, x, y, P["thorn"])
    hline(img, 0, 7, 7, P["bramble"])
    px(img, 3, 6, P["g2"])  # a leaf
    return img


def railings(variant):
    """Broken cast-iron railings, spearheads up: the hazard here that isn't a
    plant, so Thick Coat is no help with it."""
    img = new(8, 8)
    dark, mid, light = (46, 54, 60), (138, 150, 160), (240, 246, 250)
    hline(img, 0, 7, 6, mid)  # the rail they're set in
    hline(img, 0, 7, 7, dark)
    for i, x in enumerate((1, 4, 7) if variant == 0 else (0, 3, 6)):
        top = (0, 1, 0)[i] if variant == 0 else (1, 0, 2)[i]
        vline(img, x, top + 2, 6, mid)
        px(img, x, top, light)       # the point
        px(img, x, top + 1, light)
        px(img, x - 1, top + 2, mid)  # the spearhead's barbs
        px(img, x + 1, top + 2, dark)
        px(img, x, top + 3, dark)
    if variant == 1:
        px(img, 5, 5, P["e3"])  # rust
    return img


def make_hazards():
    for v in range(2):
        save(railings(v), HAZARDS, "Railings_%d" % (v + 1))
        save(nettles(v), HAZARDS, "Nettles_%d" % (v + 1))
        save(brambles(v), HAZARDS, "Brambles_%d" % (v + 1))


# --- Mechanics ---------------------------------------------------------------------------

def water_tiles():
    a = STYLE["water_alpha"]
    top = new(8, 8)
    fill = new(8, 8)
    for y in range(8):
        for x in range(8):
            top.putpixel((x, y), (P["water"] if (x + y) % 5 else P["water_deep"]) + (a,))
            fill.putpixel((x, y), (P["water_deep"] if (x + 2 * y) % 6 else P["water"]) + (a,))
    for x in range(8):
        top.putpixel((x, 0), (P["foam"] if x in (2, 6) else P["water_light"]) + (a,))
    return top, fill


def lily_pad(kind):
    """A lily pad, one cell's worth; the top two pixels are where the cat stands.
    Outlined so it reads against the water; the bottom half of the cell is left
    clear (it's under the surface, where the stem hangs, see lily_stem)."""
    img = new(8, 8)
    hline(img, 0, 7, 0, P["outline"])
    hline(img, 0, 7, 1, P["g4"])
    hline(img, 0, 7, 2, P["g3"])
    hline(img, 0, 7, 3, P["outline"])
    if kind in ("Left", "Single"):  # rounded end
        px(img, 0, 0, CLEAR)
        px(img, 0, 3, CLEAR)
        vline(img, 0, 1, 2, P["outline"])
        px(img, 3, 1, P["g2"])  # the notch in the pad
        px(img, 3, 2, P["g1"])
    if kind in ("Right", "Single"):
        px(img, 7, 0, CLEAR)
        px(img, 7, 3, CLEAR)
        vline(img, 7, 1, 2, P["outline"])
    if kind in ("Middle", "Single"):
        px(img, 4, 0, P["blossom"])  # a water lily
        px(img, 5, 0, P["white"])
    return img


def lily_stem():
    """The stem hanging from under a lily pad into the pond (drawn once, under
    the pad's middle), fading out with depth."""
    img = new(3, 10)
    path = (1, 1, 1, 0, 0, 1, 1, 2, 2, 1)
    for y, x in enumerate(path):
        alpha = 255 if y < 5 else 255 - (y - 4) * 40
        px(img, x, y, P["g3"] + (alpha,))
        if y < 6:
            px(img, x + (1 if x < 2 else -1), y, P["g2"] + (alpha,))
    return img


def mushroom():
    """A big springy toadstool, two cells wide and one tall (16x8): the cap
    is the bouncy top."""
    img = new(16, 8)
    ellipse(img, 0, 0, 16, 6, P["cap"], OUT)
    hline(img, 3, 12, 1, P["cap2"])
    for x, y in ((4, 2), (9, 1), (12, 3), (6, 4)):
        px(img, x, y, P["spot"])
    rect(img, 6, 5, 4, 3, P["stalk"])
    vline(img, 6, 5, 7, OUT)
    vline(img, 9, 5, 7, OUT)
    return img


def trampoline():
    """A garden trampoline, two cells wide and one tall (16x8)."""
    img = new(16, 8)
    hline(img, 0, 15, 1, P["frame"])
    hline(img, 1, 14, 2, P["mat"])
    hline(img, 0, 15, 0, shade(P["frame"], 30))
    for x in (2, 13):  # legs
        vline(img, x, 3, 7, P["frame"])
    for x in range(4, 12, 2):  # springs
        px(img, x, 3, P["spring"])
    return img


def jet_nozzle():
    """The stone nozzle a fountain jet shoots up from (fills one cell)."""
    img = new(8, 8)
    bx(img, 0, 4, 8, 4, P["st2"], P["st3"], P["st1"])
    rect(img, 3, 2, 2, 2, P["m3"])
    px(img, 3, 2, P["m2"])
    return img


def jet_water():
    """The water column, tiled upwards by the game."""
    img = new(4, 8)
    for y in range(8):
        for x in range(4):
            c = P["water_light"] if (x + y) % 3 else P["foam"]
            img.putpixel((x, y), c + (210,))
    return img


def spray():
    return glow(6, 6, P["foam"], 200, falloff=1.0, steps=3)


def make_mechanics():
    top, fill = water_tiles()
    save(top, MECHANICS, "WaterTop")
    save(fill, MECHANICS, "Water")
    for kind in ("Left", "Middle", "Right", "Single"):
        save(lily_pad(kind), MECHANICS, "Lily_" + kind)
    save(lily_stem(), MECHANICS, "LilyStem")
    save(mushroom(), MECHANICS, "Mushroom")
    save(trampoline(), MECHANICS, "Trampoline")
    save(jet_nozzle(), MECHANICS, "JetNozzle")
    save(jet_water(), MECHANICS, "JetWater")
    save(spray(), MECHANICS, "Spray")


# --- Props -------------------------------------------------------------------------------

def bench():
    img = new(22, 10)
    for y in (0, 2):  # back slats
        hline(img, 1, 20, y, P["w3"])
    hline(img, 1, 20, 5, P["w3"])  # seat
    hline(img, 1, 20, 6, P["w2"])
    for x in (2, 19):  # iron ends
        vline(img, x, 0, 9, P["m2"])
    px(img, 3, 9, P["m2"])
    px(img, 18, 9, P["m2"])
    return img


def lamp():
    """A Victorian park lamp; put LampGlow on the same cell, nudged up."""
    img = new(9, 40)
    vline(img, 4, 8, 39, P["m2"])
    vline(img, 3, 30, 39, P["m2"])
    vline(img, 5, 30, 39, P["m2"])
    hline(img, 2, 6, 39, P["m1"])
    bx(img, 1, 1, 7, 7, P["lamp"])
    hline(img, 0, 8, 0, P["m2"])
    px(img, 4, 0, P["m3"])
    return img


def litter_bin():
    img = new(8, 11)
    bx(img, 0, 2, 8, 9, P["g1"], P["g2"], P["dark_leaf"])
    hline(img, 0, 7, 1, P["m2"])
    for y in (4, 7):
        hline(img, 1, 6, y, P["dark_leaf"])
    return img


def park_sign():
    img = new(16, 18)
    bx(img, 0, 0, 16, 9, P["g1"], P["g2"])
    for y in (3, 5):
        hline(img, 3, 12, y, P["white"])
    for x in (3, 12):
        vline(img, x, 9, 17, P["w2"])
    return img


def flower_bed():
    rng = random.Random(STYLE["seed"] + 51)
    img = new(28, 8)
    rect(img, 0, 5, 28, 3, P["e2"])
    hline(img, 0, 27, 5, P["e3"])
    for x in range(1, 27, 2):  # tulips in rows
        vline(img, x, 2, 5, P["g2"])
        c = rng.choice((P["tulip"], P["yellow"], P["purple"], P["white"]))
        rect(img, x, 0, 1, 2, c)
        px(img, x + (1 if x < 26 else 0), 1, shade(c, -30))
    return img


def planter():
    """A stone urn of spring flowers."""
    rng = random.Random(STYLE["seed"] + 52)
    img = new(12, 16)
    for y in range(8, 14):
        half = 5 - (y - 8) // 2
        hline(img, 6 - half, 5 + half, y, P["st2"])
    hline(img, 1, 10, 8, P["st3"])
    rect(img, 4, 14, 4, 2, P["st1"])
    ellipse(img, 1, 2, 10, 7, P["g2"])
    for _ in range(6):
        px(img, rng.randrange(2, 10), rng.randrange(2, 7), rng.choice((P["tulip"], P["yellow"], P["blossom"])))
    return img


def topiary(ball):
    img = new(12, 22)
    rect(img, 4, 18, 4, 4, P["st2"])  # pot
    vline(img, 6, 12, 18, P["w2"])
    if ball:
        ellipse(img, 1, 2, 10, 10, P["g2"], P["g1"])
        ellipse(img, 3, 3, 4, 3, P["g3"])
    else:  # cone
        for y in range(1, 17):
            half = y * 5 // 16
            hline(img, 6 - half, 5 + half, y, P["g2"] if y % 4 else P["g1"])
        px(img, 5, 0, P["g3"])
    return img


def statue():
    """A pale stone cat on a plinth, sitting up proudly."""
    img = new(14, 26)
    bx(img, 1, 18, 12, 8, P["st2"], P["st3"], P["st1"])
    hline(img, 0, 13, 18, P["st3"])
    ellipse(img, 3, 8, 8, 10, P["st3"])  # body
    ellipse(img, 4, 2, 6, 6, P["st3"])  # head
    px(img, 4, 1, P["st3"])  # ears
    px(img, 9, 1, P["st3"])
    px(img, 4, 0, P["st2"])
    px(img, 9, 0, P["st2"])
    px(img, 5, 4, P["st1"])  # eyes
    px(img, 8, 4, P["st1"])
    line(img, 10, 16, 12, 10, P["st2"])  # tail curling up
    vline(img, 3, 10, 17, P["st1"])  # shade
    px(img, 6, 13, P["g2"])  # a little moss
    return img


def fountain():
    """A tiered stone fountain with water falling between the bowls
    (decoration: the gameplay jets are low nozzles in the ground)."""
    img = new(30, 28)
    ellipse(img, 0, 20, 30, 8, P["st2"], OUT)  # basin
    ellipse(img, 2, 21, 26, 4, P["water"])
    rect(img, 13, 10, 4, 12, P["st2"])  # column
    ellipse(img, 6, 8, 18, 5, P["st3"], OUT)  # upper bowl
    rect(img, 14, 2, 2, 7, P["st2"])
    ellipse(img, 12, 0, 6, 4, P["st3"])
    for x in (7, 22):  # water falling from the upper bowl
        for y in range(12, 22):
            px(img, x + (y % 2), y, P["water_light"])
    for x in (12, 17):
        for y in range(3, 9):
            px(img, x, y, P["foam"])
    return img


def blossom_tree():
    """A small flowering tree (background decoration, too thin to stand on)."""
    rng = random.Random(STYLE["seed"] + 54)
    img = new(30, 40)
    vline(img, 14, 18, 39, P["trunk"])
    vline(img, 15, 22, 39, P["trunk"])
    line(img, 14, 24, 8, 16, P["trunk"])
    line(img, 15, 22, 22, 14, P["trunk"])
    for _ in range(9):
        cx, cy = rng.randrange(4, 26), rng.randrange(2, 20)
        ellipse(img, cx - 5, cy - 4, 10, 8, P["blossom"])
    for _ in range(30):
        x, y = rng.randrange(30), rng.randrange(24)
        if img.getpixel((x, y))[3]:
            px(img, x, y, rng.choice((P["blossom2"], P["white"])))
    return img


def ducks():
    img = new(16, 6)
    for x0, c in ((0, (120, 96, 70)), (8, (70, 110, 70))):
        ellipse(img, x0 + 1, 2, 6, 4, c)
        rect(img, x0, 0, 3, 3, (60, 100, 70) if x0 == 8 else c)
        px(img, x0, 1, P["yellow"])
    return img


def make_props():
    props = {
        "Bench": bench(),
        "Lamp": lamp(),
        "LampGlow": glow(36, 30, P["lamp"], 50),
        "Bin": litter_bin(),
        "Sign": park_sign(),
        "FlowerBed": flower_bed(),
        "Planter": planter(),
        "TopiaryBall": topiary(True),
        "TopiaryCone": topiary(False),
        "Statue": statue(),
        "Fountain": fountain(),
        "BlossomTree": blossom_tree(),
        "Ducks": ducks(),
    }
    for name, img in props.items():
        save(img, PROPS, name)


# --- Background layers ---------------------------------------------------------------

def make_sky():
    rng = random.Random(STYLE["seed"] + 20)
    img = new(320, 180)
    ordered_gradient(img, P["sky_top"], P["sky_bottom"])
    for _ in range(6):  # soft cumulus
        cx, cy = rng.randrange(320), rng.randrange(20, 110)
        for i in range(rng.randrange(3, 6)):
            ellipse(img, (cx + i * 9) % 320, cy - rng.randrange(0, 6), 16, 9, P["cloud"])
    paste(img, glow(120, 90, (255, 248, 220), 90), 20, 0)  # morning sun off to the left
    save(img, BACKGROUNDS, "Sky")


def make_far():
    """Far side of the park: rounded tree crowns, a glasshouse, blossom."""
    rng = random.Random(STYLE["seed"] + 21)
    img = new(320, 240)
    x = 0
    while x < 330:
        r = rng.randrange(12, 22)
        cy = 186 - rng.randrange(0, 14)
        ellipse(img, x - r, cy - r, 2 * r, 2 * r, P["far"] if rng.random() < 0.7 else P["far2"])
        if rng.random() < 0.3:
            ellipse(img, x - r // 2, cy - r, r, r, (232, 198, 210))  # a blossom tree
        x += r + rng.randrange(4, 14)
    rect(img, 0, 186, 320, 54, P["far"])
    # Victorian glasshouse.
    rect(img, 196, 150, 60, 40, P["glass"])
    ellipse(img, 210, 130, 32, 42, P["glass"])
    for xx in range(196, 257, 6):
        vline(img, xx, 150, 189, P["far2"])
    for xx in range(212, 242, 5):
        vline(img, xx, 134, 150, P["far2"])
    save(img, BACKGROUNDS, "Far")


def make_mid():
    """Nearer: clipped hedges with avenue trees and lamp posts along a path."""
    rng = random.Random(STYLE["seed"] + 22)
    img = new(320, 300)
    rect(img, 0, 252, 320, 48, P["mid"])
    for x in range(0, 320, 2):  # hedge top, clipped but a little uneven
        vline(img, x, 250 - (x // 2) % 2, 252, P["mid"])
    for x in range(0, 320, 64):  # avenue trees
        tx = x + 20
        rect(img, tx, 200, 4, 52, P["trunk"])
        ellipse(img, tx - 16, 170, 36, 38, P["mid2"])
        ellipse(img, tx - 8, 160, 26, 24, P["mid"])
    for x in range(52, 320, 64):  # lamp posts between them
        vline(img, x, 214, 251, P["m2"])
        rect(img, x - 2, 210, 5, 5, P["m2"])
    hline(img, 0, 319, 252, P["mid2"])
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
    print("Park art written to assets/tilesets/park and assets/backgrounds/park")
