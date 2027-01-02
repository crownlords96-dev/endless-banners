"""Makes the light pictures of crownbot.app: a .webp beside every .jpg / .png in website/img.

The site shows the .webp files (tools/website_public.py swaps the names); the .jpg and .png
stay as the sources, and as the pictures of links shared in chats, which need .jpg.
Run after adding or changing a picture:  python3 -I tools/website_light.py
Then run tools/website_public.py. Only new or changed pictures are made again (--all: every one).
It also keeps tiny blurred previews in tools/website_light.json, shown while a picture loads.
"""
import base64
import io
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
IMG = os.path.join(HERE, "..", "website", "img")
OUT = os.path.join(HERE, "website_light.json")
MEDIUM = ("strike3d", "arena3d", "ult3d", "boss3d", "duel3d", "team3d")  # also 900 px wide, for sharp phones
PREVIEW = ("hero_wide", "hero_phone", "civ/back_", "civ/c_", "civ/city_", "commander/", "ev/") + MEDIUM


def one(job):
    path, rel, force = job
    im = Image.open(path)
    im = im.convert("RGBA" if "A" in im.getbands() or "transparency" in im.info else "RGB")
    base = os.path.splitext(path)[0]
    key = os.path.splitext(rel)[0]
    todo = [(base + ".webp", im.width)]
    if os.path.basename(key) in MEDIUM:
        todo.append((base + "_m.webp", 900))
    for out, w in todo:
        if force or not os.path.exists(out) or os.path.getmtime(out) < os.path.getmtime(path):
            m = im if w >= im.width else im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
            m.save(out, "WEBP", quality=78, method=6)
    if im.mode == "RGB" and key.startswith(PREVIEW) and not key.endswith("_s"):
        b = io.BytesIO()
        im.resize((16, max(1, round(im.height * 16 / im.width))), Image.LANCZOS).save(b, "WEBP", quality=40, method=6)
        return key, "data:image/webp;base64," + base64.b64encode(b.getvalue()).decode()
    return key, None


if __name__ == "__main__":
    jobs = []
    for d, _, fs in os.walk(IMG):
        for f in sorted(fs):
            if f.endswith((".jpg", ".png")):
                p = os.path.join(d, f)
                jobs.append((p, os.path.relpath(p, IMG).replace(os.sep, "/"), "--all" in sys.argv))
    with ProcessPoolExecutor() as ex:
        res = dict(r for r in ex.map(one, jobs) if r[1])
    with open(OUT, "w") as f:
        json.dump(dict(sorted(res.items())), f, indent=0)
    size = lambda e: sum(os.path.getsize(os.path.splitext(j[0])[0] + e(j[0])) for j in jobs) // 1024
    print(len(jobs), "pictures,", size(lambda p: os.path.splitext(p)[1]), "KB before,", size(lambda p: ".webp"), "KB as webp")
