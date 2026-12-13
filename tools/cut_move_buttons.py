"""Cut the Upgrade / Equip button plates from Yahya's Gemini sheet.

tools/icon_src/move_buttons_src.png (green key, 3 states x 2 kinds, art pixel ~11.9 px)
-> assets/art/ui/btn_upgrade(_pressed,_off).png and btn_equip(_pressed,_off).png,
sampled back onto the art's own pixel grid and stored at 2x.
Run: python3 tools/cut_move_buttons.py
"""
from PIL import Image
import numpy as np

SRC = "tools/icon_src/move_buttons_src.png"
OUT = "assets/art/ui/"
PIX = 11.9
# x, y, w, h of each plate on the sheet
BOXES = {
    "btn_upgrade": (83, 215, 850, 263), "btn_upgrade_pressed": (1100, 227, 861, 251), "btn_upgrade_off": (2128, 215, 850, 263),
    "btn_equip": (83, 834, 850, 263), "btn_equip_pressed": (1112, 846, 837, 251), "btn_equip_off": (2128, 834, 850, 263),
}

a = np.array(Image.open(SRC).convert("RGB")).astype(int)
for name, (x, y, w, h) in BOXES.items():
    cw, ch = round(w / PIX), round(h / PIX)
    sx, sy = w / cw, h / ch
    out = np.zeros((ch, cw, 4), np.uint8)
    for j in range(ch):
        for i in range(cw):
            blk = a[int(y + j * sy + sy * 0.3):int(y + j * sy + sy * 0.7) + 1,
                    int(x + i * sx + sx * 0.3):int(x + i * sx + sx * 0.7) + 1].reshape(-1, 3)
            green = (blk[:, 1] > 170) & (blk[:, 0] < 110) & (blk[:, 2] < 110)
            if green.mean() > 0.5:
                continue
            out[j, i, :3] = np.median(blk[~green], axis=0)
            out[j, i, 3] = 255
    Image.fromarray(out, "RGBA").resize((cw * 2, ch * 2), Image.NEAREST).save(OUT + name + ".png")
    print(name, cw, ch)
