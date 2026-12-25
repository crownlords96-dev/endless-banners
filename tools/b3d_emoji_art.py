#!/usr/bin/env python3
"""Cut a commander's animated emoji (Yahya's Gemini GIFs, magenta background).

  python3 tools/b3d_emoji_art.py SRC_DIR SET

SRC_DIR holds emoji_<SET>_<name>.gif (e.g. emoji_saladin_laugh.gif). Each GIF
becomes assets/art/b3d/emoji/<SET>/<name>.png: its frames in a grid of COLS
columns, CELL px cells, the sticker centred the same way in every frame.
"""
import sys, os, glob
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from b3d_pop_art import OUT

CELL = 144
COLS = 6
ROOM = 1.3      # room round the sticker for the puffs and sparks that leave it

def key(im):
    a = np.asarray(im.convert("RGB")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    m = np.minimum(r, b) - g
    alpha = 1.0 - np.clip((m - 50.0) / 90.0, 0.0, 1.0)
    lim = g + 12.0
    spill = m > 12.0
    r = np.where(spill, np.minimum(r, lim), r)
    b = np.where(spill, np.minimum(b, lim), b)
    return Image.fromarray(np.dstack([r, g, b, alpha * 255.0]).clip(0, 255).astype(np.uint8), "RGBA")

def box(im):
    a = np.asarray(im)[..., 3] > 120
    # single stray dots (GIF noise) must not widen the box
    xs = np.where(a.sum(axis=0) > 3)[0]
    ys = np.where(a.sum(axis=1) > 3)[0]
    return (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)

def cut(path, out):
    g = Image.open(path)
    frames = []
    for i in range(g.n_frames):
        g.seek(i)
        frames.append(key(g))
    b = np.median(np.array([box(f) for f in frames]), axis=0)   # the sticker itself
    cx, cy = (b[0] + b[2]) * 0.5, (b[1] + b[3]) * 0.5
    side = max(b[2] - b[0], b[3] - b[1]) * ROOM
    rows = (len(frames) + COLS - 1) // COLS
    sheet = Image.new("RGBA", (CELL * COLS, CELL * rows), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        c = f.crop((round(cx - side / 2), round(cy - side / 2), round(cx + side / 2), round(cy + side / 2)))
        sheet.alpha_composite(c.resize((CELL, CELL), Image.LANCZOS), ((i % COLS) * CELL, (i // COLS) * CELL))
    # 256 colours with see-through edges: a third of the file, no visible change
    sheet.quantize(256, method=Image.FASTOCTREE, dither=Image.NONE).save(out, optimize=True)
    print(os.path.basename(out), len(frames), "frames", sheet.size, os.path.getsize(out) // 1024, "KB")

def main(src, who):
    d = os.path.join(OUT, "emoji", who)
    os.makedirs(d, exist_ok=True)
    for p in sorted(glob.glob(os.path.join(src, "emoji_%s_*.gif" % who))):
        nm = os.path.basename(p)[len("emoji_%s_" % who):-4]
        cut(p, os.path.join(d, nm + ".png"))

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
