"""Turn a Gemini parts sheet into a new rig (used by the Rig Editor's "New character").

    python tools/new_rig.py sheet.png <id> <kind> <tip_up 0|1> '<json {part: [x, y]} in sheet pixels>'

White or green backgrounds are cut to alpha, the sheet is brought to the ~512 px
width the other rigs use, the spec is stored in tools/rig_specs_custom.json and
tools/build_rig.py builds the atlas + RigData entry.
"""
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))


def cut_white(im):
    x = np.asarray(im.convert("RGB")).astype(np.int32)
    light = x.min(axis=2) > 225
    lab, _ = ndimage.label(light)
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(edge))
    # soft rim: light, grey pixels touching the background fade out
    rim = ndimage.binary_dilation(bg, iterations=2) & ~bg
    grey = (x.max(axis=2) - x.min(axis=2)) < 30
    a = np.where(bg, 0, 255).astype(np.float32)
    soft = rim & grey & (x.min(axis=2) > 170)
    a[soft] = np.clip((255 - x.min(axis=2)[soft]) * 3.0, 0, 255)
    return Image.fromarray(np.dstack([x, a]).astype(np.uint8), "RGBA")


def cut_sheet(src):
    """The sheet cut to alpha at ~512 px wide, and the scale from sheet pixels."""
    im = Image.open(src)
    rgb = np.asarray(im.convert("RGB")).astype(int)
    corners = [rgb[2, 2], rgb[2, -3], rgb[-3, 2], rgb[-3, -3]]
    if sum(1 for c in corners if c[1] > c[0] + 40 and c[1] > c[2] + 40) >= 3:
        import rig_key, tempfile
        tmp = Path(tempfile.gettempdir()) / "rig_key_tmp.png"
        rig_key.key(src, str(tmp))
        cut = Image.open(tmp).copy()
    else:
        cut = cut_white(im)
    k = cut.width / im.width
    if cut.width > 600:
        k2 = 512 / cut.width
        cut = cut.resize((512, round(cut.height * k2)), Image.LANCZOS)
        k *= k2
    return cut, k


def piece_at(a, pt):
    """The pixels of the piece under (or just beside) pt, cropped to its box."""
    m = a[..., 3] > 110
    lab, _ = ndimage.label(m)
    boxes = ndimage.find_objects(lab)
    best = None
    for i, b in enumerate(boxes):
        if b and int((lab[b] == i + 1).sum()) > 30:
            dx = max(b[1].start - pt[0], 0, pt[0] - b[1].stop + 1)
            dy = max(b[0].start - pt[1], 0, pt[1] - b[0].stop + 1)
            d = dx * dx + dy * dy
            if d <= 144 and (best is None or d < best[0]):
                best = (d, i + 1)
    if best is None:
        return None
    b = boxes[best[1] - 1]
    px = a[b].copy()
    px[~ndimage.binary_dilation(lab[b] == best[1], iterations=1), 3] = 0
    return Image.fromarray(px, "RGBA")


def piece_in_box(a, r):
    """The opaque pixels inside box r (cut-sheet pixels), cropped to what they cover."""
    x0, y0, x1, y1 = [int(round(v)) for v in r]
    x0, y0 = max(x0, 0), max(y0, 0)
    px = a[y0:y1, x0:x1].copy()
    m = px[..., 3] > 110
    if m.sum() < 10:
        return None
    ys, xs = np.nonzero(m)
    return Image.fromarray(px[ys.min():ys.max() + 1, xs.min():xs.max() + 1], "RGBA")


