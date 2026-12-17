"""Cut one of Yahya's Gemini button / icon / frame pictures (flat magenta #FF00FF
background) into a clean game PNG.

  python3 tools/button_from_gemini.py IN.jpg OUT.png HEIGHT [--hole]

- keys out the magenta (soft edge, removes the pink fringe on the outline),
- crops to what is left, scales so the picture is HEIGHT px tall (2x the size it
  is drawn at in the game),
- --hole: a portrait frame; the magenta middle is made see-through too and the
  picture is squared.
"""
import sys
from PIL import Image

def key(im: Image.Image) -> Image.Image:
    im = im.convert("RGBA")
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            # how magenta the pixel is: red and blue high, green low
            m = min(r, b) - g
            if m > 90:
                px[x, y] = (0, 0, 0, 0)
            elif m > 40:
                k = (m - 40) / 50.0
                # remove the pink spill, keep the outline colour
                nr = int(max(0, r - (r - g) * k))
                nb = int(max(0, b - (b - g) * k))
                px[x, y] = (nr, g, nb, int(a * (1 - k)))
    return im

def main() -> None:
    a = [x for x in sys.argv[1:] if not x.startswith("--")]
    hole = "--hole" in sys.argv
    src, out, hgt = a[0], a[1], int(a[2])
    im = key(Image.open(src))
    bb = im.getbbox()
    if bb:
        im = im.crop(bb)
    if hole:
        s = max(im.size)
        sq = Image.new("RGBA", (s, s), (0, 0, 0, 0))
        sq.paste(im, ((s - im.width) // 2, (s - im.height) // 2))
        im = sq
    w = max(1, round(im.width * hgt / im.height))
    im = im.resize((w, hgt), Image.LANCZOS)
    im.save(out)
    print(out, im.size)

if __name__ == "__main__":
    main()
