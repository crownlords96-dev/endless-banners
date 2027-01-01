#!/usr/bin/env python3
"""Season three of the Battle Pass (Harald): Yahya's Gemini pictures -> the game's files.
	python3 -I tools/pass_season3_art.py SRC_DIR
The pictures of the oath take the usual names, those of the crowned king get "_r"
(BattlePass.pic). A picture that has not come is skipped (the names it looks for are listed
first to last), so the tool runs again when more arrive. pass3_frame.png/.jpg is the still
season frame and pass3_frame_anim.mp4 its film, both on flat magenta."""
import glob
import os
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from character_art import box, key_magenta, small  # noqa: E402

A = os.path.join(HERE, "..", "assets")
PASS = os.path.join(A, "art", "pass")
FRAMES = os.path.join(A, "art", "frames")
SRC = sys.argv[1]
WHO, SHORT = "foe_harald", "harald"


def find(*names):
	for n in names:
		for e in (".png", ".jpg", ".jpeg"):
			p = os.path.join(SRC, n + e)
			if os.path.exists(p):
				return p
	print("missing:", names[0])
	return None


PORTRAIT = {"": ("07_profile_portrait_steel", "07_profile_portrait_gold_nocrown"), "_r": ("07_profile_portrait_king",)}
CARD = {"": ("13_card_steel", "13_card_gold_nocrown"), "_r": ("13_card_king", "13_card_gold_nocrown")}
PAGE = {"bg_pass_3": ("pass3_bg_prizes", "pass3_bg_prizes_steel_small"), "bg_pass_3_r": ("pass3_bg_prizes_king",),
	"bg_missions_3": ("pass3_bg_missions", "pass3_bg_missions_small")}

# card, portrait, icons, statue, stickers: the king first, then the oath under the plain names
for kind in ("_r", ""):
	with tempfile.TemporaryDirectory() as t:
		want = {"13_card": find(*CARD[kind]), "07_profile_portrait": find(*PORTRAIT[kind])}
		if kind == "":
			want.update({n: find(n) for n in ("11_skill_icons", "12_gold_head", "emoji_harald_sheet")})
		for n, p in want.items():
			if p:
				Image.open(p).convert("RGB").save(os.path.join(t, n + ".png"))
		subprocess.run([sys.executable, os.path.join(HERE, "character_art.py"), t, WHO, "vikings"], check=True, stdout=subprocess.DEVNULL)
	if kind:
		for p in ("art/display/%s_card" % WHO, "portraits/custom/c_%s" % SHORT):
			os.replace(os.path.join(A, p + ".png"), os.path.join(A, p + "_r.png"))

