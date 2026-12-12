#!/usr/bin/env python3
"""Draws the 9-slice / 3-slice UI frames (original pixel art) for the glass UI.

Technique (from Yahya's 9-slice tutorial sheet):
  * a box = 4 detailed corners + tileable edges + a plain middle
  * edges come in a few variants that the game picks at random per tile
  * the middle stays low-detail so it can be stretched
  * headers/footers sit on the frame (crown crest on top, gem at the bottom)
  * 3-slice (left cap / tileable middle / right cap) for banners, bars, dividers

Outputs assets/art/ui/frames.png (1x pixels, the game draws them at 2x)
and scripts/frame_data.gd (regions). Run: python3 tools/draw_frames.py
"""
from PIL import Image
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def C(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)

T = (0, 0, 0, 0)
O = C("2a170a")          # outline (dark brown)
Oa = C("2a170a", 150)
R = C("fff1b8")          # rim light (pale gold)
S = C("f2c14e")          # gold
B = C("a8701e")          # bronze
G = C("f6d27a")          # light gold
g = C("9a6420")          # gold shadow
Y = C("f2b03a")          # gold
y = C("b8741c")          # gold shadow
W = C("fff6c8")          # gold highlight
M = C("ff8a6a")          # ruby gem
m = C("b8321f")
FILL = C("3b2312", 200)  # translucent brown window fill
CFILL = C("2a170a", 110)


def img(w, h, c=T):
    return Image.new("RGBA", (w, h), c)


def gem(im, cx, cy, r, col, sh, hi):
    """Diamond gem, light from the top-left."""
    for yy in range(cy - r, cy + r + 1):
        for xx in range(cx - r, cx + r + 1):
            d = abs(xx - cx) + abs(yy - cy)
            if d > r:
                continue
            if d == r:
                c = O
            elif (xx - cx) + (yy - cy) > 0:
                c = sh
            else:
                c = col
            im.putpixel((xx, yy), c)
    if r >= 2:
        im.putpixel((cx - 1, cy - 1) if r > 2 else (cx, cy - 1), hi)


def rot(im, n):
    """Rotate a top-edge piece to the other sides (n quarter turns clockwise)."""
    out = im
    for _ in range(n):
        out = out.transpose(Image.Transpose.ROTATE_270)
    return out

# ---------------- window (9-slice, margin 10, tile 8) ----------------
WM, WT = 10, 8
BAND = [O, R, S, B, Oa]          # rows 0..4 from the outside in


def win_edge(variant):
    """Top edge tile, WT wide x WM thick. Rows 5..9 are glass fill."""
    im = img(WT, WM)
    for x in range(WT):
        for r, c in enumerate(BAND):
            im.putpixel((x, r), c)
        for r in range(len(BAND), WM):
            im.putpixel((x, r), FILL)
    if variant == 1:     # silver rivet
        for (xx, yy, c) in [(3, 1, O), (4, 1, O), (2, 2, O), (3, 2, G), (4, 2, G), (5, 2, O),
                            (2, 3, O), (3, 3, g), (4, 3, g), (5, 3, O), (3, 4, O), (4, 4, O)]:
            im.putpixel((xx, yy), c)
        im.putpixel((3, 2), R)
    elif variant == 2:   # glint streak on the rim
        for xx in range(1, 6):
            im.putpixel((xx, 1), C("ffffff"))
        im.putpixel((2, 2), R)
        im.putpixel((3, 2), R)
    elif variant == 3:   # small notch in the blue band
        im.putpixel((5, 3), S)
        im.putpixel((6, 3), S)
        im.putpixel((5, 2), R)
    return im


def win_corner():
    """Top-left corner, WM x WM, chamfered with a gold gem."""
    im = img(WM, WM)
    for yy in range(WM):
        for xx in range(WM):
            d = min(xx, yy)
            if xx + yy < 3:
                continue
            if xx + yy == 3:
                im.putpixel((xx, yy), O)
                continue
            if xx + yy == 4 and d < 4:
                im.putpixel((xx, yy), R)
                continue
            if d < len(BAND):
                im.putpixel((xx, yy), BAND[d])
            else:
                im.putpixel((xx, yy), FILL)
    # silver mount behind the gem
    for yy in range(1, 9):
        for xx in range(1, 9):
            if abs(xx - 4.5) + abs(yy - 4.5) <= 4.0 and im.getpixel((xx, yy))[3] > 0:
                im.putpixel((xx, yy), G if (xx + yy) < 9 else g)
    gem(im, 4, 4, 3, Y, y, W)
    return im


