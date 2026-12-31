#!/usr/bin/env python3
"""Season two of the Battle Pass: Yahya's Gemini pictures -> the game's files.
	python3 -I tools/pass_season2_art.py SRC_DIR
The masked pictures take the usual names, the open face gets "_r" (BattlePass.pic)."""
import os
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
A = os.path.join(HERE, "..", "assets")
PASS = os.path.join(A, "art", "pass")
SRC = sys.argv[1]


def src(n):
	return Image.open(os.path.join(SRC, n + ".jpg")).convert("RGB")


# commander card, portrait and icons, once with the mask and once without it
for kind in ("revealed", "masked"):
	with tempfile.TemporaryDirectory() as t:
		for a in ("13_card", "07_portrait"):
			src("%s_%s" % (a, kind)).save(os.path.join(t, {"13_card": "13_card", "07_portrait": "07_profile_portrait"}[a] + ".png"))
		if kind == "masked":
			src("11_skill_icons").save(os.path.join(t, "11_skill_icons.png"))
		subprocess.run([sys.executable, os.path.join(HERE, "character_art.py"), t, "foe_musashi", "japan"], check=True)
	if kind == "revealed":
		for p in ("art/display/foe_musashi_card", "portraits/custom/c_musashi"):
			os.replace(os.path.join(A, p + ".png"), os.path.join(A, p + "_r.png"))

# "Five Rings" came with four of them: the fifth stands in the empty middle
p5 = os.path.join(A, "art", "commanders", "pas_foe_musashi_2.png")
im = Image.open(p5).convert("RGBA")
over = Image.new("RGBA", (1024, 1024))
d = ImageDraw.Draw(over)
mid = (512 - 4, 512 + 2)
for rad, w, c in ((74, 46, (70, 90, 160, 120)), (68, 30, (186, 200, 236, 255)), (62, 16, (255, 255, 255, 255))):
	d.ellipse((mid[0] - rad, mid[1] - rad, mid[0] + rad, mid[1] + rad), outline=c, width=w)
im.alpha_composite(over.resize((128, 128), Image.LANCZOS))
im.save(p5, optimize=True)

# the two pages
for a, b in (("pass2_bg_prizes", "bg_pass_2"), ("pass2_bg_prizes_revealed", "bg_pass_2_r"), ("pass2_bg_missions", "bg_missions_2")):
	im = src(a)
	h = round(im.width * 9 / 16)
	im.crop((0, (im.height - h) // 2, im.width, (im.height - h) // 2 + h)).resize((2000, 1125), Image.LANCZOS).save(
		os.path.join(PASS, b + ".jpg"), quality=90, optimize=True)

# his own card on the first level: the golden frame of season one, his portrait in it,
# the knot of his hair over the edge
old = Image.open(os.path.join(PASS, "card_hero_1.png")).convert("RGBA")
W, H = old.size
L, T, R, B = 13, 63, W - 13, H - 15        # the picture inside the frame
frame = old.copy()
low = old.crop((0, H - 40, W, H)).transpose(Image.FLIP_TOP_BOTTOM)
frame.paste(Image.new("RGBA", (W, T + 25)), (0, 0))
frame.paste(low, (0, T - 15))              # the helmet hid the upper edge: the lower one, turned over
for kind in ("masked", "revealed"):
	im = src("07_portrait_" + kind)
	s = 1230
	cw, top = R - L, 58                      # points of picture above the frame
	h = round(s * (B - T + top) / cw)
	x, y = 570, 90
	big = im.crop((x, y, x + s, y + h)).resize((cw, B - T + top), Image.LANCZOS)
	card = frame.copy()
	card.paste(big.crop((0, top, cw, B - T + top)), (L, T))
	# the hair is black on a red sky: only dark points stand over the frame
	a = np.asarray(big).astype(float)
	dark = np.clip((78 - a[..., 0]) / 34, 0, 1)
	dark[top + 8:] = 0
	lab, n = ndimage.label(dark > 0.4)       # the branches of the tree are dark too: keep the hair
	big_one = 1 + int(np.argmax(ndimage.sum(dark > 0.4, lab, range(1, n + 1))))
	dark *= ndimage.binary_dilation(lab == big_one, iterations=2)
	lo, hi = 999, 0
	for r in range(top - 30, top + 8):       # the brow and the mask's rim lie over the frame too
		xs = np.where(dark[r, 44:] > 0.4)[0]
		if len(xs):
			lo, hi = min(lo, 44 + xs.min()), max(hi, 44 + xs.max())
			dark[r, lo:hi + 1] = 1
	hair = big.convert("RGBA")
	hair.putalpha(Image.fromarray((dark * 255).astype(np.uint8)))
	card.alpha_composite(hair, (L, T - top))
	card.save(os.path.join(PASS, "card_hero_2%s.png" % ("" if kind == "masked" else "_r")), optimize=True)

# the shield beside the title: his mask in the golden shield instead of the panther
em = Image.open(os.path.join(PASS, "emblem.png")).convert("RGBA")
K = 4
big = em.resize((em.width * K, em.height * K), Image.LANCZOS)
inner = [(36, 41), (70, 27), (104, 41), (100, 82), (70, 97), (40, 82)]
fill = Image.new("RGBA", big.size)
d = ImageDraw.Draw(fill)
d.polygon([(x * K, y * K) for x, y in inner], fill=(74, 14, 24, 255))
d.polygon([(x * K, y * K) for x, y in (inner[0], inner[1], inner[4], inner[5])], fill=(98, 20, 32, 255))
big.alpha_composite(fill)
m = Image.open(os.path.join(SRC, "musashi_mask.jpg")).convert("RGB")
a = np.asarray(m).astype(int).min(2) < 236
lab, n = ndimage.label(a)
a = lab == 1 + int(np.argmax(ndimage.sum(a, lab, range(1, n + 1))))     # his eyes stay open
m = m.convert("RGBA")
m.putalpha(Image.fromarray((ndimage.binary_erosion(a, iterations=3) * 255).astype(np.uint8)))
m = m.crop(m.getbbox())
h = 74 * K
m = m.resize((round(m.width * h / m.height), h), Image.LANCZOS)
big.alpha_composite(m, (70 * K - m.width // 2, 25 * K))
big.resize(em.size, Image.LANCZOS).save(os.path.join(PASS, "emblem_2.png"), optimize=True)
