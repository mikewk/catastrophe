#!/usr/bin/env python3
"""Generates the Barn zone's art: timber ground tiles, rafter platforms, red
and honey plank walls, cardboard soft blocks, barbed wire hazards, the hay
bale and hoist art, props and the parallax background layers.

    python3 tools/art/barn_art.py          (needs Pillow: pip install pillow)

then rebuild the tileset and re-bake rooms that use it:

    godot --headless --import
    godot --headless --script res://tools/build_zone_tileset.gd -- barn
    godot --headless res://tools/bake_room.tscn -- test_barn

Like the other zones, everything is drawn at half size (8x8 tiles) and shown
at 2x. The look is set by STYLE and PALETTE: a working farm at golden hour,
warm wood, barn red and straw, sunbeams through the planks and sunlit fields
through the open doors. Drawing is seeded, so a rerun with the same settings
gives the same pixels.

Output:
  assets/tilesets/barn/Tiles/       8x8 tiles, one PNG per tile (the tileset)
  assets/tilesets/barn/Props/       decorations, named for decor files
  assets/tilesets/barn/SoftBlocks/  cardboard boxes (Dig breaks them)
  assets/tilesets/barn/Hazards/     barbed wire, drawn pointing up
  assets/tilesets/barn/Mechanics/   hay bale, hoist platforms, rope and pulley
  assets/backgrounds/barn/          Sky, Far and Mid parallax layers
"""

import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from pixelkit import (CLEAR, block, ellipse, glow, hline, line, mix, new, ordered_gradient,  # noqa: E402
                      paste, px, rect, save, shade, speckle, vline)

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
ZONE = os.path.join(ROOT, "assets/tilesets/barn")
TILES = os.path.join(ZONE, "Tiles")
PROPS = os.path.join(ZONE, "Props")
SOFT = os.path.join(ZONE, "SoftBlocks")
HAZARDS = os.path.join(ZONE, "Hazards")
MECHANICS = os.path.join(ZONE, "Mechanics")
BACKGROUNDS = os.path.join(ROOT, "assets/backgrounds/barn")

STYLE = {
    "seed": 31,
    # Chance of straw on a top surface pixel.
    "straw": 0.5,
    # Strength (alpha, 0-255) of the sunbeams (drawn additively: how much they
    # lighten what's behind them) and of lantern light.
    "sunbeam_alpha": 80,
    "lantern_glow": 70,
}

PALETTE = {
    "outline": (40, 24, 16),
    # Honey-coloured timber.
    "h1": (86, 54, 30), "h2": (118, 78, 42), "h3": (152, 106, 58), "h4": (186, 136, 78),
    "h5": (216, 172, 108),
    # Barn red paint.
    "r1": (88, 30, 26), "r2": (118, 42, 34), "r3": (146, 56, 42), "r4": (174, 78, 56),
    # Straw and hay.
    "s1": (146, 108, 38), "s2": (188, 146, 58), "s3": (222, 186, 92), "s4": (244, 218, 146),
    # Earth.
    "e1": (68, 44, 28), "e2": (92, 62, 38),
    # Metal (warm greys).
    "m1": (58, 52, 48), "m2": (86, 78, 70), "m3": (120, 110, 98), "m4": (160, 150, 134),
    # Golden light.
    "sun": (255, 214, 130), "sun_hot": (255, 240, 196),
    # Cardboard.
    "card1": (110, 82, 52), "card2": (142, 108, 70), "card3": (172, 134, 90),
    "tape": (198, 176, 128), "marker": (60, 40, 30),
    # Animals.
    "horse1": (92, 52, 30), "horse2": (122, 72, 40), "horse3": (152, 96, 56),
    "white": (236, 226, 206), "cream": (226, 212, 180), "cream2": (196, 180, 148),
    "dark": (52, 38, 32), "pink": (214, 150, 130), "comb": (196, 52, 40),
    # Sky and fields (golden hour), furthest first.
    "sky_top": (232, 168, 112), "sky_bottom": (255, 216, 150), "cloud": (255, 234, 196),
    "hill_far": (212, 150, 96), "hill_far2": (196, 136, 86),
    "hill": (174, 126, 70), "hill2": (152, 108, 58), "trees": (116, 84, 48),
    "field": (206, 160, 76), "field2": (184, 140, 64), "fence": (110, 70, 40),
}
P = PALETTE
OUT = P["outline"]


