"""Cut Yahya's Gemini parts for the Hero page (Dec 26) into game pictures.

  python3 -I tools/hero_page_art.py SRC_DIR OUT_DIR

SRC_DIR holds hero_topbar.jpg, hero_frame.jpg, hero_plate.jpg, hero_stats_panel.jpg,
hero_stat_row.jpg, hero_icons_facts.jpg (6 in a row) and hero_icons_stats.jpg (two rows
of 6), all on flat magenta #FF00FF. Out come clean PNGs: topbar, frame, plate,
stats_panel, stat_row, fact_<name>, stat_<name>.
"""
import sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

FACTS = ["name", "civ", "power", "level", "wins", "boss"]
STATS = ["hp", "atk", "def", "crit", "cd", "gold", "xp", "leech", "skill", "guard", "start", "potions"]

def key(im, band=9, hole=False, fade_from=None, every=False):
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
    if every:   # icons: magenta shut inside a ring or a wreath goes too
        bg = np.asarray(mask) > 0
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


def runs(on, gap):
    """Stretches of True in a 1-D mask, joined over holes shorter than `gap`."""
    out, a, last = [], None, None
    for i, v in enumerate(on):
        if v:
            if a is None:
                a = i
            elif i - last > gap:
                out.append((a, last + 1))
                a = i
            last = i
    if a is not None:
        out.append((a, last + 1))
    return out

def icons(src, out, names, rows, px):
    im = key(Image.open(src), band=7, every=True)
    al = np.asarray(im.getchannel("A")) > 40
    bands = runs(al.any(axis=1), 40)
    assert len(bands) == rows, (src, bands)
    i = 0
    for y0, y1 in bands:
        cols = runs(al[y0:y1].any(axis=0), 40)
        assert len(cols) == len(names) // rows, (src, cols)
        for x0, x1 in cols:
            ic = crop(im.crop((x0, y0, x1, y1)))
            side = max(ic.size)
            sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
            sq.paste(ic, ((side - ic.width) // 2, (side - ic.height) // 2))
            sq = sq.resize((px, px), Image.LANCZOS)
            sq.save(os.path.join(out, names[i] + ".png"))
            i += 1
    print(os.path.basename(src), i, "icons")

def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    j = lambda n: os.path.join(src, n)
    o = lambda n: os.path.join(out, n)
    cut(j("hero_topbar.jpg"), o("topbar.png"), 120, band=12)
    cut(j("hero_frame.jpg"), o("frame.png"), 1125, hole=True, band=6)
    cut(j("hero_plate.jpg"), o("plate.png"), 300)
    cut(j("hero_stats_panel.jpg"), o("stats_panel.png"), 240)
    cut(j("hero_stat_row.jpg"), o("stat_row.png"), 110)
    icons(j("hero_icons_facts.jpg"), out, ["fact_" + n for n in FACTS], 1, 160)
    icons(j("hero_icons_stats.jpg"), out, ["stat_" + n for n in STATS], 2, 96)

if __name__ == "__main__":
    main()
