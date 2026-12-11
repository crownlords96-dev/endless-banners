"""Cut a cut-out parts sheet (AI-drawn, flat green background) into a rig for
scripts/rig.gd: assets/art/rigs/<id>.png (packed parts atlas) + scripts/rig_data.gd.

Each rig spec names the parts by roughly where they sit on the sheet, the joint
(pivot) of every part in sheet pixels relative to its own box, where it hangs on
its parent, and the draw order. Skin-coloured "cut" caps at joints are painted
over so a bent elbow or knee never shows a pink stump.

    python3 tools/build_rig.py            # every rig in SPECS
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools/rig_src"
OUT = ROOT / "assets/art/rigs"
SCALE = 0.5          # sheet pixels -> atlas pixels

# part: (sheet point inside the piece, pivot in the piece box, parent, attach point in the
#        parent's box, z, cap boxes to paint over [x0, y0, x1, y1, shade])
SPECS = {
    "hero_knight": {
        "root": "torso",
        "parts": {
            "cape":    [(565, 176), (40, 12), "torso", (60, 20), 0, []],
            "uarm_b":  [(934, 140), (40, 26), "torso", (34, 92), 1, [(0, 120, 80, 165, "metal")]],
            "farm_b":  [(180, 490), (31, 14), "uarm_b", (40, 150), 2, [(0, 0, 62, 34, "metal")]],
            "thigh_b": [(459, 500), (53, 14), "torso", (96, 214), 3, [(0, 0, 106, 30, "cloth"), (0, 186, 106, 214, "cloth")]],
            "shin_b":  [(778, 510), (45, 16), "thigh_b", (50, 198), 4, [(0, 0, 122, 60, "boot")]],
            "thigh_f": [(315, 500), (53, 14), "torso", (118, 216), 5, [(0, 0, 106, 30, "cloth"), (0, 186, 106, 214, "cloth")]],
            "shin_f":  [(629, 510), (50, 16), "thigh_f", (47, 198), 6, [(0, 0, 116, 60, "boot")]],
            "head":    [(108, 140), (92, 188), "torso", (102, 34), 7, []],
            "torso":   [(344, 180), (110, 214), "", (0, 0), 8, [(5, 60, 70, 125, "metal")]],
            "uarm_f":  [(777, 140), (40, 26), "torso", (40, 96), 9, [(0, 120, 80, 165, "metal")]],
            "weapon":  [(940, 480), (63, 88), "farm_f", (34, 158), 10, []],
            "farm_f":  [(57, 490), (31, 14), "uarm_f", (36, 150), 11, [(0, 0, 67, 34, "metal")]],
        },
    },
}

SHADES = {"metal": (88, 92, 104), "cloth": (60, 30, 70), "boot": (62, 34, 20)}


def is_skin(a):
    r, g, b = a[..., 0].astype(int), a[..., 1].astype(int), a[..., 2].astype(int)
    return (r > 190) & (g > 140) & (g < 220) & (b > 110) & (b < 195) & (r - b > 40)


def build(rid, spec):
    sheet = np.asarray(Image.open(SRC / f"{rid}.png").convert("RGB")).astype(np.float32)
    rgb = sheet.astype(int)
    green = (rgb[..., 1] > 140) & (rgb[..., 1] - np.maximum(rgb[..., 0], rgb[..., 2]) > 60)
    lab, _ = ndimage.label(~green)
    boxes = ndimage.find_objects(lab)
    pieces = {}
    for name, (pt, pivot, parent, attach, z, caps) in spec["parts"].items():
        # the biggest piece whose box holds the point
        best = None
        for i, b in enumerate(boxes):
            if b and b[0].start <= pt[1] < b[0].stop and b[1].start <= pt[0] < b[1].stop:
                area = (b[0].stop - b[0].start) * (b[1].stop - b[1].start)
                if best is None or area > best[0]:
                    best = (area, i + 1)
        assert best, f"{rid}/{name}: no piece at {pt}"
        li = best[1]
        sl = boxes[li - 1]
        y0, y1, x0, x1 = sl[0].start, sl[0].stop, sl[1].start, sl[1].stop
        m = lab[y0:y1, x0:x1] == li
        px = sheet[y0:y1, x0:x1].copy()
        # soft edge: fade the green fringe, then remove what is left of it
        a = m.astype(np.float32)
        a = np.minimum(a, ndimage.uniform_filter(a, 3) * 1.6)
        spill = px[..., 1] - np.maximum(px[..., 0], px[..., 2])
        px[..., 1] = np.where(spill > 0, px[..., 1] - spill * 0.85, px[..., 1])
        sk = is_skin(px.astype(int)) & m
        for (cx0, cy0, cx1, cy1, shade) in caps:
            box = np.zeros_like(m)
            box[cy0:cy1, cx0:cx1] = True
            sel = sk & box
            base = np.array(SHADES[shade], np.float32)
            lum = px[sel].mean(axis=1, keepdims=True) / 200.0
            px[sel] = np.clip(base * (0.75 + 0.5 * lum), 0, 255)
        pieces[name] = (np.dstack([px, a * 255]).astype(np.uint8), pivot, parent, attach, z)
    # pack into one atlas, row by row
    ims = {n: Image.fromarray(p[0], "RGBA") for n, p in pieces.items()}
    ims = {n: im.resize((max(1, round(im.width * SCALE)), max(1, round(im.height * SCALE))), Image.LANCZOS) for n, im in ims.items()}
    W = 512
    x = y = rowh = 0
    place = {}
    for n in sorted(ims, key=lambda n: -ims[n].height):
        im = ims[n]
        if x + im.width + 2 > W:
            x, y, rowh = 0, y + rowh + 2, 0
        place[n] = (x, y)
        x += im.width + 2
        rowh = max(rowh, im.height)
    atlas = Image.new("RGBA", (W, y + rowh), (0, 0, 0, 0))
    data = {"parts": []}
    for n, (arr, pivot, parent, attach, z) in sorted(pieces.items(), key=lambda kv: kv[1][4]):
        atlas.paste(ims[n], place[n])
        data["parts"].append({
            "n": n, "rect": [place[n][0], place[n][1], ims[n].width, ims[n].height],
            "pivot": [round(pivot[0] * SCALE, 1), round(pivot[1] * SCALE, 1)],
            "parent": parent, "at": [round(attach[0] * SCALE, 1), round(attach[1] * SCALE, 1)], "z": z,
        })
    OUT.mkdir(parents=True, exist_ok=True)
    atlas.save(OUT / f"{rid}.png")
    print("wrote", rid, atlas.size)
    return data


if __name__ == "__main__":
    rigs = {rid: build(rid, sp) for rid, sp in SPECS.items() if len(sys.argv) < 2 or rid in sys.argv[1:]}
    (ROOT / "scripts/rig_data.gd").write_text(
        "## Generated by tools/build_rig.py: the parts of each cut-out rig, in atlas pixels.\n"
        "## Do not edit by hand.\nclass_name RigData\n\nconst RIGS := " + json.dumps(rigs) + "\n")
