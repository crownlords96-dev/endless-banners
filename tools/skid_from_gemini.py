"""Cut Yahya's Gemini skid strips (8 frames in a row on flat green) into
assets/art/fx/skid_<floor>.png: green keyed out, cropped to the low band where
the soil flies, ground line on the bottom row, cells shrunk to 250 px wide.
  python tools/skid_from_gemini.py   (reads tools/icon_src/skid_<floor>_src.png)
"""
import numpy as np
from PIL import Image

N = 8
CELL_W = 250
BAND = 300   # source px kept above the ground line

for m in ["dirt", "stone", "sand", "grass", "snow"]:
    im = Image.open(f"tools/icon_src/skid_{m}_src.png").convert("RGB")
    a = np.array(im).astype(int)
    r, g, b = a[:, :, 0], a[:, :, 1], a[:, :, 2]
    green = (g - np.maximum(r, b)) > 60
    rows = np.where((~green).any(1))[0]
    bot = int(rows.max()) + 3
    top = max(0, bot - BAND)
    rgba = np.zeros(a.shape[:2] + (4,), np.uint8)
    rgba[:, :, :3] = a
    rgba[:, :, 3] = np.where(green, 0, 255)
    # despill: no key-green fringe left on the edges (soil, stone, sand and
    # snow are never greener than red); grass keeps its olive blades
    if m == "grass":
        fringe = (~green) & ((g - np.maximum(r, b)) > 35)
        rgba[:, :, 1] = np.where(fringe, np.maximum(r, b) + 20, g)
    elif m in ("dirt", "sand"):
        # browns: green under red, olive fringe pixels turn back to brown
        rgba[:, :, 1] = np.where(g > r, (r * 0.8).astype(int), g)
    else:
        rgba[:, :, 1] = np.minimum(g, np.maximum(r, (r + b) // 2))
    band = Image.fromarray(rgba[top:bot])
    w = CELL_W * N
    h = round(band.height * w / band.width)
    band = band.resize((w, h), Image.NEAREST)
    band.save(f"assets/art/fx/skid_{m}.png")
    print(m, band.size)
