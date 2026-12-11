#!/usr/bin/env python3
"""Draws the Armory weapon icons (original pixel art) for Knight, Spears, Shooters and Armored.

Each weapon is built from simple parts on a 20x64 pixel grid (tip at the top), shaded per row
like a cylinder (highlight left, shadow right), outlined in dark ink and scaled 3x with nearest
neighbour, so it matches the Infantry sword icons (assets/art/swords). Output:
assets/art/armory/<id>.png (60x192). Run: python3 tools/draw_armory.py [sheet.png]
"""
import math
import os
import sys

from PIL import Image

W, H, SCALE = 20, 64, 3
INK = (26, 20, 32, 255)


def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def ramp(base):
    """4 tones from a base colour: highlight, light, mid, dark."""
    c = hexc(base)
    return [mix(c, (255, 255, 255), 0.55), mix(c, (255, 255, 255), 0.25), c, mix(c, (20, 12, 30), 0.5)]


MAT = {
    "steel": ["#ffffff", "#d8e0ea", "#a7b2c2", "#5f6a7e"],
    "iron": ["#c4c8d4", "#8a8fa0", "#62677a", "#3a3e50"],
    "gold": ["#fff6c0", "#ffd24a", "#d99a1e", "#8a5410"],
    "bronze": ["#ffe0a0", "#e0a050", "#a86a2a", "#5e3a18"],
    "wood": ["#e8b070", "#b8783c", "#8a5428", "#523018"],
    "dark": ["#a0704a", "#7a4e30", "#573420", "#33201a"],
    "leather": ["#c08060", "#8e5a3e", "#6a3e2a", "#3e2418"],
    "obsidian": ["#c8b4ff", "#6a5ab0", "#3a2e5e", "#1e1834"],
    "ice": ["#ffffff", "#c8f0ff", "#8fd3ff", "#4a8ac0"],
    "bone": ["#fffbe8", "#eee2c0", "#cbb88a", "#8a7650"],
}


def pal(m):
    if m in MAT:
        return [hexc(x) if isinstance(x, str) else x for x in MAT[m]]
    return ramp(m)


