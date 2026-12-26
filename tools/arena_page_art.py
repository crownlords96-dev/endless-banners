"""Cut Yahya's Gemini parts for the Arena page (Dec 26) into game pictures.

  python3 -I tools/arena_page_art.py SRC_DIR OUT_DIR

SRC_DIR holds arena_bg.gif, arena_art_1v1.gif, arena_art_2v2.gif, arena_art_4v4.gif (640x360, 30 frames),
arena_topbar.jpg, arena_card_big.jpg, arena_card_small.jpg, arena_btn_fight.jpg,
arena_btn_wood.jpg, arena_comp_plate.jpg, arena_rank_plate.jpg, arena_ranks.jpg,
arena_search.jpg
(flat magenta #FF00FF behind every cut-out). The moving pictures become one sheet
of COLS x ROWS frames, the cut-outs clean PNGs.
"""
import sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

COLS, ROWS = 6, 5
TIERS = ["bronze", "silver", "gold", "platinum", "diamond", "crown"]

def key(im, band=9, hole=False, fade_from=None):
    """Magenta that touches the outside (or the hole) goes; in a band around it the
    pink spill and glow are un-mixed into see-through colour. fade_from (0..1 of the
    width): right of it every pixel is un-mixed (a plate that fades out)."""
    im = im.convert("RGB")
    a = np.asarray(im, dtype=np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    strict = ((r > 185) & (b > 185) & (g < 95)).astype(np.uint8) * 255
    mask = Image.fromarray(strict).copy()
    w, h = im.size
    seeds = [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1), (w // 2, 0), (w // 2, h - 1)]
    if hole:
        seeds.append((w // 2, h // 2))
    for sd in seeds:
        if mask.getpixel(sd) == 255:
            ImageDraw.floodfill(mask, sd, 128, thresh=0)
    bg = np.asarray(mask) == 128
    near = np.asarray(Image.fromarray(bg.astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(band * 2 + 1))) > 0
    if fade_from is not None:
        near[:, int(w * fade_from):] = True
    # how much magenta is in the pixel
    m = np.clip((np.minimum(r, b) - g) / 255.0, 0.0, 1.0)
    al = np.ones((h, w), dtype=np.float32)
    al[near] = 1.0 - m[near]
    al[bg] = 0.0
    al = np.where(al < 0.06, 0.0, al)
    out = a.copy()
    k = np.clip(al, 0.06, 1.0)[..., None]
    mag = np.array([255.0, 0.0, 255.0], dtype=np.float32)
    un = (a - (1.0 - k) * mag) / k
    out[near] = un[near]
    out = np.clip(out, 0, 255)
    rgba = np.dstack([out, al * 255.0]).astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")

def crop(im, pad=2):
    box = im.getchannel("A").point(lambda v: 255 if v > 10 else 0).getbbox()
    box = (max(0, box[0] - pad), max(0, box[1] - pad), min(im.width, box[2] + pad), min(im.height, box[3] + pad))
    return im.crop(box)

def fit_h(im, hh):
    return im.resize((max(1, round(im.width * hh / im.height)), hh), Image.LANCZOS)

def despill(im, ramp=None):
    """Pink left inside a plate (a baked glow) turns back to wood; ramp (x0, x1 of the
    width): our own fade to nothing between them."""
    a = np.asarray(im, dtype=np.float32).copy()
    g = a[..., 1]
    a[..., 2] = np.minimum(a[..., 2], g)
    a[..., 0] = np.minimum(a[..., 0], g * 1.6 + 20)
    if ramp:
        x = np.linspace(0.0, 1.0, im.width)[None, :]
        a[..., 3] *= np.clip((ramp[1] - x) / (ramp[1] - ramp[0]), 0.0, 1.0)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")

def cut(src, out, hh, spill=False, ramp=None, **kw):
    im = crop(key(Image.open(src), **kw))
    if spill:
        im = crop(despill(im, ramp))
    im = fit_h(im, hh)
    im.save(out)
    print(os.path.basename(out), im.size)

def sheet(src, out):
    g = Image.open(src)
    n = min(g.n_frames, COLS * ROWS)
    fw, fh = g.size
    sh = Image.new("RGB", (fw * COLS, fh * ROWS))
    for i in range(COLS * ROWS):
        g.seek(min(i, n - 1))
        sh.paste(g.convert("RGB"), ((i % COLS) * fw, (i // COLS) * fh))
    sh.save(out, quality=90)
    print(os.path.basename(out), sh.size, n, "frames")

def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    for nm in ("bg", "art_1v1", "art_2v2", "art_4v4"):
        sheet(os.path.join(src, "arena_%s.gif" % nm), os.path.join(out, "%s.jpg" % nm))
    cut(os.path.join(src, "arena_topbar.jpg"), os.path.join(out, "topbar.png"), 150, band=14)
    cut(os.path.join(src, "arena_card_big.jpg"), os.path.join(out, "card_big.png"), 640, hole=True)
    cut(os.path.join(src, "arena_card_small.jpg"), os.path.join(out, "card_small.png"), 800, hole=True)
    cut(os.path.join(src, "arena_btn_fight.jpg"), os.path.join(out, "btn_fight.png"), 200)
    cut(os.path.join(src, "arena_btn_wood.jpg"), os.path.join(out, "btn_wood.png"), 150)
    cut(os.path.join(src, "arena_comp_plate.jpg"), os.path.join(out, "comp_plate.png"), 150, band=20, spill=True)
    cut(os.path.join(src, "arena_rank_plate.jpg"), os.path.join(out, "rank_plate.png"), 200, fade_from=0.62, spill=True, ramp=(0.72, 1.0))
    if os.path.exists(os.path.join(src, "arena_search.jpg")):
        cut(os.path.join(src, "arena_search.jpg"), os.path.join(out, "search.png"), 256)
    # six badges in one row
    row = crop(key(Image.open(os.path.join(src, "arena_ranks.jpg")), band=16), 0)
    cols = np.asarray(row.getchannel("A")).max(axis=0) > 40
    runs, st = [], None
    for x, on in enumerate(cols):
        if on and st is None:
            st = x
        if not on and st is not None:
            if x - st > 30:
                runs.append((st, x))
            st = None
    if st is not None:
        runs.append((st, len(cols)))
    assert len(runs) == 6, runs
    for (x0, x1), nm in zip(runs, TIERS):
        bd = crop(row.crop((max(0, x0 - 8), 0, min(row.width, x1 + 8), row.height)))
        side = max(bd.size)
        sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
        sq.paste(bd, ((side - bd.width) // 2, side - bd.height))
        sq = sq.resize((256, 256), Image.LANCZOS)
        sq.save(os.path.join(out, "rank_%s.png" % nm))
    print("ranks", runs)

if __name__ == "__main__":
    main()