# the pages
for out, names in PAGE.items():
	p = find(*names) or next(iter(glob.glob(os.path.join(SRC, names[-1] + ".gif"))), None)
	if p:
		im = Image.open(p)
		if getattr(im, "n_frames", 1) > 4:       # a small film: neighbours together lose the grain of its few colours
			fs = []
			for i in (0, 1, 2, im.n_frames - 2, im.n_frames - 1):
				im.seek(i)
				fs.append(np.asarray(im.convert("RGB")))
			im = Image.fromarray(np.median(np.stack(fs), 0).astype(np.uint8))
		im = im.convert("RGB")
		h = round(im.width * 9 / 16)
		im.crop((0, (im.height - h) // 2, im.width, (im.height - h) // 2 + h)).resize((2000, 1125), Image.LANCZOS).save(
			os.path.join(PASS, out + ".jpg"), quality=90, optimize=True)

# his own card on the first level: the golden frame of season one, his hair (or crown) over the edge
old = Image.open(os.path.join(PASS, "card_hero_1.png")).convert("RGBA")
W, H = old.size
L, T, R, B = 13, 63, W - 13, H - 15
frame = old.copy()
low = old.crop((0, H - 40, W, H)).transpose(Image.FLIP_TOP_BOTTOM)
frame.paste(Image.new("RGBA", (W, T + 25)), (0, 0))
frame.paste(low, (0, T - 15))
for kind in ("", "_r"):
	im = Image.open(find(*PORTRAIT[kind])).convert("RGB").resize((2048, 2048), Image.LANCZOS)
	cw, top = R - L, 58
	s = 1110
	h = round(s * (B - T + top) / cw)
	x, y = 475, 215
	big = im.crop((x, y, x + s, y + h)).resize((cw, B - T + top), Image.LANCZOS)
	card = frame.copy()
	card.paste(big.crop((0, top, cw, B - T + top)), (L, T))
	a = np.asarray(big).astype(float)
	gold = np.clip((a[..., 0] - a[..., 2] - 40) / 40, 0, 1)      # warm on a cold night sky
	gold[top + 8:] = 0
	lab, n = ndimage.label(gold > 0.4)
	one = 1 + int(np.argmax(ndimage.sum(gold > 0.4, lab, range(1, n + 1))))
	solid = ndimage.binary_fill_holes(ndimage.binary_closing(lab == one, iterations=3))
	al = ndimage.gaussian_filter(solid.astype(float), 0.7)
	al[top + 8:] = 0
	hair = big.convert("RGBA")
	hair.putalpha(Image.fromarray((al * 255).astype(np.uint8)))
	card.alpha_composite(hair, (L, T - top))
	card.save(os.path.join(PASS, "card_hero_3%s.png" % kind), optimize=True)

# the shield beside the title: his own round shield on night blue in the golden shield
em = Image.open(os.path.join(PASS, "emblem.png")).convert("RGBA")
K = 4
big = em.resize((em.width * K, em.height * K), Image.LANCZOS)
inner = [(36, 41), (70, 27), (104, 41), (100, 82), (70, 97), (40, 82)]
fill = Image.new("RGBA", big.size)
d = ImageDraw.Draw(fill)
d.polygon([(x * K, y * K) for x, y in inner], fill=(18, 34, 64, 255))
d.polygon([(x * K, y * K) for x, y in (inner[0], inner[1], inner[4], inner[5])], fill=(28, 52, 92, 255))
big.alpha_composite(fill)
m = Image.open(find("03_shield")).convert("RGB")
a = np.asarray(m).astype(int)
a = ndimage.binary_fill_holes(np.abs(a - a[4, 4]).max(2) > 24)
lab, n = ndimage.label(a)
a = lab == 1 + int(np.argmax(ndimage.sum(a, lab, range(1, n + 1))))
m = m.convert("RGBA")
m.putalpha(Image.fromarray((ndimage.binary_erosion(a, iterations=3) * 255).astype(np.uint8)))
m = m.crop(m.getbbox())
h = 56 * K
m = m.resize((round(m.width * h / m.height), h), Image.LANCZOS)
big.alpha_composite(m, (70 * K - m.width // 2, 34 * K))
big.resize(em.size, Image.LANCZOS).save(os.path.join(PASS, "emblem_3.png"), optimize=True)

# the season frame, and its film as 32 small pictures, 8 in a row
if p := find("pass3_frame"):
	f = key_magenta(Image.open(p))
	f = f.crop(box(f))
	small(f, 384, 384).save(os.path.join(FRAMES, "frame_arena_season3.png"), optimize=True)
film = os.path.join(SRC, "pass3_frame_anim.mp4")
if os.path.exists(film):
	with tempfile.TemporaryDirectory() as t:
		subprocess.run(["ffmpeg", "-v", "error", "-i", film, os.path.join(t, "%05d.png")], check=True)
		fs = sorted(glob.glob(os.path.join(t, "*.png")))
		pics = [key_magenta(Image.open(fs[len(fs) * i // 32])) for i in range(32)]
	bs = np.array([box(p) for p in pics])
	b = (bs[:, 0].min(), bs[:, 1].min(), bs[:, 2].max(), bs[:, 3].max())      # one cut for all: it must not shake
	sheet = Image.new("RGBA", (8 * 192, 4 * 192))
	for i, p in enumerate(pics):
		sheet.paste(small(p.crop(b), 192, 192), (i % 8 * 192, i // 8 * 192))
	sheet.save(os.path.join(FRAMES, "frame_arena_season3_anim.png"), optimize=True)
else:
	print("missing: pass3_frame_anim.mp4")
