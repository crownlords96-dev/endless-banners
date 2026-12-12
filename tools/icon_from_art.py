"""Turn a pixel-art picture on a light background into a game icon.

Usage: python3 tools/icon_from_art.py in.jpg out.png [size] [keep] [fringe] [holes]
Keys the near-white background (flood fill from the edges), squares the
subject's box and samples one median colour per grid cell (centre half only),
so JPEG noise and blur between art pixels are dropped. Loose sparkles and the\ndrop shadow are left out. Used for the side buttons (48).
"""
import sys
from collections import deque
import numpy as np
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
N = int(sys.argv[3]) if len(sys.argv) > 3 else 48
KEEP = float(sys.argv[4]) if len(sys.argv) > 4 else 0.03  # smallest part kept, vs the biggest
FRINGE = int(sys.argv[5]) if len(sys.argv) > 5 else 0  # passes peeling pale glow off the edge
HOLES = len(sys.argv) > 6 and sys.argv[6] == "holes"  # also key white seen through gaps
a = np.asarray(Image.open(src).convert("RGB")).astype(int)
H, W, _ = a.shape
mn, mx = a.min(2), a.max(2)
# near-white paper and the soft grey drop shadow (cream art stays: it is warmer)
light = (mn > 180) & ((mx - mn) < 30)
bg = np.zeros((H, W), bool)
q = deque()
for x in range(W):
    for y in (0, H - 1):
        if light[y, x] and not bg[y, x]:
            bg[y, x] = True; q.append((y, x))
for y in range(H):
    for x in (0, W - 1):
        if light[y, x] and not bg[y, x]:
            bg[y, x] = True; q.append((y, x))
while q:
    y, x = q.popleft()
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        ny, nx = y + dy, x + dx
        if 0 <= ny < H and 0 <= nx < W and light[ny, nx] and not bg[ny, nx]:
            bg[ny, nx] = True; q.append((ny, nx))
fg = ~bg
if HOLES:
    fg &= ~light
# drop loose sparkles and specks: keep parts at least 3% of the biggest one
from scipy import ndimage
lab, n = ndimage.label(fg)
if n > 1:
    area = ndimage.sum(fg, lab, range(1, n + 1))
    keep = np.isin(lab, 1 + np.where(area >= area.max() * KEEP)[0])
    fg &= keep
ys, xs = np.where(fg)
x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
side = max(x1 - x0, y1 - y0) + 1
cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
c = side / N
out = Image.new("RGBA", (N, N), (0, 0, 0, 0))
px = out.load()
for j in range(N):
    for i in range(N):
        sx0, sy0 = cx - side / 2 + i * c, cy - side / 2 + j * c
        m = c / 4
        if sy0 + m < 0 or sx0 + m < 0 or sy0 + c - m > H or sx0 + c - m > W:
            continue  # outside a non-square picture (negative slices would wrap)
        r = (slice(int(sy0 + m), int(sy0 + c - m)), slice(int(sx0 + m), int(sx0 + c - m)))
        f = fg[r]
        if f.size == 0 or f.mean() < 0.5:
            continue
        px[i, j] = tuple(np.median(a[r][f], 0).astype(int)) + (255,)
# peel a pale glow halo: edge pixels that are nearly white go transparent
for _ in range(FRINGE):
    al = np.asarray(out)[:, :, 3] > 0
    rgb = np.asarray(out)[:, :, :3].astype(int)
    edge = al & ~ndimage.binary_erosion(al)
    for y, x in zip(*np.where(edge & (rgb.min(2) > 190))):
        px[int(x), int(y)] = (0, 0, 0, 0)
out.save(dst)
