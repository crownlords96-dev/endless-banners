"""Cut AI-drawn cut-out parts sheets (tools/rig_src/<id>.png, keyed to alpha at
half size by tools/rig_key.py) into rigs for scripts/rig.gd:
assets/art/rigs/<id>.png (packed atlas) + scripts/rig_data.gd (RigData).

A spec only says which piece is which (a point inside it), what the held item
is and a few proportions; joints are found from the shapes: limbs hang
straight down on the sheet, so a joint is the middle of the piece near its top
or bottom. Skin-coloured "cut" caps at joints are painted over, so a bent knee
never shows a pink stump.

    python3 tools/build_rig.py [id ...]
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools/rig_src"
OUT = ROOT / "assets/art/rigs"

# parts: name -> point on the sheet. Pairs list the front piece first.
# kind: sword | spear | hammer | bow | potion. flip: the held item's business
# end is drawn at the top (turned so it points down from the grip).
# hip: hip height as a fraction of the torso piece. size: height multiplier.
SPECS = {
    # Dec 14: Yahya's Gemini knight (the first hero designed with him); forearms/upper arms/thighs straightened from the sheet
    "hero_knight": dict(kind="sword", flip=True, parts=dict(head=(33, 37), torso=(108, 83), cape=(193, 52), weapon=(260, 86), uarm_f=(30, 217), uarm_b=(81, 213), farm_f=(128, 214), farm_b=(173, 213), thigh_f=(29, 305), thigh_b=(81, 305), shin_f=(131, 313), shin_b=(184, 312))),
    "hero_infantry": dict(kind="sword", parts=dict(head=(56, 69), torso=(155, 85), cape=(246, 73), uarm_f=(326, 81), uarm_b=(378, 81), farm_f=(430, 83), farm_b=(477, 83), thigh_f=(36, 247), thigh_b=(103, 247), shin_f=(185, 252), shin_b=(259, 252), weapon=(339, 248), shield=(442, 251))),
    "hero_spears": dict(kind="spear", flip=True, parts=dict(head=(54, 88), torso=(166, 104), cape=(265, 95), uarm_f=(361, 94), uarm_b=(415, 94), farm_f=(34, 265), farm_b=(90, 265), thigh_f=(165, 265), thigh_b=(228, 265), shin_f=(315, 265), shin_b=(393, 265), weapon=(483, 171))),
    "hero_shooters": dict(kind="bow", parts=dict(head=(66, 83), torso=(181, 88), quiver=(269, 84), uarm_f=(333, 83), uarm_b=(396, 83), farm_f=(32, 257), farm_b=(97, 257), thigh_f=(169, 257), thigh_b=(234, 257), shin_f=(318, 254), shin_b=(395, 254), weapon=(481, 171))),
    "hero_armored": dict(kind="hammer", flip=True, size=1.06, parts=dict(head=(59, 72), torso=(180, 90), cape=(299, 86), uarm_f=(407, 83), uarm_b=(477, 83), farm_f=(35, 254), farm_b=(89, 254), thigh_f=(156, 252), thigh_b=(216, 252), shin_f=(293, 254), shin_b=(359, 254), weapon=(448, 240))),
    "foe_knight": dict(kind="sword", parts=dict(head=(64, 69), torso=(184, 87), cape=(307, 89), uarm_f=(414, 77), uarm_b=(481, 77), farm_f=(34, 250), farm_b=(92, 250), thigh_f=(156, 253), thigh_b=(220, 253), shin_f=(295, 253), shin_b=(360, 253), weapon=(448, 243))),
    "foe_infantry": dict(kind="sword", flip=True, parts=dict(head=(63, 77), torso=(178, 82), cape=(291, 76), uarm_f=(387, 79), uarm_b=(463, 79), farm_f=(31, 239), farm_b=(87, 239), thigh_f=(144, 241), thigh_b=(203, 241), shin_f=(267, 246), shin_b=(331, 246), weapon=(389, 244), shield=(464, 243))),
    "foe_spears": dict(kind="spear", flip=True, parts=dict(head=(53, 90), torso=(162, 97), cape=(281, 93), uarm_f=(374, 89), uarm_b=(434, 89), farm_f=(41, 261), farm_b=(99, 261), thigh_f=(178, 258), thigh_b=(245, 258), shin_f=(329, 261), shin_b=(403, 261), weapon=(487, 172))),
    "foe_shooters": dict(kind="bow", parts=dict(head=(51, 72), torso=(144, 79), cape=(250, 85), quiver=(457, 241), uarm_f=(337, 70), uarm_b=(389, 70), farm_f=(447, 74), farm_b=(493, 74), thigh_f=(39, 243), thigh_b=(100, 243), shin_f=(182, 254), shin_b=(260, 253), weapon=(361, 232))),
    "foe_armored": dict(kind="hammer", flip=True, size=1.08, wscale=0.7, parts=dict(head=(62, 67), torso=(186, 77), cape=(319, 79), uarm_f=(63, 191), uarm_b=(152, 191), farm_f=(265, 193), farm_b=(339, 193), thigh_f=(66, 288), thigh_b=(155, 288), shin_f=(266, 286), shin_b=(351, 286), weapon=(455, 172))),
    "npc_smith": dict(kind="hammer", flip=True, hip=0.55, size=1.04, parts=dict(head=(59, 80), torso=(172, 97), uarm_f=(268, 81), uarm_b=(337, 81), farm_f=(409, 90), farm_b=(472, 90), thigh_f=(56, 264), thigh_b=(133, 264), shin_f=(239, 264), shin_b=(333, 265), weapon=(438, 261))),
    # Crown Treasury Mythic leaders (sheets keyed with rembg isnet-general-use, weapons redrawn alone)
    "ldr_ashkar": dict(sig="twin", kind="sword", flip=True, shield_held=True, grip=0.22, parts=dict(head=(101, 78), torso=(252, 107), uarm_f=(340, 82), uarm_b=(404, 82), farm_f=(35, 253), farm_b=(97, 255), thigh_f=(155, 247), thigh_b=(195, 251), shin_f=(272, 259), shin_b=(337, 255), weapon=(400, 250), shield=(474, 250))),
    "ldr_nox": dict(head_over=True, sig="comet", kind="spear", flip=True, neck_at=(76, 91), parts=dict(head=(70, 75), torso=(200, 120), cape=(380, 110), uarm_f=(70, 285), uarm_b=(160, 280), farm_f=(250, 290), farm_b=(335, 290), thigh_f=(70, 420), thigh_b=(160, 420), shin_f=(255, 430), shin_b=(350, 430), weapon=(450, 340))),
    "ldr_sable": dict(head_over=True, sig="orb", kind="spear", flip=True, neck_at=(80, 95), parts=dict(head=(73, 80), torso=(201, 119), cape=(371, 111), uarm_f=(72, 281), uarm_b=(162, 284), farm_f=(334, 286), farm_b=(249, 286), thigh_f=(69, 398), thigh_b=(159, 403), shin_f=(254, 424), shin_b=(347, 424), weapon=(448, 345))),
    "ldr_morvane": dict(head_over=True, sig="reap", kind="hammer", flip=True, grip=0.5, neck_at=(89, 101), parts=dict(head=(72, 85), torso=(204, 122), cape=(376, 117), uarm_f=(69, 284), uarm_b=(162, 284), farm_f=(337, 289), farm_b=(252, 292), thigh_f=(72, 405), thigh_b=(156, 405), shin_f=(257, 424), shin_b=(350, 424), weapon=(450, 345))),
    "ldr_tharok": dict(sig="quake", kind="hammer", flip=True, neck_at=(72, 128), size=1.08, parts=dict(head=(114, 82), torso=(178, 101), cape=(245, 72), uarm_f=(366, 88), uarm_b=(436, 88), farm_f=(31, 257), farm_b=(95, 257), thigh_f=(161, 250), thigh_b=(234, 248), shin_f=(331, 259), shin_b=(384, 255), weapon=(466, 99))),
    # village walk views (front = walking toward the camera, back = away);
    # the character's right hand (farm_f, holds the weapon) is on screen left
    # in front views and on screen right in back views
    "hero_knight_f": dict(view="front", kind="sword", parts=dict(head=(65, 85), torso=(182, 97), cape=(296, 92), uarm_f=(386, 84), uarm_b=(470, 84), farm_f=(39, 254), farm_b=(102, 254), thigh_f=(171, 258), thigh_b=(251, 258), shin_f=(320, 259), shin_b=(385, 259), weapon=(457, 245))),
    "hero_knight_b": dict(view="back", kind="sword", parts=dict(head=(60, 85), torso=(169, 92), cape=(292, 95), uarm_f=(388, 85), uarm_b=(467, 85), farm_f=(36, 266), farm_b=(104, 266), thigh_f=(176, 265), thigh_b=(255, 265), shin_f=(331, 266), shin_b=(403, 266), weapon=(475, 252))),
    "hero_infantry_f": dict(view="front", kind="sword", parts=dict(head=(61, 88), torso=(174, 93), shield=(294, 94), uarm_f=(391, 78), uarm_b=(478, 78), farm_f=(30, 266), farm_b=(101, 266), thigh_f=(175, 260), thigh_b=(253, 260), shin_f=(326, 261), shin_b=(399, 261), weapon=(470, 259))),
    "hero_spears_f": dict(view="front", kind="spear", grip=0.6, wscale=1.5, parts=dict(head=(60, 85), torso=(170, 93), cape=(288, 78), uarm_f=(379, 89), uarm_b=(438, 89), farm_f=(37, 259), farm_b=(108, 259), thigh_f=(179, 256), thigh_b=(258, 256), shin_f=(335, 260), shin_b=(403, 260), weapon=(486, 172))),
    "hero_armored_f": dict(view="front", kind="hammer", size=1.06, parts=dict(head=(53, 85), torso=(164, 95), cape=(285, 104), uarm_f=(385, 86), uarm_b=(466, 86), farm_f=(27, 257), farm_b=(92, 257), thigh_f=(159, 250), thigh_b=(230, 250), shin_f=(303, 263), shin_b=(371, 263), weapon=(457, 247))),
    "hero_infantry_b": dict(view="back", kind="sword", parts=dict(head=(65, 85), torso=(177, 88), shield=(297, 90), uarm_f=(395, 79), uarm_b=(476, 80), farm_f=(37, 257), farm_b=(103, 257), thigh_f=(172, 258), thigh_b=(253, 258), shin_f=(327, 262), shin_b=(399, 262), weapon=(470, 255))),
    "hero_spears_b": dict(view="back", kind="spear", grip=0.6, wscale=1.5, parts=dict(head=(59, 86), torso=(165, 95), cape=(286, 93), uarm_f=(383, 86), uarm_b=(458, 86), farm_f=(39, 259), farm_b=(109, 259), thigh_f=(179, 257), thigh_b=(254, 257), shin_f=(328, 262), shin_b=(404, 262), weapon=(475, 216))),
    "hero_armored_b": dict(view="back", kind="hammer", size=1.06, parts=dict(head=(54, 83), torso=(160, 94), cape=(287, 100), uarm_f=(396, 84), uarm_b=(475, 84), farm_f=(33, 259), farm_b=(94, 259), thigh_f=(163, 248), thigh_b=(228, 248), shin_f=(304, 261), shin_b=(370, 261), weapon=(455, 247))),
    "hero_shooters_f": dict(view="front", kind="bow", parts=dict(head=(72, 86), torso=(201, 91), quiver=(304, 95), uarm_f=(387, 86), uarm_b=(472, 86), farm_f=(31, 260), farm_b=(103, 260), thigh_f=(173, 262), thigh_b=(250, 262), shin_f=(323, 262), shin_b=(394, 262), weapon=(456, 247))),
    "hero_shooters_b": dict(view="back", kind="bow", parts=dict(head=(70, 88), torso=(198, 86), quiver=(302, 86), uarm_f=(379, 81), uarm_b=(469, 81), farm_f=(34, 256), farm_b=(104, 256), thigh_f=(172, 251), thigh_b=(247, 251), shin_f=(321, 261), shin_b=(395, 261), weapon=(451, 247))),
    "npc_merchant": dict(kind="potion", hip=0.5, parts=dict(head=(67, 91), torso=(191, 101), pack=(327, 103), uarm_f=(425, 96), uarm_b=(481, 96), farm_f=(37, 267), farm_b=(96, 267), thigh_f=(160, 266), thigh_b=(225, 266), shin_f=(306, 267), shin_b=(387, 267), weapon=(461, 265))),
}

# back to front
ORDER = ["pack", "quiver", "cape", "uarm_b", "farm_b", "thigh_b", "shin_b", "thigh_f", "shin_f",
         "head", "torso", "shield", "uarm_f", "weapon", "farm_f"]
# front / back views: what is drawn over what
ORDER_VIEW = {
    "front": ["cape", "quiver", "pack", "thigh_b", "shin_b", "thigh_f", "shin_f", "uarm_b", "uarm_f", "torso", "head",
              "farm_b", "shield", "weapon", "farm_f"],
    "back": ["thigh_b", "shin_b", "thigh_f", "shin_f", "torso", "pack", "quiver", "cape", "weapon", "shield",
             "uarm_b", "farm_b", "uarm_f", "farm_f", "head"],
}
GRIP = {"sword": None, "spear": 0.42, "hammer": 0.4, "bow": 0.5, "potion": 0.45}


def is_skin(p):
    r, g, b = p[..., 0].astype(int), p[..., 1].astype(int), p[..., 2].astype(int)
    return (r > 170) & (g > 120) & (g < 225) & (b > 90) & (b < 200) & (r - b > 35) & (r - g > 12) & (r - g < 75)


def mid_x(m, y0, y1):
    ys = slice(max(0, int(y0)), max(int(y0) + 1, int(y1)))
    cols = np.nonzero(m[ys].any(axis=0))[0]
    if len(cols) == 0:
        return m.shape[1] / 2
    xs = np.nonzero(m[ys])[1]
    return float(xs.mean())


NO_CAPS = False  # set per rig by build(): spec "caps": False keeps skin-coloured cloth (sleeves) as drawn


def paint_caps(px, m, y0, y1):
    """Paint skin pixels in rows y0..y1 with the piece's own dark tone."""
    if NO_CAPS:
        return
    sk = is_skin(px) & m
    band = np.zeros_like(m)
    band[max(0, int(y0)):int(y1)] = True
    sel = sk & band
    if not sel.any():
        return
    rest = m & ~sk
    base = np.median(px[rest][:, :3], axis=0) if rest.any() else np.array([80, 80, 80])
    lum = px[sel][:, :3].mean(axis=1, keepdims=True) / 220.0
    px[sel, :3] = np.clip(base * 0.5 * (0.7 + 0.6 * lum), 0, 255)


