"""Cut Yahya's Gemini Arena art (magenta #FF00FF sheets) into game pictures.

python3 tools/cut_arena_art.py <emblems.jpg> <searching.jpg> <arena_bg.jpg>
-> assets/art/arena/rank_<tier>.png, search_<n>.png, arena_bg.jpg

python3 tools/cut_arena_art.py --page <icons> <competition_bg> <top3> <row_plate> <torch>
-> icon_<name>.png, competition_bg.jpg, top_<metal>.png, row_plate.png, flame_<n>.png
"""
import sys
import numpy as np
from PIL import Image

OUT = "assets/art/arena/"
TIERS = ["bronze", "silver", "gold", "platinum", "diamond", "crown"]


def key(path):
    im = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
    m = np.array([255.0, 0.0, 255.0])
    # how far from magenta: green up, or red/blue down
    d = np.maximum(im[..., 1], np.maximum(255 - im[..., 0], 255 - im[..., 2]))
    a = np.clip((d - 45.0) / 70.0, 0.0, 1.0)
    # take the magenta out of the soft edge pixels
    aa = np.maximum(a, 1e-3)[..., None]
    rgb = np.clip((im - (1 - aa) * m) / aa, 0, 255)
    return np.dstack([rgb, a * 255]).astype(np.uint8)


def blobs(rgba, n, gap=12):
    """The n biggest columns of art, left to right."""
    cols = rgba[..., 3].max(axis=0) > 128
    runs, x = [], 0
    while x < len(cols):
        if cols[x]:
            s = x
            while x < len(cols) and cols[x]:
                x += 1
            runs.append((s, x))
        x += 1
    # join runs split by tiny gaps, then keep the n widest
    merged = []
    for r in runs:
        if merged and r[0] - merged[-1][1] < gap:
            merged[-1] = (merged[-1][0], r[1])
        else:
            merged.append(r)
    merged = sorted(sorted(merged, key=lambda r: r[1] - r[0])[-n:])
    out = []
    for s, e in merged:
        part = rgba[:, s:e]
        rows = np.where(part[..., 3].max(axis=1) > 128)[0]
        out.append(Image.fromarray(part[rows[0]:rows[-1] + 1]))
    return out


def fit(img, size):
    w, h = img.size
    k = size / max(w, h)
    img = img.resize((max(1, round(w * k)), max(1, round(h * k))), Image.LANCZOS)
    c = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    c.paste(img, ((size - img.width) // 2, (size - img.height) // 2))
    return c


if __name__ == "__main__" and sys.argv[1] != "--page":
  emb, srch, bg = sys.argv[1:4]
  for name, im in zip(TIERS, blobs(key(emb), 6)):
      fit(im, 192).save(OUT + "rank_%s.png" % name)
  for i, im in enumerate(blobs(key(srch), 8)):
      fit(im, 160).save(OUT + "search_%d.png" % i)
  Image.open(bg).convert("RGB").resize((1280, 720), Image.LANCZOS).save(OUT + "arena_bg.jpg", quality=90)
  print("ok")


def cut_page_art(icons, comp_bg, top3, plate, torch):
    """Second batch: python3 tools/cut_arena_art.py --page <icons> <comp_bg> <top3> <plate> <torch>"""
    for name, im in zip(["find", "friend", "trophy", "chest", "hourglass", "online"], blobs(key(icons), 6, gap=40)):
        fit(im, 128).save(OUT + "icon_%s.png" % name)
    Image.open(comp_bg).convert("RGB").resize((1280, 720), Image.LANCZOS).save(OUT + "competition_bg.jpg", quality=90)
    for name, im in zip(["gold", "silver", "bronze"], blobs(key(top3), 3)):
        fit(im, 192).save(OUT + "top_%s.png" % name)
    p = blobs(key(plate), 1)[0]
    p.resize((360, round(p.height * 360 / p.width)), Image.LANCZOS).save(OUT + "row_plate.png")
    # torch: same box for every frame so the iron holder stays still
    t = key(torch)
    rows = np.where(t[..., 3].max(axis=1) > 128)[0]
    t = t[rows[0]:rows[-1] + 1]
    runs = blobs(t, 8)
    cols = t[..., 3].max(axis=0) > 128
    xs = np.where(cols)[0]
    w = t.shape[1] / 8.0
    for i in range(8):
        part = Image.fromarray(t[:, int(i * w):int((i + 1) * w)])
        fr = fit(part, 128)
        # only the flame: it sits on the iron holders painted in competition_bg
        fr.crop((36, 0, 84, 55)).save(OUT + "flame_%d.png" % i)


if __name__ == "__main__" and sys.argv[1] == "--page":
    cut_page_art(*sys.argv[2:7])
    print("ok")
