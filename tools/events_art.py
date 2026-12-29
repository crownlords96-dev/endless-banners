"""Cut Yahya's Gemini parts for the Weekend Event page (Dec 27) into game pictures.

  python3 -I tools/events_art.py SRC_DIR OUT_DIR

SRC_DIR holds boss_bar.jpg (the boss's bar frame with an empty slot), boss_bar_fill.jpg,
event_tabs.jpg (gold = chosen, iron = not), event_tries.jpg (gold coin = a fight left,
worn coin = used), event_badge.jpg (star badge, wax seal), events_boss_bg.jpg,
events_civ_bg.jpg and rage_edge.gif (a ring of fire around the screen), the cut-outs
on flat magenta. Out: boss_bar.png, boss_fill.png, tab_on.png, tab_off.png,
coin_on.png, coin_off.png, badge_star.png, badge_seal.png, boss_bg.jpg, civ_bg.jpg,
rage_edge.png (5 x 3 sheet of see-through frames).
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image
from hero_page_art import cut, key, fit_h
from settings_art import pieces

RAGE_COLS, RAGE_ROWS = 5, 3


def rage(src, out):
    g = Image.open(src)
    step = max(1, g.n_frames // (RAGE_COLS * RAGE_ROWS))
    fw, fh = g.size
    sh = Image.new("RGBA", (fw * RAGE_COLS, fh * RAGE_ROWS), (0, 0, 0, 0))
    for i in range(RAGE_COLS * RAGE_ROWS):
        g.seek(min(i * step, g.n_frames - 1))
        fr = key(g.convert("RGB"), band=60, hole=True)
        a = np.asarray(fr).astype(np.float32)
        # purple haze left from the magenta turns to dark smoke
        pink = np.clip((np.minimum(a[..., 0], a[..., 2]) - a[..., 1]) / 255.0, 0, 1)
        grey = a[..., 1] * 0.8
        for c in (0, 2):
            a[..., c] = a[..., c] * (1 - pink) + grey * pink
        sh.paste(Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA"), ((i % RAGE_COLS) * fw, (i // RAGE_COLS) * fh))
    sh.save(out)
    print(os.path.basename(out), sh.size)


def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    j = lambda n: os.path.join(src, n)
    o = lambda n: os.path.join(out, n)
    cut(j("boss_bar.jpg"), o("boss_bar.png"), 200, band=10)
    cut(j("boss_bar_fill.jpg"), o("boss_fill.png"), 64, band=8)
    for names, f, hh in ((("tab_on", "tab_off"), "event_tabs.jpg", 110),
                         (("coin_on", "coin_off"), "event_tries.jpg", 120),
                         (("badge_star", "badge_seal"), "event_badge.jpg", 220)):
        for nm, im in zip(names, pieces(j(f), 2, band=10)):
            im = fit_h(im, hh)
            im.save(o(nm + ".png"))
            print(nm, im.size)
    for nm, f in (("boss_bg", "events_boss_bg.jpg"), ("civ_bg", "events_civ_bg.jpg")):
        Image.open(j(f)).convert("RGB").resize((1920, 1080), Image.LANCZOS).save(o(nm + ".jpg"), quality=88)
    rage(j("rage_edge.gif"), o("rage_edge.png"))


if __name__ == "__main__":
    main()
