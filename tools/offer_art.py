"""Cuts Yahya's Gemini pictures for the store's Daily and Supplies pages.
  python3 tools/offer_art.py /mnt/project-files/crown96-store/offers/gemini
In: chests, icons, buttons, ribbon, card_<gems|mats|shards|books> (flat green behind), daily_banner,
supply_banner (.jpg/.png). Out: assets/art/offers/, assets/art/store/rail_*.png and
website/img/shop/. A supply card that is not painted yet is made from the gem card, with
another colour and the item's icon. Needs numpy, opencv, scipy, Pillow."""
import glob, os, sys
import cv2
import numpy as np
from PIL import Image
from scipy import ndimage as nd

SRC = sys.argv[1]
ART, STORE, WEB = "assets/art/offers/", "assets/art/store/", "website/img/shop/"
os.makedirs(ART, exist_ok=True)

def src(name):
    g = glob.glob(f"{SRC}/{name}.*")
    return Image.open(g[0]).convert("RGB") if g else None

def key(im):
    """Flat green out, soft edges and glows kept, no green rim."""
    a = np.asarray(im).astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    al = 1 - np.clip(g - np.maximum(r, b), 0, 255) / 255.0
    al = np.clip((al - 0.14) / 0.72, 0, 1)
    k = np.maximum(al, 0.05)[..., None]
    f = np.clip((a - (1 - k) * np.array([0, 255, 0])) / k, 0, 255)
    f[..., 1] = np.where(al < 0.999, np.minimum(f[..., 1], np.maximum(f[..., 0], f[..., 2])), f[..., 1])
    return Image.fromarray(np.dstack([f, al * 255]).astype(np.uint8), "RGBA")

def parts(im, n):
    """The n biggest separate things, left to right, each cropped."""
    al = np.asarray(im)[..., 3] > 40
    lab, m = nd.label(nd.binary_dilation(al, iterations=14))
    size = nd.sum(al, lab, range(1, m + 1))
    big = sorted(np.argsort(size)[-n:] + 1, key=lambda i: nd.center_of_mass(lab == i)[1])
    out = []
    for i in big:
        a = np.asarray(im).copy()
        a[lab != i] = 0
        p = Image.fromarray(a, "RGBA")
        out.append(p.crop(p.getbbox()))
    return out

