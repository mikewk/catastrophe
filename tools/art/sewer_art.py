#!/usr/bin/env python3
"""Generates the Sewer zone's art: storm-drain concrete tiles, pipe platforms,
back walls, soggy cardboard soft blocks, toxic slime hazards, the water,
sluice gate, valve, steam vent and raft art, props and the parallax
background layers.

    python3 tools/art/sewer_art.py          (needs Pillow: pip install pillow)

then rebuild the tileset and re-bake rooms that use it:

    godot --headless --import
    godot --headless --script res://tools/build_zone_tileset.gd -- sewer
    godot --headless res://tools/bake_room.tscn -- test_sewer

Like the other zones, everything is drawn at half size (8x8 tiles) and shown
at 2x. The look is set by STYLE and PALETTE: a concrete storm drain, cool
blue-greys and murky water, lit by glowing green slime and teal fungi.
Drawing is seeded, so a rerun with the same settings gives the same pixels.

Output:
  assets/tilesets/sewer/Tiles/       8x8 tiles, one PNG per tile (the tileset)
  assets/tilesets/sewer/Props/       decorations, named for decor files
  assets/tilesets/sewer/SoftBlocks/  soggy cardboard boxes (Dig breaks them)
  assets/tilesets/sewer/Hazards/     slime puddles (floors) and slime drips
                                     (walls and ceilings), drawn pointing up
  assets/tilesets/sewer/Mechanics/   water, sluice gate, valve, steam vent, rafts
  assets/backgrounds/sewer/          Back, Far and Mid parallax layers
"""

import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from pixelkit import (CLEAR, block, ellipse, glow, hline, line, mix, new, ordered_gradient,  # noqa: E402
                      paste, px, rect, save, shade, speckle, vline)

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
ZONE = os.path.join(ROOT, "assets/tilesets/sewer")
TILES = os.path.join(ZONE, "Tiles")
PROPS = os.path.join(ZONE, "Props")
SOFT = os.path.join(ZONE, "SoftBlocks")
HAZARDS = os.path.join(ZONE, "Hazards")
MECHANICS = os.path.join(ZONE, "Mechanics")
BACKGROUNDS = os.path.join(ROOT, "assets/backgrounds/sewer")

STYLE = {
    "seed": 23,
    # Chance of slime on a top surface pixel, and of an algae streak on a wall.
    "slime": 0.35,
    "algae": 0.3,
    # Glow strength (alpha, 0-255) around slime and fungi.
    "slime_glow": 60,
    "fungus_glow": 70,
    # Water opacity (alpha, 0-255): the cat shows through a little.
    "water_alpha": 200,
}

PALETTE = {
    "outline": (16, 20, 22),
    # Storm-drain concrete: cool blue-greys.
    "c1": (32, 37, 41), "c2": (44, 50, 54), "c3": (58, 65, 69), "c4": (75, 82, 85),
    "c5": (95, 102, 103), "c6": (120, 127, 126),
    # Algae and moss.
    "moss1": (40, 58, 44), "moss2": (56, 80, 54), "moss3": (80, 106, 66),
    # Toxic slime (glows).
    "slime1": (52, 128, 56), "slime2": (98, 196, 78), "slime3": (186, 255, 132),
    # The ooze dripping from walls and ceilings: purple, with green tips.
    "ooze1": (70, 36, 92), "ooze2": (112, 58, 146), "ooze3": (150, 92, 186),
    # Fungi (glow teal).
    "fungus1": (34, 102, 104), "fungus2": (70, 186, 168), "fungus3": (176, 255, 226),
    "stalk": (150, 156, 136),
    # Water.
    "water_deep": (20, 40, 40), "water": (32, 64, 56), "water_light": (62, 108, 90),
    "foam": (140, 172, 152),
    # Metal and rust.
    "m1": (40, 44, 46), "m2": (58, 62, 64), "m3": (80, 84, 84), "m4": (106, 110, 106),
    "m5": (138, 140, 132),
    "rust1": (84, 50, 34), "rust2": (116, 70, 44), "rust3": (150, 96, 60),
    # Soggy cardboard.
    "card1": (78, 62, 44), "card2": (100, 80, 56), "card3": (122, 98, 70),
    "tape": (140, 128, 100), "damp": (62, 52, 40),
    # Rubbish.
    "cone": (196, 96, 40), "cone_light": (232, 220, 200), "tyre": (30, 32, 34),
    "plastic": (150, 160, 170), "bottle": (60, 100, 70),
    # Daylight through grates.
    "day": (200, 214, 200),
    # Back walls.
    "panel": [(48, 55, 59), (45, 52, 56), (51, 58, 62)], "panel_seam": (34, 40, 44),
    "culvert": (60, 66, 66), "culvert_light": (78, 84, 82), "culvert_dark": (40, 45, 46),
    # Background layers, darkest (furthest) first.
    "back_top": (10, 14, 16), "back_bottom": (18, 26, 26),
    "far": (24, 32, 34), "far_detail": (30, 40, 41),
    "mid": (34, 42, 44), "mid_detail": (44, 54, 55), "mid_light": (56, 66, 66),
}
P = PALETTE
OUT = P["outline"]


