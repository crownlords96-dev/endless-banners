#!/usr/bin/env python3
"""Cut Yahya's Gemini art for the online Arena HUD (magenta background).

  python3 tools/b3d_arena_art.py SRC_DIR

SRC_DIR holds b3d_saybtn.jpg (the SAY button), b3d_bubble.jpg (speech bubble),
b3d_emotes.jpg (4 faces in a row), b3d_clock.jpg (the round clock's frame) and
b3d_feather.jpg (the eagle's feather). Writes assets/art/b3d/say_btn.png,
bubble.png, emotes.png (4 equal cells), clock.png and bits/feather.png.
"""
import sys, os
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from b3d_pop_art import key, trim, OUT

def fit(im, h):
    return im.resize((max(1, round(im.width * h / im.height)), h), Image.LANCZOS)

def main(src):
    for nm, out, h in [("b3d_saybtn", "say_btn", 128), ("b3d_bubble", "bubble", 128), ("b3d_clock", "clock", 160)]:
        p = os.path.join(src, nm + ".jpg")
        if os.path.exists(p):
            im = fit(trim(key(p)), h)
            im.save(os.path.join(OUT, out + ".png"))
            print(out, im.size)
    p = os.path.join(src, "b3d_emotes.jpg")
    if os.path.exists(p):
        d = key(p)
        n, c = 4, 160
        strip = Image.new("RGBA", (c * n, c), (0, 0, 0, 0))
        for i in range(n):
            g = trim(d.crop((d.width * i // n, 0, d.width * (i + 1) // n, d.height)))
            k = c / float(max(g.width, g.height))
            g = g.resize((max(1, int(g.width * k)), max(1, int(g.height * k))), Image.LANCZOS)
            strip.alpha_composite(g, (i * c + (c - g.width) // 2, (c - g.height) // 2))
        strip.save(os.path.join(OUT, "emotes.png"))
        print("emotes", strip.size)
    p = os.path.join(src, "b3d_feather.jpg")
    if os.path.exists(p):
        im = fit(trim(key(p)), 192)
        cell = Image.new("RGBA", (96, 192), (0, 0, 0, 0))
        im.thumbnail((96, 192), Image.LANCZOS)
        cell.alpha_composite(im, ((96 - im.width) // 2, (192 - im.height) // 2))
        cell.save(os.path.join(OUT, "bits", "feather.png"))
        print("feather", cell.size)

if __name__ == "__main__":
    main(sys.argv[1])
