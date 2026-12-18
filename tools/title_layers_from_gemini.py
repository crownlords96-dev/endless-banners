"""Cut Yahya's Gemini title-screen layers (drawn on flat #00FF00) into the
transparent layers scripts/title_scene.gd stacks and animates.

    python3 tools/title_layers_from_gemini.py <folder with L1_sky.png ... L6_hero.png> [tol]

Every layer is scaled to the reference size (752x1344) so they line up.
L1_sky stays opaque. L2_clouds is split into one PNG per cloud (cloud_N.png)
so each can drift on its own. Output: assets/art/title_layers/.

The key is strict on purpose: the art has lots of bright grass, so a pixel only
counts as background when it is very close to pure green (tol, default 110 =
how much greener than red and blue it must be). Green spill along the edges is
pulled back toward the neighbouring colours.
"""
import os, sys
import numpy as np
from PIL import Image

REF = (752, 1344)
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "art", "title_layers")
SRC = sys.argv[1]
TOL = int(sys.argv[2]) if len(sys.argv) > 2 else 110


def key(im: Image.Image) -> Image.Image:
    a = np.asarray(im.convert("RGB")).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    bg = (g > 170) & (g - np.maximum(r, b) > TOL)
    # soft edge: half-green pixels get partial alpha and lose their green tint
    edge = (~bg) & (g > 120) & (g - np.maximum(r, b) > TOL * 0.45)
    out = np.zeros((*a.shape[:2], 4), np.uint8)
    out[..., :3] = a
    out[..., 3] = 255
    out[bg, 3] = 0
    out[edge, 3] = 150
    gg = out[..., 1].astype(int)
    lim = np.maximum(out[..., 0], out[..., 2]).astype(int)
    spill = edge | ((gg - lim) > 60)
    out[spill, 1] = np.minimum(gg, lim + 20)[spill]
    return Image.fromarray(out, "RGBA")


def fit(im: Image.Image) -> Image.Image:
    return im.resize(REF, Image.NEAREST if im.width <= REF[0] * 1.1 else Image.LANCZOS)


def clouds(im: Image.Image) -> int:
    """Split the cloud sheet into separate clouds (connected blobs)."""
    a = np.asarray(im)[..., 3] > 0
    H, W = a.shape
    seen = np.zeros_like(a)
    n = 0
    for y in range(0, H, 2):
        for x in range(0, W, 2):
            if not a[y, x] or seen[y, x]:
                continue
            stack = [(y, x)]
            seen[y, x] = True
            y0 = y1 = y
            x0 = x1 = x
            count = 0
            while stack:
                cy, cx = stack.pop()
                count += 1
                y0, y1, x0, x1 = min(y0, cy), max(y1, cy), min(x0, cx), max(x1, cx)
                for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1)):
                    if 0 <= ny < H and 0 <= nx < W and a[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True
                        stack.append((ny, nx))
            if count < 400:      # specks
                continue
            im.crop((x0, y0, x1 + 1, y1 + 1)).save(os.path.join(OUT, "cloud_%d.png" % n))
            n += 1
    return n


os.makedirs(OUT, exist_ok=True)
for name in ["L1_sky", "L2_clouds", "L3_mountains", "L4_castle", "L5_village", "L6_hero"]:
    p = os.path.join(SRC, name + ".png")
    if not os.path.exists(p):
        print("missing", p)
        continue
    im = Image.open(p)
    if name == "L1_sky":
        fit(im.convert("RGB")).save(os.path.join(OUT, name + ".png"))
    elif name == "L2_clouds":
        # clouds keep their own pixel size relative to the reference
        k = key(im)
        s = REF[0] / im.width
        k = k.resize((REF[0], int(im.height * s)), Image.NEAREST)
        print("clouds:", clouds(k))
    else:
        fit(key(im)).save(os.path.join(OUT, name + ".png"))
    print("ok", name)
