"""Cut Yahya's Gemini parts for the login screen (Dec 26) into game pictures.

  python3 -I tools/login_art.py SRC_DIR OUT_DIR

SRC_DIR holds login_bg.gif (640x360, 30 frames: the moving city), login_panel.jpg and
login_btn_crown.jpg, login_btn_signin.jpg, login_btn_create.jpg (flat magenta behind them) and login_mockup.jpg (his approved
mockup, 2576 wide: the two sign-in marks are taken from it until the official button
files are in). Out: bg.jpg (6x5 frame sheet), panel.png, btn_crown.png, btn_signin.png, btn_create.png, mark_google.png,
mark_apple.png.
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image
from hero_page_art import cut
from arena_page_art import sheet

def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    j = lambda n: os.path.join(src, n)
    o = lambda n: os.path.join(out, n)
    sheet(j("login_bg.gif"), o("bg.jpg"))
    cut(j("login_panel.jpg"), o("panel.png"), 1100, band=10, every=True)
    cut(j("login_btn_crown.jpg"), o("btn_crown.png"), 200, band=10)
    for nm in ("signin", "create"):
        cut(j("login_btn_%s.jpg" % nm), o("btn_%s.png" % nm), 200, band=10)
    m = Image.open(j("login_mockup.jpg")).convert("RGB")
    k = m.width / 2000.0
    for name, box in (("mark_google", (713, 553, 777, 617)), ("mark_apple", (716, 673, 776, 741))):
        im = m.crop(tuple(int(round(v * k)) for v in box))
        im.save(o(name + ".png"))
        print(name, im.size)

if __name__ == "__main__":
    main()
