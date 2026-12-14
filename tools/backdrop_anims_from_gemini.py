"""Cut a Gemini details sheet (rows of animation frames on flat #00FF00) into
frame PNGs for a living battle backdrop.

    python3 tools/backdrop_anims_from_gemini.py sheet.png <backdrop id> name:y0:y1[:scale] ...

y0, y1 = the row's band as fractions of the sheet height (0..1). scale = game
pixels per sheet pixel (default: 320 / sheet width, the same scale as the
layers). Frames in a row are found by the green gaps between them; every frame
is cut to the same box (widest frame), centred on its own top part so a flag's
rod or a torch's bracket stays still while the rest moves.
Output: assets/art/backdrops/<id>/<name>_<n>.png
"""
import os, sys
import numpy as np
from PIL import Image

sheet, ID = sys.argv[1], sys.argv[2]
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "art", "backdrops", ID)
os.makedirs(OUT, exist_ok=True)
im = Image.open(sheet).convert("RGB")
a = np.asarray(im).astype(int)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
fg = ~((g > 150) & (g - np.maximum(r, b) > 80))
H, W = fg.shape

for spec in sys.argv[3:]:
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
        fr = fr.resize(size, Image.BOX)
        fr.putalpha(fr.getchannel("A").point(lambda v: 255 if v > 120 else 0))
        fr.save(os.path.join(OUT, "%s_%d.png" % (name, i)))
    print(name, len(frames), "frames", fr.size)
