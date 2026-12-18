"""The title screen's logo: "Cat" in a blocky pixel font (3 px blocks, 9 tall) (ginger, like the
cat), then "astrophe" in a slanted, broken script of void stone, cracked
through with glowing void energy, its letters knocked a little out of line.

Writes, to assets/ui/title/ (drawn at 1x, shown at 2x like the zone art):
  logo.png       the letters, outlined
  logo_glow.png  a stepped violet glow behind "astrophe" (the title screen
                 pulses it)
  logo_cracks.png the cracks' light on its own (the title screen flickers it)

Run: python3 tools/art/title_art.py
"""
import os
import random

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "ui", "title")

# --- "Cat": a bold block font, 3 px blocks, 9 rows ----------------------------

CAT_CELL = 3
CAT = {
    "C": [".#####.",
          "##...##",
          "##.....",
          "##.....",
          "##.....",
          "##.....",
          "##.....",
          "##...##",
          ".#####."],
    "a": [".......",
          ".......",
          ".......",
          ".#####.",
          ".....##",
          ".######",
          "##...##",
          "##...##",
          ".######"],
    "t": [".##...",
          ".##...",
          "#####.",
          ".##...",
          ".##...",
          ".##...",
          ".##...",
          ".##.##",
          "..###."],
}
GINGER = (242, 158, 62)
GINGER_LIGHT = (255, 214, 140)
GINGER_DARK = (186, 98, 34)

# --- "astrophe": 2 px cells, x-height 9 rows (4-12), ascenders from row 0,
# descenders to row 16 -------------------------------------------------------

VOID_CELL = 2
VOID = {
    "a": ["", "", "", "",
          ".######.",
          "......##",
          "......##",
          ".#######",
          "##....##",
          "##....##",
          "##...###",
          "##..####",
          ".####.##"],
    "s": ["", "", "", "",
          "..######",
          ".##.....",
          "##......",
          ".####...",
          "...####.",
          "......##",
          "......##",
          ".....##.",
          "######.."],
    "t": ["..##...",
          "..##...",
          "..##...",
          "..##...",
          "#######",
          "..##...",
          "..##...",
          "..##...",
          "..##...",
          "..##...",
          "..##...",
          "..##..#",
          "...####"],
    "r": ["", "", "", "",
          "##..###.",
          "##.##...",
          "####....",
          "###.....",
          "##......",
          "##......",
          "##......",
          "##......",
          "##......"],
    "o": ["", "", "", "",
          "..####..",
          ".##..##.",
          "##....##",
          "##....##",
          "##....##",
          "##....##",
          "##....##",
          ".##..##.",
          "..####.."],
    "p": ["", "", "", "",
          "##.####.",
          "####..##",
          "##....##",
          "##....##",
          "##....##",
          "##....##",
          "##....##",
          "####..##",
          "##.####.",
          "##......",
          "##......",
          "##......",
          "##......"],
    "h": ["##......",
          "##......",
          "##......",
          "##......",
          "##.####.",
          "####..##",
          "##....##",
          "##....##",
          "##....##",
          "##....##",
          "##....##",
          "##....##",
          "##....##"],
    "e": ["", "", "", "",
          "..####..",
          ".##..##.",
          "##....##",
          "##....##",
          "########",
          "##......",
          "##......",
          ".##...##",
          "..#####."],
}
# Knocked out of line: each letter's drop (in cells), as if shaken loose.
DROP = [0, 1, 0, -1, 1, 0, 1, -1]
STONE_TOP = (178, 140, 246)
STONE_BOTTOM = (70, 32, 138)
STONE_EDGE = (226, 208, 255)
CRACK = (255, 236, 255)
CRACK_EDGE = (200, 110, 255)
GLOW = (150, 70, 255)

OUTLINE = (16, 10, 22)
GAP = 2  # px between letters


def width_of(rows):
    """Cells from the left edge to the glyph's last filled column."""
    return max((len(r.rstrip(".")) for r in rows), default=0)


def glyph_cells(rows):
    return [(x, y) for y, row in enumerate(rows) for x, ch in enumerate(row) if ch == "#"]


