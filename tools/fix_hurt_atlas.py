"""Clean an old hurt atlas (assets/art/rigs/<id>_w1.png) made before the
hurt builder (new_rig.py --hurt) cleared each part's whole place.

Old builds left the healthy picture under a shorter hurt piece: a second
sword hilt, a cape cut in two, a loose arm plate, a second knee. This clears
those healthy leftovers (the torso keeps its skirt), puts the healthy weapon
back (weapons are not wounded) and removes green key spill.

    python tools/fix_hurt_atlas.py foe_caspar [foe_barber ...]
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SEAM = 10  # rows above the hurt chest's lower edge where the healthy waist fills gaps


def fix(rid):
    t = (ROOT / "scripts/rig_data.gd").read_text()
    data = json.loads(t[t.index("const RIGS := ") + 14:])[rid]
    A = Image.open(ROOT / f"assets/art/rigs/{rid}.png").convert("RGBA")
    path = ROOT / f"assets/art/rigs/{rid}_w1.png"
    B = Image.open(path).convert("RGBA")
    a = np.asarray(A).astype(int)
    b = np.asarray(B).astype(int)
    for p in data["parts"]:
        n = p["n"]
        x, y, w, h = p["rect"]
        if n == "weapon":
            B.paste(A.crop((x, y, x + w, y + h)), (x, y))
            continue
        same = [np.abs(a[y + r, x:x + w] - b[y + r, x:x + w]).max() < 3 for r in range(h)]
        k = h
        while k > 0 and same[k - 1]:
            k -= 1
        if n == "torso":
            # the hurt chest ends in a ragged edge over the healthy skirt: the
            # healthy waist shows through the gap (else an empty band at the belt)
            if 0 < k < h:
                y0 = y + max(0, k - SEAM)
                band = A.crop((x, y0, x + w, y + k))
                band.alpha_composite(B.crop((x, y0, x + w, y + k)))
                B.paste(band, (x, y0))
                print(rid, "torso: filled the waist gap above row", k)
            continue
        moved = (np.abs(a[y:y + k, x:x + w] - b[y:y + k, x:x + w]).max(axis=2) > 8).sum()
        if 0 < k < h and moved > 0.05 * w * k:  # a hurt piece on top, healthy leftovers below it
            B.paste(Image.new("RGBA", (w, h - k)), (x, y + k))
            print(rid, n, "cleared", h - k, "healthy rows under the hurt piece")
    c = np.asarray(B).copy()
    r, g, bl, al = (c[..., i].astype(int) for i in range(4))
    spill = (g > r + 25) & (g > bl + 25) & (al > 0)
    c[spill, 3] = 0
    Image.fromarray(c).save(path, optimize=True)


if __name__ == "__main__":
    for rid in sys.argv[1:]:
        fix(rid)
