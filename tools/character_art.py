#!/usr/bin/env python3
"""Put a new commander's and a new civilization's Gemini pictures into the game.

  python3 tools/character_art.py SRC_DIR ID CIV      e.g. ... foe_thutmose_iii egypt

SRC_DIR holds the pictures under the names of characters/<ID>/GEMINI_PROMPTS.md
(.png or .jpg). A picture that is not there is skipped, so the tool can be run
again when more arrive. Six still stickers become 30-frame sheets with a small
motion of their own (GIFs cut by b3d_emoji_art.py can replace them later).
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
CELL, COLS, FRAMES = 144, 6, 30
NAMES = ["laugh", "thumbs", "cool", "love", "cry", "angry"]


def key_magenta(im, lo=50.0, hi=140.0):
	a = np.asarray(im.convert("RGB")).astype(np.float32)
	r, g, b = a[..., 0], a[..., 1], a[..., 2]
	m = np.minimum(r, b) - g
	al = 1.0 - np.clip((m - lo) / (hi - lo), 0, 1)
	spill, lim = m > 12, g + 12
	r, b = np.where(spill, np.minimum(r, lim), r), np.where(spill, np.minimum(b, lim), b)
	return Image.fromarray(np.dstack([r, g, b, al * 255]).clip(0, 255).astype(np.uint8), "RGBA")


def key_green(im, lo=40.0, hi=120.0):
	a = np.asarray(im.convert("RGB")).astype(np.float32)
	r, g, b = a[..., 0], a[..., 1], a[..., 2]
	top = np.maximum(r, b)
	al = 1.0 - np.clip((g - top - lo) / (hi - lo), 0, 1)
	g = np.minimum(g, top + 8)
	return Image.fromarray(np.dstack([r, g, b, al * 255]).clip(0, 255).astype(np.uint8), "RGBA")


def solid_inside(keyed, im):
	"""A purple flower on a crest looks like the magenta: only what reaches the edge of the picture is background."""
	a = np.array(keyed)
	lab, _ = ndimage.label(a[..., 3] < 250)
	edge = np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]])
	inside = ~np.isin(lab, edge[edge > 0])
	core = ndimage.binary_erosion(inside, iterations=3)
	a[core, :3] = np.asarray(im.convert("RGB"))[core]
	a[inside, 3] = 255
	return Image.fromarray(a, "RGBA")


def key_sticker(im, near=5):
	"""The magenta goes only where it is real: a violet gem or a pink heart on a sticker keeps its colour."""
	a = np.array(key_magenta(im))
	c = np.asarray(im.convert("RGB")).astype(np.float32)
	strong = np.minimum(c[..., 0], c[..., 2]) - c[..., 1] > 170
	strong = ndimage.binary_opening(strong, iterations=2)
	far = ~ndimage.binary_dilation(strong, iterations=near)
	a[far, :3] = c[far].astype(np.uint8)
	a[far, 3] = 255
	return Image.fromarray(a, "RGBA")


def icon_ground(side):
	"""The dark blue and red ground of the other icons, for icons that come without one."""
	y, x = np.mgrid[0:side, 0:side] / side - 0.5
	d = np.clip(np.hypot(x, y - 0.12) * 1.5, 0, 1)[..., None]
	c = np.array([112, 34, 38]) * (1 - d) + np.array([26, 34, 54]) * d
	return Image.fromarray(c.astype(np.uint8), "RGB").convert("RGBA")


def box(im, n=3):
	a = np.asarray(im)[..., 3] > 120
	xs, ys = np.where(a.sum(0) > n)[0], np.where(a.sum(1) > n)[0]
	return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


def small(im, w, h):
	"""Premultiplied, so the hidden colour round the edge does not bleed in."""
	return im.convert("RGBa").resize((w, h), Image.LANCZOS).convert("RGBA")


def cover(im, w, h, up=0.5):
	k = max(w / im.width, h / im.height)
	im = im.convert("RGB").resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
	x, y = (im.width - w) // 2, round((im.height - h) * up)
	return im.crop((x, y, x + w, y + h))


def save(im, *path, **kw):
	p = os.path.normpath(os.path.join(ART, *path))
	os.makedirs(os.path.dirname(p), exist_ok=True)
	im.save(p, **kw)
	print(os.path.relpath(p), im.size, os.path.getsize(p) // 1024, "KB")


def motion(name, i):
	"""dx, dy (parts of the cell), turn in degrees, width, height for frame i."""
	a = math.tau * i / FRAMES
	if name == "laugh":
		j = abs(math.sin(a * 3))
		return 0, -0.05 * j, 3 * math.sin(a * 3), 1 + 0.03 * (1 - j), 1 - 0.04 * (1 - j)
	if name == "thumbs":
		p = max(0.0, math.sin(a * 2))
		return 0, -0.03 * p, -5 * p, 1 + 0.05 * p, 1 + 0.05 * p
	if name == "cool":
		return 0.02 * math.sin(a), 0, 4 * math.sin(a), 1, 1 + 0.015 * math.sin(a * 2)
	if name == "love":
		p = max(0.0, math.sin(a * 4)) * (1.0 if i % 15 < 8 else 0.5)
		return 0, 0, 2 * math.sin(a), 1 + 0.07 * p, 1 + 0.07 * p
	if name == "cry":
		return 0.012 * math.sin(a * 6), 0.012 * math.sin(a * 3), 1.5 * math.sin(a * 3), 1, 1 + 0.02 * math.sin(a * 3)
	return 0.022 * math.sin(a * 7), 0.01 * math.cos(a * 5), 2.5 * math.sin(a * 5), 1.02, 1.02 + 0.02 * math.sin(a * 2)


def sticker(im, name):
	im = im.crop(box(im))
	room = CELL * 0.84
	k = room / max(im.size)
	big = small(im, round(im.width * k * 2), round(im.height * k * 2))
	sheet = Image.new("RGBA", (CELL * COLS, CELL * (FRAMES // COLS)))
	for i in range(FRAMES):
		dx, dy, turn, sx, sy = motion(name, i)
		s = CELL * 2
		pic = big.resize((round(big.width * sx), round(big.height * sy)), Image.BICUBIC)
		cell = Image.new("RGBA", (s, s))
		cell.paste(pic, ((s - pic.width) // 2, round(s * 0.93) - pic.height))   # stands on its base
		cell = cell.convert("RGBa").rotate(turn, Image.BICUBIC, center=(s / 2, s * 0.9), translate=(dx * s, dy * s))
		cell = cell.resize((CELL, CELL), Image.LANCZOS).convert("RGBA")
		sheet.paste(cell, (i % COLS * CELL, i // COLS * CELL))
	return sheet.quantize(256, method=Image.FASTOCTREE, dither=Image.NONE)


def main(src, who, civ):
	short = who.split("_", 1)[1]

	def pic(*names):
		for n in names:
			for e in (".png", ".jpg", ".jpeg"):
				if os.path.exists(os.path.join(src, n + e)):
					return Image.open(os.path.join(src, n + e))
		print("missing:", names[0])
		return None

	if im := pic("crest_%s_sheet" % civ):
		w = im.width // 2
		for half, suf, h in ((0, "", 220), (1, "_on", 220)):
			c = im.crop((half * w, 0, (half + 1) * w, im.height))
			c = solid_inside(key_magenta(c), c)
			c = c.crop(box(c))
			save(small(c, round(c.width * h / c.height), h), "art/civs/crest_%s%s.png" % (civ, suf), optimize=True)
	if im := pic("city_%s" % civ):
		save(cover(im, 768, 384, 0.4), "art/civs/city_%s.jpg" % civ, quality=90)
		save(cover(im, 1600, 900), "art/civs/pickbg_%s.jpg" % civ, quality=88)
	if im := pic("card_%s" % civ):
		save(cover(im, 432, 768), "art/civs/card_%s.png" % civ, optimize=True)
	if im := pic("platform_%s" % civ):
		# the painted shadow and loose sand on the magenta go: only the solid stone stays
		p = key_magenta(im, 0, 22)
		a = np.asarray(p)[..., 3] > 200
		run = [np.where(a[y])[0] for y in range(a.shape[0])]
		keep = np.zeros_like(a)
		for y, xs in enumerate(run):
			if len(xs) > im.width * 0.12:
				keep[y, xs.min():xs.max() + 1] = True
		q = np.array(p)
		q[..., 3] = np.where(keep, q[..., 3], 0)
		p = Image.fromarray(q, "RGBA")
		p = p.crop(box(p))
		save(small(p, 512, round(p.height * 512 / p.width)), "art/civs/platform_%s.png" % civ, optimize=True)
	if im := pic("13_card"):
		save(cover(im, 432, 768), "art/display/%s_card.png" % who, optimize=True)
	if im := pic("07_profile_portrait"):
		save(cover(im, 256, 256).convert("RGBA"), "portraits/custom/c_%s.png" % short, optimize=True)
	elif im := pic("13_card"):
		# until the portrait comes: head and chest out of his own card
		s = round(im.width * 0.56)
		x, y = round(im.width * 0.235), round(im.height * 0.085)
		save(im.crop((x, y, x + s, y + s)).convert("RGBA").resize((256, 256), Image.LANCZOS), "portraits/custom/c_%s.png" % short, optimize=True)
	if im := pic("12_gold_head"):
		p = key_green(im)
		p = p.crop(box(p))
		save(small(p, round(p.width * 220 / p.height), 220), "art/tavern/head_%s.png" % short, optimize=True)
	if im := pic("11_skill_icons"):
		p = key_green(im)
		a = np.asarray(p)[..., 3] > 120
		# the four quarters of the sheet hold one icon each
		q = im.width // 4
		boxes = []
		for n in range(4):
			x0, y0, x1, y1 = box(p.crop((n * q, 0, (n + 1) * q, im.height)), 12)
			boxes.append((x0 + n * q, y0, x1 + n * q, y1))
		side = max(max(x1 - x0, y1 - y0) for x0, y0, x1, y1 in boxes)
		for n, (x0, y0, x1, y1) in enumerate(boxes):
			if a[y0:y1, x0:x1].mean() > 0.97:
				c = im.crop((x0 + 4, y0 + 4, x1 - 4, y1 - 4)).convert("RGBA")
			else:
				# drawn on the bare green: put it on a dark ground like the others
				x, y = (x0 + x1 - side) // 2, (y0 + y1 - side) // 2
				c = icon_ground(side)
				c.alpha_composite(p.crop((x, y, x + side, y + side)))
			c = c.resize((128, 128), Image.LANCZOS)
			disc = Image.new("L", (512, 512))
			ImageDraw.Draw(disc).ellipse((2, 2, 509, 509), fill=255)
			c.putalpha(disc.resize((128, 128), Image.LANCZOS))
			save(c, "art/commanders", "skill_%s_0.png" % who if n == 0 else "pas_%s_%d.png" % (who, n - 1), optimize=True)
	if im := pic("stickers_sheet", "emoji_%s_sheet" % short):
		p = key_sticker(im)
		W, H = im.size
		a = np.asarray(p)[..., 3] > 120
		# the row split sits in the emptiest line near the middle
		mid = [y for y in range(int(H * 0.44), int(H * 0.56)) if a[y].sum() == a[int(H * 0.44):int(H * 0.56)].sum(1).min()]
		cut = mid[len(mid) // 2]
		for n, name in enumerate(NAMES):
			c, r = n % 3, n // 3
			y0, y1 = (0, cut) if r == 0 else (cut, H)
			# a waving hand may reach over the third: cut each row in its emptiest columns
			xs = [0]
			for k in (1, 2):
				lo, hi = int(W * (k / 3 - 0.05)), int(W * (k / 3 + 0.05))
				full = a[y0:y1, lo:hi].sum(0)
				free = np.where(full == full.min())[0]
				xs.append(lo + int(free[np.abs(free + lo - W * k / 3).argmin()]))
			xs.append(W)
			cell = p.crop((xs[c], y0, xs[c + 1], y1))
			save(sticker(cell, name), "art/b3d/emoji/%s/%s.png" % (short, name), optimize=True)


if __name__ == "__main__":
	main(*sys.argv[1:4])