def bx(img, x, y, w, h, fill, light=None, dark=None):
    block(img, x, y, w, h, fill, light, dark, OUT)


# --- Tiles ---------------------------------------------------------------------------

UP, RIGHT, DOWN, LEFT = 1, 2, 4, 8


def ground_tile(mask, variant):
    """Poured storm-drain concrete with a seam across it, grit and a dark
    water-line; slimy moss along the top, drip stains underneath."""
    rng = random.Random(STYLE["seed"] * 1000 + mask * 10 + variant)
    img = new(8, 8)
    rect(img, 0, 0, 8, 8, P["c3"])
    hline(img, 0, 7, 5, P["c2"])  # seam between pours
    hline(img, 0, 7, 6, P["c4"])
    speckle(img, rng, 6, [P["c2"], P["c4"]])
    if variant == 1:
        px(img, rng.randrange(1, 7), rng.randrange(1, 4), P["moss1"])
    if variant == 2:
        px(img, rng.randrange(8), 2, P["rust1"])  # bolt hole weeping rust
        px(img, rng.randrange(8), 3, P["c1"])
    if variant == 3:
        x = rng.randrange(2, 6)
        for y in range(0, 8):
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
        hline(img, 0, 7, 6, P["c2"])
        for x in range(1, 7):  # drips forming underneath
            if rng.random() < 0.25:
                px(img, x, 7, P["moss2"])
        if mask & LEFT:
            px(img, 0, 6, OUT)
        if mask & RIGHT:
            px(img, 7, 6, OUT)
    if mask & UP:
        hline(img, 0, 7, 0, P["moss3"])
        hline(img, 0, 7, 1, P["moss2"])
        hline(img, 0, 7, 2, P["c2"])
        for x in range(8):
            if rng.random() < STYLE["slime"] * 0.4:
                px(img, x, 0, P["slime1"])
            if rng.random() < STYLE["slime"] * 0.3:
                px(img, x, 2, P["moss1"])  # slime creeping down
        if mask & LEFT:
            px(img, 0, 0, OUT)
            px(img, 0, 1, OUT)
        if mask & RIGHT:
            px(img, 7, 0, OUT)
            px(img, 7, 1, OUT)
    return img


def pipe_platform(kind):
    """A horizontal pipe to stand on: the pipe is the top four pixels (the
    one-way collision is the top two), flanged caps at the ends."""
    img = new(8, 8)
    hline(img, 0, 7, 0, OUT)
    hline(img, 0, 7, 1, P["m4"])
    hline(img, 0, 7, 2, P["m3"])
    hline(img, 0, 7, 3, P["m2"])
    hline(img, 0, 7, 4, OUT)
    px(img, 3, 3, P["rust2"])
    left = kind in ("Left", "Single")
    right = kind in ("Right", "Single")
    if left:  # flanged end with a bolt, and a drip of slime off the lip
        vline(img, 0, 0, 4, OUT)
        vline(img, 1, 1, 3, P["m5"])
        vline(img, 2, 1, 3, P["m2"])
        px(img, 1, 5, P["slime1"])
    if right:
        vline(img, 7, 0, 4, OUT)
        vline(img, 6, 1, 3, P["m5"])
        vline(img, 5, 1, 3, P["m2"])
    if not left and not right:
        vline(img, 4, 1, 3, P["m2"])  # coupling ring
        px(img, 5, 5, P["slime2"])  # a drip hanging off it
    return img


