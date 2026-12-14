"""Cut a row of pixel-art frames on a white background into one sprite strip.

Usage: python3 tools/strip_from_art.py in.png out.png rows [cell]
`rows` is the subject's height in art pixels (e.g. 37 for Yahya's spinning
coin). One shared grid is used for every frame, so frames keep their real
widths (an edge-on coin stays thin). Each frame is centred in a square cell.
"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

src, dst, rows = sys.argv[1], sys.argv[2], int(sys.argv[3])
a = np.asarray(Image.open(src).convert("RGB")).astype(int)
mn, mx = a.min(2), a.max(2)
light = (mn > 200) & ((mx - mn) < 30)
lab, n = ndimage.label(light)
edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
fg = ~np.isin(lab, list(edge))
lab2, n2 = ndimage.label(fg)
area = ndimage.sum(fg, lab2, range(1, n2 + 1))
fg &= np.isin(lab2, 1 + np.where(area >= area.max() * 0.05)[0])
ys, xs = np.where(fg)
y0, y1 = ys.min(), ys.max() + 1
c = (y1 - y0) / rows
cols = fg.any(0)
runs, s = [], None
for x, v in enumerate(cols):
    if v and s is None:
        s = x
    if not v and s is not None:
        runs.append((s, x)); s = None
if s is not None:
    runs.append((s, len(cols)))
cell = int(sys.argv[4]) if len(sys.argv) > 4 else rows + 3
out = Image.new("RGBA", (cell * len(runs), cell), (0, 0, 0, 0))
px = out.load()
for f, (x0, x1) in enumerate(runs):
    w = max(1, round((x1 - x0) / c))
    ox = f * cell + (cell - w) // 2
    oy = (cell - rows) // 2
    cx = (x0 + x1) / 2 - w * c / 2
    for j in range(rows):
        for i in range(w):
            m = c / 4
            r = (slice(int(y0 + j * c + m), int(y0 + (j + 1) * c - m)),
                 slice(int(cx + i * c + m), int(cx + (i + 1) * c - m)))
            msk = fg[r]
            if msk.size == 0 or msk.mean() < 0.5:
                continue
            px[ox + i, oy + j] = tuple(np.median(a[r][msk], 0).astype(int)) + (255,)
out.save(dst)
print(len(runs), "frames", out.size)
