"""Cut Yahya's Gemini Tavern sheets (flat #00FF00) into game pictures.
Sources in tools/icon_src/tavern/ (stand, heads, stars, bg, chests, keys, books .jpg).
Soft green key keeps glows (as see-through light) and removes green spill.
    python3 tools/tavern_from_gemini.py
"""
import os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "icon_src", "tavern")
OUT = os.path.join(HERE, "..", "assets", "art", "tavern")

def key(path):
    a = np.asarray(Image.open(path).convert("RGB")).astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    m = np.maximum(r, b)
    spill = g - m                      # how green a pixel is
    alpha = np.clip(1.0 - (spill - 30.0) / 110.0, 0, 1)
    # green-tinted glow: keep brightness as light, drop the green
    g2 = np.minimum(g, m + 10)
    rgba = np.dstack([r, g2, b, alpha * 255]).clip(0, 255).astype(np.uint8)
    return rgba

def spans(mask_1d, min_gap):
    on = np.where(mask_1d)[0]
    if len(on) == 0:
        return []
    out, s, p = [], on[0], on[0]
    for i in on[1:]:
        if i - p > min_gap:
            out.append((s, p + 1)); s = i
        p = i
    out.append((s, p + 1))
    return out

def pieces(rgba, rows=1, gap=30, thr=40):
    al = rgba[..., 3] > thr
    res = []
    rs = spans(al.any(axis=1), gap) if rows > 1 else [(0, rgba.shape[0])]
    for y0, y1 in rs:
        band = al[y0:y1]
        for x0, x1 in spans(band.any(axis=0), gap):
            sub = al[y0:y1, x0:x1]
            ys = np.where(sub.any(axis=1))[0]
            res.append((x0, y0 + ys[0], x1, y0 + ys[-1] + 1))
    return res

def save(rgba, box, name, max_side, pad=6):
    x0, y0, x1, y1 = box
    H, W = rgba.shape[:2]
    x0, y0, x1, y1 = max(0, x0 - pad), max(0, y0 - pad), min(W, x1 + pad), min(H, y1 + pad)
    im = Image.fromarray(rgba[y0:y1, x0:x1])
    k = max_side / max(im.size)
    if k < 1:
        im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    im.save(os.path.join(OUT, name))
    print(name, im.size)

def sheet(src, names, max_side, rows=1, gap=30):
    rgba = key(os.path.join(SRC, src))
    bx = pieces(rgba, rows, gap)
    assert len(bx) == len(names), (src, len(bx), bx)
    for b, n in zip(bx, names):
        save(rgba, b, n, max_side)

os.makedirs(OUT, exist_ok=True)
ids = ["wood", "silver", "gold", "legend"]
sheet("chests.jpg", [f"chest_{i}.png" for i in ids] + [f"chest_{i}_open.png" for i in ids], 320, rows=2)
sheet("keys.jpg", [f"key_{i}.png" for i in ids], 128)
sheet("books.jpg", ["item_xp_s.png", "item_xp_m.png", "item_xp_l.png"], 160)
sheet("stars.jpg", ["star.png", "item_shard.png", "star_empty.png"], 128)
sheet("heads.jpg", ["head_sparta_king.png", "head_saladin.png", "head_gorgo.png", "item_head.png"], 220)
sheet("stand.jpg", ["stand.png"], 420)
Image.open(os.path.join(SRC, "bg.jpg")).convert("RGB").save(os.path.join(OUT, "bg.jpg"), quality=90)
print("bg.jpg")
