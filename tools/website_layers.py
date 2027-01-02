"""Splits each civilization card into two layers for the website, so that its warrior can stand out
from the land behind him: website/img/civ/man_<id>.webp (the warrior and his banner, no background)
and back_<id>.jpg (the land, with the place where he stood filled in).
Needs:  pip install rembg onnxruntime opencv-python-headless numpy pillow
Run:    python3 tools/website_layers.py [id ...]"""
import json
import os
import sys
import cv2
import numpy as np
from PIL import Image
from rembg import new_session, remove

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(R, "website", "img", "civ")
ses = new_session("isnet-general-use")


def grid(pts, x0, y0, k):
    """Points read on an enlarged crop (k times, its corner at x0, y0), as points of the card."""
    return [(x0 + x / k, y0 + y / k) for x, y in pts]


# What the automatic cut gets wrong. add = belongs to him (the exact edge is found inside the area),
# cut = belongs to the land.
ADD = {
    "ottomans": [grid([(70, 85), (210, 60), (345, 95), (445, 110), (500, 145), (640, 185), (645, 215), (500, 225), (545, 290), (645, 350), (640, 372), (540, 368), (440, 330), (340, 348), (230, 330), (80, 372)], 60, 60, 2.2),
                 [(200, 262), (262, 266), (284, 375), (262, 378), (250, 325), (200, 330)], [(142, 695), (200, 690), (200, 728), (142, 728)]],
    "japan": [[(31, 270), (103, 264), (104, 252), (112, 252), (127, 452), (112, 456), (110, 450), (45, 456), (37, 282), (31, 280)]],
    "korea": [[(95, 110), (300, 120), (300, 320), (110, 320)]],
}
CUT = {
    "ottomans": [grid([(206, 172), (330, 172), (322, 142), (392, 142), (545, 160), (545, 330), (350, 330), (340, 225), (210, 228)], 240, 560, 3)],
    "korea": [[(132, 312), (196, 312), (192, 380), (168, 410), (139, 412)], [(247, 312), (335, 312), (335, 405), (264, 412), (252, 385)]],
    "spain": [grid([(114, 182), (290, 160), (290, 215), (304, 250), (293, 300), (313, 349), (350, 322), (395, 326), (412, 335), (402, 385), (364, 440), (398, 460), (393, 490), (410, 515), (350, 526), (290, 556), (242, 606), (226, 640), (197, 642), (165, 606), (165, 556), (140, 530), (126, 440)], 70, 200, 3.3),
              grid([(570, 455), (606, 440), (610, 265), (850, 250), (876, 335), (871, 400), (856, 520), (841, 660), (688, 660), (672, 605), (632, 560), (572, 533), (560, 500)], 70, 200, 3.3)],
}


def area(polys, size):
    m = np.zeros((size[1], size[0]), np.uint8)
    for p in polys:
        cv2.fillPoly(m, [np.round(np.array(p)).astype(np.int32)], 255)
    return m


def mend(a, im, who):
    if who in ADD:
        m = area(ADD[who], im.size)
        g = np.full(a.shape, cv2.GC_BGD, np.uint8)
        near = cv2.dilate(m, np.ones((31, 31), np.uint8))
        g[(m > 0)] = cv2.GC_PR_FGD if who != "japan" else cv2.GC_FGD
        g[(m > 0) & (a > 150)] = cv2.GC_FGD
        g[(near > 0) & (m == 0) & (a > 150)] = cv2.GC_FGD
        if who != "japan":
            cv2.grabCut(np.array(im)[:, :, ::-1].copy(), g, None, np.zeros((1, 65)), np.zeros((1, 65)), 6, cv2.GC_INIT_WITH_MASK)
        on = (((g == cv2.GC_FGD) | (g == cv2.GC_PR_FGD)) & (m > 0)).astype(np.uint8) * 255
        on = cv2.morphologyEx(on, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
        a = np.maximum(a, cv2.GaussianBlur(on, (0, 0), 0.7))
    if who in CUT:
        a = np.where(area(CUT[who], im.size) > 0, 0, a).astype(np.uint8)
    return a


only = sys.argv[1:]
for c in json.load(open(os.path.join(R, "website", "civs.json"), encoding="utf-8")):
    if only and c["id"] not in only:
        continue
    src = Image.open(os.path.join(R, "assets/art/civs/card_%s.png" % c["id"])).convert("RGBA")
    bg = Image.new("RGBA", src.size, (42, 27, 16, 255))
    bg.alpha_composite(src)
    im = bg.convert("RGB")
    a = np.array(remove(im, session=ses, only_mask=True)).astype(np.float32)
    man = im.convert("RGBA")
    a = np.clip((a - 40) / 175 * 255, 0, 255).astype(np.uint8)      # no grey haze around him
    a = mend(a, im, c["id"])
    n, lab, st, _ = cv2.connectedComponentsWithStats((a > 60).astype(np.uint8), connectivity=8)
    for i in range(1, n):                                           # and no loose crumbs
        if st[i, cv2.CC_STAT_AREA] < 500:
            a[lab == i] = 0
    man.putalpha(Image.fromarray(a))
    man.save(os.path.join(OUT, "man_%s.webp" % c["id"]), quality=84, method=6)
    hole = cv2.dilate((a > 8).astype(np.uint8) * 255, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (13, 13)))
    small = cv2.resize(np.array(im)[:, :, ::-1], None, fx=0.5, fy=0.5, interpolation=cv2.INTER_AREA)
    fill = cv2.inpaint(small, cv2.resize(hole, (small.shape[1], small.shape[0])), 7, cv2.INPAINT_TELEA)
    fill = cv2.resize(cv2.GaussianBlur(fill, (0, 0), 2), im.size, interpolation=cv2.INTER_CUBIC)
    m = cv2.GaussianBlur(hole, (0, 0), 2)[:, :, None] / 255.0
    back = np.array(im)[:, :, ::-1] * (1 - m) + fill * m
    Image.fromarray(back.astype(np.uint8)[:, :, ::-1]).save(os.path.join(OUT, "back_%s.jpg" % c["id"]), quality=80, optimize=True)
    print(c["id"])
