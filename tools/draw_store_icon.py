"""Draw assets/icons/store.png: a 16x16 pixel crown over a coin, the Crown Treasury icon."""
from PIL import Image

O = (36, 22, 26, 255)      # outline
G = (255, 210, 74, 255)    # gold
L = (255, 242, 176, 255)   # light gold
D = (176, 122, 30, 255)    # dark gold
R = (216, 52, 58, 255)     # ruby
B = (127, 214, 255, 255)   # sapphire
_ = None
ART = [
    "................",
    "..O....O....O...",
    ".OLO..OLO..OLO..",
    ".OGO..OGO..OGO..",
    ".OGGOOGGGOOGGO..",
    ".OGGGGGBGGGGGO..",
    ".OLGGGGGGGGGLO..",
    ".OGGRGGGGGRGGO..",
    ".ODDDDDDDDDDDO..",
    "..OOOOOOOOOOO...",
    "....OOOOOOO.....",
    "...OLLGGGGGO....",
    "..OLGGDDDGGGO...",
    "..OGGDGGGDGGO...",
    "...OGGDDDGGO....",
    "....OOOOOOO.....",
]
PAL = {"O": O, "G": G, "L": L, "D": D, "R": R, "B": B}
im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
for y, row in enumerate(ART):
    for x, ch in enumerate(row):
        if ch in PAL:
            im.putpixel((x, y), PAL[ch])
im.save("assets/icons/store.png")
