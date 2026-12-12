"""Draw assets/icons/shop.png: a 16x16 market stall (striped awning, posts,
wooden counter with a gold sign), the village Shop tab icon."""
from PIL import Image

PAL = {
    "O": (36, 22, 26, 255),     # outline
    "R": (214, 48, 52, 255),    # awning red
    "r": (150, 30, 40, 255),    # red shade
    "W": (246, 240, 228, 255),  # awning white
    "w": (196, 190, 184, 255),  # white shade
    "P": (176, 122, 30, 255),   # brass post
    "L": (236, 160, 92, 255),   # wood light
    "M": (176, 96, 44, 255),    # wood
    "D": (110, 56, 28, 255),    # wood dark
    "G": (255, 210, 74, 255),   # gold sign
}
ART = [
    "................",
    "...OOOOOOOOOO...",
    "..ORRWWRRWWRRO..",
    ".ORRWWRRWWRRWWO.",
    ".ORRWWRRWWRRWWO.",
    ".OrrwwrrwwrrwwO.",
    "..OrOwOrOwOrO...",
    "...O.O.O.O.O....",
    "..OPO......OPO..",
    "..OPO......OPO..",
    ".OOOOOOOOOOOOOO.",
    ".OLLLLLLLLLLLLO.",
    ".OMDGGGGGGGGDMO.",
    ".OMDGDGGDGGDDMO.",
    ".ODDDDDDDDDDDDO.",
    ".OOOOOOOOOOOOOO.",
]
im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
for y, row in enumerate(ART):
    for x, ch in enumerate(row):
        if ch in PAL:
            im.putpixel((x, y), PAL[ch])
im.save("assets/icons/shop.png")
im.resize((128, 128), Image.NEAREST).save("/tmp/shop_big.png")
