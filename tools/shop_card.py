"""A store card from the Rig Editor's Shop page (tools/shop_editor.gd).

python tools/shop_card.py <picture or gif> <card key>
  PNG / JPG / WEBP -> assets/art/store_cards/<key>.png (960x540, 16:9 centre crop)
  GIF              -> assets/art/store_cards/<key>_anim.png (6-column sheet of 400x225 frames)
                      and, when the card has no still picture yet, <key>.png from its first frame.
The source is kept as tools/icon_src/card_<key>_src.<ext> (like tools/cut_store_cards.py).
Prints "FRAMES <n> MS <delay>" for a GIF, "STILL" for a picture.
"""
import os, sys, shutil
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets/art/store_cards")
SRC = os.path.join(ROOT, "tools/icon_src")
W, H = 960, 540
FW, FH, COLS = 400, 225, 6
MAX_FRAMES = 60


def cover(im, w, h):
    s = max(w / im.width, h / im.height)
    im = im.resize((max(w, round(im.width * s)), max(h, round(im.height * s))), Image.LANCZOS)
    x, y = (im.width - w) // 2, (im.height - h) // 2
    return im.crop((x, y, x + w, y + h))


def main():
    src, key = sys.argv[1], sys.argv[2]
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(SRC, exist_ok=True)
    ext = os.path.splitext(src)[1].lower()
    im = Image.open(src)
    shutil.copyfile(src, os.path.join(SRC, f"card_{key}_src{'.gif' if ext == '.gif' else '.png' if ext == '.png' else ext}"))
    still = os.path.join(OUT, f"{key}.png")
    n = getattr(im, "n_frames", 1)
    if ext != ".gif" or n < 2:
        cover(im.convert("RGB"), W, H).save(still, optimize=True)
        print("STILL")
        return
    # a GIF: keep at most MAX_FRAMES, evenly picked, and slow the delay to match
    picks = list(range(n)) if n <= MAX_FRAMES else [round(i * (n - 1) / (MAX_FRAMES - 1)) for i in range(MAX_FRAMES)]
    delay = int(im.info.get("duration", 100) or 100)
    if n > MAX_FRAMES:
        delay = round(delay * n / MAX_FRAMES)
    rows = (len(picks) + COLS - 1) // COLS
    sheet = Image.new("RGB", (FW * COLS, FH * rows))
    for j, i in enumerate(picks):
        im.seek(i)
        f = cover(im.convert("RGB"), FW, FH)
        sheet.paste(f, ((j % COLS) * FW, (j // COLS) * FH))
    sheet.save(os.path.join(OUT, f"{key}_anim.png"), optimize=True)
    if not os.path.exists(still):
        im.seek(0)
        cover(im.convert("RGB"), W, H).save(still, optimize=True)
    print(f"FRAMES {len(picks)} MS {max(20, delay)}")


if __name__ == "__main__":
    main()
