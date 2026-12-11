#!/usr/bin/env python3
"""Paints assets/sprites/village.png from the LAYOUT in scripts/hub.gd.

Original art in a rich 16x16 tileset style: textured grass, cobbled earth paths,
a stone cliff with a waterfall into a pond, dense pine/oak forest, timbered
buildings, lanterns, mushrooms and flowers, with purple-tinted shadows.
Anything that moves (water shimmer, waterfall, lantern glow, forge fire,
birds) is drawn live by hub.gd on top of this picture.

    python3 tools/paint_village.py            # writes assets/sprites/village.png
    python3 tools/paint_village.py --x2 out.png  # also a 2x preview
"""
import math
import random
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
TS = 16

# ---------------------------------------------------------------- palette
def hx(s):
    s = s.lstrip("#")
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32)

G = [hx(c) for c in ("#22451f", "#2f5f26", "#3f7a2c", "#4f9332", "#63ab3a", "#86c94a")]
E = [hx(c) for c in ("#4e2a16", "#74401f", "#9c5a2a", "#c07a36", "#d99a4e", "#efc276")]
S = [hx(c) for c in ("#232235", "#3a3850", "#55536e", "#77758f", "#9a98ae", "#c4c2d2")]
W = [hx(c) for c in ("#132e66", "#1b4f99", "#2477c4", "#36a3e0", "#6fd3f2", "#d2f6ff")]
D = [hx(c) for c in ("#2a170f", "#4a2a18", "#6e4124", "#965c32", "#bd7f45")]
FOREST = hx("#17301c")
OUT = hx("#14131f")          # outline
SHADOW = hx("#2a1d4f")       # purple shadow tint
GLOW = hx("#ffd36a")

# ---------------------------------------------------------------- layout
def read_layout():
    src = (ROOT / "scripts/hub.gd").read_text()
    block = src[src.index("const LAYOUT"):src.index("]", src.index("const LAYOUT"))]
    rows = re.findall(r'"([^"]+)"', block)
    return [r[:32] for r in rows]

L = read_layout()
MH, MW = len(L), 32
H, Wd = MH * TS, MW * TS

def tile(x, y):
    if x < 0 or y < 0 or x >= MW or y >= MH:
        return "T"
    return L[y][x]

rng = random.Random(96)
img = np.zeros((H, Wd, 3), dtype=np.float32)
# motion mask for the hub shader: R = how far a leaf pixel sways (0 trunk .. 1 crown top),
# G = the tree's own wind phase, B = water (255 waterfall, 128 pond)
mot = np.zeros((H, Wd, 4), dtype=np.uint8)
mot[..., 3] = 255
CUR = [None]          # (crown base y, crown height, phase) while a canopy is being painted
FX = {"lights": [], "petals": []}

# y-sorting (Yahya's top-down tricks sheet): tall objects are also cut out
# onto a "front" layer, one piece per object, each with its ground line
# (the tile row it stands on). The hub y-sorts them with the hero and NPCs,
# so the hero walks behind a tree, a lantern or the gate arch.
OBJ = [None]
OBJS = []
objmask = np.full((H, Wd), -1, dtype=np.int32)
WALK_SOLID = "TFSPArwcoDBKWLMYRU"   # same as SOLID in scripts/hub.gd

def obj_begin(row):
    OBJS.append(int(row) * 16 + 8)   # sort line: centre of the object's base tile row
    OBJ[0] = len(OBJS) - 1

def obj_end():
    OBJ[0] = None

# ---------------------------------------------------------------- helpers
def value_noise(h, w, cell, seed):
    r = np.random.RandomState(seed)
    gh, gw = h // cell + 2, w // cell + 2
    g = r.rand(gh, gw).astype(np.float32)
    ys = np.arange(h) / cell
    xs = np.arange(w) / cell
    y0 = ys.astype(int); x0 = xs.astype(int)
    fy = (ys - y0)[:, None]; fx = (xs - x0)[None, :]
    fy = fy * fy * (3 - 2 * fy); fx = fx * fx * (3 - 2 * fx)
    a = g[y0][:, x0]; b = g[y0][:, x0 + 1]; c = g[y0 + 1][:, x0]; d = g[y0 + 1][:, x0 + 1]
    return a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + c * (1 - fx) * fy + d * fx * fy

def blur(m, r):
    """Box blur (twice ~ gaussian) with edge padding."""
    for _ in range(2):
        p = np.pad(m, r, mode="edge")
        c = np.cumsum(np.cumsum(p, 0), 1)
        c = np.pad(c, ((1, 0), (1, 0)))
        k = 2 * r + 1
        m = (c[k:, k:] - c[:-k, k:] - c[k:, :-k] + c[:-k, :-k]) / (k * k)
    return m

def tile_mask(chars):
    m = np.zeros((H, Wd), dtype=np.float32)
    for y in range(MH):
        for x in range(MW):
            if tile(x, y) in chars:
                m[y * TS:(y + 1) * TS, x * TS:(x + 1) * TS] = 1
    return m

def put(x, y, c, a=1.0):
    x = int(x); y = int(y)
    if 0 <= x < Wd and 0 <= y < H:
        img[y, x] = img[y, x] * (1 - a) + c * a
        if a > 0.5 and OBJ[0] is not None:
            objmask[y, x] = OBJ[0]
        if a > 0.5:
            cur = CUR[0]
            if cur is None:
                mot[y, x, 0] = 0; mot[y, x, 1] = 0
            else:
                w = min(1.0, max(0.0, (cur[0] - y) / cur[1]))
                mot[y, x, 0] = int(40 + 215 * w); mot[y, x, 1] = cur[2]

def rect(x, y, w, h, c, a=1.0):
    x0, y0 = max(0, int(x)), max(0, int(y))
    x1, y1 = min(Wd, int(x + w)), min(H, int(y + h))
    if x1 > x0 and y1 > y0:
        img[y0:y1, x0:x1] = img[y0:y1, x0:x1] * (1 - a) + c * a
        if a > 0.5 and OBJ[0] is not None:
            objmask[y0:y1, x0:x1] = OBJ[0]
        if a > 0.5:
            mot[y0:y1, x0:x1, :2] = 0

def ellipse(cx, cy, rx, ry, c, a=1.0):
    for y in range(int(cy - ry - 1), int(cy + ry + 2)):
        for x in range(int(cx - rx - 1), int(cx + rx + 2)):
            if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1.0:
                put(x, y, c, a)

def shadow(cx, cy, rx, ry, a=0.45):
    keep = OBJ[0]
    OBJ[0] = None   # shadows lie on the ground: never in front of anyone
    ellipse(cx, cy, rx, ry, SHADOW, a)
    OBJ[0] = keep

def sprite(x0, y0, rows, pal):
    """Draw an ASCII sprite: each char is a palette key, '.' is clear."""
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch != "." and ch in pal:
                put(x0 + i, y0 + j, pal[ch])

