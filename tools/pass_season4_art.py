#!/usr/bin/env python3
"""Season four of the Battle Pass (Jing Ke and Ta'abbata Sharran): Yahya's pictures -> the page.
	python3 -I tools/pass_season4_art.py SEASON4_DIR
SEASON4_DIR holds china_weapon, arabia_weapon, arabia_body and the folder gemini/. Until the
portrait of Ta'abbata comes, his card on the page is cut from his body picture. A picture that
has not come is named and skipped: run it again when more arrive."""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from character_art import box, key_magenta, small  # noqa: E402

A = os.path.join(HERE, "..", "assets", "art")
PASS = os.path.join(A, "pass")
SRC = sys.argv[1]


def find(n):
	for d in ("gemini", ""):
		for e in (".png", ".jpg", ".jpeg", ".gif"):
			p = os.path.join(SRC, d, n + e)
			if os.path.exists(p):
				return p
	print("missing:", n)
	return None


def off_white(p):
	"""A thing on white, cut out (only the white that touches the border goes)."""
	im = Image.open(p).convert("RGB")
	a = np.asarray(im).astype(int)
	white = a.min(2) > 238
	lab, _ = ndimage.label(white)
	edge = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
	out = np.isin(lab, edge[edge > 0])
	al = ndimage.gaussian_filter(ndimage.binary_erosion(~out, iterations=2).astype(float), 1.0)
	im = im.convert("RGBA")
	im.putalpha(Image.fromarray((al * 255).astype(np.uint8)))
	return im.crop(im.getbbox())


# the pages
for out, name in {"bg_pass_4": "pass4_bg_prizes", "bg_missions_4": "pass4_bg_missions"}.items():
	p = find(name)
	if p:
		im = Image.open(p).convert("RGB")
		h = round(im.width * 9 / 16)
		im.crop((0, (im.height - h) // 2, im.width, (im.height - h) // 2 + h)).resize((2000, 1125), Image.LANCZOS).save(
			os.path.join(PASS, out + ".jpg"), quality=90, optimize=True)
	elif find("jing_ke_card"):       # until it comes: the river of his card, he stands on the right
		im = Image.open(find("jing_ke_card")).convert("RGB")
		w = 1120
		im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS).crop((0, 130, w, 1255))
		soft = im.transpose(Image.FLIP_LEFT_RIGHT).resize((2000, 1125), Image.LANCZOS).filter(ImageFilter.GaussianBlur(150))
		m = np.zeros((1125, 2000))
		m[:, 2000 - w:] = np.clip(np.arange(w) / 260.0, 0, 1)
		pic = soft.copy()
		pic.paste(im, (2000 - w, 0))
		pic = Image.composite(pic, soft, Image.fromarray((m * 255).astype(np.uint8)))
		if out == "bg_missions_4":
			pic = Image.eval(soft, lambda v: int(v * 0.42))
		pic.save(os.path.join(PASS, out + ".jpg"), quality=88, optimize=True)

# their cards on levels 1 and 35: the golden frame of season one, the hair over its edge
old = Image.open(os.path.join(PASS, "card_hero_1.png")).convert("RGBA")
W, H = old.size
L, T, R, B = 13, 63, W - 13, H - 15
frame = old.copy()
low = old.crop((0, H - 40, W, H)).transpose(Image.FLIP_TOP_BOTTOM)
frame.paste(Image.new("RGBA", (W, T + 25)), (0, 0))
frame.paste(low, (0, T - 15))
TOP = 58


def card(im, head, x, y, s, name):
	"""`head` = where the man is (alpha), (x, y) and s = the cut of the picture."""
	cw, ch = R - L, B - T + TOP
	h = round(s * ch / cw)
	big = im.crop((x, y, x + s, y + h)).resize((cw, ch), Image.LANCZOS)
	al = np.asarray(head.crop((x, y, x + s, y + h)).resize((cw, ch), Image.LANCZOS)).copy()
	al[TOP + 8:] = 0
	c = frame.copy()
	c.paste(big.crop((0, TOP, cw, ch)), (L, T))
	hair = big.convert("RGBA")
	hair.putalpha(Image.fromarray(al))
	c.alpha_composite(hair, (L, T - TOP))
	c.save(os.path.join(PASS, name + ".png"), optimize=True)


