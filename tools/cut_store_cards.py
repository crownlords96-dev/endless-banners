"""Store offer cards from Yahya's Gemini art.

tools/icon_src/card_<leader>_src.png (any 16:9 size) -> assets/art/store_cards/<leader>.png (960x540)
tools/icon_src/card_<leader>_src.gif (optional animation) -> assets/art/store_cards/<leader>_anim.png:
  a 6-column sheet of 400x225 frames. Add [frames, delay ms] to main.gd CARD_ANIM.
Run: python tools/cut_store_cards.py [leader ...]
"""
import os, sys, glob
from PIL import Image

SRC = "tools/icon_src"
OUT = "assets/art/store_cards"
W, H = 960, 540
FW, FH, COLS = 400, 225, 6

def cut(lid):
    p = f"{SRC}/card_{lid}_src.png"
    if os.path.exists(p):
        im = Image.open(p).convert("RGB")
        # cover 16:9, centre crop
        s = max(W / im.width, H / im.height)
        im = im.resize((round(im.width * s), round(im.height * s)), Image.LANCZOS)
        x, y = (im.width - W) // 2, (im.height - H) // 2
        im.crop((x, y, x + W, y + H)).save(f"{OUT}/{lid}.png", optimize=True)
        print("card", lid)
    g = f"{SRC}/card_{lid}_src.gif"
    if os.path.exists(g):
        gi = Image.open(g)
        n = gi.n_frames
        rows = (n + COLS - 1) // COLS
        sheet = Image.new("RGB", (FW * COLS, FH * rows))
        for i in range(n):
            gi.seek(i)
            f = gi.convert("RGB").resize((FW, FH), Image.LANCZOS)
            sheet.paste(f, ((i % COLS) * FW, (i // COLS) * FH))
        sheet.save(f"{OUT}/{lid}_anim.png", optimize=True)
        print("anim", lid, f'CARD_ANIM "{lid}": [{n}, {gi.info.get("duration", 100)}]')

if __name__ == "__main__":
    ids = sys.argv[1:] or sorted({os.path.basename(p)[5:].rsplit("_src", 1)[0] for p in glob.glob(f"{SRC}/card_*_src.*")})
    os.makedirs(OUT, exist_ok=True)
    for lid in ids:
        cut(lid)
