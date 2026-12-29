#!/usr/bin/env python3
"""Cut Yahya's "Select battle mode" page pictures for scripts/battle_modes.gd.

  python3 tools/cut_battle_modes.py OPEN.jpg LOCKED.jpg assets/art/modes

OPEN = the page with all four cards open, LOCKED = the same page with the two
event cards chained ("EVENT ENDED"). Both 2576x1449 and lined up.
Writes page.jpg (the whole page) and lock_boss.jpg / lock_civ.jpg (the chained
cards, laid over the page while an event is closed). The numbers painted in the
pictures (gold, gems, "NEXT BATTLE IN ...") are wiped: the game writes live ones.
The rectangles below are in the 2576x1449 picture; battle_modes.gd has the same.
"""
import sys
from PIL import Image

K = 0.75
LOCKS = {"boss": (1296, 340, 1892, 1304), "civ": (1918, 340, 2494, 1304)}
# (x0, y0, x1, y1): text wiped by blending the rows just above and below it
WIPE_OPEN = [(2012, 44, 2066, 84), (2306, 44, 2342, 84)]
WIPE_LOCK = [(1398, 979, 1794, 1016), (2011, 979, 2409, 1016)]

def wipe(im, r):
    x0, y0, x1, y1 = r
    px = im.load()
    for x in range(x0, x1):
        a, b = px[x, y0 - 1], px[x, y1]
        for y in range(y0, y1):
            t = (y - y0 + 1) / (y1 - y0 + 1)
            px[x, y] = tuple(int(a[i] * (1 - t) + b[i] * t) for i in range(3))

def small(im):
    return im.resize((round(im.width * K), round(im.height * K)), Image.LANCZOS)

def main():
    a = Image.open(sys.argv[1]).convert("RGB")
    b = Image.open(sys.argv[2]).convert("RGB")
    out = sys.argv[3].rstrip("/")
    assert a.size == b.size == (2576, 1449), "both pictures must be 2576x1449"
    for r in WIPE_OPEN:
        wipe(a, r)
    for r in WIPE_LOCK:
        wipe(b, r)
    small(a).save(out + "/page.jpg", quality=88)
    for k, r in LOCKS.items():
        small(b.crop(r)).save(out + "/lock_%s.jpg" % k, quality=90)

main()
