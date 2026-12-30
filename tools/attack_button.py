"""The attack button with a commander's own weapon on it.

Takes the red button (assets/art/b3d/attack.png), clears the sword off its disc and lays the
weapon picture (one weapon on white, standing up) across it.

usage: python3 tools/attack_button.py WEAPON.jpg CHAR3D_ID     -> assets/art/b3d/attack_<id>.png
"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

src, cid = sys.argv[1:3]
K = 4                                   # drawn bigger, then brought down
base = Image.open("assets/art/b3d/attack.png").convert("RGBA")
n = base.size[0]
a = np.asarray(base).astype(float)
yy, xx = np.mgrid[0:n, 0:n]
c = (n - 1) / 2
rad = np.hypot(xx - c, yy - c)
# the disc under the sword: the median red at each distance from the middle, lit from above
disc = rad < 78
red = disc & (a[..., 0] > a[..., 1] * 2.2) & (a[..., 0] > a[..., 2] * 1.8)
out = a.copy()
for r0 in range(0, 78):
    ring = (rad >= r0) & (rad < r0 + 1)
    near = red & (abs(rad - max(r0, 30)) < 5)
    out[ring, :3] = np.median(a[near][:, :3], axis=0)
soft = ndimage.gaussian_filter(out[..., :3], (3, 3, 0))
k = np.clip((76 - rad) / 5, 0, 1)[..., None]
out[..., :3] = a[..., :3] * (1 - k) + soft * k * (1.08 - 0.16 * (yy / n))[..., None]
base = Image.fromarray(out.clip(0, 255).astype("uint8"), "RGBA").resize((n * K, n * K), Image.LANCZOS)

# the weapon off its white ground: only white that reaches the edge of the picture goes
w = Image.open(src).convert("RGB")
w.thumbnail((1200, 1600))
p = np.asarray(w).astype(float)
white = p.min(axis=2) > 236
lab, _ = ndimage.label(white)
size = np.bincount(lab.ravel())
hole = np.isin(lab, [i for i in range(1, len(size)) if size[i] > 60])
alpha = ndimage.gaussian_filter((~ndimage.binary_dilation(hole, iterations=2)).astype(float), 0.8)
w = Image.fromarray(np.dstack([p, alpha * 255]).astype("uint8"), "RGBA")
w = w.crop(Image.fromarray((alpha > 0.5).astype("uint8") * 255).getbbox())
turned = w.rotate(-42, expand=True, resample=Image.BICUBIC)
turned = turned.crop(turned.getbbox())
f = 142 * K / np.hypot(*turned.size)
turned = turned.resize((int(turned.width * f), int(turned.height * f)), Image.LANCZOS)
at = ((n * K - turned.width) // 2, (n * K - turned.height) // 2)
layer = Image.new("RGBA", base.size)
layer.paste(turned, at, turned)
al = layer.getchannel("A")
line = al.filter(ImageFilter.MaxFilter(2 * K + 1))
dark = Image.new("RGBA", base.size, (38, 12, 8, 255))
shade = Image.new("RGBA", base.size)
shade.paste(Image.new("RGBA", base.size, (30, 0, 4, 150)), (2 * K, 3 * K), al)
base.alpha_composite(shade.filter(ImageFilter.GaussianBlur(2 * K)))
base.paste(dark, (0, 0), line)
base.alpha_composite(layer)
base.resize((n, n), Image.LANCZOS).save("assets/art/b3d/attack_%s.png" % cid)
