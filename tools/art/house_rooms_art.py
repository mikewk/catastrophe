#!/usr/bin/env python3
"""The furniture of the house's further rooms (the introduction): the study,
the conservatory, the music room, the nursery and the long gallery. The same
way as tools/art/house_art.py, whose palette it uses: at half size, shown at
2x, each standing on its image's bottom edge (or hung, for what's on a wall).

    python3 tools/art/house_rooms_art.py, then godot --headless --import

Output: assets/tilesets/house/Props/<Name>.png
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from house_art import OUT, P, PROPS, bx  # noqa: E402
from pixelkit import CLEAR, ellipse, hline, line, mix, new, px, rect, save, shade, vline  # noqa: E402


def pot(img, x, y, w, h):
    """A terracotta pot with a rim."""
    bx(img, x + 1, y + 2, w - 2, h - 2, P["pot2"], P["pot3"], P["pot1"])
    bx(img, x, y, w, 3, P["pot3"], shade(P["pot3"], 18), P["pot2"])


# --- The conservatory ------------------------------------------------------------------

def palm():
    img = new(30, 44)
    for y in range(12, 36):  # a leaning, ringed trunk
        x = 14 + round(math.sin(y * 0.11) * 1.6)
        rect(img, x, y, 3, 1, P["o3"] if y % 3 else P["o1"])
        px(img, x, y, P["o4"])
    for a, long in ((-2.9, 13), (-2.35, 14), (-1.8, 11), (-1.3, 11), (-0.75, 14), (-0.2, 13), (0.35, 9), (2.8, 9)):
        for t in range(1, long):
            x = 15 + math.cos(a) * t
            y = 11 + math.sin(a) * t + t * t * 0.045
            px(img, round(x), round(y), P["cac1"])
            for side in (-1, 1):  # fronds
                if t > 2:
                    px(img, round(x + side * 0.6), round(y + 1.4), P["cac2"] if side < 0 else P["cac3"])
    pot(img, 8, 34, 14, 10)
    return img


def fern():
    img = new(20, 20)
    rng = random.Random(4)
    for i in range(11):
        a = -2.9 + i * 0.27
        for t in range(1, 10):
            x, y = 10 + math.cos(a) * t, 11 + math.sin(a) * t + t * t * 0.09
            px(img, round(x), round(y), rng.choice((P["leaf"], P["leaf2"], P["tree3"])))
            px(img, round(x), round(y) + 1, P["leaf2"])
    pot(img, 5, 12, 10, 8)
    return img


def orange_tree():
    img = new(20, 34)
    vline(img, 9, 14, 26, P["o2"])
    vline(img, 10, 14, 26, P["o1"])
    ellipse(img, 1, 0, 18, 17, P["tree1"], OUT)
    ellipse(img, 3, 1, 12, 9, P["tree2"])
    rng = random.Random(9)
    for _ in range(26):
        x, y = rng.randint(3, 16), rng.randint(2, 14)
        if (x - 9.5) ** 2 + (y - 8) ** 2 < 56:
            px(img, x, y, rng.choice((P["tree3"], P["tree1"])))
    for x, y in ((5, 5), (12, 4), (8, 10), (14, 9), (4, 11), (11, 13)):
        rect(img, x, y, 2, 2, P["ember"])
        px(img, x, y, P["chintz2"])
    bx(img, 3, 25, 14, 9, P["tile"], P["white"], P["tile2"])  # a white tub
    vline(img, 7, 26, 32, P["tile2"])
    vline(img, 12, 26, 32, P["tile2"])
    return img


def birdcage():
    """Empty, on a stand, its door open."""
    img = new(16, 36)
    ellipse(img, 1, 3, 14, 13, CLEAR, P["brass1"])
    rect(img, 1, 9, 14, 8, CLEAR)
    for x in (1, 4, 7, 8, 11, 14):
        top = 3 + round(abs(x - 7.5) ** 2 * 0.09)
        vline(img, x, top, 16, P["brass2"] if x % 2 else P["brass3"])
    hline(img, 1, 14, 9, P["brass2"])
    bx(img, 0, 16, 16, 3, P["brass2"], P["brass3"], P["brass1"])
    vline(img, 7, 0, 3, P["brass2"])
    px(img, 8, 0, P["brass3"])
    rect(img, 8, 11, 6, 5, CLEAR)  # the way out
    vline(img, 15, 11, 15, P["brass3"])
    hline(img, 3, 6, 12, P["o3"])  # its perch
    vline(img, 7, 19, 32, P["iron3"])
    vline(img, 8, 19, 32, P["iron1"])
    line(img, 2, 35, 7, 31, P["iron2"])
    line(img, 13, 35, 8, 31, P["iron2"])
    return img


def watering_can():
    img = new(16, 11)
    bx(img, 5, 3, 8, 8, P["green2"], P["green3"], P["green1"])
    line(img, 4, 8, 1, 3, P["green3"])
    line(img, 5, 9, 1, 4, P["green1"])
    hline(img, 0, 2, 2, P["brass3"])
    for x, y in ((12, 1), (13, 1), (14, 2), (15, 3), (15, 4), (15, 5), (14, 7), (13, 8), (11, 2)):
        px(img, x, y, P["green1"])
    return img


def wicker_chair():
    img = new(20, 24)
    ellipse(img, 1, 0, 18, 20, P["o4"], OUT)  # a peacock back
    for r in range(2, 9, 2):
        ellipse(img, 1 + r, r, 18 - 2 * r, 20 - 2 * r, P["o5"] if r % 4 else P["o4"], P["o3"])
    bx(img, 1, 13, 18, 4, P["d4"], P["p4"], P["d2"])  # cushion
    bx(img, 2, 17, 16, 3, P["o4"], P["o5"], P["o3"])
    for x in (3, 16):
        vline(img, x, 20, 23, P["o2"])
        vline(img, x + (1 if x == 3 else -1), 20, 23, P["o3"])
    return img


def potting_bench():
    """A slatted bench of seedlings."""
    img = new(36, 22)
    rng = random.Random(2)
    for i, x in enumerate((2, 10, 18, 27)):
        for t in range(3 + i % 2 * 2):
            px(img, x + 3, 6 - t, P["leaf2"])
        for _ in range(7):
            px(img, x + rng.randint(1, 5), rng.randint(0, 5), rng.choice((P["leaf"], P["tree3"], P["f2"] if i == 1 else P["leaf"])))
        bx(img, x, 6, 7, 6, P["pot2"], P["pot3"], P["pot1"])
    bx(img, 0, 11, 36, 3, P["p2"], P["p4"], P["p1"])
    for x in (2, 32):
        rect(img, x, 14, 2, 8, P["p1"])
        vline(img, x, 14, 21, P["p3"])
    hline(img, 2, 33, 18, P["p1"])
    return img


# --- The study -----------------------------------------------------------------------

def fish_bowl():
    """A goldfish, on a stand, looking back."""
    img = new(16, 30)
    ellipse(img, 1, 0, 14, 13, P["glass1"], OUT)
    ellipse(img, 2, 2, 12, 10, P["glass2"])
    rect(img, 4, 0, 8, 2, P["glass3"])
    hline(img, 4, 11, 0, OUT)
    hline(img, 3, 12, 4, P["glass3"])
    rect(img, 6, 6, 5, 3, P["ember"])  # the fish
    px(img, 5, 7, P["chintz2"])
    px(img, 4, 6, P["ember"])
    px(img, 4, 8, P["ember"])
    px(img, 9, 6, P["black"])
    hline(img, 4, 11, 10, P["p2"])
    px(img, 12, 8, P["leaf"])
    px(img, 12, 7, P["leaf2"])
    bx(img, 2, 12, 12, 3, P["w3"], P["w4"], P["w2"])
    vline(img, 7, 15, 26, P["w3"])
    vline(img, 8, 15, 26, P["w1"])
    line(img, 3, 29, 7, 25, P["w3"])
    line(img, 12, 29, 8, 25, P["w2"])
    return img


def trophy():
    """A stuffed trout on a board. It isn't happy about it."""
    img = new(26, 12)
    bx(img, 0, 1, 26, 11, P["w3"], P["w4"], P["w2"])
    ellipse(img, 4, 3, 16, 7, P["slate2"], OUT)
    hline(img, 7, 16, 4, P["slate3"])
    hline(img, 6, 17, 8, P["p2"])
    for x in (8, 11, 14):
        px(img, x, 5, P["c3"])
    for i in range(3):  # tail
        vline(img, 19 + i, 6 - i, 7 + i, P["slate1"])
    px(img, 6, 5, P["white"])
    px(img, 7, 5, P["black"])
    px(img, 4, 7, P["c1"])
    return img


