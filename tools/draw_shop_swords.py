"""Draw the gold-shop swords of the Crown Treasury (assets/art/swords/sword_NN.png).

46x192 pixel icons like the other Armory swords: pommel at the top, blade down.
sword_15 = Crimson Cenotaph: a crimson crystal greatblade with a split-slot near
the point, a spiked black-iron guard round a glowing core and a red cross pommel.
sword_16 = Prismbound Edge: a slender iridescent crystal blade (cyan, cream,
violet, with pink and green glints), swept crystal wings for a guard and a
diamond pommel.
sword_17 = Glacier Crown: a straight ice-blue steel blade with a white ridge,
a curling gold crossguard and a gold pommel with an amber stone.
Original art. Run from the repo root:  python3 tools/draw_shop_swords.py
"""
from PIL import Image, ImageDraw

W, H = 46, 192
OUT = "assets/art/swords/sword_%02d.png"

INK = (24, 14, 20, 255)
IRON = [(38, 30, 36, 255), (62, 50, 58, 255), (96, 82, 90, 255)]
RED = [(92, 14, 26, 255), (150, 28, 40, 255), (205, 58, 66, 255), (240, 120, 120, 255), (255, 214, 204, 255)]
CORE = [(255, 120, 60, 255), (255, 210, 140, 255), (255, 250, 230, 255)]
GOLD = [(120, 80, 30, 255), (200, 150, 60, 255)]


def draw_15():
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()

    def put(x, y, c):
        if 0 <= x < W and 0 <= y < H:
            px[x, y] = c

    cx = 23
    # pommel: a red cross
    for i in range(-4, 5):
        put(cx + i, 6 + i, RED[2]); put(cx + i, 6 - i, RED[2])
        put(cx + i, 7 + i, RED[0]); put(cx + i, 7 - i, RED[0])
    put(cx, 6, RED[4])
    # handle with gold bands
    for y in range(12, 40):
        for x in range(cx - 2, cx + 2):
            put(x, y, IRON[1] if x < cx else IRON[0])
        put(cx - 2, y, IRON[2])
        if y % 6 == 0:
            for x in range(cx - 3, cx + 3):
                put(x, y, GOLD[1]); put(x, y + 1, GOLD[0])
    # guard: a black-iron block with spikes and red crystal shards
    g0, g1 = 40, 58
    for y in range(g0, g1):
        half = 9 + (2 if g0 + 4 <= y <= g1 - 5 else 0)
        for x in range(cx - half, cx + half):
            put(x, y, IRON[1] if (x + y) % 5 else IRON[2])
        put(cx - half, y, INK); put(cx + half - 1, y, INK)
    for x in range(cx - 11, cx + 11):
        put(x, g0, INK); put(x, g1 - 1, INK)
    for sx, sy, dx, dy in [(-12, 42, -1, -1), (11, 42, 1, -1), (-12, 54, -1, 1), (11, 54, 1, 1), (-3, 39, 0, -1), (2, 39, 0, -1)]:
        for i in range(5):
            put(cx + sx + dx * i, sy + dy * i, IRON[0] if i < 4 else INK)
    for sx, sy in [(-15, 46), (14, 47), (-8, 60), (7, 60)]:
        for i in range(4):
            put(cx + sx, sy + i, RED[2 if i < 2 else 1]); put(cx + sx + 1, sy + i, RED[3 if i == 0 else 1])
    # glowing core
    for y in range(45, 54):
        for x in range(cx - 4, cx + 4):
            d = abs(x - cx + 0.5) + abs(y - 49.5)
            if d <= 4.5:
                put(x, y, CORE[0] if d > 3 else (CORE[1] if d > 1.5 else CORE[2]))
    # blade: wide crimson crystal, edge bright, fuller dark, slot near the point
    b0, b1 = 58, 184
    for y in range(b0, b1):
        t = (y - b0) / (b1 - b0)
        half = 8 if t < 0.85 else max(1, int(8 - (t - 0.85) / 0.15 * 8))
        lo = cx - half
        hi = cx + half - (1 if t > 0.85 else 0)
        for x in range(lo, hi):
            u = (x - lo) / max(1, hi - lo - 1)
            if u < 0.12:
                c = RED[4]
            elif u < 0.3:
                c = RED[3]
            elif u < 0.55:
                c = RED[2]
            elif u < 0.8:
                c = RED[1]
            else:
                c = RED[0]
            # crystal facets: diagonal light streaks
            if (x * 2 + y) % 23 == 0 and 0.2 < u < 0.7:
                c = RED[3]
            put(x, y, c)
        put(lo - 1, y, INK); put(hi, y, INK)
        # dark fuller line with a red glow pulse down the middle
        if t < 0.72:
            put(cx, y, RED[0] if y % 9 else CORE[0])
        # the split slot near the point
        if 0.74 < t < 0.84:
            put(cx - 1, y, (0, 0, 0, 0)); put(cx, y, (0, 0, 0, 0))
            put(cx + 1, y, INK)
    # clipped, angled point
    for i in range(6):
        put(cx - 8 + i, b1 - 6 + i, RED[4])
    return im


