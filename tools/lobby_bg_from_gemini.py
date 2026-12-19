"""Cut Yahya's Gemini lobby background pictures (layers drawn on flat magenta
#FF00FF) into the layers scripts/lobby_bg.gd stacks behind the commander.

    python3 tools/lobby_bg_from_gemini.py <folder> <civ>
    python3 tools/lobby_bg_from_gemini.py --scan      (only rebuild the data file)

Reads from the folder (any of them may be missing):
  <civ>_sky.png     opaque sky            -> sky.jpg
  <civ>_far.png     far hills / sea       -> far.png
  <civ>_mid.png     the city              -> mid.png
  <civ>_near.png    foreground terrace    -> near.png
  <civ>_clouds.png  separate clouds       -> cloud_<n>.png (+ where each one was)
  <civ>_fx.png      6 rows of frames      -> flag_<n>, torch_<n>, bird_<n>,
                                             particle_<n>, sparkle_<n>, mover_<n>
Every picture is brought to 16:9 and W x H (960 x 540) game picture pixels, so
the layers line up; the fx sheet is scaled the same way as the layers.
Output: assets/art/lobby/<civ>/ and scripts/lobby_bg_data.gd (rebuilt from
every civ folder, so the game knows what each civ has).
"""
import os, sys, json
import numpy as np
from PIL import Image

W, H = 960, 540
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
BASE = os.path.join(ROOT, "assets", "art", "lobby")
# civs whose floating particles are soft dust (sand, gold dust), not solid petals/leaves
DUST = {"arabia", "byzantium"}
# civs with purple drawn in (porphyry flags): magenta hue is only un-mixed next to the background
PURPLE = {"byzantium", "japan"}
CIV = ""
ROWS = ["flag", "torch", "bird", "particle", "sparkle", "mover"]