def outline_blob(cells, col):
    """cells: set of (x,y) filled; draw outline pixels around it."""
    for (x, y) in list(cells):
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if (x + dx, y + dy) not in cells:
                put(x + dx, y + dy, col)

# ---------------------------------------------------------------- ground: grass
n1 = value_noise(H, Wd, 22, 1)
n2 = value_noise(H, Wd, 7, 2)
n3 = np.random.RandomState(3).rand(H, Wd).astype(np.float32)
v = n1 * 0.65 + n2 * 0.35 + (n3 - 0.5) * 0.22
idx = np.clip(((v - 0.18) / 0.64 * 4).astype(int), 0, 3) + 1   # G1..G4
pal = np.stack(G)
img[:] = pal[idx]
# Bayer-ish dither between bands
for y in range(H):
    for x in range(Wd):
        if (x + y) % 2 == 0 and n3[y, x] > 0.93:
            img[y, x] = G[min(5, idx[y, x] + 1)]

def tuft(x, y, dark, light):
    put(x, y, dark); put(x + 2, y, dark); put(x + 1, y + 1, dark)
    put(x, y - 1, light); put(x + 2, y - 1, light)
    put(x + 1, y, light)

grass_cells = [(x, y) for y in range(MH) for x in range(MW) if tile(x, y) in ".LBoDcw"]
for _ in range(900):
    tx, ty = rng.choice(grass_cells)
    px, py = tx * TS + rng.randint(1, 13), ty * TS + rng.randint(2, 14)
    tuft(px, py, G[2], G[5] if rng.random() < 0.4 else G[4])

# ---------------------------------------------------------------- forest floor
fm = tile_mask("T")
fmb = blur(fm, 5)
edge_noise = value_noise(H, Wd, 6, 4)
forest = (fmb + (edge_noise - 0.5) * 0.35) > 0.5
img[forest] = FOREST
dk = forest & (value_noise(H, Wd, 9, 5) > 0.55)
img[dk] = FOREST * 0.8

