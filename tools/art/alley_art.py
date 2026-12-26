#!/usr/bin/env python3
"""Generates the Alley zone's art: terrain tiles, fire-escape platforms, back
walls, cardboard soft blocks, props and parallax background layers.

    python3 tools/art/alley_art.py          (needs Pillow: pip install pillow)

then rebuild the tileset and re-bake rooms that use it:

    godot --headless --script res://tools/build_zone_tileset.gd -- alley
    godot --headless res://tools/bake_room.tscn -- test_alley

Like the house art, everything is drawn at half size (8x8 tiles) and shown at
2x in the game, so the pixels are chunky. The look is set by STYLE and the
PALETTE below: an overcast day, greys and browns, lots of trash. Change them
and rerun to restyle the zone. Drawing is seeded, so a rerun with the same
settings gives the same pixels.

Output:
  assets/tilesets/alley/Tiles/      8x8 tiles, one PNG per tile (the tileset)
  assets/tilesets/alley/Props/      decorations, named for decor files
  assets/tilesets/alley/SoftBlocks/ cardboard box blocks (Dig breaks them)
  assets/tilesets/alley/Hazards/    rusty nails (floors) and broken glass
                                    (walls and ceilings), drawn pointing up;
                                    the game turns them to face out
  assets/backgrounds/alley/         Sky, Far and Mid parallax layers
"""

import os
import random
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pixelkit import portal_side  # noqa: E402

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
TILES = os.path.join(ROOT, "assets/tilesets/alley/Tiles")
PROPS = os.path.join(ROOT, "assets/tilesets/alley/Props")
SOFT = os.path.join(ROOT, "assets/tilesets/alley/SoftBlocks")
HAZARDS = os.path.join(ROOT, "assets/tilesets/alley/Hazards")
BACKGROUNDS = os.path.join(ROOT, "assets/backgrounds/alley")

STYLE = {
    "seed": 7,
    # Chance that a wall brick is stained, and that a top surface has litter.
    "grime": 0.25,
    "litter": 0.35,
    # Background skyline: building heights as fractions of the layer height.
    "far_heights": (0.30, 0.65),
    "mid_heights": (0.25, 0.55),
}

# Overcast day: everything in greys and browns. Rust and cardboard are the
# warmest colours allowed.
PALETTE = {
    "outline": (30, 27, 29),
    "g1": (46, 42, 44), "g2": (62, 57, 59), "g3": (84, 78, 79), "g4": (108, 102, 101),
    "g5": (134, 128, 125), "g6": (160, 154, 149), "g7": (188, 183, 176),
    "b1": (52, 40, 34), "b2": (74, 57, 46), "b3": (98, 76, 60), "b4": (124, 98, 76),
    "b5": (150, 122, 94),
    "rust": (112, 70, 48), "rust_light": (150, 96, 64),
    "card1": (104, 80, 54), "card2": (136, 106, 72), "card3": (164, 132, 92),
    "tape": (190, 172, 132),
    "glass": (52, 52, 58),
    # Broken glass: cold greys, bright edges so it reads as sharp.
    "shard_dark": (96, 104, 104), "shard": (138, 146, 145), "shard_light": (196, 204, 200),
    # Foreground walls and ground.
    "bricks": [(92, 82, 78), (100, 88, 80), (86, 80, 79), (106, 94, 84), (80, 72, 70)],
    "mortar": (56, 50, 51),
    "cap_light": (152, 147, 141), "cap": (120, 115, 111), "cap_shadow": (66, 60, 60),
    # Back walls (wallpaper), darker so the play area stands out.
    "back_bricks": [(60, 55, 55), (65, 58, 55), (57, 53, 53), (68, 61, 57)],
    "back_mortar": (45, 41, 43),
    "concrete": (72, 68, 68), "concrete_seam": (55, 51, 52),
    "planks": [(88, 69, 54), (80, 63, 50), (92, 73, 57)], "plank_gap": (42, 34, 30),
    # Background layers, lightest (furthest) first.
    "sky_top": (184, 181, 178), "sky_bottom": (156, 153, 151), "cloud": (198, 195, 191),
    "far": (136, 132, 130), "far_detail": (124, 120, 119),
    "mid": (102, 97, 96), "mid_detail": (84, 80, 80), "mid_light": (122, 117, 115),
}
P = PALETTE
CLEAR = (0, 0, 0, 0)


