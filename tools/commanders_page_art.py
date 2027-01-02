"""Cut Yahya's Gemini parts for the Commanders page (Jan 1 2027) into game pictures.

  python3 -I tools/commanders_page_art.py SRC_DIR OUT_DIR

SRC_DIR: 01_hall.gif|png|jpg, 02_title_bar, 03_left, 04_right_tabs, 05_name_power, 06_frames,
07_slots, 08_gear_icons, 09_skills_buttons, 10_title (.jpeg), all but the hall on flat magenta.
With SRC_DIR holding 01_armory and 02_title it cuts the Weapons page instead (pg_armory.jpg,
pg_armory_flags.png, pg_title_weapons.png).
OUT_DIR gets pg_*.png and pg_hall.jpg + pg_hall_flags.png (where the banners are, for their sway).
"""
import sys, os, glob
import numpy as np
from PIL import Image, ImageFilter
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hero_page_art import key, crop, runs

# sheet -> names in reading order, each with its height in the game's picture
SHEETS = {
    "02_title_bar": [["", 0], ["back", 128], ["bar", 72], ["plus", 72]],
    "04_right_tabs": None,
    "05_name_power": [["name", 150], ["class", 128], ["power", 300], ["star", 64], ["star_off", 64], ["add", 84]],
    "06_frames": [["card_on", 224], ["card", 200], ["card_lock", 200], ["lock", 96], ["check", 64], ["bar_s", 50], ["bar_s_fill", 26]],
    "07_slots": [["weapon", 190], ["scroll", 60], ["slot", 128], ["label", 50], ["head", 72]],
    "08_gear_icons": [["i_helmet", 128], ["i_chest", 128], ["i_gloves", 128], ["i_knee", 128], ["i_boots", 128], ["i_relic", 128], ["i_book", 128]],
    "09_skills_buttons": [["ring_big", 190], ["ring", 128], ["ring_s", 112], ["btn", 80], ["btn_p", 80], ["btn_s", 80], ["btn_s_p", 80]],
}

def parts(src):
    im = key(Image.open(src), band=5, every=True)
    al = np.asarray(im.getchannel("A")) > 40
    out = []
    for y0, y1 in runs(al.any(axis=1), 24):
        for x0, x1 in runs(al[y0:y1].any(axis=0), 24):
            out.append(crop(im.crop((x0, y0, x1, y1))))
    return out

def spill(im):
    """The thin pink rim Gemini leaves on dark edges: no pixel may be more violet than green."""
    a = np.asarray(im, dtype=np.float32).copy()
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    near = np.asarray(im.getchannel("A").filter(ImageFilter.MinFilter(9))) < 250
    pink = near & (b > g + 8) & (r > g + 20)
    b[pink] = g[pink]
    r[pink] = np.minimum(r[pink], g[pink] * 1.55 + 14)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")

def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    def save(im, n, h):
        im = spill(im)
        im = im.resize((round(im.width * h / im.height), h), Image.LANCZOS)
        im.save(os.path.join(out, "pg_%s.png" % n), optimize=True)
        print("pg_" + n, im.size)
    f = lambda n: glob.glob(os.path.join(src, n + ".*"))[0]
    if glob.glob(os.path.join(src, "01_armory.*")):
        save(crop(key(Image.open(f("02_title")), band=5, every=True)), "title_weapons", 110)
        hall(f("01_armory"), out, "armory")
        return
    for s, names in SHEETS.items():
        ps = parts(f(s))
        if s == "04_right_tabs":
            # the panel is tall and the two tabs sit beside it
            im = key(Image.open(f(s)), band=5, every=True)
            w = im.width // 2
            pan = crop(im.crop((0, 0, int(w * .92), im.height)))
            # the tabs already say what it shows: no header strip, the lower half mirrored up
            hh = pan.height // 2
            low = pan.crop((0, pan.height - hh, pan.width, pan.height))
            body = Image.new("RGBA", (pan.width, hh * 2))
            body.paste(low.transpose(Image.FLIP_TOP_BOTTOM), (0, 0))
            body.paste(low, (0, hh))
            save(body, "right", 860)
            tb = im.crop((w, 0, im.width, im.height))
            ya = np.asarray(tb.getchannel("A")).max(axis=1) > 40
            (a0, a1), (b0, b1) = runs(ya, 24)
            save(crop(tb.crop((0, a0, tb.width, a1))), "tab_on", 84)
            save(crop(tb.crop((0, b0, tb.width, b1))), "tab", 70)
            continue
        if len(ps) != len(names):
            sys.exit("%s: %d parts, wanted %d: %s" % (s, len(ps), len(names), [p.size for p in ps]))
        for p, (n, h) in zip(ps, names):
            if n != "":             # "" = a part the page no longer uses (the crowned title)
                save(p, n, h)
    save(crop(key(Image.open(f("10_title")), band=5, every=True)), "title", 110)
    save(crop(key(Image.open(f("03_left")), band=5)), "left", 900)
    hall(f("01_hall"), out)

def hall(src, out, name="hall"):
    im = Image.open(src)
    n = getattr(im, "n_frames", 1)
    if n > 1:
        # the picture came as a small film: the banners from one late frame, everything
        # that stands still from the average of them all (that also takes the dots away)
        fr = []
        for k in range(n * 2 // 3, n):
            im.seek(k)
            fr.append(np.asarray(im.convert("RGB"), dtype=np.float32))
        st = np.stack(fr)
        last, med = st[-1], st.mean(axis=0)
        move = Image.fromarray(np.clip(np.abs(st - med).max(axis=0).max(axis=2) * 3, 0, 255).astype(np.uint8))
        m = np.asarray(move.filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(2)), dtype=np.float32) / 255.0
        m = np.clip(m * 1.6 - 0.25, 0, 1)[..., None]
        pic = Image.fromarray(np.clip(med * (1 - m) + last * m, 0, 255).astype(np.uint8))
    else:
        pic = im.convert("RGB")
    pic = pic.resize((1600, 900), Image.LANCZOS)
    if n > 1:
        pic = pic.filter(ImageFilter.UnsharpMask(2.2, 90, 2))
    pic.save(os.path.join(out, "pg_%s.jpg" % name), quality=90)
    a = np.asarray(pic.resize((400, 225), Image.BILINEAR).filter(ImageFilter.GaussianBlur(1.5)), dtype=np.float32)
    red = (a[..., 0] > a[..., 1] * 1.55) & (a[..., 0] > 44)
    red[140:] = False                      # the carpet lies still
    if name == "armory":
        red[84:] = False                   # so do the spears' tassels and the fire
    fl = Image.fromarray((red * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.GaussianBlur(2))
    fl.save(os.path.join(out, "pg_%s_flags.png" % name), optimize=True)

if __name__ == "__main__":
    main()
