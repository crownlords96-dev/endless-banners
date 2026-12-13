"""Yahya's bow-and-quiver Gemini art -> loot bow icons assets/icons/bow_<rar>.png
(64 px, native pixel grid), the leather recoloured per rarity:
0 brown, 1 navy, 2 runed purple, 3 gilded, 4 ember (the art's own red).

    python3 tools/cut_bow_icon.py tools/icon_src/bow_quiver_src.png
"""
import colorsys
import sys

import numpy as np
from PIL import Image

src = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(float)
r, g, b = src[..., 0], src[..., 1], src[..., 2]
bg = (g > 150) & (g > r + 60) & (g > b + 60)
ys, xs = np.nonzero(~bg)
y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1


def score(c, ox, oy):
    """mean colour spread inside grid cells: low when the grid matches the art"""
    tot = 0.0
    for yy in np.arange(y0 + oy, y1 - c, c * 3):
        for xx in np.arange(x0 + ox, x1 - c, c * 3):
            blk = src[int(yy) + 2:int(yy + c) - 2, int(xx) + 2:int(xx + c) - 2]
            if blk.size:
                tot += blk.std(axis=(0, 1)).sum()
    return tot


best = min(((score(c, ox * c / 4, oy * c / 4), c, ox * c / 4, oy * c / 4)
            for c in np.arange(20.0, 30.0, 0.25) for ox in range(4) for oy in range(4)))
_, cell, ox, oy = best
nx = int((x1 - x0 - ox) / cell) + 1
ny = int((y1 - y0 - oy) / cell) + 1
art = np.zeros((ny, nx, 4), np.uint8)
for j in range(ny):
    for i in range(nx):
        sy = int(y0 + oy + (j + 0.5) * cell)
        sx = int(x0 + ox + (i + 0.5) * cell)
        if sy < src.shape[0] and sx < src.shape[1] and not bg[sy, sx]:
            pr, pg, pb = src[sy, sx]
            if pg > pr + 25 and pg > pb + 25:
                continue
            art[j, i, :3] = src[sy, sx]
            art[j, i, 3] = 255
S = 64
out = np.zeros((S, S, 4), np.uint8)
h, w = art.shape[:2]
k = min(1.0, (S - 2) / max(h, w))
im = Image.fromarray(art, "RGBA")
if k < 1.0:
    im = im.resize((max(1, round(w * k)), max(1, round(h * k))), Image.NEAREST)
base = Image.new("RGBA", (S, S), (0, 0, 0, 0))
base.alpha_composite(im, ((S - im.width) // 2, (S - im.height) // 2))
base = np.asarray(base).copy()

# leather / red fletching: reddish, saturated pixels
TINTS = [(0.07, 0.55, 0.85), (0.62, 0.65, 0.95), (0.78, 0.6, 1.05), (0.11, 1.0, 1.45), None]
for rar, tint in enumerate(TINTS):
    px = base.copy()
    if tint:
        for y in range(S):
            for x in range(S):
                if px[y, x, 3] == 0:
                    continue
                hh, ll, ss = colorsys.rgb_to_hls(*(px[y, x, :3] / 255.0))
                if (hh < 0.04 or hh > 0.93) and ss > 0.35 and ll > 0.12:
                    nr, ng, nb = colorsys.hls_to_rgb(tint[0], min(1.0, ll * tint[2]), ss * tint[1])
                    px[y, x, :3] = (np.array([nr, ng, nb]) * 255).astype(np.uint8)
    Image.fromarray(px, "RGBA").save(f"assets/icons/bow_{rar}.png")
print("cell", cell, "grid", nx, ny)
