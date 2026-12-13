"""Cut a Gemini pixel-art frame sheet (one row of N equal frames on flat #00FF00)
into a game strip: each frame becomes cw x ch game pixels, one median colour per
cell, green made transparent.

    python3 tools/fx_sheet_from_gemini.py sheet.png assets/art/fx/blood_drip.png 12 14 21 [tol]

tol (default 35): how much greener than red/blue a pixel must be to count as
background; lower it (e.g. 12) when soft dust or glow blends into the green.
"""
import sys, numpy as np
from PIL import Image
src, dst, N, CW, CH = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])
TOL = int(sys.argv[6]) if len(sys.argv) > 6 else 35
a = np.asarray(Image.open(src).convert("RGB")).astype(int)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
green = (g > 90) & (g > r + TOL) & (g > b + TOL)
H, W = a.shape[:2]
fw = W / N
out = np.zeros((CH, CW * N, 4), np.uint8)
for f in range(N):
    for j in range(CH):
        for i in range(CW):
            y0 = int(j * H / CH); y1 = max(y0 + 1, int((j + 1) * H / CH))
            x0 = int(f * fw + i * fw / CW); x1 = max(x0 + 1, int(f * fw + (i + 1) * fw / CW))
            gm = green[y0:y1, x0:x1].reshape(-1)
            if gm.mean() > 0.6:
                continue
            c = np.median(a[y0:y1, x0:x1].reshape(-1, 3)[~gm], axis=0)
            out[j, f * CW + i] = [*c.astype(np.uint8), 255]
Image.fromarray(out).save(dst)