def crest():
    """Crown crest that sits on the top edge (header ornament), 22 x 10."""
    w = 22
    im = img(w, WM)
    for x in range(w):
        for r, c in enumerate(BAND):
            im.putpixel((x, r), c)
        for r in range(len(BAND), WM):
            im.putpixel((x, r), FILL)
    crown = [
        "..O....OO....O..",
        ".OYO..OYYO..OYO.",
        ".OYYO.OYYO.OYYO.",
        ".OYYYOYYYYOYYYO.",
        ".OYYYYYYYYYYYYO.",
        ".OWWWWWWWWWWWWO.",
        ".OYrYYYSSYYYrYO.",
        ".OyyyyyyyyyyyyO.",
        ".OOOOOOOOOOOOOO.",
    ]
    pal = {"O": O, "Y": Y, "y": y, "W": W, "S": S, "r": C("e0445e")}
    for yy, rowp in enumerate(crown):
        for xx, ch in enumerate(rowp):
            if ch in pal:
                im.putpixel((3 + xx, yy), pal[ch])
    return im


def foot_gem():
    """Bottom-centre footer piece (drawn as a top piece then flipped), 12 x 10."""
    w = 12
    im = img(w, WM)
    for x in range(w):
        for r, c in enumerate(BAND):
            im.putpixel((x, r), c)
        for r in range(len(BAND), WM):
            im.putpixel((x, r), FILL)
    for yy in range(0, 8):
        for xx in range(1, 11):
            if abs(xx - 5.5) + abs(yy - 3.5) <= 4.5:
                im.putpixel((xx, yy), G if yy < 4 else g)
    gem(im, 5, 3, 3, M, m, C("ffffff"))
    return im.transpose(Image.Transpose.FLIP_TOP_BOTTOM)

# ---------------- card (9-slice, margin 6, tile 6) ----------------
CM, CT = 6, 6
CBAND = [C("2a170a", 200), C("f2c14e", 220), C("a8701e", 140)]


def card_edge(variant):
    im = img(CT, CM)
    for x in range(CT):
        for r, c in enumerate(CBAND):
            im.putpixel((x, r), c)
        for r in range(len(CBAND), CM):
            im.putpixel((x, r), CFILL)
    if variant == 1:
        im.putpixel((2, 1), C("ffffff"))
        im.putpixel((3, 1), C("ffffff"))
    elif variant == 2:
        im.putpixel((3, 2), C("fff1b8", 170))
    return im


def card_corner():
    im = img(CM, CM)
    for yy in range(CM):
        for xx in range(CM):
            if xx + yy < 2:
                continue
            if xx + yy == 2:
                im.putpixel((xx, yy), CBAND[0])
                continue
            d = min(xx, yy)
            im.putpixel((xx, yy), CBAND[d] if d < len(CBAND) else CFILL)
    # silver stud
    for (xx, yy, c) in [(2, 2, G), (3, 2, g), (2, 3, g), (3, 3, O)]:
        im.putpixel((xx, yy), c)
    return im

# ---------------- header banner (3-slice, h 14) ----------------
BH, BT, BC = 14, 8, 9


def ban_col(r):
    if r == 0 or r == BH - 1:
        return O
    if r == 1:
        return R
    if r == BH - 2:
        return S
    t = (r - 2) / (BH - 5)
    a = C("7a4a1e", 235)
    b = C("4e2c10", 240)
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(4))