def dark_hair(im):
	"""Black hair (and its gold tie) before a grey evening sky."""
	a = np.asarray(im).astype(float)
	lum = a.mean(2)
	m = (lum < 62) | (a[..., 0] - a[..., 2] > 35)
	lab, n = ndimage.label(m)
	one = 1 + int(np.argmax(ndimage.sum(m, lab, range(1, n + 1))))
	m = ndimage.binary_fill_holes(ndimage.binary_closing(lab == one, iterations=3))
	m = ndimage.binary_opening(m, iterations=5)
	return Image.fromarray((ndimage.gaussian_filter(m.astype(float), 1.5) * 255).astype(np.uint8))


def night_hair(im):
	"""Black hair and a green band before a night sky: the sky is blue, the man is not."""
	a = np.asarray(im).astype(float)
	m = (a[..., 2] - a[..., 0] < 14) & (a.max(2) < 215)
	lab, n = ndimage.label(ndimage.binary_opening(m, iterations=2))
	m = ndimage.binary_fill_holes(lab == 1 + int(np.argmax(ndimage.sum(m, lab, range(1, n + 1)))))
	return Image.fromarray((ndimage.gaussian_filter(m.astype(float), 1.5) * 255).astype(np.uint8))


p = find("jing_ke_portrait")
if p:
	im = Image.open(p).convert("RGB").resize((2048, 2048), Image.LANCZOS)
	card(im, dark_hair(im), 470, 95, 1080, "card_hero_4")
p = find("taabbata_portrait")
if p:
	im = Image.open(p).convert("RGB").resize((2048, 2048), Image.LANCZOS)
	card(im, night_hair(im), 410, 170, 1080, "card_hero_4b")
elif find("arabia_body"):
	man = off_white(find("arabia_body"))
	s = 500
	bg = Image.new("RGB", (man.width, man.height))
	g = np.linspace(0, 1, man.height)[:, None, None] * 2.6
	sky = np.clip(np.array([34, 32, 74]) * (1 - g) + np.array([196, 128, 74]) * g, 0, 255)
	bg = Image.fromarray(np.broadcast_to(sky, (man.height, man.width, 3)).astype(np.uint8))
	bg.paste(man, (0, 0), man)
	pad = Image.new("RGB", (man.width, man.height + 60), (34, 32, 74))
	pad.paste(bg, (0, 60))
	al = Image.new("L", pad.size)
	al.paste(man.getchannel("A"), (0, 60))
	card(pad, al, man.width // 2 - s // 2, 20, s, "card_hero_4b")

# the two hidden blades: crossed in the golden shield, and the envoy's alone at the end of the map
jing, taab = off_white(find("china_weapon")), off_white(find("arabia_weapon"))
d = jing.rotate(-90, expand=True)
d.resize((220, round(220 * d.height / d.width)), Image.LANCZOS).save(os.path.join(PASS, "map_dagger.png"), optimize=True)
em = Image.open(os.path.join(PASS, "emblem.png")).convert("RGBA")
K = 4
big = em.resize((em.width * K, em.height * K), Image.LANCZOS)
inner = [(36, 41), (70, 27), (104, 41), (100, 82), (70, 97), (40, 82)]
fill = Image.new("RGBA", big.size)
dr = ImageDraw.Draw(fill)
dr.polygon([(x * K, y * K) for x, y in inner], fill=(52, 14, 20, 255))
dr.polygon([(x * K, y * K) for x, y in (inner[0], inner[1], inner[4], inner[5])], fill=(84, 22, 30, 255))
big.alpha_composite(fill)
for im, a in ((taab, 38), (jing, -38)):
	h = 74 * K
	b = im.resize((round(im.width * h / im.height), h), Image.LANCZOS).rotate(a, expand=True, resample=Image.BICUBIC)
	at = (70 * K - b.width // 2, 62 * K - b.height // 2)
	sh = Image.new("RGBA", b.size)
	sh.putalpha(b.getchannel("A").filter(ImageFilter.GaussianBlur(5)).point(lambda v: int(v * 0.8)))
	big.alpha_composite(sh, (at[0] + 5, at[1] + 7))
	big.alpha_composite(b, at)
big.resize(em.size, Image.LANCZOS).save(os.path.join(PASS, "emblem_4.png"), optimize=True)

p = find("pass4_frame")
if p:
	f = key_magenta(Image.open(p))
	l, top, r, low = box(f)          # a square round the middle of the ring, or it comes out an oval
	m, k = f.width // 2, max(f.width // 2 - min(l, top), max(r, low) - f.width // 2)
	small(f.crop((m - k, m - k, m + k, m + k)), 384, 384).save(os.path.join(A, "frames", "frame_arena_season4.png"), optimize=True)
