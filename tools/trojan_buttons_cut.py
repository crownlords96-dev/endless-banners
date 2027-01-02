#!/usr/bin/env python3
"""Cuts Yahya's Gemini sheets of the Trojan Horse buttons (magenta #FF00FF background) into single pictures.
  python3 tools/trojan_buttons_cut.py SHEET.jpg OUT_DIR name:height name:height ...
The names go by place, left to right and then down, in a 2x2 sheet; "plates" cuts the sheet of the two long
plates and the map's frame instead, "end" the sheet of the end page's parts.
  python3 tools/trojan_buttons_cut.py loop PAGE.gif OUT.webp     the moving backdrop as one sheet of 6 x 4 frames"""
import sys
import numpy as np
from PIL import Image
def key(im):
    p = np.asarray(im.convert("RGB")).astype(float); m = np.minimum(p[..., 0], p[..., 2]) - p[..., 1]      # how magenta it is; the art has none
    a = np.clip(1 - (m - 28) / (205 - 28), 0, 1); q = np.maximum(a, .02)[..., None]
    c = np.clip((p - (1 - a[..., None]) * np.array([255., 0, 255.])) / q, 0, 255)
    # a soft edge keeps no pink: red and blue never above what its bronze neighbours have
    soft = (a < .98) & (np.minimum(c[..., 0], c[..., 2]) > c[..., 1]); c[..., 2][soft] = np.minimum(c[..., 2], c[..., 1])[soft]
    return np.dstack([c, a * 255]).astype("uint8")
def cut(z, box, h, path):
    x0, y0, x1, y1 = box; z = z[y0:y1, x0:x1]; ys, xs = np.where(z[..., 3] > 60); z = z[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    f = z.astype(float); f[..., :3] *= f[..., 3:] / 255      # shrink with the colour weighed by what is seen
    w = max(1, round(z.shape[1] * h / z.shape[0])); ch = [np.asarray(Image.fromarray(f[..., i].astype("float32")).resize((w, h), Image.LANCZOS)) for i in range(4)]
    o = np.dstack(ch); o[..., :3] = o[..., :3] / np.maximum(o[..., 3:], 1) * 255; Image.fromarray(np.clip(o, 0, 255).astype("uint8")).save(path, optimize=True); print(path, w, h)
if sys.argv[1] == "loop":
    import glob, subprocess, tempfile
    d = tempfile.mkdtemp(); subprocess.run(["ffmpeg", "-loglevel", "error", "-i", sys.argv[2], "-vf", "nlmeans=s=2.2:p=5:r=9", d + "/%02d.png"], check=True)     # a GIF is speckled
    f = [np.asarray(Image.open(p).convert("RGB")).astype(float) for p in sorted(glob.glob(d + "/*.png"))]; n = 24; x = len(f) - n
    f = [f[n + i] * (1 - (i + 1) / (x + 1)) + f[i] * ((i + 1) / (x + 1)) if i < x else f[i] for i in range(n)]                  # its end flows into its beginning
    h, w = f[0].shape[:2]; o = np.zeros((h * 4, w * 6, 3)); [o.__setitem__((slice(i // 6 * h, i // 6 * h + h), slice(i % 6 * w, i % 6 * w + w)), q) for i, q in enumerate(f)]
    Image.fromarray(o.clip(0, 255).astype("uint8")).save(sys.argv[3], quality=86, method=6); sys.exit()
im = Image.open(sys.argv[1]); z = key(im); W, H = im.size; out = sys.argv[2]
if sys.argv[3] == "plates":
    boxes = [(0, 0, W // 2, H // 2), (0, H // 2, W // 2, H), (W // 2, 0, W, H)]; names = ["say:96", "say_on:96", "map_frame:400"]
elif sys.argv[3] == "end":      # the parts of the end page
    boxes = [(0, 0, W, 495), (0, 495, W, 925), (0, 925, 520, 1595), (1400, 1340, 1932, 1595)] + [(60 + i * 279, 1600, 339 + i * 279, 1890) for i in range(5)] + [(1490, 1640, 1932, 1890)]
    boxes = [tuple(round(v * W / 1932) if v not in (W, H) else v for v in b) for b in boxes]      # measured on a picture 1932 wide
    names = ["win_title:240", "lose_title:240", "win_panel:560", "win_plate:176", "ic_sword:96", "ic_horse:96", "ic_shield:96", "ic_wheel:96", "ic_best:96", "win_crown:80"]
else: boxes = [(0, 0, W // 2, H // 2), (W // 2, 0, W, H // 2), (0, H // 2, W // 2, H), (W // 2, H // 2, W, H)]; names = sys.argv[3:]
for b, n in zip(boxes, names): n, h = n.split(":"); cut(z, b, int(h), "%s/%s.png" % (out, n))
