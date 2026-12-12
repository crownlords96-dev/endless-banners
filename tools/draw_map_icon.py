"""Draw assets/icons/map.png: a 16x16 unrolled parchment map (green land,
blue river, a hill) with a compass at the top right; the Map button icon."""
from PIL import Image

PAL = {
    "O": (30, 22, 26, 255),     # outline
    "P": (246, 214, 150, 255),  # parchment
    "p": (214, 168, 110, 255),  # parchment shade
    "G": (98, 178, 72, 255),    # land
    "g": (62, 132, 52, 255),    # land dark
    "B": (64, 150, 230, 255),   # river
    "b": (36, 92, 176, 255),    # river dark
    "S": (128, 128, 136, 255),  # stone
    "W": (238, 238, 232, 255),  # compass face
    "w": (160, 160, 168, 255),  # compass rim
    "R": (228, 72, 40, 255),    # needle
    "K": (52, 52, 60, 255),     # dark
}
ART = [
    "...........OOO..",
    ".OO.......OWWWO.",
    "OPPO......OWRWO.",
    "OPpOOOOOOOOWKWO.",
    "OPpOGGGPPPPOwwO.",
    "OPpOGgGPPGGPOOO.",
    "OPpOSPPPGgGPBbO.",
    "OPpOPBBBPPPBBpO.",
    "OPpOBbPBBBBBPpO.",
    "OPpObPPPPBBPPpO.",
    "OPpOPPGGGPPPPpO.",
    "OKpOPGGgGGPPPpO.",
    "OKKOOOOOOOOOOpO.",
    ".OPPPPPPPPPPPOKO",
    "..OOOOOOOOOOOOKO",
    "............OOO.",
]
im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
for y, row in enumerate(ART):
    for x, ch in enumerate(row):
        if ch in PAL:
            im.putpixel((x, y), PAL[ch])
im.save("assets/icons/map.png")
im.resize((128, 128), Image.NEAREST).save("/tmp/map_big.png")
