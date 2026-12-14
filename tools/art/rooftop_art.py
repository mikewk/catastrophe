#!/usr/bin/env python3
"""Generates the Rooftop zone's art: slate roof tiles (flat and sloped),
gutter platforms, brick, slate and render back walls, cardboard soft blocks,
hot chimney vents and sparking wires, the crumbling tile and wind art,
props and the parallax background layers.

    python3 tools/art/rooftop_art.py          (needs Pillow: pip install pillow)

then rebuild the tileset and re-bake rooms that use it:

    godot --headless --import
    godot --headless --script res://tools/build_zone_tileset.gd -- rooftop
    godot --headless res://tools/bake_room.tscn -- test_rooftop

Like the other zones, everything is drawn at half size (8x8 tiles) and shown
at 2x. The look is set by STYLE and PALETTE: old terraced roofs at sunset,
slate and brick in purple shadow, every top edge caught by orange light.
Drawing is seeded, so a rerun with the same settings gives the same pixels.

Output:
  assets/tilesets/rooftop/Tiles/       8x8 tiles, one PNG per tile (the tileset)
  assets/tilesets/rooftop/Props/       decorations, named for decor files
  assets/tilesets/rooftop/SoftBlocks/  cardboard boxes (Dig breaks them)
  assets/tilesets/rooftop/Hazards/     hot chimney vents (floors) and sparking
                                       wires (walls, ceilings), pointing up
  assets/tilesets/rooftop/Mechanics/   crumbling tile, wind leaves and streaks
  assets/backgrounds/rooftop/          Sky, Far and Mid parallax layers
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from pixelkit import (CLEAR, block, ellipse, glow, hline, line, mix, new,  # noqa: E402
                      paste, px, rect, save, shade, speckle, vline)

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
ZONE = os.path.join(ROOT, "assets/tilesets/rooftop")
TILES = os.path.join(ZONE, "Tiles")
PROPS = os.path.join(ZONE, "Props")
SOFT = os.path.join(ZONE, "SoftBlocks")
HAZARDS = os.path.join(ZONE, "Hazards")
MECHANICS = os.path.join(ZONE, "Mechanics")
BACKGROUNDS = os.path.join(ROOT, "assets/backgrounds/rooftop")

STYLE = {
    "seed": 41,
    # Chance a slate is a slightly different shade, and of moss on a slate.
    "slate_variety": 0.35,
    "moss": 0.08,
    # How many windows are lit in the distant city.
    "lit_windows": 0.3,
}

PALETTE = {
    "outline": (30, 20, 34),
    # Slate, in purple shadow.
    "sl1": (48, 44, 66), "sl2": (64, 60, 86), "sl3": (82, 76, 104), "sl4": (104, 96, 124),
    # Sunset light catching top edges.
    "rim": (236, 142, 88), "rim2": (255, 196, 122),
    # Brick and stucco.
    "br1": (92, 44, 42), "br2": (120, 58, 50), "br3": (146, 76, 60), "mortar": (66, 42, 50),
    "render": (190, 160, 146), "render2": (168, 138, 128), "render3": (142, 114, 110),
    # Terracotta and metal.
    "pot1": (150, 76, 52), "pot2": (182, 100, 66), "pot3": (214, 132, 86),
    "m1": (52, 52, 66), "m2": (78, 78, 94), "m3": (112, 110, 124), "m4": (156, 152, 160),
    "moss": (86, 104, 70),
    # Cardboard.
    "card1": (110, 80, 62), "card2": (140, 104, 78), "card3": (168, 128, 96),
    "tape": (196, 170, 134), "marker": (54, 36, 40),
    # Hazards.
    "heat": (255, 134, 56), "heat2": (255, 196, 96), "wire": (34, 32, 38), "insulation": (150, 46, 40),
    "spark": (255, 244, 170), "spark2": (140, 210, 255),
    # Glass and window light.
    "glass": (70, 76, 112), "glass_sky": (232, 140, 120), "window": (255, 206, 120),
    # Pigeons.
    "pg1": (104, 102, 122), "pg2": (140, 138, 156), "pg3": (176, 174, 188), "pg_neck": (96, 140, 122),
    "pg_feet": (214, 120, 110), "twig": (116, 84, 56), "egg": (236, 228, 212),
    # Wind.
    "leaf": (190, 120, 52), "leaf2": (150, 92, 40),
    # Sky and city, furthest first.
    "sky_top": (74, 52, 112), "sky_mid": (196, 96, 108), "sky_bottom": (255, 172, 98),
    "sun": (255, 226, 150), "cloud": (255, 150, 120), "cloud_dark": (150, 80, 118),
    "far": (124, 72, 112), "far2": (110, 64, 104), "mid": (74, 48, 84), "mid2": (62, 40, 74),
}
P = PALETTE
OUT = P["outline"]


def bx(img, x, y, w, h, fill, light=None, dark=None):
    block(img, x, y, w, h, fill, light, dark, OUT)


# --- Tiles ---------------------------------------------------------------------------

UP, RIGHT, DOWN, LEFT = 1, 2, 4, 8


def slates(img, rng, area=None):
    """Courses of overlapping slates (staggered, 3 courses per 8 px)."""
    x0, y0, w, h = area or (0, 0, 8, 8)
    for row, y in enumerate(range(y0, y0 + h, 3)):
        shift = 0 if row % 2 == 0 else 2
        for col in range(-1, w // 4 + 1):
            x = x0 + col * 4 + shift
            c = P["sl2"]
            if rng.random() < STYLE["slate_variety"]:
                c = rng.choice((P["sl1"], P["sl3"]))
            for yy in range(y, min(y + 3, y0 + h)):
                for xx in range(max(x, x0), min(x + 4, x0 + w)):
                    px(img, xx, yy, c)
            for yy in range(y, min(y + 3, y0 + h)):
                if x0 <= x < x0 + w:
                    px(img, x, yy, P["sl1"])  # gap between slates
            if y + 2 < y0 + h:
                for xx in range(max(x, x0), min(x + 4, x0 + w)):
                    px(img, xx, y + 2, shade(c, -12))  # shadow under the course above
            if rng.random() < STYLE["moss"]:
                px(img, min(x0 + w - 1, max(x0, x + 1)), y, P["moss"])


def ground_tile(mask, variant):
    """Slate roofing, with a lead-capped ridge catching the sunset along the
    top, dark sides and an eave with a little shadow underneath."""
    rng = random.Random(STYLE["seed"] * 1000 + mask * 10 + variant)
    img = new(8, 8)
    slates(img, rng)
    if variant == 3:  # a cracked slate
        x = rng.randrange(1, 6)
        for y in range(3, 6):
            px(img, x, y, P["sl1"])
            x += 1
    if mask & LEFT:
        vline(img, 0, 0, 7, OUT)
    if mask & RIGHT:
        vline(img, 7, 0, 7, OUT)
    if mask & DOWN:
        hline(img, 0, 7, 7, OUT)
        hline(img, 0, 7, 6, P["m2"])  # eave board
    if mask & UP:
        hline(img, 0, 7, 0, P["rim2"])
        hline(img, 0, 7, 1, P["rim"])
        hline(img, 0, 7, 2, P["m2"])  # lead flashing below the lit edge
        if mask & LEFT:
            px(img, 0, 0, OUT)
            px(img, 0, 1, OUT)
        if mask & RIGHT:
            px(img, 7, 0, OUT)
            px(img, 7, 1, OUT)
    return img


def slope_tile(rising):
    """A steep 45-degree slope of slates: the lower triangle is roof, the
    upper one clear. `rising` goes up to the right ("/"), otherwise "\\"."""
    rng = random.Random(STYLE["seed"] + (900 if rising else 901))
    full = new(8, 8)
    slates(full, rng)
    img = new(8, 8)
    for y in range(8):
        for x in range(8):
            inside = (x + y >= 7) if rising else (x <= y)
            if inside:
                img.putpixel((x, y), full.getpixel((x, y)))
    for i in range(8):  # the lit edge along the slope
        x = i if rising else i
        y = 7 - i if rising else i
        px(img, x, y, P["rim2"])
        if rising and x + 1 < 8:
            px(img, x + 1, y, P["rim"])
        if not rising and x - 1 >= 0:
            px(img, x - 1, y, P["rim"])
    return img


def gutter(kind):
    """A cast-iron gutter to stand on: the top two pixels are the one-way
    collision, with brackets under the ends."""
    img = new(8, 8)
    hline(img, 0, 7, 0, P["rim"])  # sunset on the lip
    hline(img, 0, 7, 1, P["m3"])
    hline(img, 0, 7, 2, P["m2"])
    hline(img, 0, 7, 3, OUT)
    left = kind in ("Left", "Single")
    right = kind in ("Right", "Single")
    if left:
        vline(img, 0, 0, 3, OUT)
        vline(img, 1, 4, 6, P["m2"])
        px(img, 2, 4, P["m2"])
    if right:
        vline(img, 7, 0, 3, OUT)
        vline(img, 6, 4, 6, P["m2"])
        px(img, 5, 4, P["m2"])
    if not left and not right:
        px(img, 4, 2, P["m1"])  # joint
    return img


def wallpaper(name, variant):
    rng = random.Random(STYLE["seed"] * 77 + sum(map(ord, name)) + variant)
    img = new(8, 8)
    if name == "Brick":
        rect(img, 0, 0, 8, 8, P["mortar"])
        for row in range(2):
            shift = 0 if row == 0 else 4
            for col in range(-1, 2):
                x = col * 8 + shift
                c = rng.choice((P["br1"], P["br2"], P["br2"]))
                rect(img, x, row * 4, 7, 3, c)
                hline(img, x, x + 6, row * 4, shade(c, 10))
        return img
    if name == "Slates":  # a roof behind, in shadow
        slates(img, rng)
        for y in range(8):
            for x in range(8):
                c = img.getpixel((x, y))
                img.putpixel((x, y), shade(c[:3], -14) + (255,))
        return img
    if name == "Render":  # painted stucco, cracked and stained
        rect(img, 0, 0, 8, 8, P["render2"])
        speckle(img, rng, 6, [P["render"], P["render3"]])
        if variant == 1:
            line(img, 1, 0, 4, 5, P["render3"])
        if variant == 2:
            vline(img, rng.randrange(8), 3, 7, P["render3"])  # rain streak
        return img
    raise ValueError(name)


def make_tiles():
    for mask in range(16):
        for v in range(4):
            save(ground_tile(mask, v), TILES, "Ground_%02d_%d" % (mask, v))
    save(slope_tile(True), TILES, "SlopeUp")
    save(slope_tile(False), TILES, "SlopeDown")
    for kind in ("Left", "Middle", "Right", "Single"):
        save(gutter(kind), TILES, "Gutter_" + kind)
    for name in ("Brick", "Slates", "Render"):
        for v in range(3):
            save(wallpaper(name, v), TILES, "%s_Tile%d" % (name, v))


# --- Soft blocks -----------------------------------------------------------------------

def cardboard(img, x, y, w, h, rng, flap=False, label=False):
    bx(img, x, y, w, h, P["card2"], P["card3"], P["card1"])
    vline(img, x + w // 2, y + 1, y + min(3, h - 2), P["tape"])
    hline(img, x + 1, x + w - 2, y + 1, mix(P["card3"], P["rim"], 0.4))  # sunset on top
    if flap:
        hline(img, x + 1, x + w // 2 - 1, y - 1, P["card3"])
        px(img, x, y - 1, OUT)
    if label and w >= 6 and h >= 5:
        lx = x + 1 + rng.randrange(max(1, w - 5))
        for i in range(rng.randrange(2, 4)):
            px(img, lx + i, y + h - 3, P["marker"])


def make_soft_blocks():
    for v in range(3):
        rng = random.Random(STYLE["seed"] + 500 + v)
        img = new(8, 8)
        if v == 0:
            cardboard(img, 0, 0, 8, 8, rng, label=True)
        elif v == 1:
            cardboard(img, 0, 4, 8, 4, rng)
            cardboard(img, 1, 0, 7, 4, rng)
            rect(img, 0, 0, 1, 4, OUT)
        else:
            cardboard(img, 0, 1, 8, 7, rng, flap=True, label=True)
        save(img, SOFT, "Boxes_%d" % (v + 1))


# --- Hazards -----------------------------------------------------------------------------

def hot_vent(variant):
    """A chimney vent cap glowing hot, with heat rising off it. Drawn sitting
    on the bottom edge."""
    img = new(8, 8)
    bx(img, 0, 3, 8, 5, P["m2"], P["m3"], P["m1"])
    for x in (2, 4, 6):
        vline(img, x, 4, 6, P["heat"])
        px(img, x, 5, P["heat2"])
    hline(img, 1, 6, 2, P["m3"])  # cap
    for x, y in ((1, 1), (5, 0), (3, 1)) if variant == 0 else ((2, 0), (6, 1), (4, 1)):
        px(img, x, y, (255, 160, 90, 170))  # shimmering heat
    return img


def sparking_wire(variant):
    """A frayed cable stapled along a surface, its bare end spitting sparks.
    Drawn along the bottom edge; the game turns it for walls and ceilings."""
    img = new(8, 8)
    hline(img, 0, 7, 7, P["wire"])
    hline(img, 0, 5, 6, P["insulation"])
    px(img, 2, 7, P["m3"])  # staple
    end = 5 if variant == 0 else 3
    for x, y in ((end + 1, 5), (end + 2, 4)):  # bare copper strands
        px(img, x, y, P["pot3"])
    sparks = [(6, 2), (7, 4), (5, 1), (4, 3)] if variant == 0 else [(4, 1), (2, 3), (5, 2), (3, 0)]
    for i, (x, y) in enumerate(sparks):
        px(img, x, y, P["spark"] if i % 2 == 0 else P["spark2"])
    return img


def make_hazards():
    for v in range(2):
        save(hot_vent(v), HAZARDS, "HotVent_%d" % (v + 1))
        save(sparking_wire(v), HAZARDS, "Wires_%d" % (v + 1))


# --- Mechanics ---------------------------------------------------------------------------

def crumble_tile():
    """A loose patch of roof: cracked slates over rotten battens. It looks
    solid but gives way a moment after the cat lands on it."""
    rng = random.Random(STYLE["seed"] + 700)
    img = new(8, 8)
    slates(img, rng)
    hline(img, 0, 7, 0, P["rim"])
    hline(img, 0, 7, 1, P["sl3"])
    for x, y in ((1, 2), (2, 3), (2, 4), (5, 2), (6, 3), (4, 5), (5, 6)):  # cracks
        px(img, x, y, OUT)
    vline(img, 0, 0, 7, OUT)
    vline(img, 7, 0, 7, OUT)
    hline(img, 0, 7, 7, P["twig"])  # rotten batten showing underneath
    return img


def leaf():
    img = new(3, 2)
    px(img, 0, 0, P["leaf"])
    px(img, 1, 0, P["leaf"])
    px(img, 1, 1, P["leaf2"])
    px(img, 2, 1, P["leaf2"])
    return img


def streak():
    """A wind streak (see-through white), stretched by the game."""
    img = new(6, 1)
    for x in range(6):
        img.putpixel((x, 0), (255, 240, 230, 60 + x * 25))
    return img


def make_mechanics():
    save(crumble_tile(), MECHANICS, "Crumble")
    save(leaf(), MECHANICS, "Leaf")
    save(streak(), MECHANICS, "Streak")


# --- Props -------------------------------------------------------------------------------

def chimney_stack():
    """A brick chimney stack with three pots, lit on its left edge."""
    rng = random.Random(STYLE["seed"] + 51)
    img = new(24, 34)
    for y in range(8, 34):
        for x in range(1, 23):
            c = P["mortar"] if (y % 3 == 0 or (x + (y // 3) * 2) % 6 == 0) else rng.choice((P["br1"], P["br2"]))
            px(img, x, y, c)
    vline(img, 1, 8, 33, P["rim"])  # sunset on the side
    vline(img, 0, 8, 33, OUT)
    vline(img, 23, 8, 33, OUT)
    bx(img, 0, 7, 24, 3, P["br3"], P["rim"])  # oversailing course at the top
    for x in (3, 10, 17):  # pots
        bx(img, x, 0, 5, 8, P["pot2"], P["pot3"], P["pot1"])
        hline(img, x, x + 4, 0, OUT)
        px(img, x + 1, 1, P["rim2"])
    return img


def chimney_pot():
    img = new(6, 10)
    bx(img, 0, 1, 6, 9, P["pot2"], P["pot3"], P["pot1"])
    hline(img, 0, 5, 0, OUT)
    px(img, 1, 2, P["rim2"])
    return img


def aerial():
    """An old TV aerial on a pole with a bracket at the bottom."""
    img = new(18, 26)
    vline(img, 9, 4, 25, P["m3"])
    hline(img, 1, 16, 6, P["m3"])  # boom
    for x in range(2, 17, 3):  # elements
        vline(img, x, 3, 9, P["m4"])
    px(img, 9, 4, P["rim2"])
    rect(img, 7, 22, 5, 2, P["m2"])  # bracket
    return img


def satellite_dish():
    img = new(12, 12)
    ellipse(img, 0, 0, 10, 10, P["m4"], OUT)
    ellipse(img, 2, 2, 6, 6, P["m3"])
    px(img, 2, 2, P["rim2"])
    line(img, 5, 5, 10, 2, P["m2"])  # arm to the LNB
    px(img, 10, 1, P["m1"])
    vline(img, 6, 9, 11, P["m2"])  # mount
    return img


def pigeon(pecking):
    img = new(8, 7)
    body = (1, 2, 6, 4)
    ellipse(img, *body, P["pg2"])
    hline(img, 2, 5, 2, P["pg3"])
    hline(img, 5, 7, 3, P["pg1"])  # tail
    if pecking:
        rect(img, 0, 4, 3, 2, P["pg2"])  # head down
        px(img, 0, 5, P["pg_feet"])
        px(img, 2, 3, P["pg_neck"])
    else:
        rect(img, 0, 0, 3, 3, P["pg2"])  # head up
        px(img, 1, 1, OUT)  # eye
        px(img, 0, 2, P["pg_feet"])  # beak
        vline(img, 2, 2, 3, P["pg_neck"])
    px(img, 3, 6, P["pg_feet"])
    px(img, 5, 6, P["pg_feet"])
    return img


def nest():
    rng = random.Random(STYLE["seed"] + 52)
    img = new(12, 5)
    ellipse(img, 0, 1, 12, 5, P["twig"])
    for _ in range(10):
        x, y = rng.randrange(12), rng.randrange(1, 5)
        if img.getpixel((x, y))[3]:
            px(img, x, y, shade(P["twig"], rng.choice((-20, 20))))
    for x in (4, 7):
        ellipse(img, x, 0, 3, 3, P["egg"])
    return img


def dormer():
    """A dormer window with a little gabled slate roof; its window is lit."""
    rng = random.Random(STYLE["seed"] + 53)
    img = new(24, 26)
    for i in range(12):  # gable roof
        hline(img, 12 - i - 1, 12 + i, i, P["sl2"])
        px(img, 12 - i - 1, i, P["rim2"])
        px(img, 12 + i, i, P["sl1"])
    bx(img, 2, 12, 20, 14, P["render2"], P["render"], P["render3"])
    bx(img, 6, 14, 12, 10, P["window"], None, None)
    vline(img, 12, 15, 22, OUT)
    hline(img, 7, 16, 19, OUT)
    rect(img, 8, 16, 3, 2, (255, 232, 170))
    hline(img, 4, 19, 25, P["m3"])  # sill
    speckle(img, rng, 6, [P["render3"]], (3, 13, 18, 12))
    return img


def skylight():
    img = new(18, 6)
    bx(img, 0, 0, 18, 6, P["m3"], P["m4"], P["m2"])
    rect(img, 2, 1, 14, 4, P["glass"])
    for i in range(4):  # sunset reflected
        px(img, 4 + i * 2, 1 + i % 3, P["glass_sky"])
    vline(img, 9, 1, 4, P["m2"])
    return img


def roof_hatch():
    img = new(14, 6)
    bx(img, 0, 1, 14, 5, P["m2"], P["m3"], P["m1"])
    hline(img, 1, 12, 1, P["rim"])
    rect(img, 6, 0, 2, 1, P["m3"])  # handle
    return img


def downpipe():
    img = new(4, 32)
    rect(img, 1, 0, 2, 32, P["m2"])
    vline(img, 1, 0, 31, P["m3"])
    vline(img, 0, 0, 31, OUT)
    vline(img, 3, 0, 31, OUT)
    for y in (6, 18, 30):
        hline(img, 0, 3, y, P["m1"])
    return img


def make_props():
    props = {
        "ChimneyStack": chimney_stack(),
        "ChimneyPot": chimney_pot(),
        "Aerial": aerial(),
        "SatelliteDish": satellite_dish(),
        "Pigeon": pigeon(False),
        "PigeonPecking": pigeon(True),
        "Nest": nest(),
        "Dormer": dormer(),
        "Skylight": skylight(),
        "RoofHatch": roof_hatch(),
        "Downpipe": downpipe(),
        "WindowGlow": glow(36, 28, P["window"], 60),
    }
    for name, img in props.items():
        save(img, PROPS, name)


# --- Background layers ---------------------------------------------------------------

def make_sky():
    rng = random.Random(STYLE["seed"] + 20)
    img = new(320, 180)
    for y in range(180):  # purple overhead, through pink, to orange at the horizon
        t = y / 179.0
        for x in range(320):
            d = ((x + 2 * y) % 4) / 4.0 * 0.08
            tt = min(1.0, t + d)
            c = mix(P["sky_top"], P["sky_mid"], tt / 0.6) if tt < 0.6 else mix(P["sky_mid"], P["sky_bottom"], (tt - 0.6) / 0.4)
            px(img, x, y, c)
    paste(img, glow(110, 80, P["sun"], 130, falloff=1.3), 150, 110)
    ellipse(img, 192, 138, 26, 26, P["sun"])
    for _ in range(8):  # long sunset cloud bands, dark underneath
        cx, cy = rng.randrange(320), rng.randrange(20, 120)
        length = rng.randrange(40, 100)
        for i in range(length):
            x = (cx + i) % 320
            if min(i, length - i) > 4 or (x + cy) % 2 == 0:
                px(img, x, cy, P["cloud"])
                px(img, x, cy + 1, P["cloud_dark"])
    save(img, BACKGROUNDS, "Sky")


def make_far():
    """Distant city: blocks, a church spire and a gasholder in soft purple,
    with a few lit windows."""
    rng = random.Random(STYLE["seed"] + 21)
    img = new(320, 240)
    x = 0
    while x < 320:
        w = rng.randrange(14, 34)
        if 320 - (x + w) < 14:
            w = 320 - x
        top = rng.randrange(120, 190)
        rect(img, x, top, w, 240 - top, P["far"] if (x // 7) % 2 else P["far2"])
        for wy in range(top + 4, 236, 6):
            for wx in range(x + 2, x + w - 2, 4):
                if rng.random() < STYLE["lit_windows"]:
                    px(img, wx, wy, P["window"])
        x += w
    for i in range(40):  # church spire
        hline(img, 240 - i // 5, 240 + i // 5, 80 + i, P["far2"])
    rect(img, 234, 120, 13, 120, P["far2"])
    for y in range(150, 200, 8):  # gasholder frame
        hline(img, 40, 80, y, P["far2"])
    for xx in range(40, 81, 8):
        vline(img, xx, 146, 200, P["far2"])
    save(img, BACKGROUNDS, "Far")


def make_mid():
    """Nearer terraced roofs: gables, chimneys and aerials, dark against the
    sky, their top edges lit by the sunset."""
    rng = random.Random(STYLE["seed"] + 22)
    img = new(320, 300)
    x = 0
    while x < 320:
        w = rng.randrange(30, 56)
        if 320 - (x + w) < 30:
            w = 320 - x
        eaves = rng.randrange(210, 240)
        peak = eaves - w // 3
        for xx in range(x, x + w):
            t = abs((xx - x) - w / 2) / (w / 2)
            top = int(peak + (eaves - peak) * t)
            vline(img, xx, top, 299, P["mid"] if xx % 9 else P["mid2"])
            px(img, xx, top, P["rim"])
        if rng.random() < 0.8:  # chimney with pots
            cx = x + rng.randrange(4, w - 10)
            ctop = peak - 14
            rect(img, cx, ctop, 7, 20, P["mid2"])
            hline(img, cx, cx + 6, ctop, P["rim"])
            for px_ in (cx + 1, cx + 4):
                rect(img, px_, ctop - 3, 2, 3, P["mid2"])
        if rng.random() < 0.5:  # aerial
            ax = x + rng.randrange(6, w - 6)
            vline(img, ax, peak - 22, peak, P["mid2"])
            hline(img, ax - 4, ax + 4, peak - 20, P["mid2"])
        x += w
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
    print("Rooftop art written to assets/tilesets/rooftop and assets/backgrounds/rooftop")