def bx(img, x, y, w, h, fill, light=None, dark=None):
    block(img, x, y, w, h, fill, light, dark, OUT)


# --- Tiles ---------------------------------------------------------------------------

UP, RIGHT, DOWN, LEFT = 1, 2, 4, 8


def ground_tile(mask, variant):
    """Heavy timber: horizontal boards with dark gaps and the odd nail, straw
    strewn along the top, a thick beam along the bottom."""
    rng = random.Random(STYLE["seed"] * 1000 + mask * 10 + variant)
    img = new(8, 8)
    for i, y in enumerate((0, 4)):
        c = (P["h2"], P["h3"], P["h2"])[(variant + i) % 3]
        rect(img, 0, y, 8, 3, c)
        hline(img, 0, 7, y, shade(c, 12))
        hline(img, 0, 7, y + 3, P["h1"])  # gap between boards
    speckle(img, rng, 4, [P["h1"], shade(P["h3"], 8)])
    if variant == 1:
        px(img, rng.randrange(1, 7), 1, P["m3"])  # nail head
    if variant == 2:
        px(img, rng.randrange(1, 7), 5, P["h1"])  # knot
        px(img, rng.randrange(1, 7), 6, P["h1"])
    if variant == 3:
        x = rng.randrange(2, 6)
        for y in range(4, 7):  # split in the board
            px(img, x, y, P["h1"])
            x += rng.choice((-1, 1))
    if mask & LEFT:
        vline(img, 0, 0, 7, OUT)
        vline(img, 1, 0, 7, P["h1"])
    if mask & RIGHT:
        vline(img, 7, 0, 7, OUT)
        vline(img, 6, 0, 7, P["h1"])
    if mask & DOWN:
        hline(img, 0, 7, 7, OUT)
        hline(img, 0, 7, 6, P["h1"])
    if mask & UP:
        hline(img, 0, 7, 0, P["h4"])
        hline(img, 0, 7, 1, P["h3"])
        for x in range(8):  # straw lying on top, some stalks poking up
            if rng.random() < STYLE["straw"]:
                px(img, x, 0, rng.choice((P["s2"], P["s3"])))
            if rng.random() < STYLE["straw"] * 0.4:
                px(img, x, 1, P["s2"])
        if mask & LEFT:
            px(img, 0, 0, OUT)
            px(img, 0, 1, OUT)
        if mask & RIGHT:
            px(img, 7, 0, OUT)
            px(img, 7, 1, OUT)
    return img


def beam(kind):
    """A squared rafter: the top two pixels are the one-way collision, with a
    knee brace angling down to the wall at each end."""
    img = new(8, 8)
    hline(img, 0, 7, 0, P["h5"])
    hline(img, 0, 7, 1, P["h4"])
    hline(img, 0, 7, 2, P["h3"])
    hline(img, 0, 7, 3, P["h2"])
    hline(img, 0, 7, 4, OUT)
    px(img, 5, 2, P["h2"])  # grain
    left = kind in ("Left", "Single")
    right = kind in ("Right", "Single")
    if left:
        vline(img, 0, 0, 4, OUT)
        for i in range(3):  # knee brace
            px(img, 1 + i, 7 - i, P["h3"])
            px(img, 1 + i, 6 - i, P["h4"])
        px(img, 0, 7, OUT)
    if right:
        vline(img, 7, 0, 4, OUT)
        for i in range(3):
            px(img, 6 - i, 7 - i, P["h3"])
            px(img, 6 - i, 6 - i, P["h4"])
        px(img, 7, 7, OUT)
    if not left and not right:
        px(img, 3, 1, P["h2"])  # wooden peg
        px(img, 3, 2, P["h1"])
    return img