def banner_mid(variant):
    im = img(BT, BH)
    for x in range(BT):
        for r in range(BH):
            im.putpixel((x, r), ban_col(r))
    # stitches: dashed light line under the rim and above the bottom
    for x in range(BT):
        on = ((x + variant * 2) // 2) % 2 == 0
        if on:
            im.putpixel((x, 3), C("f2c14e", 170))
            im.putpixel((x, BH - 4), C("f2c14e", 130))
    return im


def banner_cap():
    """Left cap: swallow-tail ribbon end with a gold stud."""
    im = img(BC, BH)
    mid = (BH - 1) / 2
    for r in range(BH):
        notch = int(round(3 - abs(r - mid) * 3 / mid))  # V notch, deepest in the middle
        for x in range(BC):
            if x < notch:
                continue
            c = ban_col(r)
            if x == notch:
                c = O
            elif x == notch + 1 and 0 < r < BH - 1:
                c = R
            im.putpixel((x, r), c)
    for (xx, yy, c) in [(5, 5, O), (6, 5, O), (4, 6, O), (5, 6, W), (6, 6, Y), (7, 6, O),
                        (4, 7, O), (5, 7, Y), (6, 7, y), (7, 7, O), (5, 8, O), (6, 8, O)]:
        im.putpixel((xx, yy), c)
    return im

# ---------------- bar frame (3-slice, h 10, hollow middle) ----------------
RH, RT, RC = 10, 8, 5


def bar_mid(variant):
    im = img(RT, RH)
    for x in range(RT):
        for r, c in [(0, O), (1, G), (2, g), (RH - 3, g), (RH - 2, G), (RH - 1, O)]:
            im.putpixel((x, r), c)
    if variant == 1:   # segment tick (the tutorial's "dividers" on bars)
        for r in range(3, RH - 3):
            im.putpixel((4, r), C("2a170a", 110))
        im.putpixel((4, 2), O)
        im.putpixel((4, RH - 3), O)
    return im


def bar_cap():
    im = img(RC, RH)
    for r in range(RH):
        for x in range(RC):
            edge_round = (r in (0, RH - 1) and x < 2) or (r in (1, RH - 2) and x < 1)
            if edge_round:
                continue
            if x == 0 or (r in (0, RH - 1)) or (x == 1 and r in (1, RH - 2)) or (x == 2 and r in (0, RH - 1)):
                c = O
            elif x <= 2:
                c = G if r < RH / 2 else g
            elif r in (0, RH - 1):
                c = O
            elif r in (1, RH - 2):
                c = G
            elif r in (2, RH - 3):
                c = g
            else:
                c = T
            im.putpixel((x, r), c)
    for (xx, yy, c) in [(1, 4, W), (2, 4, Y), (1, 5, Y), (2, 5, y)]:
        im.putpixel((xx, yy), c)
    return im

# ---------------- divider (3-slice, h 7) ----------------
DH, DT, DC = 7, 8, 7


def div_mid(variant):
    im = img(DT, DH)
    for x in range(DT):
        im.putpixel((x, 3), C("fff1b8", 200))
        im.putpixel((x, 4), C("2a170a", 90))
    if variant == 1:
        im.putpixel((4, 2), C("f2c14e", 200))
        im.putpixel((4, 3), C("ffffff"))
    return im


def div_cap():
    im = img(DC, DH)
    for x in range(DC):
        a = int(40 + 160 * x / (DC - 1))
        im.putpixel((x, 3), C("fff1b8", a))
        im.putpixel((x, 4), C("2a170a", a // 2))
    return im


def div_center():
    im = img(DH + 4, DH)
    for x in range(DH + 4):
        im.putpixel((x, 3), C("fff1b8", 200))
        im.putpixel((x, 4), C("2a170a", 90))
    gem(im, (DH + 4) // 2, 3, 3, S, B, C("ffffff"))
    return im

# ---------------- pack ----------------


def main():
    pieces = {}
    tl = win_corner()
    pieces["win.c"] = [tl, rot(tl, 1), rot(tl, 2), rot(tl, 3)]   # tl, tr, br, bl
    edges = [win_edge(v) for v in range(4)]
    pieces["win.t"] = edges
    pieces["win.r"] = [rot(e, 1) for e in edges]
    pieces["win.b"] = [rot(e, 2) for e in edges]
    pieces["win.l"] = [rot(e, 3) for e in edges]
    pieces["win.crest"] = [crest()]
    pieces["win.foot"] = [foot_gem()]
    cc = card_corner()
    pieces["card.c"] = [cc, rot(cc, 1), rot(cc, 2), rot(cc, 3)]
    ce = [card_edge(v) for v in range(3)]
    pieces["card.t"] = ce
    pieces["card.r"] = [rot(e, 1) for e in ce]
    pieces["card.b"] = [rot(e, 2) for e in ce]
    pieces["card.l"] = [rot(e, 3) for e in ce]
    bc = banner_cap()
    pieces["ban.cap"] = [bc, bc.transpose(Image.Transpose.FLIP_LEFT_RIGHT)]
    pieces["ban.mid"] = [banner_mid(v) for v in range(2)]
    rc = bar_cap()
    pieces["bar.cap"] = [rc, rc.transpose(Image.Transpose.FLIP_LEFT_RIGHT)]
    pieces["bar.mid"] = [bar_mid(v) for v in range(2)]
    dc = div_cap()
    pieces["div.cap"] = [dc, dc.transpose(Image.Transpose.FLIP_LEFT_RIGHT)]
    pieces["div.mid"] = [div_mid(v) for v in range(2)]
    pieces["div.center"] = [div_center()]

    # shelf packing, 1px gap
    W_ATLAS = 128
    x = y0 = 0
    shelf = 0
    regions = {}
    placed = []
    for name, lst in pieces.items():
        regions[name] = []
        for p in lst:
            if x + p.width > W_ATLAS:
                x = 0
                y0 += shelf + 1
                shelf = 0
            placed.append((p, x, y0))
            regions[name].append([x, y0, p.width, p.height])
            x += p.width + 1
            shelf = max(shelf, p.height)
    atlas = img(W_ATLAS, y0 + shelf)
    for p, px, py in placed:
        atlas.paste(p, (px, py))
    out = os.path.join(ROOT, "assets/art/ui")
    os.makedirs(out, exist_ok=True)
    atlas.save(os.path.join(out, "frames.png"))
    big = atlas.resize((atlas.width * 4, atlas.height * 4), Image.NEAREST)
    big.save("/tmp/frames_x4.png")

    lines = ["## Generated by tools/draw_frames.py: regions of assets/art/ui/frames.png.",
             "## Do not edit by hand.", "class_name FrameData", "", "const R := {"]
    for k, v in regions.items():
        lines.append('\t"%s": [%s],' % (k, ", ".join("Rect2(%d, %d, %d, %d)" % tuple(r) for r in v)))
    lines.append("}")
    lines.append("")
    with open(os.path.join(ROOT, "scripts/frame_data.gd"), "w") as f:
        f.write("\n".join(lines))
    print("atlas", atlas.size)


if __name__ == "__main__":
    main()
