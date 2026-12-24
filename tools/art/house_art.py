#!/usr/bin/env python3
"""Generates the House zone's art: a Victorian terrace on a sunny morning.
Ground tiles in three finishes (floorboards, carpet, quarry tiles), bookshelf,
wall shelf and worktop platforms, damask, floral, oak-panelled and tiled walls
(and the study's Navy, the nursery's Stars, the long gallery's Crimson and the
conservatory's Glasshouse, which can be seen through),
cardboard soft blocks, toy brick and cactus hazards, living room, hall,
study and kitchen props, and the parallax back gardens seen through the
windows.

    python3 tools/art/house_art.py          (needs Pillow: pip install pillow)

then rebuild the tileset and re-bake rooms that use it:

    godot --headless --import
    godot --headless --script res://tools/build_zone_tileset.gd -- house
    godot --headless res://tools/bake_room.tscn -- test_room

Like the other zones, everything is drawn at half size (8x8 tiles) and shown
at 2x. The look is set by STYLE and PALETTE. Drawing is seeded, so a rerun
with the same settings gives the same pixels.

Solid ground is drawn as a cut-away of the house: a brick core with plaster
faces on the sides, a moulded cornice underneath and the floor finish on top.
Rooms pick the finish with "ground" lines in their decor file:
  Ground_<mask>_<v>   floorboards (the default)
  Carpet_<mask>_<v>   a red Victorian runner over the boards
  Quarry_<mask>_<v>   terracotta kitchen quarry tiles
and the one-way platforms with "platform" lines:
  Bookshelf_<piece>   an open bookshelf (the default)
  Shelf_<piece>       a painted wall shelf on cast-iron brackets
  Worktop_<piece>     a scrubbed pine worktop over a drawer front

Windows are holes in the wallpaper ("wallpaper none") with a SashWindow prop
framing them, so the back gardens show through the glass. SashWindow's glass
is 2x3 cells; place it as "SashWindow <x0> <y0 + 2> 8 8" for a hole whose top
left cell is (x0, y0).

Output:
  assets/tilesets/house/Tiles/       8x8 tiles, one PNG per tile (the tileset)
  assets/tilesets/house/Props/       decorations, named for decor files
  assets/tilesets/house/SoftBlocks/  cardboard boxes (Dig breaks them)
  assets/tilesets/house/Hazards/     toy bricks and cacti, drawn pointing up
  assets/backgrounds/house/          Sky, Far and Mid parallax layers
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from pixelkit import (CLEAR, block, ellipse, glow, hline, line, mix, new, ordered_gradient,  # noqa: E402
                      paste, px, rect, save, shade, speckle, vline)

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
ZONE = os.path.join(ROOT, "assets/tilesets/house")
TILES = os.path.join(ZONE, "Tiles")
PROPS = os.path.join(ZONE, "Props")
SOFT = os.path.join(ZONE, "SoftBlocks")
HAZARDS = os.path.join(ZONE, "Hazards")
BACKGROUNDS = os.path.join(ROOT, "assets/backgrounds/house")

STYLE = {
    "seed": 67,
    # Strength (alpha, 0-255) of the morning sunbeams through the windows
    # (drawn additively: how much they lighten what's behind them).
    "sunbeam_alpha": 80,
    # Brightness (alpha) of the flickering glow round each wall sconce.
    "sconce_glow": 150,
    # Glow round a lit lamp (the desk lamp; the rest are off in daylight).
    "lamp_glow": 60,
}

PALETTE = {
    "outline": (52, 34, 38),
    # Brick core of the walls and floors (a cut-away, so a little muted).
    "b1": (92, 50, 44), "b2": (120, 66, 54), "b3": (142, 82, 64), "mortar": (170, 140, 116),
    # Plaster and paintwork: warm creams.
    "p1": (176, 152, 124), "p2": (206, 186, 154), "p3": (230, 216, 186), "p4": (246, 238, 216),
    # Oak floorboards and furniture.
    "o1": (88, 52, 32), "o2": (124, 78, 44), "o3": (160, 108, 60), "o4": (196, 142, 84),
    "o5": (222, 176, 116),
    # Mahogany panelling and dark furniture.
    "w1": (62, 32, 30), "w2": (88, 46, 38), "w3": (114, 64, 48), "w4": (142, 86, 62),
    # Victorian red carpet with a gold pattern.
    "c1": (98, 28, 38), "c2": (136, 42, 50), "c3": (170, 64, 62), "gold": (214, 170, 84),
    # Terracotta quarry tiles.
    "q1": (126, 56, 40), "q2": (164, 80, 52), "q3": (192, 106, 70), "grout": (216, 196, 168),
    # Sage damask wallpaper.
    "d1": (92, 116, 96), "d2": (114, 140, 114), "d3": (138, 164, 132), "d4": (166, 188, 152),
    # Rose floral wallpaper.
    "f1": (164, 104, 108), "f2": (190, 132, 130), "f3": (214, 162, 154), "f4": (240, 206, 190),
    "leaf": (108, 136, 92), "leaf2": (84, 112, 76),
    # Glazed kitchen tiles.
    "tile": (236, 236, 224), "tile2": (214, 214, 200), "tile_hi": (252, 252, 246),
    "green1": (40, 84, 70), "green2": (58, 110, 90), "green3": (88, 142, 116),
    # Brass, iron and copper.
    "brass1": (150, 108, 44), "brass2": (194, 150, 64), "brass3": (236, 204, 120),
    "iron1": (34, 32, 40), "iron2": (56, 54, 64), "iron3": (86, 84, 96),
    "copper1": (148, 74, 44), "copper2": (196, 108, 62), "copper3": (232, 158, 104),
    # Fabrics and odds and ends.
    "velvet1": (52, 78, 62), "velvet2": (70, 102, 80), "velvet3": (96, 130, 100),
    "chintz1": (176, 110, 64), "chintz2": (214, 148, 88),
    "china": (236, 240, 246), "blue": (70, 102, 160), "blue2": (110, 146, 198),
    "black": (32, 30, 36), "white": (248, 246, 240), "ember": (230, 110, 50),
    # Books (spines).
    "book": [(140, 40, 44), (52, 86, 132), (52, 104, 70), (166, 124, 52), (96, 54, 88), (180, 90, 60),
             (66, 62, 70)],
    # Cardboard.
    "card1": (124, 92, 58), "card2": (156, 120, 78), "card3": (186, 150, 100),
    "tape": (206, 186, 136), "marker": (64, 44, 34),
    # Toy bricks.
    "toy": [(214, 54, 48), (52, 104, 206), (242, 198, 50), (58, 164, 82)],
    # Cactus and its pot.
    "cac1": (50, 100, 62), "cac2": (74, 132, 78), "cac3": (112, 168, 96), "spine": (246, 236, 200),
    "pot1": (150, 70, 46), "pot2": (186, 98, 64), "pot3": (214, 132, 90),
    # Morning sun.
    "sun": (255, 238, 186), "sun_hot": (255, 250, 228),
    # The gas flame in a wall sconce.
    "sconce": (255, 196, 120),
    # Glass in props (mirror, glazed doors): a pale sky reflection.
    "glass1": (150, 186, 206), "glass2": (190, 216, 228), "glass3": (230, 242, 246),
    # Sky and the back gardens, furthest first.
    "sky_top": (122, 176, 226), "sky_bottom": (204, 228, 242), "cloud": (252, 252, 250),
    "cloud2": (226, 236, 244),
    "stock1": (176, 150, 112), "stock2": (198, 172, 130), "stock3": (218, 196, 154),
    "slate1": (88, 96, 116), "slate2": (112, 120, 140), "slate3": (140, 148, 166),
    "sash": (242, 240, 232), "pane": (96, 128, 156), "pane2": (140, 172, 196),
    "red1": (126, 64, 50), "red2": (156, 86, 66), "red3": (182, 112, 86),
    "tree1": (66, 110, 70), "tree2": (90, 138, 82), "tree3": (126, 168, 98),
    "lawn": (118, 164, 84), "lawn2": (98, 144, 72),
    "washing": [(240, 240, 236), (226, 110, 104), (110, 150, 210), (246, 210, 96), (170, 206, 150)],
}
P = PALETTE
OUT = P["outline"]


def bx(img, x, y, w, h, fill, light=None, dark=None):
    block(img, x, y, w, h, fill, light, dark, OUT)


def grid_paint(img, x0, y0, rows, colors):
    """Paints a small picture from strings: each character a colour key in
    `colors` ('.' or ' ' left alone)."""
    for dy, row in enumerate(rows):
        for dx, ch in enumerate(row):
            if ch in colors:
                px(img, x0 + dx, y0 + dy, colors[ch])


# --- Tiles ---------------------------------------------------------------------------

UP, RIGHT, DOWN, LEFT = 1, 2, 4, 8


def brick_core(img, variant):
    """The inside of the wall: muted brick courses, three pixels tall."""
    for row, y in enumerate((0, 4)):
        rect(img, 0, y, 8, 3, P["b2"])
        hline(img, 0, 7, y + 3, P["b1"])  # mortar in shadow
        joint = (row * 4 + variant * 2) % 8
        vline(img, joint, y, y + 2, P["b1"])
        if (variant + row) % 3 == 0:
            hline(img, 0, 7, y, P["b3"])  # a lighter course now and then
        px(img, (joint + 3) % 8, y + 1, P["b3"])


def floor_finish(img, finish, variant, rng):
    """The top of a floor: rows 0-2 are the finish, row 3 the joist below."""
    if finish == "Ground":  # oak floorboards, seen end on as a thick strip
        hline(img, 0, 7, 0, P["o5"])
        hline(img, 0, 7, 1, P["o4"])
        hline(img, 0, 7, 2, P["o3"])
        seam = (variant * 3 + 2) % 8
        vline(img, seam, 1, 2, P["o2"])
        if variant == 2:
            px(img, (seam + 4) % 8, 2, P["o2"])  # knot
    elif finish == "Carpet":  # a red runner with a gold border, over the boards
        hline(img, 0, 7, 0, P["c3"])
        hline(img, 0, 7, 1, P["c2"])
        for x in range(8):
            if (x + variant) % 4 == 0:
                px(img, x, 1, P["gold"])
        hline(img, 0, 7, 2, P["o3"])  # the boards under it
    elif finish == "Quarry":  # square terracotta tiles with pale grout
        for x in range(8):
            c = P["q3"] if (x // 4 + variant) % 2 == 0 else P["q2"]
            px(img, x, 0, shade(c, 18))
            px(img, x, 1, c)
            px(img, x, 2, shade(c, -16))
        for x in (3, 7):
            vline(img, x, 0, 2, P["grout"])
    else:
        raise ValueError(finish)
    hline(img, 0, 7, 3, P["o1"])  # joist / shadow under the floor


def ground_tile(finish, mask, variant):
    rng = random.Random(STYLE["seed"] * 1000 + mask * 10 + variant + sum(map(ord, finish)))
    img = new(8, 8)
    brick_core(img, variant)
    if variant == 3:  # a crack in the brickwork
        x = rng.randrange(2, 6)
        for y in range(1, 7):
            px(img, x, y, P["b1"])
            x += rng.choice((-1, 0, 1))
    if mask & LEFT:  # plaster face on the side of a wall
        vline(img, 0, 0, 7, OUT)
        vline(img, 1, 0, 7, P["p3"])
        vline(img, 2, 0, 7, P["p1"])
    if mask & RIGHT:
        vline(img, 7, 0, 7, OUT)
        vline(img, 6, 0, 7, P["p2"])
        vline(img, 5, 0, 7, P["p1"])
    if mask & DOWN:  # ceiling with a moulded cornice
        hline(img, 0, 7, 7, OUT)
        hline(img, 0, 7, 6, P["p4"])
        hline(img, 0, 7, 5, P["p2"])
        for x in range(0, 8, 2):
            px(img, x, 5, P["p3"])  # dentils
        hline(img, 0, 7, 4, P["p1"])
    if mask & UP:
        floor_finish(img, finish, variant, rng)
        if mask & LEFT:
            vline(img, 0, 0, 3, OUT)
        if mask & RIGHT:
            vline(img, 7, 0, 3, OUT)
    # Corners where a plaster side meets the cornice.
    if mask & DOWN and mask & LEFT:
        vline(img, 0, 4, 7, OUT)
    if mask & DOWN and mask & RIGHT:
        vline(img, 7, 4, 7, OUT)
    return img


def bookshelf(kind):
    """An open bookshelf, one cell tall: the cat stands on the top board (the
    top two pixels are the one-way collision), books stand on the lower one."""
    rng = random.Random(STYLE["seed"] + 300 + len(kind))
    img = new(8, 8)
    hline(img, 0, 7, 0, P["o5"])
    hline(img, 0, 7, 1, P["o3"])
    hline(img, 0, 7, 2, OUT)
    hline(img, 0, 7, 7, P["o2"])  # lower board
    rect(img, 0, 3, 8, 4, P["w1"])  # the shadowy back of the shelf
    x = 0
    colors = P["book"]
    while x < 8:
        w = 1 if rng.random() < 0.6 else 2
        top = 3 + rng.randrange(0, 2)
        c = colors[rng.randrange(len(colors))]
        for i in range(w):
            if x + i < 8:
                vline(img, x + i, top, 6, c)
                px(img, x + i, 5, shade(c, 30))  # gilt band on the spine
        x += w
    left = kind in ("Left", "Single")
    right = kind in ("Right", "Single")
    if left:
        vline(img, 0, 0, 7, OUT)
        vline(img, 1, 2, 7, P["o2"])
    if right:
        vline(img, 7, 0, 7, OUT)
        vline(img, 6, 2, 7, P["o2"])
    return img


def wall_shelf(kind):
    """A painted wall shelf on curly cast-iron brackets."""
    img = new(8, 8)
    hline(img, 0, 7, 0, P["p4"])
    hline(img, 0, 7, 1, P["p3"])
    hline(img, 0, 7, 2, OUT)
    left = kind in ("Left", "Single")
    right = kind in ("Right", "Single")
    if left:
        vline(img, 0, 0, 2, OUT)
        grid_paint(img, 1, 3, ["x...", "x...", ".x..", "..xx", "...x"], {"x": P["iron2"]})
    if right:
        vline(img, 7, 0, 2, OUT)
        grid_paint(img, 3, 3, ["...x", "...x", "..x.", "xx..", "x..."], {"x": P["iron2"]})
    if not left and not right:
        hline(img, 0, 7, 3, shade(P["p1"], -20))  # a little shadow under the board
    return img


def worktop(kind):
    """A scrubbed pine worktop over a cream drawer front, as at the end of a
    run of kitchen cupboards."""
    img = new(8, 8)
    hline(img, 0, 7, 0, P["o5"])
    hline(img, 0, 7, 1, P["o4"])
    hline(img, 0, 7, 2, OUT)
    rect(img, 0, 3, 8, 4, P["p3"])
    hline(img, 0, 7, 3, P["p4"])
    hline(img, 0, 7, 6, P["p1"])
    hline(img, 0, 7, 7, OUT)
    left = kind in ("Left", "Single")
    right = kind in ("Right", "Single")
    if left:
        vline(img, 0, 0, 7, OUT)
    if right:
        vline(img, 7, 0, 7, OUT)
    if kind == "Middle":
        vline(img, 0, 3, 6, P["p1"])  # gap between drawers
    knob = 4 if kind != "Left" else 5
    px(img, knob, 4, P["brass3"])
    px(img, knob, 5, P["brass1"])
    return img


DAMASK = [
    "...a....",
    "..aba...",
    ".a.b.a..",
    "...b....",
    "..a.a...",
    "........",
    ".......c",
    "........",
]

FLORAL = [
    "..fgf...",
    "..gyg...",
    "..fgf...",
    "...l....",
    "..l.....",
    "........",
    "......k.",
    "........",
]


def wallpaper(name, variant):
    rng = random.Random(STYLE["seed"] * 77 + sum(map(ord, name)) + variant)
    img = new(8, 8)
    if name == "Damask":  # sage damask, a tone-on-tone motif
        rect(img, 0, 0, 8, 8, P["d2"])
        grid_paint(img, 0, 0, DAMASK, {"a": P["d3"], "b": P["d4"], "c": P["d3"]})
        speckle(img, rng, 2, [shade(P["d2"], -6)])
        return img
    if name == "Floral":  # rose ground with small flowers and leaves
        rect(img, 0, 0, 8, 8, P["f3"])
        grid_paint(img, 0, 0, FLORAL, {"f": P["f1"], "g": P["f2"], "y": P["gold"], "l": P["leaf"],
                                        "k": P["f2"]})
        speckle(img, rng, 2, [shade(P["f3"], -6)])
        return img
    if name == "Dado":  # the dado rail along the top of the panelling
        rect(img, 0, 0, 8, 8, P["o4"])
        hline(img, 0, 7, 0, P["o2"])
        hline(img, 0, 7, 1, P["o3"])
        hline(img, 0, 7, 2, P["o5"])
        hline(img, 0, 7, 3, P["o3"])
        hline(img, 0, 7, 4, P["o2"])
        vline(img, 0, 5, 7, P["o3"])  # stile
        hline(img, 1, 7, 5, P["o5"])  # top of a raised panel
        return img
    if name == "Panelling":  # light oak panels: a stile, then a raised field
        rect(img, 0, 0, 8, 8, shade(P["o4"], -10))
        vline(img, 0, 0, 7, P["o3"])
        vline(img, 1, 0, 7, P["o5"])
        vline(img, 7, 0, 7, P["o3"])
        speckle(img, rng, 3, [P["o3"]])
        if variant == 1:
            hline(img, 2, 6, 4, P["o3"])  # grain
        return img
    if name == "KitchenTiles":  # square white glazed tiles
        rect(img, 0, 0, 8, 8, P["tile"])
        for x in (3, 7):
            vline(img, x, 0, 7, P["tile2"])
        for y in (3, 7):
            hline(img, 0, 7, y, P["tile2"])
        for x, y in ((0, 0), (4, 0), (0, 4), (4, 4)):
            px(img, x, y, P["tile_hi"])
        if variant == 2:
            px(img, 5, 1, P["tile_hi"])
        return img
    if name == "KitchenBorder":  # a band of green tiles with a moulded edge
        rect(img, 0, 0, 8, 8, P["tile"])
        hline(img, 0, 7, 1, P["green3"])
        rect(img, 0, 2, 8, 4, P["green2"])
        hline(img, 0, 7, 6, P["green1"])
        for x in (3, 7):
            vline(img, x, 2, 5, P["green1"])
        px(img, 0, 2, P["green3"])
        px(img, 4, 2, P["green3"])
        hline(img, 0, 7, 7, P["tile2"])
        return img
    if name == "Navy":  # the study's: broad stripes, very serious
        rect(img, 0, 0, 8, 8, (64, 76, 104))
        rect(img, 0, 0, 3, 8, (72, 86, 116))
        vline(img, 3, 0, 7, (120, 112, 92))
        px(img, 5, 2 + variant, (92, 106, 138))
        px(img, 6, 3 + variant, (52, 62, 88))
        return img
    if name == "Stars":  # the nursery's: a pale morning with the stars left on
        ground = (168, 194, 214)
        rect(img, 0, 0, 8, 8, ground)
        speckle(img, rng, 3, [shade(ground, 5)])
        for x, y in (((1, 1),), ((5, 4),), ((3, 6), (6, 1)))[variant]:
            px(img, x, y, (248, 238, 196))
            if variant < 2:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    px(img, x + dx, y + dy, (214, 218, 206))
        return img
    if name == "Crimson":  # the long gallery's: damask, for hanging ancestors on
        rect(img, 0, 0, 8, 8, (112, 38, 46))
        grid_paint(img, 0, 0, DAMASK, {"a": (126, 48, 54), "b": (142, 62, 62), "c": (126, 48, 54)})
        speckle(img, rng, 2, [(104, 34, 42)])
        return img
    if name == "Glasshouse":  # the conservatory's: panes, and the garden through them
        rect(img, 0, 0, 8, 8, P["glass3"] + (60,))
        if variant == 0:
            for i in range(3):  # a gleam
                px(img, 2 + i, 5 - i, P["glass3"] + (130,))
        vline(img, 0, 0, 7, P["sash"] + (150,))
        hline(img, 0, 7, 0, P["sash"] + (150,))
        return img
    if name.startswith("Portal"):
        return portal_paper(name, variant, rng)
    raise ValueError(name)


# Portal wallpapers: painted by the baker behind each opening in a room's
# edge (a portal to the next room) and a tile or two in, so it reads as a
# way on. Tile 0 is at the opening and darkest, lightening going in, toward
# the room's own wallpaper. PORTAL_DEPTHS says how many tiles each reaches.
SHADOW = (30, 20, 28)
PORTAL_DEPTHS = {"PortalSide": 2, "PortalSideRight": 2, "PortalFloor": 2, "PortalCeiling": 3}
PORTAL_DARK = {"PortalFloor": (0.86, 0.6), "PortalCeiling": (0.86, 0.66, 0.42)}  # by tile
# The side papers' shadow, from the opening's edge (0) to their far end (1):
# deepest at the opening, gone by the far end. They're only shadow (see-
# through), laid over whatever wallpaper the room has there, so they fade
# smoothly into any of them.
SIDE_SHADOW = 0.9


def portal_paper(name, variant, rng):
    img = new(8, 8)

    def dim(c, k):
        return mix(c, SHADOW, k)

    if name in ("PortalSide", "PortalSideRight"):
        # A doorway into a dim hall: shadow, thinning pixel by pixel from the
        # opening (left for PortalSide, right for PortalSideRight), laid by the
        # baker over the room's own wallpaper.
        depth = PORTAL_DEPTHS[name] * 8.0
        for x in range(8):
            from_edge = variant * 8 + (x if name == "PortalSide" else 7 - x) + 0.5
            k = SIDE_SHADOW * (1.0 - from_edge / depth) ** 1.4
            for y in range(8):
                px(img, x, y, SHADOW + (round(k * 255),))
        return img
    k = PORTAL_DARK[name][variant]
    if name == "PortalFloor":  # a stairwell going down: oak treads and risers into the dark
        rect(img, 0, 0, 8, 8, dim(P["o1"], k))
        for y in (1, 5):
            hline(img, 0, 7, y, dim(P["o5"], k))      # a tread's nosing
            hline(img, 0, 7, y + 1, dim(P["o3"], k))  # the tread
            hline(img, 0, 7, y + 2, dim(P["o2"], k))  # the riser below, in shadow
        speckle(img, rng, 1, [dim(P["o4"], k)])
        return img
    if name == "PortalCeiling":  # a loft hatch: dark rafters and joists overhead
        rect(img, 0, 0, 8, 8, dim(P["b1"], k))
        hline(img, 0, 7, 3, dim(P["o3"], k))  # a joist
        hline(img, 0, 7, 4, dim(P["o2"], k))
        vline(img, 5, 0, 2, dim(P["o3"], k))  # rafters between
        vline(img, 1, 5, 7, dim(P["o3"], k))
        px(img, 2, 1, dim(P["mortar"], k))  # a chink of roof light
        return img
    raise ValueError(name)


WALLPAPERS = ("Damask", "Floral", "Dado", "Panelling", "KitchenTiles", "KitchenBorder", "Navy", "Stars", "Crimson", "Glasshouse")


def make_tiles():
    for finish in ("Ground", "Carpet", "Quarry"):
        for mask in range(16):
            for v in range(4):
                save(ground_tile(finish, mask, v), TILES, "%s_%02d_%d" % (finish, mask, v))
    for kind in ("Left", "Middle", "Right", "Single"):
        save(bookshelf(kind), TILES, "Bookshelf_" + kind)
        save(wall_shelf(kind), TILES, "Shelf_" + kind)
        save(worktop(kind), TILES, "Worktop_" + kind)
    for name in WALLPAPERS:
        for v in range(3):
            save(wallpaper(name, v), TILES, "%s_Tile%d" % (name, v))
    for name, depth in PORTAL_DEPTHS.items():
        for v in range(depth):
            save(wallpaper(name, v), TILES, "%s_Tile%d" % (name, v))


# --- Soft blocks -----------------------------------------------------------------------

def cardboard(img, x, y, w, h, rng, flap=False, label=False):
    bx(img, x, y, w, h, P["card2"], P["card3"], P["card1"])
    hline(img, x + 1, x + w - 2, y + 1 + (h - 3) // 2, P["tape"])  # tape round the middle
    if flap:
        hline(img, x + 1, x + w // 2 - 1, y - 1, P["card3"])
        px(img, x, y - 1, OUT)
    if label and w >= 6 and h >= 5:  # "BOOKS", "CHINA" in marker
        lx = x + 1 + rng.randrange(max(1, w - 5))
        for i in range(rng.randrange(2, 4)):
            px(img, lx + i, y + h - 2, P["marker"])


def make_soft_blocks():
    for v in range(3):
        rng = random.Random(STYLE["seed"] + 500 + v)
        img = new(8, 8)
        if v == 0:
            cardboard(img, 0, 0, 8, 8, rng, label=True)
        elif v == 1:
            cardboard(img, 0, 4, 8, 4, rng)
            cardboard(img, 1, 0, 6, 4, rng)
        else:
            cardboard(img, 0, 1, 8, 7, rng, flap=True, label=True)
        save(img, SOFT, "Boxes_%d" % (v + 1))


# --- Hazards -----------------------------------------------------------------------------

def toy_brick(img, x, y, w, c, tilt=0):
    """A toy building brick, w wide and 2 tall with studs on top."""
    for i in range(w):
        dy = (i * tilt) // max(1, w)
        vline(img, x + i, y + 1 + dy, y + 2 + dy, c)
        px(img, x + i, y + 2 + dy, shade(c, -40))
        if i % 2 == 0:
            px(img, x + i, y + dy, shade(c, 40))  # studs


def bricks(variant):
    """Scattered toy bricks, studs up (ouch): drawn standing up from the
    bottom edge. The game turns them to face away from walls."""
    img = new(8, 8)
    toys = P["toy"]
    if variant == 0:
        toy_brick(img, 0, 5, 4, toys[0])
        toy_brick(img, 4, 5, 4, toys[1])
        toy_brick(img, 2, 2, 4, toys[2])  # one stacked on top
        px(img, 7, 3, toys[3])  # a single stud brick on its corner
        px(img, 6, 4, toys[3])
    else:
        toy_brick(img, 0, 5, 3, toys[2])
        toy_brick(img, 3, 5, 5, toys[3])
        for i in range(3):  # a brick tipped on its end, corner up
            vline(img, 1 + i, 2 + i, 4, toys[0])
            px(img, 1 + i, 1 + i, shade(toys[0], 40))
        toy_brick(img, 5, 2, 3, toys[1])
    return img


def cactus(variant):
    """A spiky cactus in a little terracotta pot, standing on the surface."""
    img = new(8, 8)
    bx(img, 1, 5, 6, 3, P["pot2"], P["pot3"], P["pot1"])
    hline(img, 1, 6, 5, P["pot3"])
    if variant == 0:  # a tall column with an arm
        rect(img, 3, 0, 2, 5, P["cac2"])
        vline(img, 3, 0, 4, P["cac3"])
        rect(img, 5, 2, 2, 1, P["cac2"])
        vline(img, 6, 1, 2, P["cac2"])
        spines = ((2, 1), (5, 0), (2, 3), (5, 4), (7, 1), (4, 2))
    else:  # a round barrel cactus
        ellipse(img, 1, 1, 6, 5, P["cac2"])
        vline(img, 3, 1, 4, P["cac3"])
        vline(img, 5, 2, 4, P["cac1"])
        px(img, 4, 0, P["f2"])  # a pink flower on top
        spines = ((0, 2), (7, 2), (1, 0), (6, 1), (0, 4), (7, 4))
    for x, y in spines:
        px(img, x, y, P["spine"])
    return img


def mirror_shards(variant):
    """Jagged shards of a broken mirror stuck in a splinter of gilt frame: for
    walls and ceilings that Thick Coat is no help with."""
    img = new(8, 8)
    glass, bright, edge = (150, 186, 206), (232, 246, 252), (78, 104, 130)
    shards = ((1, 2, 1), (4, 0, 2), (7, 3, 1)) if variant == 0 else ((0, 3, 1), (3, 1, 1), (6, 0, 2))
    for x, top, half in shards:
        for y in range(top, 7):
            w = min(half, (y - top + 1) // 2)
            for dx in range(-w, w + 1):
                px(img, x + dx, y, bright if dx < 0 or y == top else (glass if dx == 0 else edge))
    hline(img, 0, 7, 6, (222, 176, 84))  # the frame
    hline(img, 0, 7, 7, (150, 106, 48))
    return img


def make_hazards():
    for v in range(2):
        save(mirror_shards(v), HAZARDS, "Mirror_%d" % (v + 1))
        save(bricks(v), HAZARDS, "Bricks_%d" % (v + 1))
        save(cactus(v), HAZARDS, "Cactus_%d" % (v + 1))


# --- Props: windows and light ----------------------------------------------------------

def sash_window():
    """A tall sash window with velvet curtains and a pelmet. The glass is
    left clear (16x24 here, 2x3 cells) so a hole in the wallpaper behind it
    shows the gardens; glazing bars and the meeting rail are drawn."""
    img = new(30, 32)
    gx, gy = 7, 4  # top left of the glass
    bx(img, gx - 1, gy - 1, 18, 26, P["sash"])
    rect(img, gx, gy, 16, 24, CLEAR)
    hline(img, gx, gx + 15, gy + 11, P["sash"])  # meeting rail
    hline(img, gx, gx + 15, gy + 12, P["p2"])
    for x in (gx + 7, gx + 8):
        vline(img, x, gy, gy + 23, P["sash"] if x == gx + 7 else P["p2"])
    bx(img, gx - 2, gy + 24, 20, 3, P["p4"], P["white"], P["p2"])  # sill
    bx(img, 0, 0, 30, 4, P["velvet2"], P["velvet3"], P["velvet1"])  # pelmet
    for i in range(0, 30, 3):
        px(img, i, 3, P["gold"])  # fringe
    for side in (0, 1):  # curtains, gathered and tied back
        x0 = 0 if side == 0 else 23
        for y in range(4, 31):
            pinch = 1 if 16 <= y <= 18 else 0
            for x in range(7 - pinch * 2):
                xx = x0 + (x if side == 0 else 6 - x - (0 if not pinch else -pinch * 2 + 2))
                c = P["velvet2"] if (x + side) % 3 else P["velvet1"]
                if x == 0:
                    c = P["velvet3"]
                px(img, xx, y, c)
        tie = (x0 + 1, 17) if side == 0 else (x0 + 2, 17)
        hline(img, tie[0], tie[0] + 3, tie[1], P["gold"])
    return img


def sunbeam(h):
    """A slanting shaft of morning sun with dust motes, `h` pixels tall. The
    baker draws it with additive blending, so it brightens whatever is behind
    it like real light. Its top is centred on the image, so placed with the
    same offset as the window above it, it starts right under the glass; it
    slants down to the right (the sun is up to the left)."""
    rng = random.Random(STYLE["seed"] + 53 + h)
    slant = h // 5
    band = 18
    img = new(band + 2 * slant, h)
    for y in range(h):
        x0 = slant + y * slant // h
        fade = 1.0 - y / float(h)
        for i in range(band):
            soft = min(1.0, (min(i, band - 1 - i) + 1) / 4.0)  # soft edges
            a = int(STYLE["sunbeam_alpha"] * soft * (0.3 + 0.7 * fade))
            img.putpixel((x0 + i, y), P["sun"] + (a,))
    for _ in range(h // 5):  # dust motes catching the light
        y = rng.randrange(2, h - 4)
        x = slant + y * slant // h + rng.randrange(2, band - 2)
        img.putpixel((x, y), P["sun_hot"] + (int(STYLE["sunbeam_alpha"] * 1.6),))
    return img


def pendant():
    """A brass gasolier with an etched glass shade, hanging on a chain (hang
    it from the ceiling)."""
    img = new(10, 18)
    for y in range(0, 9):
        px(img, 5, y, P["brass1"] if y % 2 else P["brass2"])
    bx(img, 3, 9, 4, 2, P["brass2"], P["brass3"])
    for i, y in enumerate(range(11, 17)):
        w = 2 + i
        hline(img, 5 - w // 2 - 1, 5 + w // 2, y, P["glass3"] if i < 4 else P["glass2"])
        px(img, 5 - w // 2 - 1, y, P["glass1"])
    hline(img, 1, 8, 17, P["glass1"])
    return img


def wall_sconce():
    """A brass gas bracket on the wall with a tulip glass."""
    img = new(6, 9)
    bx(img, 0, 5, 3, 4, P["brass2"], P["brass3"])
    line(img, 2, 6, 4, 4, P["brass2"])
    grid_paint(img, 2, 0, ["x..x", "xyyx", ".xx."], {"x": P["glass1"], "y": P["glass3"]})
    px(img, 3, 3, P["brass1"])
    return img


# --- Props: living room ------------------------------------------------------------------

def fireplace():
    """A cast-iron fireplace with tiled cheeks and a painted wood mantelpiece,
    unlit on a sunny morning (a few embers in the grate)."""
    img = new(30, 26)
    bx(img, 0, 0, 30, 3, P["p4"], P["white"], P["p2"])  # mantel shelf
    for x0 in (1, 24):  # pilasters
        bx(img, x0, 3, 5, 23, P["p3"], P["p4"], P["p1"])
        hline(img, x0 + 1, x0 + 3, 6, P["p2"])
    bx(img, 6, 3, 18, 4, P["p3"], P["p4"], P["p1"])  # frieze
    rect(img, 6, 7, 18, 19, P["iron2"])  # iron insert
    for x0 in (6, 20):  # tiled cheeks (blue and white)
        for y in range(8, 24, 2):
            hline(img, x0 + 1, x0 + 2, y, P["blue2"])
            hline(img, x0 + 1, x0 + 2, y + 1, P["china"])
    ellipse(img, 10, 9, 10, 10, P["iron1"])  # arched opening
    rect(img, 10, 14, 10, 10, P["iron1"])
    for x in range(11, 19, 2):  # the grate
        vline(img, x, 19, 22, P["iron3"])
    for x, c in ((12, P["ember"]), (15, P["ember"]), (17, P["copper3"])):
        px(img, x, 21, c)
    rect(img, 6, 24, 18, 2, P["iron3"])  # hearth fender
    hline(img, 6, 23, 24, P["brass2"])
    return img


def mantel_clock():
    img = new(9, 7)
    ellipse(img, 1, 0, 7, 6, P["w3"], OUT)
    ellipse(img, 3, 1, 3, 3, P["white"])
    px(img, 4, 2, OUT)
    bx(img, 0, 4, 9, 3, P["w3"], P["w4"], P["w2"])
    return img


def overmantel_mirror():
    img = new(22, 16)
    bx(img, 0, 2, 22, 14, P["brass2"], P["brass3"], P["brass1"])
    rect(img, 2, 4, 18, 10, P["glass1"])
    line(img, 4, 12, 10, 5, P["glass3"])  # reflection streaks
    line(img, 8, 13, 14, 6, P["glass2"])
    grid_paint(img, 8, 0, ["..xxxx..", ".xyyyyx."], {"x": P["brass1"], "y": P["brass3"]})  # crest
    return img


def chesterfield():
    """A deep-buttoned chesterfield sofa in green velvet."""
    img = new(36, 15)
    bx(img, 2, 0, 32, 8, P["velvet2"], P["velvet3"], P["velvet1"])  # back
    for y in (2, 5):
        for x in range(5, 32, 4):
            px(img, x + (y // 5) * 2, y, P["velvet1"])  # buttons
    bx(img, 4, 7, 28, 5, P["velvet2"], P["velvet3"], P["velvet1"])  # seat
    for x0 in (0, 31):  # rolled arms
        bx(img, x0, 3, 5, 9, P["velvet2"], P["velvet3"], P["velvet1"])
        ellipse(img, x0, 2, 5, 4, P["velvet3"], OUT)
    rect(img, 2, 12, 32, 1, P["velvet1"])
    for x in (3, 32):  # turned feet
        vline(img, x, 13, 14, P["o2"])
    return img


def armchair():
    """A chintz wing armchair."""
    img = new(15, 18)
    bx(img, 1, 0, 13, 10, P["chintz2"], shade(P["chintz2"], 20), P["chintz1"])
    for x0 in (0, 11):
        bx(img, x0, 4, 4, 9, P["chintz2"], shade(P["chintz2"], 20), P["chintz1"])
    bx(img, 3, 9, 9, 4, P["chintz2"], shade(P["chintz2"], 20), P["chintz1"])
    for x, y in ((4, 3), (9, 5), (6, 7), (12, 7)):
        px(img, x, y, P["f1"])  # little roses
    for x in (2, 12):
        vline(img, x, 13, 17, P["o2"])
    return img


def piano():
    """An upright piano in rosewood with brass candle sconces."""
    img = new(28, 24)
    bx(img, 0, 0, 28, 14, P["w2"], P["w3"], P["w1"])  # upper case
    rect(img, 4, 3, 20, 8, P["w3"])  # fretwork panel
    for x in range(6, 22, 3):
        vline(img, x, 4, 9, P["w1"])
    bx(img, 0, 13, 28, 3, P["w3"], P["w4"], P["w2"])  # key cover lip
    hline(img, 1, 26, 16, P["white"])  # keys
    hline(img, 1, 26, 17, P["white"])
    for x in range(2, 26, 2):
        if x % 7 not in (0, 3):
            px(img, x, 16, P["black"])
    bx(img, 1, 18, 26, 6, P["w2"], P["w3"], P["w1"])  # lower case
    for x in (2, 25):
        vline(img, x, 18, 23, P["w1"])
    for x in (2, 24):  # sconces
        px(img, x, 7, P["brass3"])
        px(img, x, 8, P["brass2"])
        px(img, x, 6, P["white"])
    return img


def plant_stand():
    """An aspidistra in a china pot on a tall mahogany stand."""
    img = new(12, 28)
    for i in range(7):  # long leaves arching out
        a = -1.2 + i * 0.4
        for t in range(1, 8):
            x = int(6 + math.sin(a) * t)
            y = int(10 - math.cos(a) * t * 1.2 + t * t * 0.06)
            px(img, x, y, P["leaf"] if t < 6 else P["leaf2"])
            px(img, x + 1, y, P["leaf2"])
    bx(img, 3, 10, 6, 4, P["china"], P["white"], P["blue2"])  # pot
    hline(img, 4, 7, 12, P["blue"])
    bx(img, 2, 14, 8, 2, P["w3"], P["w4"], P["w2"])  # stand top
    vline(img, 5, 16, 25, P["w3"])
    vline(img, 6, 16, 25, P["w2"])
    hline(img, 2, 9, 26, P["w2"])  # splayed feet
    px(img, 2, 27, P["w1"])
    px(img, 9, 27, P["w1"])
    return img


def painting(kind):
    """A landscape or a still life in a gilt frame."""
    w, h = (18, 13) if kind == "Landscape" else (12, 15)
    img = new(w, h)
    bx(img, 0, 0, w, h, P["brass2"], P["brass3"], P["brass1"])
    if kind == "Landscape":
        rect(img, 2, 2, w - 4, 5, P["sky_bottom"])
        rect(img, 2, 7, w - 4, h - 9, P["tree2"])
        ellipse(img, 4, 4, 6, 5, P["tree1"])
        hline(img, 2, w - 3, 7, P["tree3"])
        px(img, 13, 3, P["sun_hot"])
    else:  # flowers in a vase on a dark ground
        rect(img, 2, 2, w - 4, h - 4, P["w1"])
        bx(img, 4, 8, 4, 4, P["china"], P["white"], P["blue2"])
        for x, y, c in ((4, 4, P["f2"]), (6, 3, P["gold"]), (7, 5, P["f1"]), (5, 6, P["leaf"])):
            px(img, x, y, c)
            px(img, x + 1, y, shade(c, -20))
    return img


# --- Props: hall and study --------------------------------------------------------------

def grandfather_clock():
    img = new(11, 40)
    grid_paint(img, 1, 0, ["..xxxxx..", ".xyyyyyx.", "xyyyyyyyx"], {"x": OUT, "y": P["w3"]})  # hood crest
    bx(img, 0, 3, 11, 11, P["w3"], P["w4"], P["w2"])  # hood
    ellipse(img, 2, 5, 7, 7, P["p4"], P["brass2"])  # dial
    px(img, 5, 6, OUT)
    px(img, 5, 7, OUT)
    px(img, 6, 8, OUT)
    bx(img, 1, 14, 9, 19, P["w2"], P["w3"], P["w1"])  # trunk
    rect(img, 4, 16, 3, 12, P["w1"])  # door window
    ellipse(img, 4, 24, 3, 3, P["brass3"])  # pendulum
    vline(img, 5, 16, 24, P["brass2"])
    bx(img, 0, 33, 11, 7, P["w3"], P["w4"], P["w2"])  # plinth
    return img


def coat_stand():
    """A bentwood coat stand with a coat, a scarf and a bowler hat."""
    img = new(12, 32)
    vline(img, 6, 2, 29, P["o2"])
    vline(img, 5, 2, 29, P["o3"])
    for x0, x1 in ((2, 5), (10, 7)):  # hooks
        line(img, x0, 4, x1, 6, P["o2"])
    line(img, 1, 31, 5, 27, P["o2"])  # feet
    line(img, 10, 31, 6, 27, P["o2"])
    rect(img, 1, 6, 5, 13, P["slate1"])  # a grey coat
    vline(img, 1, 7, 18, shade(P["slate1"], -20))
    hline(img, 1, 5, 6, P["slate2"])
    for y in range(6, 15):  # a striped scarf
        px(img, 8, y, P["c3"] if y % 3 else P["gold"])
        px(img, 9, y, P["c3"] if y % 3 else P["gold"])
    grid_paint(img, 3, 0, [".xxxx.", "xxxxxx"], {"x": P["black"]})  # bowler
    return img


def umbrella_stand():
    img = new(8, 14)
    bx(img, 1, 6, 6, 8, P["china"], P["white"], P["blue2"])
    hline(img, 2, 5, 9, P["blue"])
    line(img, 2, 6, 1, 0, P["black"])  # umbrellas and a stick
    px(img, 0, 0, P["black"])
    line(img, 5, 6, 6, 1, P["o2"])
    px(img, 7, 1, P["o2"])
    return img


def barometer():
    img = new(7, 16)
    bx(img, 1, 0, 5, 16, P["w3"], P["w4"], P["w2"])
    ellipse(img, 0, 8, 7, 7, P["brass2"])
    ellipse(img, 1, 9, 5, 5, P["p4"])
    line(img, 3, 11, 4, 10, OUT)
    px(img, 3, 3, P["p4"])
    vline(img, 3, 2, 6, P["glass1"])
    return img


def desk():
    """A pedestal desk with a green leather top, an inkwell and papers."""
    img = new(28, 16)
    bx(img, 0, 3, 28, 3, P["w3"], P["w4"], P["w2"])
    hline(img, 2, 25, 3, P["velvet3"])  # leather top edge
    for x0 in (1, 19):  # pedestals with drawers
        bx(img, x0, 6, 8, 10, P["w2"], P["w3"], P["w1"])
        for y in (8, 11, 14):
            hline(img, x0 + 1, x0 + 6, y - 1, P["w1"])
            px(img, x0 + 4, y, P["brass3"])
    rect(img, 9, 6, 10, 2, P["w2"])  # middle drawer
    px(img, 14, 7, P["brass3"])
    rect(img, 8, 1, 5, 2, P["white"])  # papers
    hline(img, 8, 12, 1, P["p3"])
    rect(img, 16, 1, 2, 2, P["black"])  # inkwell and quill
    line(img, 18, 0, 20, -2, P["white"])
    return img


def desk_lamp():
    """A green-shaded banker's lamp, lit; put LampGlow on the same cell."""
    img = new(8, 8)
    grid_paint(img, 0, 1, [".xxxxxx.", "xyyyyyyx", "zzzzzzzz"], {"x": P["green1"], "y": P["green2"],
                                                                  "z": P["sun"]})
    vline(img, 4, 4, 6, P["brass2"])
    hline(img, 2, 6, 7, P["brass2"])
    hline(img, 1, 6, 0, P["green3"])
    return img


