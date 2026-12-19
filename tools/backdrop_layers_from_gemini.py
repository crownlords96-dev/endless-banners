"""Cut Yahya's Gemini battle-backdrop layers (drawn on flat #00FF00) into the
layers scripts/backdrops.gd stacks with depth.

    python3 tools/backdrop_layers_from_gemini.py <folder> <backdrop id> [tol]

Reads <id>_sky.png, <id>_far.png, <id>_mid.png, <id>_near.png and
<id>_clouds.png from the folder. Every layer is scaled to the backdrop's own
size (assets/art/backdrops/<id>.png, 320x240) so they line up with the floor
line in Backdrops.LIST; a panorama wider than 3:2 keeps its width (240 high)
and the game shows it as one long place instead of repeating a screen. Sky stays opaque; the cloud sheet is split into one
PNG per cloud. Output: assets/art/backdrops/<id>/.

The key is strict (tol, default 110 = how much greener than red and blue a
pixel must be) so bright grass and leaves survive; green spill on edges is
pulled back.

Free pixel (Dec 18): every layer and cloud is also saved K = 3 times bigger
(smooth resize, soft edges) to assets/art/backdrops/<id>/hd/. The game shows
the hd picture at the small picture's size (scripts/hd_tex.gd), so floor
lines and fx coordinates stay in 240-high picture pixels.
"""
import os, sys
import numpy as np
from PIL import Image

SRC, ID = sys.argv[1], sys.argv[2]
TOL = int(sys.argv[3]) if len(sys.argv) > 3 else 110
HERE = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.join(HERE, "..", "assets", "art", "backdrops")
OUT = os.path.join(BASE, ID)
SIZE = Image.open(os.path.join(BASE, ID + ".png")).size
K = 3
HD = os.path.join(OUT, "hd")


def big(im, size):
    return im.resize((size[0] * K, size[1] * K), Image.LANCZOS)


def key(im):
    a = np.asarray(im.convert("RGB")).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    bg = (g > 170) & (g - np.maximum(r, b) > TOL)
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


def shrink(im, size):
    # big Gemini picture -> game pixels: one colour per cell (box keeps edges clean)
    return im.resize(size, Image.BOX)


def split_clouds(im, hd=None):
    a = np.asarray(im)[..., 3] > 0
    H, W = a.shape
    seen = np.zeros_like(a)
    n = 0
    for y in range(H):
        for x in range(W):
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
            if count < 30:
                continue
            im.crop((x0, y0, x1 + 1, y1 + 1)).save(os.path.join(OUT, "cloud_%d.png" % n))
            if hd is not None:
                c = hd.crop((x0 * K, y0 * K, (x1 + 1) * K, (y1 + 1) * K))
                # only this cloud: clear what belongs to its neighbours
                m = Image.fromarray(((seen[y0:y1 + 1, x0:x1 + 1]) * 255).astype(np.uint8)).resize(c.size, Image.NEAREST)
                c.putalpha(Image.fromarray(np.minimum(np.asarray(c.getchannel("A")), np.asarray(m))))
                c.save(os.path.join(HD, "cloud_%d.png" % n))
            n += 1
    return n


os.makedirs(HD, exist_ok=True)
# every <id>_<layer>.png in the folder (the arena has 10: sky, far, ring,
# stands, crowd_far, crowd_mid, crowd_near, gates, near + clouds); the
# details sheet goes through backdrop_anims_from_gemini.py instead
import glob
names = sorted(os.path.basename(f)[len(ID) + 1:-4] for f in glob.glob(os.path.join(SRC, ID + "_*.png")))
for layer in [n for n in names if n != "details"] or ["sky", "far", "mid", "near", "clouds"]:
    p = os.path.join(SRC, "%s_%s.png" % (ID, layer))
    if not os.path.exists(p):
        print("missing", p)
        continue
    im = Image.open(p)
    # a long panorama (wider than 3:2) keeps its width: 240 game pixels high
    size = (round(SIZE[1] * im.width / im.height), SIZE[1]) if im.width > im.height * 1.5 else SIZE
    if layer == "sky":
        shrink(im.convert("RGB"), size).save(os.path.join(OUT, "sky.png"))
        big(im.convert("RGB"), size).save(os.path.join(HD, "sky.png"))
    elif layer == "clouds":
        k0 = key(im)
        csz = (SIZE[0], round(im.height * SIZE[0] / im.width))
        k = shrink(k0, csz)
        k.putalpha(k.getchannel("A").point(lambda v: 255 if v > 140 else 0))
        print("clouds:", split_clouds(k, big(k0, csz)))
    else:
        k0 = key(im)
        big(k0, size).save(os.path.join(HD, layer + ".png"))
        k = shrink(k0, size)
        k.putalpha(k.getchannel("A").point(lambda v: 255 if v > 140 else 0))
        k.save(os.path.join(OUT, layer + ".png"))
    print("ok", layer)
