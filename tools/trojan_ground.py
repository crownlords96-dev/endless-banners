#!/usr/bin/env python3
"""Paints the ground of the Trojan Horse map and its two brush grains. Called by
tools/trojan_blender.py, which knows the roads, the river and where the shade falls."""
import numpy as np
from PIL import Image, ImageFilter

def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def paint(out, ao, roads, trails, river, area, width=1536):
    x0, x1, z0, z1 = area
    px = width / (x1 - x0); w, h = width, int((z1 - z0) * px)
    X, Z = np.meshgrid((np.arange(w, dtype=np.float32) + .5) / px + x0, (np.arange(h, dtype=np.float32) + .5) / px + z0)
    def noise(cell, seed):
        a = np.random.default_rng(seed).random((int((z1 - z0) / cell) + 3, int((x1 - x0) / cell) + 3)).astype(np.float32)
        return np.asarray(Image.fromarray(a).resize((w, h), Image.BICUBIC))
    def dist(line):
        d = np.full(X.shape, 1e9, np.float32)
        for a, b in zip(line[:-1], line[1:]):
            v = (b - a).astype(np.float32); t = np.clip(((X - a[0]) * v[0] + (Z - a[1]) * v[1]) / max(1e-6, float(v @ v)), 0, 1)
            d = np.minimum(d, np.hypot(X - a[0] - t * v[0], Z - a[1] - t * v[1]))
        return d
    def mix(a, b, k):
        return a + (np.array(b, np.float32) - a) * np.clip(k, 0, 1)[..., None].astype(np.float32)
    rng = np.random.default_rng(96)
    n0, n1, n2, n3 = noise(26, 9), noise(9, 1), noise(2.2, 2), noise(.45, 3)
    n1 = n1 * .7 + noise(4, 11) * .3
    img = np.zeros((h, w, 3), np.float32) + np.array([186, 164, 78], np.float32)
    img = mix(img, (212, 188, 102), step(.5, .8, n1)); img = mix(img, (160, 142, 64), step(.55, .85, 1 - n1) * .75)
    img = mix(img, (128, 146, 68), step(.45, .8, n0) * .6)            # a little green
    img += ((n2 - .5) * 14 + (n3 - .5) * 16)[..., None]
    # brush strokes of grass: short blades that lean, light over dark
    for seed, col, k, amount in ((1, (150, 116, 44), .5, 30000), (2, (250, 220, 130), .55, 42000), (3, (202, 160, 60), .5, 42000)):
        r = np.random.default_rng(seed); m = np.zeros((h, w), np.float32); xs, ys = r.integers(4, w - 4, amount), r.integers(12, h - 2, amount); lean = r.uniform(-.35, .35, amount); L = r.integers(5, 11, amount)
        for t in range(11):
            on = t < L; m[ys[on] - t, np.clip(xs[on] + (lean[on] * t).astype(int), 0, w - 1)] = 1 - t / 16
        img = mix(img, col, m * k)
    foot = np.min([dist(t) for t in trails], 0) + (n2 - .5) * .8 + (n3 - .5) * .25
    img = mix(img, (168, 132, 66), step(1.5, 1.0, foot) * .6); img = mix(img, (226, 190, 134), step(1.05, .75, foot) * .9)
    road = .7 + np.min([dist(r) for r in roads], 0); wob = (n2 - .5) * 1.9 + (noise(5, 21) - .5) * 1.2; rd = road + wob
    img = mix(img, (158, 118, 56), step(6.0, 4.9, rd) * .75)
    sand = np.zeros_like(img) + np.array([222, 190, 146], np.float32); sand = mix(sand, (228, 200, 156), step(.45, .75, n1)); sand = mix(sand, (202, 160, 108), step(.55, .85, n2) * .4); sand += ((n3 - .5) * 12)[..., None]
    k = step(4.9, 4.45, rd)[..., None]; img = img * (1 - k) + sand * k; img = mix(img, (196, 152, 100), np.exp(-((rd - 4.35) / .22) ** 2) * .5)
    on = step(4.2, 3.7, road)
    for r, q in ((1.22, .6), (1.62, .28), (.8, .2)):       # the cart's ruts
        img = mix(img, (176, 132, 84), np.exp(-((road + (n1 - .5) * .5 - r) / .13) ** 2) * q * on); img = mix(img, (248, 220, 172), np.exp(-((road + (n1 - .5) * .5 - r - .22) / .09) ** 2) * q * .7 * on)
    r = np.random.default_rng(5)                            # pebbles
    for _ in range(2600):
        i, j = int(r.integers(6, w - 6)), int(r.integers(6, h - 6))
        if rd[j, i] > 5.4 and r.random() < .8: continue
        q = int(r.integers(1, 4)); c = r.uniform(.8, 1.12) * np.array([206, 176, 134]); img[j + 1:j + 2 + q, i - q:i + q + 1] *= .8; img[j - q + 1:j + q, i - q:i + q + 1] = np.clip(c, 0, 255)
    riv = np.min([dist(l) for l in river], 0) + (n2 - .5) * .9; R, A = np.hypot(X, Z), np.arctan2(Z, X); out_ = step(12.6, 13.4, R)
    img = mix(img, (148, 108, 66), step(3.9, 2.9, riv) * out_ * .85); img = mix(img, (118, 98, 72), step(2.6, 1.9, riv) * out_); img = mix(img, (168, 148, 112), step(.55, .8, n3) * step(2.6, 1.9, riv) * out_ * .6)
    # the plaza: rings of cut stones, each with its own shade and a light upper edge
    ring = np.floor(R / 1.62); cnt = np.maximum(5, np.round(ring * 5.2 + 5)); sh = np.sin(ring * 12.9) * .5
    fa = (A / (2 * np.pi) + .5) * cnt + sh; cell = np.floor(fa) % cnt; tone = (np.sin(ring * 91.7 + cell * 37.3) * 43758.5) % 1
    ps = np.zeros_like(img) + np.array([204, 196, 172], np.float32); ps = mix(ps, (172, 164, 142), tone); ps = mix(ps, (226, 200, 152), step(.7, .95, tone) * .7); ps += ((n3 - .5) * 11 + (n2 - .5) * 12)[..., None]
    fr = R / 1.62 - ring; f2 = fa - np.floor(fa); arc = 2 * np.pi * np.maximum(R, .4) / cnt; seam = np.minimum(np.minimum(fr, 1 - fr) * 1.62, np.minimum(f2, 1 - f2) * arc) + (n2 - .5) * .02
    ps = mix(ps, (240, 226, 194), np.exp(-((seam - .15) / .05) ** 2) * .5); ps = mix(ps, (122, 100, 70), step(.17, .01, seam)); ps = mix(ps, (150, 128, 90), np.exp(-((R - 12.0) / .1) ** 2) * .7)
    img = mix(img, (132, 100, 58), step(14.4, 13.1, R) * .8); k = step(13.15, 13.0, R)[..., None]; img = img * (1 - k) + ps * k
    b = step(-47, -55, Z + (n1 - .5) * 9); beach = mix(np.zeros_like(img) + np.array([240, 214, 160], np.float32), (222, 190, 134), step(.5, .8, n2)); beach = mix(beach, (176, 142, 98), step(-60, -63, Z)); img = img * (1 - b[..., None]) + beach * b[..., None]
    a = np.asarray(Image.fromarray((np.clip(ao, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.0)).resize((w, h), Image.BICUBIC)); a = (a.astype(np.float32) / 255)[..., None]
    img = img * (1 - a * np.array([.72, .80, .82], np.float32) * 1.15)
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).save(out + "/ground.jpg", quality=84)
    # where the game lays which of Yahya's materials: red how dry the grass is, green bare earth, blue the
    # painted picture itself (river bed, beach), alpha how much light falls there
    dry = np.clip(.47 + (n1 - .5) * 1.5 + (n0 - .5) * .9 + (n2 - .5) * .35 - a[..., 0] * .5, 0, 1); dry = np.maximum(dry, step(7.5, 5.0, rd) * .8)
    earth = np.maximum(np.maximum(step(5.5, 4.3, rd), step(1.6, .6, foot) * .95), step(14.9, 13.0, R)); earth = np.maximum(earth, step(3.6, 2.7, riv) * out_)
    own = np.maximum(step(3.0, 2.2, riv) * out_, b)
    rut = np.zeros_like(rd)
    for r, q in ((1.22, .34), (1.62, .16), (.8, .1)): rut += np.exp(-((road + (n1 - .5) * .5 - r) / .15) ** 2) * q * on - np.exp(-((road + (n1 - .5) * .5 - r - .26) / .1) ** 2) * q * .45 * on
    light = np.clip(.86 * (1 - np.clip(a[..., 0], 0, 1) * .85) * (1 - rut) * (1 + (n1 - .5) * .22), .2, 1)
    m = np.stack([dry, earth, own, light], -1); m = (np.clip(m, 0, 1) * 255).astype(np.uint8)
    Image.fromarray(m, "RGBA").save(out + "/ground_mask.png", optimize=True)
    grains(out)

def grains(out, n=256):
    """Brush marks for stone and lines for wood: near white, multiplied over the painted colours."""
    def soft(rows, cols, seed):
        a = np.random.default_rng(seed).random((rows, cols)).astype(np.float32); return np.asarray(Image.fromarray(np.tile(a, (3, 3))).resize((n * 3, n * 3), Image.BICUBIC))[n:2 * n, n:2 * n]
    st = .5 + (soft(7, 7, 1) - .5) * .5 + (soft(22, 14, 2) - .5) * .45 + (soft(70, 44, 3) - .5) * .35
    yy, xx = np.mgrid[0:n, 0:n]; bend = (soft(5, 4, 5) - .5) * 26
    wd = .5 + .22 * np.sin((xx + bend) / n * 2 * np.pi * 11) + .16 * np.sin((xx + bend * 1.7) / n * 2 * np.pi * 27) + (soft(6, 90, 6) - .5) * .5
    Image.fromarray((np.clip(.70 + .36 * wd, 0, 1) * 255).astype(np.uint8)).save(out + "/wood.jpg", quality=90)
