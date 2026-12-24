"""The NPCs (Npc, scripts/world/npc.gd), their heads for the talk bubble
(DialogueBox), quest item and reward icons, the marks over NPCs and on the
map, and the locked door.

Writes, to assets/npcs/:
  <npc>.png        the character: a row for each animation (idle, talk,
                   react), cells as its file in data/npcs/ says ("sprite").
                   Facing left, standing on the cell's bottom, in its middle.
                   Cats and mice are at 1x, like the cat; people and spirits
                   at half size (shown at 2x), like the furniture they stand by
  <npc>_head.png   its head: 24x24 cells (shown at 2x), a column each for
                   still, blinking and two of talking, a row for each mood
                   (plain, happy, cross)
  sam_head.png, rosie_head.png    the same for the cat, from each coat's IDLE
                   sheet (the eye keys #0069AA / #0098DC kept, so any eye
                   colour works)
  mark_<kind>.png  offer, ready and part: over an NPC, and on the map
  door.png         a locked door, half size, 8x32
  icons/<id>.png   16x16

Barnaby is Sam's IDLE sheet in grey, with a torn ear and amber eyes.

Run: python3 tools/art/npc_art.py, then godot --headless --import
"""
import os

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
OUT = os.path.join(ROOT, "assets", "npcs")
CATS = os.path.join(ROOT, "assets", "sprites", "player")
CLEAR = (0, 0, 0, 0)
INK = (38, 28, 40, 255)
MOUTH, TONGUE = (92, 24, 40, 255), (226, 92, 104, 255)
HEAD = 24
MOODS = ["plain", "happy", "cross"]


def rgb(h, a=255):
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def new(w, h):
    return Image.new("RGBA", (w, h), CLEAR)


def put(img, pts, c):
    for x, y in pts:
        if 0 <= x < img.width and 0 <= y < img.height:
            img.putpixel((x, y), c)


def oval(img, x0, y0, x1, y1, c):
    ImageDraw.Draw(img).ellipse([x0, y0, x1, y1], fill=c)


def poly(img, pts, c):
    ImageDraw.Draw(img).polygon(pts, fill=c)


def box(img, x0, y0, x1, y1, c):
    ImageDraw.Draw(img).rectangle([x0, y0, x1, y1], fill=c)


