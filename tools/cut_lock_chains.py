"""Cut the padlock, chain and lock badge from Yahya's Gemini sheet.

tools/icon_src/lock_chains_src.png (green key, art pixel ~10.6 px)
-> assets/art/ui/lock_closed.png, lock_open.png, lock_badge.png, chain.png, chain_broken.png
sampled back onto the art's own pixel grid (1x; the game scales them with nearest filter).
Run: python3 tools/cut_lock_chains.py
"""
from PIL import Image
import numpy as np

SRC = "tools/icon_src/lock_chains_src.png"
OUT = "assets/art/ui/"
PIX = 10.6
BOXES = {
    "lock_closed": (233, 191, 564, 808), "lock_open": (1073, 148, 574, 851),
    "lock_badge": (2061, 446, 309, 319), "chain": (201, 1222, 1605, 131),
    "chain_broken": (1987, 1205, 440, 180),
}

a = np.array(Image.open(SRC).convert("RGB")).astype(int)
# the hanging sign under the padlock (his second sheet, art pixel ~10.4 px)
PLAQUE_SRC = "tools/icon_src/lock_plaque_src.png"
PLAQUE = {"lock_plaque": (561, 156, 1374, 593)}  # his glow version keeps a green fringe; the game draws its own glow


def cut(a, boxes, pix):
    for name, (x, y, w, h) in boxes.items():
        _cut_one(a, name, x, y, w, h, pix)


def _cut_one(a, name, x, y, w, h, pix):
    cw, ch = round(w / pix), round(h / pix)
    sx, sy = w / cw, h / ch
    out = np.zeros((ch, cw, 4), np.uint8)
    for j in range(ch):
        for i in range(cw):
            blk = a[int(y + j * sy + sy * 0.3):int(y + j * sy + sy * 0.7) + 1,
                    int(x + i * sx + sx * 0.3):int(x + i * sx + sx * 0.7) + 1].reshape(-1, 3)
            green = (blk[:, 1] > 150) & (blk[:, 0] < 130) & (blk[:, 2] < 130) & (blk[:, 1] > blk[:, 0] + 50)
            if green.mean() > 0.5:
                continue
            out[j, i, :3] = np.median(blk[~green], axis=0)
            out[j, i, 3] = 255
    im = Image.fromarray(out, "RGBA")
    im = im.crop(im.getbbox())
    im.save(OUT + name + ".png")
    print(name, im.size)


cut(a, BOXES, PIX)
cut(np.array(Image.open(PLAQUE_SRC).convert("RGB")).astype(int), PLAQUE, 10.4)
