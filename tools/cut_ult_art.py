"""Cut Yahya's Gemini ultimate-skill art (black-background glow pictures).

python tools/cut_ult_art.py <who> <summon> <burst> <shield> <aura> <banner>

  summon  one still (giant object, upright)        -> summon.png  (512 tall)
  burst   8 frames in a 4x2 grid (or one row of 8)  -> burst.png   (8 x 256 strip)
  shield  one still (dome / oval)                   -> shield.png  (400 wide)
  aura    8 frames in a 4x2 grid (or one row of 8)  -> aura.png    (8 x 256 strip)
  banner  one still on flat magenta                 -> assets/art/ui/ult_banner.png (640 wide)

Glow pictures stay on black (drawn with additive blend in game); the dark floor
of the JPEG is pulled down so no faint box shows. Output: assets/art/fx/ult/<who>/.
"""
import sys, os
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def floor_black(im, floor=26):
    a = np.asarray(im.convert('RGB')).astype(np.float32)
    a = np.clip((a - floor) * 255.0 / (255.0 - floor), 0, 255)
    return Image.fromarray(a.astype(np.uint8))


def bbox_bright(im, thr=18, pad=8):
    a = np.asarray(im.convert('L'))
    ys, xs = np.where(a > thr)
    if len(xs) == 0:
        return (0, 0, im.width, im.height)
    return (max(0, xs.min() - pad), max(0, ys.min() - pad), min(im.width, xs.max() + pad), min(im.height, ys.max() + pad))


def still(src, out, h=None, w=None):
    im = floor_black(Image.open(src))
    im = im.crop(bbox_bright(im))
    if h:
        im = im.resize((round(im.width * h / im.height), h), Image.LANCZOS)
    if w:
        im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
    im.save(out)
    print(out, im.size)


def frames(src, out, cell=256):
    im = floor_black(Image.open(src))
    cols, rows = (4, 2) if im.width / im.height < 3 else (8, 1)
    cw, ch = im.width / cols, im.height / rows
    cells = [im.crop((round(c * cw), round(r * ch), round((c + 1) * cw), round((r + 1) * ch))) for r in range(rows) for c in range(cols)]
    # one shared scale so the frames keep their sizes against each other
    side = max(max(c.width, c.height) for c in cells)
    strip = Image.new('RGB', (cell * len(cells), cell))
    for i, c in enumerate(cells):
        sq = Image.new('RGB', (side, side))
        sq.paste(c, ((side - c.width) // 2, (side - c.height) // 2))
        strip.paste(sq.resize((cell, cell), Image.LANCZOS), (i * cell, 0))
    strip.save(out)
    print(out, strip.size)


def banner(src, out, w=640):
    im = Image.open(src).convert('RGB')
    a = np.asarray(im).astype(np.int32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mag = (r > 170) & (b > 170) & (g < 120)
    near = (r - g > 90) & (b - g > 90)        # pink halo at the edges
    alpha = np.where(mag | near, 0, 255).astype(np.uint8)
    rgba = np.dstack([a.astype(np.uint8), alpha])
    o = Image.fromarray(rgba, 'RGBA')
    o = o.crop(o.getbbox())
    o = o.resize((w, round(o.height * w / o.width)), Image.LANCZOS)
    o.save(out)
    print(out, o.size)


if __name__ == '__main__':
    who, summon, burst, shield, aura, ban = sys.argv[1:7]
    d = os.path.join(ROOT, 'assets/art/fx/ult', who)
    os.makedirs(d, exist_ok=True)
    still(summon, os.path.join(d, 'summon.png'), h=512)
    frames(burst, os.path.join(d, 'burst.png'))
    still(shield, os.path.join(d, 'shield.png'), w=400)
    frames(aura, os.path.join(d, 'aura.png'))
    banner(ban, os.path.join(ROOT, 'assets/art/ui/ult_banner.png'))
