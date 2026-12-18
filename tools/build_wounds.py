"""Hurt versions of a rig atlas from a Gemini damage sheet (Yahya, Dec 14).

The damage sheet (tools/rig_src/<id>_damage.png, keyed to alpha at half size by
tools/rig_key.py) holds hurt copies of some parts at the same scale as the
parts sheet. Each one is straightened like the healthy part, sized to that
part's rect and pasted into a copy of the atlas, so Rig.set_wound can swap the
whole atlas (same layout, the flow shader keeps working):

    assets/art/rigs/<id>_w1.png   half health
    assets/art/rigs/<id>_w2.png   quarter health
    assets/art/rigs/<id>_w3.png   last eighth (the wounded leg)
    assets/art/rigs/<id>_debris_<name>.png   pieces that break off and fall

    python3 tools/build_wounds.py hero_knight
"""
import math
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
from build_rig import fill_armhole  # noqa: E402

# point on the damage sheet -> what it is. "torso" pieces are only the chest:
# they are laid over the healthy torso's top (belt and tabard skirt stay).
SPECS = {
    "hero_knight": dict(
        pieces={"head1": (123, 50), "head2": (200, 50), "torso1": (287, 58), "torso2": (379, 60),
                "uarm_f": (85, 142), "uarm_b": (152, 141), "thigh_b": (306, 142), "shin_b": (430, 141),
                "cape": (361, 233), "debris_shoulder": (108, 230), "debris_hair": (187, 232),
                "debris_chest": (268, 232)},
        stages={1: {"head": "head1", "torso": "torso1", "uarm_f": "uarm_f", "uarm_b": "uarm_b"},
                2: {"head": "head2", "torso": "torso2", "uarm_f": "uarm_f", "uarm_b": "uarm_b", "cape": "cape"},
                3: {"head": "head2", "torso": "torso2", "uarm_f": "uarm_f", "uarm_b": "uarm_b", "cape": "cape",
                    "thigh_b": "thigh_b", "shin_b": "shin_b"}},
        straight={"uarm_f", "uarm_b", "thigh_b"}),
    # Antarah ibn Shaddad (Yahya's Gemini damage sheet, Dec 17), keyed and brought to the
    # parts sheet's 512 px scale. debris_bow_a/b: the bow snapping in two when he falls;
    # debris_leg: the whole cut leg (for the leg cut at 1/8 health).
    "foe_antarah_ibn_shaddad": dict(
        pieces={"head1": (76, 58), "head2": (172, 58), "torso1": (270, 68), "torso2": (392, 69),
                "uarm_f": (75, 149), "uarm_b": (176, 149), "thigh_b": (281, 176), "shin_b": (407, 176),
                "debris_leg": (78, 250), "debris_shoulder": (59, 342), "debris_chest": (127, 340),
                "debris_hair": (195, 341), "debris_bow_a": (324, 331), "debris_bow_b": (387, 341)},
        stages={1: {"head": "head1", "torso": "torso1", "uarm_f": "uarm_f", "uarm_b": "uarm_b"},
                2: {"head": "head2", "torso": "torso2", "uarm_f": "uarm_f", "uarm_b": "uarm_b"},
                3: {"head": "head2", "torso": "torso2", "uarm_f": "uarm_f", "uarm_b": "uarm_b",
                    "thigh_b": "thigh_b", "shin_b": "shin_b"}},
        straight={"uarm_f", "uarm_b", "thigh_b"}),
    # Yi Seong-gye (Yahya's Gemini damage sheet, Dec 17), same keying and scale as Antarah.
    # keep_out: healthy torso pixels outside the hurt chest stay (his quiver and sword hang
    # beside the chest). debris_helmet is cut for later (helmet knocked off).
    "foe_yi_seong_gye": dict(
        pieces={"head1": (73, 92), "head2": (193, 92), "torso1": (317, 113), "torso2": (440, 113),
                "uarm_f": (75, 280), "uarm_b": (193, 280), "thigh_b": (311, 290), "shin_b": (440, 307),
                "debris_leg": (85, 454), "debris_shoulder": (55, 601), "debris_chest": (137, 601),
                "debris_hair": (215, 597), "debris_bow_a": (375, 560), "debris_bow_b": (372, 642),
                "debris_helmet": (454, 597)},
        stages={1: {"head": "head1", "torso": "torso1", "uarm_f": "uarm_f", "uarm_b": "uarm_b"},
                2: {"head": "head2", "torso": "torso2", "uarm_f": "uarm_f", "uarm_b": "uarm_b"},
                3: {"head": "head2", "torso": "torso2", "uarm_f": "uarm_f", "uarm_b": "uarm_b",
                    "thigh_b": "thigh_b", "shin_b": "shin_b"}},
        straight={"uarm_f", "uarm_b", "thigh_b"}, keep_out=True),
    # Pelias, Spear of Phthia (Yahya's Gemini damage sheet, Dec 17), keyed and brought to the
    # parts sheet's 512 px scale. debris_shield_a/b: the round shield split in two at quarter
    # health; debris_spear_a/b: the spear snapping as he falls.
    "foe_pelias": dict(
        pieces={"head1": (50, 57), "head2": (190, 57), "torso1": (320, 50), "torso2": (450, 50),
                "uarm_f": (57, 133), "uarm_b": (187, 133), "thigh_b": (318, 133),
                "debris_leg": (53, 227), "debris_shoulder": (135, 250), "debris_chest": (187, 253),
                "debris_hair": (237, 253), "debris_shield_a": (338, 253), "debris_shield_b": (365, 253),
                "debris_spear_a": (413, 242), "debris_spear_b": (423, 262)},
        stages={1: {"head": "head1", "torso": "torso1", "uarm_f": "uarm_f", "uarm_b": "uarm_b"},
                2: {"head": "head2", "torso": "torso2", "uarm_f": "uarm_f", "uarm_b": "uarm_b"},
                3: {"head": "head2", "torso": "torso2", "uarm_f": "uarm_f", "uarm_b": "uarm_b",
                    "thigh_b": "thigh_b"}},
        straight={"uarm_f", "uarm_b", "thigh_b"},
        # debris drawn smaller than the part it breaks from: scaled to (part, share of its height)
        torso_full=True,  # the hurt torsos are whole (chest + skirt), not just the chest
        fit={"debris_shield_a": ("shield", 1.0), "debris_shield_b": ("shield", 1.0),
             "debris_spear_a": ("weapon", 0.5), "debris_spear_b": ("weapon", 0.45),
             "debris_leg": ("shin_b", 1.75)}),
    # Kazenori, the Exile Blade (Yahya's Gemini damage sheet, Dec 17), keyed and brought to
    # the parts sheet's 512 px scale. At a quarter health his oni mask splits and falls
    # (debris_mask_a/b, head2 = bare bloodied face) and the buckler splits (debris_shield_a/b);
    # the katana snaps when he falls (debris_blade_a/b).
    "foe_kazenori": dict(
        pieces={"head1": (60, 348), "head2": (175, 348), "torso1": (290, 60), "torso2": (370, 60),
                "uarm_f": (125, 120), "uarm_b": (212, 120), "thigh_b": (300, 130), "shin_b": (375, 130),
                "debris_leg": (135, 190), "debris_shoulder": (90, 250), "debris_chest": (135, 252),
                "debris_hair": (190, 255), "debris_shield_a": (292, 255), "debris_shield_b": (318, 255),
                "debris_blade_a": (355, 262), "debris_blade_b": (385, 235),
                "debris_mask_a": (418, 250), "debris_mask_b": (437, 248)},
        stages={1: {"head": "head1", "torso": "torso1", "uarm_f": "uarm_f", "uarm_b": "uarm_b"},
                2: {"head": "head2", "torso": "torso2", "uarm_f": "uarm_f", "uarm_b": "uarm_b"},
                3: {"head": "head2", "torso": "torso2", "uarm_f": "uarm_f", "uarm_b": "uarm_b",
                    "thigh_b": "thigh_b", "shin_b": "shin_b"}},
        straight={"uarm_f", "uarm_b", "thigh_b"},
        # the damage sheet drew the buckler and the (short) broken katana smaller than the rig's
        # head1/head2: Yahya's redrawn hurt heads with the armour collar (Dec 17), laid in a
        # row under the damage sheet at the rig head's size
        scale={"debris_shield_a": 1.63, "debris_shield_b": 1.63,
               "debris_blade_a": 2.6, "debris_blade_b": 2.6}),
    # Philip II of Macedon (Yahya's Gemini damage sheet, Dec 17), keyed and brought to the
    # parts sheet's 512 px scale; the whole-arm pieces were cut at the elbow and the
    # bandaged thigh above its knee pad. Heads have no shoulders, so they go "over" the
    # healthy head like the chest over the torso. debris_spear_a/b: the spear snaps as he falls.
    "foe_philip_ii": dict(
        pieces={"head1": (63, 55), "head2": (190, 55), "torso1": (318, 62), "torso2": (446, 62),
                "uarm_f": (60, 150), "uarm_b": (182, 150), "thigh_b": (318, 150), "shin_b": (450, 170),
                "cape": (260, 340), "debris_leg": (65, 262), "debris_shoulder": (47, 340),
                "debris_chest": (115, 340), "debris_hair": (182, 345),
                "debris_spear_a": (340, 335), "debris_spear_b": (397, 342)},
        stages={1: {"head": "head1", "torso": "torso1", "uarm_f": "uarm_f", "uarm_b": "uarm_b"},
                2: {"head": "head2", "torso": "torso2", "uarm_f": "uarm_f", "uarm_b": "uarm_b", "cape": "cape"},
                3: {"head": "head2", "torso": "torso2", "uarm_f": "uarm_f", "uarm_b": "uarm_b", "cape": "cape",
                    "thigh_b": "thigh_b", "shin_b": "shin_b"}},
        straight={"uarm_f", "uarm_b", "thigh_b"}, over={"torso", "head"}),
    # Arslan, The Crimson Mane (Yahya's Gemini damage sheet, Dec 17), keyed at the parts
    # sheet's 512 px scale. The hurt thigh is drawn with its knee pad: "trim" keeps its top
    # 72% so the leg keeps one knee (on the shin). debris_shield_a/b: the kalkan splits.
    "foe_arslan": dict(
        pieces={"head1": (75, 70), "head2": (195, 70), "torso1": (315, 75), "torso2": (435, 75),
                "uarm1": (75, 175), "uarm2": (195, 175), "thigh_b": (315, 175), "shin_b": (435, 175),
                "cape": (297, 330), "debris_leg": (75, 295), "debris_shoulder": (140, 338),
                "debris_chest": (190, 338), "debris_hair": (245, 338),
                "debris_shield_a": (350, 332), "debris_shield_b": (382, 332)},
        stages={1: {"head": "head1", "torso": "torso1", "uarm_f": "uarm1"},
                2: {"head": "head2", "torso": "torso2", "uarm_f": "uarm2", "cape": "cape"},
                3: {"head": "head2", "torso": "torso2", "uarm_f": "uarm2", "cape": "cape",
                    "thigh_b": "thigh_b", "shin_b": "shin_b"}},
        straight={"uarm1", "uarm2", "thigh_b"}, trim={"thigh_b": 0.72}, armhole_fill=True),
    # Tarkhan Attila (Yahya's Gemini damage sheet, Dec 17). At half health his gold
    # war mask breaks off (debris_mask, a box around both halves) and head1 is his
    # bare scarred face; the back arm keeps its red sleeve.
    "foe_tarkhan_attila": dict(
        pieces={"head1": (75, 54), "head2": (157, 13, 228, 94), "torso1": (314, 57), "torso2": (431, 61),
                "uarm_f1": (75, 137), "uarm_f2": (198, 137), "thigh_b": (311, 140), "shin_b": (437, 142),
                "debris_leg": (81, 228), "debris_shoulder": (153, 262), "debris_chest": (208, 257),
                "debris_hair": (264, 265), "debris_bow_a": (329, 247), "debris_bow_b": (381, 251),
                "debris_mask": (415, 233, 467, 276)},
        stages={1: {"head": "head1", "torso": "torso1", "uarm_f": "uarm_f1"},
                2: {"head": "head2", "torso": "torso2", "uarm_f": "uarm_f2"},
                3: {"head": "head2", "torso": "torso2", "uarm_f": "uarm_f2",
                    "thigh_b": "thigh_b", "shin_b": "shin_b"}},
        straight={"uarm_f1", "uarm_f2", "thigh_b"}),
}


