#!/usr/bin/env python3
"""Lays out every generated image for a zone on one sheet, scaled up, so the
art can be reviewed without opening Godot.

    python3 tools/art/contact_sheet.py basement out.png [scale]
"""

import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
BG = (58, 54, 60)
CHECK = (70, 66, 72)
TEXT = (220, 216, 206)


def checker(w, h, size=8):
    img = Image.new("RGBA", (w, h), BG + (255,))
    d = ImageDraw.Draw(img)
    for y in range(0, h, size):
        for x in range((y // size % 2) * size, w, size * 2):
            d.rectangle([x, y, x + size - 1, y + size - 1], fill=CHECK)
    return img


def section(title, paths, scale, width):
    """One labelled block of images, wrapped to `width` pixels."""
    items = []
    for p in paths:
        im = Image.open(p).convert("RGBA")
        im = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
        items.append((os.path.splitext(os.path.basename(p))[0], im))
    rows, row, x, row_h = [], [], 0, 0
    for name, im in items:
        cell_w = max(im.width, len(name) * 6) + 12
        if row and x + cell_w > width:
            rows.append((row, row_h))
            row, x, row_h = [], 0, 0
        row.append((name, im, x))
        x += cell_w
        row_h = max(row_h, im.height + 14)
    if row:
        rows.append((row, row_h))
    h = 22 + sum(r[1] + 8 for r in rows)
    out = Image.new("RGBA", (width, h), (36, 33, 38, 255))
    d = ImageDraw.Draw(out)
    d.text((6, 4), title, fill=TEXT)
    y = 22
    for row, row_h in rows:
        for name, im, x in row:
            bg = checker(im.width, im.height)
            bg.alpha_composite(im)
            out.paste(bg, (x + 6, y))
            d.text((x + 6, y + im.height + 2), name, fill=TEXT)
        y += row_h + 8
    return out


def main():
    zone = sys.argv[1]
    out_path = sys.argv[2]
    scale = int(sys.argv[3]) if len(sys.argv) > 3 else 4
    width = 1400
    folders = [
        ("Tiles", os.path.join(ROOT, "assets/tilesets", zone, "Tiles")),
        ("Soft blocks", os.path.join(ROOT, "assets/tilesets", zone, "SoftBlocks")),
        ("Hazards", os.path.join(ROOT, "assets/tilesets", zone, "Hazards")),
        ("Mechanics", os.path.join(ROOT, "assets/tilesets", zone, "Mechanics")),
        ("Props", os.path.join(ROOT, "assets/tilesets", zone, "Props")),
        ("Backgrounds", os.path.join(ROOT, "assets/backgrounds", zone)),
    ]
    parts = []
    for title, folder in folders:
        if not os.path.isdir(folder):
            continue
        paths = sorted(os.path.join(folder, f) for f in os.listdir(folder) if f.endswith(".png"))
        s = 2 if title == "Backgrounds" else scale
        if title == "Tiles":
            # Ground tiles: only variant 0 of each mask, to keep the sheet short.
            paths = [p for p in paths if "Ground_" not in p or p.endswith("_0.png")]
        parts.append(section("%s (%d)" % (title, len(paths)), paths, s, width))
    sheet = Image.new("RGBA", (width, sum(p.height for p in parts)), (36, 33, 38, 255))
    y = 0
    for p in parts:
        sheet.paste(p, (0, y))
        y += p.height
    sheet.save(out_path)
    print("Wrote", out_path, sheet.size)


if __name__ == "__main__":
    main()
