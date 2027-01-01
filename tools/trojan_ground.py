#!/usr/bin/env python3
"""Paints the ground of the Trojan Horse map (Yahya's Gemini picture, Jan 1 2027):
golden grass, dirt roads with wheel ruts, the round stone plaza, the stream.
The roads are the same curves as scripts/b3d/trojan_map.gd (ROADS): change both together.
  python3 tools/trojan_ground.py assets/3d/map/trojan/ground.jpg
"""
import sys
import numpy as np
from PIL import Image, ImageFilter

W, H, PX = 240.0, 128.0, 8.5          # metres covered, pixels a metre
w, h = int(W * PX), int(H * PX)
rng = np.random.default_rng(96)
xs = (np.arange(w) + .5) / PX - W / 2
zs = (np.arange(h) + .5) / PX - H / 2
X, Z = np.meshgrid(xs, zs)

def noise(cell, seed):
    r = np.random.default_rng(seed)
    a = r.random((int(H / cell) + 3, int(W / cell) + 3)).astype(np.float32)
    return np.asarray(Image.fromarray(a).resize((w, h), Image.BICUBIC))

def bez(p0, p1, p2, p3, n=60):
    t = np.linspace(0, 1, n)[:, None]
    p0, p1, p2, p3 = map(np.array, (p0, p1, p2, p3))
    return (1-t)**3*p0 + 3*(1-t)**2*t*p1 + 3*(1-t)*t*t*p2 + t**3*p3

ROADS = []
for m in (-1, 1):
    ROADS.append(np.array([[0, 0], [m * 90., 0]]))
    for n in (-1, 1):
        ROADS.append(bez((0, n * 36.), (m * 58., n * 36.), (m * 48., 0), (m * 74., 0)))
ROADS += [np.array([[0, 0], [0, -36.]]), np.array([[0, 0], [0, 36.]]), np.array([[0, -36.], [0, -64.]])]
RIVER = [np.array([[-9., 10], [-17, 17], [-24, 21], [-27, 28], [-33, 36], [-44, 44], [-56, 64]]),
         np.array([[9., 10], [17, 17], [24, 21], [27, 28], [33, 36], [44, 44], [56, 64]])]

def dist(line):
    d = np.full(X.shape, 1e9, np.float32)
    for a, b in zip(line[:-1], line[1:]):
        v = b - a
        L = max(1e-6, float(v @ v))
        t = np.clip(((X - a[0]) * v[0] + (Z - a[1]) * v[1]) / L, 0, 1)
        d = np.minimum(d, np.hypot(X - a[0] - t * v[0], Z - a[1] - t * v[1]))
    return d

def mix(a, b, k):
    return a + (np.array(b, np.float32) - a) * np.clip(k, 0, 1)[..., None]

def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

n1, n2, n3 = noise(9, 1), noise(2.2, 2), noise(.5, 3)
img = np.zeros((h, w, 3), np.float32) + np.array([212, 166, 66], np.float32)
img = mix(img, (232, 190, 92), step(.45, .8, n1))
img = mix(img, (184, 148, 62), step(.55, .9, 1 - n1) * .8)
img = mix(img, (196, 158, 70), step(.5, .75, n2) * .5)
img += ((n3 - .5) * 20)[..., None]
# short strokes of dry grass
st = rng.random((h, w)) ** 14
st = np.asarray(Image.fromarray((st * 255).astype(np.uint8)).filter(ImageFilter.BoxBlur((0))).resize((w, h)))
v = sum(np.roll(st, k, 0).astype(np.float32) for k in range(6)) / 255.
img = mix(img, (250, 214, 120), v * .5)

road = np.min([dist(r) for r in ROADS], 0)
wob = (n2 - .5) * 1.6
img = mix(img, (176, 134, 66), step(6.4, 4.6, road + wob) * .7)      # worn edge
img = mix(img, (222, 184, 130), step(4.9, 4.1, road + wob))
img = mix(img, (236, 204, 154), step(2.0, .3, road + wob * .5) * .6 * step(.3, .7, n2 * .6 + n1 * .4))
on = step(4.3, 3.8, road)
for r in (1.25,):
    img = mix(img, (184, 142, 94), np.exp(-((road - r) / .22) ** 2) * .75 * on)

