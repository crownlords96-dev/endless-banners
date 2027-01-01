"""Makes the small web pictures of the civilization cards, crests and commanders
(website/img/civ/) from the game's own art, for every entry of website/civs.json.
Run:  python3 tools/website_art.py"""
import json
import os
from PIL import Image

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(R, "website", "img", "civ")
os.makedirs(OUT, exist_ok=True)


def save(src, dst, box=None, w=None):
    im = Image.open(os.path.join(R, "assets", src)).convert("RGBA")
    bg = Image.new("RGBA", im.size, (42, 27, 16, 255))
    bg.alpha_composite(im)
    im = bg.convert("RGB")
    if box:
        im = im.crop(box)
    if w:
        im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
    im.save(os.path.join(OUT, dst), quality=84, optimize=True)


def commander(civ, who):
    """The pictures of a commander's own page: his card, and the wide picture a shared link shows."""
    out = os.path.join(R, "website", "img", "commander")
    os.makedirs(out, exist_ok=True)
    card = Image.open(os.path.join(R, "assets/art/display/foe_%s_card.png" % who)).convert("RGB")
    card.resize((540, round(540 * card.height / card.width)), Image.LANCZOS).save(os.path.join(out, who + "_card.jpg"), quality=74, optimize=True, progressive=True)
    land = Image.open(os.path.join(R, "assets/art/civs/city_%s.jpg" % civ)).convert("RGB").resize((1260, 630), Image.LANCZOS).crop((30, 0, 1230, 630)).convert("RGBA")
    land.alpha_composite(Image.new("RGBA", land.size, (20, 12, 8, 90)))
    h = 590
    c = card.resize((round(h * card.width / card.height), h), Image.LANCZOS)
    land.paste((217, 178, 90), (600 - c.width // 2 - 5, 15, 600 - c.width // 2 + c.width + 5, 615))
    land.paste(c, (600 - c.width // 2, 20))
    land.convert("RGB").save(os.path.join(out, who + ".jpg"), quality=74, optimize=True, progressive=True)


for c in json.load(open(os.path.join(R, "website", "civs.json"), encoding="utf-8")):
    save("art/civs/card_%s.png" % c["id"], "card_%s.jpg" % c["id"])
    save("art/civs/city_%s.jpg" % c["id"], "city_%s.jpg" % c["id"])
    for m in c["c"]:
        save("art/display/foe_%s_card.png" % m["id"], "c_%s.jpg" % m["id"], w=320)
        commander(c["id"], m["id"])

# Wide pictures of the events.
EV = os.path.join(R, "website", "img", "ev")
os.makedirs(EV, exist_ok=True)
for name, src in [("boss", "events/boss_bg.jpg"), ("civ", "events/civ_bg.jpg"), ("range", "range/bg.jpg")]:
    Image.open(os.path.join(R, "assets/art", src)).convert("RGB").resize((960, 540), Image.LANCZOS).save(os.path.join(EV, name + ".jpg"), quality=82, optimize=True)
bg = Image.open(os.path.join(R, "assets/art/civs/city_arabia.jpg")).convert("RGB").resize((1080, 540), Image.LANCZOS).crop((60, 0, 1020, 540)).convert("RGBA")
bg.alpha_composite(Image.new("RGBA", bg.size, (20, 12, 8, 120)))
frame = Image.open(os.path.join(R, "assets/art/wheel/frame.png")).convert("RGBA").resize((520, 520), Image.LANCZOS)
d = round(520 * 0.7848)
disc = Image.open(os.path.join(R, "assets/art/wheel/disc.png")).convert("RGBA").resize((d, d), Image.LANCZOS)
hub = Image.open(os.path.join(R, "assets/art/wheel/hub.png")).convert("RGBA")
hub = hub.resize((110, round(110 * hub.height / hub.width)), Image.LANCZOS)
for im in (disc, frame, hub):
    bg.alpha_composite(im, (650 - im.width // 2, 270 - im.height // 2))
bg.convert("RGB").save(os.path.join(EV, "wheel.jpg"), quality=84, optimize=True)
