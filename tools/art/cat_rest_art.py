"""The cat curling up in a cat bed (CatBed, scripts/world/cat_bed.gd), for
both coats: Sam (ginger) and Rosie (tuxedo).

Writes, to assets/sprites/player/ and assets/sprites/player/tuxedo/, sheets
of left-facing 80x64 cells with the feet at (40, 48), like the rest:
  CURL.png    sitting, eyes closing, lying down, head down (4 cells)
  SLEEP.png   curled up asleep, breathing, an ear flicking once (8 cells)

The heads (and the sitting cells) come from each coat's own IDLE sheet, so
they match; the curled body is drawn here. The eye keys #0069AA / #0098DC
only show in the first cell, where the eyes are open.

Run: python3 tools/art/cat_rest_art.py
then godot --headless --import, and build_cat_frames.gd for each coat.
"""
import os

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SPRITES = os.path.join(HERE, "..", "..", "assets", "sprites", "player")
CELL = (80, 64)
WHITE, PALE = (255, 255, 255, 255), (199, 207, 221, 255)

# Each coat's fur: F fur, D its shade and stripes, L its light, K darkest
# (closed eyes, creases).
COATS = {
    "": {"F": (230, 156, 105, 255), "D": (191, 111, 74, 255), "L": (246, 202, 159, 255), "K": (138, 72, 54, 255)},
    "tuxedo": {"F": (34, 38, 55, 255), "D": (20, 23, 37, 255), "L": (56, 62, 81, 255), "K": (11, 13, 22, 255)},
}
# Rosie's haunch, softer than her light fur.
HAUNCH = {"": (246, 202, 159, 255), "tuxedo": (41, 45, 64, 255)}
# Where the head is in IDLE's first cell: its box, and the rows of the eyes.
HEAD = (26, 20, 44, 34)


def close_eyes(img, fur):
    """Shuts the eyes of a cell from IDLE's first: lids of fur, and a dark
    curved lash under each."""
    out = img.copy()
    dy = 0
    # The far eye (left) and the near one, as they sit in IDLE's first cell.
    for x0, x1 in ((28, 30), (33, 37)):
        for y in range(27, 30):
            for x in range(x0, x1 + 1):
                if out.getpixel((x, y))[3]:
                    out.putpixel((x, y + dy), fur["L"] if y == 27 else fur["F"])
    for x, y in ((28, 28), (29, 29), (30, 29), (33, 29), (34, 29), (35, 29), (36, 28)):
        out.putpixel((x, y), fur["K"])
    return out


def head_of(img):
    """The head alone, on a clear cell."""
    out = Image.new("RGBA", CELL, (0, 0, 0, 0))
    part = img.crop(HEAD)
    out.paste(part, HEAD[:2])
    return out


def inside(x, y, cx, cy, rx, ry):
    return ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1.0


def body(fur, haunch, top):
    """The curled body: a low mound, `top` px high, striped along its back,
    the haunch at the right, the tail wrapped round the front."""
    img = Image.new("RGBA", CELL, (0, 0, 0, 0))
    cx, rx, base = 42.5, 14.5, 48
    for y in range(base - top, base):
        for x in range(26, 60):
            # Half an ellipse, squared off a little at the bottom.
            if not inside(x, y, cx, base - 3, rx, top - 3) and not (y >= base - 3 and abs(x + 0.5 - cx) <= rx - (y - base + 3)):
                continue
            c = fur["F"]
            edge = not inside(x, y, cx - 0.5, base - 2, rx - 1.3, top - 4.2)
            if edge and x > cx + 4:
                c = fur["D"]
            img.putpixel((x, y), c)
    # Stripes over the back, leaning with it.
    for sx, length in ((38, 4), (42, 5), (46, 4)):
        for k in range(length):
            x, y = sx + k // 2, base - top + 1 + k
            for px in (x, x + 1):
                if img.getpixel((px, y))[3]:
                    img.putpixel((px, y), fur["D"])
    # The haunch.
    for y in range(base - 11, base - 3):
        for x in range(44, 56):
            if inside(x, y, 49.5, base - 6.5, 4.6, 4.0) and img.getpixel((x, y))[3]:
                img.putpixel((x, y), haunch)
    # The tail, from the rump round the front to the chin, its tip white.
    for x in range(29, 56):
        rise = 1 if x > 52 else 0
        for k, c in enumerate((fur["K"] if x > 36 else None, fur["L"], fur["F"], fur["D"])):
            if c is None:
                continue
            y = base - 4 + k - rise
            if x > 54 and k == 1:
                continue
            tip = x < 35
            if tip:
                c = {1: WHITE, 2: WHITE, 3: PALE}[k]
                if x == 29 and k != 2:
                    continue
            img.putpixel((x, y), c)
    # Rounded off at the rump.
    for y, last in ((base - 5, 56), (base - 4, 56), (base - 3, 55), (base - 2, 54), (base - 1, 52)):
        for x in range(last + 1, 60):
            img.putpixel((x, y), (0, 0, 0, 0))
        img.putpixel((last, y), fur["D"])
    return img


def curled(coat, idle, top, head_dy, head_dx=0, ear=False):
    fur = COATS[coat]
    img = body(fur, HAUNCH[coat], top)
    head = head_of(close_eyes(idle, fur))
    if ear:
        # The near ear flicks: its tip a pixel lower, leaning back.
        tip = head.crop((37, 20, 42, 23))
        head.paste((0, 0, 0, 0), (37, 20, 42, 23))
        head.paste(tip, (38, 21), tip)
    moved = Image.new("RGBA", CELL, (0, 0, 0, 0))
    moved.paste(head, (head_dx, head_dy))
    tail = img.crop((0, 44, 80, 48))
    img.alpha_composite(moved)
    # The tail's tip lies over the chin.
    over = Image.new("RGBA", CELL, (0, 0, 0, 0))
    over.paste(tail, (0, 44))
    for x in range(80):
        for y in range(45, 48):
            if x < 36:
                p = over.getpixel((x, y))
                if p[3]:
                    img.putpixel((x, y), p)
    return img


def sheet(cells):
    out = Image.new("RGBA", (CELL[0] * len(cells), CELL[1]), (0, 0, 0, 0))
    for i, c in enumerate(cells):
        out.paste(c, (i * CELL[0], 0))
    return out


def main():
    for coat in COATS:
        folder = os.path.join(SPRITES, coat)
        idle = Image.open(os.path.join(folder, "IDLE.png")).convert("RGBA").crop((0, 0) + CELL)
        fur = COATS[coat]
        low = 13  # the head's drop from sitting to lying on its paws
        curl = [idle, close_eyes(idle, fur), curled(coat, idle, 13, low - 6), curled(coat, idle, 14, low - 2)]
        sleep = []
        for i in range(8):
            up = i in (2, 3, 4)
            sleep.append(curled(coat, idle, 15 if up else 14, low - (1 if i in (3, 4) else 0), 0, i == 6))
        sheet(curl).save(os.path.join(folder, "CURL.png"))
        sheet(sleep).save(os.path.join(folder, "SLEEP.png"))
    print("Wrote CURL.png and SLEEP.png for both coats")


if __name__ == "__main__":
    main()
