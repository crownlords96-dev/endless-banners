"""Build a 9-slice page frame from Yahya's 4 Gemini parts (white backgrounds):
corner (top-left, L shape), hbeam (horizontal piece that tiles), vbeam (vertical
piece that tiles), crown (ornament for the top edge).

  python3 tools/frame_from_parts.py SRC_DIR OUT_FRAME OUT_CROWN [beam_px 36] [crown_w 200]

The frame is: 4 corners (mirrored), one beam tile on each edge, a dark velvet
middle. Use it with frame_m = corner size and frame_tile = true, so the edges
repeat instead of stretching. Prints the corner size and the crown height.
"""
import sys
from PIL import Image, ImageOps

def key_white(im):
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    seen = bytearray(w * h)
    st = [(x, 0) for x in range(w)] + [(x, h - 1) for x in range(w)] + [(0, y) for y in range(h)] + [(w - 1, y) for y in range(h)]
    while st:
        x, y = st.pop()
        i = y * w + x
        if seen[i]:
            continue
        seen[i] = 1
        r, g, b, a = px[x, y]
        if not (min(r, g, b) >= 225 and max(r, g, b) - min(r, g, b) < 30):
            continue
        px[x, y] = (0, 0, 0, 0)
        if x > 0: st.append((x - 1, y))
        if x < w - 1: st.append((x + 1, y))
        if y > 0: st.append((x, y - 1))
        if y < h - 1: st.append((x, y + 1))
    return im.crop(im.getbbox())

def run_rows(im, x):
    a = im.split()[3]
    ys = [y for y in range(im.height) if a.getpixel((x, y)) > 128]
    return ys[0], ys[-1] + 1

def run_cols(im, y):
    a = im.split()[3]
    xs = [x for x in range(im.width) if a.getpixel((x, y)) > 128]
    return xs[0], xs[-1] + 1

def main():
    src, out_f, out_c = sys.argv[1:4]
    T = int(sys.argv[4]) if len(sys.argv) > 4 else 36
    cw = int(sys.argv[5]) if len(sys.argv) > 5 else 200
    corner = key_white(Image.open(src + "/corner.png"))
    hb = key_white(Image.open(src + "/hbeam.png"))
    vb = key_white(Image.open(src + "/vbeam.png"))
    crown = key_white(Image.open(src + "/crown.png"))
    # beam thickness in the corner picture, measured on its far ends
    t0, t1 = run_rows(corner, corner.width - 3)
    l0, l1 = run_cols(corner, corner.height - 3)
    k = T / float(t1 - t0)
    corner = corner.resize((round(corner.width * k), round(corner.height * k)), Image.LANCZOS)
    t0, t1 = run_rows(corner, corner.width - 3)
    l0, l1 = run_cols(corner, corner.height - 3)
    # corner square: up to where the ornament ends (35% of the L) and past the side ornament
    C = max(round(min(corner.width, corner.height) * 0.36), l1 + 8, t1 + 8)
    cs = corner.crop((0, 0, C, C))
    th, tv = t1 - t0, l1 - l0
    hbt = hb.resize((max(8, round(hb.width * th / hb.height)), th), Image.LANCZOS)
    vbt = vb.resize((tv, max(8, round(vb.height * tv / vb.width))), Image.LANCZOS)
    W, H = 2 * C + hbt.width, 2 * C + vbt.height
    f = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # velvet middle, inside the beams
    f.paste((74, 12, 18, 255), (l1 - 2, t1 - 2, W - l1 + 2, H - t1 + 2))
    f.alpha_composite(hbt, (C, t0))
    f.alpha_composite(ImageOps.flip(hbt), (C, H - t0 - th))
    f.alpha_composite(vbt, (l0, C))
    f.alpha_composite(ImageOps.mirror(vbt), (W - l0 - tv, C))
    f.alpha_composite(cs, (0, 0))
    f.alpha_composite(ImageOps.mirror(cs), (W - C, 0))
    f.alpha_composite(ImageOps.flip(cs), (0, H - C))
    f.alpha_composite(ImageOps.flip(ImageOps.mirror(cs)), (W - C, H - C))
    f.save(out_f)
    cr = crown.resize((cw, round(crown.height * cw / crown.width)), Image.LANCZOS)
    cr.save(out_c)
    print("frame", f.size, "corner", C, "beam", th, "crown", cr.size)

if __name__ == "__main__":
    main()
