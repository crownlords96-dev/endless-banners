"""Draws the four repair materials as 32x32 pixel icons: assets/icons/mat_<kind>.png.

Stone (rough grey chunk), Wood (cut log with rings), Iron (blue-grey ingot) and
Silver (bright ingot with a glint). Wood now comes from Yahya's Gemini art
(assets/icons/mat_wood.png, 64 px); wood() is kept as a fallback. Placeholder art until Yahya sends his own
Gemini sheet; same file names, so dropping in new PNGs replaces them.

    python3 tools/draw_mat_icons.py
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "assets" / "icons"
N = 32
OUTLINE = (34, 22, 16, 255)


def blank():
    return Image.new("RGBA", (N, N), (0, 0, 0, 0))


def outline(im):
    """1 px dark outline around every opaque pixel."""
    px = im.load()
    src = im.copy().load()
    for y in range(N):
        for x in range(N):
            if src[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + dx, y + dy
                if 0 <= xx < N and 0 <= yy < N and src[xx, yy][3] and src[xx, yy] != OUTLINE:
                    px[x, y] = OUTLINE
                    break
    return im


def shade(base, f):
    return tuple(max(0, min(255, int(c * f))) for c in base[:3]) + (255,)


def stone():
    im = blank()
    px = im.load()
    base = (150, 144, 134)
    # an irregular chunk: rows of (x0, x1)
    rows = {}
    shape = [(12, 19), (9, 22), (7, 24), (6, 25), (5, 26), (5, 27), (4, 27), (4, 27), (4, 27), (4, 26),
             (5, 26), (5, 26), (6, 25), (6, 25), (7, 24), (8, 23), (10, 21)]
    top = 8
    for i, (a, b) in enumerate(shape):
        rows[top + i] = (a, b)
    for y, (a, b) in rows.items():
        for x in range(a, b + 1):
            # light from the top left, facets at x+y bands
            f = 1.15 - (x - 4) * 0.012 - (y - top) * 0.025
            if (x + 2 * y) % 11 == 0:
                f -= 0.18
            px[x, y] = shade(base, f)
    # facet highlight and cracks
    for x, y in ((10, 10), (11, 10), (12, 10), (9, 11), (10, 11), (8, 12), (9, 12)):
        px[x, y] = (214, 208, 196, 255)
    for x, y in ((18, 13), (19, 14), (19, 15), (20, 16), (16, 18), (15, 19)):
        px[x, y] = shade(base, 0.55)
    return outline(im)


def wood():
    im = blank()
    px = im.load()
    bark = (110, 68, 34)
    # log body (side view) from x 6..22, y 11..23, end grain ellipse on the right
    for y in range(11, 24):
        for x in range(6, 23):
            f = 1.15 if y < 14 else (0.75 if y > 20 else 1.0)
            if (x * 3 + y) % 7 == 0:
                f -= 0.2
            px[x, y] = shade(bark, f)
    cx, cy, rx, ry = 22.5, 17, 5.5, 6.5
    for y in range(9, 26):
        for x in range(16, 30):
            d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
            if d <= 1.0:
                ring = int((d ** 0.5) * 4)
                col = [(232, 186, 120), (214, 160, 96), (232, 186, 120), (196, 140, 80), (120, 74, 38)][min(ring, 4)]
                px[x, y] = col + (255,)
    px[22, 17] = (150, 96, 50, 255)
    # a small twig stub
    for x, y in ((9, 10), (10, 9), (10, 10)):
        px[x, y] = shade(bark, 0.9)
    return outline(im)


def ingot(base, glint):
    im = blank()
    px = im.load()
    # trapezoid ingot: top face lighter, front face mid, right side dark
    for y in range(11, 16):          # top face
        a = 8 + (15 - y) // 2 - 1
        b = 23 - (15 - y) // 2 + 1
        for x in range(a + 2, b - 1):
            px[x, y] = shade(base, 1.25)
    for y in range(16, 23):          # front face
        for x in range(6, 25):
            px[x, y] = shade(base, 1.0 if x < 22 else 0.7)
    for y in range(11, 16):          # bevel edges
        px[8 + (15 - y) // 2, y] = shade(base, 1.0)
        px[24 - (15 - y) // 2, y] = shade(base, 0.7)
    for x in range(7, 24):
        px[x, 16] = shade(base, 1.4)
    if glint:
        for x, y in ((11, 13), (12, 12), (13, 13), (12, 14), (12, 13), (19, 18), (20, 19), (8, 20)):
            px[x, y] = (255, 255, 255, 255)
    else:
        for x in (10, 11, 12, 13):
            px[x, 13] = shade(base, 1.45)
    # stamp line on the front
    for x in range(10, 19):
        px[x, 19] = shade(base, 0.8)
    return outline(im)


def repair():
    """Crossed hammer and wrench for the Smith's Repair tab (assets/icons/icon_repair.png)."""
    im = blank()
    px = im.load()
    d = ImageDraw.Draw(im)
    steel, steel_d, steel_l = (170, 182, 196, 255), (110, 122, 140, 255), (226, 234, 242, 255)
    d.line([(25, 25), (11, 11)], fill=steel_d, width=3)
    d.line([(24, 24), (11, 11)], fill=steel, width=1)
    d.ellipse([4, 4, 13, 13], fill=steel_d)
    d.ellipse([5, 5, 12, 12], fill=steel)
    d.rectangle([4, 4, 8, 8], fill=(0, 0, 0, 0))  # wrench jaw
    d.ellipse([21, 21, 28, 28], fill=steel_d)
    d.ellipse([22, 22, 27, 27], fill=steel)
    px[23, 23] = steel_l
    px[7, 10] = steel_l
    d.line([(6, 26), (20, 12)], fill=(100, 60, 28, 255), width=3)
    d.line([(6, 25), (19, 12)], fill=(196, 132, 72, 255), width=1)
    d.polygon([(15, 8), (21, 2), (28, 9), (22, 15)], fill=steel_d)
    d.polygon([(16, 8), (21, 3), (27, 9), (22, 14)], fill=steel)
    d.line([(17, 7), (21, 3)], fill=steel_l)
    return outline(im)


