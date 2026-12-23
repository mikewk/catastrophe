"""Ability shrines (AbilityShrine, scripts/world/ability_shrine.gd): a carved
stone pedestal with a glowing paw print on it, and the token floating over
it: Double Jump's feather, Pounce Slam's paw coming down hard, Thick Coat's
tuft of fur.

Writes, to assets/pickups/:
  pedestal.png       the pedestal, drawn at 1x (shown at 2x, like the zone art)
  pedestal_glow.png  the paw print's light on its own (the shrine pulses it,
                     added on top)
  feather.png        Double Jump's feather, at 1x (shown at 1x, like the cat)
  slam_paw.png       Pounce Slam's paw, the same
  fur.png            Thick Coat's fur, the same
  cracked_floor.png  a cracked floor, for Pounce Slam's banner, at 1x (shown
                     at 2x, like the zone art)

Run: python3 tools/art/shrine_art.py
"""
import os

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "pickups")

# The pedestal: a cap, a column with the paw print, a stepped base.
# K outline, L lit stone, M stone, D shaded stone, G the paw's glow,
# g its dimmer edge, . clear.
PEDESTAL = [
    ".KKKKKKKKKKKK.",
    "KLLLLLLLLLLLDK",
    "KMMMMMMMMMMMDK",
    ".KDDDDDDDDDDK.",
    "..KLMMMMMMDK..",
    "..KLMMGMMMDK..",
    "..KLGMMMGMDK..",
    "..KLMMMMMMDK..",
    "..KLMGGGMMDK..",
    "..KLGGGGGMDK..",
    "..KLMGMGMMDK..",
    ".KKKKKKKKKKKK.",
    "KLLLLLLLLLLLDK",
    "KMMMMMMMMMMMDK",
    "KDDDDDDDDDDDDK",
    "KKKKKKKKKKKKKK",
]
STONE = {
    "K": (34, 28, 40, 255),
    "L": (176, 167, 152, 255),
    "M": (128, 120, 110, 255),
    "D": (88, 81, 76, 255),
    "G": (255, 226, 140, 255),
}

# The feather, quill down, worked out row by row: the vane widest a little
# above the middle, shaded on its left edge, sky-blue tips up its right, two
# notches where the barbs part; the gold quill down the middle; then a warm
# outline all round, so it reads on light walls and dark ones.
FEATHER_COLOURS = {
    "W": (255, 249, 232, 255),
    "C": (226, 206, 168, 255),
    "B": (150, 214, 255, 255),
    "Q": (222, 168, 70, 255),
    "O": (122, 84, 40, 255),
}


def feather_rows():
    import math
    vane, shaft = 21, 6
    w, h = 15, vane + shaft + 1
    grid = [["."] * w for _ in range(h)]

    def profile(t):
        return t ** 0.9 * (1.0 - t) ** 0.55

    peak = max(profile(i / 200.0) for i in range(201))
    mids = []
    for y in range(vane):
        t = (y + 0.5) / vane
        mid = 7 + round(1.4 * (1.0 - t) ** 2)  # the tip leans right
        mids.append(mid)
        width = 5.3 * profile(t) / peak
        left, right = max(0, round(width)), max(0, round(width * 0.8))
        for x in range(mid - left, mid + right + 1):
            if x == mid and y >= 3:
                c = "Q"
            elif x == mid - left and left > 0:
                c = "C"
            elif x == mid + right and t < 0.7 and right > 0:
                c = "B"
            else:
                c = "W"
            grid[y][x] = c

    def notch(y, side, depth):
        # Cut in from the vane's edge on one side: the barbs parting.
        row = grid[y]
        xs = [x for x in range(w) if row[x] != "."]
        edge = xs[0] if side < 0 else xs[-1]
        for k in range(depth):
            row[edge - side * k] = "."

    notch(13, -1, 2)
    notch(14, -1, 1)
    notch(8, 1, 2)
    notch(9, 1, 1)
    for y in range(vane, vane + shaft):
        grid[y][mids[-1]] = "Q"
    for y in range(h):
        for x in range(w):
            if grid[y][x] == "." and any(
                    0 <= x + dx < w and 0 <= y + dy < h and grid[y + dy][x + dx] not in ".O"
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                grid[y][x] = "O"
    return ["".join(r) for r in grid]


FEATHER = feather_rows()


def draw(rows, colours, only=None):
    img = Image.new("RGBA", (len(rows[0]), len(rows)), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c in colours and (only is None or c in only):
                img.putpixel((x, y), colours[c])
    return img


# Pounce Slam's paw, coming down in a burst: O outline, W fur, C its shade,
# P pads, B the blow's light.
SLAM_PAW = [
    "....OOOOOOO....",
    "...OWWWWWWCO...",
    "...OWWWWWWCO...",
    "...OWWWWWWCO...",
    "..OWWWWWWWWCO..",
    ".OWPWWPWWPWWCO.",
    ".OWPPWPPWPPWCO.",
    ".OWWWWWWWWWWCO.",
    ".OWWWPPPPPWWCO.",
    ".OCWPPPPPPPWCO.",
    "..OCWPPPPPWCO..",
    "...OOOOOOOOO...",
    "B......B......B",
    ".BB...BBB...BB.",
    "BBBBB.BBB.BBBBB",
]
SLAM_COLOURS = {
    "O": (84, 56, 40, 255), "W": (255, 249, 232, 255), "C": (226, 206, 168, 255),
    "P": (240, 128, 140, 255), "B": (127, 216, 255, 255),
}


def fur():
    """Thick Coat's token: a round tuft of ginger fur, ruffled all round."""
    import math
    w = h = 17
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    outline, dark, mid, light = (92, 48, 34, 255), (191, 111, 74, 255), (230, 156, 105, 255), (252, 218, 178, 255)

    def inside(x, y):
        dx, dy = x - 8, y - 8
        r = 6.0 + 1.3 * math.cos(9 * math.atan2(dy, dx) + 0.6)
        return math.hypot(dx, dy) <= r

    for y in range(h):
        for x in range(w):
            if inside(x, y):
                # Strands running out from the middle, lit from the top left.
                dx, dy = x - 8, y - 8
                strand = math.sin(9 * math.atan2(dy, dx) + 0.6 + math.hypot(dx, dy) * 0.5)
                lit = -(dx + dy) * 0.09 + strand * 0.55
                c = light if lit > 0.35 else (dark if lit < -0.55 else mid)
                img.putpixel((x, y), c)
            elif any(inside(x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                img.putpixel((x, y), outline)
    return img


# A slab of floor, cracked through.
CRACKED = [
    "KKKKKKKKKKKKKKKK",
    "KLLLLLKLLLLKLLLK",
    "KMMMMKMMMMMKMMMK",
    "KMMMMMKMMMKMMMMK",
    "KMMKKKMKKKMKKMMK",
    "KDDDDKDDDKDDDKDK",
    "KKKKKKKKKKKKKKKK",
]


def main():
    os.makedirs(OUT, exist_ok=True)
    draw(PEDESTAL, STONE).save(os.path.join(OUT, "pedestal.png"))
    draw(PEDESTAL, STONE, only="G").save(os.path.join(OUT, "pedestal_glow.png"))
    draw(FEATHER, FEATHER_COLOURS).save(os.path.join(OUT, "feather.png"))
    draw(SLAM_PAW, SLAM_COLOURS).save(os.path.join(OUT, "slam_paw.png"))
    fur().save(os.path.join(OUT, "fur.png"))
    draw(CRACKED, STONE).save(os.path.join(OUT, "cracked_floor.png"))
    print("Wrote", OUT)


if __name__ == "__main__":
    main()