def wallpaper(name, variant):
    rng = random.Random(STYLE["seed"] * 77 + sum(map(ord, name)) + variant)
    if name == "DrainConcrete":
        img = new(8, 8)
        rect(img, 0, 0, 8, 8, P["panel"][variant % 3])
        hline(img, 0, 7, 7, P["panel_seam"])
        if variant == 0:
            vline(img, 7, 0, 7, P["panel_seam"])
        if variant == 2:  # form-tie hole
            px(img, 3, 3, P["panel_seam"])
        speckle(img, rng, 4, [P["panel_seam"], shade(P["panel"][0], 6)])
        return img
    if name == "MossyConcrete":
        img = new(8, 8)
        rect(img, 0, 0, 8, 8, P["panel"][variant % 3])
        hline(img, 0, 7, 7, P["panel_seam"])
        for _ in range(2):  # algae streaks running down
            if rng.random() < STYLE["algae"] * 2:
                x = rng.randrange(8)
                for y in range(rng.randrange(0, 3), 8):
                    px(img, x, y, P["moss2"] if y % 3 else P["moss3"])
        return img
    if name == "Culvert":  # corrugated steel pipe wall, ribs running down
        img = new(8, 8)
        for x in range(8):
            c = (P["culvert_light"], P["culvert"], P["culvert"], P["culvert_dark"])[x % 4]
            vline(img, x, 0, 7, c)
        if variant == 1:
            for y in range(3, 8):
                px(img, 2, y, P["rust1"] if y % 2 else P["rust2"])
        if variant == 2:
            hline(img, 0, 7, 4, P["culvert_dark"])  # joint between sections
            px(img, 1, 4, P["m4"])
            px(img, 5, 4, P["m4"])
        return img
    raise ValueError(name)


def make_tiles():
    for mask in range(16):
        for v in range(4):
            save(ground_tile(mask, v), TILES, "Ground_%02d_%d" % (mask, v))
    for kind in ("Left", "Middle", "Right", "Single"):
        save(pipe_platform(kind), TILES, "Pipe_" + kind)
    for name in ("DrainConcrete", "MossyConcrete", "Culvert"):
        for v in range(3):
            save(wallpaper(name, v), TILES, "%s_Tile%d" % (name, v))


# --- Soft blocks -----------------------------------------------------------------------

