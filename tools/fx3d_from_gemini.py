#!/usr/bin/env python3
"""Cut a Gemini 3D-battle effect sheet (one row of 8 frames) for Fx3D.
The background is read from the corners: BLACK (glowing effects) or MAGENTA
(solid things: dust, blood, stone).

    python3 tools/fx3d_from_gemini.py IN.jpg assets/art/b3d/fx/<name>.png [FRAME_PX] [FRAMES]

Black becomes see-through (alpha from brightness), the colour is kept at full
strength, and every frame is scaled to FRAME_PX (default 256).
"""
import sys
from PIL import Image
import numpy as np

def main():
    src, dst = sys.argv[1], sys.argv[2]
    px = int(sys.argv[3]) if len(sys.argv) > 3 else 256
    n = int(sys.argv[4]) if len(sys.argv) > 4 else 8
    im = Image.open(src).convert("RGB")
    fw = im.width / n
    c = np.asarray(im.crop((0, 0, 8, 8))).reshape(-1, 3).mean(axis=0)
    magenta = c[0] > 150 and c[2] > 150 and c[1] < 110
    out = Image.new("RGBA", (px * n, px))
    for i in range(n):
        fr = im.crop((round(i * fw), 0, round((i + 1) * fw), im.height)).resize((px, px), Image.LANCZOS)
        a = np.asarray(fr).astype(np.float32)
        if magenta:
            pink = np.minimum(a[..., 0], a[..., 2]) - a[..., 1]      # how magenta a pixel is
            alpha = 1.0 - np.clip((pink - 45.0) / 80.0, 0.0, 1.0)
            # take the pink cast off the edge pixels
            lim = a[..., 1] + 30.0
            spill = (pink > 30.0)
            a = a.copy()
            a[..., 2] = np.where(spill, np.minimum(a[..., 2], lim), a[..., 2])
            a[..., 0] = np.where(spill, np.minimum(a[..., 0], lim + 40.0), a[..., 0])
            fr2 = np.dstack([a, alpha * 255.0]).astype(np.uint8)
            out.paste(Image.fromarray(fr2, "RGBA"), (i * px, 0))
            continue
        mx = a.max(axis=2)
        alpha = np.clip((mx - 26.0) / 70.0, 0.0, 1.0)      # JPEG black floor ~0-20
        # un-darken the soft edge so it does not leave a black rim
        rgb = np.clip(a / np.maximum(alpha, 0.35)[..., None], 0, 255)
        rgb = np.where(alpha[..., None] >= 1.0, a, rgb)
        fr2 = np.dstack([rgb, alpha * 255.0]).astype(np.uint8)
        out.paste(Image.fromarray(fr2, "RGBA"), (i * px, 0))
    out.save(dst)
    print(dst, out.size)

if __name__ == "__main__":
    main()
