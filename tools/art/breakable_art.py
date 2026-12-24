"""Things the cat can knock over or smash (Breakable,
scripts/world/breakable.gd), and what the scene of it being thrown out needs
(ThrownOut, scripts/ui/thrown_out.gd). At half size, shown at 2x like the
furniture they stand on.

Writes:
  assets/breakables/<art>.png    each standing on its image's bottom edge
  assets/story/<name>.png        the owner's legs and arm (nobody ever sees
                                 more of them than that), and an open door

Run: python3 tools/art/breakable_art.py, then godot --headless --import
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from house_art import OUT, P, ROOT, bx  # noqa: E402
from pixelkit import ellipse, hline, line, new, px, rect, save, vline  # noqa: E402

BREAKABLES = os.path.join(ROOT, "assets", "breakables")
STORY = os.path.join(ROOT, "assets", "story")


def turned(w, profile, dark, mid, light, shine):
    """A pot turned on a wheel: half its width at each row, lit from the left."""
    img = new(w, len(profile))
    cx = (w - 1) / 2.0
    for y, r in enumerate(profile):
        for x in range(w):
            d = (x - cx) / max(r, 0.5)
            if abs(x - cx) > r:
                continue
            c = OUT if abs(x - cx) > r - 1 else shine if -0.62 < d < -0.38 and r > 2 else light if d < -0.1 else mid if d < 0.5 else dark
            px(img, x, y, c)
    for x in range(w):
        if abs(x - cx) <= profile[0]:
            px(img, x, 0, OUT)
        if abs(x - cx) <= profile[-1]:
            px(img, x, len(profile) - 1, OUT)
    return img


def vase_blue():
    """The mantelpiece's: willow pattern, round, smug."""
    img = turned(12, [2.5, 3.5, 2.5, 2.5, 3.5, 4.5, 5.5, 5.5, 5.5, 5.5, 5.5, 4.5, 4.5, 3.5, 3.5],
                 P["blue2"], P["tile2"], P["china"], P["white"])
    for x, y in ((3, 7), (4, 6), (5, 7), (6, 8), (7, 7), (8, 6), (4, 9), (6, 10), (8, 9), (5, 11), (7, 11), (6, 6), (5, 9)):
        px(img, x, y, P["blue"])
    hline(img, 4, 7, 4, P["blue"])
    hline(img, 4, 7, 13, P["blue"])
    return img


def vase_green():
    """The landing's: tall, thin, with three peacock feathers in it."""
    pot = turned(10, [3.5, 2.5, 1.5, 1.5, 1.5, 2.5, 2.5, 3.5, 3.5, 4.5, 4.5, 4.5, 4.5, 3.5, 3.5, 2.5, 2.5, 3.5],
                 P["green1"], P["green2"], P["green3"], P["d4"])
    hline(pot, 3, 6, 5, P["gold"])
    hline(pot, 2, 7, 14, P["gold"])
    img = new(14, 30)
    for x0, y0, x1, y1 in ((6, 13, 2, 3), (7, 13, 7, 1), (7, 13, 11, 4)):
        line(img, x0, y0, x1, y1, P["leaf2"])
        ellipse(img, x1 - 1, y1 - 1, 4, 5, P["leaf"], P["leaf2"])
        px(img, x1, y1 + 1, P["blue"])
        px(img, x1 + 1, y1 + 1, P["blue2"])
        px(img, x1, y1, P["gold"])
    for y in range(pot.height):
        for x in range(pot.width):
            c = pot.getpixel((x, y))
            if c[3]:
                img.putpixel((x + 2, y + 12), c)
    return img


