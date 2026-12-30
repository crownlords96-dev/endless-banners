"""Cut the app and website icons out of Yahya's wide Baybars picture.

    python3 tools/app_icon.py /mnt/project-files/crown96-loading-baybars/baybars_wide_gemini.jpg

- icon.png / icon_1024.png: his head and the mace (iPhone, older Android, web build).
- icon_adaptive.png: the same view with more picture around it. Android shows only
  the middle two thirds of an adaptive icon and cuts it to a circle or a squircle,
  so the full-size icon would lose the helmet there.
- website: a tighter cut of the face, readable at browser-tab size.
"""
import sys
from PIL import Image, ImageOps

src = Image.open(sys.argv[1]).convert("RGB")
PAD = 200                                 # sky above the picture, mirrored
big = Image.new("RGB", (src.width, src.height + PAD))
big.paste(ImageOps.flip(src.crop((0, 0, src.width, PAD))), (0, 0))
big.paste(src, (0, PAD))


def cut(cx, cy, side, px, out):
    x, y = cx - side // 2, cy - side // 2 + PAD
    big.crop((x, y, x + side, y + side)).resize((px, px), Image.LANCZOS).save(out, optimize=True)


cut(1816, 300, 600, 1024, "assets/icon_1024.png")
cut(1816, 300, 600, 256, "assets/icon.png")
cut(1814, 300, 900, 432, "assets/icon_adaptive.png")
cut(1816, 300, 600, 192, "website/img/icon192.png")
cut(1812, 310, 540, 180, "website/apple-touch-icon.png")
cut(1812, 310, 540, 96, "website/favicon.png")
if len(sys.argv) > 2:                     # the picture for the Google Play page
    cut(1816, 300, 600, 512, sys.argv[2])