riv = np.min([dist(r) for r in RIVER], 0)
img = mix(img, (150, 122, 74), step(3.6, 2.5, riv + wob * .6) * step(11, 14, np.hypot(X, Z)))
img = mix(img, (70, 132, 140), step(2.5, 2.0, riv + wob * .4) * step(12, 13, np.hypot(X, Z)))

# the plaza: rings of cut stone
R, A = np.hypot(X, Z), np.arctan2(Z, X)
ring = np.floor(R / 1.55)
cnt = np.maximum(6, np.round(ring * 6.0 + 5))
cell = np.floor((A / (2 * np.pi) + .5 + (ring % 2) * .5 / cnt) * cnt)
tone = (np.sin(ring * 91.7 + cell * 37.3) * 43758.5) % 1
ps = np.zeros_like(img) + np.array([196, 184, 160], np.float32)
ps = mix(ps, (168, 156, 134), tone)
ps += ((n3 - .5) * 16)[..., None]
fr = R / 1.55 - ring
fa = (A / (2 * np.pi) + .5 + (ring % 2) * .5 / cnt) * cnt - cell
arc = 2 * np.pi * np.maximum(R, .5) / cnt
seam = np.minimum(np.minimum(fr, 1 - fr) * 1.55, np.minimum(fa, 1 - fa) * arc)
ps = mix(ps, (112, 98, 78), step(.11, .04, seam))
img = mix(img, (140, 112, 70), step(14.6, 13.2, R) * .8)
k = step(13.3, 13.1, R)[..., None]
img = img * (1 - k) + ps * k

# the castles' yards
for m in (-1, 1):
    yd = step(.5, 0, np.maximum(88 - X * m, np.abs(Z) - 17))
    tile = np.minimum(np.abs(((X + 200) / 2.2) % 1 - .5), np.abs(((Z + 200) / 2.2) % 1 - .5))
    c = np.zeros_like(img) + np.array([206, 176, 130], np.float32) + ((n3 - .5) * 18)[..., None]
    c = mix(c, (150, 120, 84), step(.46, .5, np.maximum(np.abs(((X + 200) / 2.2) % 1 - .5), np.abs(((Z + 200) / 2.2) % 1 - .5))))
    img = img * (1 - yd[..., None]) + c * yd[..., None]

# the beach
b = step(-50, -57, Z + (n1 - .5) * 6)
img = mix(img, (236, 208, 152), b)

Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).save(sys.argv[1], quality=88)

# --- two small tiles for the walls and the wood (grey-brown, tinted in the game) ---
def tile(path, kind, n=256):
    r = np.random.default_rng(5)
    a = np.zeros((n, n), np.float32)
    yy, xx = np.mgrid[0:n, 0:n]
    small = r.random((33, 33)).astype(np.float32); small[-1] = small[0]; small[:, -1] = small[:, 0]
    soft = np.asarray(Image.fromarray(small).resize((n, n), Image.BICUBIC))
    if kind == "brick":
        row = yy // 32
        off = (row % 2) * 32
        col = ((xx + off) % n) // 64
        t = r.random((8, 4))
        a = .78 + .2 * t[row, col]
        fy = np.minimum(yy % 32, 31 - yy % 32); fx = np.minimum((xx + off) % 64, 63 - (xx + off) % 64)
        e = np.minimum(fx, fy)
        a = np.where(e < 2, .5, np.where(e < 4, a * .9, a)) + (soft - .5) * .14
    else:
        col = xx // 32
        t = r.random(8)
        a = .74 + .24 * t[col]
        line = np.asarray(Image.fromarray(r.random((8, 128)).astype(np.float32)).resize((n, n), Image.BICUBIC))
        a = a + (line - .5) * .22
        e = np.minimum(xx % 32, 31 - xx % 32)
        a = np.where(e < 1.5, .42, a)
        for c in range(8):           # nails
            for y in (18, 146):
                a[(yy - y) ** 2 + (xx - c * 32 - 16) ** 2 < 7] = .4
    a = np.clip(a, 0, 1) * 255
    Image.fromarray(a.astype(np.uint8)).save(path, quality=88)

d = sys.argv[1].rsplit("/", 1)[0]
tile(d + "/brick.jpg", "brick")
tile(d + "/wood.jpg", "wood")