def fit(im, w, h):
    k = min(w / im.width, h / im.height)
    p = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    c = Image.new("RGBA", (w, h))
    c.alpha_composite(p, ((w - p.width) // 2, (h - p.height) // 2))
    return c

# ---- chests, menu icons, ribbon, banners ----
im = src("chests")
if im:
    cs = parts(key(im), 3)
    for i, c in enumerate(cs):
        fit(c, 400, 380).save(f"{ART}chest_{i + 1}.png", optimize=True)
        fit(c, 320, 300).save(f"{WEB}chest_{i + 1}.png", optimize=True)
    al = Image.new("RGBA", (420, 330))
    for c, x, y in zip(cs, (0, 210, 95), (0, 0, 120)):
        al.alpha_composite(fit(c, 210, 205), (x, y))
    al.save(WEB + "chest_all.png", optimize=True)
im = src("icons")
if im:
    for c, n in zip(parts(key(im), 2), ("daily", "supply")):
        fit(c, 128, 128).save(f"{STORE}rail_{n}.png", optimize=True)
im = src("ribbon")
if im:
    r = key(im)
    r = r.crop(r.getbbox())
    r.resize((1400, round(r.height * 1400 / r.width)), Image.LANCZOS).save(ART + "ribbon.png", optimize=True)
for n in ("daily_banner", "supply_banner"):
    im = src(n)
    if im:
        im.resize((1600, round(im.height * 1600 / im.width)), Image.LANCZOS).save(f"{ART}{n}.jpg", quality=88)
        im.resize((1280, round(im.height * 1280 / im.width)), Image.LANCZOS).save(f"{WEB}{n}.jpg", quality=84)

im = src("buttons")
if im:   # three plates, top to bottom: buy, gold, grey
    k = np.asarray(key(im)).copy()
    lab, m = nd.label(nd.binary_dilation(k[..., 3] > 40, iterations=8))
    size = nd.sum(k[..., 3] > 40, lab, range(1, m + 1))
    for i, n in zip(sorted(np.argsort(size)[-3:] + 1, key=lambda i: nd.center_of_mass(lab == i)[0]), ("buy", "gold", "grey")):
        a = k.copy()
        a[lab != i] = 0
        c = Image.fromarray(a, "RGBA")
        c = c.crop(c.getbbox())
        c.resize((round(c.width * 120 / c.height), 120), Image.LANCZOS).save(f"assets/art/buttons/store_{n}.png", optimize=True)

# ---- supply cards (all four share one satchel; numbers are for a 1500 x 2000 picture) ----
X0, X1 = 226, 1274
def crown(rgb):
    x, y, w, h = 585, 1150, 330, 262
    c = np.asarray(rgb)[y:y + h, x:x + w][..., ::-1].copy()
    m = np.zeros(c.shape[:2], np.uint8)
    cv2.grabCut(c, m, (12, 12, w - 24, h - 24), np.zeros((1, 65)), np.zeros((1, 65)), 8, cv2.GC_INIT_WITH_RECT)
    k = nd.binary_fill_holes(nd.binary_opening((m == 1) | (m == 3), iterations=2))
    lab, n = nd.label(k)
    k = lab == 1 + int(np.argmax(nd.sum(k, lab, range(1, n + 1))))
    a = cv2.GaussianBlur((k * 255).astype(np.uint8), (3, 3), 0)
    o = Image.fromarray(np.dstack([c[..., ::-1], a]), "RGBA")
    return o.crop(o.getbbox())

def card(im):
    """Picture on top, then a plain leather front long enough for the words and the button.
    The crown buckle moves up to the edge between them, so that nothing sits under the words."""
    rgb = im.resize((1500, 2000), Image.LANCZOS)
    k = key(rgb)
    top = k.crop((X0, 190, X1, 1160))          # picture + the roll of the flap
    mid = k.crop((X0, 1550, X1, 1614))         # plain leather between the stitches
    end = k.crop((X0, 1614, X1, 1806))
    n = 9
    out = Image.new("RGBA", (X1 - X0, top.height + mid.height * n + end.height))
    out.paste(top, (0, 0))
    for i in range(n):
        out.paste(mid if i % 2 else mid.transpose(Image.FLIP_TOP_BOTTOM), (0, top.height + i * mid.height))
    # the plain middle in one piece, so that the leather shows no repeating pattern
    w, h = 740, mid.height * n
    plain = mid.crop((154, 0, 154 + w, mid.height)).resize((w, h), Image.BICUBIC)
    fade = Image.fromarray(np.tile(np.clip(np.minimum(np.arange(w), w - 1 - np.arange(w)) * 6, 0, 255).astype(np.uint8), (h, 1)))
    out.paste(plain, (154, top.height), fade)
    out.paste(end, (0, top.height + n * mid.height))
    a = np.asarray(out).astype(float)          # a soft shadow under the flap
    for i in range(46):
        a[top.height + i, :, :3] *= 0.35 + 0.65 * i / 46
    out = Image.fromarray(a.astype(np.uint8), "RGBA")
    c = crown(rgb)
    c = c.resize((round(c.width * 0.72), round(c.height * 0.72)), Image.LANCZOS)
    out.alpha_composite(c, ((out.width - c.width) // 2, 868 - c.height + 30))
    return rgb, out

def stand_in(gems, col, icon, art=None):
    """The gem card with its red ground in another colour and an item's icon on it, or with
    the picture of a card that came in another frame (art), so that all four cards match."""
    a = np.asarray(gems.resize((1500, 2000), Image.LANCZOS)).copy()
    hsv = cv2.cvtColor(a, cv2.COLOR_RGB2HSV).astype(int)
    red = ((hsv[..., 0] < 8) | (hsv[..., 0] > 172)) & (hsv[..., 1] > 130)
    red[:, :345] = red[:, 1160:] = False
    red[:195] = red[1000:] = False
    inside = red.copy()
    inside[:, :575] &= (np.arange(2000)[:, None] > 480)
    lab, _ = nd.label(inside)
    ground = nd.binary_fill_holes(nd.binary_closing(lab == lab[400, 750], iterations=4))
    yy, xx = np.mgrid[0:2000, 0:1500]
    d = np.clip(np.hypot(xx - 750, yy - 650) / 520, 0, 1)[..., None]
    grad = np.array(col) * (1.15 - 0.85 * d)
    ribbon = red & ~ground
    f = a.astype(float)
    f[ribbon] = (hsv[..., 2][ribbon][:, None] / 190.0) * np.array(col)
    f[ground] = grad[ground]
    o = Image.fromarray(np.clip(f, 0, 255).astype(np.uint8)).convert("RGBA")
    if art is not None:
        x0, y0, x1, y1 = Image.fromarray(ground).getbbox()
        pic = art.resize((x1 - x0, round(art.height * (x1 - x0) / art.width)), Image.LANCZOS)
        top = (pic.height - (y1 - y0)) // 2 + 8
        full = Image.new("RGB", (1500, 2000))
        full.paste(pic.crop((0, top, pic.width, top + y1 - y0)), (x0, y0))
        m = cv2.GaussianBlur((ground * 255).astype(np.uint8), (3, 3), 0)
        o.paste(full, (0, 0), Image.fromarray(m))
        return o.convert("RGB")
    p = Image.open(icon).convert("RGBA")
    p = fit(p.crop(p.getbbox()), 440, 440)
    o.alpha_composite(p, (530, 450))
    return o.convert("RGB")

gems = src("card_gems")
stand = {"shards": ((112, 52, 170), "assets/art/tavern/item_shard.png"), "books": ((40, 84, 178), "assets/art/tavern/item_xp_l.png")}
for n in ("gems", "mats", "shards", "books"):
    im = src("card_" + n)
    if im is None:
        if gems is None or n not in stand:
            continue
        im = stand_in(gems, *stand[n])
        print("stand-in for card_" + n)
    elif n in stand:   # his shard and book cards have a book-like frame: their picture goes into the satchel
        art = im.resize((1500, 2000), Image.LANCZOS).crop((354, 336, 1146, 1112))
        im = stand_in(gems, *stand[n], art)
    rgb, c = card(im)
    c.resize((520, round(c.height * 520 / c.width)), Image.LANCZOS).save(f"{ART}card_{n}.png", optimize=True)
    rgb.crop((345, 318, 1156, 1008)).resize((560, 476), Image.LANCZOS).save(f"{WEB}sup_{n}.jpg", quality=86)
    print(n, c.size)

# ---- welcome chest: a moving picture (GIF, 640 x 360 with black bars) ----
# A still strip of the hall that fades out to the right, and a sheet of the chest's frames.
f = f"{SRC}/welcome_banner.gif"
if os.path.exists(f):
    g = Image.open(f)
    fr = []
    for i in range(g.n_frames):
        g.seek(i)
        fr.append(np.asarray(g.convert("RGB"))[88:252])
    calm = [cv2.bilateralFilter(np.median(fr[max(0, i - 1):i + 2], axis=0).astype(np.uint8), 5, 22, 3) for i in range(len(fr))]
    hall = Image.fromarray(np.median(fr, axis=0).astype(np.uint8)).resize((1280, 328), Image.LANCZOS).convert("RGBA")
    a = np.clip((1180 - np.arange(1280)) / 620, 0, 1)
    hall.putalpha(Image.fromarray(np.tile((a * 255).astype(np.uint8), (328, 1))))
    hall.save(ART + "welcome_hall.png", optimize=True)
    w, h = 345, 246   # 230 x 164 of the picture, 1.5 times
    sheet = Image.new("RGB", (w * 6, h * 5))
    for i, c in enumerate(calm[:30]):
        sheet.paste(Image.fromarray(c[:, :230]).resize((w, h), Image.LANCZOS), (i % 6 * w, i // 6 * h))
    sheet.save(ART + "welcome_chest.jpg", quality=90)
