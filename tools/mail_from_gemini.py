"""Cut Yahya's Gemini Mail art (Dec 18) into assets/art/mail/ and the Mail button.

  python3 tools/mail_from_gemini.py DIR   (DIR holds M1_button.jpg, M2_bg.jpg, M3_letter.jpg,
                                           M5_rows.jpg, M7_icons.jpg, M8_slot.jpg)
"""
import os, sys
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from button_from_gemini import key

def parts(im):
    """Split a keyed sheet into its objects, left to right (columns with no ink between)."""
    a = im.getchannel("A").point(lambda v: 255 if v > 40 else 0)
    w, h = im.size
    cols = [a.crop((x, 0, x + 1, h)).getbbox() is not None for x in range(w)]
    out, x = [], 0
    while x < w:
        if cols[x]:
            s = x
            while x < w and cols[x]:
                x += 1
            if x - s > 20:
                p = im.crop((s, 0, x, h))
                out.append(p.crop(p.getbbox()))
        x += 1
    return out

def fit_h(im, h):
    return im.resize((max(1, round(im.width * h / im.height)), h), Image.LANCZOS)

def cut(path):
    im = key(Image.open(path))
    return im.crop(im.getbbox())

d = sys.argv[1]
fit_h(cut(f"{d}/M1_button.jpg"), 128).save("assets/art/buttons/mail.png")
Image.open(f"{d}/M2_bg.jpg").convert("RGB").resize((1920, 1080), Image.LANCZOS).save("assets/art/pages/mail_bg.jpg", quality=90)
fit_h(cut(f"{d}/M3_letter.jpg"), 360).save("assets/art/mail/letter_panel.png")
rows = parts(key(Image.open(f"{d}/M5_rows.jpg")))
for nm, p in zip(["row_off", "row_on"], rows):
    # the selected plate's glow came out pink on the magenta: keep only the solid plate
    px = p.load()
    for y in range(p.height):
        for x in range(p.width):
            r, g, b, al = px[x, y]
            if al < 230 or b > g + 25:  # pink glow: blue above green (gold and cream never are)
                px[x, y] = (0, 0, 0, 0)
    p = p.crop(p.getbbox())
    fit_h(p, 64).save(f"assets/art/mail/{nm}.png")
icons = parts(key(Image.open(f"{d}/M7_icons.jpg")))
for nm, p in zip(["icon_report_win", "icon_report_loss", "icon_update", "icon_reward"], icons):
    fit_h(p, 96).save(f"assets/art/mail/{nm}.png")
fit_h(cut(f"{d}/M8_slot.jpg"), 64).save("assets/art/mail/reward_slot.png")
print(len(rows), "rows", len(icons), "icons")
if os.path.exists(f"{d}/M4_list.jpg"):
    fit_h(cut(f"{d}/M4_list.jpg"), 360).save("assets/art/mail/list_panel.png")
if os.path.exists(f"{d}/M6_tabs.jpg"):
    for nm, p in zip(["tab_off", "tab_on"], parts(key(Image.open(f"{d}/M6_tabs.jpg")))):
        fit_h(p, 48).save(f"assets/art/mail/{nm}.png")