def smelt():
    """A crucible of glowing metal over flames, for the Smith's Smelt tab (icon_smelt.png)."""
    im = blank()
    d = ImageDraw.Draw(im)
    # flames under the pot
    for x0, h, col in ((7, 9, (255, 120, 30)), (12, 12, (255, 170, 40)), (17, 10, (255, 120, 30)), (21, 8, (230, 80, 20))):
        d.polygon([(x0, 30), (x0 + 2, 30 - h), (x0 + 5, 30)], fill=col + (255,))
    for x0 in (13, 18):
        d.polygon([(x0, 30), (x0 + 1, 24), (x0 + 3, 30)], fill=(255, 230, 120, 255))
    # crucible body
    d.polygon([(5, 9), (27, 9), (24, 24), (8, 24)], fill=(70, 70, 82, 255))
    d.polygon([(6, 10), (26, 10), (25, 13), (7, 13)], fill=(96, 98, 112, 255))
    d.line([(9, 15), (10, 22)], fill=(120, 122, 136, 255))
    # molten metal on top
    d.ellipse([7, 6, 25, 12], fill=(255, 150, 40, 255))
    d.ellipse([10, 7, 20, 10], fill=(255, 220, 110, 255))
    im.putpixel((14, 4), (255, 200, 80, 255))
    im.putpixel((19, 3), (255, 170, 60, 255))
    return outline(im)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    # all four materials are now Yahya's Gemini art (tools/mat_from_gemini.py);
    # pass --mats to redraw the old placeholders
    icons = {}
    if "--mats" in sys.argv:
        icons = {"stone": stone(), "wood": wood(), "iron": ingot((112, 128, 146), False),
                 "silver": ingot((196, 204, 214), True)}
    for k, im in icons.items():
        im.save(OUT / f"mat_{k}.png")
        print("wrote", OUT / f"mat_{k}.png")
    repair().save(OUT / "icon_repair.png")
    smelt().save(OUT / "icon_smelt.png")
    print("wrote", OUT / "icon_repair.png")


if __name__ == "__main__":
    main()
