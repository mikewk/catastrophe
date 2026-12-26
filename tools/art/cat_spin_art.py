"""The cat's Spin, for both coats: Sam (ginger) and Rosie (tuxedo).

Left-facing 80x64 cells with the body's middle at (40, 34), where the sprite
turns, like the rest. 18 cells: gathering itself, a full turn in 16 steps
(the way a left-facing cat rolls forward: its head goes down first), and
coming out of it. The head comes from each coat's own IDLE sheet, narrowed to
a glare; the rest is drawn here. Claws are drawn after turning, so they stay
one clean pixel wide at every angle.

Run: python3 tools/art/cat_spin_art.py [folder for every version]
then godot --headless --import, and build_cat_frames.gd for each coat.
"""
import math
import os
import sys

from PIL import Image, ImageDraw

from cat_rest_art import CELL, COATS, HAUNCH, HEAD, PALE, SPRITES, WHITE

CLEAR = (0, 0, 0, 0)
SHADE = (146, 161, 185, 255)
CLAW = (255, 255, 255, 255)
CLAW_EDGE = (127, 216, 255, 255)
EYES = ((0, 105, 170, 255), (0, 152, 220, 255))
STEPS = 16
BIG = 72  # a roomy square to pose in, its middle the pivot
MID = BIG // 2


def new():
    return Image.new("RGBA", (BIG, BIG), CLEAR)


def dot(img, pts, c):
    for x, y in pts:
        x, y = round(x) + MID, round(y) + MID
        if 0 <= x < BIG and 0 <= y < BIG:
            img.putpixel((x, y), c)


def oval(img, x, y, rx, ry, c, tilt=0.0):
    """A filled ellipse about (x, y)."""
    co, si = math.cos(tilt), math.sin(tilt)
    for j in range(BIG):
        for i in range(BIG):
            dx, dy = i - MID - x, j - MID - y
            u, v = dx * co + dy * si, -dx * si + dy * co
            if (u / rx) ** 2 + (v / ry) ** 2 <= 1.0:
                img.putpixel((i, j), c)


def limb(img, pts, w0, w1, c, edge=None):
    """A limb through `pts`, `w0` wide at its root and `w1` at its end; `edge`
    shades its underside."""
    path = []
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        n = max(2, int(math.hypot(bx - ax, by - ay) * 3))
        path += [(ax + (bx - ax) * k / n, ay + (by - ay) * k / n) for k in range(n)]
    path.append(pts[-1])
    for off, col in ((1, edge), (0, c)) if edge else ((0, c),):
        for k, (x, y) in enumerate(path):
            r = (w0 + (w1 - w0) * k / len(path)) / 2
            for j in range(-4, 5):
                for i in range(-4, 5):
                    if i * i + j * j <= r * r + 0.3:
                        dot(img, [(x + i, y + j + off)], col)


def paw(img, x, y, near=True):
    oval(img, x, y, 2.4, 2.4, WHITE if near else PALE)
    dot(img, [(x + 1, y + 2), (x + 2, y + 1), (x, y + 2)], PALE if near else SHADE)


def head(coat, glare=True):
    """The head from IDLE's first cell, its brows drawn down."""
    fur = COATS[coat]
    img = Image.open(os.path.join(SPRITES, coat, "IDLE.png")).convert("RGBA").crop(HEAD)
    if glare:
        px = img.load()
        for x in range(img.width):
            rows = [y for y in range(img.height) if px[x, y] in EYES or (px[x, y] == WHITE and 7 <= y <= 9 and any(0 <= x + d < img.width and px[x + d, y] in EYES for d in (-1, 1)))]
            if rows:
                px[x, rows[0]] = fur["K"]
    return img


