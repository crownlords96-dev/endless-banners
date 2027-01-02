#!/usr/bin/env python3
"""The materials and the sky of the Trojan Horse map, cut from Yahya's Gemini pictures of Jan 2 2027
(kept in the project's folder crown96-trojan/gemini: graphics_2_player.jpg and graphics_4_parts.jpg).
  python3 tools/trojan_art.py PICTURES assets/3d/map/trojan
Makes grass, straw, dirt and board .jpg, each without a seam, and sky.jpg; from his two castle sheets of the same
day (castle_swatches.jpg, castle_wall.jpg) wall, plaster, worn, block, foot, tile, tile_blue and wood .jpg."""
import math, os, sys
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
swatch("board", 40, .4, True)
K = 2576 / 2000; take = lambda im, x0, y0, x1, y1: im[int(y0 * K):int(y1 * K), int(x0 * K):int(x1 * K)]
swatch("leaves", 30, .9, size=256, a=take(parts, 99, 209, 205, 315), mild=(1.0, .80))
wall = np.asarray(Image.open(SRC + "/graphics_3_castle.jpg").convert("RGB")).astype(np.float32)

def laid_out(name, a, w, h, sides, flat=.5, ov=60, up=True, q=86):
    """A swatch closed side to side (and top to bottom), cut where its joints meet; prints the share of it that is left."""
    H0, W0 = a.shape[:2]; a = close(a, ov, range(min(int(W0 * sides), W0 - ov - 40), W0 - ov, 2))
    if up: a = close(a.transpose(1, 0, 2), ov, range(min(int(H0 * sides), H0 - ov - 40), H0 - ov, 2)).transpose(1, 0, 2)
    lo = blur(a, H0 / 7) if up else np.repeat(a.mean(1, keepdims=True), a.shape[1], 1) * 0 + blur(a, H0 / 6) - blur(a, H0 / 6).mean(1, keepdims=True) + a.mean((0, 1))
    a = np.clip(a - (lo - a.mean((0, 1))) * flat, 0, 255).astype(np.uint8); t = Image.fromarray(np.tile(a, (1 + 2 * up, 3, 1))).resize((w * 3, h * (1 + 2 * up)), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.2, 50, 2)).crop((w, h * up, 2 * w, h * up + h))
    t.save("%s/%s.jpg" % (OUT, name), quality=q); print(name, "wide", a.shape[1], "high", a.shape[0], "of", (W0, H0), np.asarray(t).mean((0, 1)).round())
sheet = np.asarray(Image.open(SRC + "/castle_swatches.jpg").convert("RGB")).astype(np.float32); part = lambda c, r, d=5: take(sheet, 21 + 660 * c + d, 21 + 552 * r + d, 659 + 660 * c - d, 551 + 552 * r - d)
laid_out("wall", np.asarray(Image.open(SRC + "/castle_wall.jpg").convert("RGB")).astype(np.float32), 2048, 1024, .8, .4, 90, False)       # one wall from its foot to its top
laid_out("plaster", part(0, 0), 512, 512, .8, .8); laid_out("worn", part(1, 0), 512, 512, .7, .5); laid_out("block", part(2, 0), 512, 512, .6, .5, 40); laid_out("foot", part(0, 1), 512, 512, .6, .5, 40)
t = part(1, 1, 3)[117:567, 88:498]; im = Image.fromarray(t.astype(np.uint8)).resize((512, 512), Image.LANCZOS); im.save(OUT + "/tile.jpg", quality=88)                # four tiles by four
t = np.asarray(im).astype(np.float32); g = t.mean(2, keepdims=True); warm = (t[..., :1] - t[..., 2:]) / 90 - 1
Image.fromarray(np.clip(g / g.mean() * np.array([60, 98, 160]) + warm * (-10, -4, 10), 0, 255).astype(np.uint8)).save(OUT + "/tile_blue.jpg", quality=88)          # the same clay for the west
swatch("wood", 9, .5, size=256, a=take(sheet, 1590, 585, 1652, 790), mild=(.75, .85))       # the grain of one of his boards

# his sheets of grounds and of stones, and the sign of the circles that give strength (Jan 2 2027, 14:45)
ground = np.asarray(Image.open(SRC + "/ground_swatches.jpg").convert("RGB")).astype(np.float32); stones = np.asarray(Image.open(SRC + "/stone_swatches.jpg").convert("RGB")).astype(np.float32)
of = lambda im, c, r, d=5: take(im, 21 + 660 * c + d, 21 + 552 * r + d, 659 + 660 * c - d, 551 + 552 * r - d)
def toward(a, mean, k): return a * (1 - k + k * np.array(mean, np.float32) / a.mean((0, 1)))        # some of the way to the tone his field picture has
laid_out("grass", toward(of(ground, 0, 0), (124, 131, 67), .5), 512, 512, .85, .9, 110); laid_out("straw", toward(of(ground, 1, 0), (184, 150, 92), .5), 512, 512, .85, .9, 110); laid_out("dirt", toward(of(ground, 2, 0), (171, 142, 108), .55), 512, 512, .85, .9, 110)
laid_out("pave", take(ground, 25, 573, 655, 1103), 512, 512, .6, .3, 50); laid_out("bed", of(ground, 1, 1), 512, 512, .75, .6, 90); laid_out("sand", of(ground, 2, 1), 512, 512, .8, .5, 120)
laid_out("boulder", of(stones, 0, 0), 512, 512, .8, .6, 110); laid_out("wet", of(stones, 1, 0), 512, 512, .8, .6, 110); laid_out("marble", of(stones, 2, 0), 512, 512, .8, .7, 90); laid_out("ruin", of(stones, 1, 1), 512, 512, .6, .5, 40); laid_out("carve", of(stones, 2, 1), 512, 512, .8, .7, 90)
swatch("stone", 60, .9, size=256, a=of(stones, 0, 1)[20:660, 80:720], mild=(1.5, .86))      # his hewn limestone: the chisel's marks on every painted stone

