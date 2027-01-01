"""Cut Yahya's Gemini count art (1, 2, 3 and FIGHT!, flat magenta background) for the
battle's opening count: assets/art/b3d/say_count1..3.png and say_fight.png.

  python3 tools/cut_count_art.py DIR     (DIR holds count_1.jpg count_2.jpg count_3.jpg count_fight.jpg)

The shared cutter keys the magenta; then the magenta that shines through the soft
flames round FIGHT! is taken out of the colour and turned into see-through.
"""
import sys, os
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from button_from_gemini import key

def unspill(im: Image.Image) -> Image.Image:
    a = np.asarray(im.convert("RGBA")).astype(np.float32) / 255.0
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    # nothing in the art is bluer than it is green (gold, bronze, steel, fire): any
    # such blue is background magenta mixed in
    t = np.clip(b - g, 0.0, 0.98)
    keep = 1.0 - t
    a[..., 0] = np.clip((r - t) / keep, 0, 1)
    a[..., 2] = np.clip((b - t) / keep, 0, 1)
    a[..., 3] = al * keep
    return Image.fromarray((a * 255 + 0.5).astype(np.uint8), "RGBA")

def main() -> None:
    src = sys.argv[1]
    out = os.path.join(os.path.dirname(__file__), "..", "assets", "art", "b3d")
    for name, to, tall in [("count_1", "say_count1", 240), ("count_2", "say_count2", 240), ("count_3", "say_count3", 240), ("count_fight", "say_fight", 300)]:
        im = key(Image.open(os.path.join(src, name + ".jpg")))
        box = im.getbbox()
        im = unspill(im.crop(box))
        w = round(im.width * tall / im.height)
        im.resize((w, tall), Image.LANCZOS).save(os.path.join(out, to + ".png"))
        print(to, w, tall)

if __name__ == "__main__":
    main()