def globe():
    img = new(11, 18)
    ellipse(img, 1, 0, 9, 9, P["blue2"], OUT)
    for x, y in ((3, 2), (4, 3), (6, 5), (7, 4), (4, 6), (5, 6)):
        px(img, x, y, P["chintz2"])  # land
    line(img, 0, 4, 5, 10, P["brass2"])  # meridian ring
    line(img, 5, -1, 10, 4, P["brass2"])
    vline(img, 5, 9, 14, P["w3"])
    line(img, 1, 17, 5, 14, P["w3"])
    line(img, 9, 17, 5, 14, P["w3"])
    px(img, 5, 17, P["w2"])
    return img


def glazed_bookcase():
    """A tall mahogany bookcase with glazed doors: the books are behind
    glass, so it doesn't look like the open bookshelves the cat stands on."""
    rng = random.Random(STYLE["seed"] + 310)
    img = new(22, 36)
    bx(img, 0, 0, 22, 36, P["w2"], P["w3"], P["w1"])
    hline(img, 0, 21, 2, P["w4"])  # cornice
    for y0 in (4, 13, 22):  # three shelves of books
        x = 2
        while x < 20:
            w = rng.choice((1, 1, 2))
            top = y0 + rng.randrange(0, 3)
            c = P["book"][rng.randrange(len(P["book"]))]
            for i in range(w):
                if x + i < 20:
                    vline(img, x + i, top, y0 + 7, c)
            x += w
        hline(img, 2, 19, y0 + 8, P["w1"])
    for x0 in (2, 11):  # the glass: a pale sheen over the books
        for y in range(4, 31):
            for x in range(x0, x0 + 9):
                if (x - y) % 7 == 0:
                    px(img, x, y, P["glass2"])
        vline(img, x0 + 8, 4, 30, P["w3"])
    vline(img, 10, 4, 30, P["w3"])
    vline(img, 11, 4, 30, P["w1"])
    px(img, 9, 17, P["brass3"])
    px(img, 12, 17, P["brass3"])
    bx(img, 1, 31, 20, 5, P["w3"], P["w4"], P["w2"])  # cupboard base
    return img