def to_169(im):
    # centre-crop to 16:9 (Gemini sometimes gives 1344x768 or a square)
    w, h = im.size
    if w / h > 16 / 9:
        nw = int(h * 16 / 9)
        im = im.crop(((w - nw) // 2, 0, (w - nw) // 2 + nw, h))
    elif w / h < 16 / 9 - 0.01:
        nh = int(w * 9 / 16)
        im = im.crop((0, (h - nh) // 2, w, (h - nh) // 2 + nh))
    return im


def grow(mask, n):
    m = mask.copy()
    for _ in range(n):
        g = m.copy()
        g[1:] |= m[:-1]
        g[:-1] |= m[1:]
        g[:, 1:] |= m[:, :-1]
        g[:, :-1] |= m[:, 1:]
        m = g
    return m


def key(im):
    """magenta -> transparent. Pixels near the background (thin palm fronds,
    JPEG edges) are a mix of their colour and magenta: the magenta share comes
    from how far red AND blue rise above green, and is un-mixed out of the
    colour (no pink halo). Purple/pink inside the drawing (porphyry, cherry
    petals) is kept: only pixels close to the background are treated."""
    a = np.asarray(im.convert("RGB")).astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    bg = (r > 165) & (b > 165) & (g < 120) & (np.abs(r - b) < 80) & ((r + b) / 2 - g > 90)
    near_bg = grow(bg, 3) & ~bg
    m = np.clip(np.minimum(r - g, b - g) / 170.0, 0.0, 1.0)
    al = 1.0 - m
    out = np.zeros((*a.shape[:2], 4), np.uint8)
    out[..., :3] = a.astype(np.uint8)
    out[..., 3] = 255
    out[bg, 3] = 0
    # magenta-tinted pixels: next to the background, or anywhere with a clear
    # magenta hue (dark magenta between fronds where Gemini mixed it in)
    hue = (np.abs(r - b) < 80) & (r - g > 30) & (b - g > 22)
    if CIV in PURPLE:
        hue &= grow(bg, 6)
    e = ((near_bg & (m > 0.05)) | hue) & ~bg
    sa = np.maximum(al, 0.15)
    out[e, 0] = np.clip((r - 255 * m) / sa, 0, 255)[e]
    out[e, 1] = np.clip(g / sa, 0, 255)[e]
    out[e, 2] = np.clip((b - 255 * m) / sa, 0, 255)[e]
    out[e, 3] = np.where(al < 0.15, 0, al * 255)[e].astype(np.uint8)
    if CIV in PURPLE:
        # purple drawing edges must not un-mix into green: keep their colour, soft edge
        o = out[..., :3].astype(int)
        green = e & (o[..., 1] > o[..., 0]) & (o[..., 1] > o[..., 2])
        out[green, :3] = (a * 0.85).astype(np.uint8)[green]
    return Image.fromarray(out, "RGBA")


def key_soft(im, k=None):
    """for soft painted things on magenta (clouds, glows): every edge pixel is a
    mix of its own colour and magenta. With green ~= k * red in the painted
    colour (warm clouds), alpha = (g / k + 255 - r) / 255, and the colour is
    un-mixed from the magenta, so no pink halo and no green tint."""
    a = np.asarray(im.convert("RGB")).astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    if k is None:
        # the painted colour's green/red ratio, from pixels well inside the drawing
        bg = (r > 165) & (b > 165) & (g < 120) & ((r + b) / 2 - g > 90)
        core = ~grow(bg, 6) & (r > 60)
        k = float(np.median(g[core] / r[core])) if core.sum() > 50 else 0.8
        k = min(max(k, 0.45), 1.0)
    al = np.clip((g / k + 255.0 - r) / 255.0, 0.0, 1.0)
    al[al < 0.08] = 0.0
    safe = np.maximum(al, 1e-3)
    out = np.zeros((*a.shape[:2], 4), np.uint8)
    out[..., 0] = np.clip((r - (1 - al) * 255) / safe, 0, 255)
    out[..., 1] = np.clip(g / safe, 0, 255)
    out[..., 2] = np.clip((b - (1 - al) * 255) / safe, 0, 255)
    out[..., 3] = (al * 255).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def components(alpha, min_px):
    """bounding boxes of the separate drawn things (4-neighbour flood fill)"""
    H_, W_ = alpha.shape
    seen = np.zeros_like(alpha)
    boxes = []
    for y in range(H_):
        row = alpha[y]
        if not row.any():
            continue
        for x in np.where(row & ~seen[y])[0]:
            if seen[y, x]:
                continue
            stack = [(y, x)]
            seen[y, x] = True
            y0 = y1 = y
            x0 = x1 = x
            count = 0
            while stack:
                cy, cx = stack.pop()
                count += 1
                y0, y1, x0, x1 = min(y0, cy), max(y1, cy), min(x0, cx), max(x1, cx)
                for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1)):
                    if 0 <= ny < H_ and 0 <= nx < W_ and alpha[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True
                        stack.append((ny, nx))
            if count >= min_px:
                boxes.append((x0, y0, x1 + 1, y1 + 1))
    return boxes


def runs(flags, min_len):
    out, i, n = [], 0, len(flags)
    while i < n:
        if flags[i]:
            s = i
            while i < n and flags[i]:
                i += 1
            if i - s >= min_len:
                out.append((s, i))
        i += 1
    return out


def merge_close(frames, gap):
    """pieces of one dusty frame closer than gap belong together"""
    out = []
    for f in frames:
        if out and f[0] - out[-1][1] < gap:
            out[-1] = (out[-1][0], f[1])
        else:
            out.append(f)
    return out


def cut_fx(path, out, dust=False):
    im = to_169(Image.open(path).convert("RGB"))
    sc = W / im.size[0]
    k = key(im)
    ks = None
    al = np.asarray(k)[..., 3] > 40
    # rows: drawn pixels, plus faint ones (thin glowing dust) that are clearly not magenta
    c = np.asarray(im).astype(int)
    dist = np.abs(c[..., 0] - 255) + c[..., 1] + np.abs(c[..., 2] - 255)
    bands = runs((al | (dist > 90)).sum(axis=1) > 2, int(im.size[1] * 0.015))
    found = {}
    grid = []
    for name, (y0, y1) in zip(ROWS, bands):
        cols = al[y0:y1].sum(axis=0) > 1
        frames = runs(cols, int(im.size[0] * 0.006))
        if not frames:
            continue
        if name in ("particle", "sparkle"):
            # glowing/dusty things: soft key so no pink halo, colour ratio from this row only
            ks = Image.new("RGBA", im.size, (0, 0, 0, 0))
            ks.paste(key_soft(im.crop((0, y0, im.size[0], y1))), (0, y0))
            sa = np.asarray(ks)[..., 3]
            sal = sa > 60
            if name == "particle" and not dust:
                # solid petals/leaves keep the hard key (true colours); only dust goes soft
                ks = k
                sal = al
            frames = runs(sal[y0:y1].sum(axis=0) > 1, int(im.size[0] * 0.006))
            frames = merge_close(frames, int(im.size[0] * 0.03))
        if name == "particle":
            # every particle is its own picture, cropped tight
            for i, (s, e) in enumerate(frames):
                sub = sal[y0:y1, s:e]
                ys = np.where(sub.any(axis=1))[0]
                c = ks.crop((s, y0 + ys[0], e, y0 + ys[-1] + 1))
                c = c.resize((max(1, round(c.size[0] * sc)), max(1, round(c.size[1] * sc))), Image.LANCZOS)
                c.save(os.path.join(out, "particle_%d.png" % i))
            found[name] = len(frames)
            continue
        if name == "sparkle" and 1 <= len(frames) < 4 and grid:
            # wide glows (water ripples) touch each other: cut the row on the
            # sheet's columns (the centres of a row that split cleanly)
            sp = (grid[-1] - grid[0]) / (len(grid) - 1)
            frames = [(int(c - sp * 0.48), int(c + sp * 0.48)) for c in grid]
        if len(frames) == 6 and not grid and name != "particle":
            grid = [(a + b) / 2 for a, b in frames]
        # animation frames share one box (widest x tallest), bottom-aligned
        # and centred on the frame's lower part so a pole/bracket stays put
        fw = max(e - s for s, e in frames)
        m = sal if name == "sparkle" else al
        ys = np.where(m[y0:y1].any(axis=1))[0]
        top, bot = y0 + ys[0], y0 + ys[-1] + 1
        cxs = []
        for s, e in frames:
            sub = m[top:bot, s:e]
            low = sub[int(sub.shape[0] * 0.75):]
            xs = np.where(low.any(axis=0))[0]
            if len(xs) == 0 or name in ("bird", "sparkle", "mover"):
                xs = np.where(sub.any(axis=0))[0]
            cxs.append(s + ((xs[0] + xs[-1]) / 2 if len(xs) else (e - s) / 2))
        # box wide enough that a flame leaning past the bracket isn't cut
        fw = max(fw, max(2 * max(cx - s, e - cx) for cx, (s, e) in zip(cxs, frames)))
        for i, (s, e) in enumerate(frames):
            cx = cxs[i]
            box = (int(cx - fw / 2) - 2, top, int(cx + fw / 2) + 2, bot)
            c = (ks if name == "sparkle" else k).crop(box)
            if name == "sparkle":
                # left-over magenta tint in the soft glow -> neutral
                a = np.asarray(c).astype(np.float32)
                r, g, b = a[..., 0], a[..., 1], a[..., 2]
                pink = np.minimum(r, b) - g
                fix = pink > 0
                a[..., 0] = np.where(fix, r - pink * 0.8, r)
                a[..., 2] = np.where(fix, b - pink * 0.8, b)
                c = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")
            c = c.resize((max(1, round(c.size[0] * sc)), max(1, round(c.size[1] * sc))), Image.LANCZOS)
            c.save(os.path.join(out, "%s_%d.png" % (name, i)))
        found[name] = len(frames)
    return found


def scan_all():
    """rebuild scripts/lobby_bg_data.gd from every civ folder"""
    data = {}
    for civ in sorted(os.listdir(BASE)):
        d = os.path.join(BASE, civ)
        if not os.path.isdir(d):
            continue
        info = {"layers": [n for n in ("sky", "far", "mid", "near")
                           if os.path.exists(os.path.join(d, n + (".jpg" if n == "sky" else ".png")))]}
        meta = os.path.join(d, "clouds.json")
        info["clouds"] = json.load(open(meta)) if os.path.exists(meta) else []
        anims = {}
        for f in os.listdir(d):
            if f.endswith(".png") and "_" in f and not f.startswith("cloud_"):
                nm = f[:-4].rsplit("_", 1)[0]
                anims[nm] = anims.get(nm, 0) + 1
        info["anims"] = dict(sorted(anims.items()))
        data[civ] = info
    lines = [
        "class_name LobbyBgData",
        "## What tools/lobby_bg_from_gemini.py cut for each civilization's lobby",
        "## background (assets/art/lobby/<civ>/). Generated: do not edit by hand.",
        "## layers: which of sky/far/mid/near exist; clouds: [x, y] of each cloud_<n>",
        "## in the 960x540 picture; anims: frame count of each <name>_<n>.png set.",
        "const D := {\n" + ",\n".join('\t"%s": %s' % (k, json.dumps(v)) for k, v in data.items()) + ("\n}" if data else "}"),
        "",
    ]
    open(os.path.join(ROOT, "scripts", "lobby_bg_data.gd"), "w").write("\n".join(lines))


def main():
    if sys.argv[1] == "--scan":
        os.makedirs(BASE, exist_ok=True)
        scan_all()
        return
    src, civ = sys.argv[1], sys.argv[2]
    global CIV
    CIV = civ
    out = os.path.join(BASE, civ)
    os.makedirs(out, exist_ok=True)
    p = lambda n: os.path.join(src, "%s_%s.png" % (civ, n))
    if os.path.exists(p("sky")):
        to_169(Image.open(p("sky")).convert("RGB")).resize((W, H), Image.LANCZOS).save(os.path.join(out, "sky.jpg"), quality=88)
    for n in ("far", "mid", "near"):
        if os.path.exists(p(n)):
            k = key(to_169(Image.open(p(n)).convert("RGB")))
            k.resize((W, H), Image.LANCZOS).save(os.path.join(out, n + ".png"), optimize=True)
    if os.path.exists(p("clouds")):
        for f in os.listdir(out):
            if f.startswith("cloud_"):
                os.remove(os.path.join(out, f))
        im = to_169(Image.open(p("clouds")).convert("RGB"))
        sc = W / im.size[0]
        k = key_soft(im)
        al = np.asarray(key(im))[..., 3] > 40
        boxes = components(al, int(im.size[0] * im.size[1] * 0.0004))
        where = []
        for i, b in enumerate(boxes):
            c = k.crop(b)
            c = c.resize((max(1, round(c.size[0] * sc)), max(1, round(c.size[1] * sc))), Image.LANCZOS)
            c.save(os.path.join(out, "cloud_%d.png" % i))
            where.append([round(b[0] * sc), round(b[1] * sc)])
        json.dump(where, open(os.path.join(out, "clouds.json"), "w"))
    if os.path.exists(p("fx")):
        for f in os.listdir(out):
            if f.rsplit("_", 1)[0] in ROWS:
                os.remove(os.path.join(out, f))
        print("fx rows:", cut_fx(p("fx"), out, civ in DUST))
    scan_all()
    print("done:", sorted(os.listdir(out)))


if __name__ == "__main__":
    main()
