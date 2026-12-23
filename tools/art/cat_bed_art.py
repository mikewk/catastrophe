"""The cat bed (CatBed, scripts/world/cat_bed.gd), where the cat rests and
the game saves: a round plush bed, its fleece showing over a padded rim with
a paw print on the front.

Writes, to assets/pickups/ (the rim at 1x, shown at 2x like the zone art):
  bed_back.png   the back of the rim and the fleece (drawn behind the cat)
  bed_front.png  the front of the rim (drawn over the cat's edge)
  bed_paw.png    the paw print on it (shown at 1x; it glows)
and to assets/ui/:
  map_bed.png       a found bed on the map, at 1x
  map_bed_gold.png  the same in gold: the one the cat comes back to (Hard)

Run: python3 tools/art/cat_bed_art.py
"""
import os

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
PICKUPS = os.path.join(HERE, "..", "..", "assets", "pickups")
UI = os.path.join(HERE, "..", "..", "assets", "ui")

# K outline, T rim, t its light, d its shade, C fleece, c its shade,
# G paw print, . clear.
BACK = [
    "....KKKKKKKKKKKKKK....",
    "..KKttttttttttttttKK..",
    ".KtTTTTTTTTTTTTTTTTtK.",
    "KtTTccccccccccccccTTdK",
    "KTTcCCCCCCCCCCCCCCcTdK",
    "KTTCCCCCCCCCCCCCCCCTdK",
    "KTdCCCCCCCCCCCCCCCCddK",
    "KTdCCCCCCCCCCCCCCCCddK",
    ".KdddddddddddddddddK..",
    "..KKKKKKKKKKKKKKKKK...",
]
# The paw print, sewn on the front of the rim: at 1x (the rim's too low for
# one in 2x pixels).
PAW = [
    "..G.G..",
    "G.G.G.G",
    "G.....G",
    "..GGG..",
    ".GGGGG.",
    ".GGGGG.",
]
COLOURS = {
    "K": (34, 28, 40, 255),
    "T": (62, 110, 142, 255),
    "t": (104, 160, 186, 255),
    "d": (42, 76, 108, 255),
    "C": (250, 238, 214, 255),
    "c": (214, 194, 164, 255),
    "G": (255, 214, 110, 255),
}
# The map's icon: a little bed, side on, with a cushion.
ICON = [
    ".KKK...KKK.",
    "KTTKKKKKTTK",
    "KTTCCCCCTTK",
    "KTTTTTTTTTK",
    "KdddddddddK",
    ".KKKKKKKKK.",
]
ICON_BLUE = dict(COLOURS, K=(16, 12, 22, 255), T=(142, 212, 240, 255), d=(84, 150, 190, 255), C=(255, 250, 235, 255))
ICON_GOLD = dict(COLOURS, K=(16, 12, 22, 255), T=(255, 214, 92, 255), d=(216, 146, 40, 255), C=(255, 250, 225, 255))


def draw(rows, colours):
    img = Image.new("RGBA", (max(len(r) for r in rows), len(rows)), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c in colours:
                img.putpixel((x, y), colours[c])
    return img


def front():
    """The front of the rim: a padded roll, higher at the sides, dipping in
    the middle so the cat shows over it."""
    w, h = 22, 10
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for x in range(w):
        side = min(x, w - 1 - x)
        top = {0: 5, 1: 5, 2: 5}.get(side, 6)
        bottom = {0: 7, 1: 8}.get(side, 9)
        for y in range(top, bottom + 1):
            if y in (top, bottom) or side == 0:
                c = "K"
            elif y == top + 1:
                c = "t"
            elif y == bottom - 1:
                c = "d"
            else:
                c = "T"
            img.putpixel((x, y), COLOURS[c])
    return img


def main():
    os.makedirs(PICKUPS, exist_ok=True)
    draw(BACK, COLOURS).save(os.path.join(PICKUPS, "bed_back.png"))
    front().save(os.path.join(PICKUPS, "bed_front.png"))
    draw(PAW, COLOURS).save(os.path.join(PICKUPS, "bed_paw.png"))
    draw(ICON, ICON_BLUE).save(os.path.join(UI, "map_bed.png"))
    draw(ICON, ICON_GOLD).save(os.path.join(UI, "map_bed_gold.png"))
    print("Wrote the cat bed and its map icons")


if __name__ == "__main__":
    main()
