#!/usr/bin/env python3
"""Battle Pass art: cuts the pieces out of Yahya's Gemini page (2576x1449).
python3 tools/pass_art.py SRC_DIR assets/art/pass      (needs opencv-python-headless)
SRC_DIR holds pass_mockup_A2_prizes.jpg, baybars_card.jpg and button_fx_sheet.jpg.
Words, numbers and prize pictures are painted out, the game writes its own."""
import os, sys
import cv2
import numpy as np

SRC, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
I = cv2.imread(os.path.join(SRC, "pass_mockup_A2_prizes.jpg")).astype(np.float32)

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
    ok0 = np.ones(xx.shape, bool)
    for a, b, c, d in holes:
        ok0 &= ~((xx >= a) & (xx < c) & (yy >= b) & (yy < d))
    P = np.concatenate([A[ok0]] * len(ims))
    Q = np.concatenate([im[y0:y1, x0:x1][ok0] for im in ims]).astype(np.float64)
    good = np.ones(len(P), bool)
    for t in (60, 40, 25, tol, tol, tol):
        k = np.linalg.lstsq(P[good], Q[good], rcond=None)[0]
        good = np.abs(P @ k - Q).max(1) < t
    return (A @ k).astype(np.float32)

def words_out(im, box, deg=4, tol=14.0, grow=5, base=None):
    """Paint out what stands on a plain surface inside the box."""
    x0, y0, x1, y1 = box
    flat = smooth([im], box, deg=deg, tol=tol) if base is None else base
    part = im[y0:y1, x0:x1]
    m = (np.abs(part - flat).max(2) > tol).astype(np.uint8)
    m = cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((2, 2), np.uint8))
    m = cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (grow * 2 + 1,) * 2)).astype(np.float32)
    m = cv2.GaussianBlur(m, (0, 0), 1.5)[..., None]
    noise = np.random.default_rng(7).normal(0, 1.4, part.shape[:2])[..., None]
    im[y0:y1, x0:x1] = part * (1 - m) + (flat + noise) * m
    return flat

# ---- the prize card, four faces: reached or not, with a free prize (paper) or without (wood)
W, H = 264, 386
cards = {n: cut(x, 828, x + W, 828 + H) for n, x in
         {1: 96, 2: 402, 3: 709, 5: 1322, 6: 1629, 7: 1936, 4: 1016}.items()}
UP = (18, 24, 246, 192)
LOW = (30, 206, 234, 364)
edge = [(4, 2), (W - 5, 2), (W - 2, 6), (W - 2, H - 5), (W - 5, H - 1), (4, H - 1), (1, H - 5), (1, 6)]
def face(n, group, paper):
    im = cards[n].copy()
    # the gold half: whole box from the fitted surface, but the PASS label stays
    flat = smooth([cards[g] for g in group], UP, holes=[(0, 20, 108, 72), (195, 20, 246, 76)], tol=16)
    m = np.zeros((H, W), np.float32)
    m[UP[1] + 4:UP[3] - 5, UP[0] + 6:UP[2] - 4] = 1
    lab = poly((H, W), [(0, 25), (105, 25), (97, 47), (103, 70), (0, 70)], 0.8) / 255
    m = cv2.GaussianBlur(m, (0, 0), 2) * (1 - cv2.dilate(lab, np.ones((3, 3))))
    m[:, 240:] *= 0
    full = im.copy()
    full[UP[1]:UP[3], UP[0]:UP[2]] = flat
    im = im * (1 - m[..., None]) + full * m[..., None]
    if paper:
        fl = smooth([im], LOW, holes=[(60, 215, 225, 350), (30, 200, 104, 252)], deg=3, tol=22)
        m = np.zeros((H, W), np.float32)
        m[214:352, 44:226] = 1
        m[296:350, 200:231] = 1
        m[205:254, :106] = 0
        m = cv2.GaussianBlur(m, (0, 0), 4)
        m[205:252, :100] = 0
        full = im.copy()
        full[LOW[1]:LOW[3], LOW[0]:LOW[2]] = fl + np.random.default_rng(3).normal(0, 2.0, fl.shape[:2])[..., None]
        im = im * (1 - m[..., None]) + full * m[..., None]
        if n == 2:   # the check's tip lies over the torn edge: that corner comes from the other paper card
            k = cards[6][208:264, 206:240] * (cards[2][300:330, 48:80].mean((0, 1)) / cards[6][300:330, 48:80].mean((0, 1)))
            s = np.zeros((56, 34), np.float32); s[4:-4, 4:] = 1
            s = cv2.GaussianBlur(s, (0, 0), 2)[..., None]
            im[208:264, 206:240] = im[208:264, 206:240] * (1 - s) + k * s
    return im
