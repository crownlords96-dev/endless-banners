#!/usr/bin/env python3
"""Battle Pass art: cuts the pieces out of the design Yahya approved (Dec 29, 1449x2576:
the pass page over the missions page).
python3 tools/pass_art.py SRC_DIR assets/art/pass      (needs opencv-python-headless)
SRC_DIR holds pass_final.jpg and button_fx_sheet.jpg.
Words, numbers and prize pictures are painted out, the game writes its own. The two
backgrounds are made wide (16:9) here: a stand-in until Gemini paints wide ones."""
import glob, os, sys
import cv2
import numpy as np

SRC, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
I = cv2.imread(os.path.join(SRC, "pass_final.jpg")).astype(np.float32)
RNG = np.random.default_rng(7)

def cut(x0, y0, x1, y1):
    return I[y0:y1, x0:x1].copy()

def save(name, im, a=None):
    im = np.clip(im, 0, 255).astype(np.uint8)
    if a is not None:
        im = np.dstack([im, np.clip(a, 0, 255).astype(np.uint8)])
    cv2.imwrite(os.path.join(OUT, name), im)

def poly(shape, pts, soft=1.0):
    big = np.zeros((shape[0] * 4, shape[1] * 4), np.uint8)
    cv2.fillPoly(big, [np.round(np.array(pts, np.float32) * 4).astype(np.int32)], 255)
    return cv2.GaussianBlur(cv2.resize(big, (shape[1], shape[0]), interpolation=cv2.INTER_AREA), (0, 0), soft * 0.6)

def smooth(ims, box, holes=(), deg=4, tol=14.0):
    """The plain colour under words and pictures: a smooth surface fitted to the clean pixels
    of the same box in several cuts (whatever does not fit the surface is left out)."""
    x0, y0, x1, y1 = box
    yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float64)
    u, v = (xx - x0) / (x1 - x0) * 2 - 1, (yy - y0) / (y1 - y0) * 2 - 1
    A = np.stack([u ** i * v ** j for i in range(deg + 1) for j in range(deg + 1 - i)], -1)
    ok = np.ones(xx.shape, bool)
    for a, b, c, d in holes:
        ok &= ~((xx >= a) & (xx < c) & (yy >= b) & (yy < d))
    P = np.concatenate([A[ok]] * len(ims))
    Q = np.concatenate([im[y0:y1, x0:x1][ok] for im in ims]).astype(np.float64)
    good = np.ones(len(P), bool)
    for t in (70, 45, 28, tol, tol, tol):
        k = np.linalg.lstsq(P[good], Q[good], rcond=None)[0]
        g = np.abs(P @ k - Q).max(1) < t
        if g.sum() < 60:
            break
        good = g
    return (A @ k).astype(np.float32)

def words_out(im, box, deg=3, tol=18.0, grow=5, holes=()):
    """Paint out what stands on a plain surface inside the box."""
    x0, y0, x1, y1 = box
    flat = smooth([im], box, holes, deg, tol)
    part = im[y0:y1, x0:x1]
    m = (np.abs(part - flat).max(2) > tol).astype(np.uint8)
    m = cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (grow * 2 + 1,) * 2)).astype(np.float32)
    m = cv2.GaussianBlur(m, (0, 0), 1.5)[..., None]
    im[y0:y1, x0:x1] = part * (1 - m) + (flat + RNG.normal(0, 1.4, part.shape[:2])[..., None]) * m

