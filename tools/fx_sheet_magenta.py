"""Cut a Gemini frame sheet drawn on flat magenta #FF00FF (used for GREEN
effects, which can't sit on the usual green key): one row of N equal frames.
    python3 tools/fx_sheet_magenta.py src.jpg dst.png N CW CH
Each cell is shrunk to CW x CH (box filter, then hard alpha), magenta made
transparent and the pink fringe taken off the kept pixels.
"""
import sys
from PIL import Image
import numpy as np

src, dst, N, CW, CH = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])
im = Image.open(src).convert("RGB")
W, H = im.size
out = Image.new("RGBA", (CW * N, CH))
for i in range(N):
    cell = im.crop((round(i * W / N), 0, round((i + 1) * W / N), H)).resize((CW, CH), Image.BOX)
    a = np.asarray(cell).astype(np.int32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    # how magenta: red and blue over green
    mag = np.minimum(r, b) - g
    alpha = np.where(mag > 60, 0, 255)
    # bright mint/white highlights stay; pink fringe -> green-ish
    r2 = np.minimum(r, g + 30)
    b2 = np.minimum(b, g + 30)
    rgba = np.stack([r2, g, b2, alpha], -1).clip(0, 255).astype(np.uint8)
    out.paste(Image.fromarray(rgba, "RGBA"), (i * CW, 0))
out.save(dst)
print(dst, out.size)