def build(rid, sp):
    global NO_CAPS
    NO_CAPS = sp.get("caps", True) is False
    sheet = np.asarray(Image.open(SRC / f"{rid}.png").convert("RGBA")).copy()
    # stray key-green specks
    g = sheet[..., 1].astype(int)
    hard = (g > 190) & (sheet[..., 0] < 110) & (sheet[..., 2] < 110)
    sheet[hard, 3] = 0
    if sp.get("despill"):
        # key green left inside a piece (arrow fletching, between fingers): grey it out
        rb = np.maximum(sheet[..., 0], sheet[..., 2]).astype(int)
        spill = (g - rb > 18) & (sheet[..., 3] > 0)
        sheet[spill, 1] = rb[spill]
    m_all = sheet[..., 3] > 110
    lab, _ = ndimage.label(m_all)
    boxes = ndimage.find_objects(lab)
    pc = {}
    offs = {}
    for name, pt in sp["parts"].items():
        best = None
        for i, b in enumerate(boxes):
            if b and b[0].start <= pt[1] < b[0].stop and b[1].start <= pt[0] < b[1].stop:
                area = int((lab[b] == i + 1).sum())
                if best is None or area > best[0]:
                    best = (area, i + 1)
        if best is None:  # a click just beside a thin piece (a sword blade): take the nearest piece
            near = None
            for i, b in enumerate(boxes):
                if b and int((lab[b] == i + 1).sum()) > 30:
                    dx = max(b[1].start - pt[0], 0, pt[0] - b[1].stop + 1)
                    dy = max(b[0].start - pt[1], 0, pt[1] - b[0].stop + 1)
                    d = dx * dx + dy * dy
                    if d <= 144 and (near is None or d < near[0]):
                        near = (d, i + 1)
            best = near
        assert best, f"{rid}/{name}: no piece at {pt}"
        li = best[1]
        sl = boxes[li - 1]
        y0, y1, x0, x1 = sl[0].start, sl[0].stop, sl[1].start, sl[1].stop
        m = ndimage.binary_dilation(lab[y0:y1, x0:x1] == li, iterations=1)
        px = sheet[y0:y1, x0:x1].copy()
        px[~m, 3] = 0
        if (name == "weapon" or (name == "shield" and sp.get("shield_held"))) and sp.get("flip"):
            px = px[::-1, ::-1].copy()
            m = m[::-1, ::-1].copy()
        if name == "weapon" and sp.get("wscale"):
            k = sp["wscale"]
            im = Image.fromarray(px, "RGBA")
            im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
            px = np.asarray(im).copy()
            m = px[..., 3] > 110
        pc[name] = [px, m]
        offs[name] = (x0, y0)
    J = {}   # name -> (pivot, {joint: point}) in piece pixels
    for name, (px, m) in pc.items():
        h, w = m.shape
        if name.startswith("uarm"):
            J[name] = ((mid_x(m, 0, h * 0.25), h * 0.14), {"end": (mid_x(m, h * 0.8, h), h * 0.9)})
            paint_caps(px, m, h * 0.78, h)
            paint_caps(px, m, 0, h * 0.2)
        elif name.startswith("farm"):
            J[name] = ((mid_x(m, 0, h * 0.15), h * 0.08), {"hand": (mid_x(m, h * 0.78, h), h * 0.86)})
            paint_caps(px, m, 0, h * 0.24)
        elif name.startswith("thigh"):
            J[name] = ((mid_x(m, 0, h * 0.15), h * 0.07), {"end": (mid_x(m, h * 0.85, h), h * 0.92)})
            paint_caps(px, m, 0, h * 0.22)
            paint_caps(px, m, h * 0.8, h)
        elif name.startswith("shin"):
            J[name] = ((mid_x(m, 0, h * 0.12), h * 0.07), {})
            paint_caps(px, m, 0, h * 0.26)
        elif name == "head":
            J[name] = ((mid_x(m, h * 0.88, h), h * 0.9), {})
            if "neck_at" in sp:  # plumes/hair that hang below the chin: the neck point on the sheet
                J[name] = ((sp["neck_at"][0] - offs[name][0], sp["neck_at"][1] - offs[name][1]), {})
        elif name == "torso" and sp.get("view", "side") != "side":
            hip = sp.get("hip", 0.8)
            # the right side of the body is on screen left when it faces us
            fs = -1 if sp["view"] == "front" else 1
            # shoulders at the widest row of the chest (not the collar)
            band = [np.nonzero(m[y])[0] for y in range(int(h * 0.08), int(h * 0.3))]
            band = [rw for rw in band if len(rw)]
            wide = max(band, key=lambda rw: rw[-1] - rw[0]) if band else np.array([0, w - 1])
            l, r = wide[0], wide[-1]
            cx = (l + r) / 2
            half = (r - l) / 2
            J[name] = ((cx, h * hip), {
                "neck": (mid_x(m, 0, h * 0.06), h * 0.05),
                "shoulder_f": (cx + fs * half * 0.97, h * 0.12), "shoulder_b": (cx - fs * half * 0.97, h * 0.12),
                "hip_f": (cx + fs * w * 0.17, h * hip), "hip_b": (cx - fs * w * 0.17, h * hip),
                "back": (cx, h * 0.04)})
        elif name == "torso":
            hip = sp.get("hip", 0.62)
            rows = np.nonzero(m[int(h * 0.28)])[0]
            sx = rows[0] + 0.3 * (rows[-1] - rows[0]) if len(rows) else w * 0.3
            hx = mid_x(m, h * 0.45, h * 0.6)
            J[name] = ((hx, h * hip), {
                "neck": (mid_x(m, 0, h * 0.08) - w * 0.03, h * 0.06),
                "shoulder_f": (sx + w * 0.03, h * 0.28), "shoulder_b": (sx - w * 0.02, h * 0.27),
                "hip_f": (hx + w * 0.05, h * hip), "hip_b": (hx - w * 0.05, h * hip - 1),
                "back": (rows[0] + w * 0.1 if len(rows) else w * 0.2, h * 0.2)})
            # the arm holes at the shoulder
            sk = is_skin(px) & m
            yy, xx = np.mgrid[0:h, 0:w]
            near = (xx - sx) ** 2 + (yy - h * 0.28) ** 2 < (w * 0.2) ** 2
            if (sk & near).sum() > 8 and not NO_CAPS:
                q = np.zeros_like(m)
                q[near] = True
                band = sk & q
                rest = m & ~sk
                base = np.median(px[rest][:, :3], axis=0)
                px[band, :3] = np.clip(base * 0.45, 0, 255)
            if sp.get("armhole_fill"):
                # a black arm hole drawn at the back shoulder (the arm left out on the sheet)
                # shows behind the near arm: fill it with the mail drawn just under it
                lum = px[..., :3].astype(int).sum(axis=2) / 3
                hole = m & (lum < 52) & (yy < h * 0.36) & (xx < w * 0.5)
                lab_h, nh = ndimage.label(hole)
                if nh:
                    big = np.argmax(ndimage.sum(hole, lab_h, range(1, nh + 1))) + 1
                    hole = ndimage.binary_dilation(lab_h == big, iterations=1) & m
                    ys = np.nonzero(hole.any(1))[0]
                    off = int(ys[-1] - ys[0]) + 3
                    src = px.copy()
                    for y, x in zip(*np.nonzero(hole)):
                        for o in (off, off + 6, off - 6, off + 12):
                            sy = y + o
                            if 0 <= sy < h and m[sy, x] and not hole[sy, x] and lum[sy, x] >= 52:
                                px[y, x, :3] = src[sy, x, :3]
                                break
        elif name in ("cape", "quiver", "pack"):
            J[name] = ((mid_x(m, 0, h * 0.1), h * 0.05), {})
            if name == "pack":
                J[name] = ((w * 0.85, h * 0.3), {})
            if name == "quiver":
                J[name] = ((w * 0.5, h * 0.3), {})
        elif name == "shield" and not sp.get("shield_held"):
            J[name] = ((w * 0.5, h * 0.5), {})
        elif name in ("weapon", "shield"):
            # shield_held: a second weapon in the back hand (twin blades), gripped the same way
            kind = sp["kind"]
            if "grip" in sp:
                gy = h * sp["grip"]
            elif kind == "sword":
                widths = m.sum(axis=1)
                top = int(h * 0.45)
                guard = int(np.argmax(widths[:top]))
                gy = guard * 0.62
            else:
                gy = h * GRIP[kind]
            if kind == "bow" and sp.get("view", "side") == "side":
                xs = np.nonzero(m[int(gy)])[0]
                gx = float(xs.max() - 3) if len(xs) else w / 2
            else:
                gx = mid_x(m, gy - 2, gy + 3)
            J[name] = ((gx, gy), {})
            if kind == "bow" and name == "weapon" and sp.get("string"):
                # the painted string (pale after keying) in the colour asked for: the game
                # lifts it off the bow and redraws it in this colour
                sc = np.array([int(sp["string"][i:i + 2], 16) for i in (1, 3, 5)])
                for y in range(h):
                    xs = np.nonzero(m[y, :max(0, int(gx) - 8)])[0]
                    if len(xs) == 0:
                        continue
                    run = [xs[0]]
                    for x in xs[1:]:
                        if x != run[-1] + 1:
                            break
                        run.append(x)
                    if len(run) <= 5 and m[y, run[-1] + 3:].any():
                        px[y, run[0]:run[-1] + 1, :3] = sc
                        px[y, run[0]:run[-1] + 1, 3] = 255
    parent = {"head": ("torso", "neck"), "cape": ("torso", "back"), "quiver": ("torso", "back"), "pack": ("torso", "back"),
              "uarm_f": ("torso", "shoulder_f"), "uarm_b": ("torso", "shoulder_b"),
              "farm_f": ("uarm_f", "end"), "farm_b": ("uarm_b", "end"),
              "thigh_f": ("torso", "hip_f"), "thigh_b": ("torso", "hip_b"),
              "shin_f": ("thigh_f", "end"), "shin_b": ("thigh_b", "end"),
              "weapon": ("farm_f", "hand"), "shield": ("farm_b", "hand"), "torso": ("", "")}
    # pack into one atlas
    view = sp.get("view", "side")
    names = [n for n in ORDER_VIEW.get(view, ORDER) if n in pc]
    if sp.get("head_over") and "head" in names:  # bust heads (collar drawn on the head piece) go over the torso
        names.remove("head")
        names.insert(names.index("torso") + 1, "head")
    ims = {n: Image.fromarray(pc[n][0], "RGBA") for n in names}
    W = 512
    x = y = rowh = 0
    place = {}
    for n in sorted(names, key=lambda n: -ims[n].height):
        im = ims[n]
        if x + im.width + 2 > W:
            x, y, rowh = 0, y + rowh + 2, 0
        place[n] = (x, y)
        x += im.width + 2
        rowh = max(rowh, im.height)
    atlas = Image.new("RGBA", (W, y + rowh), (0, 0, 0, 0))
    data = {"kind": sp["kind"], "size": sp.get("size", 1.0), "parts": []}
    if view != "side":
        data["view"] = view
    if sp.get("sig"):
        data["sig"] = sp["sig"]  # an Ascendant champion's signature strike
    r1 = lambda v: [round(float(v[0]), 1), round(float(v[1]), 1)]
    for z, n in enumerate(names):
        atlas.paste(ims[n], place[n])
        par, jn = parent[n]
        at = J[par][1][jn] if par else (0, 0)
        data["parts"].append({"n": n, "rect": [place[n][0], place[n][1], ims[n].width, ims[n].height],
                              "pivot": r1(J[n][0]), "parent": par, "at": r1(at), "z": z})
    OUT.mkdir(parents=True, exist_ok=True)
    atlas.save(OUT / f"{rid}.png", optimize=True)
    print("wrote", rid, atlas.size)
    return data


# characters added from the Rig Editor ("New character"): tools/rig_specs_custom.json
_custom = ROOT / "tools/rig_specs_custom.json"
if _custom.exists():
    for _id, _sp in json.loads(_custom.read_text()).items():
        _sp["parts"] = {n: tuple(p) for n, p in _sp["parts"].items()}
        SPECS[_id] = _sp


if __name__ == "__main__":
    ids = sys.argv[1:] or list(SPECS)
    old = {}
    p = ROOT / "scripts/rig_data.gd"
    if p.exists() and sys.argv[1:]:
        t = p.read_text()
        old = json.loads(t[t.index("const RIGS := ") + 14:])
    rigs = dict(old)
    for rid in ids:
        rigs[rid] = build(rid, SPECS[rid])
    p.write_text("## Generated by tools/build_rig.py: the parts of each cut-out rig, in atlas pixels.\n"
                 "## Do not edit by hand.\nclass_name RigData\n\nconst RIGS := " + json.dumps(rigs) + "\n")
