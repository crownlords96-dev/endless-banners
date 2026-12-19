"""Build the Arena colosseum layers from Yahya's Gemini pictures (Dec 14).

    python3 tools/build_colosseum.py <folder with colosseum_*.png>

Unlike the castle town, each Gemini picture here was drawn with its own
band and scale, so every layer is cut to its painted band, scaled to a set
height and put at a set place in the 240-high picture (all layers share
those picture pixels, so they stack: city, ring, stands, crowds, gates,
then the wall and sand in front). The sky is the clean banded sky.
Output: assets/art/backdrops/colosseum/<layer>.png + colosseum.png (a
flat composite used as the backdrop's base picture and fallback).
Free pixel (Dec 18): every layer is also saved K = 3 times bigger with soft
edges to assets/art/backdrops/colosseum/hd/ (shown at the small size by
scripts/hd_tex.gd).
"""
import os, sys
import numpy as np
from PIL import Image

SRC = sys.argv[1]
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "art", "backdrops", "colosseum")
H = 240
K = 3
# layer: (crop band top, bottom as fractions of the Gemini picture, None =
# its painted band), (top y, height) in the 240-high picture
SPEC = {
    "far": (None, (10, 36)),
    "ring": (None, (34, 46)),
    "stands": ((0.289, 0.68), (72, 101)),
    "crowd_far": (None, (72, 32)),
    "crowd_mid": (None, (88, 45)),
    "crowd_near": (None, (110, 62)),
    "gates": (None, (100, 80)),
    "near": ((0.469, 1.0), (165, 75)),   # wall 165..205, sand below: floor = 205/240
}


def key(a, tol=80):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    bg = (g > 150) & (g - np.maximum(r, b) > tol)
    edge = (~bg) & (g > 120) & (g - np.maximum(r, b) > tol * 0.45)
    out = np.zeros((*a.shape[:2], 4), np.uint8)
    out[..., :3] = a
    out[..., 3] = 255
    out[bg, 3] = 0
    out[edge, 3] = 120
    gg = out[..., 1].astype(int)
    lim = np.maximum(out[..., 0], out[..., 2]).astype(int)
    spill = edge | ((gg - lim) > 40)
    out[spill, 1] = np.minimum(gg, lim + 10)[spill]
    return out, bg


def seam(im, n=6):
    # soften a seam that does not quite meet: blend the last columns into the first
    a = np.asarray(im).astype(float)
    for i in range(n):
        k = (i + 1) / (n + 1)
        a[:, -n + i] = a[:, -n + i] * (1 - k) + a[:, i] * k
    return Image.fromarray(a.round().astype(np.uint8), im.mode)


os.makedirs(os.path.join(OUT, "hd"), exist_ok=True)
comp = None
for name, (band, (y0, h)) in SPEC.items():
    a = np.asarray(Image.open(os.path.join(SRC, "colosseum_%s.png" % name)).convert("RGB")).astype(int)
    rgba, bg = key(a)
    hh = a.shape[0]
    if band is None:
        rows = np.where((~bg).mean(1) > 0.02)[0]
        t, btm = rows[0], rows[-1] + 1
    else:
        t, btm = int(band[0] * hh), int(band[1] * hh)
    cut = Image.fromarray(rgba[t:btm], "RGBA")
    w = round(cut.width * h / cut.height)
    big = seam(cut.resize((w * K, h * K), Image.LANCZOS), 6 * K)
    hd = Image.new("RGBA", (w * K, H * K), (0, 0, 0, 0))
    hd.paste(big, (0, y0 * K))
    hd.save(os.path.join(OUT, "hd", name + ".png"))
    cut = cut.resize((w, h), Image.BOX)
    al = np.asarray(cut)[..., 3]
    cut.putalpha(Image.fromarray(np.where(al > 140, 255, 0).astype(np.uint8)))
    cut = seam(cut)
    canvas = Image.new("RGBA", (w, H), (0, 0, 0, 0))
    canvas.paste(cut, (0, y0))
    canvas.save(os.path.join(OUT, name + ".png"))
    print(name, canvas.size, "band", t, btm)

# the sky: Yahya's clean sunset bands, opaque, 720 wide
# (its bands squeezed into the small strip of sky above the stands, so the
# purple top fades to the gold glow right behind the city)
src = np.asarray(Image.open(os.path.join(SRC, "colosseum_sky.png")).convert("RGB"))
cols = []
for row in src[:, 0]:
    if not cols or tuple(row) != cols[-1]:
        cols.append(tuple(row))
sa = np.zeros((H, 720, 3), np.uint8)
for i, c in enumerate(cols):
    sa[i * 5:] = c
sky = Image.fromarray(sa)
sky.save(os.path.join(OUT, "sky.png"))
sky.resize((720 * K, H * K), Image.NEAREST).save(os.path.join(OUT, "hd", "sky.png"))

# composite (one screen) for the base picture
base = sky.crop((0, 0, 320, H)).convert("RGBA")
for name in SPEC:
    lay = Image.open(os.path.join(OUT, name + ".png"))
    for x in range(0, 320, lay.width):
        base.alpha_composite(lay.crop((0, 0, min(lay.width, 320 - x), H)), (x, 0))
base.convert("RGB").save(os.path.join(OUT, "..", "colosseum.png"))
print("ok")
