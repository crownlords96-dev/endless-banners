"""Cut Yahya's Gemini parts for the Merchant page (Dec 27) into game pictures.

  python3 -I tools/merchant_art.py SRC_DIR OUT_DIR

SRC_DIR holds merchant_ad_plate / btn_buy / tile / card / tabs / title / bubble .jpg
(flat magenta behind them), merchant_bg.gif (the tent, 640 x 360) and
merchant_man.gif (the merchant on magenta, 360 x 640). Optional, used when he sends
them: merchant_card_on.jpg (the gold selected card), merchant_confirm.jpg (the
green check seal), merchant_bg.jpg (a sharp still of the tent).
Out: ad_plate.png, btn_buy.png, btn_off.png, tile_<brown|red|blue|gold>.png,
card.png, card_on.png, tab_on.png, tab_off.png, title.png, bubble.png, seal.png,
bg.jpg (5 x 3 sheet of frames, or the still), man.png (5 x 3 sheet of frames).
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageDraw
from hero_page_art import cut, key, crop, fit_h
from settings_art import pieces

COLS, ROWS = 5, 3


def frames(path, n):
    im = Image.open(path)
    step = max(1, im.n_frames // n)
    out = []
    for i in range(n):
        im.seek(min(i * step, im.n_frames - 1))
        out.append(im.convert("RGB"))
    return out


def sheet(cells, mode):
    w, h = cells[0].size
    sh = Image.new(mode, (w * COLS, h * ROWS))
    for i, c in enumerate(cells):
        sh.paste(c, ((i % COLS) * w, (i // COLS) * h))
    return sh


def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    j = lambda n: os.path.join(src, n)
    o = lambda n: os.path.join(out, n)
    cut(j("merchant_ad_plate.jpg"), o("ad_plate.png"), 200, band=10)
    cut(j("merchant_title.jpg"), o("title.png"), 190, band=10)
    cut(j("merchant_bubble.jpg"), o("bubble.png"), 300, band=10)
    cut(j("merchant_card.jpg"), o("card.png"), 420, band=10)
    for nm, im in zip(("btn_buy", "btn_off"), pieces(j("merchant_btn_buy.jpg"), 2, band=10)):
        fit_h(im, 100).save(o(nm + ".png"))
    for nm, im in zip(("tab_on", "tab_off"), pieces(j("merchant_tabs.jpg"), 2, band=10)):
        fit_h(im, 130).save(o(nm + ".png"))
    for nm, im in zip(("brown", "red", "blue", "gold"), pieces(j("merchant_tile.jpg"), 4, band=10)):
        fit_h(im, 180).save(o("tile_%s.png" % nm))
    # the selected card: his own gold one, else the parchment of the plain card turned gold
    if os.path.exists(j("merchant_card_on.jpg")):
        cut(j("merchant_card_on.jpg"), o("card_on.png"), 420, band=10)
    else:
        a = np.asarray(Image.open(o("card.png")).convert("RGBA")).astype(np.float32)
        lum = a[:, :, :3].mean(axis=2)
        paper = (lum > 175) & (a[:, :, 0] - a[:, :, 2] < 75)
        k = (lum / 235.0)[:, :, None]
        gold = np.concatenate([k * 255, k * 206, k * 92], axis=2).clip(0, 255)
        a[:, :, :3] = np.where(paper[:, :, None], gold, a[:, :, :3] * [1.12, 1.06, 0.9]).clip(0, 255)
        Image.fromarray(a.astype(np.uint8)).save(o("card_on.png"))
        print("card_on (tinted)")
    # the Confirmed seal: his own, else a drawn green disc with a check
    if os.path.exists(j("merchant_confirm.jpg")):
        fit_h(pieces(j("merchant_confirm.jpg"), 2, band=10, every=True)[-1], 96).save(o("seal.png"))
    else:
        s = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
        d = ImageDraw.Draw(s)
        d.ellipse((6, 6, 186, 186), fill=(36, 120, 54, 255), outline=(214, 170, 72, 255), width=10)
        d.line((52, 100, 84, 132, 142, 66), fill=(250, 226, 150, 255), width=20, joint="curve")
        s.resize((96, 96), Image.LANCZOS).save(o("seal.png"))
        print("seal (drawn)")
    # the tent
    if os.path.exists(j("merchant_bg.jpg")):
        Image.open(j("merchant_bg.jpg")).convert("RGB").resize((1920, 1080), Image.LANCZOS).save(o("bg.jpg"), quality=88)
    else:
        sheet(frames(j("merchant_bg.gif"), COLS * ROWS), "RGB").save(o("bg.jpg"), quality=90)
    # the merchant: every frame keyed, all cut to the same box so he does not jump
    cells = [key(f, band=3) for f in frames(j("merchant_man.gif"), COLS * ROWS)]
    alpha = np.max([np.asarray(c)[:, :, 3] for c in cells], axis=0) > 10
    ys, xs = np.where(alpha)
    box = (max(0, xs.min() - 2), max(0, ys.min() - 2), min(cells[0].width, xs.max() + 3), cells[0].height)
    # his arms leave the GIF's frame: the cut sides fade out instead of ending in a line
    cw = box[2] - box[0]
    ramp = np.minimum(1.0, np.minimum(np.arange(cw), cw - 1 - np.arange(cw)) / 22.0)[None, :]
    done = []
    for c in cells:
        a = np.asarray(c.crop(box)).astype(np.float32)
        a[:, :, 3] *= ramp
        done.append(Image.fromarray(a.astype(np.uint8), "RGBA"))
    sheet(done, "RGBA").save(o("man.png"))
    print("man cell", box[2] - box[0], box[3] - box[1])


if __name__ == "__main__":
    main()