def wallpaper(name, variant):
    rng = random.Random(STYLE["seed"] * 77 + sum(map(ord, name)) + variant)
    img = new(8, 8)
    if name == "RedPlanks":
        for i in range(2):
            c = (P["r2"], P["r3"], P["r2"])[(variant + i) % 3]
            rect(img, i * 4, 0, 4, 8, c)
            vline(img, i * 4, 0, 7, P["r1"])  # gap between boards
            vline(img, i * 4 + 1, 0, 7, shade(c, 10))
        for _ in range(2):  # paint worn through to the wood
            if rng.random() < 0.6:
                x, y = rng.randrange(1, 8), rng.randrange(8)
                px(img, x, y, P["h2"])
        return img
    if name == "HoneyPlanks":
        for i in range(2):
            c = (P["h3"], P["h2"], P["h3"])[(variant + i) % 3]
            c = shade(c, -14)  # back walls are a little darker than the play area
            rect(img, i * 4, 0, 4, 8, c)
            vline(img, i * 4, 0, 7, P["h1"])
            vline(img, i * 4 + 1, 0, 7, shade(c, 10))
        speckle(img, rng, 3, [P["h1"]])
        if variant == 1:  # a faint chink of light between two boards
            px(img, 4, 3, P["h4"])
        return img
    raise ValueError(name)


def make_tiles():
    for mask in range(16):
        for v in range(4):
            save(ground_tile(mask, v), TILES, "Ground_%02d_%d" % (mask, v))
    for kind in ("Left", "Middle", "Right", "Single"):
        save(beam(kind), TILES, "Beam_" + kind)
    for name in ("RedPlanks", "HoneyPlanks"):
        for v in range(3):
            save(wallpaper(name, v), TILES, "%s_Tile%d" % (name, v))


# --- Soft blocks -----------------------------------------------------------------------