a = poly((H, W), edge)
save("card_on.png", face(1, [1, 2, 3], False), a)
save("card_on_free.png", face(2, [1, 2, 3], True), a)
save("card_off.png", face(5, [5, 6, 7], False), a)
save("card_off_free.png", face(6, [5, 6, 7], True), a)

def lift(im, back, lo, hi):
    """A thing standing on a known surface, with see-through edges."""
    d = np.abs(im - back).max(2)
    al = np.clip((d - lo) / (hi - lo), 0, 1)
    solid = cv2.morphologyEx((al > 0.5).astype(np.uint8), cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
    return np.maximum(al, cv2.erode(solid, np.ones((3, 3), np.uint8))) * 255

clean = face(2, [1, 2, 3], True)
lk = (200, 24, 242, 76)
c2 = cards[2][lk[1]:lk[3], lk[0]:lk[2]]
al = lift(c2, clean[lk[1]:lk[3], lk[0]:lk[2]], 14, 40)
al[:, 40:] = 0; al[:3] = 0
save("lock.png", c2, al)
ck = (180, 208, 242, 268)
c2 = cards[2][ck[1]:ck[3], ck[0]:ck[2]]
g = c2[..., 1] - np.maximum(c2[..., 2], c2[..., 0])
al = cv2.dilate(np.clip((g - 8) / 25, 0, 1), np.ones((5, 5))) * 255
save("check.png", c2, cv2.GaussianBlur(al, (0, 0), 0.8))
# Baybars in his little frame; the face is the one of his character card
p = cards[1][46:174, 66:196]
f = cv2.imread(os.path.join(SRC, "baybars_card.jpg"))[500:1000, 517:1017].astype(np.float32)
p[:40, :40] = p[:40, :-41:-1]   # the PASS label lay over this corner
p[9:118, 9:121] = cv2.resize(f, (112, 112), interpolation=cv2.INTER_AREA)[:109]
save("hero_1.png", p, poly(p.shape, [(8, 1), (122, 1), (129, 8), (129, 119), (122, 126), (8, 126), (1, 119), (1, 8)]))

# ---- buttons, ribbons, tabs
b = cut(94, 637, 620, 749)
words_out(b, (30, 20, 496, 88), deg=5, tol=26, grow=6)
save("btn.png", b, poly(b.shape, [(16, 3), (510, 3), (522, 15), (522, 92), (508, 109), (16, 109), (3, 94), (3, 15)]))
b = cut(784, 64, 1070, 132)
words_out(b, (14, 10, 256, 56), deg=3, tol=20)
save("ribbon.png", b, poly(b.shape, [(3, 4), (281, 4), (272, 33), (283, 64), (3, 64)]))
b = cut(90, 380, 506, 435)
words_out(b, (24, 8, 392, 46), deg=3, tol=26)
save("ribbon_paper.png", b, poly(b.shape, [(3, 3), (413, 3), (403, 27), (413, 52), (3, 52), (13, 27)]))
b = cut(90, 1306, 466, 1436)
words_out(b, (56, 22, 320, 88), deg=3, tol=18)
save("tab_on.png", b, poly(b.shape, [(0, 2), (376, 2), (364, 16), (364, 98), (350, 115), (212, 116), (184, 130), (156, 116), (24, 115), (8, 98), (8, 16)]))
b = cut(484, 1306, 862, 1424)
words_out(b, (50, 24, 330, 92), deg=3, tol=16)
save("tab_off.png", b, poly(b.shape, [(0, 2), (378, 2), (366, 16), (366, 96), (350, 113), (18, 113), (6, 98), (6, 16)]))

# ---- top corner pieces
b = cut(60, 56, 189, 185)
yy, xx = np.mgrid[0:129, 0:129]
save("back.png", b, np.clip(62.5 - np.hypot(xx - 64, yy - 63.5), 0, 1) * 255)
b = cut(2236, 58, 2500, 158)
words_out(b, (82, 22, 236, 78), deg=3, tol=18)
pill = poly(b.shape, [(40, 9)] + [(216 + 40 * np.sin(t), 50 - 41 * np.cos(t)) for t in np.linspace(0, np.pi, 24)] + [(40, 91)])
gem = poly(b.shape, [(40, 4), (62, 8), (76, 24), (72, 60), (50, 88), (32, 94), (12, 84), (4, 56), (14, 26)])
save("gems.png", b, np.maximum(pill * (np.mgrid[0:100, 0:264][1] > 45), gem))

# ---- level shield and bar
b = cut(92, 458, 220, 610)
words_out(b, (20, 26, 106, 118), deg=4, tol=22, grow=5)
save("shield.png", b, poly(b.shape, [(63, 4), (88, 15), (122, 21), (123, 82), (116, 104), (100, 124), (63, 147), (28, 126), (11, 106), (4, 82), (5, 22), (38, 15)]))
b = cut(560, 524, 748, 578)
mid = np.repeat(b[:, 20:21], 360, 1)
bar = np.concatenate([mid, b], 1)
w = bar.shape[1]
save("bar.png", bar, poly(bar.shape, [(0, 3)] + [(w - 26 + 23 * np.sin(t), 27 - 23.5 * np.cos(t)) for t in np.linspace(0, np.pi, 24)] + [(0, 51)]))
f = cut(222, 534, 528, 568)
f = np.concatenate([f[:, 150:20:-1], f[:, 20:150], f[:, 150:20:-1], f[:, 20:]], 1)
al = np.full(f.shape[:2], 255, np.float32)
w = f.shape[1]
al *= poly(f.shape, [(0, 0), (w - 16, 0), (w - 3, 8), (w, 17), (w - 3, 26), (w - 16, 34), (0, 34)]) / 255
save("bar_fill.png", f, al)

# ---- the wooden bar along the bottom
mid = cut(1330, 1306, 2130, 1449)
wood = np.concatenate([mid[:, ::-1], mid, mid[:, ::-1], mid[:, :176]], 1)
l, r = cut(0, 1306, 70, 1449), cut(2506, 1306, 2576, 1449)
wood[:, :70], wood[:, -70:] = l, r
for x in (70, 2506):   # soften the two joints
    s = wood[:, x - 14:x + 14]
    k = np.linspace(0, 1, 28)[None, :, None]
    wood[:, x - 14:x + 14] = s[:, :1] * (1 - k) + s[:, -1:] * k
save("wood.png", wood)

# ---- the background, words painted out (stand-in until a clean picture arrives)
bg = np.clip(I, 0, 255).astype(np.uint8)
m = np.zeros(bg.shape[:2], np.uint8)
for x0, y0, x1, y1 in [(56, 52, 192, 192), (210, 56, 764, 140), (782, 60, 1076, 138), (210, 142, 842, 190),
        (90, 284, 498, 370), (86, 376, 512, 440), (88, 456, 222, 614), (222, 476, 398, 522), (200, 520, 754, 584),
        (88, 632, 626, 756), (2230, 52, 2506, 164)]:
    m[y0:y1, x0:x1] = 255
small = cv2.resize(bg, None, fx=0.5, fy=0.5, interpolation=cv2.INTER_AREA)
fill = cv2.resize(cv2.inpaint(small, cv2.resize(m, (small.shape[1], small.shape[0]), interpolation=cv2.INTER_NEAREST), 6, cv2.INPAINT_TELEA), (bg.shape[1], bg.shape[0]))
soft = cv2.GaussianBlur(m, (0, 0), 3)[..., None] / 255.0
bg = bg * (1 - soft) + fill * soft
# the card row: carried across from the gaps between the cards
gaps = [40, 380, 688, 994, 1300, 1608, 2550]
for y in range(828, 1306):
    row = np.array([bg[y, g - 6:g + 6].mean(0) for g in gaps])
    for c in range(3):
        bg[y, :, c] = np.interp(np.arange(bg.shape[1]), gaps, row[:, c])
bg[828:1306] = cv2.GaussianBlur(bg[828:1306], (0, 0), 9)
cv2.imwrite(os.path.join(OUT, "bg.jpg"), cv2.resize(np.clip(bg, 0, 255).astype(np.uint8), (2000, 1125), interpolation=cv2.INTER_AREA), [cv2.IMWRITE_JPEG_QUALITY, 90])

# ---- button effects: 4 rows (press, claim, buy, done) of 4 frames, light on black
fx = cv2.imread(os.path.join(SRC, "button_fx_sheet.jpg")).astype(np.float32)
fx = np.clip((fx - 6) * 255 / 249, 0, 255)
cv2.imwrite(os.path.join(OUT, "fx.png"), cv2.resize(fx, (1024, 1024), interpolation=cv2.INTER_AREA).astype(np.uint8))
