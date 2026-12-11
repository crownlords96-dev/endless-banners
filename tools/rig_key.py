"""Green-screen key for AI parts sheets: alpha cut-out at half size.
Pieces keep enclosed green (green clothes); the bow/string gaps of pure key
green are cleared. Used in the Higgsfield sandbox, then by tools/build_rig.py.

    python3 tools/rig_key.py sheet.png out.png
"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage


def key(src, dst):
    x = np.asarray(Image.open(src).convert('RGB')).astype(np.float32)
    r, g, b = x[..., 0], x[..., 1], x[..., 2]
    spill = g - np.maximum(r, b)
    a = np.clip(1.0 - (spill - 25) / 60.0, 0, 1)
    a[(g < 120)] = 1.0
    bg = ndimage.binary_opening(a < 0.5, iterations=2)
    lab, _ = ndimage.label(bg)
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    for i, sl in enumerate(ndimage.find_objects(lab)):
        reg = lab[sl] == i + 1
        if reg.sum() > 30 and spill[sl][reg].mean() > 150:
            edge.add(i + 1)
    bgm = np.isin(lab, list(edge))
    a = np.where(bgm, a, 1.0)
    near = ndimage.binary_dilation(bgm, iterations=3)
    x[..., 1] = np.where((spill > 0) & near, g - spill, g)
    h, w = a.shape[0] // 2 * 2, a.shape[1] // 2 * 2
    x = x[:h, :w]
    a = a[:h, :w]
    pm = (x * a[..., None]).reshape(h // 2, 2, w // 2, 2, 3).mean(axis=(1, 3))
    aa = a.reshape(h // 2, 2, w // 2, 2).mean(axis=(1, 3))
    rgb = np.where(aa[..., None] > 0.01, pm / np.maximum(aa[..., None], 1e-3), 0)
    Image.fromarray(np.dstack([np.clip(rgb, 0, 255), aa * 255]).astype(np.uint8), 'RGBA').save(dst, optimize=True)


if __name__ == '__main__':
    key(sys.argv[1], sys.argv[2])
