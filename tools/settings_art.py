"""Cut Yahya's Gemini parts for the Settings page (Dec 27) into game pictures.

  python3 -I tools/settings_art.py SRC_DIR OUT_DIR

SRC_DIR holds settings_topbar / back / header / btn_wood / btn_small / toggle /
icons / phone .jpg (flat magenta behind them), settings_mockup.jpg (his approved
mockup) and, once he sends them, settings_bg.jpg (or .gif), settings_panel.jpg and
settings_btn_red.jpg. Until then: bg.jpg is the mockup blurred, the panel is drawn
by the page and the red button is the wooden one tinted.
Out: topbar.png, back.png, header.png, btn_wood.png, btn_small.png, btn_red.png,
toggle_on.png, toggle_off.png, icon_<horn|drum|scroll|key|shield|book|crown>.png,
phone.png, bg.jpg [, panel.png].
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageFilter
from hero_page_art import cut, key, crop, fit_h
from arena_page_art import sheet

ICONS = ["horn", "drum", "scroll", "key", "shield", "book", "crown"]


def pieces(src, n, **kw):
    """The n separate things standing side by side on one sheet, left to right."""
    im = key(Image.open(src), **kw)
    a = np.asarray(im)[:, :, 3] > 40
    on = a.any(axis=0)
    spans, start = [], None
    for x, v in enumerate(on):
        if v and start is None:
            start = x
        elif not v and start is not None:
            spans.append([start, x])
            start = None
    if start is not None:
        spans.append([start, len(on)])
    # join the closest neighbours until n are left (thin gaps inside one thing)
    while len(spans) > n:
        gaps = [spans[i + 1][0] - spans[i][1] for i in range(len(spans) - 1)]
        i = gaps.index(min(gaps))
        spans[i][1] = spans[i + 1][1]
        del spans[i + 1]
    return [crop(im.crop((s[0], 0, s[1], im.height))) for s in spans]


def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    j = lambda n: os.path.join(src, n)
    o = lambda n: os.path.join(out, n)
    cut(j("settings_topbar.jpg"), o("topbar.png"), 150, band=10)
    cut(j("settings_back.jpg"), o("back.png"), 200, band=10, every=True)
    cut(j("settings_header.jpg"), o("header.png"), 110, band=10)
    cut(j("settings_btn_wood.jpg"), o("btn_wood.png"), 130, band=10)
    cut(j("settings_btn_small.jpg"), o("btn_small.png"), 110, band=10)
    cut(j("settings_phone.jpg"), o("phone.png"), 300, band=10)
    for nm, im in zip(("toggle_on", "toggle_off"), pieces(j("settings_toggle.jpg"), 2, band=10)):
        im = fit_h(im, 110)
        im.save(o(nm + ".png"))
        print(nm, im.size)
    for nm, im in zip(ICONS, pieces(j("settings_icons.jpg"), 7, band=10, every=True)):
        im = fit_h(im, 96)
        im.save(o("icon_%s.png" % nm))
        print("icon", nm, im.size)
    if os.path.exists(j("settings_btn_red.jpg")):
        cut(j("settings_btn_red.jpg"), o("btn_red.png"), 130, band=10)
    else:
        # the wooden button turned red until his own red one arrives
        im = Image.open(o("btn_wood.png")).convert("RGBA")
        a = np.asarray(im).astype(np.float32)
        lum = a[:, :, :3].mean(axis=2, keepdims=True) / 255.0
        gold = (a[:, :, 0] - a[:, :, 2] > 70) & (lum[:, :, 0] > 0.52)
        red = np.concatenate([lum * 255 * 1.75, lum * 255 * 0.42, lum * 255 * 0.36], axis=2).clip(0, 255)
        a[:, :, :3] = np.where(gold[:, :, None], a[:, :, :3], red)
        Image.fromarray(a.astype(np.uint8)).save(o("btn_red.png"))
        print("btn_red (tinted)")
    # Dec 27: his wide ornate wooden plate is the panel, the small one the Link button
    if os.path.exists(j("settings_plate_wide.jpg")):
        cut(j("settings_plate_wide.jpg"), o("panel.png"), 300, band=10)
    if os.path.exists(j("settings_plate_small.jpg")):
        cut(j("settings_plate_small.jpg"), o("btn_link.png"), 110, band=10)
    if os.path.exists(j("settings_bg.gif")):
        sheet(j("settings_bg.gif"), o("bg.jpg"))
    elif os.path.exists(j("settings_bg.jpg")):
        Image.open(j("settings_bg.jpg")).convert("RGB").resize((1920, 1080), Image.LANCZOS).save(o("bg.jpg"), quality=88)
    else:
        m = Image.open(j("settings_mockup.jpg")).convert("RGB").resize((1280, 720), Image.LANCZOS)
        m.filter(ImageFilter.GaussianBlur(46)).save(o("bg.jpg"), quality=85)
        print("bg (mockup blurred)")


if __name__ == "__main__":
    main()
