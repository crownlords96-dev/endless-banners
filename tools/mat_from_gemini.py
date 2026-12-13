"""Turn one of Yahya's Gemini material pictures (pixel art on flat #00FF00) into a
64 px game icon: keys the green (and green-tinted glints), squares the subject's
box with a little margin and samples one median colour per grid cell.

    python3 tools/mat_from_gemini.py in.png assets/icons/mat_stone.png [size]
"""
import sys
import numpy as np
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
N = int(sys.argv[3]) if len(sys.argv) > 3 else 64
a = np.asarray(Image.open(src).convert("RGB")).astype(int)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
green = (g > 120) & (g > r + 40) & (g > b + 40)
ys, xs = np.where(~green)
y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
s = max(y1 - y0, x1 - x0)
s += 2 * int(s * 0.04)
cy, cx = (y0 + y1) / 2, (x0 + x1) / 2
out = np.zeros((N, N, 4), np.uint8)
cell = s / N
for j in range(N):
    for i in range(N):
        yy0 = int(cy - s / 2 + (j + 0.25) * cell)
        yy1 = int(cy - s / 2 + (j + 0.75) * cell) + 1
        xx0 = int(cx - s / 2 + (i + 0.25) * cell)
        xx1 = int(cx - s / 2 + (i + 0.75) * cell) + 1
        if yy0 < 0 or xx0 < 0 or yy1 > a.shape[0] or xx1 > a.shape[1]:
            continue
        gm = green[yy0:yy1, xx0:xx1].reshape(-1)
        if gm.mean() > 0.5:
            continue
        blk = a[yy0:yy1, xx0:xx1].reshape(-1, 3)
        out[j, i, :3] = np.median(blk[~gm], axis=0)
        out[j, i, 3] = 255
Image.fromarray(out).save(dst)
print("wrote", dst)
