"""Daily tasks window from Yahya's Gemini design (Jan 2): one full picture with empty
plates, plus the small patches the game swaps in (button lit / grey, bar full / empty).

    python3 -I tools/cut_tasks_window.py SOURCE.jpg

Writes assets/art/events/tasks_window.jpg and tasks_*.png. Rects are in the 2000 x 1125
frame the page draws in (scripts/daily_tasks_box.gd uses the same numbers)."""
import sys
from PIL import Image

OUT = "assets/art/events/"
BTN_ON = (1268, 350, 240, 116)     # row 1: the glowing green plate
BTN_OFF = (1268, 554, 240, 116)    # row 2: the grey plate
BAR_FULL = (712, 428, 332, 26)     # row 1: the groove, full
BAR_EMPTY = (884, 630, 156, 26)    # row 2: the dark part of the groove

def main() -> None:
    im = Image.open(sys.argv[1]).convert("RGB").resize((2000, 1125), Image.LANCZOS)
    im.save(OUT + "tasks_window.jpg", quality=86)
    for name, (x, y, w, h) in (("btn_on", BTN_ON), ("btn_off", BTN_OFF), ("bar_full", BAR_FULL), ("bar_empty", BAR_EMPTY)):
        im.crop((x, y, x + w, y + h)).save(OUT + "tasks_%s.png" % name)

main()
