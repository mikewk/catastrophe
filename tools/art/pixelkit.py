"""Small pixel-art drawing helpers shared by the zone art scripts
(tools/art/<zone>_art.py). Everything draws into Pillow RGBA images at the
zones' half size (8x8 tiles, shown at 2x in the game).

Colours are (r, g, b) or (r, g, b, a) tuples. Helpers that draw outlines take
the outline colour as an argument, so each zone keeps its own palette.
"""

import os

from PIL import Image, ImageDraw

CLEAR = (0, 0, 0, 0)


def new(w, h):
    return Image.new("RGBA", (w, h), CLEAR)


def rgba(c):
    c = tuple(c)
    return c + ((255,) if len(c) == 3 else ())


def px(img, x, y, c):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), rgba(c))


def rect(img, x, y, w, h, c):
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            px(img, xx, yy, c)


def hline(img, x0, x1, y, c):
    for x in range(min(x0, x1), max(x0, x1) + 1):
        px(img, x, y, c)


def vline(img, x, y0, y1, c):
    for y in range(min(y0, y1), max(y0, y1) + 1):
        px(img, x, y, c)


def line(img, x0, y0, x1, y1, c):
    """Bresenham line, one pixel wide."""
    dx, dy = abs(x1 - x0), -abs(y1 - y0)
    sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
    err = dx + dy
    while True:
        px(img, x0, y0, c)
        if x0 == x1 and y0 == y1:
            return
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x0 += sx
        if e2 <= dx:
            err += dx
            y0 += sy


def block(img, x, y, w, h, fill, light=None, dark=None, outline=None):
    """Box with an optional outline, a highlight along the top and left and
    shade along the bottom and right."""
    inset = 0
    if outline:
        rect(img, x, y, w, h, outline)
        inset = 1
    rect(img, x + inset, y + inset, w - 2 * inset, h - 2 * inset, fill)
    if light:
        hline(img, x + inset, x + w - 1 - inset, y + inset, light)
        vline(img, x + inset, y + inset, y + h - 1 - inset, light)
    if dark:
        hline(img, x + inset, x + w - 1 - inset, y + h - 1 - inset, dark)
        vline(img, x + w - 1 - inset, y + inset, y + h - 1 - inset, dark)


def ellipse(img, x, y, w, h, fill, outline=None):
    d = ImageDraw.Draw(img)
    d.ellipse([x, y, x + w - 1, y + h - 1], fill=rgba(fill), outline=rgba(outline) if outline else None)


def speckle(img, rng, count, colors, area=None):
    """Random dots, only on pixels that are already drawn."""
    x0, y0, w, h = area or (0, 0, img.width, img.height)
    for _ in range(count):
        x, y = x0 + rng.randrange(w), y0 + rng.randrange(h)
        if 0 <= x < img.width and 0 <= y < img.height and img.getpixel((x, y))[3] > 0:
            px(img, x, y, rng.choice(colors))


def shade(c, amount):
    """Lighter (positive) or darker (negative) version of a colour."""
    out = tuple(max(0, min(255, v + amount)) for v in c[:3])
    return out + tuple(c[3:])


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a[:3], b[:3]))


def glow(w, h, color, alpha, falloff=1.6, steps=4):
    """A soft oval of light, banded into a few alpha steps so it stays pixel
    art. Brightest in the middle, fading to nothing at the edge."""
    img = new(w, h)
    cx, cy = (w - 1) / 2.0, (h - 1) / 2.0
    for y in range(h):
        for x in range(w):
            d = ((x - cx) / (w / 2.0)) ** 2 + ((y - cy) / (h / 2.0)) ** 2
            if d >= 1.0:
                continue
            t = (1.0 - d) ** falloff
            # Ordered dither between bands, so the steps don't show as rings.
            t += (((x + 2 * y) % 4) - 1.5) / (steps * 6.0)
            band = max(0, min(steps, int(t * steps + 0.5)))
            if band:
                img.putpixel((x, y), tuple(color[:3]) + (int(alpha * band / steps),))
    return img


def paste(dst, src, x, y):
    dst.alpha_composite(src, (x, y))


def save(img, folder, name):
    os.makedirs(folder, exist_ok=True)
    img.save(os.path.join(folder, name + ".png"))


def portal_side(shadow, variant, right=False, depth=2, strength=0.9):
    """A side portal's wallpaper (laid by the baker over the room's own): shadow
    thinning pixel by pixel from the opening, `depth` tiles in. Tile 0 is at
    the opening, on the left, or the right."""
    img = new(8, 8)
    for x in range(8):
        from_edge = variant * 8 + (7 - x if right else x) + 0.5
        k = strength * (1.0 - from_edge / (depth * 8.0)) ** 1.4
        for y in range(8):
            px(img, x, y, tuple(shadow) + (round(k * 255),))
    return img


def ordered_gradient(img, top, bottom, area=None, steps=4):
    """Vertical gradient with a 4x4-ish ordered dither between bands."""
    x0, y0, w, h = area or (0, 0, img.width, img.height)
    for y in range(h):
        t = y / max(1, h - 1)
        for x in range(w):
            level = t * steps + ((x + y * 2) % 4) / 4.0 - 0.5
            k = max(0, min(steps, int(level + 0.5))) / steps
            px(img, x0 + x, y0 + y, mix(top, bottom, k))
