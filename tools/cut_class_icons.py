"""Cut the five class icons (knight, infantry, spears, shooters, armored) out of
Yahya's green-screen sheet tools/icon_src/class_icons_src.png into
assets/icons/<class>.png. Each icon is squared, snapped to a native pixel grid
by tools/pixelate.py's steps and stored 2x (nearest) so it stays crisp.
Run from the repo root:  /tmp/rv/bin/python tools/cut_class_icons.py
"""
import sys
from PIL import Image

sys.path.insert(0, "tools")
from pixelate import key_green  # noqa: E402

SRC = "tools/icon_src/class_icons_src.png"
ORDER = ["knight", "infantry", "spears", "shooters", "armored"]
NATIVE = 36   # pixels across one icon in the source art
SCALE = 2


def main():
    im = key_green(Image.open(SRC))
    a = im.split()[3]
    w, h = im.size
    cols = [any(a.getpixel((x, y)) > 0 for y in range(0, h, 3)) for x in range(w)]
    runs, x = [], 0
    while x < w:
        if cols[x]:
            s = x
            while x < w and cols[x]:
                x += 1
            runs.append((s, x))
        x += 1
    # merge runs closer than 40 px (parts of one icon)
    merged = []
    for r in runs:
        if merged and r[0] - merged[-1][1] < 40:
            merged[-1] = (merged[-1][0], r[1])
        else:
            merged.append(r)
    merged = [r for r in merged if r[1] - r[0] > 60]
    assert len(merged) == 5, merged
    for name, (x0, x1) in zip(ORDER, merged):
        part = im.crop((x0, 0, x1, h))
        bb = part.getbbox()
        part = part.crop(bb)
        side = max(part.size)
        sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
        sq.paste(part, ((side - part.width) // 2, (side - part.height) // 2))
        pad = side // 16
        big = Image.new("RGBA", (side + pad * 2, side + pad * 2), (0, 0, 0, 0))
        big.paste(sq, (pad, pad))
        small = big.resize((NATIVE, NATIVE), Image.BOX)
        # hard alpha: pixel art has no soft edges
        px = small.load()
        for yy in range(NATIVE):
            for xx in range(NATIVE):
                r, g, b, al = px[xx, yy]
                px[xx, yy] = (r, g, b, 255) if al >= 110 else (0, 0, 0, 0)
        small = small.resize((NATIVE * SCALE, NATIVE * SCALE), Image.NEAREST)
        small.save("assets/icons/%s.png" % name)
        print("wrote", name, small.size)


main()