def main():
    rng = random.Random(7)
    pad = 10
    # Layout: "Cat" (baseline at 28) then "astrophe" sharing the baseline.
    cat_w = sum(width_of(CAT[c]) * CAT_CELL + GAP + 1 for c in "Cat")
    void_w = sum(width_of(VOID[c]) * VOID_CELL + GAP + 1 for c in "astrophe") + 12
    w = pad * 2 + cat_w + void_w
    h = pad * 2 + 27 + 8 + 4
    letters = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    void_mask = Image.new("L", (w, h), 0)
    cracks = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    lp = letters.load()
    mp = void_mask.load()
    cp = cracks.load()
    base = pad + 27

    # "Cat": solid blocks, lit along their top edges and shaded along their
    # bottom and right ones.
    x = pad
    for c in "Cat":
        rows = CAT[c]
        cells = set(glyph_cells(rows))
        for cx, cy in cells:
            for dy in range(CAT_CELL):
                for dx in range(CAT_CELL):
                    col = GINGER
                    if dy == 0 and (cx, cy - 1) not in cells:
                        col = GINGER_LIGHT
                    elif dy == CAT_CELL - 1 and (cx, cy + 1) not in cells:
                        col = GINGER_DARK
                    elif dx == CAT_CELL - 1 and (cx + 1, cy) not in cells:
                        col = GINGER_DARK
                    lp[x + cx * CAT_CELL + dx, base - 27 + cy * CAT_CELL + dy] = col + (255,)
        x += width_of(rows) * CAT_CELL + GAP + 1

    # "astrophe": in italics (a pixel to the right for every 5 rows up), each
    # letter dropped a little out of line, shaded top to bottom.
    x += 2
    for i, c in enumerate("astrophe"):
        rows = VOID[c]
        top = base - 13 * VOID_CELL + DROP[i] * VOID_CELL
        for cx, cy in glyph_cells(rows):
            for dy in range(VOID_CELL):
                for dx in range(VOID_CELL):
                    ry = cy * VOID_CELL + dy  # from the top of the ascenders
                    slant = (13 * VOID_CELL - ry) // 5
                    px = x + cx * VOID_CELL + dx + slant
                    py = top + ry
                    t = min(max(ry / (13.0 * VOID_CELL), 0.0), 1.0)
                    col = tuple(int(STONE_TOP[k] + (STONE_BOTTOM[k] - STONE_TOP[k]) * t) for k in range(3))
                    lp[px, py] = col + (255,)
                    mp[px, py] = 255
        x += width_of(rows) * VOID_CELL + GAP + 1

    # Light top edges on the stone.
    for py in range(1, h):
        for px in range(w):
            if mp[px, py] and not mp[px, py - 1]:
                lp[px, py] = STONE_EDGE + (255,)

    # Cracks: a few jagged lines splitting letters top to bottom, their light
    # (bright cores, violet edges) on a layer of its own.
    xs = [px for px in range(w) for py in range(h) if mp[px, py]]
    x0, x1 = min(xs), max(xs)
    starts = [x0 + int((x1 - x0) * f) for f in (0.06, 0.27, 0.45, 0.63, 0.83, 0.95)]
    for sx in starts:
        cx = sx + rng.randint(-2, 2)
        cy = base - 27
        drift = rng.choice([-1, 1])
        while cy < base + 8:
            if 0 <= cx < w and 0 <= cy < h and mp[cx, cy]:
                cp[cx, cy] = CRACK + (255,)
                for ex in (-1, 1):
                    nx = cx + ex
                    if 0 <= nx < w and mp[nx, cy] and cp[nx, cy][3] == 0:
                        cp[nx, cy] = CRACK_EDGE + (210,)
            cy += 1
            r = rng.random()
            if r < 0.35:
                cx += drift
            elif r < 0.45:
                cx -= drift
            if rng.random() < 0.15:
                drift = -drift
    # A crack runs through the letters' stone: cut it there.
    for py in range(h):
        for px in range(w):
            if cp[px, py][3] == 255:
                lp[px, py] = (40, 10, 70, 255)

    # Black outline round everything.
    solid = [[lp[px, py][3] > 0 for px in range(w)] for py in range(h)]
    for py in range(h):
        for px in range(w):
            if solid[py][px]:
                continue
            for ex in (-1, 0, 1):
                for ey in (-1, 0, 1):
                    nx, ny = px + ex, py + ey
                    if 0 <= nx < w and 0 <= ny < h and solid[ny][nx]:
                        lp[px, py] = OUTLINE + (255,)
                        break
                else:
                    continue
                break

    # The glow: stepped rings round the void letters, fading out.
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gp = glow.load()
    dist = {}
    frontier = [(px, py) for py in range(h) for px in range(w) if mp[px, py]]
    for p in frontier:
        dist[p] = 0
    for d in range(1, 7):
        nxt = []
        for px, py in frontier:
            for ex, ey in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                q = (px + ex, py + ey)
                if 0 <= q[0] < w and 0 <= q[1] < h and q not in dist:
                    dist[q] = d
                    nxt.append(q)
        frontier = nxt
    for (px, py), d in dist.items():
        if d == 0:
            continue
        alpha = [0, 170, 130, 95, 65, 40, 20][d]
        gp[px, py] = GLOW + (alpha,)
    # A few loose sparks of void about the letters.
    for n in range(14):
        sx = rng.randint(x0 - 4, x1 + 4)
        sy = rng.choice([rng.randint(2, base - 26), rng.randint(base + 2, h - 3)])
        gp[sx, sy] = CRACK + (230,)
        for ex, ey in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if rng.random() < 0.6:
                gp[sx + ex, sy + ey] = CRACK_EDGE + (160,)

    os.makedirs(OUT, exist_ok=True)
    letters.save(os.path.join(OUT, "logo.png"))
    glow.save(os.path.join(OUT, "logo_glow.png"))
    cracks.save(os.path.join(OUT, "logo_cracks.png"))
    print("logo", w, "x", h)


if __name__ == "__main__":
    main()