# ---------------------------------------------------------------- paths (cobbled earth)
pm = tile_mask(",Ar")
# extend the road a bit into the gate and keep the bottom open
pmb = blur(pm, 4)
path = (pmb + (value_noise(H, Wd, 5, 6) - 0.5) * 0.4) > 0.5
# cobbles: jittered grid of seeds, voronoi
seeds = []
cs = 6
pr = np.random.RandomState(7)
for gy in range(-1, H // cs + 2):
    for gx in range(-1, Wd // cs + 2):
        off = (gy % 2) * cs * 0.5
        seeds.append((gx * cs + off + pr.uniform(-2, 2), gy * cs + pr.uniform(-2, 2), pr.randint(0, 3)))
seeds = np.array(seeds, dtype=np.float32)
yy, xx = np.nonzero(path)
best = np.full(len(xx), 1e9, np.float32); second = np.full(len(xx), 1e9, np.float32)
bi = np.zeros(len(xx), int)
for k, (sx, sy, _) in enumerate(seeds):
    if sx < -10 or sy < -10:
        continue
    d = np.sqrt((xx - sx) ** 2 + ((yy - sy) * 1.15) ** 2)
    m = d < best
    second = np.where(m, best, np.minimum(second, d))
    bi = np.where(m, k, bi)
    best = np.where(m, d, best)
gap = second - best
dn = value_noise(H, Wd, 4, 8)
dn2 = value_noise(H, Wd, 13, 9)
for i in range(len(xx)):
    x, y = xx[i], yy[i]
    sx, sy, tone = seeds[bi[i]]; tone = int(tone)
    stone = (bi[i] * 7919) % 7 < 2
    if not stone or gap[i] < 0.9:
        # packed earth with fine grain, darker in worn patches
        q = dn[y, x] * 0.5 + dn2[y, x] * 0.5 + (n3[y, x] - 0.5) * 0.25
        img[y, x] = E[4] if q > 0.66 else (E[3] if q > 0.36 else E[2])
        if n3[y, x] > 0.965:
            img[y, x] = E[5]
        elif n3[y, x] < 0.03:
            img[y, x] = E[1]
    elif gap[i] < 1.6:
        img[y, x] = E[2]
    else:
        c = E[4] * 0.6 + S[4] * 0.4 if tone == 0 else E[4]
        if (x - sx) + (y - sy) < -1.5:
            c = E[5]
        elif (x - sx) + (y - sy) > 1.5:
            c = E[3]
        img[y, x] = c
# path rim: darker earth edge, then grass tufts hanging over it
rim = path & ~np.roll(path, 1, 0) | path & ~np.roll(path, -1, 0) | path & ~np.roll(path, 1, 1) | path & ~np.roll(path, -1, 1)
img[rim & ~forest] = E[1]
ys, xs = np.nonzero(rim)
for i in range(0, len(xs), 3):
    if rng.random() < 0.45 and not forest[ys[i], xs[i]]:
        tuft(xs[i] - 1, ys[i], G[2], G[4])

# ---------------------------------------------------------------- pond
wm = tile_mask("W")
wmb = blur(wm, 4)
water = wmb > 0.5
dist = blur(water.astype(np.float32), 3)
yy, xx = np.nonzero(water)
for i in range(len(xx)):
    x, y = xx[i], yy[i]
    d = dist[y, x]
    if d < 0.55:
        c = W[4]
    elif d < 0.75:
        c = W[3]
    elif d < 0.93:
        c = W[2]
    else:
        c = W[1]
    img[y, x] = c
# stone rim around the pond
ring = blur(water.astype(np.float32), 1) > 0.02
ring &= ~water
ys, xs = np.nonzero(ring)
for i in range(len(xs)):
    img[ys[i], xs[i]] = S[3] if (xs[i] // 3 + ys[i] // 2) % 3 else S[2]
# a few ripples and lily pads
for k in range(14):
    x = rng.randint(13 * TS + 4, 18 * TS - 8)
    y = rng.randint(4 * TS + 6, 7 * TS - 2)
    if water[y, x] and water[y, x + 4]:
        rect(x, y, rng.randint(3, 6), 1, W[4])
for (x, y) in ((13 * TS + 10, 6 * TS + 4), (17 * TS + 2, 5 * TS + 10)):
    ellipse(x, y, 3.5, 2.5, G[3]); put(x + 1, y - 1, W[2]); put(x + 2, y - 1, W[2]); put(x - 1, y - 1, G[5])
    put(x, y - 3, hx("#f39ac2")); put(x - 1, y - 3, hx("#ffd6ea")); put(x + 1, y - 3, hx("#ffd6ea"))

# ---------------------------------------------------------------- trees
def pine(cx, by, s, pal_shift=0):
    shadow(cx + 2, by + 1, 7 * s, 2.5 * s, 0.5)
    rect(cx - 1, by - 5 * s, 3, 5 * s, D[1]); rect(cx - 1, by - 5 * s, 1, 5 * s, D[2])
    cells = set()
    tiers = [(by - 5 * s, 8 * s), (by - 10 * s, 6.5 * s), (by - 15 * s, 5 * s), (by - 19 * s, 3 * s)]
    for (ty, hw) in tiers:
        hgt = 8 * s
        for j in range(int(hgt)):
            w = hw * (j + 1) / hgt
            for x in range(int(cx - w), int(cx + w) + 1):
                cells.add((x, int(ty - hgt + j + 1)))
    CUR[0] = (by - 3 * s, 18 * s, 1 + (int(cx * 7 + by * 13) % 254))
    outline_blob(cells, OUT * 0.6 + FOREST * 0.4)
    base = [G[0], G[1], G[2], G[3]]
    for (x, y) in cells:
        lx = (x - cx) / (8 * s)
        k = 2 if lx < -0.1 else (1 if lx < 0.35 else 0)
        if ((x * 7 + y * 13) % 11 == 0):
            k = min(3, k + 1)
        put(x, y, base[k + (1 if pal_shift else 0) if k + pal_shift < 4 else 3])
    # rim light on the left tips
    for (ty, hw) in tiers:
        put(cx - hw + 1, ty, G[4]); put(cx - hw + 2, ty - 1, G[4])
    CUR[0] = None

PAL = {
    "green": G,
    "autumn": [hx(c) for c in ("#5a2610", "#93401a", "#c8662a", "#ea9636", "#ffbe52", "#ffe08a")],
    "pink": [hx(c) for c in ("#6e3050", "#a8507c", "#d880aa", "#f0a8c8", "#ffcce2", "#fff0f6")],
    "teal": [hx(c) for c in ("#123232", "#1a4e50", "#28706c", "#389284", "#56b29e", "#86d4bc")],
    "deep": [hx(c) for c in ("#10291a", "#1a4226", "#265c34", "#367640", "#4a904c", "#6aae66")],
}

def oak(cx, by, s, light=False, pal=None, dots=None):
    P = pal or G
    shadow(cx + 2, by + 1, 8 * s, 2.5 * s, 0.5)
    rect(cx - 2, by - 7 * s, 4, 7 * s, D[1]); rect(cx - 2, by - 7 * s, 1, 7 * s, D[3])
    put(cx - 3, by - 1, D[1]); put(cx + 2, by - 1, D[1])
    blobs = [(cx, by - 13 * s, 8 * s), (cx - 6 * s, by - 9 * s, 6 * s), (cx + 6 * s, by - 9 * s, 6 * s),
             (cx - 3 * s, by - 18 * s, 5.5 * s), (cx + 4 * s, by - 17 * s, 5 * s)]
    cells = set()
    for (bx, byy, r) in blobs:
        for y in range(int(byy - r), int(byy + r) + 1):
            for x in range(int(bx - r), int(bx + r) + 1):
                if (x - bx) ** 2 + (y - byy) ** 2 <= r * r:
                    cells.add((x, y))
    CUR[0] = (by - 5 * s, 18 * s, 1 + (int(cx * 7 + by * 13) % 254))
    outline_blob(cells, OUT * 0.6 + FOREST * 0.4)
    top = by - 22 * s
    for (x, y) in cells:
        # light from upper-left
        l = -(x - cx) / (12 * s) - (y - (by - 13 * s)) / (12 * s)
        k = 1 if l < -0.2 else (2 if l < 0.25 else 3)
        if light:
            k = min(4, k + 1)
        if (x * 5 + y * 3) % 7 == 0:
            k = max(0, k - 1)
        put(x, y, P[k])
    for (bx, byy, r) in blobs:
        put(bx - r * 0.5, byy - r * 0.5, P[5]); put(bx - r * 0.5 + 1, byy - r * 0.5, P[5])
    if dots:
        col, n = dots
        cl = sorted(cells)
        rr = random.Random(int(cx * 31 + by))
        for _ in range(n):
            x, y = rr.choice(cl)
            if (x + 1, y) in cells and (x, y + 1) in cells:
                put(x, y, col); put(x + 1, y, col * 0.8); put(x, y + 1, col * 0.75)
                put(x, y, col * 0.6 + hx("#ffffff") * 0.4)
    CUR[0] = None
    return cells

def willow(cx, by):
    """Weeping willow: a round crown with curtains of leaves hanging to the ground."""
    shadow(cx + 2, by + 1, 11, 3, 0.5)
    rect(cx - 2, by - 12, 4, 12, D[1]); rect(cx - 2, by - 12, 1, 12, D[3]); put(cx - 3, by - 1, D[1]); put(cx + 2, by - 1, D[1])
    CUR[0] = (by + 24, 20, 1 + (int(cx * 7 + by * 13) % 254))
    rr = random.Random(int(cx * 7 + by))
    cells = set()
    for y in range(int(by - 24), int(by - 9)):
        for x in range(int(cx - 11), int(cx + 12)):
            if ((x + 0.5 - cx) / 10.5) ** 2 + ((y + 0.5 - (by - 16)) / 7.5) ** 2 <= 1.0:
                cells.add((x, y))
    hang = {}
    for x in range(int(cx - 11), int(cx + 12)):
        if abs(x - cx) > 10:
            continue
        # strands are longer at the sides, a gap in the middle shows the trunk
        ln = 6 + int(abs(x - cx) * 0.6) + rr.randint(0, 3)
        if abs(x - cx) <= 2:
            ln = 2
        top = by - 10
        hang[x] = top + ln
        for y in range(top, top + ln):
            cells.add((x, y))
    outline_blob(cells, OUT * 0.55 + FOREST * 0.45)
    for (x, y) in cells:
        if y < by - 10:
            l = -(x - cx) / 11 - (y - (by - 16)) / 8
            k = 2 if l < -0.3 else (3 if l < 0.35 else 4)
        else:
            stripe = (x * 5) % 3
            k = 1 if stripe == 0 else (2 if stripe == 1 else 3)
            if y >= hang.get(x, 0) - 1:
                k = max(1, k - 1)
        put(x, y, G[k])
    # leaf highlights and a few drooping tips
    for i in range(14):
        x = cx + rr.randint(-9, 9); y = by - 21 + rr.randint(0, 9)
        if (x, y) in cells:
            put(x, y, G[5])
    for x, end in hang.items():
        if (x * 3) % 4 == 0:
            put(x, end - 3, G[4])
    CUR[0] = None

def rock_cluster(x, y):
    shadow(x + 9, y + 14, 11, 3, 0.45)
    for (bx2, by2, rx, ry) in ((x + 4, y + 10, 5, 4), (x + 13, y + 11, 4, 3.5), (x + 9, y + 6, 6.5, 6)):
        ellipse(bx2, by2, rx + 1, ry + 1, S[0])
        ellipse(bx2, by2, rx, ry, S[2]); ellipse(bx2 - 1, by2 - 1, rx - 1.5, ry - 1.5, S[3]); ellipse(bx2 - 2, by2 - 2, rx * 0.4, ry * 0.35, S[4])
        put(bx2 + 1, by2 - 1, S[1]); put(bx2 + 1, by2, S[1])
    rect(x + 6, y + 1, 5, 2, G[3]); put(x + 7, y, G[4]); put(x + 11, y + 2, G[2])
    for k in range(3):
        fx_, fy_ = x + 1 + k * 7, y + 14
        put(fx_, fy_, G[2]); put(fx_ + 1, fy_ - 1, G[4]); put(fx_ - 1, fy_ - 1, G[3]); put(fx_, fy_ - 2, G[4])

def stump(x, y):
    shadow(x + 8, y + 13, 7, 2.5)
    rect(x + 3, y + 6, 10, 7, D[2]); rect(x + 3, y + 6, 2, 7, D[3]); rect(x + 11, y + 6, 2, 7, D[1])
    put(x + 2, y + 12, D[2]); put(x + 13, y + 12, D[1])
    ellipse(x + 8, y + 6, 5, 2.5, D[4]); ellipse(x + 8, y + 6, 3, 1.4, D[3]); put(x + 8, y + 6, D[2])
    put(x + 4, y + 9, G[3]); put(x + 5, y + 10, G[4])

def log(x, y):
    shadow(x + 9, y + 13, 10, 2.5)
    rect(x + 2, y + 6, 14, 6, D[2]); rect(x + 2, y + 6, 14, 1, D[4]); rect(x + 2, y + 11, 14, 1, D[0])
    for k in range(4, 15, 4):
        put(x + k, y + 8, D[1]); put(x + k + 1, y + 9, D[1])
    ellipse(x + 2, y + 9, 2, 3, D[3]); ellipse(x + 2, y + 9, 1, 1.5, D[0])
    put(x + 9, y + 5, G[4]); put(x + 10, y + 5, G[3]); put(x + 12, y + 6, G[3])

trees = []
for y in range(MH):
    for x in range(MW):
        if tile(x, y) == "T":
            # skip a few deep-forest tiles so it does not look like wallpaper
            open_near = any(tile(x + dx, y + dy) != "T" for dx in (-1, 0, 1) for dy in (-1, 0, 1, 2))
            if not open_near and rng.random() < 0.25:
                continue
            jx = rng.uniform(-3, 3); jy = rng.uniform(-2, 3)
            trees.append((y * TS + 14 + jy, x * TS + 8 + jx, rng.random()))
trees.sort()
for (by, cx, r) in trees:
    s = 0.85 + (r % 0.3)
    tx, ty = int(cx // TS), int(round((by - 14) / TS))
    # only trees the hero can stand behind (open ground just above or beside) get a cut-out
    reach = any(tile(tx + dx, ty + dy) not in WALK_SOLID for dx in (-1, 0, 1) for dy in (-2, -1, 0))
    if reach:
        obj_begin(ty)
    if r < 0.55:
        pine(int(cx), int(by), s, 1 if r < 0.2 else 0)
    else:
        q = (r * 977) % 1.0
        pal = PAL["autumn"] if q < 0.12 else (PAL["teal"] if q < 0.2 else (PAL["deep"] if q < 0.3 else None))
        oak(int(cx), int(by), s * 0.9, light=r > 0.85 and pal is None, pal=pal)
    obj_end()

# special trees, rock clusters, stumps and logs in the clearing (solid tiles Y, R, U)
YKIND = {(11, 2): "pink", (27, 2): "flower", (12, 6): "willow", (29, 12): "autumn", (2, 16): "fruit",
         (28, 16): "fruit", (8, 21): "autumn", (22, 21): "pink"}
deco = []
for y in range(MH):
    for x in range(MW):
        ch = tile(x, y)
        if ch in "YRU":
            deco.append((y, x, ch))
deco.sort()
for (y, x, ch) in deco:
    px_, py_ = x * TS, y * TS
    if ch == "Y":
        obj_begin(y)
        kind = YKIND.get((x, y), "green")
        petal = {"pink": "#f7a6c4", "flower": "#fff4e0", "autumn": "#f2862a", "fruit": "#9fd65a"}.get(kind)
        if petal:
            FX["petals"].append([px_ + 8, py_ + 14 - 13, 9, petal])
        if kind == "willow":
            willow(px_ + 8, py_ + 14)
        elif kind == "fruit":
            oak(px_ + 8, py_ + 14, 0.95, pal=PAL["green"], dots=(hx("#f2702a"), 9))
        elif kind == "flower":
            oak(px_ + 8, py_ + 14, 0.95, pal=PAL["green"], dots=(hx("#fff4e0"), 12))
        else:
            oak(px_ + 8, py_ + 14, 0.95, pal=PAL[kind])
    obj_end()
    if ch == "R":
        rock_cluster(px_, py_)
    elif ch == "U":
        (stump if (x + y) % 2 else log)(px_, py_)

# ---------------------------------------------------------------- cliff + waterfall
cx0, cx1 = 12 * TS, 19 * TS
cy0, cy1 = 2 * TS - 2, 4 * TS
# cliff face: stone blocks
for y in range(cy0 + 5, cy1):
    for x in range(cx0, cx1):
        bw = 9 if ((y - cy0) // 6) % 2 else 7
        off = ((y - cy0) // 6) * 4
        inx = (x + off) % bw; iny = (y - cy0 - 5) % 6
        c = S[2] if (x // bw + y // 6) % 3 else S[3]
        if inx == 0 or iny == 5:
            c = S[1]
        elif iny == 0 or inx == 1:
            c = S[4]
        put(x, y, c)
# moss streaks and dark base
for x in range(cx0, cx1):
    hgt = 6 + int(3 * math.sin(x * 0.7) + 2 * math.sin(x * 1.9))
    for y in range(cy0, cy0 + hgt):
        put(x, y, G[3] if y < cy0 + hgt - 2 else G[2])
    put(x, cy0 - 1, G[4])
    put(x, cy0 + hgt, G[1])
    if rng.random() < 0.25:
        for y in range(cy0 + hgt, cy0 + hgt + rng.randint(2, 6)):
            put(x, y, G[2])
    put(x, cy1 - 1, S[0]); put(x, cy1 - 2, S[1])
for y in range(cy0, cy1):
    put(cx0, y, OUT); put(cx1 - 1, y, OUT)
# waterfall
fx0, fx1 = 14 * TS + 4, 16 * TS + 4
for y in range(cy0 + 2, 4 * TS + 6):
    for x in range(fx0, fx1):
        k = (x * 3 + (y // 3) * 5) % 7
        c = W[4] if k == 0 else (W[3] if k < 3 else W[2])
        if x in (fx0, fx1 - 1):
            c = W[1]
        put(x, y, c)
# foam at the foot
for k in range(40):
    ellipse(rng.uniform(fx0 - 4, fx1 + 4), rng.uniform(4 * TS + 3, 4 * TS + 11), rng.uniform(1, 2.6), rng.uniform(1, 2), W[5] if k % 3 else W[4])

# ---------------------------------------------------------------- buildings
def shingles(x0, y0, w, h, cols, edge):
    """Scalloped roof tiles, light at the top of each row."""
    for y in range(y0, y0 + h):
        row = (y - y0) // 5
        iny = (y - y0) % 5
        for x in range(x0, x0 + w):
            inx = (x + row * 3) % 6
            c = cols[1]
            if iny == 4 or (iny == 3 and inx in (0, 5)):
                c = cols[0]
            elif iny == 0:
                c = cols[2]
            elif inx == 1 and iny == 1:
                c = cols[3]
            put(x, y, c)
    rect(x0, y0 + h, w, 2, edge)
    rect(x0, y0 - 1, w, 1, cols[3])

def stone_wall(x0, y0, w, h):
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            row = (y - y0) // 5
            bw = 8
            inx = (x + row * 4) % bw; iny = (y - y0) % 5
            c = S[3] if (x // bw + row) % 3 else S[2]
            if iny == 4 or inx == 0:
                c = S[1]
            elif iny == 0:
                c = S[4]
            put(x, y, c)

def timber_wall(x0, y0, w, h):
    rect(x0, y0, w, h, hx("#e8d6ae"))
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            if (x * 7 + y * 3) % 17 == 0:
                put(x, y, hx("#d6c08e"))
    for x in list(range(x0, x0 + w, 18)) + [x0 + w - 3]:
        rect(x, y0, 3, h, D[1]); rect(x, y0, 1, h, D[3])
    rect(x0, y0, w, 3, D[1]); rect(x0, y0 + h - 3, w, 3, D[1])

def window(x, y, w, h, lit=True):
    rect(x - 1, y - 1, w + 2, h + 2, D[0])
    rect(x, y, w, h, GLOW if lit else W[1])
    if lit:
        FX["lights"].append([int(x), int(y), int(w), int(h)])
    if lit:
        rect(x, y + h // 2, w, h - h // 2, hx("#f2a83a"))
    rect(x + w // 2, y, 1, h, D[1]); rect(x, y + h // 2, w, 1, D[1])
    rect(x - 2, y + h + 1, w + 4, 2, D[2])

def door(x, y, w, h):
    rect(x - 1, y - 1, w + 2, h + 1, D[0])
    rect(x, y, w, h, D[2])
    for i in range(x + 2, x + w, 4):
        rect(i, y, 1, h, D[1])
    put(x + w - 3, y + h // 2, GLOW)
    rect(x - 2, y + h, w + 4, 2, S[3])

# Forge (F: x3..10, y3..8) ------------------------------------------------
bx, by = 3 * TS, 3 * TS
shadow(bx + 66, by + 98, 70, 8, 0.4)
obj_begin(8)
# chimney (smoke spawns at 70,30)
rect(62, 26, 18, 34, S[1]); stone_wall(63, 27, 16, 32); rect(61, 24, 20, 4, S[0]); rect(61, 24, 20, 1, S[4])
shingles(bx - 4, by + 4, 136, 50, [hx("#4a1c1c"), hx("#7a2e24"), hx("#a8452f"), hx("#cf6a45")], hx("#2a1210"))
rect(62, 52, 18, 6, S[2])  # chimney base over roof
stone_wall(bx, by + 56, 128, 40)
rect(bx, by + 56, 128, 2, D[0])
# timber posts
for x in (bx, bx + 44, bx + 125):
    rect(x, by + 56, 3, 40, D[1]); rect(x, by + 56, 1, 40, D[3])
# forge opening (fire is animated at 59,118 by hub.gd): not on the front
# layer, or the cut-out would hide the live fire
OBJ[0] = None
rect(56, 108, 34, 36, OUT)
ellipse(73, 110, 17, 6, OUT)
rect(58, 110, 30, 34, hx("#24121a"))
ellipse(73, 111, 15, 5, hx("#24121a"))
rect(58, 134, 30, 10, hx("#5a1e12"))
rect(58, 140, 30, 4, hx("#8a3416"))
for x in range(56, 91, 4):
    rect(x, 104, 3, 3, S[4]); put(x, 107, S[2])
objmask[104:144, 54:92] = -1
OBJ[0] = len(OBJS) - 1
window(bx + 64, by + 64, 16, 12)
door(bx + 96, by + 66, 18, 30)
# hanging sign: anvil shape
rect(bx + 86, by + 60, 1, 6, D[0]); rect(bx + 82, by + 65, 12, 8, D[2]); rect(bx + 84, by + 67, 8, 2, S[1]); rect(bx + 86, by + 69, 4, 2, S[1])

obj_end()

# Shop (S: x20..27, y3..8) -----------------------------------------------
bx, by = 20 * TS, 3 * TS
shadow(bx + 66, by + 98, 70, 8, 0.4)
obj_begin(8)
shingles(bx - 4, by + 2, 136, 52, [hx("#1b2f63"), hx("#2c4f94"), hx("#3f71c0"), hx("#76a6e6")], hx("#101a3a"))
# dormer window on the roof
rect(bx + 54, by + 12, 22, 20, D[1]); window(bx + 59, by + 17, 12, 10)
rect(bx + 52, by + 9, 26, 4, hx("#2c4f94")); rect(bx + 52, by + 9, 26, 1, hx("#76a6e6"))
timber_wall(bx, by + 56, 128, 40)
# striped awning
for x in range(bx + 4, bx + 124):
    c = hx("#c8372d") if ((x - bx) // 6) % 2 == 0 else hx("#f4e7cf")
    for y in range(by + 56, by + 64):
        put(x, y, c * (0.82 if y > by + 61 else 1.0))
    if ((x - bx) % 6) in (2, 3):
        put(x, by + 64, c * 0.8)
window(bx + 10, by + 70, 30, 14)
door(bx + 54, by + 68, 18, 28)
window(bx + 86, by + 70, 22, 14)
# hanging potion sign
rect(bx + 78, by + 64, 1, 4, D[0]); rect(bx + 74, by + 67, 10, 10, D[2]); ellipse(bx + 79, by + 73, 3, 3, hx("#d8344a")); rect(bx + 78, by + 68, 2, 2, S[4])
# crates and a barrel beside the door
rect(bx + 112, by + 84, 12, 12, D[3]); rect(bx + 112, by + 84, 12, 1, D[4]); rect(bx + 117, by + 84, 1, 12, D[1]); rect(bx + 112, by + 89, 12, 1, D[1])
rect(bx + 40, by + 86, 10, 10, D[2]); rect(bx + 40, by + 88, 10, 1, S[2]); rect(bx + 40, by + 93, 10, 1, S[2])

obj_end()

# ---------------------------------------------------------------- farm (P)
fx, fy = 22 * TS, 13 * TS
rect(fx + 2, fy + 2, 92, 60, E[1])
for r in range(5):
    y = fy + 6 + r * 11
    rect(fx + 4, y, 88, 6, E[2]); rect(fx + 4, y, 88, 1, E[3]); rect(fx + 4, y + 5, 88, 1, E[0])
    for k in range(7):
        x = fx + 8 + k * 12
        if r < 2:      # cabbages
            ellipse(x, y + 2, 4, 3, G[3]); ellipse(x - 1, y + 1, 2, 1.5, G[5]); put(x + 2, y + 3, G[1])
        elif r < 4:    # carrots
            rect(x - 1, y + 2, 3, 3, hx("#ef7a2a")); put(x - 2, y, G[4]); put(x, y - 1, G[4]); put(x + 2, y, G[3]); put(x, y, G[3])
        else:          # pumpkins
            if k % 2 == 0:
                ellipse(x, y + 2, 4, 3, hx("#e0802a")); rect(x, y - 1, 1, 2, G[1]); put(x - 2, y + 1, hx("#f6b25a"))
# fence
for x in range(fx, fx + 96, 8):
    for y0 in (fy, fy + 60):
        rect(x, y0 - 3, 3, 8, D[1]); rect(x, y0 - 3, 1, 8, D[4])
for y0 in (fy, fy + 60):
    rect(fx, y0 - 1, 96, 2, D[2]); rect(fx, y0 - 1, 96, 1, D[4])
for x0 in (fx, fx + 93):
    rect(x0, fy, 2, 62, D[2]); rect(x0, fy, 1, 62, D[4])

obj_end()

# ---------------------------------------------------------------- props
def at(ch):
    return [(x * TS, y * TS) for y in range(MH) for x in range(MW) if tile(x, y) == ch]

for (x, y) in at("A"):          # anvil on a stump
    shadow(x + 9, y + 14, 8, 2.5)
    rect(x + 4, y + 9, 9, 6, D[2]); rect(x + 4, y + 9, 9, 1, D[4])
    rect(x + 2, y + 4, 13, 3, S[1]); rect(x + 2, y + 4, 13, 1, S[4]); rect(x + 13, y + 5, 3, 1, S[2])
    rect(x + 6, y + 7, 5, 2, S[0])
for (x, y) in at("r"):          # weapon rack
    obj_begin(y // TS)
    shadow(x + 8, y + 14, 8, 2.5)
    rect(x + 1, y + 2, 2, 13, D[1]); rect(x + 13, y + 2, 2, 13, D[1]); rect(x + 1, y + 5, 14, 2, D[3]); rect(x + 1, y + 11, 14, 2, D[2])
    for i, c in enumerate((S[4], S[3], S[4])):
        rect(x + 4 + i * 3, y - 2, 1, 13, c); rect(x + 3 + i * 3, y + 8, 3, 1, hx("#c89a3a"))
obj_end()
for (x, y) in at("w"):          # woodpile
    shadow(x + 8, y + 14, 8, 2)
    for j in range(3):
        for i in range(3 - (j == 2)):
            ellipse(x + 3 + i * 5 + j * 2, y + 12 - j * 4, 2.6, 2.4, D[3]); put(x + 3 + i * 5 + j * 2, y + 12 - j * 4, D[1])
for (x, y) in at("c"):          # ore cart
    shadow(x + 9, y + 14, 10, 2.5)
    rect(x, y + 4, 17, 7, D[2]); rect(x, y + 4, 17, 1, D[4]); rect(x + 17, y + 6, 5, 1, D[1])
    for i in range(4):
        ellipse(x + 3 + i * 4, y + 3, 2.2, 2, S[3] if i % 2 else hx("#6fb7d8"))
    ellipse(x + 4, y + 12, 3, 3, D[0]); put(x + 4, y + 12, S[3]); ellipse(x + 13, y + 12, 3, 3, D[0]); put(x + 13, y + 12, S[3])
for (x, y) in at("o"):          # mossy boulder
    shadow(x + 9, y + 14, 8, 2.5)
    ellipse(x + 8, y + 10, 7, 5.5, S[1]); ellipse(x + 7, y + 9, 6, 4.5, S[3]); ellipse(x + 6, y + 8, 3, 2, S[4])
    rect(x + 3, y + 5, 7, 2, G[3]); put(x + 4, y + 4, G[4])
for (x, y) in at("D"):          # training dummy
    obj_begin(y // TS)
    shadow(x + 8, y + 15, 7, 2)
    rect(x + 7, y + 2, 2, 14, D[2]); rect(x + 2, y + 6, 12, 2, D[2])
    ellipse(x + 8, y + 8, 4.5, 5.5, hx("#d9b45a")); ellipse(x + 8, y + 8, 2.5, 2.5, hx("#c8372d")); put(x + 8, y + 8, hx("#f4e7cf"))
    ellipse(x + 8, y + 1, 3, 3, hx("#e8c878")); put(x + 7, y, D[1]); put(x + 9, y, D[1])
obj_end()
for (x, y) in at("B"):          # road board
    obj_begin(y // TS)
    shadow(x + 8, y + 15, 8, 2)
    rect(x + 2, y + 4, 2, 12, D[1]); rect(x + 12, y + 4, 2, 12, D[1])
    rect(x, y - 2, 16, 10, D[2]); rect(x, y - 2, 16, 1, D[4]); rect(x + 1, y - 1, 14, 8, D[3])
    rect(x + 2, y, 5, 6, hx("#f4e7cf")); rect(x + 8, y + 1, 6, 4, hx("#efd9a0")); put(x + 4, y, hx("#c8372d")); put(x + 10, y + 1, hx("#c8372d"))
obj_end()
for (x, y) in at("L"):          # lantern post (glow is live in hub.gd)
    obj_begin(y // TS)
    shadow(x + 8, y + 15, 5, 1.5)
    rect(x + 7, y - 6, 2, 21, D[0]); rect(x + 7, y - 6, 1, 21, D[2]); rect(x + 5, y + 13, 6, 2, S[2])
    rect(x + 8, y - 7, 5, 1, D[0]); rect(x + 10, y - 6, 4, 6, D[0]); rect(x + 11, y - 5, 2, 4, GLOW)

obj_end()
# market stalls (M, two tiles wide each)
STALLS = [
    (hx("#c8372d"), hx("#f4e7cf"), "fruit"),
    (hx("#7a3fb0"), hx("#efe0c0"), "potions"),
    (hx("#2c5fb0"), hx("#e8eef8"), "arms"),
    (hx("#3f8a3a"), hx("#f2c14e"), "bread"),
]
stall_i = 0
for y in range(MH):
    x = 0
    while x < MW:
        if tile(x, y) == "M" and tile(x + 1, y) == "M":
            sx, sy = x * TS, y * TS
            c1, c2, goods = STALLS[stall_i % len(STALLS)]
            stall_i += 1
            shadow(sx + 17, sy + 15, 17, 3, 0.45)
            obj_begin(y)
            # back posts
            rect(sx + 2, sy - 10, 2, 22, D[1]); rect(sx + 28, sy - 10, 2, 22, D[1])
            # back shelf with goods
            rect(sx + 3, sy - 4, 26, 3, D[2]); rect(sx + 3, sy - 4, 26, 1, D[4])
            # counter: top and front
            rect(sx + 1, sy + 2, 30, 4, D[3]); rect(sx + 1, sy + 2, 30, 1, D[4])
            rect(sx + 1, sy + 6, 30, 8, D[2])
            for px_ in range(sx + 3, sx + 31, 5):
                rect(px_, sy + 6, 1, 8, D[1])
            rect(sx + 1, sy + 13, 30, 1, D[0])
            # goods
            for k in range(6):
                gx = sx + 3 + k * 5
                if goods == "fruit":
                    col = [hx("#e8484a"), hx("#7cc443"), hx("#f29a2e")][k % 3]
                    ellipse(gx + 2, sy + 2, 2.2, 1.8, col); put(gx + 1, sy + 1, hx("#ffffff"))
                    ellipse(gx + 2, sy - 5, 1.8, 1.5, [hx("#f2c14e"), hx("#e8484a"), hx("#9a5ad8")][k % 3])
                elif goods == "potions":
                    col = [hx("#e8484a"), hx("#4fa3ff"), hx("#7cc443"), hx("#c98cf2")][k % 4]
                    rect(gx + 1, sy, 3, 3, col); put(gx + 2, sy - 1, S[4]); put(gx + 1, sy, hx("#ffffff"))
                    rect(gx + 1, sy - 7, 2, 3, [hx("#f2c14e"), hx("#4fa3ff")][k % 2]); put(gx + 1, sy - 8, D[3])
                elif goods == "arms":
                    if k % 2 == 0:
                        rect(gx + 2, sy - 9, 1, 8, S[4]); rect(gx + 1, sy - 2, 3, 1, hx("#c89a3a"))
                    else:
                        ellipse(gx + 2, sy - 5, 2.5, 3, S[3]); put(gx + 2, sy - 5, hx("#c8372d"))
                    rect(gx, sy + 2, 4, 1, S[3])
                else:
                    ellipse(gx + 2, sy + 2, 2.4, 1.6, hx("#d9a45a")); put(gx + 1, sy + 1, hx("#f2d08a"))
                    rect(gx, sy - 6, 4, 3, [hx("#c8372d"), hx("#2c5fb0"), hx("#f2c14e")][k % 3])
            # front posts
            rect(sx, sy - 12, 2, 26, D[1]); rect(sx, sy - 12, 1, 26, D[3])
            rect(sx + 30, sy - 12, 2, 26, D[1]); rect(sx + 30, sy - 12, 1, 26, D[3])
            # striped canopy with a scalloped edge
            for cy in range(sy - 22, sy - 11):
                k = cy - (sy - 22)
                inset = max(0, 4 - k // 2)
                for cx in range(sx - 2 + inset, sx + 34 - inset):
                    c = c1 if ((cx - sx + 40) // 4) % 2 == 0 else c2
                    put(cx, cy, c * (0.78 if k < 3 else 1.0))
            for cx in range(sx - 2, sx + 34):
                c = c1 if ((cx - sx + 40) // 4) % 2 == 0 else c2
                if (cx - sx + 40) % 4 in (1, 2):
                    put(cx, sy - 11, c * 0.85)
            rect(sx - 2, sy - 23, 36, 1, OUT)
            x += 2
        else:
            x += 1

obj_end()
# gate arch over the south road (around row 22)
gx0, gx1, gy = 12 * TS + 6, 17 * TS + 8, 22 * TS
obj_begin(22)
for x0 in (gx0, gx1):
    shadow(x0 + 2, gy + 14, 5, 2)
    rect(x0 - 2, gy - 18, 6, 32, D[1]); rect(x0 - 2, gy - 18, 2, 32, D[3]); rect(x0 - 3, gy + 10, 8, 4, S[2])
rect(gx0 - 6, gy - 22, gx1 - gx0 + 14, 5, D[2]); rect(gx0 - 6, gy - 22, gx1 - gx0 + 14, 1, D[4]); rect(gx0 - 6, gy - 18, gx1 - gx0 + 14, 1, D[0])
# crown banner hanging from the arch
bxm = (gx0 + gx1) // 2
rect(bxm - 5, gy - 17, 11, 12, hx("#2c4f94")); put(bxm - 5, gy - 5, hx("#2c4f94")); put(bxm + 5, gy - 5, hx("#2c4f94"))
rect(bxm - 3, gy - 13, 7, 3, hx("#f2c14e")); put(bxm - 3, gy - 14, hx("#f2c14e")); put(bxm, gy - 15, hx("#f2c14e")); put(bxm + 3, gy - 14, hx("#f2c14e"))

obj_end()

# ---------------------------------------------------------------- decorations on grass
def flower(x, y, c):
    put(x, y, c); put(x - 1, y, c * 0.8); put(x + 1, y, c * 0.8); put(x, y - 1, c * 0.9); put(x, y + 1, G[1]); put(x, y, hx("#ffe9a0"))

def mushroom(x, y, cap):
    put(x, y, hx("#efe2c8")); put(x, y - 1, hx("#efe2c8"))
    rect(x - 2, y - 3, 5, 2, cap); put(x - 1, y - 4, cap); put(x, y - 4, cap); put(x + 1, y - 4, cap)
    put(x - 1, y - 3, hx("#ffffff")); put(x + 1, y - 2, hx("#ffffff"))

def bush(x, y):
    shadow(x + 1, y + 2, 6, 2)
    for (bx2, by2, r) in ((x - 3, y - 2, 3.5), (x + 3, y - 2, 3.5), (x, y - 4, 4)):
        ellipse(bx2, by2, r, r, G[2])
    ellipse(x - 1, y - 5, 2, 1.5, G[4]); ellipse(x + 3, y - 3, 1.5, 1, G[3])
    if rng.random() < 0.5:
        put(x - 2, y - 3, hx("#e8484a")); put(x + 2, y - 4, hx("#e8484a"))

free = [(x, y) for y in range(MH) for x in range(MW) if tile(x, y) == "."]
edge = [c for c in free if any(tile(c[0] + dx, c[1] + dy) == "T" for dx in (-1, 0, 1) for dy in (-1, 0, 1))]
FLOWERS = [hx("#f06a8e"), hx("#ffd24a"), hx("#ffffff"), hx("#8fb6ff"), hx("#c98cf2")]
for _ in range(110):
    tx, ty = rng.choice(free)
    flower(tx * TS + rng.randint(2, 13), ty * TS + rng.randint(3, 13), rng.choice(FLOWERS))
for _ in range(22):
    tx, ty = rng.choice(edge)
    mushroom(tx * TS + rng.randint(3, 12), ty * TS + rng.randint(6, 13), rng.choice([hx("#d8344a"), hx("#9a5ad8")]))
for _ in range(16):
    tx, ty = rng.choice(edge)
    bush(tx * TS + rng.randint(5, 10), ty * TS + rng.randint(9, 13))
for _ in range(20):
    tx, ty = rng.choice(free)
    x, y = tx * TS + rng.randint(2, 13), ty * TS + rng.randint(4, 13)
    put(x, y, S[3]); put(x + 1, y, S[2]); put(x, y - 1, S[4])

# small details: flowering bushes, ferns, lavender, pebbles, leaf piles,
# sticks, fallen branches, tiny mushrooms, short fence posts
def flower_bush(x, y, fc):
    shadow(x + 1, y + 2, 6, 2)
    for (bx2, by2, r) in ((x - 3, y - 2, 3.5), (x + 3, y - 2, 3.5), (x, y - 4, 4)):
        ellipse(bx2, by2, r, r, G[2])
    ellipse(x - 1, y - 5, 2, 1.5, G[4])
    for (dx, dy) in ((-3, -3), (1, -6), (3, -2), (-1, -1), (4, -5)):
        put(x + dx, y + dy, fc); put(x + dx, y + dy - 1, fc * 0.7 + hx("#ffffff") * 0.3)

def fern(x, y):
    for k in range(-3, 4):
        for j in range(4 - abs(k) // 2):
            put(x + k + (k > 0) * j // 2 - (k < 0) * j // 2, y - j, G[3] if j < 2 else G[4])
    put(x, y - 4, G[5])

def lavender(x, y):
    for k in (-2, 0, 2):
        rect(x + k, y - 3, 1, 3, G[2])
        put(x + k, y - 4, hx("#8a6ad8")); put(x + k, y - 5, hx("#a68cf0")); put(x + k, y - 6, hx("#c2b0ff"))

def pebbles(x, y):
    for (dx, dy) in ((0, 0), (3, 1), (1, 3), (5, -1)):
        put(x + dx, y + dy, S[3]); put(x + dx + 1, y + dy, S[2]); put(x + dx, y + dy - 1, S[4])

def leaf_pile(x, y):
    for k in range(10):
        a = k * 0.63
        put(x + int(math.cos(a) * (k % 4)), y + int(math.sin(a) * (k % 3)), [hx("#c8662a"), hx("#ea9636"), hx("#93401a")][k % 3])
    put(x, y, hx("#ffbe52"))

def sticks(x, y):
    for k in range(5):
        put(x + k, y + k // 2, D[3]); put(x + 4 - k, y + k // 2, D[2])
    put(x + 2, y - 1, D[4])

def branch(x, y):
    for k in range(8):
        put(x + k, y + (k // 3), D[2])
    put(x + 3, y - 1, D[2]); put(x + 4, y - 2, D[3]); put(x + 6, y + 3, D[2]); put(x + 5, y - 1, G[3])

def tiny_mush(x, y):
    for (dx, c) in ((0, hx("#e05a2a")), (3, hx("#c08a5a")), (5, hx("#e05a2a"))):
        put(x + dx, y, hx("#efe2c8")); put(x + dx - 1, y - 1, c); put(x + dx, y - 1, c); put(x + dx + 1, y - 1, c)

def post(x, y):
    shadow(x + 1, y + 1, 2.5, 1)
    rect(x, y - 6, 3, 7, D[2]); rect(x, y - 6, 1, 7, D[4]); put(x + 1, y - 7, D[3]); put(x - 1, y, G[3]); put(x + 3, y, G[4])

near_edge = [c for c in free if any(tile(c[0] + dx, c[1] + dy) in "TYR" for dx in (-1, 0, 1) for dy in (-1, 0, 1))]
SMALL = [(flower_bush, 14, near_edge), (fern, 26, near_edge), (lavender, 10, free), (pebbles, 16, free),
         (leaf_pile, 12, near_edge), (sticks, 8, near_edge), (branch, 8, near_edge), (tiny_mush, 14, near_edge)]
for fn, n, pool in SMALL:
    for _ in range(n):
        tx, ty = rng.choice(pool)
        x, y = tx * TS + rng.randint(3, 11), ty * TS + rng.randint(6, 13)
        if fn is flower_bush:
            fn(x, y, rng.choice([hx("#fff4e0"), hx("#f06a8e"), hx("#f29a2e"), hx("#ffd24a")]))
        else:
            fn(x, y)
# a few short fence posts where the clearing meets the forest
for (tx, ty) in [(3, 19), (4, 19), (26, 19), (27, 19), (29, 7), (29, 8)]:
    if tile(tx, ty) == ".":
        post(tx * TS + 6, ty * TS + 12)

# ---------------------------------------------------------------- final grade: purple-tinted shadows in the deep forest
vign = blur(fm, 10)
img = img * (1 - 0.25 * vign[..., None]) + SHADOW * 0.25 * vign[..., None]

out = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
dst = ROOT / "assets/sprites/village.png"
out.save(dst)

# front layer: every cut-out object's final pixels, plus its box and sort line
front = np.zeros((H, Wd, 4), dtype=np.uint8)
fin = np.clip(img, 0, 255).astype(np.uint8)
FX["front"] = []
for i, ground in enumerate(OBJS):
    m = objmask == i
    if not m.any():
        continue
    front[m, :3] = fin[m]
    front[m, 3] = 255
    ys, xs = np.nonzero(m)
    FX["front"].append([int(xs.min()), int(ys.min()), int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1), ground])
Image.fromarray(front, "RGBA").save(ROOT / "assets/sprites/village_front.png")

# motion mask (water) + light/petal sources for scripts/hub.gd
wm = tile_mask("W") > 0
blue = (img[..., 2] > img[..., 0] + 40) & (img[..., 2] > 90)
mot[wm & blue, 2] = 128
mot[cy0 + 2:4 * TS + 2, fx0 + 1:fx1 - 1, 2] = 255
mot[cy0 + 2:4 * TS + 2, fx0 + 1:fx1 - 1, :2] = 0
Image.fromarray(mot, "RGBA").save(ROOT / "assets/sprites/village_motion.png")
FX["fall"] = [fx0 + 1, cy0 + 2, fx1 - fx0 - 2, 4 * TS + 2 - (cy0 + 2)]
import json
# a script, not a .json file, so the Android/web exports always include it
(ROOT / "scripts/village_fx.gd").write_text(
    "## Generated by tools/paint_village.py: window lights, petal trees and the waterfall\n"
    "## of village.png, for the hub's light and motion effects. Do not edit by hand.\n"
    "class_name VillageFx\n\nconst DATA := " + json.dumps(FX) + "\n")
print("wrote", dst, out.size)
if "--x2" in sys.argv:
    p = sys.argv[sys.argv.index("--x2") + 1]
    out.resize((Wd * 2, H * 2), Image.NEAREST).save(p)
    print("preview", p)
