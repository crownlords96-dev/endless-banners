"""Swap one piece of a rig for a new picture and rebuild. Rig Editor "Replace part...".

    python tools/replace_part.py <id> <part> picture.png

The picture (one piece on green, white or transparent) is cut out, sized to the
old piece's height and laid where the old piece was on tools/rig_src/<id>.png.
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
import build_rig  # noqa: E402
import new_rig  # noqa: E402

rid, part, pic = sys.argv[1:4]
sp = dict(build_rig.SPECS[rid])
parts = {n: list(p) for n, p in sp["parts"].items()}
src = ROOT / "tools/rig_src" / f"{rid}.png"
sheet = np.asarray(Image.open(src).convert("RGBA")).copy()
lab, _ = ndimage.label(sheet[..., 3] > 110)
px, py = parts[part]
li = lab[py, px]
if li == 0:  # beside a thin piece
    d = ndimage.distance_transform_edt(lab == 0, return_indices=True)[1]
    li = lab[d[0][py, px], d[1][py, px]]
old = ndimage.find_objects(lab)[li - 1]
oy0, oy1, ox0, ox1 = old[0].start, old[0].stop, old[1].start, old[1].stop
sheet[ndimage.binary_dilation(lab == li, iterations=2), 3] = 0

im = Image.open(pic).convert("RGBA")
a = np.asarray(im)
if a[..., 3].min() < 20:  # already transparent
    cut = im
else:
    cut, _k = new_rig.cut_sheet(pic)
c = np.asarray(cut)
l2, n2 = ndimage.label(c[..., 3] > 110)
sizes = ndimage.sum(np.ones_like(l2), l2, range(1, n2 + 1))
big = int(np.argmax(sizes)) + 1
b = ndimage.find_objects(l2)[big - 1]
piece = c[b].copy()
piece[~ndimage.binary_dilation(l2[b] == big, iterations=1), 3] = 0
pim = Image.fromarray(piece, "RGBA")
h = oy1 - oy0
pim = pim.resize((max(1, round(pim.width * h / pim.height)), h), Image.LANCZOS)
x = (ox0 + ox1) // 2 - pim.width // 2
canvas = Image.fromarray(sheet, "RGBA")
if x < 0 or x + pim.width > canvas.width:  # make room at the edge
    pad = max(-x, x + pim.width - canvas.width) + 4
    wide = Image.new("RGBA", (canvas.width + 2 * pad, canvas.height))
    wide.paste(canvas, (pad, 0))
    canvas = wide
    x += pad
    parts = {n: [p[0] + pad, p[1]] for n, p in parts.items()}
canvas.alpha_composite(pim, (x, oy0))
canvas.save(src, optimize=True)
pa = np.asarray(pim)[..., 3] > 110
ys, xs = np.nonzero(pa)
i = int(np.argmin((ys - h / 2) ** 2 + (xs - pim.width / 2) ** 2))
parts[part] = [x + int(xs[i]), oy0 + int(ys[i])]
sp["parts"] = parts
path = ROOT / "tools/rig_specs_custom.json"
specs = json.loads(path.read_text()) if path.exists() else {}
specs[rid] = sp
path.write_text(json.dumps(specs, indent=1))
r = subprocess.run([sys.executable, str(ROOT / "tools/build_rig.py"), rid], capture_output=True, text=True)
print(r.stdout, r.stderr)
sys.exit(r.returncode)
