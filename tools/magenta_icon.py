"""Cut one icon off a solid magenta background.

Usage: python3 -I tools/magenta_icon.py in.jpg out.png [size]
Keys the magenta (soft edge, pink spill taken off the rim), crops to the icon,
squares it and scales it to `size` (default 128).
"""
import sys
import numpy as np
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
N = int(sys.argv[3]) if len(sys.argv) > 3 else 128
a = np.asarray(Image.open(src).convert("RGB")).astype(float)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
# how magenta a pixel is: red and blue both far above green
m = np.minimum(r, b) - g
alpha = np.clip((225.0 - m) / 50.0, 0.0, 1.0)   # purple gems (about 130) stay solid
# spill: pull red and blue down to green's level where the edge is half see-through
k = (alpha < 1.0)
lim = g + 40.0
r = np.where(k, np.minimum(r, lim), r)
b = np.where(k, np.minimum(b, lim), b)
out = np.dstack([r, g, b, alpha * 255.0]).astype(np.uint8)
im = Image.fromarray(out, "RGBA")
ys, xs = np.where(alpha > 0.5)
x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
side = max(x1 - x0, y1 - y0)
cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
sq.paste(im.crop((x0, y0, x1, y1)), (side // 2 - (cx - x0), side // 2 - (cy - y0)))
sq.resize((N, N), Image.LANCZOS).save(dst)
print(dst, (x1 - x0, y1 - y0), "->", N)