class Pic:
    def __init__(self):
        self.px = {}

    def put(self, x, y, m, tone=2):
        if 0 <= x < W and 0 <= y < H:
            self.px[(x, y)] = pal(m)[tone]

    def span(self, y, x0, x1, m, flat=False):
        """One shaded row from x0 to x1 (inclusive)."""
        if x1 < x0:
            x0, x1 = x1, x0
        for x in range(x0, x1 + 1):
            t = 2
            if not flat:
                if x1 - x0 >= 1:
                    if x == x0:
                        t = 0 if x1 - x0 >= 2 else 1
                    elif x == x1:
                        t = 3
                    elif x == x0 + 1 and x1 - x0 >= 4:
                        t = 1
            self.put(x, y, m, t)

    def rows(self, y0, y1, half, m, cx=10, flat=False):
        """Rows y0..y1, half-width from half(t) where t goes 0..1 (float half allowed, off-centre ok)."""
        n = max(1, y1 - y0)
        for y in range(y0, y1 + 1):
            h = half((y - y0) / n)
            if isinstance(h, tuple):
                self.span(y, int(round(cx + h[0])), int(round(cx + h[1])), m, flat)
            elif h >= 0:
                self.span(y, int(round(cx - h)), int(round(cx + h - 1)), m, flat)

    def shaft(self, y0, y1, m, w=2, cx=10, spiral=None):
        for y in range(y0, y1 + 1):
            x0 = cx - w // 2
            self.span(y, x0, x0 + w - 1, m)
            if spiral and (y // 2) % 3 == 0:
                for x in range(x0, x0 + w):
                    self.put(x, y, spiral, 1 if x == x0 else 2)

    def band(self, y, m, w, cx=10):
        x0 = cx - w // 2
        self.span(y, x0, x0 + w - 1, m)

    def grip(self, y0, y1, m="leather", w=2, cx=10):
        for y in range(y0, y1 + 1):
            x0 = cx - w // 2
            for x in range(x0, x0 + w):
                self.put(x, y, m, 1 if (x + y) % 2 == 0 else 3)

    def gem(self, x, y, m):
        self.put(x, y, m, 1)
        self.put(x + 1, y, m, 2)
        self.put(x, y + 1, m, 2)
        self.put(x + 1, y + 1, m, 3)

    def image(self):
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        for (x, y), c in self.px.items():
            im.putpixel((x, y), c + (255,))
        # outline
        out = im.copy()
        for y in range(H):
            for x in range(W):
                if im.getpixel((x, y))[3]:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < W and 0 <= ny < H and im.getpixel((nx, ny))[3]:
                        out.putpixel((x, y), INK)
                        break
        return out.resize((W * SCALE, H * SCALE), Image.NEAREST)


def leaf(t, w=3.0):
    return max(0.5, w * math.sin(math.pi * min(1.0, t * 1.15)) ** 0.8) if t < 0.95 else 0.5


# ---------------------------------------------------------------- knight: lances
def lance(p, s):
    head = s.get("head", "steel")
    p.rows(1, 8, lambda t: 0.5 + t * 1.0, head)            # steel tip
    p.rows(9, 40, lambda t: 1.5 + t * 2.0, s["body"])     # tapering wooden cone
    if s.get("stripe"):
        for y in range(10, 40):
            if (y // 3) % 2 == 0:
                hw = 1.5 + (y - 9) / 31 * 2.0
                for x in range(int(round(10 - hw)), int(round(10 + hw))):
                    p.put(x, y, s["stripe"], 1 if x == int(round(10 - hw)) else 2)
    for y in s.get("rings", []):
        hw = 1.5 + (y - 9) / 31 * 2.0
        p.span(y, int(round(10 - hw)) - 1, int(round(10 + hw)), s.get("ring", "gold"))
    p.rows(41, 46, lambda t: 6.5 - t * 3.0, s.get("guard", "steel"))   # vamplate
    p.grip(47, 56, s.get("gripm", "leather"), 2)
    p.band(57, s.get("ring", "gold"), 4)
    p.rows(58, 61, lambda t: 1.5 - t * 1.0, s.get("butt", "steel"))
    if s.get("flag"):
        f = s["flag"]
        for i, y in enumerate(range(10, 20)):
            ln = 7 - abs(i - 4) // 2 if s.get("fork") is None else 7
            if s.get("fork") is not None and 4 <= i <= 5:
                ln = 3
            for x in range(12, 12 + ln):
                p.put(x, y, f, 1 if i < 2 else (3 if i > 7 else 2))
    if s.get("wings"):
        for i in range(10):
            y = 48 - i * 2
            p.put(1 + i // 3, y, "steel", 1)
            p.put(1 + i // 3, y + 1, s["wings"], 2)
            p.put(2 + i // 3, y + 1, s["wings"], 3)
    if s.get("hook"):
        for i in range(4):
            p.put(12 + i, 12 - i, "steel", 1)
    if s.get("gem"):
        p.gem(9, 43, s["gem"])
    if s.get("tassel"):
        for y in range(9, 15):
            p.put(7, y, s["tassel"], 2)
            p.put(6, y + 1, s["tassel"], 3)


# ---------------------------------------------------------------- spears
def spear(p, s):
    kind = s["kind"]
    sh = s.get("shaft", "wood")
    top = 16
    if kind == "leaf":
        p.rows(1, 16, lambda t: leaf(t, 3.0), s.get("head", "steel"))
        p.shaft(16, 62, sh, 2)
    elif kind == "broad":
        p.rows(1, 22, lambda t: leaf(t, 4.6), s.get("head", "steel"))
        for y in range(4, 20):
            p.put(10, y, s.get("head", "steel"), 3)
        top = 22
        p.shaft(22, 62, sh, 2)
    elif kind == "partisan":
        p.rows(1, 14, lambda t: leaf(t, 2.5), "steel")
        p.rows(13, 18, lambda t: 5.5 - t * 3.0, s.get("head", "steel"))
        p.shaft(18, 62, sh, 2)
    elif kind == "halberd":
        p.rows(1, 9, lambda t: 0.5 + t * 0.6, "steel")
        p.rows(8, 22, lambda t: (-8 + 2 * math.sin(t * math.pi), -1), "steel")
        p.rows(11, 15, lambda t: (1, 4 - t * 2), "iron")
        p.shaft(9, 62, sh, 2)
        top = 22
    elif kind == "crescent":
        p.rows(2, 26, lambda t: (-1, 1 + 6 * math.sin(math.pi * t) ** 0.7 - (2 if t < 0.15 else 0)), s.get("head", "steel"))
        p.rows(1, 4, lambda t: 0.5 + t, "steel")
        p.put(4, 22, "gold", 1)
        p.shaft(26, 62, sh, 2)
        top = 26
    elif kind == "trident":
        for cx in (5, 10, 15):
            p.rows(1 if cx == 10 else 3, 13, lambda t: 0.5 + (t < 0.2) * 0.6, s.get("head", "steel"), cx=cx + (0 if cx == 10 else 0))
        p.rows(13, 16, lambda t: 5.5 - t * 1.5, s.get("head", "steel"))
        p.shaft(16, 62, sh, 2)
    elif kind == "obsidian":
        p.rows(1, 30, lambda t: 2.5 if t > 0.08 else 1.5, sh)
        for y in range(4, 29, 3):
            for x, tn in ((6, 1), (5, 0), (13, 2), (14, 3)):
                p.put(x, y, "obsidian", tn)
                p.put(x, y + 1, "obsidian", min(3, tn + 1))
        p.shaft(30, 62, sh, 2)
        top = 30
    elif kind == "long":
        p.rows(1, 24, lambda t: leaf(t, 3.0) * (0.8 if t > 0.5 else 1.0), s.get("head", "steel"))
        for y in range(3, 22):
            p.put(10, y, s.get("head", "steel"), 1)
        p.shaft(24, 62, sh, 2)
        top = 24
    p.band(top, s.get("ring", "bronze"), 4)
    p.band(top + 1, s.get("ring", "bronze"), 3)
    if s.get("tassel"):
        for y in range(top + 2, top + 9):
            p.put(12, y, s["tassel"], 2 if y % 2 else 1)
            p.put(13, y + 1, s["tassel"], 3)
    if s.get("wrap"):
        p.grip(40, 50, s["wrap"], 2)
    if s.get("butt"):
        p.rows(58, 63, lambda t: 1.5 - t, s["butt"])
    if s.get("gem"):
        p.gem(9, top - 4, s["gem"])
    if s.get("hide"):
        p.rows(34, 52, lambda t: (-6, -1), s["hide"], flat=False)
        for y in range(35, 52, 3):
            p.put(-3 + 10, y, "#f0e8d8", 1)


# ---------------------------------------------------------------- shooters: bows
def bow(p, s):
    kind = s["kind"]
    lim = s.get("limb", "wood")
    if kind in ("recurve", "long", "flight"):
        y0, y1 = (2, 61) if kind != "flight" else (8, 55)
        depth = {"recurve": 7, "long": 5, "flight": 8}[kind]
        sx = 15
        tipx = [None, None]
        for y in range(y0, y1 + 1):
            t = (y - y0) / (y1 - y0)
            x = sx - 2 - depth * math.sin(math.pi * t)
            if kind != "long":
                e = min(t, 1 - t)
                if e < 0.12:
                    x += (0.12 - e) * 30
            xi = int(round(x))
            w = 3 if abs(t - 0.5) < 0.3 else 2
            p.span(y, xi, xi + w - 1, lim)
            if y == y0:
                tipx[0] = xi
            if y == y1:
                tipx[1] = xi
        # string
        for y in range(y0 + 1, y1):
            p.px[(sx, y)] = (230, 226, 210)
        # grip
        mid = (y0 + y1) // 2
        gx = int(round(sx - 2 - depth))
        p.grip(mid - 3, mid + 3, s.get("gripm", "leather"), 3, cx=gx + 1)
        for tip in (y0, y1):
            p.put(tipx[0 if tip == y0 else 1], tip, s.get("tip", "bone"), 1)
            p.put(tipx[0 if tip == y0 else 1] + 1, tip, s.get("tip", "bone"), 2)
        if s.get("bands"):
            for y in (y0 + 12, y1 - 12):
                t = (y - y0) / (y1 - y0)
                x = int(round(sx - 2 - depth * math.sin(math.pi * t)))
                p.span(y, x, x + 1, s["bands"])
        if s.get("arrow"):
            for y in range(4, 60):
                p.px[(12, y)] = pal("wood")[1]
            p.rows(1, 5, lambda t: 0.5 + t, s["arrow"], cx=12)
            for y in range(54, 61):
                p.put(11, y, s.get("fletch", "#e04848"), 1)
                p.put(13, y, s.get("fletch", "#e04848"), 3)
    else:  # crossbows
        p.shaft(9, 60, s.get("stock", "wood"), 4)
        p.grip(44, 54, "leather", 4)
        # prod
        for x in range(1, 19):
            dy = int(round(((x - 9.5) / 9.5) ** 2 * 3))
            p.put(x, 10 + dy, s.get("prod", "steel"), 1)
            p.put(x, 11 + dy, s.get("prod", "steel"), 3)
        for x in range(2, 18):
            p.px[(x, 15 + int(abs(x - 9.5) < 5) * 0)] = (230, 226, 210)
        p.rows(5, 9, lambda t: 1.0, "steel")       # stirrup / foot loop
        p.rows(18, 24, lambda t: (-1, 1), s.get("trim", "gold"))
        p.put(13, 48, "steel", 2)
        p.put(13, 49, "steel", 3)
        if kind == "repeater":
            p.rows(17, 33, lambda t: (-4, 3), s.get("box", "dark"))
            for y in (19, 24, 29):
                p.span(y, 6, 13, s.get("trim", "gold"))
            p.rows(1, 4, lambda t: (-1, 0), "steel")
        if s.get("gem"):
            p.gem(9, 36, s["gem"])


# ---------------------------------------------------------------- armored: hammers, maces, axes
def hammer(p, s):
    kind = s["kind"]
    hm = s.get("handle", "dark")
    hd = s.get("head", "steel")
    top = 22
    if kind == "flanged":
        p.rows(5, 20, lambda t: 4.5 * math.sin(math.pi * (0.15 + t * 0.7)), hd)
        for y in range(6, 20):
            for x in (5, 10, 14):
                p.put(x, y, hd, 3 if x == 14 else 1)
        p.rows(2, 5, lambda t: 0.6 + t, s.get("trim", "gold"))
    elif kind == "warhammer":
        p.rows(1, 8, lambda t: 0.5 + t * 0.6, hd)
        p.rows(8, 16, lambda t: (-8, 7) if 0.2 < t < 0.8 else (-7, 6), hd)
        p.rows(9, 15, lambda t: (-9, -6), hd)
        p.rows(10, 14, lambda t: (6, 9 - abs(t - 0.5) * 4), hd)
        p.span(12, 2, 16, s.get("trim", "gold"))
        top = 17
    elif kind == "beak":
        p.rows(1, 9, lambda t: 0.5 + t * 0.6, hd)
        p.rows(9, 15, lambda t: (-6, 2), hd)
        for i in range(8):
            p.put(12 + i // 1 if i < 6 else 17, 10 + i, hd, 2 if i % 2 else 1)
            p.put(12 + i if i < 6 else 17, 11 + i, hd, 3)
        p.span(12, 4, 11, s.get("trim", "gold"))
        top = 16
    elif kind == "star":
        cx, cy, r = 10, 11, 5
        for y in range(cy - r, cy + r + 1):
            hw = math.sqrt(max(0, r * r - (y - cy) ** 2))
            p.span(y, int(round(cx - hw)), int(round(cx + hw)), hd)
        for a in range(8):
            ang = a * math.pi / 4
            for k in (6, 7):
                p.put(int(round(cx + math.cos(ang) * k)), int(round(cy + math.sin(ang) * k)), "steel", 1)
        top = 18
    elif kind == "axe":
        p.rows(3, 24, lambda t: (-8 + 3 * t + (2 if t > 0.75 else 0), 1), hd)
        for y in range(3, 25):
            p.put(int(round(10 - 8 + 3 * (y - 3) / 21)), y, "steel", 0)
        p.rows(1, 3, lambda t: 0.8, hd)
        top = 25
    elif kind == "gada":
        cx, cy, r = 10, 12, 7
        for y in range(cy - r, cy + r + 1):
            hw = math.sqrt(max(0, r * r - (y - cy) ** 2)) * (0.9 if y > cy else 1.0)
            p.span(y, int(round(cx - hw)), int(round(cx + hw)) - 1, hd)
        for y in range(cy - r + 2, cy + r - 1, 2):
            p.put(cx, y, s.get("trim", "#e04848"), 2)
        p.rows(1, 5, lambda t: 0.6 + t * 0.5, hd)
        top = 20
    elif kind == "club":
        p.rows(2, 44, lambda t: 2.5 + t * -0.8 + (0.6 if t < 0.1 else 0), hd)
        for y in range(5, 42, 4):
            p.put(7 + (y // 4) % 2, y, "steel", 1)
            p.put(11 + (y // 4) % 2, y + 2, "steel", 2)
        p.band(44, s.get("trim", "iron"), 5)
        top = 45
    elif kind == "lion":
        p.rows(4, 20, lambda t: 5.0 * math.sin(math.pi * (0.1 + t * 0.8)) ** 0.6, hd)
        for y in range(6, 19, 3):
            p.span(y, 6, 13, s.get("trim", "gold"), flat=True)
        p.put(8, 9, "#1a1420", 2)
        p.put(11, 9, "#1a1420", 2)
        p.rows(1, 4, lambda t: 0.8 + t * 0.5, s.get("trim", "gold"))
        top = 21
    if kind != "club":
        p.shaft(top, 60, hm, 2)
        p.grip(46, 58, s.get("gripm", "leather"), 2)
        p.band(top, s.get("trim", "gold"), 4)
    else:
        p.grip(46, 58, s.get("gripm", "leather"), 2)
        p.shaft(45, 45, hm, 2)
    p.rows(59, 62, lambda t: 1.5, s.get("trim", "gold"))
    if s.get("gem"):
        p.gem(9, 60, s["gem"])
    if s.get("spark"):
        for (x, y) in ((3, 4), (16, 6), (2, 18), (17, 20)):
            p.put(x, y, s["spark"], 0)


# ---------------------------------------------------------------- the list (ids match Data.ARMORY)
ART = {
    # knight
    "hussar": (lance, {"body": "#e8443a", "stripe": "#f4f0e8", "rings": [20, 32], "flag": "#e8443a", "fork": 1, "tassel": "#f4f0e8", "gem": "#f2c14e"}),
    "kontos": (lance, {"body": "iron", "head": "steel", "rings": [16, 26, 36], "ring": "steel", "guard": "iron", "flag": "#6a7aa8"}),
    "mamluk": (lance, {"body": "#f2c14e", "stripe": "#c84a2a", "rings": [22, 34], "flag": "#f2c14e", "gem": "#e04848"}),
    "rajput": (lance, {"body": "#ff9a3a", "rings": [14, 24, 34], "ring": "gold", "tassel": "#e04848", "gem": "#5b8cff"}),
    "tourney": (lance, {"body": "#3a6ae8", "stripe": "#f2c14e", "rings": [], "flag": "#3a6ae8", "guard": "gold"}),
    "jineta": (lance, {"body": "dark", "head": "steel", "rings": [18, 28], "ring": "#5fd1c4", "flag": "#5fd1c4", "fork": 1}),
    "novgorod": (lance, {"body": "ice", "head": "ice", "rings": [20, 34], "ring": "steel", "flag": "#8fd3ff", "guard": "ice"}),
    "seljuk": (lance, {"body": "#c8a24a", "stripe": "#3a6a5a", "rings": [24], "hook": True, "flag": "#3a6a5a", "gem": "#4fb38a"}),
    # spears
    "dory": (spear, {"kind": "leaf", "head": "bronze", "ring": "bronze", "butt": "bronze", "wrap": "#d33a2c"}),
    "iklwa": (spear, {"kind": "broad", "head": "steel", "ring": "#c8a24a", "shaft": "dark", "wrap": "#a0643a", "butt": "iron"}),
    "yari": (spear, {"kind": "long", "head": "steel", "ring": "gold", "shaft": "#3a2a2a", "wrap": "#e04848"}),
    "guandao": (spear, {"kind": "crescent", "head": "steel", "ring": "gold", "shaft": "#3fa36a", "tassel": "#e04848"}),
    "swiss": (spear, {"kind": "halberd", "ring": "iron", "shaft": "wood", "wrap": "#e8443a"}),
    "tepoz": (spear, {"kind": "obsidian", "shaft": "wood", "ring": "#3fa36a", "tassel": "#3fa36a"}),
    "trident": (spear, {"kind": "trident", "head": "#5b8cff", "ring": "gold", "shaft": "dark", "gem": "#8fd3ff"}),
    "aksum": (spear, {"kind": "partisan", "head": "gold", "ring": "gold", "shaft": "dark", "butt": "gold", "tassel": "#e04848"}),
    # shooters
    "hornbow": (bow, {"kind": "recurve", "limb": "#c8a24a", "tip": "bone", "bands": "#e04848"}),
    "yew": (bow, {"kind": "long", "limb": "wood", "tip": "bone", "arrow": "steel", "fletch": "#f4f0e8"}),
    "flight": (bow, {"kind": "flight", "limb": "#e04848", "tip": "gold", "bands": "gold"}),
    "zhuge": (bow, {"kind": "repeater", "stock": "#8a3a2a", "prod": "steel", "box": "#3fa36a", "trim": "gold"}),
    "arbalest": (bow, {"kind": "crossbow", "stock": "dark", "prod": "iron", "trim": "steel", "gem": "#e04848"}),
    "gorytos": (bow, {"kind": "recurve", "limb": "#d2a050", "tip": "gold", "bands": "#ff7444", "arrow": "#ff7444", "fletch": "#ffd24a"}),
    "frostwind": (bow, {"kind": "long", "limb": "ice", "tip": "steel", "bands": "steel", "arrow": "ice", "fletch": "#8fd3ff"}),
    "starbow": (bow, {"kind": "recurve", "limb": "#3a4ab0", "tip": "gold", "bands": "gold", "arrow": "#8fd3ff", "fletch": "#5b8cff"}),
    # armored
    "shishpar": (hammer, {"kind": "flanged", "head": "#5fd1c4", "trim": "gold", "handle": "dark"}),
    "jarl": (hammer, {"kind": "warhammer", "head": "steel", "trim": "#8fd3ff", "handle": "dark", "spark": "#8fd3ff"}),
    "corbin": (hammer, {"kind": "beak", "head": "steel", "trim": "#3a6ae8", "handle": "dark", "gripm": "#3a6ae8"}),
    "bohemia": (hammer, {"kind": "star", "head": "iron", "trim": "steel", "handle": "wood"}),
    "dane": (hammer, {"kind": "axe", "head": "steel", "trim": "iron", "handle": "wood", "gripm": "leather"}),
    "gada": (hammer, {"kind": "gada", "head": "gold", "trim": "#e04848", "handle": "gold", "gripm": "#e04848"}),
    "kanabo": (hammer, {"kind": "club", "head": "#4a3a3a", "trim": "iron", "handle": "#4a3a3a", "gripm": "#e04848"}),
    "lionmace": (hammer, {"kind": "lion", "head": "bronze", "trim": "gold", "handle": "dark", "gem": "#4fb38a"}),
}


def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art", "armory")
    os.makedirs(root, exist_ok=True)
    ims = []
    for wid, (fn, spec) in ART.items():
        p = Pic()
        fn(p, spec)
        im = p.image()
        im.save(os.path.join(root, wid + ".png"))
        ims.append(im)
    if len(sys.argv) > 1:
        cols = 8
        sheet = Image.new("RGBA", (cols * 66 + 6, ((len(ims) + cols - 1) // cols) * 200 + 6), (46, 50, 62, 255))
        for i, im in enumerate(ims):
            sheet.paste(im, (6 + (i % cols) * 66, 6 + (i // cols) * 200), im)
        sheet.save(sys.argv[1])
    print("drew %d weapons" % len(ims))


if __name__ == "__main__":
    main()
