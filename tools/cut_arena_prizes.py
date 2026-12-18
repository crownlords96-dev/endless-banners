"""Cut Yahya's Gemini Arena prize art (magenta #FF00FF sheets, Dec 18).

python3 tools/cut_arena_prizes.py tools/icon_src/arena_prizes/frames.jpg tools/icon_src/arena_prizes/icons.jpg
-> assets/art/frames/frame_arena_<bronze|silver|gold|crown>.png: square, centred on
   the frame's round hole (crown/wings stick out, so the hole is not the picture's
   middle otherwise). Prints each hole's band share for Social.FRAMES "hole".
-> assets/art/arena/prize_<medal|chest|trophy>.png
"""
import sys
import numpy as np
from PIL import Image
from PIL import ImageDraw
sys.path.insert(0, "tools")
from cut_arena_art import key, blobs, fit

SIZE = 256
frames, icons = sys.argv[1:3]
for name, im in zip(["bronze", "silver", "gold", "crown"], blobs(key(frames), 4, gap=30)):
    m = Image.fromarray(((np.asarray(im)[..., 3] < 128) * 255).astype(np.uint8)).copy()
    w, h = m.size
    ImageDraw.floodfill(m, (w // 2, h // 2), 128)   # transparent area around the middle
    ys, xs = np.where(np.asarray(m) == 128)
    cy, cx = (ys.min() + ys.max()) / 2, (xs.min() + xs.max()) / 2
    r_hole = max(ys.max() - ys.min(), xs.max() - xs.min()) / 2
    half = int(np.ceil(max(cx, w - cx, cy, h - cy))) + 2
    sq = Image.new("RGBA", (half * 2, half * 2), (0, 0, 0, 0))
    sq.paste(im, (int(round(half - cx)), int(round(half - cy))))
    sq.resize((SIZE, SIZE), Image.LANCZOS).save("assets/art/frames/frame_arena_%s.png" % name)
    print(name, "hole band %.3f" % ((half - r_hole) / (2 * half)))
for name, im in zip(["medal", "chest", "trophy"], blobs(key(icons), 3, gap=40)):
    fit(im, 128).save("assets/art/arena/prize_%s.png" % name)
print("ok")
