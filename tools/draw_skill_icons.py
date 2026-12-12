"""Pixel icons for the skill web (scripts/skill_web.gd), 32x32, one per node,
plus sig_<class> for the class strike. Tinted by branch: red power, yellow
class strike, green healing. Drawn at 4x then reduced with nearest pixels.

    python3 tools/draw_skill_icons.py      -> assets/art/skills/<id>.png
"""
import math
import os
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "art", "skills")
K = 4
S = 32 * K
PAL = {
    "red": [(70, 14, 18), (170, 34, 38), (240, 78, 70), (255, 170, 150), (255, 240, 230)],
    "yellow": [(80, 52, 10), (180, 120, 24), (245, 196, 60), (255, 232, 140), (255, 252, 230)],
    "green": [(14, 60, 26), (34, 140, 62), (86, 212, 104), (170, 245, 170), (236, 255, 236)],
}
STEEL = [(60, 66, 80), (130, 140, 160), (205, 212, 225), (245, 248, 255)]
WOOD = (130, 84, 46)


def P(x, y):
    return (x * K, y * K)


def poly(d, pts, fill, outline=None):
    d.polygon([P(x, y) for x, y in pts], fill=fill, outline=outline)


def line(d, pts, fill, w=1):
    d.line([P(x, y) for x, y in pts], fill=fill, width=w * K)


def circ(d, cx, cy, r, fill=None, outline=None, w=1):
    d.ellipse([P(cx - r, cy - r), P(cx + r, cy + r)], fill=fill, outline=outline, width=w * K)


def sword(d, p, down=False):
    if down:
        poly(d, [(15, 6), (17, 6), (17, 22), (16, 25), (15, 22)], STEEL[2], STEEL[0])
        line(d, [(11, 7), (21, 7)], p[2], 2)
        line(d, [(16, 2), (16, 6)], WOOD, 2)
    else:
        poly(d, [(15, 26), (17, 26), (17, 9), (16, 5), (15, 9)], STEEL[2], STEEL[0])
        line(d, [(11, 25), (21, 25)], p[2], 2)
        line(d, [(16, 26), (16, 30)], WOOD, 2)


def heart(d, p, cx=16, cy=17, s=1.0):
    pts = []
    for i in range(40):
        t = i / 40 * 2 * math.pi
        x = 16 * math.sin(t) ** 3
        y = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))
        pts.append((cx + x * 0.6 * s, cy + y * 0.6 * s))
    poly(d, pts, p[2], p[0])
    circ(d, cx - 4 * s, cy - 3 * s, 1.5 * s, fill=p[4])


def shield(d, p, plus=False):
    poly(d, [(8, 6), (24, 6), (24, 16), (16, 27), (8, 16)], p[1], p[0])
    poly(d, [(10, 8), (22, 8), (22, 15), (16, 24), (10, 15)], p[2])
    if plus:
        line(d, [(16, 10), (16, 20)], p[4], 2)
        line(d, [(11, 15), (21, 15)], p[4], 2)
    else:
        line(d, [(16, 8), (16, 24)], p[3], 1)


