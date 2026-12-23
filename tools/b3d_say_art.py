#!/usr/bin/env python3
"""Cut Yahya's Gemini round words (magenta background) for the 3D duel.

  python3 tools/b3d_say_art.py SRC_DIR

SRC_DIR holds b3d_say_<name>.jpg (round1, round_won, victory, ...). Writes
assets/art/b3d/say_<name>.png, trimmed, 240 px high.
"""
import sys, os, glob
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from b3d_pop_art import key, trim, OUT

H = 240

def main(src):
    for p in sorted(glob.glob(os.path.join(src, "b3d_say_*.jp*g"))):
        nm = os.path.basename(p).split(".")[0].replace("b3d_say_", "")
        im = trim(key(p))
        im = im.resize((max(1, round(im.width * H / im.height)), H), Image.LANCZOS)
        im.save(os.path.join(OUT, "say_%s.png" % nm))
        print(nm, im.size)

if __name__ == "__main__":
    main(sys.argv[1])
