"""Cut Yahya's Gemini parts for the Archery Range page (Dec 27) into game pictures.

  python3 -I tools/range_art.py SRC_DIR OUT_DIR

SRC_DIR holds range_title.jpg (sign + ribbon), range_plates.jpg (name plaque, counter
box, result ribbon, rules panel), range_prizes.jpg (prize panel, tier row, selected
tier row, four tiles), range_start.jpg (red + grey button) and range_icons.jpg (two
rows of six), all on flat magenta #FF00FF. Every separate thing on a sheet is found
by itself (touching pixels), then named top to bottom, left to right.
"""
import sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hero_page_art import key, crop

ICONS = ["gold", "iron", "silver", "stone", "wood", "whet", "bp", "badge_master", "badge_sharp", "badge_marks", "badge_recruit", "bow"]

def things(src, n, rows):
    """The n biggest separate things; rows = how many per row, top to bottom."""
    im = key(Image.open(src), band=8, every=True)
    # touching pixels, found on a quarter-size mask
    small = im.getchannel("A").resize((im.width // 4, im.height // 4), Image.BILINEAR).point(lambda v: 255 if v > 60 else 0)
    lab = small.copy()
    found = []          # (size, label, box)
    nxt = 1
    arr = np.asarray(lab)
    while nxt < 250:
        ys, xs = np.nonzero(arr == 255)
        if len(ys) == 0:
            break
        ImageDraw.floodfill(lab, (int(xs[0]), int(ys[0])), nxt, thresh=0)
        arr = np.asarray(lab)
        yy, xx = np.nonzero(arr == nxt)
        found.append((len(yy), nxt, (yy.min() * 4, xx.min() * 4, (yy.max() + 1) * 4, (xx.max() + 1) * 4)))
        nxt += 1
    got = [(b[0], b[1], b[2], b[3], i) for _, i, b in sorted(found, reverse=True)[:n]]
    assert len(got) == n, (src, len(got))
    got.sort(key=lambda b: b[0] + b[2])          # by height on the sheet
    out, at = [], 0
    for r in rows:
        row = sorted(got[at:at + r], key=lambda b: b[1])
        at += r
        for y0, x0, y1, x1, i in row:
            pad = 12
            box = (max(0, x0 - pad), max(0, y0 - pad), min(im.width, x1 + pad), min(im.height, y1 + pad))
            piece = im.crop(box)
            # only this thing: its neighbours' pixels inside the box go
            mine = lab.point(lambda v, i=i: 255 if v == i else 0).filter(ImageFilter.MaxFilter(7)).resize(im.size, Image.NEAREST).crop(box)
            a = np.asarray(piece).copy()
            a[..., 3] = np.where(np.asarray(mine) > 0, a[..., 3], 0)
            out.append(crop(Image.fromarray(a, "RGBA")))
    return out

def no_flags(src):
    """The title sheet without the two red flags behind the sign (Yahya, Dec 27: the
    background already has flags). Keeps the board, its side jewels, the crown plate,
    the bottom ornament and the ribbon; points are on a 2000-wide sheet."""
    im = Image.open(src).convert("RGB")
    k = im.width / 2000.0
    keep = Image.new("L", im.size, 0)
    d = ImageDraw.Draw(keep)
    P = lambda pts: [(x * k, y * k) for x, y in pts]
    d.polygon(P([(356, 362), (1644, 362), (1644, 478), (1700, 560), (1644, 642), (1644, 770), (356, 770), (356, 642), (300, 560), (356, 478)]), fill=255)
    d.polygon(P([(600, 362), (600, 305), (760, 305), (760, 275), (900, 150), (1100, 150), (1240, 275), (1240, 305), (1400, 305), (1400, 362)]), fill=255)
    d.polygon(P([(770, 770), (1230, 770), (1230, 800), (1100, 822), (900, 822), (770, 800)]), fill=255)
    d.polygon(P([(490, 835), (566, 835), (566, 790), (880, 790), (880, 830), (1120, 830), (1120, 790), (1434, 790), (1434, 835), (1510, 835), (1510, 1000), (490, 1000)]), fill=255)
    out = Image.composite(im, Image.new("RGB", im.size, (255, 0, 255)), keep)
    tmp = os.path.join(os.environ.get("TMPDIR", "/tmp"), "range_title_no_flags.png")
    out.save(tmp)
    return tmp

def save(im, path, hh=None, ww=None):
    if hh:
        im = im.resize((max(1, round(im.width * hh / im.height)), hh), Image.LANCZOS)
    if ww:
        im = im.resize((ww, max(1, round(im.height * ww / im.width))), Image.LANCZOS)
    im.save(path)
    print(os.path.basename(path), im.size)

def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    j = lambda n: os.path.join(src, n)
    o = lambda n: os.path.join(out, n + ".png")
    sign, ribbon = things(no_flags(j("range_title.jpg")), 2, [1, 1])
    save(sign, o("title"), ww=760)
    save(ribbon, o("title_ribbon"), ww=640)
    for nm, im, w in zip(["plaque", "counter", "result", "rules"], things(j("range_plates.jpg"), 4, [1, 1, 1, 1]), [520, 360, 700, 700]):
        save(im, o(nm), ww=w)
    pr = things(j("range_prizes.jpg"), 7, [1, 1, 1, 4])
    for nm, im, w in zip(["panel", "tier", "tier_on", "tile_yellow", "tile_grey", "tile_blue", "tile_green"], pr, [640, 600, 600, 96, 96, 96, 96]):
        save(im, o(nm), ww=w)
    for nm, im in zip(["btn_start", "btn_off"], things(j("range_start.jpg"), 2, [1, 1])):
        save(im, o(nm), ww=760)
    for nm, im in zip(ICONS, things(j("range_icons.jpg"), 12, [6, 6])):
        side = max(im.size)
        sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
        sq.paste(im, ((side - im.width) // 2, (side - im.height) // 2))
        sq.resize((160, 160), Image.LANCZOS).save(o("icon_" + nm))
    print("icons", len(ICONS))

if __name__ == "__main__":
    main()
