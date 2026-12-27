"""Cut Yahya's Gemini parts for the Lucky Wheel (Dec 27) into game pictures.

  python3 -I tools/wheel_art.py SRC_DIR OUT_DIR

SRC_DIR holds wheel_disc.jpg (nine empty wedges), wheel_frame.jpg (the ring with
gears), wheel_hub.jpg, wheel_pointer.jpg and wheel_icons.jpg (nine prize icons in a row), all on flat magenta #FF00FF. Out come
disc.png (round, its centre in the middle), frame.png (a square whose middle is the
middle of the ring's opening), hub.png and pointer.png. Prints the numbers
scripts/wheel_page.gd needs (the opening of the frame as a share of the picture).
"""
import sys, os
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hero_page_art import key, crop, runs

ICONS = ["grand", "gold_s", "key_s", "book", "shards", "gold_l", "key_g", "gems", "effect"]

def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    disc = crop(key(Image.open(os.path.join(src, "wheel_disc.jpg")), hole=True), 0)
    side = max(disc.size)
    sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    sq.paste(disc, ((side - disc.width) // 2, (side - disc.height) // 2))
    sq.resize((1024, 1024), Image.LANCZOS).save(os.path.join(out, "disc.png"))
    # the frame: a square centred on its opening
    fr = key(Image.open(os.path.join(src, "wheel_frame.jpg")), hole=True, every=True)   # the gears' gaps too
    al = np.asarray(fr.getchannel("A"))
    cy, cx = al.shape[0] // 2, al.shape[1] // 2
    row = np.where(al[cy] > 128)[0]
    col = np.where(al[:, cx] > 128)[0]
    x0, x1 = row[row < cx].max(), row[row > cx].min()
    y0, y1 = col[col < cy].max(), col[col > cy].min()
    mx, my = (x0 + x1) / 2.0, (y0 + y1) / 2.0
    hole = ((x1 - x0) + (y1 - y0)) / 2.0
    box = fr.getchannel("A").point(lambda v: 255 if v > 10 else 0).getbbox()
    half = int(max(mx - box[0], box[2] - mx, my - box[1], box[3] - my)) + 4
    sqf = Image.new("RGBA", (half * 2, half * 2), (0, 0, 0, 0))
    sqf.paste(fr, (int(round(half - mx)), int(round(half - my))))
    sqf.resize((1280, 1280), Image.LANCZOS).save(os.path.join(out, "frame.png"))
    print("frame opening / picture side = %.4f" % (hole / (half * 2.0)))
    for nm, hh in (("hub", 320), ("pointer", 420)):
        im = crop(key(Image.open(os.path.join(src, "wheel_%s.jpg" % nm))))
        im = im.resize((max(1, round(im.width * hh / im.height)), hh), Image.LANCZOS)
        im.save(os.path.join(out, nm + ".png"))
        print(nm, im.size)

    ic = os.path.join(src, "wheel_icons.jpg")   # nine in a row, in the wheel's order
    if os.path.exists(ic):
        im = key(Image.open(ic), band=7, every=True)
        solid = np.asarray(im.getchannel("A")) > 150   # their glows touch: split on the solid part
        rows = runs(solid.any(axis=1), 8)
        y0, y1 = min(r[0] for r in rows), max(r[1] for r in rows)
        cols = [c for c in runs(solid[y0:y1].any(axis=0), 6) if c[1] - c[0] > 40]
        assert len(cols) == len(ICONS), cols
        for nm, (x0, x1) in zip(ICONS, cols):
            one = crop(im.crop((max(0, x0 - 6), max(0, y0 - 6), x1 + 6, y1 + 6)))
            side = max(one.size)
            sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
            sq.paste(one, ((side - one.width) // 2, (side - one.height) // 2))
            sq.resize((192, 192), Image.LANCZOS).save(os.path.join(out, "icon_%s.png" % nm))
        print("icons", len(cols))

if __name__ == "__main__":
    main()