def urn():
    """The dining room's: enormous, gilded, hideous, and an heirloom."""
    prof = [7.5, 8.5, 6.5, 5.5, 5.5, 6.5, 8.5, 9.5, 10.5, 11.5, 11.5, 11.5, 11.5, 11.5, 11.5, 10.5, 10.5, 9.5, 8.5, 7.5, 6.5, 5.5, 4.5, 3.5,
            3.5, 5.5, 6.5, 6.5]
    pot = turned(26, prof, P["iron1"], P["c1"], P["c2"], P["c3"])
    img = new(34, len(prof))
    for side in (-1, 1):  # handles like ears
        for i in range(9):
            a = math.pi * i / 8
            x = 16.5 + side * (9 + 6 * math.sin(a))
            px(img, round(x), 3 + i, P["brass2"])
            px(img, round(x) + side, 3 + i, OUT)
            px(img, round(x) - side, 3 + i, P["brass1"])
    for y in range(pot.height):
        for x in range(26):
            c = pot.getpixel((x, y))
            if c[3]:
                img.putpixel((x + 4, y), c)
    for y, r in ((1, 7), (8, 9), (17, 8), (26, 5)):
        hline(img, 17 - r, 16 + r, y, P["gold"])
        hline(img, 17 - r, 17 - r // 2, y, P["brass3"])
    # A cherub, or possibly a potato.
    ellipse(img, 13, 10, 7, 6, P["f4"], P["brass1"])
    px(img, 15, 12, OUT)
    px(img, 17, 12, OUT)
    hline(img, 15, 17, 14, P["f1"])
    for x, y in ((11, 11), (10, 12), (11, 13), (21, 11), (22, 12), (21, 13)):
        px(img, x, y, P["white"])
    return img


def crates():
    """Tea chests jammed into the serving shaft: four cells wide, two tall."""
    img = new(32, 16)
    for x in (0, 16):
        bx(img, x, 0, 16, 16, P["o3"], P["o4"], P["o2"])
        for y in (4, 11):
            hline(img, x + 1, x + 14, y, P["o2"])
        for a in (x + 1, x + 13):
            rect(img, a, 1, 2, 14, P["iron3"])
            vline(img, a, 1, 14, P["glass1"])
        for i, row in enumerate(("###.##.#", ".#.#.#.#", ".#.##.##", ".#.#.#.#", ".#.##.#.#"[:8])):
            for j, ch in enumerate(row):
                if ch == "#":
                    px(img, x + 4 + j, 5 + i, P["marker"])
    # Splits in the lids: these have been stood on before.
    for x in (6, 7, 8, 22, 23, 24, 25):
        px(img, x, 1, P["o1"])
    for x in (8, 9, 23):
        px(img, x, 2, P["o1"])
    return img


def teapot():
    img = new(14, 10)
    ellipse(img, 3, 2, 9, 8, P["c3"], OUT)
    line(img, 2, 5, 0, 3, OUT)
    px(img, 1, 4, P["c3"])
    for x, y in ((12, 4), (13, 5), (13, 6), (12, 7)):
        px(img, x, y, OUT)
    hline(img, 5, 9, 2, OUT)
    rect(img, 6, 0, 3, 2, P["c2"])
    for x, y in ((5, 5), (8, 6), (6, 8), (9, 4)):
        px(img, x, y, P["p4"])
    return img


def portrait():
    """A photograph in a stand-up frame, of someone cross."""
    img = new(10, 12)
    bx(img, 0, 0, 10, 12, P["brass2"], P["brass3"], P["brass1"])
    rect(img, 2, 2, 6, 8, P["p2"])
    ellipse(img, 3, 3, 4, 4, P["p4"])
    rect(img, 2, 7, 6, 3, P["iron2"])
    hline(img, 3, 6, 5, P["iron2"])
    return img


# --- The owner --------------------------------------------------------------------

GOWN = {"d": (74, 34, 58), "m": (104, 48, 78), "l": (140, 72, 104), "line": (206, 160, 92), "cord": (230, 198, 120)}
PJ = {"a": (196, 212, 230), "b": (120, 146, 186)}
SLIP = {"d": (120, 78, 50), "m": (170, 116, 72), "l": (206, 156, 104), "pom": (240, 232, 220)}
SKIN = {"m": (232, 186, 154), "d": (198, 142, 112)}


def tartan(x, y):
    if x % 9 == 4 or y % 11 == 6:
        return GOWN["line"]
    if x % 9 in (0, 1) or y % 11 in (0, 1):
        return GOWN["d"]
    return GOWN["m"]


def gown_and_legs(step, swing=0):
    """The owner from the waist down, facing left: a tartan dressing gown,
    striped pyjamas, slippers with pompoms. `step` -1, 0 or 1."""
    img = new(64, 140)
    for near in (False, True):
        fx = 20 + (step * 9 if near else -step * 9) + (6 if near else 0)
        lift = round(6 * max(0, swing if near else -swing)) if swing else 0
        for y in range(96, 132 - lift):  # a leg
            t = (y - 96) / (36.0 - lift)
            x0 = int(26 + (fx - 20) * t - lift * math.sin(t * math.pi) + (0 if near else 2))
            for x in range(x0, x0 + 13):
                c = PJ["b"] if (x - x0) % 4 == 1 else PJ["a"]
                px(img, x, y, OUT if x in (x0, x0 + 12) else c if near else tuple(int(v * 0.78) for v in c))

        sx, sy = int(fx) - 3, 131 - lift
        ellipse(img, sx, sy, 23, 9, SLIP["m"] if near else SLIP["d"], OUT)
        rect(img, sx + 1, sy + 6, 21, 2, SLIP["d"])
        hline(img, sx + 1, sx + 21, sy + 8, OUT)
        ellipse(img, sx + 3, sy - 2, 6, 5, SLIP["pom"], OUT)
    for y in range(0, 104):
        half = 17 + y * 0.09 + math.sin(y / 24) * abs(swing) * 2
        x0, x1 = int(33 - half), int(33 + half)
        for x in range(x0, x1 + 1):
            c = tartan(x + y // 14, y)
            if x > x1 - 9:
                c = tuple(int(v * 0.8) for v in c)
            px(img, x, y, OUT if x in (x0, x1) or y == 103 else c)
        px(img, int(26 - y * 0.05), y, GOWN["d"])  # where it wraps over
        px(img, int(27 - y * 0.05), y, GOWN["l"])
    for i in range(34):  # the cord's end
        px(img, 24 + int(math.sin(i / 5.0) * 1.5), 4 + i, GOWN["cord"])
        px(img, 25 + int(math.sin(i / 5.0) * 1.5), 4 + i, SLIP["m"])
    return img


def arm():
    """An arm reaching down from out of sight, its hand (at the bottom)
    holding something by the scruff."""
    img = new(24, 110)
    for y in range(0, 92):
        for x in range(3, 21):
            px(img, x, y, OUT if x in (3, 20) else tartan(x, y))
    bx(img, 1, 88, 22, 6, GOWN["l"], GOWN["line"], GOWN["d"])
    rect(img, 6, 94, 12, 8, SKIN["m"])
    vline(img, 5, 94, 101, OUT)
    vline(img, 18, 94, 101, OUT)
    vline(img, 17, 94, 101, SKIN["d"])
    for i, x in enumerate((5, 9, 13)):  # fingers, closed
        bx(img, x, 100, 5, 8 - i % 2, SKIN["m"], SKIN["m"], SKIN["d"])
    return img


def doorway():
    """The back door from outside, standing open: the light behind it."""
    img = new(34, 58)
    rect(img, 0, 0, 34, 58, P["iron1"])
    rect(img, 3, 3, 28, 55, P["sun"])
    rect(img, 3, 3, 28, 30, P["sun_hot"])
    rect(img, 3, 40, 28, 18, P["q3"])
    for x in range(3, 31, 7):
        vline(img, x, 40, 57, P["q2"])
    hline(img, 3, 30, 47, P["q2"])
    return img


def main():
    stride = new(64 * 12, 140)
    for i in range(12):
        phase = i * math.tau / 12
        stride.paste(gown_and_legs(math.cos(phase), math.sin(phase)), (64 * i, 0))
    save(stride, STORY, "stride")
    for name, img in {"vase_blue": vase_blue(), "vase_green": vase_green(), "urn": urn(), "crates": crates(), "teapot": teapot(),
                      "portrait": portrait()}.items():
        save(img, BREAKABLES, name)
    for name, img in {"owner_0": gown_and_legs(0), "owner_1": gown_and_legs(1), "owner_2": gown_and_legs(-1), "owner_arm": arm(), "doorway": doorway()}.items():
        save(img, STORY, name)


if __name__ == "__main__":
    main()