# --- Drawing helpers -------------------------------------------------------------

def new(w, h):
    return Image.new("RGBA", (w, h), CLEAR)


def px(img, x, y, c):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), tuple(c) + ((255,) if len(c) == 3 else ()))


def rect(img, x, y, w, h, c):
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            px(img, xx, yy, c)


def hline(img, x0, x1, y, c):
    for x in range(x0, x1 + 1):
        px(img, x, y, c)


def vline(img, x, y0, y1, c):
    for y in range(y0, y1 + 1):
        px(img, x, y, c)


def block(img, x, y, w, h, fill, light=None, dark=None, outline=P["outline"]):
    """Outlined box with a highlight along the top and left, shade along the
    bottom and right."""
    rect(img, x, y, w, h, outline)
    rect(img, x + 1, y + 1, w - 2, h - 2, fill)
    if light:
        hline(img, x + 1, x + w - 2, y + 1, light)
        vline(img, x + 1, y + 1, y + h - 2, light)
    if dark:
        hline(img, x + 1, x + w - 2, y + h - 2, dark)
        vline(img, x + w - 2, y + 1, y + h - 2, dark)


def blob(img, x, y, w, h, fill, light, outline=P["outline"]):
    """A rounded lump (trash bag, tyre): ellipse with a highlight at top left."""
    d = ImageDraw.Draw(img)
    d.ellipse([x, y, x + w - 1, y + h - 1], fill=tuple(fill) + (255,), outline=tuple(outline) + (255,))
    px(img, x + w // 3, y + 1, light)
    px(img, x + w // 3 - 1, y + 2, light)
    if w > 6:
        px(img, x + w // 3 + 1, y + 1, light)


def speckle(img, rng, count, colors, area=None):
    x0, y0, w, h = area or (0, 0, img.width, img.height)
    for _ in range(count):
        x, y = x0 + rng.randrange(w), y0 + rng.randrange(h)
        if img.getpixel((x, y))[3] > 0:
            px(img, x, y, rng.choice(colors))


def save(img, folder, name):
    os.makedirs(folder, exist_ok=True)
    img.save(os.path.join(folder, name + ".png"))


# --- Tiles ---------------------------------------------------------------------------

def brick_tile(rng, bricks, mortar, grime):
    """8x8 of running-bond brick (4x4 bricks) that tiles seamlessly."""
    img = new(8, 8)
    rect(img, 0, 0, 8, 8, mortar)
    for row in range(2):
        shift = 0 if row == 0 else 2
        for col in range(3):
            x = col * 4 - shift
            c = rng.choice(bricks)
            if rng.random() < grime:
                c = tuple(max(0, v - 14) for v in c)
            rect(img, x, row * 4, 3, 3, c)
            # Upper edge of each brick catches a little light.
            hline(img, x, x + 2, row * 4, tuple(min(255, v + 10) for v in c))
    return img


# Exposed sides of a ground tile, as bits of its 4-neighbour mask.
UP, RIGHT, DOWN, LEFT = 1, 2, 4, 8


def ground_tile(mask, variant):
    rng = random.Random(STYLE["seed"] * 1000 + mask * 10 + variant)
    img = brick_tile(rng, P["bricks"], P["mortar"], STYLE["grime"])
    if variant == 3:  # a hairline crack through one brick course
        x = rng.randrange(2, 6)
        for y in range(4, 7):
            px(img, x, y, P["mortar"])
            x += rng.choice((-1, 0, 1))
    if mask & LEFT:
        vline(img, 0, 0, 7, P["outline"])
    if mask & RIGHT:
        vline(img, 7, 0, 7, P["outline"])
    if mask & DOWN:
        hline(img, 0, 7, 7, P["outline"])
        hline(img, 0, 7, 6, P["cap_shadow"])
    if mask & UP:
        # Concrete kerb along the top, with a shadow under it and some litter.
        hline(img, 0, 7, 0, P["cap_light"])
        hline(img, 0, 7, 1, P["cap"])
        hline(img, 0, 7, 2, P["cap_shadow"])
        if rng.random() < STYLE["litter"] * 2:
            for _ in range(rng.randrange(1, 3)):
                px(img, rng.randrange(1, 7), rng.choice((0, 1)), rng.choice((P["g3"], P["b3"], P["g7"])))
        if mask & LEFT:
            px(img, 0, 0, P["outline"])
            px(img, 0, 1, P["outline"])
        if mask & RIGHT:
            px(img, 7, 0, P["outline"])
            px(img, 7, 1, P["outline"])
    return img


def grate(kind):
    """Fire-escape walkway: grating along the top two pixels (where the one-way
    collision is) and a bracket under each end."""
    img = new(8, 8)
    hline(img, 0, 7, 0, P["g5"])
    for x in range(8):
        px(img, x, 1, P["g1"] if x % 2 else P["g3"])
    hline(img, 0, 7, 2, P["outline"])
    left = kind in ("Left", "Single")
    right = kind in ("Right", "Single")
    if left:
        vline(img, 0, 0, 2, P["outline"])
        for i in range(5):  # bracket down to the wall
            px(img, 1 + i // 2, 3 + i, P["g2"])
        vline(img, 1, 3, 7, P["g2"])
    if right:
        vline(img, 7, 0, 2, P["outline"])
        for i in range(5):
            px(img, 6 - i // 2, 3 + i, P["g2"])
        vline(img, 6, 3, 7, P["g2"])
    if not left and not right:
        px(img, 3, 3, P["g2"])  # hanger bolts under the middle
        px(img, 4, 3, P["g2"])
    return img


def rail(kind):
    """Railing drawn in the cell above a walkway (visual only)."""
    img = new(8, 8)
    hline(img, 0, 7, 1, P["g2"])
    hline(img, 0, 7, 0, P["g5"])
    hline(img, 0, 7, 4, P["g4"])
    posts = [3]
    if kind in ("Left", "Single"):
        posts.append(0)
    if kind in ("Right", "Single"):
        posts.append(7)
    for x in posts:
        vline(img, x, 0, 7, P["g4"])
    if kind in ("Left", "Single"):
        hline(img, 0, 0, 0, P["g4"])
    return img


def wallpaper(name, variant):
    rng = random.Random(STYLE["seed"] * 77 + sum(map(ord, name)) + variant)
    if name == "BrickBack":
        return brick_tile(rng, P["back_bricks"], P["back_mortar"], 0.2)
    if name == "BrickStained":
        img = brick_tile(rng, P["back_bricks"], P["back_mortar"], 0.4)
        x = rng.randrange(8)  # streaks running down from rusty fixings
        for y in range(rng.randrange(3, 8)):
            px(img, x, y, P["b2"] if y % 3 else P["rust"])
        return img
    if name == "Concrete":
        img = new(8, 8)
        rect(img, 0, 0, 8, 8, P["concrete"])
        hline(img, 0, 7, 7, P["concrete_seam"])
        if variant == 0:
            vline(img, 7, 0, 7, P["concrete_seam"])
        speckle(img, rng, 5, [P["concrete_seam"], P["g4"]])
        return img
    if name == "Planks":  # wooden fence boards
        img = new(8, 8)
        for i in range(2):
            c = P["planks"][(variant + i) % 3]
            rect(img, i * 4, 0, 3, 8, c)
            vline(img, i * 4 + 3, 0, 7, P["plank_gap"])
            vline(img, i * 4, 0, 7, tuple(min(255, v + 10) for v in c))
        if variant == 1:
            hline(img, 0, 6, 2, P["b1"])  # cross rail
            px(img, 1, 2, P["g4"])
            px(img, 5, 2, P["g4"])
        speckle(img, rng, 3, [P["b2"]])
        return img
    raise ValueError(name)


def make_tiles():
    for mask in range(16):
        for v in range(4):
            save(ground_tile(mask, v), TILES, "Ground_%02d_%d" % (mask, v))
    for kind in ("Left", "Middle", "Right", "Single"):
        save(grate(kind), TILES, "Grate_" + kind)
        save(rail(kind), TILES, "Rail_" + kind)
    for name in ("BrickBack", "BrickStained", "Concrete", "Planks"):
        for v in range(3):
            save(wallpaper(name, v), TILES, "%s_Tile%d" % (name, v))
    for v in range(2):  # a hole in the ground: brick going down into the dark
        hole = wallpaper("BrickBack", v)
        for y in range(8):
            for x in range(8):
                k = 0.45 + 0.5 * (y + (0 if v == 1 else 8)) / 16.0
                px(hole, x, y, tuple(round(a + (b - a) * k) for a, b in zip(hole.getpixel((x, y))[:3], (14, 12, 16))) + (255,))
        save(hole, TILES, "PortalFloor_Tile%d" % v)
    for v in range(2):  # the shadow of a way out (a portal) in either side
        save(portal_side((20, 18, 20), v), TILES, "PortalSide_Tile%d" % v)
        save(portal_side((20, 18, 20), v, right=True), TILES, "PortalSideRight_Tile%d" % v)


# --- Soft blocks -----------------------------------------------------------------------

def cardboard(img, x, y, w, h, rng, flap=False):
    block(img, x, y, w, h, P["card2"], P["card3"], P["card1"])
    tx = x + w // 2
    vline(img, tx, y + 1, y + min(3, h - 2), P["tape"])
    if flap:  # a flap sticking up from the top
        hline(img, x + 1, x + w // 2 - 1, y - 1, P["card3"])
        px(img, x, y - 1, P["outline"])
    if rng.random() < 0.5:  # damp patch
        px(img, x + 1 + rng.randrange(max(1, w - 2)), y + h - 2, P["card1"])


def make_soft_blocks():
    """Soft blocks fill one 16x16 cell, so each is 8x8 here."""
    for v in range(3):
        rng = random.Random(STYLE["seed"] + 500 + v)
        img = new(8, 8)
        if v == 0:  # one big box
            cardboard(img, 0, 0, 8, 8, rng)
            hline(img, 1, 6, 3, P["card1"])
        elif v == 1:  # two boxes stacked
            cardboard(img, 0, 4, 8, 4, rng)
            cardboard(img, 1, 0, 7, 4, rng)
            rect(img, 0, 0, 1, 4, P["outline"])
        else:  # box with a crushed corner and an open flap
            cardboard(img, 0, 1, 8, 7, rng, flap=True)
            px(img, 6, 1, P["outline"])
            px(img, 6, 2, P["card1"])
            px(img, 0, 0, P["card3"])
        save(img, SOFT, "Boxes_%d" % (v + 1))


# --- Hazards ----------------------------------------------------------------------------
#
# Hazards fill one 16x16 cell (8x8 here) and are drawn pointing up from the
# bottom edge, the side they're fixed to. The game rotates them for walls
# and ceilings. Only the lower part of the cell hurts, so the art stays low.

def nails(variant):
    """A rotten plank with rusty nails sticking up out of it."""
    rng = random.Random(STYLE["seed"] + 600 + variant)
    img = new(8, 8)
    rect(img, 0, 6, 8, 2, P["b3"])
    hline(img, 0, 7, 6, P["b4"])
    hline(img, 0, 7, 7, P["b1"])
    px(img, rng.randrange(8), 6, P["b2"])
    xs = (1, 3, 6) if variant == 0 else (0, 2, 5, 7)
    for i, x in enumerate(xs):
        top = 1 + (i + variant) % 2  # nails of slightly different heights
        bent = variant == 1 and i == 2
        for y in range(top, 6):
            nx = x + (1 if bent and y < top + 2 else 0)
            px(img, nx, y, P["rust_light"] if (y + i) % 3 else P["rust"])
        px(img, x + (1 if bent else 0), top, P["g7"])  # glinting tip
        px(img, x, 5, P["outline"])  # where it goes into the wood
    return img


def glass(variant):
    """Jagged shards of a broken bottle or window, stuck in grime: triangles
    leaning different ways, lit on one edge and dark on the other."""
    img = new(8, 8)
    hline(img, 0, 7, 7, P["g2"])
    if variant == 0:
        shards = [((0, 7), (3, 7), (1, 3)), ((2, 7), (6, 7), (4, 1)), ((5, 7), (8, 7), (7, 4))]
    else:
        shards = [((0, 7), (4, 7), (0, 2)), ((3, 7), (6, 7), (5, 3)), ((5, 7), (8, 7), (8, 5))]
    for (ax, ay), (bx, by), (tx, ty) in shards:
        for y in range(ty, 7):
            t = (y - ty) / max(1, 7 - ty)
            left = round(tx + (ax - tx) * t)
            right = round(tx + (bx - 1 - tx) * t)
            for x in range(min(left, right), max(left, right) + 1):
                c = P["shard"]
                if x == min(left, right):
                    c = P["shard_light"]
                elif x == max(left, right) and right != left:
                    c = P["shard_dark"]
                px(img, x, y, c)
        px(img, min(tx, 7), ty, P["shard_light"])
    return img


def make_hazards():
    for v in range(2):
        save(nails(v), HAZARDS, "Nails_%d" % (v + 1))
        save(glass(v), HAZARDS, "Glass_%d" % (v + 1))


# --- Props -------------------------------------------------------------------------------

def bags(img, x, y, rng, n=3):
    colors = [(P["g1"], P["g3"]), ((58, 52, 50), P["g4"]), (P["b1"], P["b3"])]
    for i in range(n):
        f, l = rng.choice(colors)
        w = rng.randrange(6, 9)
        bx = x + i * 4 + rng.randrange(-1, 2)
        by = y + (0 if i % 2 else 2)
        blob(img, bx, by, w, 7, f, l)
        px(img, bx + w // 2, by - 1, P["outline"])  # knot
        px(img, bx + w // 2 + 1, by - 1, f)


def dumpster(open_lid):
    rng = random.Random(STYLE["seed"] + (2 if open_lid else 1))
    img = new(30, 22)
    body = (66, 62, 58)  # weathered grey-brown steel
    if open_lid:
        bags(img, 4, 2, rng, 5)
        # Lid propped open behind the trash.
        for i in range(26):
            px(img, 2 + i, 4 - i // 9, P["g2"])
            px(img, 2 + i, 5 - i // 9, P["outline"])
    block(img, 1, 7, 28, 12, body, (84, 79, 73), (48, 45, 43))
    if not open_lid:
        block(img, 0, 5, 30, 3, (78, 74, 69), (98, 93, 87))
    for x in range(5, 27, 5):  # ribs
        vline(img, x, 9, 16, (52, 49, 47))
    rect(img, 11, 10, 8, 3, P["b4"])  # faded label
    hline(img, 12, 17, 11, P["b2"])
    for _ in range(5):  # rust streaks
        x = rng.randrange(3, 27)
        vline(img, x, 8, 8 + rng.randrange(2, 6), P["rust"])
    rect(img, 1, 11, 2, 2, P["outline"])  # fork pockets
    rect(img, 27, 11, 2, 2, P["outline"])
    for wx in (4, 24):
        blob(img, wx, 18, 4, 4, P["g1"], P["g3"])
    return img


def trash_can(tipped):
    rng = random.Random(STYLE["seed"] + (4 if tipped else 3))
    if not tipped:
        img = new(10, 13)
        block(img, 1, 3, 8, 10, P["g4"], P["g5"], P["g3"])
        for x in (3, 5, 7):
            vline(img, x, 5, 11, P["g3"])
        block(img, 0, 1, 10, 3, P["g5"], P["g6"])
        hline(img, 3, 6, 0, P["outline"])
        speckle(img, rng, 4, [P["rust"], P["g3"]], (1, 3, 8, 10))
        return img
    img = new(18, 9)
    block(img, 0, 1, 10, 8, P["g4"], P["g5"], P["g3"])
    for y in (3, 5):
        hline(img, 1, 8, y, P["g3"])
    rect(img, 9, 2, 1, 6, P["g1"])  # open end
    # Spilled rubbish.
    for x, c in ((10, P["b3"]), (11, P["g6"]), (12, P["g2"]), (14, P["b4"]), (16, P["g5"])):
        px(img, x, 8, c)
        if rng.random() < 0.6:
            px(img, x, 7, c)
    px(img, 13, 7, P["g7"])
    return img


def box_stack():
    rng = random.Random(STYLE["seed"] + 5)
    img = new(16, 18)
    cardboard(img, 0, 10, 16, 8, rng)
    cardboard(img, 2, 4, 11, 7, rng, flap=True)
    cardboard(img, 9, 0, 6, 5, rng)
    return img


def single_box():
    img = new(8, 7)
    cardboard(img, 0, 1, 8, 6, random.Random(STYLE["seed"] + 6), flap=True)
    return img


def pallet(leaning):
    img = new(10, 15) if leaning else new(15, 5)
    if leaning:
        for x in (0, 3, 6):
            block(img, x, 0, 3, 15, P["b4"], P["b5"], P["b3"])
        for y in (1, 7, 13):
            rect(img, 0, y, 10, 1, P["b2"])
        return img
    for x in (0, 5, 10):
        block(img, x, 0, 5, 3, P["b4"], P["b5"], P["b3"])
    for x in (1, 7, 12):
        rect(img, x, 3, 2, 2, P["b2"])
    return img


def crate():
    img = new(11, 11)
    block(img, 0, 0, 11, 11, P["b3"], P["b4"], P["b2"])
    for i in range(9):
        px(img, 1 + i, 9 - i, P["b4"])
        px(img, 1 + i, 8 - i if i < 8 else 1, P["b2"])
    hline(img, 1, 9, 5, P["b2"])
    return img


def tyres():
    img = new(13, 9)
    for y in (4, 0):
        blob(img, 0, y, 13, 5, P["g1"], P["g3"])
        hline(img, 4, 8, y + 2, P["outline"])
    return img


def fish_bones():
    img = new(9, 4)
    hline(img, 1, 7, 2, P["g7"])
    for x in (2, 4, 6):
        px(img, x, 1, P["g6"])
        px(img, x, 3, P["g6"])
    px(img, 0, 1, P["g6"])  # tail
    px(img, 0, 3, P["g6"])
    rect(img, 7, 1, 2, 3, P["g7"])  # head
    px(img, 8, 1, P["outline"])
    return img


def small_litter():
    out = {}
    can = new(3, 4)
    rect(can, 0, 0, 3, 4, P["g5"])
    hline(can, 0, 2, 0, P["g7"])
    px(can, 1, 2, P["rust"])
    out["TinCan"] = can
    paper = new(8, 2)
    hline(paper, 0, 7, 1, P["g6"])
    hline(paper, 1, 5, 0, P["g7"])
    for x in (2, 4, 6):
        px(paper, x, 1, P["g4"])
    out["Newspaper"] = paper
    bottle = new(2, 6)
    rect(bottle, 0, 2, 2, 4, P["b3"])
    px(bottle, 0, 0, P["b4"])
    px(bottle, 0, 1, P["b4"])
    px(bottle, 0, 3, P["b5"])
    out["Bottle"] = bottle
    puddle = new(16, 2)
    hline(puddle, 2, 13, 0, P["g5"])
    hline(puddle, 0, 15, 1, P["g4"])
    hline(puddle, 4, 8, 1, P["g6"])
    out["Puddle"] = puddle
    return out


def aircon():
    img = new(13, 11)
    block(img, 0, 0, 13, 9, P["g5"], P["g6"], P["g4"])
    for y in range(2, 7, 2):
        hline(img, 2, 10, y, P["g3"])
    vline(img, 6, 9, 10, P["g2"])  # drip pipe
    px(img, 6, 10, P["b2"])
    return img


def drain_pipe():
    img = new(5, 32)
    rect(img, 1, 0, 3, 32, P["g4"])
    vline(img, 1, 0, 31, P["g5"])
    vline(img, 3, 0, 31, P["g3"])
    for y in (4, 16, 28):
        hline(img, 0, 4, y, P["g2"])
    for y in range(6, 30, 7):
        px(img, 2, y, P["rust"])
    return img


def back_door():
    img = new(16, 26)
    rect(img, 0, 4, 16, 22, P["g2"])  # frame
    block(img, 2, 6, 12, 20, P["g4"], P["g5"], P["g3"])
    rect(img, 4, 8, 8, 6, P["g3"])  # panel
    hline(img, 4, 11, 8, P["g2"])
    rect(img, 11, 16, 2, 2, P["g7"])  # handle
    rect(img, 6, 0, 4, 3, P["g5"])  # lamp over the door
    hline(img, 5, 10, 3, P["outline"])
    hline(img, 7, 8, 1, P["g7"])
    speckle(img, random.Random(STYLE["seed"] + 9), 10, [P["rust"], P["g3"]], (2, 6, 12, 20))
    return img


def window_barred():
    img = new(12, 14)
    block(img, 0, 0, 12, 13, P["b2"], P["b3"], P["b1"])
    rect(img, 2, 2, 8, 9, P["glass"])
    for i in range(4):  # reflection streak
        px(img, 3 + i, 9 - i, P["g3"])
    for x in (3, 6, 9):
        vline(img, x, 1, 11, P["g2"])
    hline(img, 0, 11, 13, P["g5"])  # sill
    return img


def ladder():
    img = new(7, 26)
    vline(img, 0, 0, 25, P["g4"])
    vline(img, 6, 0, 25, P["g4"])
    for y in range(2, 26, 4):
        hline(img, 1, 5, y, P["g5"])
    return img


def street_lamp():
    img = new(11, 46)
    rect(img, 1, 4, 2, 42, P["g2"])
    vline(img, 1, 4, 45, P["g3"])
    hline(img, 1, 8, 3, P["g2"])
    block(img, 6, 3, 5, 3, P["g3"])
    hline(img, 7, 9, 5, P["g6"])  # unlit glass
    rect(img, 0, 44, 4, 2, P["g1"])
    return img


def fence():
    img = new(24, 20)
    vline(img, 0, 0, 19, P["g3"])
    vline(img, 23, 0, 19, P["g3"])
    hline(img, 0, 23, 0, P["g4"])
    for y in range(1, 20):
        for x in range(1, 23):
            if (x + y) % 4 == 0 or (x - y) % 4 == 0:
                px(img, x, y, P["g4"] if y % 2 else P["g3"])
    return img


def mattress():
    rng = random.Random(STYLE["seed"] + 12)
    img = new(11, 20)
    block(img, 0, 0, 11, 20, (150, 134, 112), (168, 152, 128), (122, 108, 90))
    for y in (5, 10, 15):
        for x in (3, 7):
            px(img, x, y, (112, 98, 82))
    for _ in range(3):  # stains
        x, y = rng.randrange(2, 8), rng.randrange(2, 17)
        rect(img, x, y, 2, 2, P["b4"])
    return img


def poster():
    rng = random.Random(STYLE["seed"] + 13)
    img = new(8, 10)
    rect(img, 0, 0, 8, 10, (168, 152, 124))
    rect(img, 1, 1, 6, 4, P["b3"])
    for y in (6, 8):
        hline(img, 1, rng.randrange(4, 7), y, P["b2"])
    px(img, 7, 9, CLEAR)  # torn corner
    px(img, 6, 9, CLEAR)
    px(img, 7, 8, CLEAR)
    return img


def watching_eyes():
    """The three "alley cats": a black recess, and three pairs of eyes in it.
    They're set wide, and one pair's rather high up."""
    w, h = 56, 32
    img = new(w, h)
    for y in range(h):
        for x in range(w):
            dx, dy = (x + 0.5 - w / 2.0) / (w / 2.0), (h - y - 0.5) / h
            k = 1.35 * (1.0 - dx * dx) * (1.0 - max(0.0, dy - 0.35) ** 1.5 * 1.9)
            k = max(0.0, min(0.94, k))
            # Ordered dither at its edge, so it thins out rather than stops.
            step = ((x * 3 + y * 5) % 8) / 8.0
            if k > 0.12 + step * 0.5:
                px(img, x, y, (13, 11, 15, 255 if k > 0.7 else 200))
    for x, y, c in ((12, 17, (222, 196, 92)), (25, 9, (196, 214, 118)), (38, 15, (226, 170, 84))):
        for side in (0, 5):
            rect(img, x + side, y, 2, 2, c + (255,))
            px(img, x + side + (1 if side == 0 else 0), y + 1, (40, 30, 24, 255))
    return img


def make_props():
    props = {
        "Dumpster": dumpster(False),
        "DumpsterOpen": dumpster(True),
        "TrashCan": trash_can(False),
        "TrashCanTipped": trash_can(True),
        "TrashBags": None,
        "BoxStack": box_stack(),
        "Box": single_box(),
        "Pallet": pallet(False),
        "PalletLeaning": pallet(True),
        "Crate": crate(),
        "Tyres": tyres(),
        "FishBones": fish_bones(),
        "AirCon": aircon(),
        "DrainPipe": drain_pipe(),
        "BackDoor": back_door(),
        "WindowBarred": window_barred(),
        "Ladder": ladder(),
        "StreetLamp": street_lamp(),
        "Fence": fence(),
        "Mattress": mattress(),
        "Poster": poster(),
        "WatchingEyes": watching_eyes(),
    }
    pile = new(18, 9)
    bags(pile, 0, 1, random.Random(STYLE["seed"] + 8), 3)
    props["TrashBags"] = pile
    props.update(small_litter())
    for name, img in props.items():
        save(img, PROPS, name)


# --- Background layers ---------------------------------------------------------------

def make_sky():
    rng = random.Random(STYLE["seed"] + 20)
    w, h = 320, 180
    img = new(w, h)
    top, bottom = P["sky_top"], P["sky_bottom"]
    for y in range(h):
        t = y / (h - 1)
        for x in range(w):
            # 4-step ordered dither between the two sky colours.
            level = t * 4 + ((x + y * 2) % 4) / 4.0 - 0.5
            c = bottom if level >= 2 else top
            if 1 <= level < 2:
                c = tuple((a + b) // 2 for a, b in zip(top, bottom))
            px(img, x, y, c)
    for _ in range(9):  # long, flat cloud streaks
        cx, cy = rng.randrange(w), rng.randrange(10, 110)
        length = rng.randrange(30, 80)
        for i in range(length):
            x = (cx + i) % w
            edge = min(i, length - i)
            if edge > 3 or (x + cy) % 2 == 0:
                px(img, x, cy, P["cloud"])
            if 8 < i < length - 8 and (x % 2 == 0 or edge > 12):
                px(img, x, cy - 1, P["cloud"])
    save(img, BACKGROUNDS, "Sky")


def skyline(name, w, h, heights, fill, detail, light, rng, windows, extras):
    """Buildings that tile left to right (widths add up to the layer width)."""
    img = new(w, h)
    x = 0
    while x < w:
        bw = rng.randrange(16, 40)
        if w - (x + bw) < 16:
            bw = w - x
        top = int(h * (1 - rng.uniform(*heights)))
        rect(img, x, top, bw, h - top, fill)
        vline(img, x, top, h - 1, detail)  # seam between buildings
        if light:
            hline(img, x, x + bw - 1, top, light)  # parapet
        if windows:
            for wy in range(top + 4, h - 2, 6):
                for wx in range(x + 3, x + bw - 3, 5):
                    if rng.random() < 0.8:
                        rect(img, wx, wy, 2, 3, detail)
                        if light and rng.random() < 0.25:
                            px(img, wx, wy, light)  # sky reflected in the glass
        else:
            for wy in range(top + 5, h, 8):
                for wx in range(x + 4, x + bw - 3, 6):
                    if rng.random() < 0.4:
                        rect(img, wx, wy, 2, 2, detail)
        roll = rng.random()
        if roll < 0.25 and bw > 18:  # water tower
            tx = x + rng.randrange(3, bw - 10)
            rect(img, tx, top - 9, 7, 6, detail)
            hline(img, tx - 1, tx + 7, top - 10, detail)
            for lx in (tx + 1, tx + 5):
                vline(img, lx, top - 3, top - 1, detail)
        elif roll < 0.45:  # antenna
            ax = x + rng.randrange(2, max(3, bw - 2))
            vline(img, ax, top - rng.randrange(6, 14), top - 1, detail)
        elif roll < 0.6:  # chimney
            cx = x + rng.randrange(2, max(3, bw - 5))
            rect(img, cx, top - 4, 3, 4, detail)
        if extras and rng.random() < 0.6 and bw > 20:  # fire escape zigzag
            fx = x + rng.randrange(2, bw - 14)
            for fy in range(top + 18, h - 4, 12):
                hline(img, fx, fx + 12, fy, P["mid_detail"])
                for i in range(12):
                    px(img, fx + (i if (fy // 12) % 2 else 11 - i), fy - 1 - i, P["mid_detail"])
        x += bw
    return img


def make_backgrounds():
    rng = random.Random(STYLE["seed"] + 30)
    make_sky()
    far = skyline("Far", 320, 240, STYLE["far_heights"], P["far"], P["far_detail"], None, rng, False, False)
    save(far, BACKGROUNDS, "Far")
    mid = skyline("Mid", 320, 300, STYLE["mid_heights"], P["mid"], P["mid_detail"], P["mid_light"], rng, True, True)
    save(mid, BACKGROUNDS, "Mid")


if __name__ == "__main__":
    make_tiles()
    make_soft_blocks()
    make_hazards()
    make_props()
    make_backgrounds()
    print("Alley art written to assets/tilesets/alley and assets/backgrounds/alley")
