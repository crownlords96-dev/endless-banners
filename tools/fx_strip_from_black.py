"""Cut a Gemini effect sheet on black (one row of N frames spread evenly across the
picture, like Yahya's Solar Gold sheets) into a SkillFx strip: N frames side by side
on black, all cropped to the rows the effect uses, at most H px tall.

    python3 tools/fx_strip_from_black.py sheet.jpg out.png [N=8] [H=220]

SkillFx plays strips with additive blending, so the black disappears in battle.
"""
import sys

import numpy as np
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
N = int(sys.argv[3]) if len(sys.argv) > 3 else 8
H = int(sys.argv[4]) if len(sys.argv) > 4 else 220
im = Image.open(src).convert("RGB")
a = np.asarray(im).astype(int)
lit = a.max(axis=2) > 28
ys = np.nonzero(lit.any(axis=1))[0]
y0, y1 = max(0, ys[0] - 6), min(a.shape[0], ys[-1] + 7)
fw = im.width / N
frames = []
for f in range(N):
    x0, x1 = int(round(f * fw)), int(round((f + 1) * fw))
    c = np.asarray(im.crop((x0, y0, x1, y1))).copy()
    # jpeg noise in the black reads as a faint haze when added: crush it
    c[c.max(axis=2) < 18] = 0
    frames.append(Image.fromarray(c))
k = min(1.0, H / (y1 - y0))
fr = [f.resize((max(1, round(f.width * k)), max(1, round(f.height * k))), Image.LANCZOS) for f in frames]
w = max(f.width for f in fr)
out = Image.new("RGB", (w * N, fr[0].height))
for i, f in enumerate(fr):
    out.paste(f, (i * w + (w - f.width) // 2, 0))
out.save(dst, optimize=True)
print(dst, out.size, "frame", w, "x", out.height)