def rects(rid):
    s = (ROOT / "scripts/rig_data.gd").read_text()
    i = s.find('"%s": {' % rid)
    j = s.find(']}', i)
    out = {}
    for m in re.finditer(r'\{"n": "(\w+)", "rect": \[([^\]]*)\]', s[i:j]):
        out[m.group(1)] = [int(float(v)) for v in m.group(2).split(",")]
    return out


def straighten(p):
    a = np.asarray(p)[..., 3] > 110
    ys = np.nonzero(a.any(1))[0]
    y0, y1 = ys[0], ys[-1]
    h = y1 - y0
    n = max(2, int(h * 0.18))
    top = (np.nonzero(a[y0:y0 + n])[1].mean(), y0 + h * 0.09)
    bot = (np.nonzero(a[y1 - n:y1 + 1])[1].mean(), y1 - h * 0.09)
    ang = math.degrees(math.atan2(bot[0] - top[0], bot[1] - top[1]))
    p = p.rotate(-ang, resample=Image.BICUBIC, expand=True)
    return p.crop(p.getbbox())


def torso_over(healthy, chest, keep_out=False):
    """The hurt chest laid over the healthy torso's top, matched by shape."""
    H = np.asarray(healthy)[..., 3] > 110
    C = np.asarray(chest)[..., 3] > 110
    ch, cw = C.shape
    best = None
    for dy in range(-6, 8):
        for dx in range(-12, H.shape[1] - cw + 12):
            y0, x0 = max(0, dy), max(0, dx)
            y1, x1 = min(H.shape[0], dy + ch), min(H.shape[1], dx + cw)
            if y1 <= y0 or x1 <= x0:
                continue
            h = H[y0:y1, x0:x1]
            c = C[y0 - dy:y1 - dy, x0 - dx:x1 - dx]
            iou = (h & c).sum() / max(1, (h[:int(ch * 0.7)] | c[:int(ch * 0.7)]).sum())
            if best is None or iou > best[0]:
                best = (iou, dx, dy)
    _, dx, dy = best
    out = np.asarray(healthy).copy()
    cut = max(0, dy + int(ch * 0.82))
    out[:cut, :, 3] = 0
    im = Image.fromarray(out, "RGBA")
    im.alpha_composite(chest, (max(0, dx), max(0, dy)), (max(0, -dx), max(0, -dy)))
    if keep_out:
        # what hangs beside the chest (quiver, sword) stays from the healthy torso
        hm = np.asarray(healthy).copy()
        cm = np.zeros(H.shape, bool)
        cy0, cx0 = max(0, dy), max(0, dx)
        cs = C[max(0, -dy):, max(0, -dx):][:H.shape[0] - cy0, :H.shape[1] - cx0]
        cm[cy0:cy0 + cs.shape[0], cx0:cx0 + cs.shape[1]] = cs
        cm = ndimage.binary_dilation(cm, iterations=1)
        hm[cm, 3] = 0
        hm[cut:, 3] = 0
        im.alpha_composite(Image.fromarray(hm, "RGBA"))
    return im