def outlined(img, c=INK):
    """The same with a one-pixel line round everything drawn."""
    out = img.copy()
    for y in range(img.height):
        for x in range(img.width):
            if img.getpixel((x, y))[3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if 0 <= x + dx < img.width and 0 <= y + dy < img.height and img.getpixel((x + dx, y + dy))[3]:
                    out.putpixel((x, y), c)
                    break
    return out


def grid(rows, colours):
    img = new(max(len(r) for r in rows), len(rows))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in colours:
                img.putpixel((x, y), colours[ch])
    return img


def shifted(img, dx, dy, area=None):
    """`area` (a box) of the picture moved, the rest left where it is."""
    if area is None:
        area = (0, 0, img.width, img.height)
    out = img.copy()
    part = img.crop(area)
    out.paste(CLEAR, area)
    out.alpha_composite(part, (max(area[0] + dx, 0), max(area[1] + dy, 0)),
                        (max(-(area[0] + dx), 0), max(-(area[1] + dy), 0)))
    return out


def sheet(rows, w, h):
    out = new(w * max(len(r) for r in rows), h * len(rows))
    for y, row in enumerate(rows):
        for x, cell in enumerate(row):
            out.paste(cell, (x * w, y * h))
    return out


def save(img, name):
    path = os.path.join(OUT, name + ".png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)


# --- Cats: Sam's and Rosie's heads, and Barnaby -----------------------------------

GREY = {
    "e69c69": "7d8290", "f6ca9f": "a9adb8", "bf6f4a": "5a5e70", "ffffff": "eceae4", "c7cfdd": "c3c3c8",
    "92a1b9": "8e909e", "f5555d": "c98088", "891e2b": "4a3444", "0069aa": "9a6414", "f68187": "dca0a4",
    "0098dc": "f0b63c", "8a4836": "3c3e50",
}
FUR = {"sam": ("e69c69", "f6ca9f", "8a4836"), "rosie": ("222637", "383e51", "0b0d16"), "barnaby": ("7d8290", "a9adb8", "3c3e50")}


def recoloured(img, table):
    out = img.copy()
    for y in range(img.height):
        for x in range(img.width):
            p = img.getpixel((x, y))
            key = "%02x%02x%02x" % p[:3]
            if p[3] and key in table:
                out.putpixel((x, y), rgb(table[key]))
    return out


def torn_ear(img, x, y):
    """A nick out of the near ear, whose tip's at (x, y)."""
    put(img, [(x, y), (x + 1, y), (x + 1, y + 1)], CLEAR)


def cat_head(cell, coat):
    """The four cells of each mood, from an IDLE cell: the head and chest."""
    fur, light, dark = (rgb(c) for c in FUR[coat])
    base = cell.crop((24, 18, 24 + HEAD, 18 + HEAD))
    for y in range(HEAD):  # the tail
        for x in range(21, HEAD):
            if y > 15 or x > 21:
                base.putpixel((x, y), CLEAR)
    far, near = (4, 5, 6), (9, 10, 11, 12, 13)

    def lids(img, shut):
        """Closed eyes: curved down asleep-like, or up, pleased."""
        for xs in (far, near):
            for y in (9, 10, 11):
                for x in xs:
                    if img.getpixel((x, y))[3]:
                        img.putpixel((x, y), fur if y > 9 else light)
        if shut:
            put(img, [(4, 10), (5, 11), (6, 11), (9, 11), (10, 11), (11, 11), (12, 10)], dark)
        else:
            put(img, [(4, 11), (5, 10), (6, 11), (9, 11), (10, 10), (11, 10), (12, 11)], dark)

    rows = []
    for mood in MOODS:
        cells = []
        for kind in range(4):
            img = base.copy()
            if kind == 1 or mood == "happy":
                lids(img, mood != "happy")
            elif mood == "cross":
                put(img, [(4, 8), (5, 9), (6, 9), (9, 9), (10, 9), (11, 8), (12, 8)], dark)
            if kind == 2:
                put(img, [(6, 14), (7, 14)], MOUTH)
            elif kind == 3:
                put(img, [(5, 14), (6, 14), (7, 14), (6, 15), (7, 15)], MOUTH)
                put(img, [(6, 15)], TONGUE)
            cells.append(img)
        rows.append(cells)
    return sheet(rows, HEAD, HEAD)


def barnaby(idle):
    cells = []
    for i in range(8):
        cell = recoloured(idle.crop((i * 80, 0, i * 80 + 80, 64)), GREY)
        # The near ear's tip, wherever this frame has it.
        for y in range(18, 26):
            xs = [x for x in range(37, 44) if cell.getpixel((x, y))[3]]
            if xs:
                torn_ear(cell, xs[0], y)
                break
        cells.append(cell)
    w, h = 40, 32
    cut = [c.crop((21, 16, 61, 48)) for c in cells]
    talk = []
    for i, k in enumerate((0, 2, 0, 3)):
        img = cut[0].copy()
        if k:
            top = 14  # the mouth's row in this crop
            put(img, [(9, top + 2), (10, top + 2)] + ([(9, top + 3)] if k == 3 else []), MOUTH)
        talk.append(img)
    # Scratched: ears back, a hop.
    react = [shifted(cut[0], 0, -1), shifted(cut[0], 1, -2), shifted(cut[0], 1, -1), cut[0]]
    save(sheet([cut, talk, react], w, h), "barnaby")
    save(cat_head(cells[0], "barnaby"), "barnaby_head")


# --- Pip ---------------------------------------------------------------------------

MOUSE = {
    "K": INK, "G": rgb("9c8478"), "g": rgb("75605c"), "L": rgb("dccab6"), "l": rgb("bba592"), "p": rgb("eba0a0"),
    "q": rgb("c07880"), "R": rgb("d2483e"), "r": rgb("98303c"), "E": rgb("1c1422"), "w": rgb("ffffff"), "T": rgb("d89090"),
}
PIP = [
    "....................",
    "....KKK....KKKK.....",
    "...KppGK..KpppGK....",
    "...KppGK..KpppGK....",
    "...KqpGKKKKqppGK....",
    "....KGGGGGGGGGK.....",
    "...KGGGGGGGGGgK.....",
    "..KGGwEGGwEGGgK.....",
    ".KLLGEEGGEEGGgK.....",
    "KpLLLLGGGGGGgK......",
    ".KKLLLLGGGGgK.......",
    "...KRRRRRRRRRK......",
    "...KrRRRRRRrRRK.....",
    "...KLLLKKKGGGRK..KK.",
    "..KGLLLLGGGGGgK.KTK.",
    "..KpLLLLGGGGGGgKTK..",
    "...KLLLlGGGGGGgKTK..",
    "...KKlllGGGGGgKTK...",
    "...KppKKKKppKKKK....",
    "...KKKK..KKKK.......",
]


def pip():
    base = grid(PIP, MOUSE)
    w, h = 20, 20
    blink = base.copy()
    for xs in ((5, 6), (9, 10)):
        put(blink, [(x, 7) for x in xs], MOUSE["G"])
        put(blink, [(x, 8) for x in xs], MOUSE["E"])
    breathe = shifted(base, 0, 1, (0, 0, w, 11))
    put(breathe, [(x, 0) for x in range(w)], CLEAR)
    twitch = base.copy()
    put(twitch, [(0, 9)], CLEAR)
    put(twitch, [(0, 8)], MOUSE["p"])
    talk1, talk2 = base.copy(), base.copy()
    put(talk1, [(3, 10), (4, 10)], MOUTH)
    put(talk2, [(3, 10), (4, 10), (5, 10), (4, 11)], MOUTH)
    # Scratched: straight up in the air, eyes wide.
    leap = base.copy()
    put(leap, [(5, 7), (6, 7), (9, 7), (10, 7), (4, 7), (8, 7)], MOUSE["w"])
    put(leap, [(4, 10), (3, 10), (4, 11)], MOUTH)
    save(sheet([
        [base, base, breathe, breathe, base, twitch, base, blink],
        [base, talk1, talk2, talk1],
        [shifted(leap, 0, -1), leap, leap, base],
    ], w, h), "pip")

    def head(mood, kind):
        img = new(HEAD, HEAD)
        G, g, L, l, p, q = (MOUSE[k] for k in "GgLlpq")
        # Ears, the far one first.
        oval(img, 3, 1, 9, 8, G)
        oval(img, 4, 2, 8, 7, p)
        oval(img, 12, 0, 21, 9, G)
        oval(img, 13, 1, 19, 8, p)
        put(img, [(18, 7), (17, 8), (19, 6), (8, 6)], q)
        # The head, its muzzle to the left.
        oval(img, 4, 5, 19, 17, G)
        oval(img, 1, 10, 11, 17, L)
        oval(img, 3, 7, 17, 14, G)
        put(img, [(x, 16) for x in range(5, 11)], l)
        put(img, [(18, 9), (18, 10), (19, 11), (18, 12), (18, 13), (17, 14), (16, 15), (15, 16)], g)
        # A scarf, and the shoulders.
        poly(img, [(6, 18), (17, 17), (20, 23), (4, 23)], G)
        box(img, 5, 17, 17, 19, MOUSE["R"])
        put(img, [(x, 19) for x in range(5, 18)] + [(9, 17), (13, 18)], MOUSE["r"])
        poly(img, [(14, 19), (17, 19), (18, 23), (15, 23)], MOUSE["R"])
        img = outlined(img)
        box(img, 0, 11, 1, 12, p)
        put(img, [(0, 13), (2, 11), (0, 10), (1, 10)], INK)
        # Whiskers and teeth.
        put(img, [(12, 14), (13, 14), (14, 13), (12, 16), (13, 16), (14, 17)], L)
        E, W = MOUSE["E"], MOUSE["w"]
        for x in (5, 12):
            if mood == "happy":
                put(img, [(x, 11), (x + 1, 10), (x + 2, 10), (x + 3, 11)], E)
            elif kind == 1:
                put(img, [(x, 10), (x + 1, 11), (x + 2, 11), (x + 3, 10)], E)
            else:
                box(img, x, 8, x + 2, 11, E)
                put(img, [(x, 8), (x + 1, 9)], W)
                if mood == "cross":  # worried, really: brows up in the middle
                    put(img, [(x, 6), (x + 1, 6), (x + 2, 7)] if x == 12 else [(x, 7), (x + 1, 6), (x + 2, 6)], INK)
        if kind == 2:
            put(img, [(4, 15), (5, 15), (6, 15)], MOUTH)
            put(img, [(4, 14), (5, 14)], W)
        elif kind == 3:
            box(img, 4, 15, 7, 16, MOUTH)
            put(img, [(4, 14), (5, 14)], W)
            put(img, [(5, 16), (6, 16)], TONGUE)
        else:
            put(img, [(4, 15), (5, 15), (6, 14)] if mood != "happy" else [(3, 14), (4, 15), (5, 15), (6, 15), (7, 14)], INK)
        return img

    save(sheet([[head(m, k) for k in range(4)] for m in MOODS], HEAD, HEAD), "pip_head")


# --- Mrs. Tulk ---------------------------------------------------------------------

TULK = {
    "skin": rgb("eab792"), "skin_d": rgb("c98a6c"), "blush": rgb("e08a78"), "hair": rgb("9a8f8c"), "hair_d": rgb("6e6468"),
    "dress": rgb("5a4668"), "dress_d": rgb("413250"), "dress_l": rgb("7a6488"), "white": rgb("f4efe4"), "white_d": rgb("cfc6bd"),
    "brass": rgb("dcae4a"),
}


def tulk_body(arm=0, mouth=0, blink=False, lean=0, brows=False):
    """`arm`: 0 folded, 1 out, palm up, 2 thrown up."""
    c = TULK
    img = new(28, 50)
    # The dress: a wide skirt to the floor, a buttoned bodice.
    poly(img, [(10, 25), (18, 25), (24, 48), (4, 48)], c["dress"])
    poly(img, [(16, 26), (18, 26), (24, 48), (19, 48)], c["dress_d"])
    put(img, [(x, 47) for x in range(5, 24, 3)] + [(x, 48) for x in range(4, 25, 1)], c["dress_d"])
    put(img, [(21, 40), (21, 41), (21, 42), (22, 43), (22, 44), (22, 45)], c["dress_l"])
    oval(img, 9, 13, 19, 27, c["dress"])
    # The apron.
    poly(img, [(9, 26), (15, 26), (17, 44), (5, 44)], c["white"])
    poly(img, [(14, 26), (15, 26), (17, 44), (15, 44)], c["white_d"])
    put(img, [(x, 43) for x in range(5, 17, 2)] + [(x, 44) for x in range(5, 18)], c["white_d"])
    box(img, 10, 17, 14, 25, c["white"])
    put(img, [(9, 25), (15, 25), (16, 25), (17, 25), (18, 26)], c["white_d"])
    box(img, 10, 12, 16, 13, c["white"])  # her collar
    # Keys at the waist.
    put(img, [(17, 27), (17, 28), (16, 29), (18, 29), (17, 30), (18, 31), (16, 31)], c["brass"])
    # The head: a mob cap over a grey bun.
    lx = lean
    oval(img, 8 + lx, 3, 18 + lx, 13, c["skin"])
    put(img, [(17 + lx, 8), (17 + lx, 9), (16 + lx, 11), (15 + lx, 12)], c["skin_d"])
    oval(img, 14 + lx, 4, 19 + lx, 10, c["hair"])
    put(img, [(18 + lx, 8), (17 + lx, 9), (18 + lx, 7)], c["hair_d"])
    oval(img, 8 + lx, 0, 20 + lx, 7, c["white"])
    put(img, [(x + lx, 6) for x in range(8, 20, 2)] + [(17 + lx, 2), (18 + lx, 3), (19 + lx, 4)], c["white_d"])
    put(img, [(7 + lx, 9), (7 + lx, 10)], c["skin"])  # her nose
    # Arms.
    if arm == 0:
        poly(img, [(15, 15), (19, 16), (20, 23), (12, 25), (10, 22)], c["dress"])
        put(img, [(19, 19), (19, 20), (19, 21), (18, 22), (17, 23), (16, 23), (15, 24)], c["dress_d"])
        box(img, 9, 22, 11, 24, c["skin"])
    elif arm == 1:
        poly(img, [(15, 15), (19, 16), (17, 23), (8, 22), (8, 19), (14, 20)], c["dress"])
        put(img, [(18, 18), (18, 19), (17, 21), (16, 22), (15, 22), (12, 22), (11, 22)], c["dress_d"])
        box(img, 4, 18, 7, 20, c["skin"])
        put(img, [(4, 17), (5, 17)], c["skin"])
    else:
        poly(img, [(15, 14), (19, 16), (22, 10), (20, 7), (17, 12)], c["dress"])
        poly(img, [(10, 14), (8, 17), (4, 11), (6, 8)], c["dress"])
        box(img, 20, 4, 22, 7, c["skin"])
        box(img, 4, 5, 6, 8, c["skin"])
    img = outlined(img)
    e = INK
    if blink:
        put(img, [(9 + lx, 9), (10 + lx, 9), (13 + lx, 9), (14 + lx, 9)], c["skin_d"])
    else:
        put(img, [(10 + lx, 8), (10 + lx, 9), (13 + lx, 8), (13 + lx, 9)], e)
    if brows:
        put(img, [(9 + lx, 6), (10 + lx, 7), (13 + lx, 7), (14 + lx, 6)], c["hair_d"])
    put(img, [(14 + lx, 10), (15 + lx, 10)], c["blush"])
    if mouth:
        put(img, [(10 + lx, 11), (11 + lx, 11)] + ([(10 + lx, 12), (11 + lx, 12)] if mouth == 2 else []), MOUTH)
    else:
        put(img, [(10 + lx, 11), (11 + lx, 11)], c["skin_d"])
    put(img, [(13, 15), (13, 16)], c["brass"])
    return img


def tulk():
    base = tulk_body()
    down = shifted(base, 0, 1, (0, 0, 28, 25))
    save(sheet([
        [base, base, base, down, down, down, base, tulk_body(blink=True)],
        [tulk_body(1), tulk_body(1, 1), tulk_body(0, 2), tulk_body(0, 1)],
        [tulk_body(2, 2, brows=True), tulk_body(2, 2, lean=1, brows=True), tulk_body(2, 1, brows=True), tulk_body(1, 1, brows=True)],
    ], 28, 50), "mrs_tulk")

    def head(mood, kind):
        c = TULK
        img = new(HEAD, HEAD)
        # Shoulders and collar.
        poly(img, [(4, 23), (7, 19), (17, 19), (21, 23)], c["dress"])
        poly(img, [(8, 21), (10, 18), (15, 18), (17, 21), (12, 23)], c["white"])
        put(img, [(12, 20), (12, 21)], c["brass"])
        # The bun, the face.
        oval(img, 15, 6, 22, 15, c["hair"])
        put(img, [(20, 13), (19, 14), (21, 12), (18, 14), (19, 10), (20, 10)], c["hair_d"])
        oval(img, 4, 5, 18, 20, c["skin"])
        put(img, [(17, 14), (17, 15), (16, 16), (16, 17), (15, 18), (14, 19), (13, 19), (12, 19)], c["skin_d"])
        # The cap, its frill.
        oval(img, 4, -4, 20, 7, c["white"])
        box(img, 3, 5, 20, 7, c["white"])
        put(img, [(x, 7) for x in range(3, 21, 2)] + [(x, 5) for x in range(5, 20, 3)] + [(17, 1), (18, 2), (19, 3), (19, 4)], c["white_d"])
        put(img, [(15, 9), (16, 9), (16, 10), (17, 10), (17, 11), (15, 8), (16, 8), (17, 8), (17, 9)], c["hair"])
        box(img, 2, 12, 4, 13, c["skin"])  # her nose
        img = outlined(img)
        put(img, [(4, 14), (5, 14)], c["skin_d"])
        put(img, [(13, 14), (14, 14), (15, 14), (14, 15)], c["blush"])
        for x in (6, 11):
            if mood == "happy":
                put(img, [(x, 12), (x + 1, 11), (x + 2, 11), (x + 3, 12)], INK)
            elif kind == 1:
                put(img, [(x, 12), (x + 1, 12), (x + 2, 12)], INK)
            else:
                box(img, x, 11, x + 1, 12, INK)
                put(img, [(x + 2, 11)], c["white"])
                put(img, [(x, 11)], (110, 96, 120, 255))
        brows = {"plain": [(6, 9), (7, 9), (8, 9), (11, 9), (12, 9), (13, 9)], "happy": [(6, 9), (7, 8), (8, 8), (11, 8), (12, 8), (13, 9)],
                 "cross": [(6, 9), (7, 9), (8, 10), (11, 10), (12, 9), (13, 9), (5, 8), (14, 8)]}[mood]
        put(img, brows, c["hair_d"])
        if kind == 2:
            box(img, 7, 16, 10, 16, MOUTH)
        elif kind == 3:
            box(img, 7, 16, 10, 18, MOUTH)
            put(img, [(8, 18), (9, 18)], TONGUE)
        else:
            put(img, {"plain": [(7, 16), (8, 16), (9, 16), (10, 16)], "happy": [(6, 15), (7, 16), (8, 16), (9, 16), (10, 16), (11, 15)],
                      "cross": [(7, 17), (8, 16), (9, 16), (10, 16), (11, 17)]}[mood], rgb("8c4a44"))
        return img

    save(sheet([[head(m, k) for k in range(4)] for m in MOODS], HEAD, HEAD), "mrs_tulk_head")


# --- Miss Ottoline -------------------------------------------------------------------

GHOST = {
    "face": rgb("e2f6f4"), "face_d": rgb("a9d6dc"), "hair": rgb("b4d4e4"), "hair_d": rgb("7ba6c4"), "dress": rgb("8cc4d4"),
    "dress_d": rgb("5a92b0"), "dress_l": rgb("bfe6ea"), "line": rgb("3e6488"), "eye": rgb("28406a"), "gold": rgb("f2e6a8"),
}


def ottoline_body(sway=0, mouth=0, hands=0, blink=False):
    c = GHOST
    img = new(26, 46)
    # The skirt trails off to a wisp that sways.
    for y in range(22, 46):
        t = (y - 22) / 23.0
        half = 5.0 + 3.0 * min(t * 2.2, 1.0) - 7.0 * max(t - 0.45, 0.0) / 0.55
        mid = 13 + sway * t * t * 3.0 + (2.0 * t * t)
        for x in range(round(mid - half), round(mid + half) + 1):
            put(img, [(x, y)], c["dress"] if x < mid + half * 0.45 else c["dress_d"])
        if y % 5 < 3:
            put(img, [(round(mid - half * 0.4), y)], c["dress_l"])
    poly(img, [(9, 14), (16, 14), (18, 17), (16, 23), (10, 23), (8, 17)], c["dress"])
    put(img, [(17, 17), (17, 18), (16, 19), (16, 21), (16, 22), (15, 23)], c["dress_d"])
    put(img, [(x, 23) for x in range(9, 17)], c["dress_l"])  # her sash
    box(img, 10, 12, 15, 14, c["dress_l"])  # a high lace collar
    # The head, hair piled up in a bun.
    oval(img, 12, 0, 17, 4, c["hair"])
    oval(img, 9, 2, 18, 8, c["hair"])
    oval(img, 8, 3, 17, 13, c["face"])
    put(img, [(16, 8), (16, 9), (15, 11), (14, 12)], c["face_d"])
    poly(img, [(8, 5), (11, 2), (18, 3), (18, 9), (16, 9), (15, 5), (10, 5)], c["hair"])
    put(img, [(12, 3), (13, 3), (14, 3), (15, 3), (16, 3), (17, 5), (17, 6), (17, 7), (15, 5), (16, 6), (16, 7)], c["hair_d"])
    if hands == 0:  # clasped
        poly(img, [(15, 15), (18, 17), (18, 21), (11, 23), (9, 21), (14, 20)], c["dress"])
        put(img, [(18, 20), (17, 21), (15, 22), (13, 22), (18, 18)], c["dress_d"])
        box(img, 8, 20, 10, 22, c["face"])
    else:  # one raised, conducting
        poly(img, [(14, 15), (18, 17), (15, 21), (7, 17), (7, 14), (13, 17)], c["dress"])
        put(img, [(17, 18), (16, 19), (15, 20), (13, 19), (11, 18)], c["dress_d"])
        box(img, 4, 11 + hands, 6, 13 + hands, c["face"])
    img = outlined(img, c["line"])
    if blink:
        put(img, [(9, 8), (10, 8), (13, 8), (14, 8)], c["line"])
    else:
        put(img, [(10, 7), (10, 8), (13, 7), (13, 8)], c["eye"])
    put(img, [(8, 9), (9, 9), (11, 9), (12, 9), (14, 9), (11, 7), (12, 7)], c["gold"])  # spectacles
    put(img, [(10, 11), (11, 11)] + ([(10, 12)] if mouth == 2 else []), c["eye"] if mouth else c["line"])
    put(img, [(12, 14)], c["gold"])
    # See-through, thinning out toward the bottom.
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = img.getpixel((x, y))
            if a:
                t = max(0.0, (y - 24) / 21.0)
                img.putpixel((x, y), (r, g, b, int(222 * (1.0 - t) ** 0.8)))
    return img


def ottoline():
    sways = [0, 0.5, 1, 1, 0.5, 0, -0.5, -0.5]
    save(sheet([
        [ottoline_body(s, blink=i == 5) for i, s in enumerate(sways)],
        [ottoline_body(0, 1, 1), ottoline_body(0.5, 2, 2), ottoline_body(1, 1, 1), ottoline_body(0.5, 0, 0)],
        [ottoline_body(1.5, 1, 1), ottoline_body(-1, 1, 1), ottoline_body(1, 0, 0), ottoline_body(0)],
    ], 26, 46), "ottoline")

    def head(mood, kind):
        c = GHOST
        img = new(HEAD, HEAD)
        poly(img, [(4, 23), (8, 19), (16, 19), (20, 23)], c["dress"])
        box(img, 9, 17, 15, 21, c["dress_l"])
        put(img, [(x, 19) for x in range(9, 16, 2)] + [(x, 21) for x in range(10, 16, 2)], c["dress_d"])
        oval(img, 6, 2, 20, 12, c["hair"])
        oval(img, 11, 0, 18, 4, c["hair"])
        oval(img, 4, 4, 17, 19, c["face"])
        poly(img, [(4, 8), (7, 4), (14, 3), (20, 6), (19, 13), (17, 14), (16, 8), (10, 6)], c["hair"])
        put(img, [(16, 14), (16, 15), (15, 16), (15, 17), (14, 18), (13, 18)], c["face_d"])
        # Under the bun, and the way it's swept back.
        put(img, [(x, 4) for x in range(11, 18)] + [(8, 5), (9, 5), (13, 6), (14, 6), (15, 6), (16, 7), (17, 8), (17, 9), (18, 10), (18, 11),
                  (17, 6), (18, 7), (19, 8), (13, 2), (14, 1), (15, 1), (18, 13)], c["hair_d"])
        put(img, [(2, 12), (3, 12), (3, 11), (3, 13)], c["face"])
        img = outlined(img, c["line"])
        for x in (5, 11):
            # Round spectacles.
            put(img, [(x, 9), (x + 1, 8), (x + 2, 8), (x + 3, 8), (x + 4, 9), (x + 4, 10), (x + 4, 11), (x + 3, 13), (x + 2, 13), (x + 1, 13),
                      (x, 12), (x, 11), (x, 10), (x + 4, 12)], c["gold"])
            if mood == "happy":
                put(img, [(x + 1, 11), (x + 2, 10), (x + 3, 11)], c["eye"])
            elif kind == 1:
                put(img, [(x + 1, 11), (x + 2, 11), (x + 3, 11)], c["eye"])
            else:
                box(img, x + 1, 10, x + 2, 11, c["eye"])
        put(img, [(10, 10)], c["gold"])
        if mood == "cross":
            put(img, [(5, 6), (6, 7), (7, 7), (11, 7), (12, 7), (13, 6)], c["line"])
        if kind in (2, 3):
            box(img, 7, 16, 9, 16 + (kind - 2), c["eye"])
        else:
            put(img, {"happy": [(6, 15), (7, 16), (8, 16), (9, 16), (10, 15)]}.get(mood, [(7, 16), (8, 16), (9, 16)]), c["line"])
        put(img, [(12, 21)], c["gold"])
        return img

    save(sheet([[head(m, k) for k in range(4)] for m in MOODS], HEAD, HEAD), "ottoline_head")


# --- Marks, the door, icons --------------------------------------------------------------

PAL = {
    "K": INK, "Y": rgb("ffd84a"), "y": rgb("d8942a"), "W": rgb("fffbe6"), "B": rgb("8fd8f0"), "b": rgb("4a90b8"),
    "R": rgb("e8434e"), "r": rgb("a0283c"), "P": rgb("ff9aa0"), "O": rgb("f2a63c"), "o": rgb("c8742c"), "C": rgb("fff6d8"),
    "c": rgb("e0c89c"), "S": rgb("d8d4d0"), "s": rgb("9c98a4"), "N": rgb("6a4630"), "n": rgb("46302a"), "G": rgb("7cd45c"), "g": rgb("3e9440"),
}
MARKS = {
    "offer": [
        ".KKKK.",
        "KYYYYK",
        "KYYYYK",
        "KYYYYK",
        ".KYYK.",
        ".KYYK.",
        ".KyyK.",
        "..KK..",
        ".KYYK.",
        ".KyyK.",
        "..KK..",
    ],
    "ready": [
        "..KKKK..",
        ".KYYYYK.",
        "KYYKKYYK",
        "KYYKKYYK",
        ".KKKYYYK",
        "..KYYYK.",
        "..KYYK..",
        "...KK...",
        "..KYYK..",
        "..KyyK..",
        "...KK...",
    ],
    "part": [
        ".KKKKKKKKK.",
        "KBBBBBBBBBK",
        "KBBBBBBBBBK",
        "KBKKBKKBKKK",
        "KBKKBKKBKKK",
        "KBBBBBBBBBK",
        "KbbbbbbbbbK",
        ".KKKbKKKKK.",
        "...KbK.....",
        "...KK......",
    ],
}
ICONS = {
    "cheese": [
        "................", "................", "..........KKK...", ".......KKKOOOK..", "....KKKYYYOOOK..", ".KKKYYYYYYYYOOK.",
        "KYYYYYYYYYYYYYK.", "KyyyyyyyyyyyyyK.", "KOOOyyOOOOOOOOK.", "KOOyKKyOOOyyOOK.", "KOOyKKyOOyKKyOK.", "KOOOyyOOOOyyOOK.",
        "KooooooooooooK..", ".KKKKKKKKKKKK...", "................", "................",
    ],
    "song_top": [
        "................", "..KKKKKKKKKK....", ".KCCCCCCCCCCK...", ".KCnnnnnnnnCK...", ".KCCCCCCnCCCK...", ".KCnnnnnnnnCK...",
        ".KCCCCnCnCCCK...", ".KCnnnKKnnnCK...", ".KCCCKKCCCCCK...", ".KCcCCcCCcCCK...", ".KKCKCKCCKCKK...", "..K.K.KCK.K.....",
        ".......K........", "................", "................", "................",
    ],
    "song_bottom": [
        "................", "................", "................", "....K..K..K.....", "..KKCKKCKKCKK...", ".KCCCCCCCCCCK...",
        ".KCnnnnnnnnCK...", ".KCCnCCCCnCCK...", ".KCnnnnnnnnCK...", ".KCKKCCCKKCCK...", ".KCnnnnnnnnCK...", ".KCCCCCCrrrCK...",
        ".KccccccccccK...", "..KKKKKKKKKK....", "................", "................",
    ],
    "toy_mouse": [
        "................", "................", "................", "................", ".....KK....KK...", "....KSSKKKKPPK..",
        "...KSSSSSSSPPK..", "K.KSSSSSSSSSKK..", "K.KSSSSSSSSKSSK.", "KKSSSSSSSSSSSSPK", ".KSSSSSSSSSSSSK.", "..KssssssssssK..",
        "...KKKKKKKKKK...", "................", "................", "................",
    ],
    "toy_ball": [
        "................", "................", ".....KKKKKK.....", "...KKYYYYYYKK...", "..KYWWYYYYYYyK..", "..KYWYYYYYYYyK..",
        ".KRRRRRRRRRRRRK.", ".KYYYYYYYYYYYyK.", ".KYYKKYYYYKKYyK.", ".KRRRRRRRRRRRRK.", "..KYYYYKKYYYyK..", "..KyYYYKKYYyyK..",
        "...KKyyKKyyKK...", ".....KKKKKK.....", "................", "................",
    ],
    "toy_feather": [
        "................", "..........KKKK..", "........KKBBBK..", ".......KBBWBBK..", "......KBBWBBK...", ".....KPPWBBK....",
        ".....KPWPPK.....", ".....KWPPK......", "....KnKKK.......", "....KnK.........", "...KNK..........", "...KNK..........",
        "..KNK...........", ".KNK............", ".KK.............", "................",
    ],
    "toy_yarn": [
        "................", "................", "....KKKKKKK.....", "...KRPRRRPRK....", "..KRRPRRPRRRK...", ".KRPRRPPRRPRRK..",
        ".KRRPRRRRPRRrK..", ".KPRRPRRPRRRrK..", ".KRPRRPPRRRPrK..", ".KRRPRRRRRPrrK..", "..KRRPRRRPrrK...", "...KrrPPrrrKKK..",
        "....KKKKKKK..RK.", "..........KRRK..", "...........KK...", "................",
    ],
    "toy_fish": [
        "................", "................", "................", "......KKKKK.....", "KK..KKGGGGGKK...", "KGKKGGGGgGGGGK..",
        "KGGGGgGGGGGKWGK.", ".KGGGGgGGGGKKGK.", ".KGGGGgGGGGGGGGK", "KGGGGgGGGGGKKKK.", "KGKKGGGGgGGGGK..", "KK..KKgggggKK...",
        "......KKKKK.....", "................", "................", "................",
    ],
    "cream": [
        "................", "................", "................", "................", "................", "................",
        "...KKKKKKKKK....", "..KWWWWWWWWWK...", ".KWCCCCCCCCWWK..", "KBKWWWWWWWWWKBK.", "KBBKKKKKKKKKBBK.", ".KBBBBBBBBBBBK..",
        "..KbbbbbbbbbK...", "...KKKKKKKKK....", "................", "................",
    ],
    "bell_collar": [
        "................", "................", "....KKKKKKK.....", "..KKRRRRRRRKK...", ".KRRKKKKKKKRRK..", "KRRK.......KRRK.",
        "KRK.........KRK.", "KRRK.......KRRK.", ".KrRKKKKKKKRrK..", "..KKrrRRRrrKK...", "....KKKYKKK.....", ".....KYYYK......",
        "....KYWYYyK.....", "....KYYYYyK.....", "....KKKKKKK.....", "......KyK.......",
    ],
    "max_heart": [
        "................", "................", "..KKK...KKK.....", ".KRRRK.KRRRK....", "KRPPRRKRRRRRK...", "KRPRRRRRRRRRK...",
        "KRRRRRRRRRRRK...", "KRRRRRRRRRRrK...", ".KRRRRRRRRrK....", "..KRRRRRRrK.....", "...KRRRRrK......", "....KRRrK.......",
        ".....KrK........", "......K.........", "................", "................",
    ],
    "max_energy": [
        "................", "......KKKK......", ".....KBBBK......", "....KBWBK.......", "....KBBK........", "...KBWBK........",
        "...KBBBKKKK.....", "..KBWBBBBBK.....", "..KKKKBBBK......", ".....KBBK.......", "....KBBK........", "....KBK.........",
        "...KbK..........", "...KK...........", "................", "................",
    ],
    "max_stamina": [
        "................", "......KKK.......", "..KKKKYYYK......", ".KYYYKYYYKKK....", ".KYYYKYYYKYYK...", ".KYYYKKKKYYYK...",
        "..KKKYYYYKYYK...", "...KYYYYYYKK....", "..KYYYYYYYYK....", "..KYYYYYYYYK....", "..KyYYYYYYyK....", "...KyyKKyyK.....",
        "....KK..KK......", "................", "................", "................",
    ],
    "open": [
        "................", "................", "...KKKK.........", "..KYYYYK........", ".KYYKKYYK.......", ".KYK..KYKKKKKKK.",
        ".KYK..KYYYYYYYYK", ".KyyKKyyyyyyyyyK", "..KyyyyKKKyKKyK.", "...KKKK..KyKKyK.", "..........K..K..", "................",
        "................", "................", "................", "................",
    ],
    "milestone": [
        "................", "......KK........", ".....KYYK.......", ".....KYYK.......", "..KKKKYYKKKK....", ".KYYYYYYYYYYK...",
        "..KYYYWWYYYK....", "...KYYYYYYK.....", "...KYYYYYYK.....", "..KYYYYYYYYK....", "..KYYyKKyYYK....", ".KyyKK..KKyyK...",
        ".KKK......KKK...", "................", "................", "................",
    ],
    "stamina_regen": [
        "................", "......KKK.......", "..KKKKYYYK......", ".KYYYKYYYKKK....", ".KYYYKYYYKYYK...", ".KYYYKKKKYYYK...",
        "..KKKYYYYKYYK...", "...KYYYYYYKK....", "..KYYYYYYKKK....", "..KYYYYYKGGGK...", "..KyYYYKKGGGKK..", "...KyyKGGGGGGGK.",
        "....KK.KKGGGKK..", "........KGGGK...", "........KKKKK...", "................",
    ],
    "stamina_cost": [
        "................", "......KKK.......", "..KKKKYYYK......", ".KYYYKYYYKKK....", ".KYYYKYYYKYYK...", ".KYYYKKKKYYYK...",
        "..KKKYYYYKYYK...", "...KYYYYYYKK....", "..KYYYYYYYYK....", "..KYYYYYKKKKKK..", "..KyYYYKBBBBBBK.", "...KyyKKBBBBBBK.",
        "....KK..KKKKKK..", "................", "................", "................",
    ],
    "reveal": [
        "................", "................", "..KKKKKKKKKKKK..", ".KCCCCKcCCCKcCK.", ".KCCCCKcCCCKcCK.", ".KCRCCKcCCCKcCK.",
        ".KCCrCKrCCCKcCK.", ".KCCCrKcrCCKRRK.", ".KCCCCKcCrrrRRK.", ".KCGGCKcCCCKcCK.", ".KCGGCKcCBBKcCK.", ".KccccKcccBKccK.",
        "..KKKKKKKKKKKK..", "................", "................", "................",
    ],
    "world": [
        "................", "......KKK.......", "..KK.KSSSK.KK...", ".KSSKKSSSKKSSK..", ".KSSSSSSSSSSSK..", "..KSSSssssSSK...",
        "..KKSsKKKsSKK...", ".KSSSsK.KsSSSK..", ".KSSSsK.KsSSSK..", ".KSSSsKKKsSSSK..", "..KKSSsssSSKK...", "..KSSSSSSSSSK...",
        ".KSSKKSSSKKSSK..", "..KK.KSSSK.KK...", "......KKK.......", "................",
    ],
    "bed": [
        "................", "................", "................", "................", ".KK.........KK..", "KNNK.......KNNK.",
        "KNNNKKKKKKKNNNK.", "KNNKRRRRRRRKNNK.", "KNKPRRRRRRRRKNK.", "KNKRRRRRRRRRKNK.", "KNNKrrrrrrrKNNK.", "KNNNKKKKKKKNNNK.",
        ".KnnnnnnnnnnnK..", "..KKKKKKKKKKK...", "................", "................",
    ],
}
ICONS["ability"] = ICONS["milestone"]


def door():
    """A panelled door seen edge-on in its frame: 8x32, shown at 2x."""
    img = new(8, 32)
    box(img, 0, 0, 7, 31, INK)
    box(img, 1, 0, 6, 31, rgb("7a4a30"))
    box(img, 1, 0, 1, 31, rgb("a06a42"))
    box(img, 6, 0, 6, 31, rgb("54322a"))
    for y0, y1 in ((3, 12), (19, 28)):
        box(img, 3, y0, 5, y1, rgb("5e3828"))
        box(img, 3, y0, 3, y1, rgb("46302a"))
        put(img, [(4, y1), (5, y1)], rgb("a06a42"))
    box(img, 2, 14, 5, 17, INK)
    box(img, 3, 14, 4, 16, rgb("dcae4a"))
    put(img, [(3, 16), (4, 16)], INK)
    return img


# --- Izzy --------------------------------------------------------------------------

DOG = {
    "gold": rgb("dfae6c"), "gold_l": rgb("efcb90"), "cream": rgb("f8e6c4"), "gold_d": rgb("bd8848"), "deep": rgb("966436"),
    "ear": rgb("cf9854"), "ear_d": rgb("ab7639"), "ear_l": rgb("e4b677"), "far": rgb("d6b07c"), "far_d": rgb("b98f5c"),
    "nose": rgb("9c5c50"), "nose_l": rgb("c98a7a"), "eye": rgb("33201c"), "white": rgb("ffffff"),
    "band": rgb("a8325c"), "band_l": rgb("cf5a80"), "band_d": rgb("74203f"), "patch": rgb("2b2433"), "ring": rgb("d8dce4"),
    "quilt": rgb("54709c"), "quilt_l": rgb("7c9ac4"), "quilt_d": rgb("3c5078"),
}
DOG_W, DOG_H = 84, 58


def despiked(img):
    """The same without the odd pixel a polygon's corner leaves sticking out."""
    out = img.copy()
    for y in range(img.height):
        for x in range(img.width):
            if img.getpixel((x, y))[3] and sum(1 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)) if 0 <= x + dx < img.width and 0 <= y + dy < img.height and img.getpixel((x + dx, y + dy))[3]) < 2:
                out.putpixel((x, y), CLEAR)
    return out


