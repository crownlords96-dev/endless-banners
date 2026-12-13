"""Cut Yahya's Gemini button-plate sheet (3 plates side by side on flat #00FF00:
normal, pressed, disabled) into 9-slice plates for main._plate.

    python3 tools/plate_from_gemini.py sheet.jpg assets/art/ui/btn_repair [height] [suffixes]

suffixes: comma list, one per plate left to right ("" allowed); default ",_pressed,_off".

Writes <out>.png, <out>_pressed.png, <out>_off.png. Each plate is sampled with
one median colour per cell so it lands on a clean pixel grid at <height> px.
"""
import sys
import numpy as np
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
H = int(sys.argv[3]) if len(sys.argv) > 3 else 48
a = np.asarray(Image.open(src).convert("RGB")).astype(int)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
green = (g > 110) & (g > r + 35) & (g > b + 35)
cols = (~green).sum(axis=0) > a.shape[0] * 0.03
runs, x = [], 0
while x < len(cols):
    if cols[x]:
        s = x
        while x < len(cols) and cols[x]:
            x += 1
        if x - s > a.shape[1] * 0.03:
            runs.append((s, x))
    x += 1
sufs = sys.argv[4].split(",") if len(sys.argv) > 4 else ["", "_pressed", "_off"]
assert len(runs) == len(sufs), runs
for (x0, x1), suf in zip(runs, sufs):
    sub = green[:, x0:x1]
    ys = np.where((~sub).sum(axis=1) > (x1 - x0) * 0.05)[0]
    y0, y1 = ys.min(), ys.max() + 1
    cell = (y1 - y0) / H
    W = int(round((x1 - x0) / cell))
    out = np.zeros((H, W, 4), np.uint8)
    for j in range(H):
        for i in range(W):
            yy0 = int(y0 + (j + 0.2) * cell); yy1 = int(y0 + (j + 0.8) * cell) + 1
            xx0 = int(x0 + (i + 0.2) * cell); xx1 = int(x0 + (i + 0.8) * cell) + 1
            gm = green[yy0:yy1, xx0:xx1].reshape(-1)
            if gm.mean() > 0.5:
                continue
            blk = a[yy0:yy1, xx0:xx1].reshape(-1, 3)
            out[j, i, :3] = np.median(blk[~gm], axis=0)
            out[j, i, 3] = 255
    Image.fromarray(out).save(dst + suf + ".png")
    print("wrote", dst + suf + ".png", W, "x", H)