def apply_boxes(src, cut, k, pts, boxes):
    """Pieces cut by a dragged box, laid in a row under the sheet; returns the new sheet and points.

    A box on another picture (a redrawn leg sheet) takes the height of the same part clicked on
    the main sheet; failing that, the median size ratio of that picture's other parts, else 1."""
    if not boxes:
        return cut, pts
    a = np.asarray(cut.convert("RGBA"))
    sheets = {}
    got = {}
    ratio = {}
    for n, b in boxes.items():
        pth = b["pic"]
        if Path(pth).resolve() == Path(src).resolve():
            ca, ck = a, k
        else:
            if pth not in sheets:
                c2, k2 = cut_sheet(pth)
                sheets[pth] = (np.asarray(c2.convert("RGBA")), k2)
            ca, ck = sheets[pth]
        pc = piece_in_box(ca, [v * ck for v in b["r"]])
        if pc is None:
            print("no piece in the box for", n)
            continue
        s = None
        if ca is not a and n in pts:
            old = piece_at(a, (round(pts[n][0] * k), round(pts[n][1] * k)))
            if old is not None:
                s = old.height / pc.height
                ratio.setdefault(pth, []).append(s)
        got[n] = (pc, pth if ca is not a else None, s)
    pieces = {}
    for n, (pc, pth, s) in got.items():
        if pth is not None and s is None:
            s = float(np.median(ratio[pth])) if ratio.get(pth) else 1.0
        if s and abs(s - 1.0) > 0.01:
            pc = pc.resize((max(1, round(pc.width * s)), max(1, round(pc.height * s))), Image.LANCZOS)
        pieces[n] = pc
    if not pieces:
        return cut, pts
    gap = 12
    row_h = max(p.height for p in pieces.values())
    row_w = sum(p.width + gap for p in pieces.values()) + gap
    out = Image.new("RGBA", (max(cut.width, row_w), cut.height + row_h + 2 * gap))
    out.alpha_composite(cut.convert("RGBA"), (0, 0))
    x = gap
    new_pts = {n: [round(p[0] * k), round(p[1] * k)] for n, p in pts.items()}
    for n, pc in pieces.items():
        y = cut.height + gap
        out.alpha_composite(pc, (x, y))
        # the point lands on an opaque pixel of the piece, nearest its middle
        m = np.asarray(pc)[..., 3] > 110
        ys, xs = np.nonzero(m)
        cx, cy = pc.width / 2, pc.height / 2
        i = int(np.argmin((xs - cx) ** 2 + (ys - cy) ** 2))
        new_pts[n] = [x + int(xs[i]), y + int(ys[i])]
        x += pc.width + gap
    # back to sheet pixels for the caller (it scales by k again)
    return out, {n: [p[0] / k, p[1] / k] for n, p in new_pts.items()}


