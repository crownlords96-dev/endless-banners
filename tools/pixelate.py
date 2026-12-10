#!/usr/bin/env python3
"""Turn AI-generated "pixel art" into real pixel art.

AI images only look like pixel art: edges are soft, the fake pixels drift
off a grid and there are thousands of colours. This snaps the picture to a
true pixel grid and a small palette:

  1. optional green-screen key (--key) to make the background transparent
  2. downscale to the native pixel size (--size W or WxH) with area averaging
  3. reduce to a fixed palette (--colors, default 48), no dithering
  4. optional nearest-neighbour upscale (--scale) so it stays crisp

Usage:
  python3 tools/pixelate.py in.png out.png --size 128 --colors 48
  python3 tools/pixelate.py sheet.png hero.png --key --size 65x155
"""
import argparse

from PIL import Image


def key_green(im: Image.Image, tol: int = 60) -> Image.Image:
    im = im.convert("RGBA")
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if g > 120 and g - max(r, b) > tol:
                px[x, y] = (0, 0, 0, 0)
    return im


def pixelate(im: Image.Image, size: tuple, colors: int) -> Image.Image:
    im = im.convert("RGBA")
    small = im.resize(size, Image.Resampling.BOX)
    alpha = small.getchannel("A").point(lambda a: 255 if a >= 128 else 0)
    rgb = small.convert("RGB")
    # octree + a few k-means passes keeps small bright details (eyes, gold trim)
    # that median cut washes out
    q = rgb.quantize(colors=colors, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE, kmeans=3)
    out = q.convert("RGBA")
    out.putalpha(alpha)
    return out


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--size", required=True, help="native pixel size: W (keeps aspect) or WxH")
    ap.add_argument("--colors", type=int, default=48)
    ap.add_argument("--scale", type=int, default=1, help="nearest-neighbour upscale of the result")
    ap.add_argument("--key", action="store_true", help="remove a green-screen background first")
    a = ap.parse_args()

    im = Image.open(a.src)
    if a.key:
        im = key_green(im)
    if "x" in a.size:
        w, h = (int(v) for v in a.size.split("x"))
    else:
        w = int(a.size)
        h = max(1, round(im.height * w / im.width))
    out = pixelate(im, (w, h), a.colors)
    if a.scale > 1:
        out = out.resize((w * a.scale, h * a.scale), Image.Resampling.NEAREST)
    if a.dst.lower().endswith((".jpg", ".jpeg")):
        out = out.convert("RGB")
    out.save(a.dst)
    n = len(out.convert("RGBA").getcolors(1 << 20) or [])
    print(f"{a.src} -> {a.dst}: {w}x{h} native, {n} colours")


if __name__ == "__main__":
    main()
