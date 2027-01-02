#!/usr/bin/env python3
"""The materials and the sky of the Trojan Horse map, cut from Yahya's Gemini pictures of Jan 2 2027
(kept in the project's folder crown96-trojan/gemini: graphics_2_player.jpg and graphics_4_parts.jpg).
  python3 tools/trojan_art.py PICTURES assets/3d/map/trojan
Makes grass, straw, dirt, block and board .jpg, each without a seam, and sky.jpg."""
import os, sys
import numpy as np
from PIL import Image, ImageFilter
SRC, OUT = sys.argv[1], sys.argv[2]
parts = np.asarray(Image.open(SRC + "/graphics_4_parts.jpg").convert("RGB")).astype(np.float32)
SW = {"grass": 97, "straw": 506, "dirt": 915, "pave": 1324, "block": 1733, "board": 2142}

def cut(a, b):
    """The cheapest way down through two strips laid over each other: a left of it, b right of it."""
    e = ((a - b) ** 2).sum(2); h, w = e.shape; c = e.copy()
    for y in range(1, h):
        l = np.r_[1e12, c[y - 1, :-1]]; r = np.r_[c[y - 1, 1:], 1e12]; c[y] += np.minimum(np.minimum(l, c[y - 1]), r)
    x = int(c[-1].argmin()); m = np.zeros((h, w), np.float32); cost = float(c[-1].min())
    for y in range(h - 1, -1, -1):
        m[y, x:] = 1
        if y: lo = max(0, x - 1); x = lo + int(c[y - 1, lo:x + 2].argmin())
    return m, cost / h
def close(a, ov, sizes):
    """Closes a picture left to right: its right end is laid over its left one and cut where they agree most."""
    best = None
    for n in sizes:
        m, cost = cut(a[:, n:n + ov], a[:, :ov])
        if best is None or cost < best[0]: best = (cost, n, m)
    _, n, m = best; m = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))).astype(np.float32)[..., None] / 255
    out = a[:, :n].copy(); out[:, :ov] = a[:, n:n + ov] * (1 - m) + a[:, :ov] * m; return out
def blur(a, r):
    t = np.tile(a, (3, 3, 1)); h, w = a.shape[:2]
    return np.stack([np.asarray(Image.fromarray(np.clip(t[..., i], 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r))).astype(np.float32) for i in range(3)], -1)[h:2 * h, w:2 * w]
def swatch(name, ov, flat, regular=False, size=512, a=None, mild=None):
    """mild: near white with the picture's brush marks, to be multiplied over painted colours."""
    a = parts[1048:1375, SW[name] + 4:SW[name] + 331] if a is None else a; n = a.shape[1]
    span = range(int(n * .55), n - ov) if regular else [n - ov]
    a = close(a, ov, span); a = close(a.transpose(1, 0, 2), ov, span if regular else [a.shape[0] - ov]).transpose(1, 0, 2)
    a = a - (blur(a, a.shape[0] / 7) - a.mean((0, 1))) * flat             # no patch that the eye finds again in every tile
    if mild: m = a.mean((0, 1)); g = a.mean(2, keepdims=True) / a.mean(); a = (g * .6 + a / m * .4 - 1) * mild[0] * 255 + mild[1] * 255
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)); t = Image.fromarray(np.tile(np.asarray(im), (3, 3, 1)))
    w, h = im.size; im = t.resize((size * 3, size * 3), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.5, 60, 2)).crop((size, size, 2 * size, 2 * size))
    im.save("%s/%s.jpg" % (OUT, name), quality=86); print(name, (w, h), "mean", np.asarray(im).mean((0, 1)).round())

