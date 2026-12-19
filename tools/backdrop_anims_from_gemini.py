"""Cut a Gemini details sheet (rows of animation frames on flat #00FF00) into
frame PNGs for a living battle backdrop.

    python3 tools/backdrop_anims_from_gemini.py sheet.png <backdrop id> name:y0:y1[:scale] ...

y0, y1 = the row's band as fractions of the sheet height (0..1). scale = game
pixels per sheet pixel (default: 320 / sheet width, the same scale as the
layers). Frames in a row are found by the green gaps between them; every frame
is cut to the same box (widest frame), centred on its own top part so a flag's
rod or a torch's bracket stays still while the rest moves.
Output: assets/art/backdrops/<id>/<name>_<n>.png

Free pixel (Dec 18): --hd K also saves each frame K times bigger (soft edges)
to assets/art/backdrops/<id>/hd/<name>_<n>.png; the game shows that one at
the small frame's size (scripts/hd_tex.gd). Default K = 3. --hd-only writes
only the hd frames (to add them to frames that are already cut).
"""
import os, sys
import numpy as np
from PIL import Image

args = sys.argv[1:]
HD, HD_ONLY = 3.0, "--hd-only" in args
args = [x for x in args if x != "--hd-only"]
if "--hd" in args:
    i = args.index("--hd")
    HD = float(args[i + 1])
    del args[i:i + 2]
sheet, ID = args[0], args[1]
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "art", "backdrops", ID)
os.makedirs(os.path.join(OUT, "hd"), exist_ok=True)
im = Image.open(sheet).convert("RGB")
a = np.asarray(im).astype(int)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
fg = ~((g > 150) & (g - np.maximum(r, b) > 80))
H, W = fg.shape

for spec in args[2:]:
    parts = spec.split(":")
    name, y0, y1 = parts[0], int(float(parts[1]) * H), int(float(parts[2]) * H)
    scale = float(parts[3]) if len(parts) > 3 else 320.0 / W
    band = fg[y0:y1]
    cols = band.sum(axis=0) > 2
    frames, x = [], 0
    while x < W:
        if cols[x]:
            s = x
            while x < W and cols[x]:
                x += 1
            if x - s > W * 0.02:
                frames.append((s, x))
        x += 1
    rows = band.sum(axis=1) > 0
    ys = np.where(rows)[0]
    top, bot = y0 + ys[0], y0 + ys[-1] + 1
    fw = max(e - s for s, e in frames) + 4
    for i, (s, e) in enumerate(frames):
        # centre on the top quarter of the frame (rod, bracket, head)
        sub = fg[top:top + max(4, (bot - top) // 4), s:e]
        xs = np.where(sub.any(axis=0))[0]
        cx = s + (xs[0] + xs[-1]) / 2 if len(xs) else (s + e) / 2
        box = (int(cx - fw / 2), top, int(cx + fw / 2), bot)
        crop = np.asarray(im.crop(box)).astype(int)
        cr, cg, cb = crop[..., 0], crop[..., 1], crop[..., 2]
        bg = (cg > 150) & (cg - np.maximum(cr, cb) > 80)
        soft = (~bg) & (cg - np.maximum(cr, cb) > 30)
        rgba = np.zeros((*crop.shape[:2], 4), np.uint8)
        rgba[..., :3] = crop
        rgba[..., 3] = 255
        rgba[bg, 3] = 0
        rgba[soft, 1] = np.maximum(cr, cb)[soft]
        fr = Image.fromarray(rgba, "RGBA")
        size = (max(1, round(fr.width * scale)), max(1, round(fr.height * scale)))
        if HD > 0:
            big = fr.resize((round(size[0] * HD), round(size[1] * HD)), Image.LANCZOS)
            big.save(os.path.join(OUT, "hd", "%s_%d.png" % (name, i)))
        fr = fr.resize(size, Image.BOX)
        fr.putalpha(fr.getchannel("A").point(lambda v: 255 if v > 120 else 0))
        if not HD_ONLY:
            fr.save(os.path.join(OUT, "%s_%d.png" % (name, i)))
    print(name, len(frames), "frames", fr.size)