def soggy_box(img, x, y, w, h, rng, sag=False):
    bx(img, x, y, w, h, P["card2"], P["card3"], P["card1"])
    vline(img, x + w // 2, y + 1, y + min(3, h - 2), P["tape"])
    for xx in range(x + 1, x + w - 1):  # damp tide mark along the bottom
        px(img, xx, y + h - 2, P["damp"])
        if rng.random() < 0.4:
            px(img, xx, y + h - 3, P["damp"])
    if sag:  # the top caving in
        hline(img, x + 2, x + w - 3, y + 1, P["card1"])
        px(img, x + w // 2, y + 2, P["card1"])
    if rng.random() < 0.6:
        px(img, x + 1 + rng.randrange(max(1, w - 2)), y + 1, P["moss2"])


def make_soft_blocks():
    for v in range(3):
        rng = random.Random(STYLE["seed"] + 500 + v)
        img = new(8, 8)
        if v == 0:
            soggy_box(img, 0, 0, 8, 8, rng)
        elif v == 1:
            soggy_box(img, 0, 4, 8, 4, rng)
            soggy_box(img, 0, 0, 8, 4, rng, sag=True)
        else:
            soggy_box(img, 0, 1, 8, 7, rng, sag=True)
            px(img, 0, 0, P["card3"])
        save(img, SOFT, "Boxes_%d" % (v + 1))


# --- Hazards -----------------------------------------------------------------------------

def slime_puddle(variant):
    """Glowing toxic slime pooled on the floor, with blobs and bubbles. Drawn
    with its base on the bottom edge."""
    rng = random.Random(STYLE["seed"] + 600 + variant)
    img = new(8, 8)
    hline(img, 0, 7, 7, P["slime1"])
    hline(img, 0, 7, 6, P["slime2"])
    for x, h in ([(1, 2), (4, 3), (6, 1)] if variant == 0 else [(0, 1), (2, 3), (5, 2)]):
        vline(img, x, 6 - h, 6, P["slime2"])
        vline(img, x + 1, 6 - h + 1, 6, P["slime1"])
        px(img, x, 6 - h, P["slime3"])
    px(img, rng.randrange(1, 7), 2, P["slime3"])  # rising bubble
    px(img, 3 if variant == 0 else 6, 7, P["slime3"])
    return img


def slime_drip(variant):
    """Purple ooze seeping out of a wall or hanging from a ceiling in long
    drips with glowing green tips. The game turns it to face away from the
    surface."""
    img = new(8, 8)
    hline(img, 0, 7, 7, P["ooze1"])
    hline(img, 0, 7, 6, P["ooze2"])
    lengths = (4, 2, 5, 3) if variant == 0 else (2, 5, 3, 4)
    for i, n in enumerate(lengths):
        x = 1 + i * 2
        vline(img, x, 6 - n, 6, P["ooze2"])
        px(img, x, 6 - n + 2 if n > 2 else 6, P["ooze3"])  # sheen
        px(img, x, 6 - n, P["slime3"])  # green tip
        if n > 2:
            px(img, x, 6 - n + 1, P["slime2"])
    return img


def make_hazards():
    for v in range(2):
        save(slime_puddle(v), HAZARDS, "Slime_%d" % (v + 1))
        save(slime_drip(v), HAZARDS, "SlimeDrip_%d" % (v + 1))


# --- Mechanics ---------------------------------------------------------------------------

def water_tiles():
    """Murky water: a surface strip with foam and a fill that tiles. Drawn
    see-through so the cat shows a little when it falls in."""
    a = STYLE["water_alpha"]
    top = new(8, 8)
    for y in range(8):
        for x in range(8):
            c = P["water"] if (x + y) % 4 else P["water_deep"]
            top.putpixel((x, y), c + (a,))
    for x in range(8):
        top.putpixel((x, 0), P["foam"] + (a,) if x in (1, 2, 5) else P["water_light"] + (a,))
        if x % 4 == 3:
            top.putpixel((x, 1), P["water_light"] + (a,))
    fill = new(8, 8)
    for y in range(8):
        for x in range(8):
            c = P["water_deep"] if (x + 2 * y) % 5 else P["water"]
            fill.putpixel((x, y), c + (a,))
    return top, fill


def gate_tile(bottom):
    """Steel sluice gate plate, tiled to fill the gate. The bottom row has a
    rubber seal and a lifting lug."""
    img = new(8, 8)
    rect(img, 0, 0, 8, 8, P["m3"])
    vline(img, 0, 0, 7, OUT)
    vline(img, 7, 0, 7, OUT)
    vline(img, 1, 0, 7, P["m4"])
    vline(img, 6, 0, 7, P["m2"])
    hline(img, 1, 6, 3, P["m2"])  # stiffening rib
    px(img, 2, 1, P["m5"])  # rivets
    px(img, 5, 1, P["m5"])
    px(img, 3, 5, P["rust2"])
    if bottom:
        hline(img, 0, 7, 6, P["m1"])
        hline(img, 0, 7, 7, OUT)
        px(img, 3, 5, P["m5"])
        px(img, 4, 5, P["m5"])
    return img


def valve(drain):
    """A valve wheel (the game draws the pipe stub under it and spins the
    wheel). Gate valves are rusty red, drain valves are painted blue, so
    players learn which is which."""
    img = new(12, 12)
    rim = (150, 60, 44) if not drain else (60, 96, 140)
    rim_light = shade(rim, 30)
    ellipse(img, 0, 0, 12, 12, CLEAR, OUT)
    ellipse(img, 1, 1, 10, 10, CLEAR, rim)
    for i in range(3, 8):  # spokes
        px(img, i, i, rim)
        px(img, 8 - (i - 3) + 1 - 1, i, rim)
    hline(img, 2, 9, 5, rim)
    vline(img, 5, 2, 9, rim)
    rect(img, 5, 5, 2, 2, P["m4"])  # hub
    px(img, 3, 1, rim_light)
    px(img, 2, 2, rim_light)
    return img


def vent():
    """Floor grate the steam updraft blows out of (fills one cell)."""
    img = new(8, 8)
    bx(img, 0, 4, 8, 4, P["m2"], P["m3"], P["m1"])
    for x in (2, 4, 6):
        vline(img, x, 5, 6, OUT)
    hline(img, 1, 6, 3, P["m3"])
    return img


def steam_puff(size):
    return glow(size, size, (210, 224, 216), 150, falloff=1.2, steps=3)


def raft(kind):
    """Floating rubbish raft: a pallet lashed onto a barrel. The deck is the
    top two pixels (one-way)."""
    img = new(8, 8)
    hline(img, 0, 7, 0, (138, 110, 76))
    hline(img, 0, 7, 1, (110, 86, 58))
    hline(img, 0, 7, 2, OUT)
    for x in (2, 5):
        px(img, x, 0, (96, 74, 50))
    # Barrel under the deck, half sunk.
    left = kind in ("Left", "Single")
    right = kind in ("Right", "Single")
    if kind != "Middle" or True:
        rect(img, 1, 3, 6, 4, (60, 90, 120))  # blue plastic drum
        hline(img, 1, 6, 4, (86, 120, 150))
        vline(img, 1, 3, 6, OUT)
        vline(img, 6, 3, 6, OUT)
    if left:
        vline(img, 0, 0, 2, OUT)
    if right:
        vline(img, 7, 0, 2, OUT)
    return img


def make_mechanics():
    top, fill = water_tiles()
    save(top, MECHANICS, "WaterTop")
    save(fill, MECHANICS, "Water")
    save(gate_tile(False), MECHANICS, "Gate")
    save(gate_tile(True), MECHANICS, "GateBottom")
    save(valve(False), MECHANICS, "ValveGate")
    save(valve(True), MECHANICS, "ValveDrain")
    save(vent(), MECHANICS, "Vent")
    save(steam_puff(6), MECHANICS, "Steam")
    for kind in ("Left", "Middle", "Right", "Single"):
        save(raft(kind), MECHANICS, "Raft_" + kind)


# --- Props -------------------------------------------------------------------------------

def outfall():
    """A big pipe mouth in the wall (24x24 drawn on the bottom 20) with a
    trickle running out."""
    img = new(24, 24)
    ellipse(img, 0, 0, 20, 20, P["c4"], OUT)
    ellipse(img, 2, 2, 16, 16, P["c2"], OUT)
    ellipse(img, 4, 4, 12, 12, P["c1"])
    for i in range(4):  # algae beard under the lip
        vline(img, 5 + i * 3, 17, 19 + i % 2, P["moss2"])
    rect(img, 8, 15, 4, 2, P["water_light"])  # water spilling over the lip
    for y in range(17, 24):
        px(img, 9 + (y % 2), y, P["water_light"])
        px(img, 10, y, P["foam"] if y % 3 == 0 else P["water_light"])
    return img


def ladder():
    img = new(7, 32)
    vline(img, 0, 0, 31, P["rust2"])
    vline(img, 6, 0, 31, P["rust2"])
    vline(img, 1, 0, 31, P["rust1"])
    for y in range(2, 32, 5):
        hline(img, 1, 5, y, P["rust3"])
        px(img, 3, y + 1, P["rust1"])
    return img


def manhole():
    """A manhole in the ceiling with daylight leaking round the lid; hang it
    from the ceiling (nudge up so its top meets the ceiling)."""
    img = new(16, 6)
    rect(img, 0, 0, 16, 3, P["c2"])
    hline(img, 2, 13, 3, P["day"])
    hline(img, 4, 11, 4, mix(P["day"], P["c3"], 0.5))
    rect(img, 3, 1, 10, 2, P["m2"])
    return img


def light_shaft():
    """Faint daylight falling from a grate or manhole: a tall see-through wedge."""
    img = new(20, 60)
    for y in range(60):
        half = 3 + y * 7 // 60
        for x in range(10 - half, 10 + half):
            a = int(40 * (1 - y / 60.0))
            if (x + y) % 2 == 0 and a > 2:
                img.putpixel((x, y), P["day"] + (a,))
    return img


def grate():
    img = new(20, 6)
    bx(img, 0, 0, 20, 4, P["m2"])
    for x in range(2, 18, 2):
        vline(img, x, 1, 2, P["day"])
    return img


def pipe(length, vertical, rusty):
    c1, c2, c3 = (P["rust1"], P["rust2"], P["rust3"]) if rusty else (P["m2"], P["m3"], P["m4"])
    if vertical:
        img = new(5, length)
        rect(img, 1, 0, 3, length, c2)
        vline(img, 1, 0, length - 1, c3)
        vline(img, 3, 0, length - 1, c1)
        vline(img, 0, 0, length - 1, OUT)
        vline(img, 4, 0, length - 1, OUT)
        for y in range(5, length, 12):
            hline(img, 0, 4, y, c1)
        return img
    img = new(length, 5)
    rect(img, 0, 1, length, 3, c2)
    hline(img, 0, length - 1, 1, c3)
    hline(img, 0, length - 1, 3, c1)
    hline(img, 0, length - 1, 0, OUT)
    hline(img, 0, length - 1, 4, OUT)
    for x in range(5, length, 12):
        vline(img, x, 0, 4, c1)
    return img


def big_pipe():
    """A thick concrete pipe running along the wall (tiles left to right).
    Rounded shading with no hard top edge, and steel straps bolted to the
    wall above and below it, so it reads as part of the wall and not as a
    ledge to stand on."""
    img = new(32, 18)
    shading = [P["c1"], P["c2"], P["c3"], P["c3"], P["c4"], P["c4"], P["c3"], P["c3"],
               P["c3"], P["c2"], P["c2"], P["c1"], P["c1"], P["c1"]]
    for i, c in enumerate(shading):  # rows 2..15: dark at the top and bottom
        hline(img, 0, 31, 2 + i, c)
    for x in (0, 16):  # joints between sections
        vline(img, x, 3, 14, P["c1"])
        vline(img, x + 1, 4, 13, P["c4"])
    for x in (8, 24):  # straps wrapping the pipe, bolted above and below
        vline(img, x, 0, 17, P["m2"])
        vline(img, x + 1, 0, 17, P["m3"])
        px(img, x, 0, P["m4"])
        px(img, x, 17, P["m4"])
    for x in range(3, 30, 6):
        px(img, x, 16, P["moss2"])  # damp dripping off the bottom
    return img


def fungus(large):
    """A clump of glowing mushrooms. Put FungusGlow on the same cell."""
    rng = random.Random(STYLE["seed"] + (61 if large else 60))
    img = new(14, 12) if large else new(8, 7)
    caps = [(1, 4, 4), (5, 0, 6), (9, 3, 5)] if large else [(0, 2, 4), (4, 0, 4)]
    for cx, cy, w in caps:
        stalk_x = cx + w // 2
        vline(img, stalk_x, cy + 2, img.height - 1, P["stalk"])
        ellipse(img, cx, cy, w, 3, P["fungus2"])
        hline(img, cx + 1, cx + w - 2, cy, P["fungus3"])
        px(img, cx, cy + 2, P["fungus1"])
        px(img, cx + w - 1, cy + 2, P["fungus1"])
    for _ in range(3):
        px(img, rng.randrange(img.width), img.height - 1, P["fungus1"])
    return img


def wall_fungus():
    """Shelf fungi growing out of a wall, stacked."""
    img = new(10, 10)
    for i, (x, y, w) in enumerate(((0, 1, 7), (2, 5, 8), (0, 8, 5))):
        hline(img, x, x + w - 1, y, P["fungus2"])
        hline(img, x + 1, x + w - 2, y - 1, P["fungus3"])
        hline(img, x, x + w - 2, y + 1, P["fungus1"])
    return img


def slime_hang():
    """Slime hanging from a ceiling or pipe (decoration only, harmless)."""
    img = new(10, 10)
    hline(img, 0, 9, 0, P["slime1"])
    for x, n in ((1, 6), (4, 3), (6, 9), (8, 4)):
        vline(img, x, 0, n - 1, P["slime2"])
        px(img, x, n - 1, P["slime3"])
        if n > 5:
            px(img, x, n + 1, P["slime2"])  # a drop about to fall
    return img


def slime_pool():
    img = new(18, 3)
    hline(img, 2, 15, 0, P["slime2"])
    hline(img, 0, 17, 1, P["slime1"])
    hline(img, 1, 16, 2, P["slime1"])
    px(img, 6, 0, P["slime3"])
    px(img, 12, 1, P["slime3"])
    return img


def tyre():
    img = new(12, 8)
    ellipse(img, 0, 0, 12, 8, P["tyre"], OUT)
    ellipse(img, 4, 2, 4, 4, P["c1"])
    hline(img, 3, 8, 1, P["m2"])
    return img


def trolley():
    """A shopping trolley on its side, half full of muck."""
    img = new(20, 12)
    m = P["m4"]
    for x in range(0, 16, 3):
        vline(img, x + 2, 2, 9, m)
    for y in (2, 5, 9):
        hline(img, 2, 17, y, m)
    line(img, 17, 2, 19, 0, m)  # handle
    vline(img, 19, 0, 3, m)
    rect(img, 3, 6, 10, 3, P["moss1"])
    for x in (4, 15):
        ellipse(img, x - 1, 9, 3, 3, P["tyre"])
    return img


def cone():
    img = new(7, 9)
    for y in range(8):
        half = 1 + y // 3
        c = P["cone_light"] if y in (3, 4) else P["cone"]
        hline(img, 3 - half, 3 + half, y, c)
    hline(img, 0, 6, 8, P["tyre"])
    return img


def bottles():
    img = new(9, 5)
    rect(img, 0, 2, 5, 2, P["bottle"])
    hline(img, 5, 6, 2, P["bottle"])
    px(img, 1, 2, shade(P["bottle"], 40))
    rect(img, 6, 1, 2, 4, P["plastic"])
    px(img, 6, 0, P["cone"])
    return img


def bag():
    img = new(8, 6)
    ellipse(img, 0, 1, 8, 5, P["plastic"])
    px(img, 3, 0, P["plastic"])
    px(img, 5, 0, P["plastic"])
    px(img, 2, 2, (190, 196, 200))
    hline(img, 1, 6, 5, P["c2"])
    return img


def can():
    img = new(3, 4)
    rect(img, 0, 0, 3, 4, (150, 40, 40))
    hline(img, 0, 2, 0, P["m5"])
    px(img, 1, 2, P["m5"])
    return img


def sign():
    img = new(10, 12)
    bx(img, 0, 0, 10, 8, (190, 170, 60), (220, 200, 90), (150, 130, 40))
    for i in range(3):  # warning triangle
        hline(img, 4 - i, 5 + i, 2 + i, OUT)
    vline(img, 4, 8, 11, P["m3"])
    return img


def make_props():
    props = {
        "Outfall": outfall(),
        "Ladder": ladder(),
        "Manhole": manhole(),
        "LightShaft": light_shaft(),
        "Grate": grate(),
        "PipeV": pipe(32, True, False),
        "PipeH": pipe(32, False, False),
        "RustyPipeV": pipe(32, True, True),
        "RustyPipeH": pipe(32, False, True),
        "BigPipe": big_pipe(),
        "Fungus": fungus(False),
        "FungusLarge": fungus(True),
        "WallFungus": wall_fungus(),
        # Light: a teal haze for fungi and a green one for slime.
        "FungusGlow": glow(40, 32, P["fungus2"], STYLE["fungus_glow"]),
        "SlimeGlow": glow(40, 24, P["slime2"], STYLE["slime_glow"]),
        "SlimeHang": slime_hang(),
        "SlimePool": slime_pool(),
        "Tyre": tyre(),
        "Trolley": trolley(),
        "Cone": cone(),
        "Bottles": bottles(),
        "Bag": bag(),
        "Can": can(),
        "WarningSign": sign(),
    }
    for name, img in props.items():
        save(img, PROPS, name)


# --- Background layers ---------------------------------------------------------------

def make_back():
    img = new(320, 180)
    ordered_gradient(img, P["back_top"], P["back_bottom"])
    save(img, BACKGROUNDS, "Back")


def tunnel_mouths(img, rng, ground):
    """The Far layer: a concrete wall with the round mouths of side tunnels
    leading off into the dark, and a channel of water along the bottom."""
    rect(img, 0, 0, img.width, ground, P["far"])
    for y in range(ground - 1, 0, -12):
        hline(img, 0, img.width - 1, y, P["far_detail"])
    x = 20
    while x < img.width - 40:
        r = rng.randrange(20, 34)
        cy = ground - r - 2
        ellipse(img, x - r - 2, cy - r - 2, 2 * r + 4, 2 * r + 4, P["far_detail"])
        ellipse(img, x - r, cy - r, 2 * r, 2 * r, P["back_top"])
        ellipse(img, x - r // 2, cy - r // 2, r, r, (6, 9, 10))
        if rng.random() < 0.6:  # glow of slime deep inside
            g = glow(r + 6, r // 2 + 4, P["slime1"], 40)
            paste(img, g, x - (r + 6) // 2, cy + r // 2 - 4)
        x += 2 * r + rng.randrange(30, 60)
    rect(img, 0, ground, img.width, img.height - ground, P["far"])
    for y in range(ground + 2, img.height, 3):  # water channel
        for xx in range(0, img.width, 2):
            px(img, xx + (y // 3) % 2, y, (24, 44, 40))


def pillars_and_pipes(img, rng, ground):
    """The Mid layer: square concrete pillars, big pipes along the top and
    patches of glowing fungus."""
    x = 0
    while x < img.width:
        w = rng.randrange(10, 16)
        rect(img, x, 20, w, ground - 20, P["mid"])
        vline(img, x, 20, ground - 1, P["mid_light"])
        vline(img, x + w - 1, 20, ground - 1, P["mid_detail"])
        if rng.random() < 0.7:  # fungus on the pillar
            fy = rng.randrange(ground - 60, ground - 10)
            paste(img, glow(24, 18, P["fungus2"], 50), x + w // 2 - 12, fy - 9)
            for i in range(3):
                hline(img, x + 1, x + 4 + i, fy + i * 3, P["fungus1"])
        x += w + rng.randrange(40, 80)
    rect(img, 0, 8, img.width, 6, P["mid_detail"])  # pipes along the ceiling
    hline(img, 0, img.width - 1, 9, P["mid_light"])
    rect(img, 0, 15, img.width, 3, P["mid"])
    for xx in range(0, img.width, 40):
        rect(img, xx, 0, 3, 18, P["mid_detail"])
    rect(img, 0, ground, img.width, img.height - ground, P["mid"])
    hline(img, 0, img.width - 1, ground, P["mid_light"])


def make_backgrounds():
    rng = random.Random(STYLE["seed"] + 30)
    make_back()
    far = new(320, 240)
    tunnel_mouths(far, rng, 226)
    save(far, BACKGROUNDS, "Far")
    mid = new(320, 300)
    pillars_and_pipes(mid, rng, 290)
    save(mid, BACKGROUNDS, "Mid")


if __name__ == "__main__":
    make_tiles()
    make_soft_blocks()
    make_hazards()
    make_mechanics()
    make_props()
    make_backgrounds()
    print("Sewer art written to assets/tilesets/sewer and assets/backgrounds/sewer")