def grown(im, holes):
    """The sky with what stands before it taken away: the gap is grown in from the sky round it, as heat would spread."""
    h, w = im.shape[:2]; k = w / 2000; ok = np.ones((h, w), bool)
    for x0, x1, y0, y1 in holes: ok[int(y0 * k):int(y1 * k), int(x0 * k):int(x1 * k)] = False
    sw, sh = w // 8, h // 8; m = np.asarray(Image.fromarray((ok * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(15)).resize((sw, sh), Image.BOX)) > 250
    c = np.stack([np.asarray(Image.fromarray(im[..., i]).resize((sw, sh), Image.BOX)) for i in range(3)], -1); g = np.where(m[..., None], c, c[m].mean(0))
    for _ in range(5000):
        q = np.pad(g, ((1, 1), (1, 1), (0, 0)), "edge"); g = np.where(m[..., None], c, (q[:-2, 1:-1] + q[2:, 1:-1] + q[1:-1, :-2] + q[1:-1, 2:]) / 4)
    fill = np.stack([np.asarray(Image.fromarray(g[..., i].astype(np.float32)).resize((w, h), Image.BICUBIC)) for i in range(3)], -1)
    soft = np.asarray(Image.fromarray((ok * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(21)).filter(ImageFilter.GaussianBlur(7))).astype(np.float32)[..., None] / 255
    return im * soft + fill * (1 - soft)

def laid(a, x0, x1, y_low, high, W, H, top, fade):
    """The part x0..x1 of a picture from its skyline y_low up, `high` degrees tall, on a strip W wide and `top` degrees tall."""
    h, w = a.shape[:2]; k = w / 2000; el = (1 - (np.arange(H) + .5) / H) * top
    u = np.clip((x0 + (x1 - x0) * (np.arange(W) + .5) / W) * k, 0, w - 1.01); v = np.clip(y_low * (1 - np.minimum(el, high - .1) / high) * k, 0, h - 1.01); i, j = u.astype(int), v.astype(int); fu, fv = (u - i)[None, :, None], (v - j)[:, None, None]
    o = (a[j][:, i] * (1 - fu) + a[j][:, i + 1] * fu) * (1 - fv) + (a[j + 1][:, i] * (1 - fu) + a[j + 1][:, i + 1] * fu) * fv
    t = np.clip((el - fade) / (high - fade), 0, 1); t = (t * t * (3 - 2 * t))[:, None, None]; g = np.clip((el - fade) / (top - fade), 0, 1)[:, None, None]
    return o * (1 - t) + (np.array([150, 128, 140], np.float32) * (1 - g) + np.array([92, 104, 138], np.float32) * g) * t

def sky(W=2048, H=512, top=36., lap=90):
    """Half the round of the sky, 180 degrees by `top`: the evening of his field picture, then of the player's
    picture, each running softly into the next. The game lays it twice, so nobody ever sees a cloud and its twin."""
    f = np.asarray(Image.open(SRC + "/graphics_1_field.jpg").convert("RGB")).astype(np.float32); p = np.asarray(Image.open(SRC + "/graphics_2_player.jpg").convert("RGB")).astype(np.float32)
    f = grown(f, ((195, 685, 255, 480), (0, 215, 318, 1200), (0, 2000, 340, 1200), (1370, 2000, 305, 1200)))
    p = grown(p, ((990, 1400, 262, 480), (30, 130, 305, 480), (170, 620, 335, 480), (640, 820, 330, 480), (865, 975, 262, 322), (820, 1000, 385, 480), (1380, 2000, 380, 480), (0, 2000, 342, 1200)))
    wa = 1160; wb = W - wa + 2 * lap; A = laid(f, 0, 2000, 372, 25., wa, H, top, 15.); B = laid(p, 0, 2000, 470, 25., wb, H, top, 14.)[:, ::-1]      # turned round, so that gold meets gold and violet violet
    o = np.zeros((H, W, 3), np.float32); r = np.linspace(0, 1, lap); r = (r * r * (3 - 2 * r))[None, :, None]
    for q, at in ((A, 0), (B, wa - lap)):
        q = q.copy(); q[:, :lap] *= r; q[:, -lap:] *= 1 - r
        for x in range(q.shape[1]): o[:, (at + x) % W] += q[:, x]
    Image.fromarray(np.clip(o, 0, 255).astype(np.uint8)).save(OUT + "/sky.jpg", quality=88)

if len(sys.argv) > 3: sky(); sys.exit()
swatch("grass", 90, .8); swatch("straw", 90, .8); swatch("dirt", 90, .8)
swatch("block", 40, .5, True); swatch("board", 40, .4, True)
K = 2576 / 2000; take = lambda im, x0, y0, x1, y1: im[int(y0 * K):int(y1 * K), int(x0 * K):int(x1 * K)]
swatch("leaves", 30, .9, size=256, a=take(parts, 99, 209, 205, 315), mild=(1.0, .80))
wall = np.asarray(Image.open(SRC + "/graphics_3_castle.jpg").convert("RGB")).astype(np.float32)
swatch("stone", 20, .9, size=256, a=take(wall, 200, 640, 380, 780), mild=(1.1, .86))
swatch("plaster", 22, .75, a=take(wall, 226, 588, 428, 752))             # the old plaster of his curtain wall
swatch("wood", 9, .5, size=256, a=parts[1048 + 166:1048 + 226, SW["board"] + 24:SW["board"] + 290].transpose(1, 0, 2), mild=(1.0, .84))       # the grain of one of his boards
b = np.asarray(Image.open(OUT + "/block.jpg")).astype(np.float32); m = b.mean((0, 1)); Image.fromarray(np.clip(m + (b - m) * .68 + (16, 12, 4), 0, 255).astype(np.uint8)).save(OUT + "/block.jpg", quality=88)       # softer joints, as on the gate
sky()