def fit_hurt(n, pc, healthy):
    """A hurt piece made to take the whole place of its healthy part.

    Damage sheets draw the pieces smaller or shorter. Limbs and the head are stretched
    to the part's box, so every joint stays where the healthy one is. A torn cape,
    a broken shield and a broken blade are meant to be smaller: they keep their shape."""
    w, h = healthy.size
    out = Image.new("RGBA", (w, h))
    if n not in ("weapon", "shield", "cape"):
        out.alpha_composite(pc.resize((w, h), Image.LANCZOS))
        return out
    s = min(w / pc.width, h / pc.height)
    if s < 1 or n == "weapon":
        pc = pc.resize((max(1, round(pc.width * s)), max(1, round(pc.height * s))), Image.LANCZOS)
    y = 0
    if n == "shield":
        y = (h - pc.height) // 2
    elif n == "weapon":
        # lay it where it matches the healthy weapon best, either way up, so the hilt
        # stays in the hand whichever way the sheet drew it
        ref = np.asarray(healthy.convert("RGBA")).astype(int)
        best = None
        for turn in (0, 180):
            q = Image.new("RGBA", (w, pc.height))
            q.alpha_composite(pc.rotate(turn), ((w - pc.width) // 2, 0))
            qa = np.asarray(q).astype(int)
            for oy in range(0, h - pc.height + 1):
                d = np.abs(ref[oy:oy + pc.height] * (ref[oy:oy + pc.height, :, 3:] > 110)
                           - qa * (qa[..., 3:] > 110)).sum()
                if best is None or d < best[0]:
                    best = (d, turn, oy)
        pc = pc.rotate(best[1])
        y = best[2]
    out.alpha_composite(pc, ((w - pc.width) // 2, y))
    return out


def hurt(src, rid, pts):
    """<id>_hurt.png: the rig's atlas with the hurt pieces laid over their parts."""
    boxes = pts.pop("_boxes", {})
    cut, k = cut_sheet(src)
    a = np.asarray(cut.convert("RGBA")).copy()
    boxed = {}
    for n, b in boxes.items():
        if Path(b["pic"]).resolve() == Path(src).resolve():
            pc = piece_in_box(a, [v * k for v in b["r"]])
            if pc is not None:
                boxed[n] = pc
    t = (ROOT / "scripts/rig_data.gd").read_text()
    data = json.loads(t[t.index("const RIGS := ") + 14:])[rid]
    atlas = Image.open(ROOT / "assets/art/rigs" / f"{rid}.png").convert("RGBA")
    rects = {p["n"]: p["rect"] for p in data["parts"]}
    done = []
    for n in list(pts) + [b for b in boxed if b not in pts]:
        if n not in rects:
            continue
        pc = boxed[n] if n in boxed else piece_at(a, (round(pts[n][0] * k), round(pts[n][1] * k)))
        if pc is None:
            print("no piece for", n)
            continue
        x, y, w, h = rects[n]
        if n != "torso":
            # nothing healthy may stay under it: a leftover boot or knee looked like a
            # second one, and the limbs came apart (Yahya, Dec 16)
            atlas.paste(fit_hurt(n, pc, atlas.crop((x, y, x + w, y + h))), (x, y))
            done.append(n)
            continue
        if pc.width > w:  # never wider than the part it replaces
            pc = pc.resize((w, max(1, round(pc.height * w / pc.width))), Image.LANCZOS)
        if pc.height > h:
            pc = pc.crop((0, 0, pc.width, h))
        # the hurt piece takes the part's place (no healthy pixels left beside it);
        # rows it covers are cleared; a shorter piece keeps the healthy part below (a torso's skirt)
        atlas.paste(Image.new("RGBA", (w, pc.height)), (x, y))
        atlas.alpha_composite(pc, (x + (w - pc.width) // 2, y))
        done.append(n)
    atlas.save(ROOT / "assets/art/rigs" / f"{rid}_w1.png", optimize=True)
    print("hurt parts:", done)


def _pts(arg):
    """points as JSON text, or a path to a .json file holding them (Windows drops quotes in arguments)"""
    return json.loads(arg) if arg.lstrip().startswith("{") else json.loads(Path(arg).read_text(encoding="utf8"))


def main():
    if sys.argv[1] == "--hurt":
        hurt(sys.argv[2], sys.argv[3], _pts(sys.argv[4]))
        return
    src, rid, kind, tip_up, pts = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4] == "1", _pts(sys.argv[5])
    im = Image.open(src)
    rgb = np.asarray(im.convert("RGB")).astype(int)
    corners = [rgb[2, 2], rgb[2, -3], rgb[-3, 2], rgb[-3, -3]]
    green = sum(1 for c in corners if c[1] > c[0] + 40 and c[1] > c[2] + 40) >= 3
    out = ROOT / "tools/rig_src" / f"{rid}.png"
    if green:
        import rig_key
        rig_key.key(src, str(out))
        cut = Image.open(out)
    else:
        cut = cut_white(im)
    k = cut.width / im.width
    if cut.width > 600:
        k2 = 512 / cut.width
        cut = cut.resize((512, round(cut.height * k2)), Image.LANCZOS)
        k *= k2
    boxes = pts.pop("_boxes", {})
    cut, pts = apply_boxes(src, cut, k, pts, boxes)
    cut.save(out, optimize=True)
    parts = {n: [round(p[0] * k), round(p[1] * k)] for n, p in pts.items()}
    sp_path = ROOT / "tools/rig_specs_custom.json"
    specs = json.loads(sp_path.read_text()) if sp_path.exists() else {}
    specs[rid] = {"kind": kind, "flip": tip_up, "parts": parts}
    sp_path.write_text(json.dumps(specs, indent=1))
    r = subprocess.run([sys.executable, str(ROOT / "tools/build_rig.py"), rid], capture_output=True, text=True)
    print(r.stdout, r.stderr)
    sys.exit(r.returncode)


if __name__ == "__main__":
    main()
