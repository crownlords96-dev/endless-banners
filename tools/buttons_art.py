"""Cut Yahya's Gemini button set (Dec 28) into the game's button plates.

  python3 -I tools/buttons_art.py SRC_DIR OUT_DIR

SRC_DIR holds button_set.jpg: six empty buttons in one column on flat magenta, top
to bottom: main (red), main shut (iron), medium (wood), medium shut (dark iron),
tab chosen (gold), tab not chosen (dark wood). The game's buttons are wider than the
drawn ones, so each is widened by stretching only its plain stretches (ZONES, as
parts of the width): corners, gems, rivets and the middle ornament keep their shape.
Out: main.png, main_off.png, mid.png, mid_off.png, tab_on.png, tab_off.png.
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image
from hero_page_art import key, crop, runs

H = 200
# name: (width / height wanted, plain stretches)
SET = [
    ("main", 4.4, [(0.17, 0.38), (0.62, 0.83)]),
    ("main_off", 4.4, [(0.18, 0.32), (0.40, 0.60), (0.68, 0.82)]),
    ("mid", 4.3, [(0.36, 0.64)]),
    ("mid_off", 4.3, [(0.20, 0.30), (0.38, 0.62), (0.70, 0.80)]),
    ("tab_on", 0.0, []),
    ("tab_off", 0.0, []),
]


def widen(im, ratio, zones):
    want = round(im.height * ratio)
    extra = want - im.width
    if extra <= 0 or not zones:
        return im
    plain = sum(b - a for a, b in zones) * im.width
    k = (plain + extra) / plain
    parts, x = [], 0
    for a, b in zones:
        xa, xb = round(a * im.width), round(b * im.width)
        parts.append(im.crop((x, 0, xa, im.height)))
        parts.append(im.crop((xa, 0, xb, im.height)).resize((round((xb - xa) * k), im.height), Image.LANCZOS))
        x = xb
    parts.append(im.crop((x, 0, im.width, im.height)))
    out = Image.new("RGBA", (sum(p.width for p in parts), im.height), (0, 0, 0, 0))
    x = 0
    for p in parts:
        out.paste(p, (x, 0))
        x += p.width
    return out


def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    sheet = key(Image.open(os.path.join(src, "button_set.jpg")), band=8)
    rows = runs((np.asarray(sheet)[..., 3] > 40).sum(axis=1) > 20, 12)
    rows = [r for r in rows if r[1] - r[0] > 60]
    assert len(rows) == len(SET), "expected %d buttons, found %d" % (len(SET), len(rows))
    for (nm, ratio, zones), (y0, y1) in zip(SET, rows):
        im = crop(sheet.crop((0, max(0, y0 - 4), sheet.width, min(sheet.height, y1 + 4))))
        im = widen(im, ratio, zones)
        im = im.resize((max(1, round(im.width * H / im.height)), H), Image.LANCZOS)
        im.save(os.path.join(out, nm + ".png"))
        print(nm, im.size)


if __name__ == "__main__":
    main()