def cardboard(img, x, y, w, h, rng, flap=False, label=False):
    bx(img, x, y, w, h, P["card2"], P["card3"], P["card1"])
    vline(img, x + w // 2, y + 1, y + min(3, h - 2), P["tape"])
    if flap:
        hline(img, x + 1, x + w // 2 - 1, y - 1, P["card3"])
        px(img, x, y - 1, OUT)
    if label and w >= 6 and h >= 5:  # "EGGS", "FEED"... in marker
        lx = x + 1 + rng.randrange(max(1, w - 5))
        for i in range(rng.randrange(2, 4)):
            px(img, lx + i, y + h - 3, P["marker"])
    if rng.random() < 0.5:
        px(img, x + 1 + rng.randrange(max(1, w - 2)), y + 1, P["s3"])  # straw on top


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

def barbed_wire(variant):
    """Concertina barbed wire: loops of wire with bright barbs, drawn
    standing up from the bottom edge. The game turns it to face away from
    walls and ceilings."""
    img = new(8, 8)
    wire, barb = P["m2"], P["m4"]
    hline(img, 0, 7, 7, P["m1"])  # the strand along the surface
    shift = 0 if variant == 0 else 2
    for cx in (shift - 4, shift, shift + 4, shift + 8):
        ellipse(img, cx, 1, 5, 7, CLEAR, wire)
    for cx in (shift - 2, shift + 2, shift + 6):  # barbs: little bright crosses on top
        for dx, dy in ((0, 0), (-1, -1), (1, -1), (-1, 1), (1, 1)):
            x, y = cx + dx, 1 + dy
            if 0 <= x < 8 and 0 <= y < 8:
                px(img, x, max(0, y), barb)
    return img


def make_hazards():
    for v in range(2):
        save(barbed_wire(v), HAZARDS, "BarbedWire_%d" % (v + 1))


# --- Mechanics ---------------------------------------------------------------------------

def hay_bale():
    """A square hay bale, two cells by two (16x16 here), with two twine bands
    and straw ends sticking out."""
    rng = random.Random(STYLE["seed"] + 700)
    img = new(16, 16)
    bx(img, 0, 1, 16, 15, P["s2"], P["s3"], P["s1"])
    for _ in range(40):  # straw texture: short strokes
        x, y = rng.randrange(1, 15), rng.randrange(2, 15)
        c = rng.choice((P["s1"], P["s3"], P["s4"]))
        px(img, x, y, c)
        if rng.random() < 0.5:
            px(img, x + 1, y, c)
    for x in (4, 11):  # twine
        vline(img, x, 1, 15, P["h2"])
    for x in range(1, 15, 3):  # straw poking out of the top
        px(img, x, 0, P["s3"])
    return img


def strapped_bales():
    """Two hay bales stacked and strapped together with orange ratchet straps
    (2 cells by 4, 16x32 here): too heavy to push, and twice the weight of a
    bale on a hoist."""
    img = new(16, 32)
    bale = hay_bale()
    paste(img, bale, 0, 0)
    paste(img, bale, 0, 16)
    strap, strap_dark = (214, 112, 40), (160, 76, 28)
    for x in (2, 12):  # straps running round both bales
        vline(img, x, 0, 31, strap)
        vline(img, x + 1, 0, 31, strap_dark)
    for y in (8, 24):  # buckles
        rect(img, 1, y, 4, 3, P["m3"])
        rect(img, 11, y, 4, 3, P["m3"])
        px(img, 2, y + 1, P["m4"])
        px(img, 12, y + 1, P["m4"])
    hline(img, 0, 15, 0, strap)  # over the top
    return img


def hoist_tile(kind):
    """A hoist platform: a slatted pallet hung from a rope bridle. Its top
    two pixels are the one-way collision."""
    img = new(8, 8)
    hline(img, 0, 7, 0, P["h4"])
    hline(img, 0, 7, 1, P["h3"])
    hline(img, 0, 7, 2, OUT)
    hline(img, 0, 7, 3, P["h2"])
    hline(img, 0, 7, 4, OUT)
    for x in (2, 6):
        vline(img, x, 0, 1, P["h2"])  # slat gaps
    left = kind in ("Left", "Single")
    right = kind in ("Right", "Single")
    if left:
        vline(img, 0, 0, 4, OUT)
    if right:
        vline(img, 7, 0, 4, OUT)
    return img


def rope():
    img = new(2, 8)
    for y in range(8):
        px(img, 0, y, P["s2"] if y % 4 < 2 else P["s1"])
        px(img, 1, y, P["s1"] if y % 4 < 2 else P["s3"])
    return img


def pulley():
    img = new(10, 8)
    bx(img, 1, 0, 8, 2, P["h3"], P["h4"])  # wooden block on the beam
    vline(img, 2, 2, 4, P["m2"])
    vline(img, 7, 2, 4, P["m2"])
    ellipse(img, 2, 2, 6, 6, P["m3"], OUT)
    px(img, 4, 4, P["m4"])
    hline(img, 3, 6, 2, P["s2"])  # rope over the wheel
    return img


def make_mechanics():
    save(hay_bale(), MECHANICS, "HayBale")
    save(strapped_bales(), MECHANICS, "StrappedBales")
    for kind in ("Left", "Middle", "Right", "Single"):
        save(hoist_tile(kind), MECHANICS, "Hoist_" + kind)
    save(rope(), MECHANICS, "Rope")
    save(pulley(), MECHANICS, "Pulley")


# --- Props -------------------------------------------------------------------------------

def stall():
    """A stall front: a half door with an X brace between two posts."""
    img = new(26, 22)
    for x in (0, 23):
        bx(img, x, 0, 3, 22, P["h2"], P["h3"], P["h1"])
    bx(img, 3, 8, 20, 14, P["r2"], P["r3"], P["r1"])  # the half door
    for x in range(4, 22, 4):
        vline(img, x, 9, 20, P["r1"])
    line(img, 4, 9, 21, 20, P["white"])  # white X brace
    line(img, 21, 9, 4, 20, P["white"])
    hline(img, 3, 22, 8, P["white"])
    rect(img, 18, 13, 2, 2, P["m2"])  # latch
    hline(img, 0, 25, 0, P["h3"])  # lintel
    return img


def horse_head():
    """A horse looking out over a stall door: head and neck (put it on the
    door's cell, nudged up)."""
    img = new(16, 16)
    c1, c2, c3 = P["horse1"], P["horse2"], P["horse3"]
    rect(img, 6, 7, 7, 9, c2)  # neck
    vline(img, 6, 7, 15, c1)
    for y in range(4, 15, 2):  # mane
        px(img, 12, y, P["dark"])
        px(img, 13, y + 1, P["dark"])
    rect(img, 1, 2, 11, 7, c2)  # head, facing left
    rect(img, 0, 5, 5, 5, c3)  # muzzle
    hline(img, 1, 4, 9, c1)
    px(img, 1, 6, P["dark"])  # nostril
    rect(img, 7, 3, 2, 2, P["dark"])  # eye
    px(img, 7, 3, P["white"])
    vline(img, 4, 2, 6, P["white"])  # blaze
    px(img, 3, 6, P["white"])
    rect(img, 9, 0, 2, 3, c2)  # ears
    px(img, 11, 0, c1)
    hline(img, 1, 11, 2, c3)
    return img


def cow():
    img = new(30, 20)
    body = P["white"]
    patch = (98, 62, 40)
    rect(img, 6, 3, 20, 10, body)  # body
    hline(img, 6, 25, 3, shade(body, 10))
    for x, y, w, h in ((9, 4, 6, 5), (18, 7, 5, 4), (22, 3, 4, 3)):
        rect(img, x, y, w, h, patch)
    for x in (8, 12, 20, 24):  # legs
        rect(img, x, 13, 2, 6, body)
        px(img, x, 19, P["dark"])
        px(img, x + 1, 19, P["dark"])
    rect(img, 0, 2, 7, 6, patch)  # head, facing left
    rect(img, 0, 5, 3, 3, P["pink"])  # muzzle
    px(img, 3, 3, P["dark"])
    hline(img, 3, 6, 0, P["cream2"])  # horns
    px(img, 2, 1, P["cream2"])
    rect(img, 15, 12, 4, 2, P["pink"])  # udder
    vline(img, 26, 4, 10, patch)  # tail
    px(img, 27, 11, P["dark"])
    return img


def sheep():
    rng = random.Random(STYLE["seed"] + 51)
    img = new(15, 12)
    ellipse(img, 2, 0, 13, 9, P["cream"])
    for _ in range(12):  # woolly bumps
        px(img, rng.randrange(3, 14), rng.randrange(1, 8), P["cream2"])
    rect(img, 0, 2, 4, 4, P["dark"])  # face, facing left
    px(img, 1, 3, P["white"])
    for x in (4, 11):
        vline(img, x, 8, 11, P["dark"])
    return img


def chicken():
    img = new(7, 8)
    ellipse(img, 1, 2, 6, 5, P["white"])
    rect(img, 0, 1, 3, 3, P["white"])  # head
    px(img, 1, 0, P["comb"])
    px(img, 2, 0, P["comb"])
    px(img, 1, 2, P["dark"])  # eye
    px(img, 0, 3, P["s3"])  # beak
    px(img, 6, 2, P["white"])  # tail
    px(img, 6, 1, P["cream2"])
    vline(img, 3, 7, 7, P["s2"])  # legs
    vline(img, 5, 7, 7, P["s2"])
    return img


def small_bale(rng):
    """A small rectangular bale for decoration, much smaller than the
    pushable ones (10x7 here, against their 16x16)."""
    img = new(10, 7)
    bx(img, 0, 0, 10, 7, P["s2"], P["s3"], P["s1"])
    for _ in range(10):
        px(img, rng.randrange(1, 9), rng.randrange(1, 6), rng.choice((P["s1"], P["s3"])))
    for x in (3, 6):
        vline(img, x, 0, 6, P["h2"])  # twine
    return img


def bale_stack():
    """Small bales stacked two by two: decoration only, and drawn small so it
    isn't mistaken for the bales the cat can push."""
    rng = random.Random(STYLE["seed"] + 54)
    img = new(20, 14)
    for x in (0, 10):
        for y in (7, 0):
            paste(img, small_bale(rng), x, y)
    return img


def loose_hay():
    rng = random.Random(STYLE["seed"] + 52)
    img = new(18, 6)
    for x in range(18):
        h = int(5 - abs(x - 9) * 0.5)
        for y in range(6 - max(1, h), 6):
            px(img, x, y, rng.choice((P["s1"], P["s2"], P["s3"])))
    for _ in range(5):
        x = rng.randrange(2, 16)
        px(img, x, 6 - int(5 - abs(x - 9) * 0.5) - 1, P["s4"])  # stalks
    return img


def lantern():
    """A hanging oil lantern (hang it under a beam); put LanternGlow on the same cell."""
    img = new(5, 10)
    vline(img, 2, 0, 2, P["m1"])  # hook
    hline(img, 1, 3, 3, P["m2"])
    rect(img, 0, 4, 5, 5, P["m2"])
    rect(img, 1, 5, 3, 3, P["sun"])
    px(img, 2, 6, P["sun_hot"])
    hline(img, 0, 4, 9, P["m1"])
    return img


def pitchfork():
    img = new(7, 26)
    line(img, 1, 25, 4, 6, P["h3"])  # handle, leaning
    for x in (3, 5, 7):
        vline(img, x - 1, 0, 5, P["m3"])  # tines
        px(img, x - 1, 0, P["m4"])
    hline(img, 2, 6, 5, P["m3"])
    return img


def tool_hooks():
    """A rail of hooks with a shovel, a rake and a saw."""
    img = new(22, 16)
    bx(img, 0, 0, 22, 3, P["h3"], P["h4"])
    vline(img, 3, 3, 15, P["h3"])  # shovel
    rect(img, 2, 11, 3, 4, P["m3"])
    vline(img, 10, 3, 13, P["h3"])  # rake
    hline(img, 7, 13, 13, P["m2"])
    for x in range(7, 14, 2):
        px(img, x, 14, P["m2"])
    for i in range(6):  # saw
        hline(img, 16, 16 + 4 - i // 2, 4 + i, P["m4"])
    rect(img, 16, 3, 2, 2, P["h2"])
    return img


def feed_sacks():
    img = new(18, 11)
    for x, y, w in ((0, 3, 10), (8, 4, 10), (4, 0, 9)):
        ellipse(img, x, y, w, 7, P["cream"], OUT)
        hline(img, x + 2, x + w - 3, y + 3, P["cream2"])
        px(img, x + w // 2, y + 4, P["r3"])  # printed mark
    return img


def bucket():
    img = new(7, 7)
    bx(img, 0, 2, 7, 5, P["m3"], P["m4"], P["m2"])
    line(img, 0, 2, 3, 0, P["m2"])  # handle
    line(img, 3, 0, 6, 2, P["m2"])
    return img


def milk_churn():
    img = new(8, 12)
    bx(img, 0, 3, 8, 9, P["m4"], shade(P["m4"], 20), P["m3"])
    bx(img, 2, 0, 4, 4, P["m4"], shade(P["m4"], 20))
    hline(img, 1, 6, 6, P["m3"])
    return img


def wheelbarrow():
    img = new(20, 11)
    for i in range(12):  # tray, deeper at the front
        vline(img, 3 + i, 1, 5 + i // 4, P["r3"])
    hline(img, 3, 14, 1, P["r4"])
    line(img, 14, 5, 19, 2, P["h3"])  # handles
    ellipse(img, 0, 5, 6, 6, P["dark"])
    px(img, 2, 7, P["m3"])
    vline(img, 12, 8, 10, P["h2"])  # leg
    rect(img, 5, 0, 6, 2, P["s3"])  # hay in it
    return img


def sunbeam():
    """A slanting beam of golden sunlight with dust motes. The baker draws it
    with additive blending, so it brightens whatever is behind it like real
    light. Its top is centred on the image, so it starts right under a window
    placed in the same cell with the same offset; it slants down to the right
    and fades out to nothing at the bottom."""
    rng = random.Random(STYLE["seed"] + 53)
    h, band, slant = 64, 12, 16
    img = new(band + 2 * slant, h)
    a = STYLE["sunbeam_alpha"]
    for y in range(h):
        x0 = slant + y * slant // h
        fade = 1.0 - y / float(h)
        for i in range(band):
            soft = min(1.0, (min(i, band - 1 - i) + 1) / 3.0)  # soft edges
            img.putpixel((x0 + i, y), P["sun"] + (int(a * soft * fade),))
    for _ in range(14):  # dust motes
        y = rng.randrange(2, h - 8)
        x = slant + y * slant // h + rng.randrange(1, band - 1)
        img.putpixel((x, y), P["sun_hot"] + (int(a * 1.6 * (1.0 - y / float(h))),))
    return img


def barn_window():
    img = new(12, 12)
    bx(img, 0, 0, 12, 12, P["h2"], P["h3"], P["h1"])
    rect(img, 2, 2, 8, 8, P["sun"])
    rect(img, 3, 3, 3, 3, P["sun_hot"])
    vline(img, 5, 1, 10, P["h2"])
    hline(img, 1, 10, 5, P["h2"])
    return img


def make_props():
    props = {
        "Stall": stall(),
        "HorseHead": horse_head(),
        "Cow": cow(),
        "Sheep": sheep(),
        "Chicken": chicken(),
        "BaleStack": bale_stack(),
        "LooseHay": loose_hay(),
        "Lantern": lantern(),
        "LanternGlow": glow(40, 36, P["sun"], STYLE["lantern_glow"]),
        "Pitchfork": pitchfork(),
        "ToolHooks": tool_hooks(),
        "FeedSacks": feed_sacks(),
        "Bucket": bucket(),
        "MilkChurn": milk_churn(),
        "Wheelbarrow": wheelbarrow(),
        "Sunbeam": sunbeam(),
        "BarnWindow": barn_window(),
        "Ladder": barn_ladder(),
    }
    for name, img in props.items():
        save(img, PROPS, name)


def barn_ladder():
    """A wooden ladder (climbable in the game, no stamina)."""
    img = new(7, 32)
    vline(img, 0, 0, 31, P["h2"])
    vline(img, 6, 0, 31, P["h2"])
    vline(img, 1, 0, 31, P["h3"])
    for y in range(2, 32, 5):
        hline(img, 1, 5, y, P["h4"])
    return img


# --- Background layers ---------------------------------------------------------------

def make_sky():
    rng = random.Random(STYLE["seed"] + 20)
    img = new(320, 180)
    ordered_gradient(img, P["sky_top"], P["sky_bottom"])
    paste(img, glow(90, 90, P["sun_hot"], 120, falloff=1.4), 200, 70)  # low sun
    ellipse(img, 236, 106, 18, 18, P["sun_hot"])
    for _ in range(7):  # long thin clouds lit from below
        cx, cy = rng.randrange(320), rng.randrange(14, 100)
        length = rng.randrange(30, 70)
        for i in range(length):
            x = (cx + i) % 320
            if min(i, length - i) > 3 or (x + cy) % 2 == 0:
                px(img, x, cy, P["cloud"])
            if 6 < i < length - 6:
                px(img, x, cy + 1, shade(P["sky_bottom"], -6))
    save(img, BACKGROUNDS, "Sky")


def hills(img, rng, base, amp, color, color2, period):
    """Rolling hills across the layer, tiling left to right. Returns the
    height of the hilltop at each x."""
    import math
    w = img.width
    phase = rng.random() * 6.28
    tops = []
    for x in range(w):
        t = x / w * 6.283
        h = int(base - amp * (0.6 * math.sin(t * period + phase) + 0.4 * math.sin(t * period * 2 + phase * 2)))
        tops.append(h)
        for y in range(h, img.height):
            px(img, x, y, color if (x // 2 + y // 3) % 7 else color2)
    return tops


def make_far():
    rng = random.Random(STYLE["seed"] + 21)
    img = new(320, 240)
    # Trees and the farmhouse stand on the far hills, drawn before the
    # hills so their bases sink into the grass.
    sky_line = [0] * 320
    probe = new(320, 240)
    sky_line = hills(probe, random.Random(STYLE["seed"] + 99), 150, 18, P["hill_far"], P["hill_far2"], 2)
    for x in range(10, 320, 46):
        y = sky_line[min(319, x + 7)] + 3
        ellipse(img, x, y - 12, 14, 12, P["trees"])
        ellipse(img, x + 8, y - 8, 10, 9, P["trees"])
    ground = max(sky_line[150:185]) + 2
    rect(img, 150, ground - 14, 22, 14, P["hill2"])  # farmhouse
    for i in range(12):
        hline(img, 150 + i, 171 - i, ground - 14 - i // 2 - 1, P["trees"])
    rect(img, 176, ground - 30, 8, 30, P["hill2"])  # silo
    ellipse(img, 176, ground - 34, 8, 8, P["hill2"])
    paste(img, probe, 0, 0)
    hills(img, rng, 190, 14, P["hill"], P["hill2"], 3)
    save(img, BACKGROUNDS, "Far")


def make_mid():
    rng = random.Random(STYLE["seed"] + 22)
    img = new(320, 300)
    for y in range(230, 300):  # wheat field in rows
        for x in range(320):
            c = P["field"] if (y // 3 + (x // 9)) % 2 else P["field2"]
            px(img, x, y, c)
    for x in range(0, 320, 3):  # ears of wheat along the top edge
        vline(img, x, 226 + rng.randrange(0, 3), 230, P["field2"])
    for x in range(0, 320, 40):  # round hay bales out in the field
        if rng.random() < 0.6:
            bx_ = x + rng.randrange(0, 20)
            ellipse(img, bx_, 222, 14, 12, P["s2"], P["s1"])
            ellipse(img, bx_ + 3, 225, 6, 6, P["s3"])
    for x in range(0, 320, 16):  # fence
        rect(img, x, 214, 2, 18, P["fence"])
    hline(img, 0, 319, 218, P["fence"])
    hline(img, 0, 319, 225, P["fence"])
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
    print("Barn art written to assets/tilesets/barn and assets/backgrounds/barn")