def typewriter():
    img = new(14, 10)
    rect(img, 4, 0, 6, 3, P["white"])
    bx(img, 1, 2, 12, 3, P["iron3"], P["glass1"], P["iron2"])
    bx(img, 2, 5, 10, 5, P["iron2"], P["iron3"], P["iron1"])
    for y in (6, 8):
        for x in range(3 + y % 4 // 2, 11, 2):
            px(img, x, y, P["p4"])
    return img


# --- The music room ---------------------------------------------------------------------

def harp():
    img = new(24, 42)
    for t in range(40):  # the neck, curving up from the soundboard
        k = t / 39.0
        x = 3 + 17 * k
        y = 9 + math.sin(k * math.pi * 1.5 + 0.2) * 5 - 6 * k
        px(img, round(x), round(y), P["brass2"])
        px(img, round(x), round(y) + 1, P["brass1"])
        px(img, round(x), round(y) - 1, P["brass3"])
    for i in range(8):  # strings
        x = 5 + i * 2
        top = 9 + math.sin((x - 3) / 17.0 * math.pi * 1.5 + 0.2) * 5 - 6 * (x - 3) / 17.0
        vline(img, x, round(top) + 2, 36 - i * 3 + 1, P["white"] if i % 3 else P["c3"])
    line(img, 3, 11, 3, 38, P["brass2"])  # the pillar
    line(img, 4, 11, 4, 38, P["brass1"])
    vline(img, 2, 12, 38, P["brass3"])
    for i in range(3):
        line(img, 4 + i, 39, 20 + i, 7, (P["brass3"], P["brass2"], P["brass1"])[i])
    bx(img, 0, 38, 12, 4, P["brass2"], P["brass3"], P["brass1"])
    return img


def gramophone():
    img = new(22, 36)
    for i in range(12):  # the horn
        r = 1 + i * 0.62
        for d in range(-int(r), int(r) + 1):
            px(img, 9 + i, round(12 - i * 0.45 + d), P["brass3"] if d < -r * 0.3 else P["brass2"] if d < r * 0.5 else P["brass1"])
    ellipse(img, 17, 0, 5, 15, P["w1"], P["brass3"])
    line(img, 9, 12, 7, 17, P["brass2"])
    ellipse(img, 1, 15, 13, 4, P["black"], OUT)  # a record
    px(img, 7, 16, P["c3"])
    bx(img, 0, 18, 16, 7, P["w3"], P["w4"], P["w2"])
    hline(img, 3, 12, 21, P["brass2"])
    line(img, 16, 21, 18, 23, P["iron3"])
    bx(img, 1, 25, 14, 9, P["w2"], P["w3"], P["w1"])
    vline(img, 7, 27, 32, P["w1"])
    for x in (1, 13):
        rect(img, x, 34, 2, 2, P["w1"])
    return img


def cello():
    img = new(16, 38)
    vline(img, 7, 0, 16, P["w1"])
    vline(img, 8, 0, 16, P["w2"])
    px(img, 6, 1, P["black"])
    px(img, 9, 3, P["black"])
    ellipse(img, 2, 12, 12, 11, P["copper1"], OUT)
    ellipse(img, 0, 21, 16, 14, P["copper1"], OUT)
    rect(img, 4, 19, 8, 6, P["copper1"])
    ellipse(img, 3, 14, 6, 7, P["copper2"])
    ellipse(img, 2, 24, 7, 7, P["copper2"])
    for x in (4, 11):
        vline(img, x, 21, 25, P["black"])
    rect(img, 7, 12, 2, 13, P["black"])
    for x in (6, 9):
        vline(img, x, 16, 29, P["p3"])
    bx(img, 6, 27, 4, 4, P["w2"], P["w3"], P["w1"])
    vline(img, 7, 35, 37, P["iron3"])
    return img


def music_stand():
    img = new(16, 26)
    bx(img, 0, 2, 16, 10, P["iron2"], P["iron3"], P["iron1"])
    rect(img, 2, 0, 6, 10, P["white"])
    rect(img, 8, 0, 6, 10, P["p4"])
    vline(img, 8, 0, 9, P["p1"])
    for y in (2, 5, 8):
        hline(img, 3, 6, y, P["iron3"])
        hline(img, 9, 12, y, P["iron3"])
    for x, y in ((4, 1), (6, 4), (10, 4), (12, 1), (5, 7), (11, 7)):
        px(img, x, y, P["black"])
    vline(img, 7, 12, 22, P["iron3"])
    vline(img, 8, 12, 22, P["iron1"])
    line(img, 3, 25, 7, 21, P["iron2"])
    line(img, 12, 25, 8, 21, P["iron2"])
    return img


# --- The nursery ------------------------------------------------------------------------

def rocking_horse():
    img = new(32, 27)
    ellipse(img, 7, 8, 17, 9, P["p3"], OUT)  # body
    for x in range(20, 25):  # neck
        vline(img, x, 14 - (x - 18) * 2, 14, P["p3"])
    ellipse(img, 21, 1, 9, 6, P["p3"], OUT)  # head
    px(img, 26, 3, P["black"])
    hline(img, 26, 29, 5, P["c3"])
    line(img, 20, 10, 23, 1, P["w3"])  # mane
    line(img, 19, 10, 22, 1, P["w4"])
    px(img, 23, 0, P["p3"])
    line(img, 7, 10, 4, 17, P["w3"])  # tail
    line(img, 6, 10, 3, 16, P["w4"])
    for x, y in ((11, 10), (15, 13), (19, 14)):
        rect(img, x, y, 2, 1, P["slate2"])  # dapples
    bx(img, 12, 7, 7, 4, P["c2"], P["c3"], P["c1"])  # saddle
    for x0, x1 in ((9, 6), (11, 9), (20, 23), (22, 26)):
        line(img, x0, 16, x1, 23, P["p2"])
        line(img, x0 + 1, 16, x1 + 1, 23, P["p3"])
    for x in range(1, 31):  # the rocker
        y = 25 - round(((x - 15.5) / 15.0) ** 2 * 4)
        px(img, x, y, P["c3"])
        px(img, x, y + 1, P["c1"])
    return img


def dolls_house():
    img = new(34, 36)
    for i in range(10):  # roof
        hline(img, 16 - round(i * 1.75), 17 + round(i * 1.75), i, P["slate2"] if i % 2 else P["slate1"])
    hline(img, 0, 33, 10, OUT)
    bx(img, 25, 0, 4, 7, P["red2"], P["red3"], P["red1"])
    bx(img, 1, 11, 32, 25, P["f3"], P["f4"], P["f2"])
    for x, y, paper in ((3, 13, "d3"), (18, 13, "tile"), (3, 25, "c3"), (18, 25, "o4")):  # rooms, its front off
        bx(img, x, y, 13, 10, P[paper], shade(P[paper], 16), shade(P[paper], -22))
    rect(img, 5, 19, 6, 3, P["blue2"])  # a bed
    rect(img, 5, 18, 2, 1, P["white"])
    rect(img, 20, 18, 4, 4, P["w3"])  # a wardrobe
    vline(img, 27, 17, 21, P["o2"])
    rect(img, 25, 16, 5, 1, P["o3"])
    rect(img, 6, 31, 6, 2, P["velvet2"])  # a sofa
    rect(img, 6, 30, 1, 3, P["velvet1"])
    rect(img, 21, 29, 4, 5, P["brass2"])
    rect(img, 22, 31, 2, 3, P["ember"])
    px(img, 28, 32, P["o1"])  # and one very small cat
    px(img, 28, 33, P["o1"])
    px(img, 29, 33, P["o1"])
    px(img, 28, 31, P["black"])
    return img


def toy_chest():
    img = new(28, 18)
    rect(img, 5, 1, 3, 6, P["toy"][1])
    ellipse(img, 10, 0, 8, 8, P["toy"][0], OUT)
    hline(img, 11, 16, 3, P["toy"][2])
    rect(img, 20, 2, 4, 5, P["toy"][3])
    px(img, 21, 1, P["toy"][3])
    bx(img, 0, 6, 28, 12, P["blue2"], P["china"], P["blue"])
    hline(img, 1, 26, 8, P["blue"])
    for i, c in enumerate(P["toy"]):  # a painted star each
        x = 4 + i * 6
        px(img, x + 1, 11, c)
        hline(img, x, x + 2, 12, c)
        px(img, x + 1, 13, c)
    return img


def cot():
    img = new(34, 24)
    bx(img, 0, 0, 3, 24, P["p3"], P["p4"], P["p1"])
    bx(img, 31, 0, 3, 24, P["p3"], P["p4"], P["p1"])
    hline(img, 3, 30, 4, P["p4"])
    hline(img, 3, 30, 5, P["p1"])
    rect(img, 3, 13, 28, 5, P["f4"])  # quilt
    for x in range(4, 30, 6):
        rect(img, x, 14, 3, 3, P["blue2"])
    rect(img, 4, 10, 8, 4, P["white"])
    for x in range(6, 30, 4):
        vline(img, x, 6, 19, P["p2"])
        vline(img, x + 1, 6, 19, P["p1"])
    bx(img, 3, 19, 28, 2, P["p3"], P["p4"], P["p1"])
    return img


def blocks():
    """Alphabet blocks, stacked by somebody with ambitions."""
    img = new(24, 24)
    letters = {"C": ("###", "#..", "#..", "###"), "A": (".#.", "#.#", "###", "#.#"), "T": ("###", ".#.", ".#.", ".#."), "X": ("#.#", ".#.", ".#.", "#.#")}
    for (x, y), ch, c in (((0, 16), "C", 0), ((8, 16), "A", 1), ((16, 16), "T", 3), ((4, 8), "X", 2), ((13, 8), "A", 0), ((9, 0), "T", 1)):
        col = P["toy"][c]
        bx(img, x, y, 8, 8, mix(col, P["white"], 0.65), P["white"], col)
        for j, row in enumerate(letters[ch]):
            for i, b in enumerate(row):
                if b == "#":
                    px(img, x + 3 + i - 1, y + 2 + j, shade(col, -40))
    return img


def teddy():
    img = new(14, 16)
    ellipse(img, 1, 7, 12, 9, P["chintz1"], OUT)
    ellipse(img, 2, 0, 4, 4, P["chintz1"], OUT)
    ellipse(img, 8, 0, 4, 4, P["chintz1"], OUT)
    ellipse(img, 2, 1, 10, 8, P["chintz2"], OUT)
    ellipse(img, 5, 5, 4, 3, P["p3"])
    px(img, 5, 4, P["black"])
    vline(img, 9, 3, 5, P["black"])  # one eye's a cross-stitch
    px(img, 8, 4, P["black"])
    px(img, 7, 5, P["black"])
    ellipse(img, 4, 10, 6, 4, P["chintz2"])
    hline(img, 4, 9, 8, P["c3"])
    return img


def kite():
    """Hung on the wall, with its tail."""
    img = new(18, 30)
    for y in range(18):
        r = y if y < 7 else round((17 - y) * 0.7)
        for x in range(9 - r, 9 + r + 1):
            px(img, x, y, P["toy"][0] if (x < 9) == (y < 7) else P["toy"][2])
        px(img, 9 - r, y, OUT)
        px(img, 9 + r, y, OUT)
    vline(img, 9, 0, 17, P["o2"])
    hline(img, 3, 15, 6, P["o2"])
    for i in range(12):
        x = 9 + round(math.sin(i * 0.8) * 2)
        px(img, x, 18 + i, P["white"])
        if i % 4 == 2:
            hline(img, x - 1, x + 1, 18 + i, P["toy"][1])
    return img


# --- The long gallery --------------------------------------------------------------------

def armour():
    img = new(18, 44)
    steel, light, dark = P["slate2"], P["slate3"], P["slate1"]
    for y in range(7):  # a plume, much chewed
        px(img, 11 + y // 2, 1 + y // 2, P["c3"])
        px(img, 10 + y // 2, y // 2, P["c2"])
    ellipse(img, 5, 1, 8, 9, steel, OUT)
    hline(img, 7, 12, 5, P["black"])
    vline(img, 6, 3, 7, light)
    bx(img, 3, 10, 12, 13, steel, light, dark)
    vline(img, 9, 11, 21, light)
    for x in (0, 14):
        ellipse(img, x, 9, 4, 5, light, OUT)
        bx(img, x, 13, 4, 11, steel, light, dark)
    rect(img, 4, 22, 10, 3, P["brass1"])
    for x in (3, 10):
        bx(img, x, 25, 5, 15, steel, light, dark)
        hline(img, x + 1, x + 3, 32, light)
    bx(img, 1, 40, 16, 4, P["w3"], P["w4"], P["w2"])
    vline(img, 17, 4, 39, P["o3"])  # a pike
    px(img, 17, 2, P["glass3"])
    px(img, 17, 3, light)
    return img


def bust():
    """Somebody important, in marble, on a column."""
    img = new(18, 40)
    ellipse(img, 5, 0, 8, 10, P["p3"], OUT)
    ellipse(img, 5, 0, 8, 5, P["p2"])
    px(img, 6, 5, P["p1"])
    px(img, 9, 5, P["p1"])
    px(img, 5, 7, P["p4"])  # the nose has been back on twice
    hline(img, 7, 9, 8, P["p1"])
    ellipse(img, 2, 9, 14, 9, P["p3"], OUT)
    hline(img, 4, 8, 11, P["p4"])
    rect(img, 2, 15, 14, 3, CLEAR)
    bx(img, 5, 14, 8, 3, P["p2"], P["p4"], P["p1"])
    bx(img, 1, 17, 16, 3, P["p3"], P["p4"], P["p1"])
    bx(img, 3, 20, 12, 16, P["p2"], P["p3"], P["p1"])
    for x in (6, 9, 12):
        vline(img, x, 21, 34, P["p1"])
    bx(img, 1, 36, 16, 4, P["p3"], P["p4"], P["p1"])
    return img


def portrait(kind):
    """The family, in oils, in gilt."""
    img = new(24, 30)
    bx(img, 0, 0, 24, 30, P["brass2"], P["brass3"], P["brass1"])
    bx(img, 2, 2, 20, 26, P["brass1"], P["brass1"], P["brass3"])
    ground = {"General": P["w1"], "Lady": P["velvet1"], "Dog": P["b1"], "Cat": P["iron2"]}[kind]
    rect(img, 3, 3, 18, 24, ground)
    if kind == "General":
        rect(img, 5, 18, 14, 9, P["c2"])
        rect(img, 5, 18, 3, 1, P["gold"])
        rect(img, 16, 18, 3, 1, P["gold"])
        vline(img, 12, 18, 26, P["gold"])
        ellipse(img, 8, 7, 8, 11, P["f4"])
        hline(img, 7, 16, 13, P["p4"])  # mostly moustache
        hline(img, 6, 17, 14, P["p4"])
        hline(img, 8, 15, 7, P["p3"])
        px(img, 10, 10, P["black"])
        px(img, 13, 10, P["black"])
    elif kind == "Lady":
        rect(img, 6, 19, 12, 8, P["blue"])
        rect(img, 9, 17, 6, 3, P["white"])
        ellipse(img, 7, 6, 10, 9, P["w3"])
        ellipse(img, 8, 8, 8, 9, P["f4"])
        px(img, 10, 12, P["black"])
        px(img, 13, 12, P["black"])
        hline(img, 11, 12, 15, P["c3"])
        ellipse(img, 8, 3, 8, 5, P["w3"])
    elif kind == "Dog":  # looks familiar
        gold, light, cream = (223, 174, 108, 255), (239, 203, 144, 255), (248, 230, 196, 255)
        ear, nose = (171, 118, 57, 255), (156, 92, 80, 255)
        ellipse(img, 6, 16, 12, 13, light)
        rect(img, 10, 20, 4, 7, cream)
        rect(img, 3, 27, 18, 1, P["brass3"])
        ellipse(img, 7, 5, 10, 11, gold)
        rect(img, 11, 7, 2, 5, light)
        for x in (5, 16):
            rect(img, x, 7, 3, 8, ear)
        ellipse(img, 9, 11, 6, 6, cream)
        rect(img, 11, 11, 2, 2, nose)
        px(img, 9, 9, P["black"])
        px(img, 14, 9, P["black"])
        hline(img, 8, 15, 18, P["velvet2"])
        hline(img, 8, 15, 19, P["velvet2"])
        px(img, 12, 20, P["gold"])
    else:  # a cat, with its face turned to the wall? No: scratched out
        ellipse(img, 6, 14, 12, 15, P["black"])
        ellipse(img, 7, 7, 10, 9, P["black"])
        for x in (8, 15):
            vline(img, x, 5, 8, P["black"])
        for i in range(4):
            line(img, 6 + i * 3, 6, 9 + i * 3, 18, P["p2"])
        rect(img, 3, 27, 18, 1, P["brass3"])
    rect(img, 9, 27, 6, 2, P["brass3"])
    return img


def display_case():
    img = new(34, 26)
    bx(img, 0, 0, 34, 12, P["w3"], P["w4"], P["w2"])
    rect(img, 2, 2, 30, 8, P["glass2"])
    rect(img, 2, 8, 30, 2, P["velvet2"])
    for x in (6, 7, 14, 24):
        line(img, x, 2, x - 3, 9, P["glass3"])
    ellipse(img, 5, 5, 4, 4, P["gold"])
    rect(img, 13, 6, 6, 2, P["p3"])
    px(img, 19, 6, P["p3"])
    ellipse(img, 24, 4, 5, 5, P["blue"])
    px(img, 25, 5, P["china"])
    for x in (2, 29):
        bx(img, x, 12, 3, 14, P["w3"], P["w4"], P["w2"])
    hline(img, 4, 29, 20, P["w2"])
    return img


def chandelier():
    img = new(40, 24)
    vline(img, 19, 0, 10, P["brass2"])
    vline(img, 20, 0, 10, P["brass1"])
    ellipse(img, 15, 9, 10, 8, P["brass2"], OUT)
    for x in (2, 10, 29, 37):
        line(img, 19, 14, x, 10, P["brass2"])
        line(img, 19, 15, x, 11, P["brass1"])
        rect(img, x - 1, 6, 2, 4, P["white"])
        px(img, x - 1, 5, P["sun_hot"])
        px(img, x - 1, 4, P["sconce"])
        hline(img, x - 2, x + 1, 10, P["brass3"])
        px(img, x, 13, P["glass3"])
        px(img, x, 15, P["glass2"])
    for i, x in enumerate(range(7, 34, 3)):
        px(img, x, 17 + (i % 3), P["glass3"])
        px(img, x, 19 + (i % 3), P["glass2"])
    px(img, 19, 19, P["glass3"])
    px(img, 20, 21, P["glass2"])
    return img


PIECES = {
    "Palm": palm, "Fern": fern, "OrangeTree": orange_tree, "Birdcage": birdcage, "WateringCan": watering_can, "WickerChair": wicker_chair,
    "PottingBench": potting_bench, "FishBowl": fish_bowl, "Trophy": trophy, "Typewriter": typewriter, "Harp": harp, "Gramophone": gramophone,
    "Cello": cello, "MusicStand": music_stand, "RockingHorse": rocking_horse, "DollsHouse": dolls_house, "ToyChest": toy_chest, "Cot": cot,
    "Blocks": blocks, "Teddy": teddy, "Kite": kite, "Armour": armour, "Bust": bust, "DisplayCase": display_case, "Chandelier": chandelier,
}


def main():
    for name, draw in PIECES.items():
        save(draw(), PROPS, name)
    for kind in ("General", "Lady", "Dog", "Cat"):
        save(portrait(kind), PROPS, "Portrait" + kind)
    print("Wrote the further rooms' furniture")


if __name__ == "__main__":
    main()
