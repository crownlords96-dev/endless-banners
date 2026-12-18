"""Cut Yahya's Gemini currency art (green #00FF00 backgrounds) into game icons.

tools/icon_src/currency_gold_src.png -> assets/icons/gold.png          (coin, 64 px)
tools/icon_src/currency_gem_src.png  -> assets/icons/gem_currency.png  (ruby, 64 px)
tools/icon_src/gem_packs_src.png     -> assets/art/store/gems_1..6.png (96 px)
tools/icon_src/gold_packs_src.png    -> assets/art/store/gold_1..4.png (96 px)
tools/icon_src/store_rail_src.png    -> assets/art/store/rail_<tab>.png (store side menu, 64 px)
tools/icon_src/store_chips_src.png   -> assets/art/store/chip_off.png / chip_on.png (class chips, 48 px)
tools/icon_src/store_ribbons_src.png -> assets/art/store/section_<tier>.png (group title ribbons, 48 px tall)
Run: python3 tools/cut_currency_icons.py
"""
from PIL import Image
import numpy as np
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "tools", "icon_src")


def key(im):
    a = np.array(im.convert("RGBA")).astype(np.int32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    green = (g > 150) & (g - np.maximum(r, b) > 70)
    # soft green edge / glow: green leads the other channels
    lead = g - np.maximum(r, b)
    a[..., 3] = np.where(green, 0, 255)
    # despill: green never above the brighter of red / blue
    spill = lead > 0
    a[..., 1] = np.where(spill & ~green, np.maximum(r, b), g)
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))


def fit(im, size):
    bb = im.getchannel("A").getbbox()
    im = im.crop(bb)
    s = size / max(im.size)
    im = im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(im, ((size - im.width) // 2, (size - im.height) // 2))
    a = np.array(out)
    a[..., 3] = np.where(a[..., 3] > 110, 255, 0)
    return Image.fromarray(a)


def split(im, n):
    """The n widest groups of opaque columns, left to right."""
    al = np.array(im.getchannel("A")) > 0
    cols = al.any(axis=0)
    runs, start = [], None
    for x, c in enumerate(list(cols) + [False]):
        if c and start is None:
            start = x
        elif not c and start is not None:
            runs.append((start, x))
            start = None
    runs = sorted(sorted(runs, key=lambda r: r[0] - r[1])[:n])
    return [im.crop((x0, 0, x1, im.height)) for x0, x1 in runs]


def main():
    fit(key(Image.open(os.path.join(SRC, "currency_gold_src.png"))), 64).save(os.path.join(ROOT, "assets/icons/gold.png"))
    fit(key(Image.open(os.path.join(SRC, "currency_gem_src.png"))), 64).save(os.path.join(ROOT, "assets/icons/gem_currency.png"))
    for name, n in [("gem_packs_src.png", 6), ("gold_packs_src.png", 4)]:
        parts = split(key(Image.open(os.path.join(SRC, name))), n)
        assert len(parts) == n, (name, len(parts))
        pre = "gems" if name.startswith("gem") else "gold"
        for i, p in enumerate(parts):
            fit(p, 96).save(os.path.join(ROOT, "assets/art/store/%s_%d.png" % (pre, i + 1)))
    rail = split(key(Image.open(os.path.join(SRC, "store_rail_src.png"))), 5)
    assert len(rail) == 5, len(rail)
    for tab, p in zip(["chests", "leaders", "weapons", "moves", "effects"], rail):
        fit(p, 64).save(os.path.join(ROOT, "assets/art/store/rail_%s.png" % tab))
    chips = split(key(Image.open(os.path.join(SRC, "store_chips_src.png"))), 2)
    assert len(chips) == 2, len(chips)
    for nm, p in zip(["off", "on"], chips):
        fit(p, 48).save(os.path.join(ROOT, "assets/art/store/chip_%s.png" % nm))
    # tier ribbons, stacked top to bottom: Royal (3), Mythic (2), Legendary (1), Epic (0)
    rib = key(Image.open(os.path.join(SRC, "store_ribbons_src.png")))
    rows = split(rib.transpose(Image.Transpose.TRANSPOSE), 4)
    assert len(rows) == 4, len(rows)
    for tier, r in zip([3, 2, 1, 0], rows):
        r = r.transpose(Image.Transpose.TRANSPOSE)
        r = r.crop(r.getchannel("A").getbbox())
        h = 48
        w = round(r.width * h / r.height)
        r = r.resize((w, h), Image.LANCZOS)
        a = np.array(r)
        a[..., 3] = np.where(a[..., 3] > 110, 255, 0)
        Image.fromarray(a).save(os.path.join(ROOT, "assets/art/store/section_%d.png" % tier))
    print("ok")


if __name__ == "__main__":
    main()