def turned(img, degrees):
    """`img` turned anticlockwise and kept crisp: grown by eight with its
    corners rounded off, turned, and sampled back down by majority."""
    big = img
    for _ in range(3):
        w, h = big.size
        s, d = big.load(), Image.new("RGBA", (w * 2, h * 2), CLEAR)
        o = d.load()
        for y in range(h):
            for x in range(w):
                e = s[x, y]
                b = s[x, y - 1] if y else e
                l = s[x - 1, y] if x else e
                r = s[x + 1, y] if x < w - 1 else e
                f = s[x, y + 1] if y < h - 1 else e
                q = [e, e, e, e]
                if b != f and l != r:
                    q = [l if l == b else e, r if b == r else e, l if l == f else e, r if f == r else e]
                o[2 * x, 2 * y], o[2 * x + 1, 2 * y], o[2 * x, 2 * y + 1], o[2 * x + 1, 2 * y + 1] = q
        big = d
    big = big.rotate(degrees, Image.NEAREST)
    s, out = big.load(), new()
    for y in range(BIG):
        for x in range(BIG):
            votes = {}
            for j in range(1, 8, 2):
                for i in range(1, 8, 2):
                    c = s[x * 8 + i, y * 8 + j]
                    # Eyes are few and matter: they count for more.
                    votes[c] = votes.get(c, 0) + (1.5 if c in EYES else 1)
            c = max(votes, key=votes.get)
            out.putpixel((x, y), c)
    # No crumbs: a pixel with nothing beside it goes.
    s = out.load()
    for y in range(1, BIG - 1):
        for x in range(1, BIG - 1):
            if s[x, y][3] and not any(s[x + a, y + b][3] for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                s[x, y] = CLEAR
    return out


def claws(img, x, y, way, degrees=0.0, reach=3.0, hook=0.5):
    """Three short hooked claws off a paw at (x, y), pointing `way` (radians),
    the whole lot turned with the cat."""
    t = -math.radians(degrees)
    x, y = x * math.cos(t) - y * math.sin(t), x * math.sin(t) + y * math.cos(t)
    way += t
    for k in (-1, 0, 1):
        bx, by = x + math.cos(way + math.pi / 2) * k * 2.0, y + math.sin(way + math.pi / 2) * k * 2.0
        n = int((reach + (0.7 if k == 0 else 0.0)) * 2)
        for s in range(n + 1):
            q = 1.8 + s / 2
            a = way + hook * (s / n) ** 2
            dot(img, [(bx + math.cos(a) * q, by + math.sin(a) * q)], CLAW if s < n - 1 else CLAW_EDGE)


def cell(img, dy=0):
    out = Image.new("RGBA", CELL, CLEAR)
    out.alpha_composite(img.crop((0, MID - 34 - dy, BIG, MID + 30 - dy)), (40 - MID, 0))
    return out


def borrowed(coat, sheet, index):
    return Image.open(os.path.join(SPRITES, coat, sheet)).convert("RGBA").crop((index * 80, 0, index * 80 + 80, 64))


# --- Pinwheel: stretched out, front paws raking down as the back ones rake up ----

def pinwheel(coat):
    fur, haunch = COATS[coat], HAUNCH[coat]
    F, D, L, K = fur["F"], fur["D"], fur["L"], fur["K"]
    img = new()
    # The tail streams behind; then the far legs, in shade.
    limb(img, [(10, 5), (13, 11), (9, 17), (1, 19)], 4, 3.2, D)
    limb(img, [(1, 19), (-4, 18)], 3.4, 2.6, WHITE)
    dot(img, [(-3, 20), (-2, 20), (-1, 20), (0, 20)], PALE)
    limb(img, [(-5, 5), (-10, 12), (-13, 15)], 4.5, 3.4, D, K)
    paw(img, -14, 16, False)
    limb(img, [(9, 3), (17, 4), (20, 2)], 5, 3.4, D, K)
    paw(img, 21, 1, False)
    # The body, an S from chest to haunch.
    oval(img, 0, 2, 10, 6.2, D, 0.12)
    oval(img, 0, 1, 9.6, 5.6, F, 0.12)
    oval(img, 6, 1, 7.4, 6.8, D)
    oval(img, 6, 0, 7, 6.2, F)
    oval(img, 7, 1, 4.6, 4, haunch)
    oval(img, -5, 5, 4.4, 3, WHITE, 0.5)
    dot(img, [(-4, 8), (-3, 8), (-2, 7), (-6, 8)], PALE)
    dot(img, [(0, -5), (0, -4), (1, -3), (3, -6), (3, -5), (4, -4), (-3, -4), (-2, -3)], D)
    # The near legs, one each way.
    limb(img, [(8, 0), (14, -6), (17, -10)], 6.4, 3.8, F, D)
    oval(img, 7, 1, 4.6, 4, haunch)
    paw(img, 18, -12)
    limb(img, [(-5, 3), (-13, 6), (-18, 7)], 5.4, 3.8, F, D)
    paw(img, -20, 7)
    h = head(coat)
    img.alpha_composite(h, (MID - 19, MID - 14))
    down, up = math.pi / 2, -math.pi / 2
    out = []
    for i in range(STEPS):
        deg = 360.0 * i / STEPS
        f = turned(img, deg)
        claws(f, -20, 7, down + 0.35, deg)
        claws(f, -14, 16, down - 0.15, deg)
        claws(f, 18, -12, up + 0.35, deg)
        claws(f, 21, 1, up - 0.1, deg)
        out.append(cell(f))
    return [borrowed(coat, "ATTACK_DOWN.png", 1)] + out + [borrowed(coat, "ATTACK_DOWN.png", 5)]


# --- Buzzsaw: rolled up tight, claws round the rim ---------------------------------

def buzzsaw(coat):
    fur, haunch = COATS[coat], HAUNCH[coat]
    F, D, L, K = fur["F"], fur["D"], fur["L"], fur["K"]
    img = new()
    oval(img, 1, 1, 13, 12.4, K)
    oval(img, 1, 1, 12.4, 11.8, D)
    oval(img, 1, 0, 12, 11.2, F)
    oval(img, 5, 3, 6.4, 6, D)
    oval(img, 5, 3, 5.6, 5.2, haunch)
    # Stripes across its back, the tail wrapped round underneath.
    for a in (-1.5, -1.05, -0.6, -0.15):
        dot(img, [(1 + math.cos(a) * r, math.sin(a) * r) for r in (8.5, 9.5, 10.5, 11.3)], D)
        dot(img, [(1 + math.cos(a + 0.09) * r, math.sin(a + 0.09) * r) for r in (9.5, 10.5, 11.3)], D)
    arc = [(1 + math.cos(a) * 11.4, 1 + math.sin(a) * 10.8) for a in [0.25 + k * 0.17 for k in range(15)]]
    limb(img, arc, 3.4, 3.4, D)
    limb(img, arc[1:9], 1.4, 1.4, L if coat == "" else F)
    limb(img, arc[11:], 3.4, 2.6, WHITE)
    h = head(coat)
    img.alpha_composite(h, (MID - 15, MID - 12))
    paw(img, -9, 7)
    paw(img, 12, -4)
    paw(img, 6, 11, False)
    out = []
    for i in range(STEPS):
        deg = 360.0 * i / STEPS
        f = turned(img, deg)
        claws(f, -10, 7, math.pi / 2 + 0.7, deg)
        claws(f, 13, -4, -math.pi / 2 + 0.6, deg)
        claws(f, 6, 12, 0.35, deg)
        out.append(cell(f))
    return [borrowed(coat, "ATTACK_DOWN.png", 1)] + out + [borrowed(coat, "ATTACK_DOWN.png", 5)]


# --- Pirouette: up on its hind legs, arms out, round and round ----------------------

def pirouette(coat):
    fur, haunch = COATS[coat], HAUNCH[coat]
    F, D, L, K = fur["F"], fur["D"], fur["L"], fur["K"]
    face = head(coat)
    back = head(coat, False)
    px = back.load()
    for y in range(back.height):
        for x in range(back.width):
            if px[x, y][3]:
                ear = y < 5
                px[x, y] = (D if ear and px[x, y] not in (F, L) else F if y < 11 else D)
    for x, y in ((7, 5), (7, 6), (10, 5), (10, 6), (8, 8), (9, 8)):
        px[x, y] = D
    for x in range(back.width):  # no whiskers from behind
        for y in range(8, back.height):
            if x < 2:
                px[x, y] = CLEAR
    out = []
    for i in range(STEPS):
        t = math.tau * i / STEPS
        co, si = math.cos(t), math.sin(t)  # facing: left at 0, then toward us
        img, bob = new(), -1 if i % 4 in (1, 2) else 0
        parts = []

        def tail():
            limb(img, [(5 * co, 9), (12 * co, 8 + 2 * si), (17 * co, 3), (19 * co + 1, -1)], 4, 3, D)
            limb(img, [(19 * co + 1, -1), (19 * co + 1, -4)], 3.4, 2.4, WHITE)

        def body():
            oval(img, 0, 9, 8, 6.4, D)
            oval(img, 0, 1 + bob, 6.4, 10, D)
            oval(img, -0.4, 1 + bob, 5.8, 9.4, F)
            oval(img, -0.4, 8, 7.4, 5.6, F)
            oval(img, 4 * co * (1 if si > -0.4 else 0.4), 8, 4, 4, haunch)
            if si > -0.35:
                oval(img, -4 * co, 0 + bob, 3.2 + 1.2 * max(si, 0), 6, WHITE)
                dot(img, [(-4 * co + k, 6 + bob) for k in (-1, 0, 1)], PALE)
            else:
                dot(img, [(k, y + bob) for y in (-3, 1, 5) for k in (-2, -1, 0, 1, 2)], D)
            for s in (-1, 1):
                paw(img, s * 4 * abs(si) - 3 * co + s * 2, 15, True)

        def arm(s):
            # Out to each side of it: s = -1 reaches ahead, 1 behind.
            x, near = s * co * 17 - si * s * 3, s * si >= 0
            limb(img, [(s * co * 4, -3 + bob), (x * 0.6, -5 + bob), (x, -4 + bob)], 5, 3.6, F if near else D, D if near else K)
            paw(img, x + (2 if x > 0 else -2), -4 + bob, near)

        front = [lambda: arm(-1)] if -si >= 0 else [lambda: arm(1)]
        rear = [lambda: arm(1)] if -si >= 0 else [lambda: arm(-1)]
        (tail() if si > 0 else None)
        rear[0]()
        body()
        (tail() if si <= 0 else None)
        front[0]()
        h = (face if si > -0.35 else back)
        if co < -0.05:
            h = h.transpose(Image.FLIP_LEFT_RIGHT)
        img.alpha_composite(h, (round(MID - 9 - 2 * co), MID - 20 + bob))
        for s in (-1, 1):
            x = s * co * 17 - si * s * 3 + (2 if s * co * 17 - si * s * 3 > 0 else -2)
            if abs(co) > 0.3:
                claws(img, x, -4 + bob, 0.0 if x > 0 else math.pi, 0, 3, 0.4 if x > 0 else -0.4)
        out.append(cell(img, 1))
    return [borrowed(coat, "ATTACK_UP.png", 0)] + out + [borrowed(coat, "ATTACK_UP.png", 5)]


VERSIONS = {"pinwheel": pinwheel, "buzzsaw": buzzsaw, "pirouette": pirouette}
CHOSEN = "pinwheel"


def strip(cells):
    out = Image.new("RGBA", (CELL[0] * len(cells), CELL[1]), CLEAR)
    for i, c in enumerate(cells):
        out.paste(c, (i * CELL[0], 0))
    return out


if __name__ == "__main__":
    if len(sys.argv) > 1:
        for name, draw in VERSIONS.items():
            for coat in COATS:
                strip(draw(coat)).save(os.path.join(sys.argv[1], "%s_%s.png" % (name, "rosie" if coat else "sam")))
    else:
        for coat in COATS:
            strip(VERSIONS[CHOSEN](coat)).save(os.path.join(SPRITES, coat, "SPIN.png"))