# his split rock and his pool (spring_parts.jpg, Jan 2 2027, 16:16)
parts2 = np.asarray(Image.open(SRC + "/spring_parts.jpg").convert("RGB")).astype(np.float32)
swatch("split", 34, .85, size=512, a=parts2[205:345, 985:1125])
def pool():
    """His pool from above, a round of it; the rim of the square is filled with its own colour."""
    c, r = (967, 1088), 250; im = Image.fromarray(parts2[c[1] - r:c[1] + r, c[0] - r:c[0] + r].astype(np.uint8)).resize((512, 512), Image.LANCZOS); im.save(OUT + "/pool.jpg", quality=90)
pool()

def sign():
    """His glowing sign lies slanted in the picture; the two rings tell how, and it is set upright again."""
    a = np.asarray(Image.open(SRC + "/energy_glow.jpg").convert("RGB")).astype(np.float32).max(2); k = a.shape[1] / 2000; v = np.array([595., 560, 270, .1, .77])
    def off(p):
        cy, A, B, q, r = p; return np.array([cy + B / (1 - q) - 877, cy - B / (1 + q) - 326, cy + B * r / (1 - q * r) - 790, cy - B * r / (1 + q * r) - 378, A / math.sqrt(1 - q * q) - 572, A * r / math.sqrt(1 - q * q * r * r) - 440])
    for _ in range(40): J = np.stack([(off(v + d) - off(v - d)) / 2e-4 for d in np.eye(5) * 1e-4], 1); v = v - np.linalg.lstsq(J, off(v), rcond=None)[0]
    cy, A, B, q, r = v; print("sign", v.round(3), "left over", off(v).round(1)); N = 1024; X, Z = np.meshgrid((np.arange(N) + .5) / N * 2.1 - 1.05, (np.arange(N) + .5) / N * 2.1 - 1.05)
    x = (1000 + A * X / (1 - q * Z)) * k; y = (cy + B * Z / (1 - q * Z)) * k; i, j = x.astype(int), y.astype(int); fx, fy = x - i, y - j
    o = (a[j, i] * (1 - fx) + a[j, i + 1] * fx) * (1 - fy) + (a[j + 1, i] * (1 - fx) + a[j + 1, i + 1] * fx) * fy
    Image.fromarray(np.clip(o, 0, 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS).save(OUT + "/sign.jpg", quality=90)
sign()

def marks():
    """The marks under the fighters, from his sheet (foot_marks_by_kind): a column for each kind of fighter, rows mine, mate, foe; the feet stand in the middle."""
    a = np.asarray(Image.open(SRC + "/foot_marks.jpg").convert("RGB")).astype(np.float32); N = 256; R = 180
    at = [(213, 225, 573, 930), (604, 217, 567, 930), (1000, 216, 567, 930), (1395, 228, 580, 932), (1786, 222, 572, 930)]      # foot, spear, shooter, armour, hammer
    o = np.zeros((3 * N, len(at) * N, 4), np.uint8)
    for c, (x, *rows) in enumerate(at):
        for r, yy in enumerate(rows):
            t = take(a, x - R, yy - R, x + R, yy + R); bg = np.median(t.reshape(-1, 3), 0); al = np.clip((np.abs(t - bg).max(2) - 11) / 20, 0, 1)[..., None]; e = int(t.shape[1] * .02); al[:, :e] = al[:, -e:] = 0; ys = np.linspace(yy - R, yy + R, al.shape[0]); al[(ys < (0, 378, 730)[r]) | (ys > (374, 725, 1100)[r])] = 0      # not the tip of the row next to it
            sat = t.max(2) - t.min(2); own = t[sat > 60].mean(0); rgb = np.clip((t - bg * (1 - al)) / np.maximum(al, .05), 0, 255) * al + own * (1 - al)
            im = Image.fromarray(np.concatenate([rgb, al * 255], 2).astype(np.uint8), "RGBA").resize((N, N), Image.LANCZOS); o[r * N:(r + 1) * N, c * N:(c + 1) * N] = np.asarray(im)
    for c in range(5):       # a dark breath under each, so that gold is seen on pale stone too
        for r in range(3):
            q = o[r * N:(r + 1) * N, c * N:(c + 1) * N]; al = q[..., 3:] / 255.; sh = np.asarray(Image.fromarray(q[..., 3]).filter(ImageFilter.GaussianBlur(5))).astype(np.float32)[..., None] / 255
            sh = np.clip(sh * 1.5, 0, 1) * .62; sh[:4] = sh[-4:] = 0; out = al + sh * (1 - al); q[..., :3] = np.clip(q[..., :3] * al / np.maximum(out, 1e-3) + np.array([26, 16, 10]) * (sh * (1 - al)) / np.maximum(out, 1e-3), 0, 255); q[..., 3:] = out * 255
    Image.fromarray(o, "RGBA").quantize(256, method=Image.Quantize.FASTOCTREE).save(OUT + "/marks.png", optimize=True)
marks()
sky()
