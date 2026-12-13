"""Draw the 32x32 pixel icons of the hero moves (assets/art/moves/<id>.png).

One glyph per move kind (arc, fan, dash, spin, wave, rise, sky, beam, slam) in the
water or storm palette, with a dark outline so it reads on the round buttons.
Original art. Run from the repo root:  python3 tools/draw_moves.py
"""
import math, re, os
from PIL import Image, ImageDraw

PAL = {
    "water": [(255, 255, 255), (200, 240, 255), (95, 184, 255), (42, 111, 214), (23, 63, 143)],
    "storm": [(255, 255, 255), (234, 248, 255), (159, 220, 255), (76, 155, 255), (255, 246, 168)],
    "gold": [(255, 255, 255), (255, 244, 207), (255, 219, 115), (217, 154, 43), (255, 246, 168)],
}
S = 4  # supersample


def arc(d, cx, cy, r, a0, a1, w, col):
    n = 60
    pts = [(cx + math.cos(a0 + (a1 - a0) * i / n) * r, cy + math.sin(a0 + (a1 - a0) * i / n) * r) for i in range(n + 1)]
    for i in range(n):
        ww = max(1, int(w * math.sin(math.pi * (i + 0.5) / n)))
        d.line([pts[i], pts[i + 1]], fill=col, width=ww)


def bolt(d, pts, w, col):
    d.line(pts, fill=col, width=w, joint="curve")


