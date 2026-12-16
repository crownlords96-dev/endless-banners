"""Rig Editor pictures (Yahya, Dec 15).

  add_picture.py display <rig_id> <file>  -> assets/art/display/<rig_id>.png
      the character's display picture (commander cards, civilization pick)
  add_picture.py profile <file>           -> assets/portraits/custom/<name>.png
      a new profile picture players can pick, listed in scripts/profile_icons.gd
"""
import json, re, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent


def clear_green(im):
    """Gemini's flat green background taken off, if the corners have one (Dec 16)."""
    a = np.asarray(im).astype(int).copy()
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    key = g - np.maximum(r, b)
    corners = [key[3, 3], key[3, -4], key[-4, 3], key[-4, -4]]
    if sum(1 for c in corners if c > 90) < 2:
        return im
    # fully green goes, edge pixels fade, and the green light on them is taken out
    alpha = np.clip((130 - key) / 80.0, 0, 1)
    a[..., 3] = (a[..., 3] * alpha).astype(int)
    edge = key > 0
    near = np.asarray(Image.fromarray(((alpha < 1) * 255).astype("uint8")).filter(ImageFilter.MaxFilter(7))) > 0
    a[..., 1] = np.where(edge & near, np.maximum(r, b), g)
    return Image.fromarray(a.astype("uint8"), "RGBA")


def save(src, dest, box):
    im = clear_green(Image.open(src).convert("RGBA"))
    im.thumbnail(box, Image.LANCZOS)
    dest.parent.mkdir(parents=True, exist_ok=True)
    im.save(dest)


def main():
    kind = sys.argv[1]
    if kind == "display":
        rid, src = sys.argv[2], sys.argv[3]
        save(src, ROOT / "assets/art/display" / f"{rid}.png", (1024, 1024))
        return
    src = sys.argv[2]
    stem = re.sub(r"[^a-z0-9_]+", "_", Path(src).stem.lower()).strip("_") or "pic"
    lst_path = ROOT / "scripts/profile_icons.gd"
    head = ("## Profile pictures Yahya added from the Rig Editor (Add profile picture...).\n"
            "## Written by tools/add_picture.py; Social shows them after its own ICONS.\n"
            "class_name ProfileIcons\nconst LIST := ")
    lst = []
    if lst_path.exists():
        t = lst_path.read_text(encoding="utf8")
        lst = json.loads(t[t.index("const LIST := ") + 14:])
    ids = {d["id"] for d in lst}
    pid, n = "c_" + stem, 2
    while pid in ids:
        pid, n = f"c_{stem}_{n}", n + 1
    dest = ROOT / "assets/portraits/custom" / f"{pid}.png"
    save(src, dest, (256, 256))
    lst.append({"id": pid, "n": stem.replace("_", " ").title()[:14],
                "p": "res://assets/portraits/custom/" + dest.name, "req": {}})
    lst_path.write_text(head + json.dumps(lst, indent="\t") + "\n", encoding="utf8")


main()
