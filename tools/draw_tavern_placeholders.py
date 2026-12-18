"""Placeholder pixel art for the Tavern until Yahya's Gemini pictures arrive.
Writes assets/art/tavern/chest_<id>.png, chest_<id>_open.png, key_<id>.png, item_*.png.
Real art (cut from Gemini sheets) simply overwrites these files."""
from PIL import Image, ImageDraw
import os
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "art", "tavern")
os.makedirs(OUT, exist_ok=True)
INK = (26, 16, 36, 255)
CH = {  # body, body dark, band, band light, gem
    "wood": ((150, 96, 52), (104, 62, 30), (120, 124, 134), (188, 192, 200), (90, 90, 96)),
    "silver": ((70, 110, 190), (44, 72, 140), (200, 208, 220), (245, 248, 255), (120, 170, 255)),
    "gold": ((160, 40, 40), (110, 24, 28), (226, 170, 60), (255, 232, 140), (230, 50, 60)),
    "legend": ((70, 36, 110), (40, 18, 70), (232, 184, 70), (255, 240, 160), (200, 120, 255)),
}

def chest(id, opened):
    b, bd, band, bl, gem = CH[id]
    im = Image.new("RGBA", (48, 44), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # base box
    d.rectangle([4, 20, 43, 41], fill=INK)
    d.rectangle([5, 21, 42, 40], fill=b)
    d.rectangle([5, 34, 42, 40], fill=bd)
    for x in (9, 36):
        d.rectangle([x, 21, x + 3, 40], fill=band)
        d.line([x, 21, x, 40], fill=bl)
    if opened:
        # lid thrown back + light beam
        d.polygon([(8, 21), (40, 21), (46, 2), (2, 2)], fill=(255, 236, 150, 150))
        d.rectangle([4, 4, 43, 12], fill=INK)
        d.rectangle([5, 5, 42, 11], fill=bd)
        d.rectangle([6, 18, 41, 21], fill=(255, 244, 190, 255))
    else:
        d.rectangle([3, 8, 44, 21], fill=INK)
        d.rectangle([4, 9, 43, 20], fill=b)
        d.rectangle([4, 9, 43, 11], fill=tuple(min(255, c + 40) for c in b))
        for x in (9, 36):
            d.rectangle([x, 9, x + 3, 20], fill=band)
        d.rectangle([19, 16, 28, 27], fill=INK)
        d.rectangle([20, 17, 27, 26], fill=band)
        d.rectangle([22, 19, 25, 22], fill=gem)
        d.point([23, 24], fill=INK)
    return im.resize((im.width * 4, im.height * 4), Image.NEAREST)

def key(id):
    _, _, band, bl, gem = CH[id]
    if id == "wood":
        band, bl = (150, 96, 52), (200, 140, 80)
    im = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([2, 2, 11, 11], fill=INK)
    d.ellipse([3, 3, 10, 10], fill=band)
    d.ellipse([5, 5, 8, 8], fill=gem)
    d.line([9, 9, 20, 20], fill=INK, width=4)
    d.line([9, 9, 20, 20], fill=bl, width=2)
    d.line([16, 16, 13, 19], fill=bl, width=2)
    d.line([19, 19, 16, 22], fill=bl, width=2)
    return im.resize((96, 96), Image.NEAREST)

def book(col):
    im = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([3, 3, 20, 21], fill=INK)
    d.rectangle([4, 4, 19, 17], fill=col)
    d.rectangle([4, 17, 19, 20], fill=(236, 220, 180))
    d.polygon([(11, 7), (13, 11), (16, 11), (13, 13), (14, 16), (11, 14), (8, 16), (9, 13), (6, 11), (9, 11)], fill=(255, 220, 90))
    return im.resize((96, 96), Image.NEAREST)

def head():
    im = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([5, 19, 18, 22], fill=INK); d.rectangle([6, 19, 17, 21], fill=(190, 140, 40))
    d.ellipse([6, 3, 17, 18], fill=INK); d.ellipse([7, 4, 16, 17], fill=(242, 193, 78))
    d.rectangle([7, 4, 16, 8], fill=(200, 150, 50))
    d.point([10, 11], fill=INK); d.point([13, 11], fill=INK)
    return im.resize((96, 96), Image.NEAREST)

def shard():
    im = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([(12, 2), (18, 12), (13, 21), (7, 10)], fill=INK)
    d.polygon([(12, 4), (16, 12), (13, 19), (9, 10)], fill=(255, 220, 90))
    d.line([12, 5, 11, 12], fill=(255, 250, 200))
    return im.resize((96, 96), Image.NEAREST)

def bp():
    im = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([2, 5, 21, 19], fill=INK)
    d.rectangle([3, 6, 20, 18], fill=(236, 222, 186))
    d.rectangle([6, 9, 14, 15], outline=(60, 90, 170))
    d.line([6, 9, 14, 15], fill=(60, 90, 170))
    d.ellipse([15, 13, 20, 18], fill=(170, 30, 40))
    return im.resize((96, 96), Image.NEAREST)

for c in CH:
    chest(c, False).save(os.path.join(OUT, f"chest_{c}.png"))
    chest(c, True).save(os.path.join(OUT, f"chest_{c}_open.png"))
    key(c).save(os.path.join(OUT, f"key_{c}.png"))
book((70, 110, 200)).save(os.path.join(OUT, "item_xp_s.png"))
book((130, 60, 180)).save(os.path.join(OUT, "item_xp_m.png"))
book((210, 160, 50)).save(os.path.join(OUT, "item_xp_l.png"))
head().save(os.path.join(OUT, "item_head.png"))
shard().save(os.path.join(OUT, "item_shard.png"))
bp().save(os.path.join(OUT, "item_bp.png"))
print("ok")
