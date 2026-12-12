"""Draw the gold-shop swords of the Crown Treasury (assets/art/swords/sword_NN.png).

46x192 pixel icons like the other Armory swords: pommel at the top, blade down.
sword_15 = Crimson Cenotaph: a crimson crystal greatblade with a split-slot near
the point, a spiked black-iron guard round a glowing core and a red cross pommel.
Original art. Run from the repo root:  python3 tools/draw_shop_swords.py
"""
from PIL import Image

W, H = 46, 192
OUT = "assets/art/swords/sword_15.png"

INK = (24, 14, 20, 255)
IRON = [(38, 30, 36, 255), (62, 50, 58, 255), (96, 82, 90, 255)]
RED = [(92, 14, 26, 255), (150, 28, 40, 255), (205, 58, 66, 255), (240, 120, 120, 255), (255, 214, 204, 255)]
CORE = [(255, 120, 60, 255), (255, 210, 140, 255), (255, 250, 230, 255)]
GOLD = [(120, 80, 30, 255), (200, 150, 60, 255)]


def main():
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
    im.save(OUT)
    print("wrote", OUT)


main()
