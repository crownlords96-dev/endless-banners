"""The pictures of the two weapon looks (Battle Pass season three), from Yahya's Gemini ones.

python3 tools/weapon_look_art.py /mnt/project-files/crown96-battle-pass/season3/weapon_looks

Looks for <look>_band, <look>_grip, <look>_medal (.png/.jpg/.jpeg; look = north, king) and writes
assets/art/looks/. Where one is missing it draws a plain stand-in, so the game always has all six.
band = white on black, kept as a mask and made to tile; grip = made to tile; medal = magenta keyed.
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SRC = sys.argv[1] if len(sys.argv) > 1 else ""
OUT = "assets/art/looks/"
os.makedirs(OUT, exist_ok=True)

def find(name):
	for e in (".png", ".jpg", ".jpeg"):
		if SRC and os.path.exists(os.path.join(SRC, name + e)):
			return Image.open(os.path.join(SRC, name + e)).convert("RGB")
	print("stand-in:", name)
	return None

def tile(a, axis, part=0.06):
	"""The far edge fades into what comes before the near one, so the picture repeats without a seam."""
	n = a.shape[axis]; k = max(2, int(n * part))
	a = np.moveaxis(a.astype(float), axis, 0)
	body = a[k:].copy()
	w = np.linspace(0, 1, k).reshape(-1, *[1] * (a.ndim - 1))
	body[-k:] = body[-k:] * (1 - w) + a[:k] * w
	return np.moveaxis(body, 0, axis)

def band(name, rich):
	im = find(name)
	if im is not None:
		g = np.asarray(im.convert("L")).astype(float)
		rows = np.where((g > 120).mean(1) > 0.02)[0]
		g = g[max(0, rows[0] - 4):rows[-1] + 5]
		# a strip longer than 21:9 once its black margins are gone: as many whole repeats of its
		# pattern as come nearest to 21:9, cut where the picture really repeats
		want = g.shape[0] * 512 / 216
		if g.shape[1] > want * 1.4:
			k = int(g.shape[0] * 0.3)
			ws = range(int(want * 0.8), int(min(want * 1.25, g.shape[1] - k)))
			w = min(ws, key=lambda n: np.abs(g[:, :k] - g[:, n:n + k]).mean())
			g = g[:, :w]
		else:
			g = tile(g, 1)
	else:
		W, H = 1344, 576
		im = Image.new("L", (W, H), 0); d = ImageDraw.Draw(im)
		mid, amp, n = H / 2, H * 0.27, 4
		seg = [[(x, mid + s * amp * math.sin(x / W * n * math.pi * 2 / 2 * 2)) for x in range(0, W + 1, 4)] for s in (1, -1)]
		def draw(p, w, c):
			d.line(p, fill=c, width=w, joint="curve")
		for s in (0, 1): draw(seg[s], 52, 255)
		per = W // (n * 2)
		for i in range(n * 2 + 1):          # over and under
			s = seg[i % 2]; x0 = i * per
			part = [p for p in s if abs(p[0] - x0) < per * 0.3]
			if len(part) > 2:
				draw(part, 92, 0); draw(part, 52, 255)
		for i in range(n * 2):
			cx = (i + 0.5) * per; r = 34 if rich else 24
			if rich and i % 2: d.ellipse((cx - r, mid - r, cx + r, mid + r), fill=255)
			else: d.polygon([(cx, mid - r), (cx + r, mid), (cx, mid + r), (cx - r, mid)], fill=255)
		if rich:
			for y in (26, H - 26): d.line((0, y, W, y), fill=255, width=22)
		g = np.asarray(im).astype(float)
	Image.fromarray(np.clip(g, 0, 255).astype(np.uint8)).resize((512, 216), Image.LANCZOS).save(OUT + name + ".png", optimize=True)

def grip(name, leather, cord, stud):
	im = find(name)
	if im is not None:
		s = min(im.size); im = im.crop((0, 0, s, s)).resize((560, 560), Image.LANCZOS)
		a = tile(tile(np.asarray(im), 0), 1)
	else:
		n = 512; y, x = np.mgrid[0:n, 0:n] / n
		t = ((x + y * 3) % 1.0)[..., None]
		a = np.array(leather) * (0.72 + 0.45 * np.sin(t * math.pi))
		line = np.abs(t - 0.5) > 0.44
		a = np.where(line, np.array(cord) * (0.8 + 0.3 * np.sin((x - y * 3) * 60)[..., None]), a)
		dx = ((x * 2) % 1.0 - 0.5); dt = t[..., 0] - 0.5
		a = np.where(((dx * 0.5) ** 2 + (dt * 0.34) ** 2 < 0.0011)[..., None], np.array(stud), a)
	Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).resize((256, 256), Image.LANCZOS).save(OUT + name + ".png", optimize=True)

def medal(name, rim, plate, knot, gem):
	im = find(name)
	if im is not None:
		a = np.asarray(im).astype(int)
		bg = (np.minimum(a[..., 0], a[..., 2]) - a[..., 1] > 90)
		ys, xs = np.where(~bg)
		x0, x1 = np.percentile(xs, [0.1, 99.9]); y0, y1 = np.percentile(ys, [0.1, 99.9])
		c = ((x0 + x1) / 2, (y0 + y1) / 2); r = max(x1 - x0, y1 - y0) / 2 * 0.985
		box = (int(c[0] - r), int(c[1] - r), int(c[0] + r), int(c[1] + r))
		# its own outline (points, a wreath) is cut out by the alpha; the magenta left in the
		# edge takes the colour of the metal just inside it
		off = np.minimum(a[..., 0], a[..., 2]) - a[..., 1] > 35
		off = np.asarray(Image.fromarray((off * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(7))) > 127
		rgb = a.astype(float); y, x = np.mgrid[0:a.shape[0], 0:a.shape[1]]
		on = ~off
		for blur in (6, 24, 90):
			w = np.asarray(Image.fromarray((on * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(blur))).astype(float)
			near = np.stack([np.asarray(Image.fromarray(np.where(on, rgb[..., i], 0).astype(np.uint8)).filter(ImageFilter.GaussianBlur(blur))).astype(float) * 255 / np.maximum(w, 1) for i in range(3)], -1)
			put = off & (w > 12)
			rgb[put] = np.clip(near, 0, 255)[put]
			off = off & ~put
			on = ~off
		al = Image.fromarray((~bg * 255).astype(np.uint8))
		im = Image.fromarray(rgb.astype(np.uint8)); im.putalpha(al)
		im = im.crop(box).resize((256, 256), Image.LANCZOS)
	else:
		S = 1024; im = Image.new("RGB", (S, S), rim); d = ImageDraw.Draw(im); C = S / 2
		o = lambda r, c: d.ellipse((C - r, C - r, C + r, C + r), fill=c)
		o(500, tuple(int(v * 0.45) for v in rim)); o(480, rim); o(400, tuple(int(v * 0.4) for v in rim)); o(385, plate)
		for i in range(8):
			a = i * math.pi / 4; x, y = C + 440 * math.cos(a), C + 440 * math.sin(a)
			d.ellipse((x - 22, y - 22, x + 22, y + 22), fill=tuple(min(255, int(v * 1.3)) for v in rim))
		for i in range(3):
			a = -math.pi / 2 + i * 2 * math.pi / 3; x, y = C + 130 * math.cos(a), C + 130 * math.sin(a)
			d.ellipse((x - 170, y - 170, x + 170, y + 170), outline=tuple(int(v * 0.3) for v in plate), width=74)
			d.ellipse((x - 160, y - 160, x + 160, y + 160), outline=knot, width=46)
		if gem:
			o(125, (30, 50, 80)); o(108, gem); d.polygon([(C - 60, C - 30), (C - 10, C - 80), (C + 30, C - 50), (C - 20, C)], fill=(220, 245, 255))
		im = im.resize((256, 256), Image.LANCZOS)
	im.save(OUT + name + ".png", optimize=True)

band("north_band", False); band("king_band", True)
grip("north_grip", (38, 62, 112), (196, 208, 222), (225, 235, 245)); grip("king_grip", (84, 48, 28), (236, 178, 62), (255, 220, 120))
medal("north_medal", (120, 136, 156), (58, 74, 98), (232, 242, 252), None); medal("king_medal", (232, 172, 58), (150, 96, 30), (255, 214, 110), (70, 180, 255))