def library_ladder():
    """A library ladder with brass hooks at the top (climbable, no stamina)."""
    img = new(7, 32)
    vline(img, 0, 0, 31, P["o2"])
    vline(img, 6, 0, 31, P["o2"])
    vline(img, 1, 0, 31, P["o3"])
    for y in range(2, 32, 5):
        hline(img, 1, 5, y, P["o4"])
    px(img, 0, 0, P["brass3"])
    px(img, 6, 0, P["brass3"])
    return img


# --- Props: kitchen ----------------------------------------------------------------------

def kitchen_range():
    """A black-leaded cast-iron range in the chimney breast: oven doors, a
    hob with a kettle on it, and a brass rail."""
    img = new(32, 28)
    bx(img, 0, 0, 32, 4, P["p3"], P["p4"], P["p1"])  # mantel shelf
    rect(img, 1, 4, 30, 24, P["b2"])  # the chimney recess, brick
    for y in range(5, 28, 3):
        hline(img, 1, 30, y, P["b1"])
    bx(img, 2, 12, 28, 16, P["iron2"], P["iron3"], P["iron1"])
    hline(img, 2, 29, 12, P["iron3"])  # hob
    for x0 in (4, 20):  # oven doors with brass handles
        bx(img, x0, 16, 8, 9, P["iron1"], P["iron2"])
        hline(img, x0 + 2, x0 + 5, 18, P["brass3"])
    bx(img, 13, 17, 6, 6, P["iron1"], P["iron2"])  # the fire box
    hline(img, 14, 17, 21, P["ember"])
    hline(img, 2, 29, 26, P["brass2"])  # rail
    return img


