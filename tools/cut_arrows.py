"""Cut Yahya's 8-direction arrow sheet (Gemini, green bg) into
assets/art/fx/arrow_<0..7>.png: right, down-right, down, down-left, left,
up-left, up, up-right (Godot angle / 45 deg). Native pixel grid, square cells.

    python3 tools/cut_arrows.py tools/icon_src/arrows8_src.png
"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

src = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(int)
r, g, b = src[..., 0], src[..., 1], src[..., 2]
fg = ~((g > 150) & (g > r + 60) & (g > b + 60))
fg = ndimage.binary_opening(fg, iterations=1)
lab, n = ndimage.label(ndimage.binary_dilation(fg, iterations=6))
objs = [(sl, i + 1) for i, sl in enumerate(ndimage.find_objects(lab)) if (sl[0].stop - sl[0].start) * (sl[1].stop - sl[1].start) > 2000]
objs.sort(key=lambda o: o[0][1].start)
assert len(objs) == 8, len(objs)
# native cell: the horizontal arrow (first) is about 40 art pixels long
cell = (objs[0][0][1].stop - objs[0][0][1].start) / 40.0
side = int(max(max(sl[0].stop - sl[0].start, sl[1].stop - sl[1].start) for sl, _ in objs) / cell) + 2
for k, (sl, li) in enumerate(objs):
    cy = (sl[0].start + sl[0].stop) / 2
    cx = (sl[1].start + sl[1].stop) / 2
    out = np.zeros((side, side, 4), np.uint8)
    for y in range(side):
        for x in range(side):
            sy = int(cy + (y - side / 2 + 0.5) * cell)
            sx = int(cx + (x - side / 2 + 0.5) * cell)
            if 0 <= sy < src.shape[0] and 0 <= sx < src.shape[1] and fg[sy, sx] and lab[sy, sx] == li:
                pr, pg, pb = src[sy, sx]
                if pg > pr + 20 and pg > pb + 20:
                    continue  # green fringe left by the key
                out[y, x, :3] = src[sy, sx]
                out[y, x, 3] = 255
    Image.fromarray(out, "RGBA").save(f"assets/art/fx/arrow_{k}.png")
print("cell", round(cell, 2), "side", side)
