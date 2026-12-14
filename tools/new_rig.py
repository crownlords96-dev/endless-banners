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


def main():
    src, rid, kind, tip_up, pts = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4] == "1", json.loads(sys.argv[5])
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
