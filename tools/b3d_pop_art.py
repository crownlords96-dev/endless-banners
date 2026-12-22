#!/usr/bin/env python3
"""Cut Yahya's Gemini damage-number art (magenta background) for the 3D battle HUD.

  python3 tools/b3d_pop_art.py SRC_DIR

SRC_DIR holds b3d_digits.jpeg (0-9 in one row) and b3d_word_<name>.jpeg.
Writes assets/art/b3d/pop_digits.png (10 equal cells) and pop_<name>.png.
"""
import sys, os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "art", "b3d")
H = 128          # glyph height in the game art
CELL = 112       # digit cell width

def key(path):
    a = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    m = np.minimum(r, b) - g                      # how magenta a pixel is
    alpha = 1.0 - np.clip((m - 50.0) / 90.0, 0.0, 1.0)
    lim = g + 12.0                                # take the magenta out of the edges
    spill = m > 12.0
    r = np.where(spill, np.minimum(r, lim), r)
    b = np.where(spill, np.minimum(b, lim), b)
    out = np.dstack([r, g, b, alpha * 255.0]).clip(0, 255).astype(np.uint8)
    return Image.fromarray(out, "RGBA")

def trim(im):
    a = np.asarray(im)[..., 3] > 40
    ys, xs = np.where(a)
    return im.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))

def main(src):
    d = key(os.path.join(src, "b3d_digits.jpeg"))
    w = d.width / 10.0
    strip = Image.new("RGBA", (CELL * 10, H), (0, 0, 0, 0))
    glyphs = [trim(d.crop((int(i * w), 0, int((i + 1) * w), d.height))) for i in range(10)]
    top = max(g.height for g in glyphs)
    for i, g in enumerate(glyphs):
        k = (H - 4) / float(top)
        g = g.resize((max(1, int(g.width * k)), max(1, int(g.height * k))), Image.LANCZOS)
        strip.alpha_composite(g, (i * CELL + (CELL - g.width) // 2, (H - g.height) // 2))
    strip.save(os.path.join(OUT, "pop_digits.png"))
    for f in sorted(os.listdir(src)):
        if f.startswith("b3d_word_"):
            nm = f[len("b3d_word_"):].split(".")[0]
            g = trim(key(os.path.join(src, f)))
            g = g.resize((int(g.width * H / g.height), H), Image.LANCZOS)
            g.save(os.path.join(OUT, "pop_%s.png" % nm))
            print(nm, g.size)

if __name__ == "__main__":
    main(sys.argv[1])
