"""Cut a row of weapons from one of Yahya's Gemini sheets (flat #00FF00) into game
sprites, left to right, one per output path.

    python3 tools/weapons_from_gemini.py sheet.jpg H out1.png out2.png ...

H = sprite height in px (192 for upright swords/lances/spears/hammers; for the
96x96 diagonal bows pass 96 and the sprite is padded to a square). Each weapon is
sampled one median colour per cell, so it lands on a clean pixel grid.
Prints, for upright weapons, the row of the middle of the handle (for Rig.BLADE_GRIP).
"""
import sys
import numpy as np
from PIL import Image

src, H, outs = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
a = np.asarray(Image.open(src).convert("RGB")).astype(int)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
green = (g > 170) & (r < 110) & (b < 110) & (g > r + 90) & (g > b + 90)
cols = (~green).sum(axis=0) > 2
runs, x = [], 0
while x < len(cols):
    if cols[x]:
        s = x
        while x < len(cols) and cols[x]:
            x += 1
        if x - s > 6:
            runs.append([s, x])
    x += 1
# merge runs split by tiny gaps (tassels, spikes)
merged = []
for rr in runs:
    if merged and rr[0] - merged[-1][1] < 12:
        merged[-1][1] = rr[1]
    else:
        merged.append(rr)
assert len(merged) == len(outs), (len(merged), merged)
for (x0, x1), dst in zip(merged, outs):
    sub = ~green[:, x0:x1]
    ys = np.where(sub.sum(axis=1) > 0)[0]
    y0, y1 = ys.min(), ys.max() + 1
    cell = (y1 - y0) / H if (y1 - y0) >= (x1 - x0) else (x1 - x0) / H
    W = int(round((x1 - x0) / cell)); Hh = int(round((y1 - y0) / cell))
    out = np.zeros((Hh, W, 4), np.uint8)
    for j in range(Hh):
        for i in range(W):
            yy0 = int(y0 + (j + 0.2) * cell); yy1 = int(y0 + (j + 0.8) * cell) + 1
            xx0 = int(x0 + (i + 0.2) * cell); xx1 = int(x0 + (i + 0.8) * cell) + 1
            gm = green[yy0:yy1, xx0:xx1].reshape(-1)
            if gm.mean() > 0.5:
                continue
            blk = a[yy0:yy1, xx0:xx1].reshape(-1, 3)
            out[j, i, :3] = np.median(blk[~gm], axis=0)
            out[j, i, 3] = 255
    # despill: edge pixels still tinted by the green screen
    al0 = out[..., 3] > 0
    edge = al0 & ~(np.roll(al0, 1, 0) & np.roll(al0, -1, 0) & np.roll(al0, 1, 1) & np.roll(al0, -1, 1))
    o = out.astype(int)
    spill = edge & (o[..., 1] > np.maximum(o[..., 0], o[..., 2]) + 60)
    out[..., 1][spill] = np.maximum(o[..., 0], o[..., 2])[spill]
    im = Image.fromarray(out)
    if "--square" in dst or H == 96:
        sq = Image.new("RGBA", (max(W, Hh), max(W, Hh)))
        sq.paste(im, ((sq.width - W) // 2, (sq.height - Hh) // 2))
        im = sq
    im.save(dst)
    # handle middle: widest row in the lower half = cross-guard; handle = narrow run below it
    al = np.asarray(im)[..., 3] > 0
    wid = al.sum(axis=1)
    lo = len(wid) // 2
    guard = lo + int(np.argmax(wid[lo:]))
    below = [y for y in range(guard + 1, len(wid)) if 0 < wid[y] <= max(3, wid[guard] * 0.35)]
    grip = int(np.median(below[: max(1, len(below) * 2 // 3)])) if below else guard + 8
    print(dst, im.size, "guard", guard, "grip", grip)