def glyph(id, p):
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if id == "might":
        sword(d, p)
        for a in (-40, 40):
            r = math.radians(a)
            line(d, [(16 + 9 * math.sin(r), 12 - 4), (16 + 13 * math.sin(r), 8 - 4)], p[3], 1)
    elif id == "swift":
        poly(d, [(12, 6), (18, 6), (18, 20), (25, 22), (25, 26), (12, 26)], p[1], p[0])
        line(d, [(13, 8), (17, 8)], p[3], 1)
        for y in (12, 17, 22):
            line(d, [(3, y), (9, y)], p[3], 1)
    elif id == "ironskin":
        shield(d, p)
    elif id == "vigor":
        heart(d, p)
    elif id == "focus":
        for i in range(8):
            a = i / 8 * 2 * math.pi
            line(d, [(16, 16), (16 + 13 * math.cos(a), 16 + 13 * math.sin(a))], p[2] if i % 2 else p[3], 2)
        circ(d, 16, 16, 5, fill=p[4], outline=p[1])
    elif id == "fury":
        poly(d, [(16, 3), (22, 13), (20, 12), (24, 22), (16, 29), (8, 22), (12, 12), (10, 13)], p[1], p[0])
        poly(d, [(16, 10), (20, 19), (16, 26), (12, 19)], p[3])
    elif id == "drill":
        poly(d, [(9, 4), (23, 4), (17, 16), (23, 28), (9, 28), (15, 16)], p[1], p[0])
        poly(d, [(12, 22), (20, 22), (21, 26), (11, 26)], p[3])
        line(d, [(8, 4), (24, 4)], WOOD, 2)
        line(d, [(8, 28), (24, 28)], WOOD, 2)
    elif id == "rhythm":
        poly(d, [(18, 2), (8, 18), (15, 18), (12, 30), (24, 12), (17, 12)], p[2], p[0])
    elif id == "mend":
        poly(d, [(13, 4), (19, 4), (19, 10), (25, 17), (25, 28), (7, 28), (7, 17), (13, 10)], (120, 160, 200, 255), (40, 50, 70))
        poly(d, [(8, 19), (24, 19), (24, 27), (8, 27)], p[2])
        line(d, [(16, 20), (16, 26)], p[4], 1)
        line(d, [(13, 23), (19, 23)], p[4], 1)
    elif id == "leech":
        poly(d, [(16, 3), (24, 18), (22, 25), (16, 28), (10, 25), (8, 18)], (200, 40, 50), (90, 10, 20))
        circ(d, 13, 18, 2, fill=p[3])
        line(d, [(22, 6), (27, 3)], p[2], 2)
    elif id == "regen":
        poly(d, [(6, 26), (10, 12), (20, 5), (27, 4), (25, 14), (18, 23)], p[2], p[0])
        line(d, [(7, 25), (22, 9)], p[0], 1)
    elif id == "shieldheal":
        shield(d, p, True)
    elif id == "lastrites":
        heart(d, p, 16, 19, 0.8)
        for sgn in (-1, 1):
            poly(d, [(16 + sgn * 6, 14), (16 + sgn * 15, 6), (16 + sgn * 13, 12), (16 + sgn * 15, 15), (16 + sgn * 9, 19)], p[3], p[1])
    elif id == "sig_infantry":
        sword(d, p, down=True)
        line(d, [(6, 24), (26, 14)], (230, 40, 40), 2)
        circ(d, 16, 27, 3, fill=p[3])
    elif id == "sig_knight":
        for i, x in enumerate((9, 16, 23)):
            poly(d, [(x - 2, 29), (x + 2, 29), (x + 1, 10), (x, 4 + i % 2 * 2), (x - 1, 10)], STEEL[2], STEEL[0])
        line(d, [(5, 22), (27, 22)], p[2], 2)
    elif id == "sig_shooters":
        for off, c in ((-4, p[3]), (4, p[2])):
            line(d, [(5, 22 + off), (25, 10 + off)], WOOD, 1)
            poly(d, [(25, 10 + off), (21, 9 + off), (23, 13 + off)], STEEL[2])
            line(d, [(5, 22 + off), (8, 25 + off)], c, 1)
        circ(d, 26, 26, 3, outline=p[3])
    elif id == "sig_spears":
        line(d, [(6, 27), (22, 9)], WOOD, 2)
        poly(d, [(22, 9), (28, 3), (25, 11)], STEEL[2], STEEL[0])
        circ(d, 24, 8, 6, outline=(240, 60, 60), w=1)
        poly(d, [(12, 22), (14, 26), (10, 26)], (220, 40, 50))
    elif id == "sig_armored":
        line(d, [(9, 27), (19, 11)], WOOD, 2)
        poly(d, [(14, 4), (26, 10), (22, 16), (11, 10)], STEEL[1], STEEL[0])
        for x0, x1 in ((4, 10), (22, 28)):
            line(d, [(x0, 29), ((x0 + x1) / 2, 26), (x1, 29)], p[2], 1)
    small = img.resize((32, 32), Image.NEAREST)
    return small


def main():
    os.makedirs(OUT, exist_ok=True)
    branch = {"might": "red", "swift": "red", "ironskin": "red", "vigor": "red", "focus": "red", "fury": "red",
              "drill": "yellow", "rhythm": "yellow",
              "mend": "green", "leech": "green", "regen": "green", "shieldheal": "green", "lastrites": "green"}
    for c in ("infantry", "knight", "shooters", "spears", "armored"):
        branch["sig_" + c] = "yellow"
    for id, b in branch.items():
        glyph(id, PAL[b]).save(os.path.join(OUT, id + ".png"))
    print("icons:", len(branch))


if __name__ == "__main__":
    main()