def kettle():
    img = new(8, 7)
    ellipse(img, 1, 2, 6, 5, P["copper2"], OUT)
    px(img, 2, 3, P["copper3"])
    grid_paint(img, 2, 0, ["xxxx", "x..x"], {"x": P["iron2"]})  # handle
    line(img, 6, 4, 7, 2, P["copper1"])  # spout
    return img


def copper_pans():
    """A rail of copper pans and a ladle (hang it on the wall)."""
    img = new(26, 12)
    hline(img, 0, 25, 0, P["iron2"])
    for x0, d in ((1, 6), (9, 8), (19, 5)):
        vline(img, x0 + d // 2, 1, 2, P["iron2"])
        line(img, x0 + d // 2, 2, x0 + d // 2, 4, P["copper1"])
        ellipse(img, x0, 4, d, d, P["copper2"], OUT)
        px(img, x0 + 2, 5, P["copper3"])
    vline(img, 17, 1, 8, P["iron3"])  # ladle
    ellipse(img, 16, 8, 3, 3, P["iron3"])
    return img


def welsh_dresser():
    """A kitchen dresser: plate rack above, with blue and white china, and
    cupboards below."""
    img = new(28, 40)
    bx(img, 0, 0, 28, 3, P["o3"], P["o4"], P["o2"])
    bx(img, 1, 3, 26, 19, P["o2"], P["o3"], P["o1"])
    for y in (9, 15, 21):  # plate shelves
        hline(img, 2, 25, y, P["o4"])
    for row, y in enumerate((3, 10, 16)):
        for x in range(3, 25, 5):
            if (x + row) % 3 == 0:  # jugs and cups
                bx(img, x, y + 2, 3, 3, P["china"], P["white"], P["blue2"])
            else:  # plates on edge
                ellipse(img, x, y, 5, 6, P["china"], P["blue2"])
                px(img, x + 2, y + 2, P["blue"])
    bx(img, 0, 22, 28, 3, P["o4"], P["o5"], P["o2"])  # worktop
    bx(img, 1, 25, 26, 15, P["o3"], P["o4"], P["o2"])
    for x0 in (2, 15):
        bx(img, x0, 27, 11, 11, P["o3"], P["o4"], P["o2"])
        px(img, x0 + (9 if x0 == 2 else 1), 32, P["brass3"])
    return img


def butler_sink():
    """A white butler sink on brick piers with a brass tap."""
    img = new(22, 22)
    grid_paint(img, 9, 0, ["xxx.", "..x.", "..xx", "...x"], {"x": P["brass2"]})
    bx(img, 1, 5, 20, 7, P["china"], P["white"], P["tile2"])
    hline(img, 3, 18, 7, P["tile2"])
    for x0 in (2, 15):  # brick piers
        rect(img, x0, 12, 5, 10, P["red2"])
        for y in range(13, 22, 2):
            hline(img, x0, x0 + 4, y, P["red1"])
        vline(img, x0, 12, 21, OUT)
        vline(img, x0 + 4, 12, 21, OUT)
    hline(img, 7, 14, 14, P["o3"])  # a shelf between them with a bucket
    bx(img, 9, 15, 4, 5, P["iron3"], P["slate3"])
    return img


def kitchen_table():
    """A scrubbed pine table with a teapot and a loaf on it."""
    img = new(30, 18)
    bx(img, 0, 5, 30, 3, P["o4"], P["o5"], P["o3"])
    for x in (2, 26):
        rect(img, x, 8, 2, 10, P["o3"])
        vline(img, x, 8, 17, P["o2"])
    rect(img, 4, 8, 22, 2, P["o3"])  # apron
    ellipse(img, 6, 0, 7, 5, P["blue2"], OUT)  # teapot
    px(img, 5, 2, P["blue2"])
    px(img, 13, 2, P["blue"])
    ellipse(img, 18, 1, 8, 4, P["o4"], P["o2"])  # loaf
    hline(img, 20, 23, 2, P["o5"])
    return img


def ladder_chair():
    img = new(9, 18)
    for x in (0, 6):
        vline(img, x, 0, 17, P["o2"])
    for y in (1, 3, 5):
        hline(img, 1, 5, y, P["o3"])
    bx(img, 0, 9, 9, 2, P["o3"], P["o4"], P["o2"])
    vline(img, 8, 11, 17, P["o2"])
    return img


def wall_clock():
    img = new(9, 9)
    ellipse(img, 0, 0, 9, 9, P["w3"], OUT)
    ellipse(img, 1, 1, 7, 7, P["p4"])
    vline(img, 4, 2, 4, OUT)
    hline(img, 4, 6, 4, OUT)
    return img


def cat_basket():
    """A wicker cat basket with a cushion: the cat's own spot."""
    img = new(16, 8)
    ellipse(img, 0, 1, 16, 10, P["o4"], OUT)
    rect(img, 0, 7, 16, 1, CLEAR)
    for x in range(1, 15, 2):
        vline(img, x, 3, 6, P["o3"])
    ellipse(img, 3, 1, 10, 4, P["c3"])
    hline(img, 4, 11, 2, P["f3"])
    hline(img, 1, 14, 7, P["o2"])
    return img


def food_bowl():
    img = new(7, 3)
    bx(img, 0, 0, 7, 3, P["blue2"], P["china"], P["blue"])
    hline(img, 1, 5, 0, P["chintz1"])  # biscuits
    return img


def door_frame(img, w, h):
    """A painted architrave round a doorway that reaches the floor."""
    bx(img, 0, 0, w, 4, P["p3"], P["p4"], P["p2"])
    for x in (0, w - 3):
        rect(img, x, 4, 3, h - 4, P["p3"])
        vline(img, x, 4, h - 1, P["p4"] if x == 0 else P["p2"])
        vline(img, x + (2 if x == 0 else 0), 4, h - 1, OUT)


def panels(img, spots, dark, mid, light):
    for x, y, w, h in spots:
        rect(img, x, y, w, h, dark)
        rect(img, x + 1, y + 1, w - 1, h - 1, mid)
        hline(img, x + 1, x + w - 1, y + h - 1, light)
        vline(img, x + w - 1, y + 1, y + h - 1, light)


def front_door():
    """The front door, from inside: tall, bolted top and bottom, a stained
    glass sun over it, its handle far out of a cat's reach."""
    w, h = 30, 62
    img = new(w, h)
    door_frame(img, w, h)
    rect(img, 3, 4, 24, 12, P["glass2"])  # the fanlight
    cx, cy = 14.5, 16
    for y in range(4, 16):
        for x in range(3, 27):
            a, d = math.atan2(cy - y, x - cx), math.hypot(x - cx, cy - y)
            if d < 4:
                c = P["brass3"]
            else:
                c = [P["glass3"], P["f3"], P["glass1"], P["green3"]][int(a / math.pi * 8) % 4]
            px(img, x, y, c)
            if abs(a / math.pi * 8 - round(a / math.pi * 8)) < 0.09 and d >= 4:
                px(img, x, y, P["iron2"])
    hline(img, 3, 26, 16, OUT)
    rect(img, 3, 17, 24, h - 17, P["green1"])
    vline(img, 3, 17, h - 1, P["green2"])
    panels(img, [(6, 21, 8, 14), (16, 21, 8, 14), (6, 41, 8, 16), (16, 41, 8, 16)], OUT, P["green2"], P["green3"])
    rect(img, 11, 37, 8, 2, P["brass2"])  # the letterbox
    hline(img, 11, 18, 37, P["brass3"])
    ellipse(img, 22, 34, 4, 4, P["brass2"], OUT)
    for y in (19, 58):  # bolts
        rect(img, 22, y, 5, 2, P["brass1"])
        px(img, 23, y, P["brass3"])
    return img


def inner_door():
    """A panelled door to a room there's no going into yet."""
    w, h = 28, 58
    img = new(w, h)
    door_frame(img, w, h)
    rect(img, 3, 4, 22, h - 4, P["w3"])
    vline(img, 3, 4, h - 1, P["w4"])
    panels(img, [(6, 8, 7, 18), (15, 8, 7, 18), (6, 34, 7, 18), (15, 34, 7, 18)], P["w1"], P["w2"], P["w4"])
    ellipse(img, 20, 28, 4, 4, P["brass2"], OUT)
    px(img, 21, 29, P["brass3"])
    hline(img, 3, 24, h - 1, OUT)  # nothing but dark under it
    return img


def back_door():
    """The kitchen's back door: glazed, with a cat flap, screwed shut."""
    w, h = 28, 58
    img = new(w, h)
    door_frame(img, w, h)
    rect(img, 3, 4, 22, h - 4, P["d2"])
    vline(img, 3, 4, h - 1, P["d4"])
    for x in (6, 15):
        for y in (8, 17):
            rect(img, x, y, 7, 7, P["glass1"])
            line(img, x + 1, y + 5, x + 5, y + 1, P["glass3"])
            for a, b in (((x - 1, y - 1), (x + 7, y - 1)), ((x - 1, y + 7), (x + 7, y + 7)), ((x - 1, y - 1), (x - 1, y + 7)), ((x + 7, y - 1), (x + 7, y + 7))):
                line(img, a[0], a[1], b[0], b[1], P["d1"])
    ellipse(img, 21, 29, 4, 4, P["brass2"], OUT)
    rect(img, 4, 27, 16, 4, P["iron2"])  # the bolt, shot
    hline(img, 4, 19, 27, P["iron3"])
    # The flap: two boards across it, and a screw at each end.
    bx(img, 8, 41, 12, 13, P["d1"], P["d3"], P["d1"])
    rect(img, 10, 44, 8, 8, P["iron1"])
    for y in (45, 49):
        bx(img, 6, y, 16, 3, P["o4"], P["o5"], P["o3"])
        for x in (7, 20):
            px(img, x, y + 1, P["iron1"])
    return img


def hall_table():
    img = new(24, 17)
    bx(img, 0, 0, 24, 3, P["w3"], P["w4"], P["w2"])
    rect(img, 2, 3, 20, 4, P["w2"])
    hline(img, 2, 21, 6, OUT)
    px(img, 12, 4, P["brass3"])
    for x in (2, 19):
        rect(img, x, 7, 3, 9, P["w3"])
        vline(img, x + 2, 7, 15, P["w1"])
    hline(img, 1, 5, 16, OUT)
    hline(img, 18, 22, 16, OUT)
    return img


def plinth():
    """What something too precious to touch is stood on."""
    img = new(20, 14)
    bx(img, 0, 0, 20, 3, P["p4"], P["white"], P["p2"])
    rect(img, 3, 3, 14, 8, P["p3"])
    for x in (5, 9, 13):
        vline(img, x, 4, 10, P["p2"])
        vline(img, x + 1, 4, 10, P["p4"])
    vline(img, 3, 3, 10, OUT)
    vline(img, 16, 3, 10, OUT)
    bx(img, 1, 10, 18, 4, P["p3"], P["p4"], P["p1"])
    return img


def rug():
    img = new(48, 2)
    rect(img, 0, 0, 48, 2, P["blue"])
    for x in range(2, 46, 4):
        px(img, x, 0, P["gold"])
    hline(img, 0, 47, 1, P["c2"])
    for x in (0, 47):
        vline(img, x, 0, 1, P["p4"])
    return img


def make_props():
    props = {
        # Windows and light
        "SashWindow": sash_window(),
        "Sunbeam": sunbeam(70),
        "SunbeamShort": sunbeam(44),
        "Pendant": pendant(),
        "Sconce": wall_sconce(),
        "SconceGlow": glow(14, 14, P["sconce"], STYLE["sconce_glow"]),
        "LampGlow": glow(40, 30, P["sun"], STYLE["lamp_glow"]),
        # Living room
        "Fireplace": fireplace(),
        "MantelClock": mantel_clock(),
        "Mirror": overmantel_mirror(),
        "Sofa": chesterfield(),
        "Armchair": armchair(),
        "Piano": piano(),
        "PlantStand": plant_stand(),
        "Landscape": painting("Landscape"),
        "StillLife": painting("StillLife"),
        # Hall and study
        "GrandfatherClock": grandfather_clock(),
        "CoatStand": coat_stand(),
        "UmbrellaStand": umbrella_stand(),
        "Barometer": barometer(),
        "Desk": desk(),
        "DeskLamp": desk_lamp(),
        "Globe": globe(),
        "Bookcase": glazed_bookcase(),
        "Ladder": library_ladder(),
        # Kitchen
        "Range": kitchen_range(),
        "Kettle": kettle(),
        "CopperPans": copper_pans(),
        "Dresser": welsh_dresser(),
        "Sink": butler_sink(),
        "Table": kitchen_table(),
        "Chair": ladder_chair(),
        "WallClock": wall_clock(),
        "CatBasket": cat_basket(),
        "FoodBowl": food_bowl(),
        # The introduction's rooms
        "FrontDoor": front_door(),
        "InnerDoor": inner_door(),
        "BackDoorInside": back_door(),
        "HallTable": hall_table(),
        "Plinth": plinth(),
        "Rug": rug(),
    }
    for name, img in props.items():
        save(img, PROPS, name)


# --- Background layers: the back gardens -----------------------------------------------

W = 320


def make_sky():
    rng = random.Random(STYLE["seed"] + 20)
    img = new(W, 180)
    ordered_gradient(img, P["sky_top"], P["sky_bottom"])
    paste(img, glow(80, 80, P["sun_hot"], 110, falloff=1.4), 30, 8)  # morning sun, high
    ellipse(img, 62, 40, 16, 16, P["sun_hot"])
    for _ in range(6):  # fluffy cumulus, flat-bottomed
        cx, cy = rng.randrange(W), rng.randrange(30, 120)
        n = rng.randrange(3, 6)
        for i in range(n):
            r = rng.randrange(6, 12)
            ox = cx + i * 9 - n * 4
            for dx in range(-r, r):
                h = int(math.sqrt(max(0, r * r - dx * dx)))
                for dy in range(-h, 1):
                    xx = (ox + dx) % W
                    px(img, xx, cy + dy, P["cloud"] if dy < -2 else P["cloud2"])
    save(img, BACKGROUNDS, "Sky")


def stock_brick(img, x0, y0, w, h, rng):
    """London stock brick: sandy, with faint courses and dark flecks."""
    rect(img, x0, y0, w, h, P["stock2"])
    for y in range(y0, y0 + h):
        if (y - y0) % 4 == 3:
            for x in range(x0, x0 + w):
                if x % 2 == 0:
                    px(img, x % W, y, P["stock1"])
    for _ in range(w * h // 18):
        px(img, (x0 + rng.randrange(w)) % W, y0 + rng.randrange(h), rng.choice((P["stock1"], P["stock3"])))


def sash(img, x, y, w, h):
    """A white sash window reflecting the sky."""
    rect(img, x, y, w, h, P["sash"])
    rect(img, x + 1, y + 1, w - 2, h - 2, P["pane"])
    hline(img, x + 1, x + w - 2, y + h // 2, P["sash"])
    px(img, x + 2, y + 2, P["pane2"])
    px(img, x + 2, y + h // 2 + 2, P["pane2"])
    hline(img, x - 1, x + w, y + h, P["stock3"])  # sill


def terrace_backs(img, base, rng):
    """The backs of the next terrace: stock-brick houses with slate roofs,
    chimney stacks on the party walls, white sash windows, and lower back
    additions with lean-to roofs. Tiles left to right."""
    house_w = 40
    roof = base - 80
    for i in range(W // house_w):
        x0 = i * house_w
        stock_brick(img, x0, roof, house_w, img.height - roof, rng)
        for k in range(14):  # rear roof slope, slates in rows
            c = P["slate2"] if k % 3 else P["slate1"]
            hline(img, x0, x0 + house_w - 1, roof - 1 - k, c)
        hline(img, x0, x0 + house_w - 1, roof - 15, P["slate3"])  # ridge
        hline(img, x0, x0 + house_w - 1, roof, P["iron2"])  # gutter
        sash(img, x0 + 7, roof + 10, 8, 13)
        sash(img, x0 + 25, roof + 10, 8, 13)
        ax = x0 + (22 if i % 2 else 2)  # back addition
        top = base - 40
        stock_brick(img, ax, top, 16, img.height - top, rng)
        for k in range(16):  # lean-to roof falling away from the house
            vline(img, ax + k, top - 6 + k // 3, top - 1, P["slate2"] if k % 2 else P["slate1"])
        sash(img, ax + 4, top + 8, 7, 11)
        dx = x0 + (18 if i % 2 else 20)  # downpipe
        vline(img, dx, roof + 1, img.height - 1, P["iron2"])
    for i in range(W // house_w):  # chimney stacks on the party walls
        cx = i * house_w - 5
        for x in range(cx, cx + 10):
            vline(img, x % W, roof - 30, roof - 15, P["stock1"] if x in (cx, cx + 9) else P["stock2"])
        hline(img, cx - 1, cx + 10, roof - 30, P["stock3"])
        for k in range(3):
            rect(img, (cx + 1 + k * 3) % W, roof - 34, 2, 4, P["pot2"])


def make_far():
    rng = random.Random(STYLE["seed"] + 21)
    img = new(W, 240)
    terrace_backs(img, 200, rng)
    save(img, BACKGROUNDS, "Far")


def make_mid():
    """Nearer: the back gardens, divided by brick walls, with washing lines,
    pear trees and sheds on the lawns, and the garden wall along the front."""
    rng = random.Random(STYLE["seed"] + 22)
    img = new(W, 300)
    ground = 250
    for y in range(ground, 300):  # lawns, mown in stripes
        for x in range(W):
            px(img, x, y, P["lawn"] if (x // 10) % 2 else P["lawn2"])
    for gx in range(0, W, 80):
        for x in range(gx + 8, gx + 72):  # washing line, sagging between posts
            sag = int(4 * math.sin((x - gx - 8) / 64 * math.pi))
            px(img, x, ground - 34 + sag, P["iron3"])
        for p in (gx + 8, gx + 71):
            vline(img, p, ground - 35, ground, P["o2"])
        x = gx + 14
        while x < gx + 66:
            c = P["washing"][rng.randrange(len(P["washing"]))]
            w = rng.randrange(5, 10)
            h = rng.randrange(6, 14)
            sag = int(4 * math.sin((x - gx - 8) / 64 * math.pi))
            rect(img, x, ground - 33 + sag, w, h, c)
            hline(img, x, x + w - 1, ground - 33 + sag, shade(c, -24))
            vline(img, x + w - 1, ground - 32 + sag, ground - 34 + sag + h, shade(c, -12))
            x += w + rng.randrange(2, 6)
        if (gx // 80) % 2 == 0:  # a pear tree
            tx = gx + 40
            rect(img, tx, ground - 18, 3, 18, P["o1"])
            ellipse(img, tx - 18, ground - 56, 38, 40, P["tree2"])
            ellipse(img, tx - 12, ground - 52, 24, 22, P["tree3"])
            for _ in range(7):
                px(img, tx - 14 + rng.randrange(28), ground - 50 + rng.randrange(26), P["gold"])
        else:  # a shed
            sx = gx + 48
            rect(img, sx, ground - 22, 22, 22, P["o2"])
            for k in range(0, 22, 3):
                vline(img, sx + k, ground - 22, ground - 1, P["o1"])
            for k in range(3):
                hline(img, sx - 2, sx + 23, ground - 23 - k, P["slate1"] if k else P["slate2"])
            rect(img, sx + 7, ground - 16, 7, 6, P["pane2"])
        for x in range(gx + 2, gx + 78):  # flower border at the back of the lawn
            if rng.random() < 0.6:
                px(img, x, ground, rng.choice((P["f2"], P["gold"], P["blue2"], P["tree3"], P["white"])))
                px(img, x, ground + 1, P["tree1"])
    for wx in range(0, W, 80):  # walls between the gardens
        for y in range(ground - 16, 300):
            hline(img, wx, wx + 4, y, P["red1"] if (y // 3) % 2 else P["red2"])
        hline(img, wx - 1, wx + 5, ground - 17, P["red3"])
    front = 276  # our own garden wall along the bottom, with coping
    for y in range(front, 300):
        for x in range(W):
            mortar = (y - front) % 4 == 3 or (x + ((y - front) // 4) * 4) % 8 == 0
            px(img, x, y, P["red1"] if mortar else P["red2"])
    hline(img, 0, W - 1, front - 2, P["red3"])
    hline(img, 0, W - 1, front - 1, P["red2"])
    save(img, BACKGROUNDS, "Mid")


def make_backgrounds():
    make_sky()
    make_far()
    make_mid()


if __name__ == "__main__":
    make_tiles()
    make_soft_blocks()
    make_hazards()
    make_props()
    make_backgrounds()
    print("House art written to assets/tilesets/house and assets/backgrounds/house")