def cutout(box, keep, pad=0):
    """A thing with no straight outline: GrabCut inside the box, `keep` = sure polygon."""
    x0, y0, x1, y1 = box
    im = np.clip(cut(*box), 0, 255).astype(np.uint8)
    m = np.full(im.shape[:2], cv2.GC_PR_FGD, np.uint8)
    m[:3] = m[-3:] = cv2.GC_BGD
    m[:, :3] = m[:, -3:] = cv2.GC_BGD
    k = np.zeros(m.shape, np.uint8)
    cv2.fillPoly(k, [np.array(keep, np.int32)], 1)
    m[k > 0] = cv2.GC_FGD
    cv2.grabCut(im, m, None, np.zeros((1, 65)), np.zeros((1, 65)), 6, cv2.GC_INIT_WITH_MASK)
    a = ((m == 1) | (m == 3)).astype(np.uint8)
    n, lab, st, _ = cv2.connectedComponentsWithStats(a)
    a = (lab == 1 + np.argmax(st[1:, 4])).astype(np.float32) * 255
    return im, cv2.GaussianBlur(a, (0, 0), 0.9)

for f in glob.glob(os.path.join(OUT, "*.png")) + glob.glob(os.path.join(OUT, "*.jpg")):
    os.remove(f)

# ---- prize cards: brown, slate (gems), purple (books), green (taken)
W, H = 125, 160
XS = {2: 246, 3: 388, 4: 531, 5: 674, 6: 817, 7: 959, 8: 1102, 9: 1256}
C = {n: cut(x, 909, x + W, 909 + H) for n, x in XS.items()}
IN = (9, 9, W - 9, H - 9)
card_a = poly((H, W), [(8, 1), (W - 8, 1), (W - 1, 8), (W - 1, H - 8), (W - 8, H - 1), (8, H - 1), (1, H - 8), (1, 8)])
flats = {}
CORN = [(9, 9, 22, 22), (W - 22, 9, W - 9, 22), (9, H - 22, 22, H - 9), (W - 22, H - 22, W - 9, H - 9)]
for n, group in {2: [2, 3, 6, 7], 4: [4], 5: [5], 8: [8], 9: [9]}.items():
    holes = CORN + ([(84, 8, W, 46)] if n in (4, 5, 8) else [])
    flats[n] = smooth([C[g] for g in group], IN, holes, 4 if n == 2 else 2, 16 if n == 2 else 20)
for n, name in {2: "card.png", 4: "card_gem.png", 5: "card_book.png", 8: "card_done.png"}.items():
    im = C[n].copy()
    m = np.zeros((H, W), np.float32)
    m[12:H - 12, 12:W - 12] = 1
    for a, b, c, d in CORN:
        m[b:d, a:c] = 0
    if n in (4, 5, 8):
        im[2:48, W - 45:W - 2] = im[2:48, 2:45][:, ::-1]   # the lock's corner, from its twin
    m = cv2.GaussianBlur(m, (0, 0), 1.5)[..., None]
    full = im.copy()
    full[IN[1]:IN[3], IN[0]:IN[2]] = flats[n] + RNG.normal(0, 1.2, flats[n].shape[:2])[..., None]
    save(name, im * (1 - m) + full * m, card_a)

# ---- the prize pictures standing on the cards
def lift(n, box, lo=16, hi=44, base=None):
    x0, y0, x1, y1 = box
    im = C[n][y0:y1, x0:x1]
    fl = flats[base or n][y0 - IN[1]:y1 - IN[1], x0 - IN[0]:x1 - IN[0]]
    d = np.abs(im - fl).max(2)
    if n in (5, 8):   # the lock and the check are not part of it
        d[:(43 if n == 5 else 39) - y0, 84 - x0:] = 0
    al = np.clip((d - lo) / (hi - lo), 0, 1)
    s = cv2.morphologyEx((al > 0.45).astype(np.uint8), cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (7, 7)))
    cs, _ = cv2.findContours(s, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    f = np.zeros(s.shape, np.uint8)
    cv2.drawContours(f, [max(cs, key=cv2.contourArea)], -1, 1, -1)
    return im, cv2.GaussianBlur(f.astype(np.float32), (0, 0), 0.8) * 255
for name, n, box in [("p_key.png", 2, (14, 24, 112, 136)), ("p_gold.png", 3, (10, 30, 116, 132)),
        ("p_gem.png", 4, (14, 38, 112, 124)), ("p_book.png", 5, (12, 30, 114, 136)),
        ("p_star.png", 6, (14, 24, 112, 134)), ("p_sword.png", 7, (10, 14, 116, 142)),
        ("p_frame.png", 8, (14, 34, 111, 130)), ("p_chest.png", 9, (10, 32, 116, 134))]:
    im, a = lift(n, box, base=2 if n in (3, 6, 7) else n)
    save(name, im, a)
im = C[4][8:46, 86:122]
save("lock.png", im, poly(im.shape, [(9, 6), (14, 2), (22, 2), (27, 7), (27, 14), (30, 15), (30, 34), (5, 34), (5, 15), (9, 14)]))
im = cut(1184, 910, 1230, 954)
g = im[..., 1] - np.maximum(im[..., 2], im[..., 0])
a = (g > 45).astype(np.uint8)
n, lab, st, _ = cv2.connectedComponentsWithStats(cv2.morphologyEx(a, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8)))
save("check.png", im, cv2.GaussianBlur(cv2.dilate((lab == 1 + np.argmax(st[1:, 4])).astype(np.uint8), np.ones((3, 3))).astype(np.float32) * 255, (0, 0), 0.8))