def glyph(kind, pal, idx):
    im = Image.new("RGBA", (32 * S, 32 * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    p = [c + (255,) for c in pal]
    k = S
    if kind == "arc":
        arc(d, 14 * k, 16 * k, 11 * k, -2.2, 1.5, 7 * k, p[3])
        arc(d, 14 * k, 16 * k, 11 * k, -2.2, 1.5, 4 * k, p[2])
        arc(d, 15 * k, 16 * k, 12 * k, -2.1, 1.4, 2 * k, p[0])
    elif kind == "rise":
        arc(d, 13 * k, 17 * k, 11 * k, 1.6, -1.7, 7 * k, p[3])
        arc(d, 13 * k, 17 * k, 11 * k, 1.6, -1.7, 4 * k, p[2])
        arc(d, 14 * k, 17 * k, 12 * k, 1.5, -1.6, 2 * k, p[0])
        d.polygon([(22 * k, 2 * k), (28 * k, 9 * k), (17 * k, 9 * k)], fill=p[1] if pal is PAL["water"] else p[4])
    elif kind == "fan":
        for i, a in enumerate([-0.9, -0.45, 0.0, 0.45]):
            x1, y1 = 5 * k, 24 * k
            x2, y2 = x1 + math.cos(a - 0.35) * 24 * k, y1 + math.sin(a - 0.35) * 24 * k
            d.line([(x1, y1), (x2, y2)], fill=p[3], width=4 * k)
            d.line([(x1, y1), (x2, y2)], fill=p[0], width=2 * k)
    elif kind == "dash":
        for i, y in enumerate([10, 16, 22]):
            d.line([(2 * k, y * k), ((12 + i * 3) * k, y * k)], fill=p[2], width=2 * k)
        d.line([(8 * k, 16 * k), (26 * k, 16 * k)], fill=p[3], width=6 * k)
        d.line([(8 * k, 16 * k), (26 * k, 16 * k)], fill=p[0], width=2 * k)
        d.polygon([(30 * k, 16 * k), (23 * k, 10 * k), (23 * k, 22 * k)], fill=p[0])
    elif kind == "leap":
        # a spear driven point-down into cracked ground, an arc of the jump above
        arc(d, 14 * k, 18 * k, 11 * k, 3.4, 5.9, 2 * k, p[2])
        d.line([(22 * k, 2 * k), (16 * k, 22 * k)], fill=(150, 96, 52, 255), width=3 * k)
        d.polygon([(15 * k, 28 * k), (13 * k, 20 * k), (16 * k, 22 * k), (19 * k, 21 * k)], fill=(225, 232, 245, 255))
        for (x2, y2) in [(3, 27), (29, 28), (8, 31), (24, 31)]:
            d.line([(15 * k, 28 * k), (x2 * k, y2 * k)], fill=p[0], width=k)
        d.line([(1 * k, 29 * k), (31 * k, 29 * k)], fill=(201, 168, 120, 255), width=2 * k)
        for (x, y, r) in [(6, 25, 3), (25, 25, 3), (11, 23, 2), (20, 23, 2)]:
            d.ellipse([(x - r) * k, (y - r) * k, (x + r) * k, (y + r) * k], fill=(201, 168, 120, 255))
    elif kind == "rush":
        # a levelled spear driving right, speed lines and dust behind it
        for i, y in enumerate([9, 14, 23]):
            d.line([(1 * k, y * k), ((9 + i * 3) * k, y * k)], fill=p[2], width=2 * k)
        d.line([(4 * k, 18 * k), (24 * k, 18 * k)], fill=(150, 96, 52, 255), width=3 * k)
        d.polygon([(31 * k, 18 * k), (23 * k, 13 * k), (25 * k, 18 * k), (23 * k, 23 * k)], fill=(225, 232, 245, 255))
        d.line([(24 * k, 18 * k), (30 * k, 18 * k)], fill=p[0], width=k)
        for (x, y, r) in [(5, 26, 3), (10, 28, 2), (2, 22, 2)]:
            d.ellipse([(x - r) * k, (y - r) * k, (x + r) * k, (y + r) * k], fill=(201, 168, 120, 255))
        arc(d, 27 * k, 18 * k, 6 * k, -1.2, 1.2, 2 * k, p[0])
    elif kind == "spin":
        for j, r in enumerate([12, 8]):
            arc(d, 16 * k, 16 * k, r * k, j * 2.0, j * 2.0 + 4.6, 5 * k, p[3 - j])
            arc(d, 16 * k, 16 * k, r * k, j * 2.0 + 0.6, j * 2.0 + 4.6, 2 * k, p[0])
        d.ellipse([14 * k, 14 * k, 18 * k, 18 * k], fill=p[1])
    elif kind == "wave":
        pts = []
        for i in range(29):
            x = 2 + i
            y = 24 - 14 * (i / 28) ** 1.7 if i < 24 else 10 + (i - 24) * 2.5
            pts.append((x * k, y * k))
        d.polygon(pts + [(30 * k, 28 * k), (2 * k, 28 * k)], fill=p[3])
        d.line(pts, fill=p[0], width=2 * k)
        arc(d, 22 * k, 13 * k, 4 * k, -3.0, 0.8, 2 * k, p[1])
        d.line([(2 * k, 28 * k), (30 * k, 28 * k)], fill=p[2], width=2 * k)
    elif kind == "beam":
        d.line([(3 * k, 16 * k), (29 * k, 16 * k)], fill=p[3], width=8 * k)
        d.line([(3 * k, 16 * k), (29 * k, 16 * k)], fill=p[2], width=5 * k)
        d.line([(3 * k, 16 * k), (29 * k, 16 * k)], fill=p[0], width=2 * k)
        for a in range(8):
            ang = a * math.pi / 4
            d.line([(27 * k, 16 * k), ((27 + math.cos(ang) * 5) * k, (16 + math.sin(ang) * 5) * k)], fill=p[1], width=k)
    elif kind == "sky":
        d.ellipse([3 * k, 2 * k, 17 * k, 10 * k], fill=(120, 130, 160, 255))
        d.ellipse([11 * k, 1 * k, 29 * k, 11 * k], fill=(150, 160, 190, 255))
        bolt(d, [(17 * k, 8 * k), (12 * k, 17 * k), (18 * k, 17 * k), (13 * k, 29 * k)], 5 * k, p[3])
        bolt(d, [(17 * k, 8 * k), (12 * k, 17 * k), (18 * k, 17 * k), (13 * k, 29 * k)], 2 * k, p[0])
        d.ellipse([7 * k, 27 * k, 21 * k, 31 * k], outline=p[2], width=k)
    elif kind == "slam":
        d.rectangle([14 * k, 3 * k, 17 * k, 20 * k], fill=(140, 96, 60, 255))
        d.rectangle([8 * k, 2 * k, 23 * k, 9 * k], fill=(190, 200, 215, 255))
        d.rectangle([8 * k, 2 * k, 23 * k, 3 * k], fill=(240, 245, 255, 255))
        d.ellipse([2 * k, 21 * k, 30 * k, 30 * k], outline=p[3], width=3 * k)
        d.ellipse([5 * k, 23 * k, 27 * k, 28 * k], outline=p[0], width=k)
    if kind == "twirl":
        # a spear spinning round its middle inside a golden ring
        arc(d, 16 * k, 16 * k, 12 * k, 0.0, 6.2, 5 * k, p[3])
        arc(d, 16 * k, 16 * k, 12 * k, -0.4, 2.4, 3 * k, p[2])
        arc(d, 16 * k, 16 * k, 12 * k, 2.8, 5.6, 3 * k, p[2])
        d.line([(7 * k, 25 * k), (25 * k, 7 * k)], fill=(150, 96, 52, 255), width=2 * k)
        d.polygon([(26 * k, 3 * k), (29 * k, 6 * k), (23 * k, 10 * k)], fill=(225, 232, 245, 255))
        d.ellipse([13 * k, 13 * k, 19 * k, 19 * k], fill=p[1])
    if kind == "charge":
        # a spear sweeping a golden crescent, bolts at the head
        arc(d, 15 * k, 17 * k, 12 * k, -2.6, 0.9, 8 * k, p[3])
        arc(d, 15 * k, 17 * k, 12 * k, -2.6, 0.9, 5 * k, p[2])
        arc(d, 15 * k, 17 * k, 12 * k, -2.5, 0.8, 2 * k, p[0])
        d.line([(6 * k, 27 * k), (24 * k, 7 * k)], fill=(150, 96, 52, 255), width=2 * k)
        d.polygon([(24 * k, 3 * k), (28 * k, 6 * k), (22 * k, 10 * k)], fill=(225, 232, 245, 255))
        bolt(d, [(27 * k, 2 * k), (24 * k, 5 * k), (28 * k, 7 * k), (25 * k, 11 * k)], k, p[4])
    # storm (and champion) moves get a few sparks, water moves droplets
    if pal is not PAL["water"]:
        for (x, y) in [(26, 5), (5, 6), (27, 26)][: 1 + idx % 3]:
            d.line([(x * k, (y - 2) * k), (x * k, (y + 2) * k)], fill=p[4], width=k)
            d.line([((x - 2) * k, y * k), ((x + 2) * k, y * k)], fill=p[4], width=k)
    else:
        for (x, y) in [(27, 6), (5, 7), (26, 27)][: 1 + idx % 3]:
            d.ellipse([(x - 1) * k, (y - 1) * k, (x + 1) * k, (y + 2) * k], fill=p[1])
    im = im.resize((32, 32), Image.NEAREST)
    # dark outline around every solid pixel
    px = im.load()
    out = im.copy()
    op = out.load()
    for y in range(32):
        for x in range(32):
            if px[x, y][3] > 0:
                continue
            for dx, dy in [(1, 0), (-1, 0), (0, 1), (0, -1)]:
                xx, yy = x + dx, y + dy
                if 0 <= xx < 32 and 0 <= yy < 32 and px[xx, yy][3] > 128:
                    op[x, y] = (14, 18, 40, 255)
                    break
    return out


def hexrgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def champ_pal(name):
    """Palette of a Crown Treasury effect (fx:<id> in moves.gd), from treasury.gd."""
    src = open("scripts/treasury.gd").read()
    m = re.search(r'"%s": \{"n": "[^"]*", "tier": \d, "pal": \[([^\]]*)\]' % name, src)
    return [hexrgb(c.strip().strip('"')) for c in m.group(1).split(",")]


def main():
    src = open("scripts/moves.gd").read()
    os.makedirs("assets/art/moves", exist_ok=True)
    rows = re.findall(r'"id": "(\w+)".*?"kind": "(\w+)", "fx": "([\w:]+)"', src)
    for i, (mid, kind, fx) in enumerate(rows):
        pal = PAL[fx] if fx in PAL else champ_pal(fx[3:])
        glyph(kind, pal, i).save("assets/art/moves/%s.png" % mid)
    print(len(rows), "icons")


main()