def canvas():
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()

    def put(x, y, c):
        if 0 <= x < W and 0 <= y < H:
            px[x, y] = c
    return im, put


NAVY = (22, 22, 46, 255)
PRISM = {"cy": (90, 220, 250, 255), "cy2": (60, 150, 230, 255), "cream": (250, 246, 200, 255),
         "vi": (70, 56, 120, 255), "vi2": (44, 36, 88, 255), "pk": (230, 130, 190, 255),
         "gr": (110, 220, 150, 255), "bl": (70, 90, 210, 255)}


def draw_16():
    im, put = canvas()
    P = PRISM
    cx = 23
    # diamond pommel
    for y in range(2, 14):
        r = 6 - abs(y - 8)
        for x in range(cx - r, cx + r + 1):
            c = P["cy"] if x < cx else (P["pk"] if y > 8 else P["vi"])
            if abs(x - cx) == r:
                c = NAVY
            put(x, y, c)
    put(cx - 1, 6, P["cream"])
    # slim handle: blue and violet bands
    for y in range(14, 38):
        band = P["bl"] if (y // 3) % 2 else P["vi"]
        put(cx - 2, y, NAVY); put(cx + 2, y, NAVY)
        put(cx - 1, y, P["cy2"] if band == P["bl"] else P["vi"])
        put(cx, y, band); put(cx + 1, y, P["vi2"])
    for x in range(cx - 3, cx + 4):
        put(x, 37, NAVY); put(x, 38, P["cy"])
    # guard: two crystal wings swept back up toward the handle
    d = ImageDraw.Draw(im)
    for side in (-1, 1):
        wing = [(cx + side * 3, 54), (cx + side * 4, 44), (cx + side * 13, 30), (cx + side * 11, 40), (cx + side * 7, 50)]
        d.polygon(wing, fill=P["vi2"], outline=P["cream"])
        d.line([(cx + side * 5, 47), (cx + side * 11, 35)], fill=P["cy"])
        d.line([(cx + side * 5, 50), (cx + side * 9, 43)], fill=P["cy2"])
        put(cx + side * 13, 30, P["cream"]); put(cx + side * 14, 29, NAVY)
    d.polygon([(cx - 4, 40), (cx + 4, 40), (cx + 4, 54), (cx, 58), (cx - 4, 54)], fill=P["vi"], outline=P["cream"])
    put(cx, 46, P["cy"]); put(cx, 47, P["cream"]); put(cx - 1, 47, P["pk"])
    # blade: slim, dark violet heart, iridescent edges
    b0, b1 = 56, 186
    for y in range(b0, b1):
        t = (y - b0) / (b1 - b0)
        half = 5 if t < 0.88 else max(0, int(5 - (t - 0.88) / 0.12 * 6))
        lo, hi = cx - half, cx + half
        for x in range(lo, hi + 1):
            u = (x - lo) / max(1, hi - lo)
            if u < 0.18:
                c = P["cream"] if (y // 7) % 3 else P["cy"]
            elif u < 0.38:
                c = P["cy"]
            elif u < 0.72:
                c = P["vi2"] if (y + x) % 11 else P["bl"]
            elif u < 0.88:
                c = P["cy2"]
            else:
                c = P["vi"]
            put(x, y, c)
        put(lo - 1, y, NAVY); put(hi + 1, y, NAVY)
        if y % 17 == 5 and t < 0.85:
            put(cx + 2, y, P["pk"]); put(cx + 2, y + 1, P["pk"])
        if y % 23 == 11 and t < 0.85:
            put(cx - 2, y, P["gr"])
    # diamond window near the point
    for y in range(158, 172):
        r = 2 - abs(y - 165) // 3
        for x in range(cx - r, cx + r + 1):
            put(x, y, P["vi2"])
        put(cx - r - 1, y, P["cy"])
    put(cx, b1, NAVY); put(cx, b1 - 1, P["cream"])
    return im


ICE = [(40, 50, 90, 255), (70, 100, 170, 255), (110, 160, 225, 255), (160, 210, 250, 255), (230, 248, 255, 255)]
GLD = [(110, 60, 30, 255), (190, 120, 40, 255), (245, 190, 70, 255), (255, 240, 170, 255)]
PLUM = (70, 50, 80, 255)


def draw_17():
    im, put = canvas()
    cx = 23
    # gold pommel with an amber stone
    for y in range(3, 13):
        r = 4 - abs(y - 8) // 2
        for x in range(cx - r, cx + r + 1):
            c = GLD[2] if x <= cx else GLD[1]
            if abs(x - cx) == r:
                c = GLD[0]
            put(x, y, c)
    put(cx, 7, GLD[3]); put(cx, 8, (255, 160, 60, 255)); put(cx - 1, 8, GLD[3])
    # handle: dark plum wrap with a blue thread
    for y in range(13, 40):
        put(cx - 2, y, PLUM); put(cx + 2, y, PLUM)
        put(cx - 1, y, ICE[1] if y % 4 < 2 else PLUM)
        put(cx, y, ICE[0]); put(cx + 1, y, PLUM if y % 4 < 2 else ICE[1])
    # crossguard: a gold bar whose arms curl up into hooks, with small lower curls
    d = ImageDraw.Draw(im)
    d.rectangle([cx - 6, 40, cx + 6, 46], fill=GLD[1], outline=GLD[0])
    d.line([(cx - 5, 41), (cx + 5, 41)], fill=GLD[3])
    put(cx, 43, (255, 160, 60, 255))
    for side in (-1, 1):
        arm = [(cx + side * 6, 44), (cx + side * 10, 43), (cx + side * 13, 40), (cx + side * 14, 36), (cx + side * 13, 32), (cx + side * 10, 31), (cx + side * 9, 34)]
        d.line(arm, fill=GLD[0], width=4, joint="curve")
        d.line(arm, fill=GLD[2], width=2, joint="curve")
        put(cx + side * 9, 35, GLD[3])
        low = [(cx + side * 5, 46), (cx + side * 8, 49), (cx + side * 8, 53), (cx + side * 6, 54)]
        d.line(low, fill=GLD[0], width=3, joint="curve")
        d.line(low, fill=GLD[2], width=1)
    # blade: straight ice-blue steel, white ridge, dark edges
    b0, b1 = 47, 186
    for y in range(b0, b1):
        t = (y - b0) / (b1 - b0)
        half = 5 if t < 0.9 else max(0, int(5 - (t - 0.9) / 0.1 * 6))
        lo, hi = cx - half, cx + half
        for x in range(lo, hi + 1):
            u = (x - lo) / max(1, hi - lo)
            if u < 0.2:
                c = ICE[2]
            elif u < 0.45:
                c = ICE[3]
            elif u < 0.6:
                c = ICE[4]
            elif u < 0.85:
                c = ICE[2]
            else:
                c = ICE[1]
            put(x, y, c)
        put(lo - 1, y, ICE[0]); put(hi + 1, y, PLUM)
    put(cx, b1, ICE[0])
    return im


def main():
    for n, fn in [(15, draw_15), (16, draw_16), (17, draw_17)]:
        im = fn()
        im.save(OUT % n)
        print("wrote", OUT % n)


main()
