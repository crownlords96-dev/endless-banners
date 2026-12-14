"""Cut Yahya's Gemini ground-impact sheets into the game's ground FX strips.

tools/icon_src/ground_<mat>_src.(jpg|png): 3 rows x 6 frames on flat green
(row 1 impact burst, row 2 ground wave rolling right, row 3 crack), art pixel ~11.8 px, cut at 2x (PIX 5.9).
-> assets/art/fx/ground_<mat>.png: 6 x 3 cells of CELL (w, h) game pixels, sampled
back onto the art's own pixel grid. Rows 1-2 sit on the cell's bottom edge (the
ground line); row 3 (the crack) is centred on CRACK_Y. battle.gd GFX_* reads this.
Run: python3 tools/cut_ground_fx.py grass [sand dirt stone snow]
"""
import sys
import os
from PIL import Image
import numpy as np

PIX = 5.9  # half the art pixel: 2x detail, drawn at half scale (GFX_RES)
CELL = (76, 56)
CRACK_Y = 44


STRICT = False  # floors with no green in them: green-tinted dust edges are key too


def is_green(blk):
    g = (blk[..., 1] > 140) & (blk[..., 0] < 140) & (blk[..., 2] < 140) & (blk[..., 1] > blk[..., 0] + 45)
    if STRICT:
        g |= (blk[..., 1] >= blk[..., 0] - 2) & (blk[..., 1] > blk[..., 2] + 30)
    return g


def bands(a):
    fg = ~is_green(a)
    rows = np.where(fg.sum(1) > 3)[0]
    out, s, p = [], rows[0], rows[0]
    for y in rows[1:]:
        if y > p + 40:
            out.append((s, p))
            s = y
        p = y
    out.append((s, p))
    return out


def sample(a, x, y, w, h):
    cw, ch = max(1, round(w / PIX)), max(1, round(h / PIX))
    sx, sy = w / cw, h / ch
    out = np.zeros((ch, cw, 4), np.uint8)
    for j in range(ch):
        for i in range(cw):
            blk = a[int(y + j * sy + sy * 0.3):int(y + j * sy + sy * 0.7) + 1,
                    int(x + i * sx + sx * 0.3):int(x + i * sx + sx * 0.7) + 1].reshape(-1, 3)
            g = is_green(blk)
            if g.mean() > 0.5:
                continue
            out[j, i, :3] = np.median(blk[~g], axis=0)
            out[j, i, 3] = 255
    return Image.fromarray(out, "RGBA")


def cut(mat):
    src = [f for f in ("tools/icon_src/ground_%s_src.png" % mat, "tools/icon_src/ground_%s_src.jpg" % mat) if os.path.exists(f)][0]
    global PIX, STRICT
    a = np.array(Image.open(src).convert("RGB")).astype(int)
    # sheets come at different sizes: keep the grass sheet's pixel per cell width
    PIX = 5.9 * a.shape[1] / 2720.0
    STRICT = mat != "grass"
    bs = bands(a)
    assert len(bs) == 3, bs
    W = a.shape[1] / 6.0
    sheet = Image.new("RGBA", (CELL[0] * 6, CELL[1] * 3), (0, 0, 0, 0))
    for r, (y0, y1) in enumerate(bs):
        for c in range(6):
            im = sample(a, c * W, y0, W, y1 - y0 + 1)
            # centre it in the cell; rows 1-2 on the ground, the crack around CRACK_Y
            ox = (CELL[0] - im.width) // 2
            oy = CELL[1] - im.height if r < 2 else CRACK_Y - im.height // 2
            part = im.crop((max(0, -ox), max(0, -oy), min(im.width, CELL[0] - ox), min(im.height, CELL[1] - oy)))
            sheet.alpha_composite(part, (c * CELL[0] + max(0, ox), r * CELL[1] + max(0, oy)))
    if STRICT:
        # dust half-blended with the green key reads olive: pull it back to brown
        px = np.array(sheet).astype(int)
        r, g, b = px[..., 0], px[..., 1], px[..., 2]
        olive = (px[..., 3] > 0) & (g > r - 18) & (g > b + 25) & (r < 215)
        px[..., 1] = np.where(olive, np.minimum(g, np.maximum((r * 0.86).astype(int), b)), g)
        sheet = Image.fromarray(px.astype(np.uint8), "RGBA")
    sheet.save("assets/art/fx/ground_%s.png" % mat)
    print(mat, src, bs)


for m in sys.argv[1:]:
    cut(m)