def izzy_body(breath=0, tail=0, mouth=0, blink=False, nod=0, ear=0):
    """A yellow Labrador on her feet, her head held low, on an old blue blanket.
    The shapes are in hundredths of her height, more or less, off the life.
    `nod`: her head this many pixels lower (higher, less than none); `tail`:
    0 down, 1 out, 2 up; `ear`: swung this many pixels."""
    c = DOG
    k = 0.0388

    def at(pts, dx=0, dy=0):
        return [(round(4 + (x - 50) * k) + dx, round(2 + (y - 195) * k) + dy) for x, y in pts]

    img = new(DOG_W, DOG_H)
    # The blanket, rumpled: folds along the top, a check, corners lying flat.
    fold = [56, 55, 55, 54, 54, 54, 55, 55, 54, 53, 53, 53, 54, 54, 55, 55, 55, 54, 54, 54, 54, 55, 55, 54, 53, 53, 54, 54]
    for x in range(3, 82):
        edge = min(x - 3, 81 - x)
        top = max(fold[(x // 2) % len(fold)], 56 - edge // 2)
        for y in range(top, 57):
            img.putpixel((x, y), c["quilt_l"] if (x + y) % 9 < 2 and y > top or y == top and x % 11 < 4 else c["quilt_d"] if y == 56 and x % 4 == 0 else c["quilt"])
    img = outlined(img, c["quilt_d"])
    # Her tail, from the end of her back.
    t = new(DOG_W, DOG_H)
    root = (75, 14 - breath)
    bend, tip = [((78, 20), (78, 28)), ((79, 15), (82, 20)), ((79, 9), (81, 4))][tail]
    d = ImageDraw.Draw(t)
    d.line([root, bend], fill=c["gold"], width=4)
    d.line([bend, tip], fill=c["gold"], width=3)
    put(t, [tip, (tip[0] - 1, tip[1])], c["cream"])
    img.alpha_composite(outlined(t))
    # The far legs, in shade.
    f = new(DOG_W, DOG_H)
    poly(f, at([(800, 900), (835, 1150), (840, 1330), (820, 1430), (725, 1475), (715, 1520), (900, 1520), (930, 1350), (960, 950)]), c["far"])
    poly(f, at([(1470, 690), (1540, 920), (1610, 1090), (1615, 1330), (1555, 1430), (1545, 1510), (1680, 1510), (1700, 1330), (1690, 1090), (1720, 760)]), c["far"])
    f = despiked(f)
    for y in range(DOG_H):  # shaded down the back of each
        row = [x for x in range(DOG_W) if f.getpixel((x, y))[3]]
        put(f, [(x, y) for x in row if x + 1 not in row], c["far_d"])
    f = outlined(f)
    img.alpha_composite(f)
    # Neck, chest, back, haunch and the near legs, all in one.
    up = -breath
    b = new(DOG_W, DOG_H)
    back = at([(560, 250), (740, 265), (900, 288), (1150, 290), (1300, 240), (1450, 208), (1600, 197), (1720, 217), (1800, 282), (1850, 380)], 0, up)
    poly(b, back + at([(1885, 500), (1890, 680), (1880, 850), (1868, 1010), (1888, 1110), (1888, 1400), (1908, 1470), (1908, 1540), (1770, 1540), (1770, 1490), (1812, 1410), (1808, 1180),
                       (1780, 1040), (1735, 900), (1690, 760), (1590, 610), (1500, 690), (1400, 750), (1250, 865), (1085, 945), (1060, 1080), (1040, 1250), (1035, 1420), (1010, 1540),
                       (860, 1540), (870, 1500), (925, 1430), (930, 1200), (920, 1000), (830, 905), (740, 800), (690, 690), (560, 640)]), c["gold_l"])
    # Gold along her back, cream underneath and down her legs; the edges broken up.
    for x in range(DOG_W):
        column = [y for y in range(DOG_H) if b.getpixel((x, y))[3]]
        if not column:
            continue
        top, belly = column[0], next((y for y in column if y + 1 not in column), column[-1])
        for y in column:
            rag = (x * 5 + y * 3) % 4 - 1
            if y < top + 8 + rag // 2 + (3 if x > 58 else 0):
                b.putpixel((x, y), c["gold"])
            elif y > min(30, belly - 3) + rag or (y > 25 + rag and x < 40):
                b.putpixel((x, y), c["cream"])
    b = outlined(despiked(b))
    # Her shoulder, ribs and thigh, and the toes.
    d = ImageDraw.Draw(b)
    d.line(at([(1075, 480), (1105, 560), (1095, 660), (1060, 760)]), fill=c["gold"])
    d.line(at([(1590, 470), (1545, 530), (1545, 590), (1590, 650)]), fill=c["gold"])
    put(b, at([(1400, 330), (1450, 340), (1200, 400), (1250, 410), (1660, 330), (1700, 345), (1300, 480), (1350, 490)]), c["gold_l"])
    put(b, at([(1300, 780), (1250, 800), (1400, 700), (1170, 850)]), c["gold_l"])
    put(b, [(x, y) for x, y in at([(925, 1520), (975, 1520), (1820, 1520), (1865, 1520)])], c["gold_d"])
    img.alpha_composite(b)
    # Her head: a broad skull, a long soft muzzle.
    h = new(DOG_W, DOG_H)
    if mouth:
        poly(h, at([(130, 560), (400, 560), (380, 640), (180, 640)], 0, nod + mouth - 1), c["cream"])
        poly(h, at([(140, 560), (380, 560), (360, 610), (170, 610)], 0, nod + mouth - 1), MOUTH)
        if mouth > 1:
            box(h, *at([(170, 610)], 0, nod + 1)[0], *at([(300, 625)], 0, nod + 1)[0], TONGUE)
    poly(h, at([(235, 290), (330, 235), (470, 206), (600, 232), (740, 280), (765, 420), (700, 600), (590, 660), (480, 600), (380, 575), (270, 595), (160, 590), (95, 555), (70, 510), (60, 455), (130, 415), (225, 372)], 0, nod), c["gold_l"])
    poly(h, at([(260, 290), (330, 240), (470, 210), (600, 236), (735, 285), (735, 360), (440, 340), (300, 320)], 0, nod), c["gold"])
    poly(h, at([(100, 520), (200, 470), (330, 470), (430, 520), (480, 590), (380, 570), (270, 590), (160, 585), (105, 550)], 0, nod), c["cream"])
    h = outlined(despiked(h))
    put(h, at([(130, 440), (165, 425), (200, 410)], 0, nod), c["gold"])
    nose = at([(65, 480)], 0, nod)[0]
    box(h, nose[0] - 1, nose[1] - 1, nose[0] + 1, nose[1] + 1, c["nose"])
    put(h, [(nose[0], nose[1] - 1)], c["nose_l"])
    if not mouth:
        put(h, at([(110, 555), (150, 562), (190, 562), (230, 556), (270, 545), (310, 535)], 0, nod), c["gold_d"])
    # A dark, soft, hopeful eye.
    ex, ey = at([(275, 372)], 0, nod)[0]
    if blink:
        put(h, [(ex - 1, ey + 1), (ex, ey + 1), (ex + 1, ey + 1)], c["deep"])
    else:
        box(h, ex, ey, ex + 1, ey + 1, c["eye"])
        put(h, [(ex, ey)], c["white"])
        put(h, [(ex - 1, ey), (ex + 2, ey), (ex + 2, ey + 1)], c["gold_d"])
    put(h, [(ex, ey - 2), (ex + 1, ey - 2)], c["gold_l"])
    # The collar, with its patch and its ring.
    a = new(DOG_W, DOG_H)
    poly(a, at([(735, 290), (790, 320), (790, 440), (715, 690), (630, 690), (700, 540), (740, 440)], 0, nod // 2), c["band"])
    a = outlined(despiked(a), c["band_d"])
    put(a, at([(765, 330), (765, 370), (765, 410), (680, 640)], 0, nod // 2), c["band_l"])
    put(a, at([(730, 500), (720, 540), (705, 575)], 0, nod // 2), c["patch"])
    rx, ry = at([(650, 700)], 0, nod // 2)[0]
    put(a, [(rx, ry), (rx + 1, ry), (rx - 1, ry + 1), (rx + 2, ry + 1), (rx, ry + 2), (rx + 1, ry + 2)], c["ring"])
    img.alpha_composite(a)
    img.alpha_composite(h)
    # An ear like a folded glove.
    e = new(DOG_W, DOG_H)
    s = ear
    poly(e, at([(450, 340), (560, 350)], 0, nod) + at([(600, 400)], 0, nod) + at([(640, 495), (610, 570), (490, 630), (445, 590), (440, 490)], s, nod), c["ear"])
    poly(e, at([(590, 400), (640, 495), (610, 570), (490, 630), (560, 540)], s, nod), c["ear_d"])
    e = outlined(despiked(e))
    put(e, at([(480, 380), (520, 380), (480, 430), (480, 480)], 0, nod), c["ear_l"])
    img.alpha_composite(e)
    return img


def izzy():
    idle = [izzy_body(), izzy_body(tail=1), izzy_body(1), izzy_body(1, tail=1), izzy_body(), izzy_body(nod=1), izzy_body(1, nod=1, blink=True), izzy_body(1)]
    talk = [izzy_body(), izzy_body(mouth=1, nod=-1), izzy_body(mouth=2, nod=-2, tail=1, ear=1), izzy_body(mouth=1, nod=-1, tail=2)]
    react = [izzy_body(nod=-2, tail=1, ear=1), izzy_body(nod=-3, mouth=2, tail=2, ear=1), izzy_body(nod=-2, mouth=1, tail=1, blink=True), izzy_body(nod=-1, tail=2)]
    save(sheet([idle, talk, react], DOG_W, DOG_H), "izzy")

    def head(mood, kind):
        c = DOG
        img = new(HEAD, HEAD)
        # Her neck and collar, a broad skull, a long cream muzzle.
        poly(img, [(9, 17), (21, 11), (23, 23), (10, 23)], c["gold_l"])
        poly(img, [(9, 20), (22, 18), (23, 21), (10, 23)], c["band"])
        oval(img, 6, 1, 20, 15, c["gold"])
        oval(img, 5, 5, 17, 17, c["gold_l"])
        if kind >= 2:  # her jaw, dropped
            oval(img, 4, 14, 14, 18 + kind, c["cream"])
        oval(img, 1, 9, 15, 18, c["gold_l"])
        oval(img, 2, 12, 15, 18, c["cream"])
        img = outlined(img)
        if kind >= 2:
            box(img, 5, 17, 12, 15 + kind, MOUTH)
            put(img, [(13, 16)], MOUTH)
        if kind == 3:
            box(img, 6, 18, 10, 18, TONGUE)
        put(img, [(11, 21), (14, 21), (18, 20), (21, 19)], c["band_l"])
        put(img, [(15, 21), (16, 21), (15, 20), (16, 20)], c["patch"])
        put(img, [(10, 22), (11, 23), (12, 23)], c["ring"])
        put(img, [(5, 14), (7, 15), (8, 13)], c["gold"])
        oval(img, 1, 9, 5, 13, c["nose"])
        put(img, [(2, 9), (3, 10)], c["nose_l"])
        put(img, [(1, 12), (4, 12)], c["eye"])
        if kind < 2:
            put(img, [(4, 15), (5, 16), (6, 17), (7, 17), (8, 17), (9, 17), (10, 16)] + ([(11, 15), (12, 14)] if mood == "happy" else [(11, 17)] if mood == "cross" else [(11, 16)]), c["gold_d"])
        # The near ear.
        e = new(HEAD, HEAD)
        poly(e, [(15, 4), (20, 4), (22, 8), (22, 15), (19, 18), (16, 16), (15, 10)], c["ear"])
        poly(e, [(20, 5), (22, 8), (22, 15), (19, 18), (19, 11)], c["ear_d"])
        put(e, [(16, 5), (17, 5), (16, 7), (16, 9)], c["ear_l"])
        img.alpha_composite(outlined(e))
        if mood == "happy":
            put(img, [(8, 8), (9, 7), (10, 7), (11, 8)], c["eye"])
        elif kind == 1:
            put(img, [(8, 7), (9, 8), (10, 8), (11, 7)], c["eye"])
        else:
            box(img, 8, 6, 10, 8, c["eye"])
            put(img, [(8, 6)], c["white"])
            put(img, [(7, 7), (11, 7), (8, 9), (9, 9), (10, 9)], c["gold_d"])
        if mood == "cross":  # as near as she gets: grave
            put(img, [(7, 5), (8, 5), (9, 4), (10, 4), (11, 4)], c["deep"])
        else:
            put(img, [(8, 4), (9, 3), (10, 3), (11, 4)], c["gold_d"])
        return img

    save(sheet([[head(m, k) for k in range(4)] for m in MOODS], HEAD, HEAD), "izzy_head")


# --- Maggie -----------------------------------------------------------------

KID = {
    "hair": rgb("7a563e"), "hair_d": rgb("553a2c"), "hair_l": rgb("a47c5a"), "skin": rgb("f8d2b8"), "skin_d": rgb("e0a68c"),
    "blush": rgb("f2a08e"), "red": rgb("d92c30"), "red_d": rgb("a61e2c"), "red_l": rgb("f0544c"), "dot": rgb("fff4ec"),
    "white": rgb("fbf7f0"), "white_d": rgb("cdc4c0"), "legs": rgb("2e2836"), "legs_l": rgb("464052"), "gold": rgb("e8c068"),
    "eye": rgb("33222a"), "duck": rgb("fbdc3a"), "duck_d": rgb("d8a020"), "beak": rgb("f08a34"), "bear": rgb("f6ecd0"), "bear_d": rgb("d2bf98"),
    "pen": rgb("8fa4d8"), "pen_d": rgb("5e70b0"), "pen_k": rgb("33365e"),
}
KID_W, KID_H = 40, 60


def small_toy(img, which, x, y):
    """One of her squashy toys, 8 or so pixels across, its middle at (x, y)."""
    c, t = KID, new(img.width, img.height)
    if which == "bear":
        put(t, [(x - 3, y - 4), (x - 2, y - 4), (x + 2, y - 4), (x + 3, y - 4), (x - 3, y - 3), (x + 3, y - 3)], c["bear"])
        oval(t, x - 4, y - 3, x + 4, y + 4, c["bear"])
        put(t, [(x + 3, y + 2), (x + 2, y + 3), (x + 1, y + 4), (x, y + 4), (x + 4, y + 1)], c["bear_d"])
        t = outlined(t)
        put(t, [(x - 2, y), (x + 1, y)], c["eye"])
        put(t, [(x - 1, y + 1), (x, y + 1)], c["bear_d"])
    elif which == "duck":
        oval(t, x - 3, y - 4, x + 3, y + 1, c["duck"])
        oval(t, x - 2, y, x + 4, y + 4, c["duck"])
        put(t, [(x + 3, y + 3), (x + 2, y + 4), (x + 1, y + 4), (x + 3, y - 1)], c["duck_d"])
        t = outlined(t)
        put(t, [(x - 4, y - 1), (x - 5, y - 1), (x - 4, y)], c["beak"])
        put(t, [(x - 1, y - 2)], c["eye"])
    else:
        oval(t, x - 3, y - 4, x + 3, y + 4, c["pen"])
        put(t, [(x - 1, y - 4), (x, y - 4), (x + 1, y - 4), (x - 2, y - 3), (x, y - 3), (x + 2, y - 3), (x + 3, y - 1), (x + 3, y), (x + 3, y + 1), (x + 2, y + 3)], c["pen_d"])
        oval(t, x - 3, y - 1, x + 1, y + 3, c["white"])
        t = outlined(t, c["pen_k"])
        put(t, [(x - 2, y - 2), (x + 1, y - 2)], c["eye"])
        put(t, [(x - 1, y - 1)], c["beak"])
    img.alpha_composite(t)


def maggie_body(arms="tum", mouth=0, eyes="open", bob=0, lean=0, hop=0, toys=False, kick=0):
    """A toddler in her best red dress: spots, and a Santa on each pocket.
    `arms`: tum (hands together), out (reaching for the cat), up (both, thrown
    in the air), clap; with her `toys`, one's held up and two hugged. `bob`
    settles all but her feet, `lean` tips her head."""
    c = KID
    img = new(KID_W, KID_H)
    # Leggings and shoes, turned out a little.
    for x, k in ((13, kick), (22, 0)):
        box(img, x, 45, x + 5, 54 - k, c["legs"])
        put(img, [(x + 1, y) for y in range(47, 54 - k)], c["legs_l"])
        oval(img, x - 2, 53 - k, x + 6, 59 - k, c["white"])
        box(img, x - 1, 57 - k, x + 5, 58 - k, c["white"])
        put(img, [(i, 58 - k) for i in range(x - 1, x + 6)], c["white_d"])
        put(img, [(x, 55 - k), (x + 2, 55 - k), (x + 1, 56 - k), (x + 3, 56 - k)], c["gold"])
    legs = outlined(img)
    # The dress: a yoke, gathered at the waist, and a skirt with a wavy hem.
    top = new(KID_W, KID_H)
    b = bob
    poly(top, [(12, 38 + b), (27, 38 + b), (33, 47 + b), (6, 47 + b)], c["red"])
    poly(top, [(24, 38 + b), (27, 38 + b), (33, 47 + b), (28, 47 + b)], c["red_d"])
    put(top, [(x, 48 + b) for x in range(7, 33) if x % 7 in (1, 2, 3, 4)], c["red"])
    put(top, [(x, 47 + b) for x in range(7, 33) if x % 7 in (5, 6)], c["red_d"])
    poly(top, [(13, 25 + b), (26, 25 + b), (27, 38 + b), (12, 38 + b)], c["red"])
    put(top, [(26, y + b) for y in range(28, 40)] + [(25, y + b) for y in range(34, 40)], c["red_d"])
    put(top, [(x, 38 + b) for x in range(12, 28, 2)] + [(18, 41 + b), (19, 42 + b), (19, 43 + b), (19, 44 + b), (20, 45 + b)], c["red_d"])
    for i, y in enumerate(range(28, 48, 3)):
        for x in range(9 + 2 * (i % 2), 32, 4):
            if 0 <= x < KID_W and top.getpixel((x, y + b))[3]:
                put(top, [(x, y + b)], c["dot"])
    # The pockets: a beard, a nose, a bobble on the hat.
    for x in (9, 23):
        y = 42 + b
        put(top, [(x + 3, y - 2), (x + 2, y - 1), (x + 3, y - 1), (x + 4, y - 1)] + [(x + i, y) for i in range(1, 6)], c["red_d"])
        put(top, [(x + 5, y - 2), (x + 4, y - 2)], c["white"])
        box(top, x, y + 1, x + 6, y + 3, c["white"])
        box(top, x + 1, y + 4, x + 5, y + 4, c["white"])
        put(top, [(x + 2, y + 5), (x + 3, y + 5), (x + 4, y + 5), (x + 6, y + 3), (x + 5, y + 4)], c["white_d"])
        put(top, [(x + 1, y + 2), (x + 5, y + 2)], c["gold"])
        put(top, [(x + 3, y + 2)], c["red_l"])
        put(top, [(x + 3, y + 4)], c["skin_d"])
    body = outlined(top)

    def arm(shoulder, hand, near):
        """A short sleeve, a round arm, and a small fist."""
        a = new(KID_W, KID_H)
        d = ImageDraw.Draw(a)
        (sx, sy), (hx, hy) = (shoulder[0], shoulder[1] + b), (hand[0], hand[1] + b)
        d.line([(sx, sy), (hx, hy)], fill=c["skin"], width=4)
        oval(a, hx - 2, hy - 2, hx + 2, hy + 2, c["skin"])
        mx, my = sx + (hx - sx) * 0.35, sy + (hy - sy) * 0.35
        d.line([(sx, sy), (mx, my)], fill=c["red"] if near else c["red_d"], width=6)
        oval(a, sx - 3, sy - 3, sx + 3, sy + 3, c["red"] if near else c["red_d"])
        put(a, [(sx, sy - 1), (sx - 2, sy + 1)], c["dot"])
        put(a, [(hx + 1, hy + 2), (hx + 2, hy + 1)], c["skin_d"])
        return outlined(a)

    left, right = {"tum": ((15, 37), (22, 37)), "out": ((3, 30), (23, 36)), "wide": ((4, 33), (35, 33)), "up": ((3, 17), (36, 17)),
                   "clap": ((15, 31), (20, 31)), "hug": ((7, 35), (23, 34))}[arms]
    # The neck, then her head: fine brown hair, a fringe, round cheeks.
    f = new(KID_W, KID_H)
    lx, y0 = lean, bob
    poly(f, [(9 + lx, 9 + y0), (31 + lx, 9 + y0), (31 + lx, 24 + y0), (28 + lx, 26 + y0), (11 + lx, 26 + y0), (8 + lx, 23 + y0)], c["hair_d"])
    oval(f, 8 + lx, 1 + y0, 31 + lx, 20 + y0, c["hair"])
    box(f, 8 + lx, 11 + y0, 10 + lx, 23 + y0, c["hair"])
    box(f, 28 + lx, 11 + y0, 31 + lx, 23 + y0, c["hair"])
    put(f, [(9 + lx, 24 + y0), (29 + lx, 24 + y0), (30 + lx, 24 + y0), (31 + lx, 25 + y0), (7 + lx, 24 + y0), (32 + lx, 26 + y0), (28 + lx, 25 + y0), (10 + lx, 25 + y0), (6 + lx, 25 + y0)], c["hair"])
    oval(f, 9 + lx, 7 + y0, 28 + lx, 25 + y0, c["skin"])
    put(f, [(x + lx, 25 + y0) for x in range(15, 23)] + [(23 + lx, 24 + y0), (24 + lx, 24 + y0), (25 + lx, 23 + y0), (26 + lx, 22 + y0), (27 + lx, 21 + y0), (28 + lx, 19 + y0)], c["skin_d"])
    # The fringe, in wisps.
    poly(f, [(9 + lx, 7 + y0), (14 + lx, 3 + y0), (25 + lx, 3 + y0), (29 + lx, 8 + y0), (29 + lx, 13 + y0), (27 + lx, 11 + y0), (10 + lx, 11 + y0), (8 + lx, 13 + y0)], c["hair"])
    put(f, [(x + lx, 12 + y0) for x in (10, 11, 13, 14, 17, 18, 20, 21, 24, 25, 27, 28)] + [(x + lx, 13 + y0) for x in (10, 14, 18, 24, 28)] + [(28 + lx, 14 + y0), (28 + lx, 15 + y0), (9 + lx, 14 + y0), (9 + lx, 15 + y0)], c["hair"])
    put(f, [(12 + lx, 9 + y0), (12 + lx, 10 + y0), (16 + lx, 8 + y0), (16 + lx, 9 + y0), (16 + lx, 10 + y0), (19 + lx, 10 + y0), (19 + lx, 9 + y0), (23 + lx, 8 + y0), (23 + lx, 9 + y0), (23 + lx, 10 + y0), (26 + lx, 9 + y0),
            (30 + lx, 14 + y0), (30 + lx, 17 + y0), (30 + lx, 18 + y0), (29 + lx, 20 + y0)], c["hair_d"])
    put(f, [(x + lx, 4 + y0) for x in range(14, 21)] + [(12 + lx, 5 + y0), (13 + lx, 5 + y0), (14 + lx, 5 + y0), (11 + lx, 6 + y0), (12 + lx, 6 + y0), (21 + lx, 5 + y0), (22 + lx, 5 + y0)], c["hair_l"])
    f = outlined(f)
    # Eyes wide apart and low down, a button nose, pink cheeks.
    for x in (13 + lx, 21 + lx):
        if eyes == "open":
            box(f, x, 15 + y0, x + 1, 17 + y0, c["eye"])
            put(f, [(x, 15 + y0)], c["white"])
        elif eyes == "shut":
            put(f, [(x - 1, 17 + y0), (x, 17 + y0), (x + 1, 17 + y0), (x + 2, 17 + y0)], c["hair_d"])
        else:  # pleased
            put(f, [(x - 1, 17 + y0), (x, 16 + y0), (x + 1, 16 + y0), (x + 2, 17 + y0)], c["eye"])
    put(f, [(17 + lx, 18 + y0), (18 + lx, 18 + y0)], c["skin_d"])
    put(f, [(11 + lx, 19 + y0), (12 + lx, 19 + y0), (11 + lx, 20 + y0), (12 + lx, 20 + y0), (24 + lx, 19 + y0), (25 + lx, 19 + y0), (24 + lx, 20 + y0), (25 + lx, 20 + y0)], c["blush"])
    if mouth == 0:
        put(f, [(16 + lx, 21 + y0), (17 + lx, 22 + y0), (18 + lx, 22 + y0), (19 + lx, 21 + y0)], rgb("a8524c"))
    else:
        box(f, 16 + lx, 21 + y0, 19 + lx, 21 + mouth + y0, MOUTH)
        put(f, [(17 + lx, 21 + y0), (18 + lx, 21 + y0)], c["white"])
        if mouth > 1:
            put(f, [(17 + lx, 21 + mouth + y0), (18 + lx, 21 + mouth + y0)], TONGUE)
    out = legs
    # Arms thrown up go behind her head, the others in front of her dress.
    far, near = arm((26, 29), right, False), arm((13, 29), left, True)
    for part in ([far, near, body, f] if arms == "up" else [body, f, far, near]):
        out.alpha_composite(part)
    if toys:
        small_toy(out, "bear", left[0] - 1, left[1] - 3 + b)
        small_toy(out, "duck", right[0] + 1, right[1] - 5 + b)
        small_toy(out, "penguin", right[0] + 2, right[1] + 5 + b)
        # Her fingers, round them.
        put(out, [(left[0] - 1, left[1] + b), (left[0], left[1] + b), (left[0] + 1, left[1] + b), (left[0] + 1, left[1] + 1 + b), (left[0], left[1] + 1 + b)], c["skin"])
        box(out, right[0], right[1] - 1 + b, right[0] + 3, right[1] + 1 + b, c["skin"])
        put(out, [(right[0] + 1, right[1] + 1 + b), (right[0] + 3, right[1] + 1 + b)], c["skin_d"])
    return shifted(out, 0, -hop) if hop else out


def maggie():
    for toys in (False, True):
        rest, reach = ("hug", "hug") if toys else ("tum", "out")
        def pose(arms, **how):
            return maggie_body(arms, toys=toys, **how)
        idle = [pose(rest), pose(rest), pose(rest, bob=1), pose(rest, bob=1, lean=-1), pose(rest, lean=-1), pose(rest, lean=-1, eyes="shut"), pose(rest, bob=1), pose(rest, bob=1, lean=1)]
        talk = [pose(reach, mouth=1), pose(reach, mouth=2, bob=1), pose(rest, mouth=1), pose(reach, mouth=2, bob=1, lean=-1)]
        glad = "hug" if toys else "up"
        react = [pose(glad, mouth=2, eyes="glad", bob=1), pose(glad, mouth=2, eyes="glad", hop=0, kick=1), pose("hug" if toys else "clap", mouth=2, eyes="glad", bob=1), pose("hug" if toys else "clap", mouth=1, eyes="glad")]
        save(sheet([idle, talk, react], KID_W, KID_H), "maggie_toys" if toys else "maggie")

    def head(mood, kind):
        c = KID
        img = new(HEAD, HEAD)
        # Her shoulders: a red collar, and a few spots.
        poly(img, [(5, 23), (8, 20), (16, 20), (19, 23)], c["red"])
        put(img, [(9, 22), (13, 22), (17, 22), (6, 23)], c["dot"])
        # Hair down to her neck, fine and brown.
        poly(img, [(2, 8), (21, 8), (22, 18), (19, 21), (16, 20), (6, 20), (3, 21), (1, 18)], c["hair_d"])
        oval(img, 1, 0, 21, 16, c["hair"])
        box(img, 1, 8, 3, 18, c["hair"])
        box(img, 19, 8, 21, 18, c["hair"])
        put(img, [(2, 19), (20, 19), (22, 19)], c["hair"])
        oval(img, 2, 5, 19, 20, c["skin"])
        put(img, [(x, 20) for x in range(8, 14)] + [(14, 19), (15, 19), (16, 18), (17, 17), (18, 16)], c["skin_d"])
        # The fringe.
        poly(img, [(2, 6), (7, 1), (16, 1), (20, 6), (20, 10), (18, 8), (3, 8), (1, 10)], c["hair"])
        put(img, [(3, 9), (4, 9), (6, 9), (7, 9), (10, 9), (11, 9), (13, 9), (14, 9), (17, 9), (18, 9), (3, 10), (7, 10), (11, 10), (18, 10), (19, 10), (19, 11), (2, 11), (2, 12), (19, 12)], c["hair"])
        put(img, [(5, 6), (5, 7), (9, 5), (9, 6), (9, 7), (12, 6), (12, 7), (16, 5), (16, 6), (16, 7), (20, 13), (20, 16)], c["hair_d"])
        put(img, [(x, 2) for x in range(7, 14)] + [(5, 3), (6, 3), (7, 3), (4, 4), (5, 4), (14, 3), (15, 3)], c["hair_l"])
        img = outlined(img)
        for x in (5, 12):
            if mood == "happy":
                put(img, [(x, 13), (x + 1, 12), (x + 2, 12), (x + 3, 13)], c["eye"])
            elif kind == 1:
                put(img, [(x, 13), (x + 1, 14), (x + 2, 14), (x + 3, 13)], c["eye"])
            else:
                box(img, x, 11, x + 2, 14, c["eye"])
                put(img, [(x, 11), (x + 1, 11), (x, 12)], c["white"])
                put(img, [(x + 1, 14), (x + 2, 13)], c["hair_l"])
                if mood == "cross":  # about to cry: her brows up in the middle
                    put(img, [(x, 10), (x + 1, 9), (x + 2, 9)] if x == 5 else [(x, 9), (x + 1, 9), (x + 2, 10)], c["hair_d"])
                    put(img, [(x, 15)], rgb("8fd8f0"))
        put(img, [(9, 15), (10, 15)], c["skin_d"])
        put(img, [(3, 15), (4, 16), (3, 16), (16, 15), (17, 15), (16, 16), (17, 16)], c["blush"])
        if kind == 2:
            box(img, 8, 17, 11, 17, MOUTH)
            put(img, [(9, 17), (10, 17)], c["white"])
        elif kind == 3:
            box(img, 8, 17, 11, 19, MOUTH)
            put(img, [(9, 17), (10, 17)], c["white"])
            put(img, [(9, 19), (10, 19)], TONGUE)
        else:
            put(img, {"plain": [(8, 17), (9, 18), (10, 18), (11, 17)], "happy": [(7, 16), (8, 17), (9, 18), (10, 18), (11, 17), (12, 16)],
                      "cross": [(8, 18), (9, 17), (10, 17), (11, 18)]}[mood], rgb("a8524c"))
        return img

    save(sheet([[head(m, k) for k in range(4)] for m in MOODS], HEAD, HEAD), "maggie_head")
    # The toys, as they lie about the house and in the bag.
    for which in ("bear", "duck", "penguin"):
        save(squashy(which), "icons/squashy_" + which)


def squashy(which):
    """One of her toys, 16x16."""
    c, t = KID, new(16, 16)
    if which == "bear":
        oval(t, 2, 1, 5, 4, c["bear"])
        oval(t, 10, 1, 13, 4, c["bear"])
        oval(t, 2, 2, 13, 13, c["bear"])
        put(t, [(12, 10), (11, 11), (10, 12), (9, 13), (8, 13), (7, 13), (6, 13), (13, 9), (5, 12)], c["bear_d"])
        t = outlined(t)
        put(t, [(5, 7), (5, 8), (10, 7), (10, 8)], c["eye"])
        put(t, [(7, 9), (8, 9)], c["hair"])
        put(t, [(4, 10), (11, 10)], c["blush"])
        put(t, [(4, 4), (5, 4), (4, 5)], c["dot"])
    elif which == "duck":
        oval(t, 3, 1, 10, 8, c["duck"])
        oval(t, 3, 7, 13, 13, c["duck"])
        put(t, [(13, 7), (13, 8), (12, 8)], c["duck"])
        put(t, [(12, 11), (11, 12), (10, 13), (9, 13), (8, 13), (7, 13), (13, 10), (9, 9), (10, 10), (8, 10), (9, 10)], c["duck_d"])
        t = outlined(t)
        put(t, [(1, 5), (2, 5), (1, 6), (2, 6), (3, 6)], c["beak"])
        put(t, [(5, 4), (5, 5)], c["eye"])
        put(t, [(6, 2), (7, 2)], c["dot"])
    else:
        oval(t, 2, 1, 13, 14, c["pen"])
        poly(t, [(5, 1), (10, 1), (12, 4), (10, 5), (8, 7), (5, 5), (3, 4)], c["pen_d"])
        oval(t, 4, 7, 11, 13, c["white"])
        put(t, [(13, 7), (13, 8), (13, 9), (12, 11), (2, 8), (2, 9)], c["pen_d"])
        t = outlined(t, c["pen_k"])
        put(t, [(5, 6), (10, 6), (5, 7), (10, 7)], c["eye"])
        put(t, [(7, 7), (8, 7), (7, 8)], c["beak"])
        put(t, [(5, 14), (6, 14), (9, 14), (10, 14)], c["beak"])
    return t


def main():
    idles = {name: Image.open(os.path.join(CATS, folder, "IDLE.png")).convert("RGBA") for name, folder in (("sam", ""), ("rosie", "tuxedo"))}
    for name, idle in idles.items():
        save(cat_head(idle.crop((0, 0, 80, 64)), name), name + "_head")
    barnaby(idles["sam"])
    pip()
    tulk()
    ottoline()
    izzy()
    maggie()
    for name, rows in MARKS.items():
        save(grid(rows, PAL), "mark_" + name)
    save(door(), "door")
    for name, rows in ICONS.items():
        save(grid(rows, PAL), "icons/" + name)
    print("Wrote the NPCs, their heads, icons and marks")


if __name__ == "__main__":
    main()
