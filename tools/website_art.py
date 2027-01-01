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


for c in json.load(open(os.path.join(R, "website", "civs.json"), encoding="utf-8")):
    save("art/civs/card_%s.png" % c["id"], "card_%s.jpg" % c["id"])
    save("art/civs/city_%s.jpg" % c["id"], "city_%s.jpg" % c["id"])
    for m in c["c"]:
        save("art/display/foe_%s_card.png" % m["id"], "c_%s.jpg" % m["id"], w=320)
