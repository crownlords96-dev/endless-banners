#!/usr/bin/env python3
"""Cut a Gemini 3D-battle effect sheet (one row of 8 frames on BLACK) for Fx3D.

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
    out = Image.new("RGBA", (px * n, px))
    for i in range(n):
        fr = im.crop((round(i * fw), 0, round((i + 1) * fw), im.height)).resize((px, px), Image.LANCZOS)
        a = np.asarray(fr).astype(np.float32)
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
