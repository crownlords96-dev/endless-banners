"""Cut the hero-creation look icons out of Yahya's green-screen Gemini sheets:
tools/icon_src/face_icons_src.png  -> assets/icons/face_<id>.png  (6 faces)
tools/icon_src/beard_icons_src.png -> assets/icons/beard_<id>.png (5 beards)
tools/icon_src/stat_icons_src.png  -> assets/icons/stat_<id>.png  (6 class-info stat icons, 24 px grid)
Same method as tools/cut_class_icons.py: green key, square, 40 px native grid, 2x nearest.
Run from the repo root:  /tmp/rv/bin/python tools/cut_look_icons.py
"""
import sys
from PIL import Image

sys.path.insert(0, "tools")
from pixelate import key_green  # noqa: E402

SHEETS = [
    ("tools/icon_src/face_icons_src.png", "face", ["arab", "persian", "somali", "chinese", "russian", "western"]),
    ("tools/icon_src/beard_icons_src.png", "beard", ["none", "stubble", "goatee", "short", "full"]),
    ("tools/icon_src/stat_icons_src.png", "stat", ["hp", "atk", "def", "skill", "beats", "weak"], 24, 60, 0),
]
NATIVE = 40
SCALE = 2


def cut(src, prefix, order, native=NATIVE, gap=25, padk=16):
    NATIVE = native
    im = key_green(Image.open(src))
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
    merged = []
    for r in runs:
        if merged and r[0] - merged[-1][1] < gap:
            merged[-1] = (merged[-1][0], r[1])
        else:
            merged.append(r)
    merged = [r for r in merged if r[1] - r[0] > 60]
    assert len(merged) == len(order), merged
    for name, (x0, x1) in zip(order, merged):
        part = im.crop((x0, 0, x1, h))
        part = part.crop(part.getbbox())
        side = max(part.size)
        sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
        sq.paste(part, ((side - part.width) // 2, (side - part.height) // 2))
        pad = side // padk if padk else 0
        big = Image.new("RGBA", (side + pad * 2, side + pad * 2), (0, 0, 0, 0))
        big.paste(sq, (pad, pad))
        small = big.resize((NATIVE, NATIVE), Image.BOX)
        px = small.load()
        for yy in range(NATIVE):
            for xx in range(NATIVE):
                r, g, b, al = px[xx, yy]
                px[xx, yy] = (r, g, b, 255) if al >= 110 else (0, 0, 0, 0)
        small = small.resize((NATIVE * SCALE, NATIVE * SCALE), Image.NEAREST)
        small.save("assets/icons/%s_%s.png" % (prefix, name))
        print("wrote", prefix, name)


for s in SHEETS:
    cut(*s)