def spec(rid):
    """SPECS above, or tools/wound_specs_custom.json (one entry per character, same keys)."""
    if rid in SPECS:
        return SPECS[rid]
    import json
    sp = json.loads((ROOT / "tools/wound_specs_custom.json").read_text())[rid]
    return dict(pieces={n: tuple(p) for n, p in sp["pieces"].items()},
                stages={int(k): v for k, v in sp["stages"].items()}, straight=set(sp.get("straight", [])),
                scale=sp.get("scale", {}))


def build(rid):
    sp = spec(rid)
    sheet = np.asarray(Image.open(ROOT / f"tools/rig_src/{rid}_damage.png").convert("RGBA")).copy()
    # holes in torn cloth are key green the keyer kept (enclosed): clear them
    rgb = sheet[..., :3].astype(int)
    sheet[((rgb[..., 1] - np.maximum(rgb[..., 0], rgb[..., 2])) > 20) & (rgb[..., 1] > 60), 3] = 0
    m_all = sheet[..., 3] > 110
    lab, _ = ndimage.label(m_all)
    boxes = ndimage.find_objects(lab)
    pc = {}
    for name, pt in sp["pieces"].items():
        if len(pt) == 4:
            # a box: every piece inside it (a mask broken in two halves)
            x0, y0, x1, y1 = pt
            px = sheet[y0:y1, x0:x1].copy()
            p = Image.fromarray(px, "RGBA")
            pc[name] = p.crop(p.getbbox())
            continue
        x, y = pt
        li = int(lab[y, x])
        if li == 0:
            # the nearest piece to the point
            ys, xs = np.nonzero(lab)
            k = int(np.argmin((xs - x) ** 2 + (ys - y) ** 2))
            li = int(lab[ys[k], xs[k]])
        sl = boxes[li - 1]
        m = ndimage.binary_dilation(lab[sl] == li, iterations=1)
        px = sheet[sl].copy()
        px[~m, 3] = 0
        p = Image.fromarray(px, "RGBA")
        if name in sp.get("trim", {}):
            # keep the top of the piece (a hurt thigh drawn with the knee pad under it)
            bb = p.getbbox()
            p = p.crop((bb[0], bb[1], bb[2], bb[1] + round((bb[3] - bb[1]) * sp["trim"][name])))
        if name in sp["straight"]:
            p = straighten(p)
        k = sp.get("scale", {}).get(name, 1.0)  # a piece drawn smaller than its part
        if k != 1.0:
            p = p.resize((round(p.width * k), round(p.height * k)), Image.LANCZOS)
        pc[name] = p
    atlas = Image.open(ROOT / f"assets/art/rigs/{rid}.png").convert("RGBA")
    R = rects(rid)
    for st, use in sp["stages"].items():
        a = atlas.copy()
        for part, piece in use.items():
            x, y, w, h = R[part]
            p = pc[piece]
            if part in sp.get("over", {"torso"}) and not (part == "torso" and sp.get("torso_full")):
                p = torso_over(atlas.crop((x, y, x + w, y + h)), p, sp.get("keep_out", False))
                if sp.get("armhole_fill"):
                    px = np.asarray(p).copy()
                    fill_armhole(px, px[..., 3] > 110, 72)  # the hurt chest's hole is dark red
                    p = Image.fromarray(px, "RGBA")
            elif part == "head" and "collar" in sp:
                # the healthy head carries an armour collar the hurt heads lack: the hurt
                # head (scaled like the first one to "w" wide) goes over the top, set at the
                # right, and the healthy collar below row "cut" (0-1) stays
                cw, cut = sp["collar"]["w"], int(h * sp["collar"]["cut"])
                ref = pc[sp.get("match", {}).get(piece, piece)]
                f = cw / ref.width
                q = p.resize((max(1, round(p.width * f)), max(1, round(p.height * f))), Image.LANCZOS)
                base = np.asarray(atlas.crop((x, y, x + w, y + h))).copy()
                top = Image.new("RGBA", (w, h))
                # its neck reaches down to "neck" (0-1) and tucks under the collar
                oy = int(h * sp["collar"].get("neck", 0.8)) - q.height
                top.alpha_composite(q.crop((max(0, q.width - w), max(0, -oy), q.width, min(q.height, h - oy))),
                                    (max(0, w - q.width), max(0, oy)))
                t = np.asarray(top)
                keep = base[cut:].copy()
                base[:cut] = 0
                hurt = Image.fromarray(base, "RGBA")
                tt = t.copy()
                hurt.alpha_composite(Image.fromarray(tt, "RGBA"))
                hb = np.asarray(hurt).copy()
                # the collar stays on top of the hurt neck
                kk = keep[..., 3] > 110
                # but not the healthy chin (a mask's jaw) at the face side, just under the cut
                kk[:max(0, int(h * 0.72) - cut), int(w * 0.62):] = False
                hb[cut:][kk] = keep[kk]
                p = Image.fromarray(hb, "RGBA")
            elif piece in sp.get("match", {}):
                # drawn without some of the part (a head with a shorter plume): scaled like
                # its sibling piece and set at the bottom right (the face and neck)
                ref = pc[sp["match"][piece]]
                f = w / ref.width
                q = p.resize((max(1, round(p.width * f)), max(1, round(p.height * f))), Image.LANCZOS)
                p = Image.new("RGBA", (w, h))
                p.alpha_composite(q.crop((max(0, q.width - w), max(0, q.height - h), q.width, q.height)),
                                  (max(0, w - q.width), max(0, h - q.height)))
            else:
                p = p.resize((w, h), Image.LANCZOS)
            a.paste(Image.new("RGBA", (w, h)), (x, y))
            a.paste(p, (x, y))
        a.save(ROOT / f"assets/art/rigs/{rid}_w{st}.png", optimize=True)
        print("wrote", f"{rid}_w{st}")
    for name, p in pc.items():
        if name in sp.get("fit", {}):
            part, share = sp["fit"][name]
            k = R[part][3] * share / p.height
            p = p.resize((max(1, round(p.width * k)), max(1, round(p.height * k))), Image.LANCZOS)
        if name.startswith("debris_"):
            f = sp.get("scale", {}).get(name, 1.0)
            if f != 1.0:
                p = p.resize((round(p.width * f), round(p.height * f)), Image.LANCZOS)
            p.save(ROOT / f"assets/art/rigs/{rid}_{name}.png", optimize=True)
            print("wrote", f"{rid}_{name}", p.size)


if __name__ == "__main__":
    for rid in sys.argv[1:] or list(SPECS):
        build(rid)