# the commander's card, his helmet over its edge
box = (58, 818, 236, 1080)
im = cut(*box)
a = poly(im.shape, [(12, 50), (168, 50), (174, 56), (174, 250), (168, 256), (12, 256), (6, 250), (6, 56)])
h, ha = cutout((108, 818, 188, 900), [(39, 12), (42, 30), (60, 48), (66, 78), (14, 78), (20, 48), (36, 30)])
a[0:60, 50:130] = np.maximum(a[0:60, 50:130], ha[:60])
save("card_hero_1.png", im, a)

# ---- buttons (three pieces: ends stay, the middle stretches), ribbons, tabs
def plate(name, box, inner, deg=3, tol=20):
    b = cut(*box)
    h, w = b.shape[:2]
    words_out(b, inner, deg, tol, 5)
    save(name, b, poly(b.shape, [(25, 3), (w - 24, 3), (w - 2, h // 2), (w - 24, h - 3), (25, h - 3), (2, h // 2)]))
plate("btn_gold.png", (60, 361, 350, 450), (52, 22, 238, 68), 4, 24)
plate("btn_dark.png", (367, 361, 657, 450), (46, 22, 244, 68), 3, 16)
plate("btn_red.png", (1076, 1150, 1390, 1238), (52, 22, 262, 66), 3, 22)
plate("week.png", (56, 1464, 342, 1540), (54, 16, 232, 62), 3, 20)
b = cut(56, 2450, 300, 2556)
words_out(b, (28, 24, 216, 66), 3, 20)
save("tab_on.png", b, poly(b.shape, [(2, 2), (242, 2), (234, 14), (234, 78), (138, 100), (122, 105), (106, 100), (10, 78), (10, 14)]))
b = cut(304, 2450, 548, 2540)
words_out(b, (30, 22, 214, 68), 3, 14)
save("tab_off.png", b, poly(b.shape, [(2, 3), (242, 3), (230, 16), (228, 70), (214, 86), (30, 86), (16, 70), (14, 16)]))
def disc(name, cx, cy, r, inner=0, tol=20):
    b = cut(cx - r - 2, cy - r - 2, cx + r + 2, cy + r + 2)
    yy, xx = np.mgrid[0:b.shape[0], 0:b.shape[1]]
    if inner:
        words_out(b, (r + 2 - inner, r + 2 - inner, r + 2 + inner, r + 2 + inner), 2, tol, 3)
    save(name, b, np.clip(r + 0.5 - np.hypot(xx - r - 2, yy - r - 2), 0, 1) * 255)
disc("back.png", 102, 99, 43)
disc("dot_on.png", 308, 1105, 21, 14)
disc("dot_off.png", 1319, 1105, 20, 13, 14)
disc("dot_done.png", 1165, 1105, 20, 14)
b = cut(1170, 58, 1394, 136)
words_out(b, (72, 16, 186, 62), 3, 16)
save("gems.png", b, poly(b.shape, [(6, 18), (33, 3), (60, 12), (196, 9), (208, 9), (222, 38), (208, 68), (60, 70), (34, 75), (5, 60)]))
im, a = cutout((60, 194, 200, 332), [(71, 12), (118, 28), (116, 78), (71, 112), (26, 78), (24, 28)])
save("emblem.png", im, a)

# ---- missions: side buttons, the long plates, the bar, the hexagon
for name, x, y in [("list_today.png", 52, 1584), ("list_week.png", 53, 1736), ("list_season.png", 53, 1887), ("list_finished.png", 53, 2039)]:
    b = cut(x, y, x + 130, y + 131)
    save(name, b, poly(b.shape, [(6, 2), (124, 2), (128, 6), (128, 125), (124, 129), (6, 129), (2, 125), (2, 6)]))
def long_plate(name, y, green):
    b = cut(227, y, 1071, y + 155)
    if green:
        words_out(b, (596, 44, 672, 108), 2, 14, 6)
    words_out(b, (727, 52, 795, 104), 2, 24, 4)
    n = b.copy()
    src = b[12:100, 440:590]                                   # clean boards beside the words
    n[12:100, 290:440] = src[:, ::-1]
    n[12:100, 140:290] = src
    n[12:100, 24:140] = src[:, ::-1][:, 34:]
    k = np.linspace(0, 1, 44)[:, None, None]                   # under the bar
    n[96:140, 22:622] = n[95:96, 22:622] * (1 - k) + n[140:141, 22:622] * k + RNG.normal(0, 1.5, (44, 600))[..., None]
    m = np.zeros(b.shape[:2], np.float32)
    m[22:136, 31:612] = 1
    m = cv2.GaussianBlur(m, (0, 0), 2.2)[..., None]
    b = b * (1 - m) + n * m
    save(name, b, poly(b.shape, [(3, 2), (841, 2), (842, 153), (2, 153)]))
long_plate("plate.png", 2261, False)
long_plate("plate_done.png", 2092, True)
r = cut(620, 2366, 831, 2396)
b = np.concatenate([r[:, ::-1], r], 1)
w = b.shape[1]
bar_a = lambda s: poly(s, [(12, 2), (s[1] - 12, 2), (s[1] - 1, 15), (s[1] - 12, 28), (12, 28), (1, 15)])
save("bar.png", b, bar_a(b.shape))
r = cut(262, 2196, 473, 2226)
b = np.concatenate([r, r[:, ::-1]], 1)
save("bar_full.png", b, bar_a(b.shape))

# ---- the wooden bar along the bottom
mid = cut(560, 2452, 1449, 2576)
save("wood.png", np.concatenate([mid[:, ::-1], mid, mid[:, ::-1][:, :484]], 1))

# ---- backgrounds, 2262 x 1273 here, 2000 x 1125 in the game
def wide_out(name, im):
    cv2.imwrite(os.path.join(OUT, name), cv2.resize(np.clip(im, 0, 255).astype(np.uint8), (2000, 1125), interpolation=cv2.INTER_AREA), [cv2.IMWRITE_JPEG_QUALITY, 90])

p = np.clip(I[:1273], 0, 255).astype(np.uint8)
m = np.zeros(p.shape[:2], np.uint8)
for x0, y0, x1, y1 in [(40, 40, 160, 160), (0, 180, 214, 345), (200, 200, 668, 336), (0, 344, 676, 470), (1162, 50, 1404, 146), (54, 812, 240, 884)]:
    m[y0:y1, x0:x1] = 255
small = cv2.resize(p, None, fx=0.5, fy=0.5, interpolation=cv2.INTER_AREA)
fill = cv2.resize(cv2.GaussianBlur(cv2.inpaint(small, cv2.resize(m, (small.shape[1], small.shape[0]), interpolation=cv2.INTER_NEAREST), 8, cv2.INPAINT_TELEA), (0, 0), 3), (p.shape[1], p.shape[0]))
soft = cv2.GaussianBlur(cv2.dilate(m, np.ones((7, 7))), (0, 0), 5)[..., None] / 255.0
sky = (0, 30, 690, 505)
fill = fill.astype(np.float32)
fill[sky[1]:sky[3], sky[0]:sky[2]] = smooth([p.astype(np.float32)], sky, [(40, 40, 160, 160), (30, 180, 214, 345), (200, 200, 668, 336), (30, 344, 676, 470)], 5, 40)
p = p * (1 - soft) + fill * soft
# the card row: carried across from the gaps between the cards
gaps = [30, 240, 380, 523, 666, 808, 950, 1093, 1242, 1420]
for y in range(870, 1160):
    row = np.array([p[min(y, 1070), g - 3:g + 3].mean(0) for g in gaps])
    for c in range(3):
        p[y, :, c] = np.interp(np.arange(p.shape[1]), gaps, row[:, c])
s = cv2.GaussianBlur(p, (0, 0), 7)
p[884:1160] = s[884:1160]
p[1150:] = p[1149:1150]
far = cv2.resize(p[:, :480].astype(np.float32), (570, 1273), interpolation=cv2.INTER_LINEAR)
wide = np.concatenate([far[:, -243:], far[:, ::-1], p], 1)   # the fortress goes on to the left
k = np.clip(1 - np.arange(wide.shape[1]) / 1000.0, 0, 1)[None, :, None] * 0.45
wide_out("bg_pass_1.jpg", wide * (1 - k) + np.array([28, 22, 30], np.float32) * k)

# missions: boards stretched along their grain, the map where it lies in the design
a = cv2.resize(I[1308:1575, 525:785], (1131, 267), interpolation=cv2.INTER_CUBIC)
row = np.concatenate([a, a[:, ::-1]], 1)
wood = np.concatenate([row, row[::-1], row, row[::-1], row], 0)[:1273]
off = 2262 - 1449
page = np.zeros((1273, 1449, 3), np.float32)
page[:1272] = I[1304:2576]
page[1272] = page[1271]
# the sheet's left edge under the plates, and what of the sheet they hid
edge = np.interp(np.arange(1273), [0, 45, 270, 612, 782, 952, 1140, 1273], [800, 792, 826, 878, 898, 926, 946, 960])
hid = page.copy()
for y in range(276, 1142):
    e = int(edge[y])
    seg = page[y, 1090:1090 + (1090 - e)][::-1].copy()
    hid[y, e:1090] = seg
    paper = np.array([92, 122, 146], np.float32) * (0.92 + 0.05 * np.sin(y / 23.0))
    hid[y, e:e + 62] = paper + RNG.normal(0, 3, (62, 1))
    for o in (46, 58):
        hid[y, e + o:e + o + 4] = np.array([48, 66, 86])
hid[276:1142, 780:1090] = cv2.GaussianBlur(hid[276:1142, 780:1090], (0, 0), 1.0)
xs = np.arange(1449)[None, :]
on = (xs > edge[:, None] + 1).astype(np.float32)
on[:276] = np.maximum(on[:276], (xs > 795).astype(np.float32))
on = cv2.GaussianBlur(on, (0, 0), 1.2)[..., None]
wide = wood.copy()
sh = cv2.GaussianBlur(on[..., 0], (0, 0), 14)[..., None]
wide[:, off:] = (wide[:, off:] * (1 - 0.6 * sh)) * (1 - on) + hid * on
wide_out("bg_missions.jpg", wide)

# ---- button effects: 4 rows (press, claim, buy, done) of 4 frames, light on black
fx = cv2.imread(os.path.join(SRC, "button_fx_sheet.jpg")).astype(np.float32)
fx = np.clip((fx - 6) * 255 / 249, 0, 255)
cv2.imwrite(os.path.join(OUT, "fx.png"), cv2.resize(fx, (1024, 1024), interpolation=cv2.INTER_AREA).astype(np.uint8))
