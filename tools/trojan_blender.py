#!/usr/bin/env python3
"""The Trojan Horse map, built in Blender after Yahya's Gemini picture (Jan 1 2027).
  python3 tools/trojan_blender.py assets/3d/map/trojan          (needs: pip install bpy pillow)
Makes: field.glb (everything that stands still, cut in squares so the camera skips what it does
not see), door_blue/red.glb, cart.glb, wheel.glb, horse.glb, spear.glb, the ground picture, two
brush grains, and scripts/b3d/trojan_layout.gd (what blocks the feet, where the river runs).
field.glb is 23 MB, so only its packed twin field.scn (8 MB) is kept in the repository. After a run:
  godot --headless --import --path . ; cp .godot/imported/field.glb-*.scn assets/3d/map/trojan/field.scn
  rm assets/3d/map/trojan/field.glb*

Coordinates here are the game's: x east, y up, z south. to_blender() turns them.
Colour is painted on the corners: base colour, a light edge on every cut block, darker where the
light does not get in (rays against the whole map), so one material serves nearly everything."""
import bpy, math, os, sys
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

OUT = [a for a in sys.argv[1:] if a != "props"][-1]
HERE = os.path.dirname(os.path.abspath(__file__))
rng = np.random.default_rng(96)
TAU = math.tau

def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255
def mixc(a, b, k): return a + (b - a) * k
def smooth(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

STONE, STONE2, BRICK = rgb("ead6b2"), rgb("d9bf98"), rgb("c6a279")
MARBLE, MARBLE2 = rgb("e6d8bd"), rgb("cbb995")
WOOD, WOOD_D, WOOD_L = rgb("a08261"), rgb("7c654d"), rgb("b89a78")      # the grey-brown oak of his castle sheet
CARVED = rgb("b28351"), rgb("86603b"), rgb("cfa06a")                          # the horse and its cart: warmer, so that they stand out
IRON, GOLD, ROPE = rgb("4c4a50"), rgb("e9b544"), rgb("c9a26a")
TEAM = {-1: (rgb("3f7ccb"), rgb("2c5ea8"), rgb("6aa0e0")), 1: (rgb("cf4a35"), rgb("a63323"), rgb("e77858"))}

# ------------------------------------------------------------------ transforms
def T(x=0, y=0, z=0):
    m = np.eye(4); m[:3, 3] = (x, y, z); return m
def RY(a):
    c, s = math.cos(a), math.sin(a); m = np.eye(4); m[0, 0] = c; m[0, 2] = s; m[2, 0] = -s; m[2, 2] = c; return m
def RX(a):
    c, s = math.cos(a), math.sin(a); m = np.eye(4); m[1, 1] = c; m[1, 2] = -s; m[2, 1] = s; m[2, 2] = c; return m
def RZ(a):
    c, s = math.cos(a), math.sin(a); m = np.eye(4); m[0, 0] = c; m[0, 1] = -s; m[1, 0] = s; m[1, 1] = c; return m

class Shape:
    """Faces with a colour per corner. mat: "paint", "wood", "leaf"."""
    def __init__(s):
        s.v, s.f, s.c, s.uv, s.mat, s.sm = [], [], [], [], [], []; s.who = []; s.now = 255; s.nm = {}; s.open = set()      # nm: leaves that take the light of the whole head; open: leaves that stay light among leaves
        s.M = np.eye(4)
    def pts(s, p, M=None):
        p = np.asarray(p, float); A = s.M if M is None else s.M @ M
        i = len(s.v); s.v.extend((p @ A[:3, :3].T + A[:3, 3]).tolist()); return i
    def face(s, idx, col, mat="paint", sm=False, uv=None):
        s.f.append(tuple(idx)); s.who.append(s.now); s.mat.append(mat); s.sm.append(sm)
        col = np.asarray(col, float)
        s.c.append([col] * len(idx) if col.ndim == 1 else list(col))
        s.uv.append(uv or [(0, 0)] * len(idx))

    def box(s, size, M=np.eye(4), col=STONE, bevel=.05, mat="paint", jit=.05, edge=1.16, cell=0, bottom=False):
        """A cut block with a light bevel; cell > 0 cuts its faces in a grid (for the shade)."""
        sx, sy, sz = [q / 2 for q in size]
        col = np.clip(col * (1 + rng.uniform(-jit, jit)), 0, 1)
        b = min(bevel, sx * .6, sy * .6, sz * .6)
        lite = np.clip(col * edge + .02, 0, 1)
        longest = int(np.argmax(size))
        ax = [(0, 1, 2), (1, 2, 0), (2, 0, 1)]
        half = (sx, sy, sz)
        corner = {}
        P = []
        for a, u, v in ax:
            for sg in (-1, 1):
                for su in (-1, 1):
                    for sv in (-1, 1):
                        p = [0, 0, 0]; p[a] = sg * half[a]; p[u] = su * (half[u] - b); p[v] = sv * (half[v] - b)
                        corner[(a, sg, su, sv)] = len(P); P.append(p)
        i0 = s.pts(P, M)
        off = rng.random(2) * 3
        def uvof(p, a):
            if mat != "wood": return (0, 0)
            o = [k for k in range(3) if k != longest and k != a]
            w = p[o[0]] if o else 0
            if a == longest: w = p[(longest + 1) % 3]; l = p[(longest + 2) % 3]
            else: l = p[longest]
            return (w * .8 + off[0], l * .35 + off[1])
        for a, u, v in ax:
            for sg in (-1, 1):
                if a == 1 and sg < 0 and not bottom: continue
                q = [corner[(a, sg, x, y)] for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
                if sg < 0: q = q[::-1]
                nu = max(1, int(round(size[u] / cell))) if cell else 1
                nv = max(1, int(round(size[v] / cell))) if cell else 1
                if nu * nv == 1:
                    s.face([i0 + k for k in q], col, mat, uv=[uvof(P[k], a) for k in q])
                else:
                    A, B, C, D = [np.array(P[k], float) for k in q]
                    n1, n2 = (nu, nv) if sg > 0 else (nv, nu)
                    g = [(A * (1 - i / n1) + B * i / n1) * (1 - j / n2) + (D * (1 - i / n1) + C * i / n1) * j / n2 for j in range(n2 + 1) for i in range(n1 + 1)]
                    k0 = s.pts(g, M)
                    for j in range(n2):
                        for i in range(n1):
                            k = j * (n1 + 1) + i
                            r = [k, k + 1, k + n1 + 2, k + n1 + 1]
                            s.face([k0 + t for t in r], col * (1 + rng.uniform(-.018, .018)), mat, uv=[uvof(g[t], a) for t in r])
        if b < .004: return
        for a, u, v in ax:        # the 12 edges run along axis v
            for su in (-1, 1):
                for sg in (-1, 1):
                    if a == 1 and sg < 0 and not bottom or u == 1 and su < 0 and not bottom: continue
                    q = [corner[(a, sg, su, -1)], corner[(a, sg, su, 1)], corner[(u, su, 1, sg)], corner[(u, su, -1, sg)]]
                    if sg * su > 0: q = q[::-1]
                    s.face([i0 + k for k in q], lite, mat, uv=[uvof(P[k], a) for k in q])
        for x in (-1, 1):
            for y in (-1, 1):
                if y < 0 and not bottom: continue
                for z in (-1, 1):
                    q = [corner[(0, x, y, z)], corner[(1, y, z, x)], corner[(2, z, x, y)]]
                    if x * y * z < 0: q = q[::-1]
                    s.face([i0 + k for k in q], lite, mat)

    def beam(s, a, b, w, h=None, col=WOOD, mat="wood", bevel=.03, **k):
        """A squared timber from a to b."""
        a, b = np.array(a, float), np.array(b, float); d = b - a; L = np.linalg.norm(d); d /= L
        up = np.array([0, 1, 0.]) if abs(d[1]) < .95 else np.array([1., 0, 0])
        x = np.cross(up, d); x /= np.linalg.norm(x); y = np.cross(d, x)
        M = np.eye(4); M[:3, 0], M[:3, 1], M[:3, 2], M[:3, 3] = x, y, d, (a + b) / 2
        s.box((w, h or w, L), M, col, bevel, mat, bottom=True, **k)

    def tube(s, rings, n=10, col=WOOD, mat="paint", sm=True, caps=True, M=np.eye(4), flute=0, tip=None, jit=.03):
        """Skin through rings [centre, rx, ry]; ends closed."""
        col = np.clip(col * (1 + rng.uniform(-jit, jit)), 0, 1)
        C = [np.array(r[0], float) for r in rings]
        side0 = None; ids = []; acc = 0
        P = []
        for i, r in enumerate(rings):
            d = C[min(i + 1, len(C) - 1)] - C[max(i - 1, 0)]; d /= np.linalg.norm(d)
            ref = side0 if side0 is not None else (np.array([1., 0, 0]) if abs(d[0]) < .9 else np.array([0, 0, 1.]))
            side = ref - d * (ref @ d); side /= np.linalg.norm(side); side0 = side
            up = np.cross(d, side)
            for j in range(n):
                a = TAU * j / n; k = 1 - (flute if j % 2 else 0)
                P.append(C[i] + side * math.cos(a) * r[1] * k + up * math.sin(a) * r[2] * k)
        i0 = s.pts(P, M)
        for i in range(len(rings) - 1):
            L = np.linalg.norm(C[i + 1] - C[i])
            c0 = col if tip is None else mixc(col, tip, i / (len(rings) - 1)); c1 = col if tip is None else mixc(col, tip, (i + 1) / (len(rings) - 1))
            for j in range(n):
                j2 = (j + 1) % n; q = [i * n + j, i * n + j2, (i + 1) * n + j2, (i + 1) * n + j]
                s.face([i0 + k for k in q], np.array([c0, c0, c1, c1]), mat, sm,
                       [(j / n * 2, acc * .35), ((j + 1) / n * 2, acc * .35), ((j + 1) / n * 2, (acc + L) * .35), (j / n * 2, (acc + L) * .35)])
            acc += L
        if caps:
            s.face([i0 + j for j in range(n)][::-1], col, mat); s.face([i0 + (len(rings) - 1) * n + j for j in range(n)], col if tip is None else tip, mat)

    def drum(s, r0, r1, h, M=np.eye(4), n=12, col=MARBLE, flute=0, sm=True, mat="paint", lip=.05):
        """An upright round piece, its rims cut light."""
        s.tube([[(0, 0, 0), r0, r0], [(0, h - lip, 0), r1, r1], [(0, h, 0), r1 - lip, r1 - lip]], n, col, mat, sm, True, M, flute)

    def grid(s, fn, nu, nv, colfn, mat="paint", sm=True, M=np.eye(4)):
        P = [fn(i / nu, j / nv) for j in range(nv + 1) for i in range(nu + 1)]
        i0 = s.pts(P, M)
        for j in range(nv):
            for i in range(nu):
                k = j * (nu + 1) + i; q = [k, k + 1, k + nu + 2, k + nu + 1]
                s.face([i0 + t for t in q], np.array([colfn(P[t]) for t in q]), mat, sm)

# ------------------------------------------------------------------ noise
_P = np.random.default_rng(3).random((64, 64, 64))
def noise3(p):
    p = np.asarray(p, float); i = np.floor(p).astype(int); f = p - i; f = f * f * (3 - 2 * f); r = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) * (f[..., 2] if dz else 1 - f[..., 2])
                r = r + w * _P[(i[..., 0] + dx) % 64, (i[..., 1] + dy) % 64, (i[..., 2] + dz) % 64]
    return r

def ico(sub):
    t = (1 + 5 ** .5) / 2
    v = [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]
    v = [np.array(p, float) / np.linalg.norm(p) for p in v]
    f = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(sub):
        mid = {}; g = []
        def m(a, b):
            k = (min(a, b), max(a, b))
            if k not in mid:
                p = v[a] + v[b]; v.append(p / np.linalg.norm(p)); mid[k] = len(v) - 1
            return mid[k]
        for a, b, c in f:
            x, y, z = m(a, b), m(b, c), m(c, a); g += [(a, x, z), (b, y, x), (c, z, y), (x, y, z)]
        f = g
    return np.array(v), f
ICO = {k: ico(k) for k in (0, 1, 2)}

# ------------------------------------------------------------------ nature
def rock(s, x, z, r, tall=.8, col=rgb("d8b690"), y=0., cuts=9, mat="paint"):
    """A boulder: a ball cut by flat planes, light on top, dark below. mat: one of his stone sheets, which brings its own colour."""
    v, f = ICO[2]; p = v.copy()
    for _ in range(cuts):
        n = rng.normal(size=3); n[1] = abs(n[1]) * .7; n /= np.linalg.norm(n); d = rng.uniform(.58, .82)
        k = p @ n - d; p = p - np.where(k > 0, k, 0)[:, None] * n
    p = p * (r * rng.uniform(.95, 1.2), r * tall, r * rng.uniform(.8, 1)) @ RY(rng.random() * TAU)[:3, :3].T
    p += (x, y + r * tall * .35, z)
    i0 = s.pts(p); tint = rng.uniform(.93, 1.07)
    for a in f:
        q = p[list(a)]; n = np.cross(q[1] - q[0], q[2] - q[0]); n /= np.linalg.norm(n) + 1e-9
        c = mixc(rgb("ab8865"), col, smooth(-.3, .55, n[1])); c = mixc(c, rgb("f2dab4"), smooth(.75, 1, n[1]) * .7)
        if mat != "paint": c = np.ones(3) * (.62 + .38 * smooth(-.4, .6, n[1])) * .96
        s.face([i0 + k for k in a], np.clip(c * tint, 0, 1), mat)

def round_light(s, i0, c, k=.75):
    """Every leaf since face i0 takes the light of the head round c it belongs to: a mass, not a heap of splinters."""
    c = np.array(c, float)
    for i in range(i0, len(s.f)):
        if s.mat[i] != "leaf": continue
        p = np.array([s.v[q] for q in s.f[i]]); d = p - c; d[:, 1] += .25; d /= np.linalg.norm(d, axis=1)[:, None] + 1e-9; n = np.cross(p[1] - p[0], p[2] - p[0]); n /= np.linalg.norm(n) + 1e-9
        if n @ d.mean(0) < 0: n = -n
        d = d * k + n * (1 - k); s.nm[i] = d / np.linalg.norm(d, axis=1)[:, None]

def olive(s, x, z, k=1.0, seed=0, fine=True):
    f0 = len(s.f)
    g = np.random.default_rng(seed); A = T(x, 0, z) @ RY(g.random() * TAU)
    bark, bark2 = rgb("7f5c3e"), rgb("96734f")
    h = 2.5 * k
    bend = g.uniform(-.35, .35, 2)
    top = np.array([bend[0], h, bend[1]])
    s.tube([[(0, -.1, 0), .55 * k, .5 * k], [(.03, .35 * k, 0), .34 * k, .3 * k], [(bend[0] * .2 + .12, 1.1 * k, bend[1] * .2), .26 * k, .24 * k], [(bend[0] * .7 - .06, 1.9 * k, bend[1] * .7), .23 * k, .22 * k], [top, .16 * k, .16 * k]], 7, bark, tip=bark2, M=A)
    for i in range(4):          # roots
        a = TAU * i / 4 + g.random(); s.tube([[(math.cos(a) * .25 * k, .3 * k, math.sin(a) * .25 * k), .16 * k, .16 * k], [(math.cos(a) * .85 * k, -.05, math.sin(a) * .85 * k), .05, .05]], 5, bark, M=A)
    balls = [(top + (0, .8 * k, 0), 1.15 * k)]
    for i in range(6):
        a = TAU * (i + g.uniform(-.25, .25)) / 6; r = g.uniform(1.05, 1.4) * k
        c = top + np.array([math.cos(a) * r, g.uniform(.1, .6) * k, math.sin(a) * r]); balls.append((c, g.uniform(.72, .95) * k))
        s.tube([[top * (.8, .72, .8), .13 * k, .13 * k], [mixc(top, c, .6), .07 * k, .07 * k]], 5, bark2, M=A)
    balls.append((top + (g.uniform(-.5, .5) * k, 1.45 * k, g.uniform(-.5, .5) * k), .8 * k))
    dark, mid, lite = rgb("4a7434"), rgb("7fae45"), rgb("d0de6c")
    hue = np.array([g.uniform(.92, 1.12), g.uniform(.95, 1.05), g.uniform(.85, 1.1)])      # no two trees of one green
    dark, mid, lite = dark * hue, mid * hue, lite * hue
    yc = h + .7 * k
    def tone(y, cy): t = smooth(-1.3 * k, 1.7 * k, y - yc + .8 * (y - cy)); return mixc(mixc(dark, mid, min(1, t * 1.7)), lite, max(0, t - .5) * 1.7)
    for bi, (c, r) in enumerate(balls):
        v, f = ICO[1 if fine else 0]
        p = v * (1 + .28 * (noise3(v * 2.3 + bi * 7.1 + seed) - .5))[:, None] * r * (1, .82, 1) * (.88 if fine else 1) + c
        i0 = s.pts(p, A); deep = .60 if fine else 1.
        for a in f: s.face([i0 + t for t in a], np.clip(np.array([tone(w[1], c[1]) * deep for w in p[list(a)]]) * g.uniform(.95, 1.05) * (np.array([.8, 1.12, .7]) if fine else 1), 0, 1), "leaf", True); s.open.add(len(s.f) - 1)
        if not fine:            # far off: a few flat tufts break the round edge
            for _ in range(9):
                d = g.normal(size=3); d[1] = d[1] * .8 + .25; d /= np.linalg.norm(d)
                o = c + d * r * (1, .82, 1) * .96; u = np.cross(d, g.normal(size=3)); u /= np.linalg.norm(u); w = np.cross(d, u); L = g.uniform(.17, .32) * k
                i1 = s.pts([o - u * L * .6 - d * .06, o + d * L * .55 - w * L * .5, o + u * L * .9 + d * L * .6, o + d * L * .4 + w * L * .5], A)
                s.face([i1, i1 + 1, i1 + 2, i1 + 3], np.clip(tone(o[1], c[1]) * g.uniform(.82, 1.14), 0, 1), "leaf", True)
            continue
        # near: real leaves (Yahya, Jan 2 2027: "design the leaves again"). Sprays of folded leaves that lie over each
        # other like tiles, each spray looking outward, the light ones on top
        n = int(64 * r / k)
        for j in range(n):
            y = 1 - 1.75 * (j + .5) / n; q = math.sqrt(max(0, 1 - y * y)); a = j * 2.39996 + bi
            d = np.array([math.cos(a) * q, y, math.sin(a) * q]) + g.normal(size=3) * .12; d /= np.linalg.norm(d); o = c + d * r * (1, .82, 1) * .86
            if any(np.linalg.norm((o - c2) / (1, .82, 1)) < r2 * .84 for c2, r2 in balls if c2 is not c): continue
            e = np.cross(d, (0, 1, 0)) + g.normal(size=3) * .05; e /= np.linalg.norm(e); fall = np.cross(e, d); fall = fall if fall[1] < 0 else -fall
            for m in range(3):
                t = (m - 1) * 2.1 + g.uniform(-.6, .6) + j; way = d * .80 + (fall * math.cos(t) + e * math.sin(t)) * .62 + np.array([0, .10, 0])
                L = g.uniform(.27, .42) * k; W = L * .33; way /= np.linalg.norm(way); w = np.cross(way, d); w /= np.linalg.norm(w); up = np.cross(w, way); up = up if up @ d > 0 else -up
                col = tone(o[1] + .1 * k, c[1]) * g.uniform(.84, 1.16)
                i1 = s.pts([o, o + way * L * .48 + w * W - up * W * .35, o + way * L - up * L * .10, o + way * L * .48 - w * W - up * W * .35], A)
                s.face([i1, i1 + 1, i1 + 2], np.array([col * .72, col * 1.02, col * 1.16]).clip(0, 1), "leaf", True); s.face([i1, i1 + 2, i1 + 3], np.array([col * .72, col * 1.16, col * .88]).clip(0, 1), "leaf", True); s.open.update((len(s.f) - 1, len(s.f) - 2))
    round_light(s, f0, (s.M @ A @ [*(top * (1, .9, 1)), 1])[:3])

def cypress(s, x, z, h=8.5, seed=0, fine=True):
    f0 = len(s.f)
    g = np.random.default_rng(seed); s.tube([[(x, -.1, z), .24, .24], [(x, 1.2, z), .18, .18]], 6, rgb("7a5639"))
    dark, mid, lite = rgb("3c6636"), rgb("5a8a42"), rgb("a3bd5a")
    n, m = 11, 9; P = []
    for j in range(m + 1):
        t = j / m; r = 1.05 * math.sin(math.pi * min(1, .12 + t * .9) ** .75) * (1 - t * .35) * h / 8.5 if j < m else .02
        for i in range(n):
            a = TAU * i / n + t * 1.6; k = 1 + .32 * (noise3(np.array([math.cos(a) * 2 + seed, t * 9, math.sin(a) * 2])) - .5) + (.1 if (i + j) % 2 else -.06)
            P.append((x + math.cos(a) * r * k, .7 + t * (h - .7), z + math.sin(a) * r * k))
    i0 = s.pts(P)
    for j in range(m):
        for i in range(n):
            i2 = (i + 1) % n; q = [j * n + i, (j + 1) * n + i, (j + 1) * n + i2, j * n + i2]
            t = j / m; s.face([i0 + k for k in q], np.clip(mixc(mixc(dark, mid, t), lite, .28 if (i + j) % 2 else 0) * g.uniform(.94, 1.06) * (.72 if fine else 1), 0, 1), "leaf", True)
    if not fine: return
    N = int(34 * h)            # flames of scales that climb close to it, each over the one below
    for q in range(N):
        t = .02 + .95 * (q + .5) / N; a = q * 2.39996; r = (1.05 * math.sin(math.pi * min(1, .12 + t * .9) ** .75) * (1 - t * .35)) * h / 8.5 * g.uniform(.93, 1.08)
        d = np.array([math.cos(a), 0, math.sin(a)]); e = np.array([-d[2], 0, d[0]]); o = np.array([x, .7 + t * (h - .7), z]) + d * r; L = g.uniform(.5, .85) * h / 8.5; W = L * .2
        way = np.array([0, 1., 0]) + d * g.uniform(.12, .42) - d * (.5 * max(0, t - .55)) + e * g.uniform(-.22, .22); way /= np.linalg.norm(way); col = mixc(mixc(dark, mid, .25 + .75 * t), lite, g.random() ** 2 * .75) * g.uniform(.9, 1.12)
        i1 = s.pts([o - way * L * .25, o + way * L * .35 + e * W - d * .05, o + way * L * .8 + d * .05, o + way * L * .35 - e * W - d * .05])
        s.face([i1, i1 + 1, i1 + 2], np.array([col * .7, col, col * 1.2]).clip(0, 1), "leaf", True); s.face([i1, i1 + 2, i1 + 3], np.array([col * .7, col * 1.2, col * .86]).clip(0, 1), "leaf", True); s.open.update((len(s.f) - 1, len(s.f) - 2))

def thicket(s, seed, bloom=False):
    """A bush a man can vanish in (Yahya, Jan 2 2027): some 3.8 m wide and 2.7 m high, dark inside, a coat of leaves over it."""
    g = np.random.default_rng(seed); dark, mid, lite = rgb("56753a"), rgb("86aa4c"), rgb("cfd978")
    if bloom: dark, mid, lite = rgb("4b7040"), rgb("74a255"), rgb("b9d184")
    tone = lambda y: mixc(mixc(dark, mid, min(1, smooth(.0, 1.7, y))), lite, smooth(1.3, 2.9, y) * .85)
    for i in range(7):          # stems that show low down
        a = TAU * i / 7 + g.uniform(-.3, .3); s.tube([[(math.cos(a) * .25, -.1, math.sin(a) * .25), .07, .07], [(math.cos(a) * .9, .9, math.sin(a) * .9), .05, .05], [(math.cos(a) * 1.15, 1.7, math.sin(a) * 1.15), .03, .03]], 5, rgb("6d4f35"))
    balls = [(np.array([0, 1.55, 0]), 1.12)]
    for i in range(6):
        a = TAU * (i + g.uniform(-.2, .2)) / 6; balls.append((np.array([math.cos(a) * 1.05, g.uniform(.72, .95), math.sin(a) * 1.05]), g.uniform(.78, .9)))
    for i in range(3):
        a = TAU * (i + g.uniform(-.2, .2)) / 3 + .5; balls.append((np.array([math.cos(a) * .62, g.uniform(1.75, 2.05), math.sin(a) * .62]), g.uniform(.62, .74)))
    v, f = ICO[1]
    for bi, (c, r) in enumerate(balls):
        p = v * (1 + .34 * (noise3(v * 2.4 + bi * 5.3 + seed) - .5))[:, None] * r * .93 + c; i0 = s.pts(p)
        for a in f: s.face([i0 + k for k in a], np.array([tone(p[k][1]) * (.7 + .2 * (p[k][1] > c[1])) for k in a]), "leaf", True, [(2, 0)] * 3)
    def leaf(o, d, L, col):
        """One folded leaf: two halves about its rib. Its u is its lot: the game takes leaves away by it (trojan_cover.gd)."""
        lot = [(g.random(), 0)] * 3
        d = d / np.linalg.norm(d); w = np.cross(d, g.normal(size=3)); w /= np.linalg.norm(w); up = np.cross(w, d); W = L * .3
        i1 = s.pts([o, o + d * L * .5 + w * W + up * W * .35, o + d * L, o + d * L * .5 - w * W + up * W * .35])
        s.face([i1, i1 + 1, i1 + 2], np.array([col * .8, col, col * 1.1]).clip(0, 1), "leaf", True, lot); s.face([i1, i1 + 2, i1 + 3], np.array([col * .8, col * 1.1, col * .94]).clip(0, 1), "leaf", True, lot)
    for c, r in balls:
        for _ in range(int(62 * r)):
            d = g.normal(size=3); d[1] = d[1] * .9 + .12; d /= np.linalg.norm(d); o = c + d * r * .9
            if o[1] < .05 or any(np.linalg.norm(o - c2) < r2 * .84 for c2, r2 in balls): continue
            if bloom and g.random() < .11 and o[1] > .8:       # five white petals
                e = np.cross(d, g.normal(size=3)); e /= np.linalg.norm(e); q = np.cross(d, e); o = o + d * .1
                for k in range(5):
                    a = TAU * k / 5; t = e * math.cos(a) + q * math.sin(a); n = e * -math.sin(a) + q * math.cos(a); i1 = s.pts([o, o + t * .1 + n * .05 + d * .03, o + t * .16 + d * .05, o + t * .1 - n * .05 + d * .03])
                    s.face([i1, i1 + 1, i1 + 2, i1 + 3], np.array([rgb("f0c95a")] + [rgb("fff6ea")] * 3), "leaf", True, [(a % 1, 0)] * 4)
                continue
            for _ in range(3): leaf(o, d + g.normal(size=3) * .62 + (0, .18, 0), g.uniform(.3, .5), tone(o[1]) * g.uniform(.86, 1.16))

# ------------------------------------------------------------------ ruins
PALE = np.array([.97, .96, .94])       # his sheets bring their own colour
def column(s, x, z, h, whole=False):
    A = T(x, 0, z) @ RY(rng.random())
    s.box((1.7, .34, 1.7), A @ T(0, .17, 0), PALE, .06, "marble"); s.drum(.72, .66, .26, A @ T(0, .34, 0), 14, PALE, mat="marble")
    y = .6; i = 0
    while y < h - .05:
        d = min(1.15 + rng.uniform(-.1, .2), h - y); r = .56 - .012 * i
        s.drum(r, r - .015, d, A @ T(rng.uniform(-.02, .02), y, 0) @ RY(rng.random()), 20, PALE * rng.uniform(.95, 1.03), .09, False, "marble", .035); y += d; i += 1
    if whole:
        s.drum(.56, .84, .34, A @ T(0, h, 0), 14, PALE, mat="marble"); s.box((1.8, .3, 1.8), A @ T(0, h + .48, 0), PALE, .05, "marble")
    else:       # a broken top
        rock(s, x + .1, z, .45, .5, PALE, h - .1, 6, "marble")

def fallen(s, x, z, yaw):
    A = T(x, .5, z) @ RY(yaw) @ RX(math.pi / 2)
    for i in range(3):
        s.drum(.53, .52, 1.15, A @ T(rng.uniform(-.04, .04), i * 1.3 - 1.7, rng.uniform(-.06, .06)) @ RY(rng.random()), 20, PALE * rng.uniform(.93, 1.03), .09, False, "marble", .035)

def wall(s, x, z, yaw, L, top=2.4, seed=0):
    """A broken wall of his ruin stones: courses one over the other, stepping down to both ends, pale blocks left on top."""
    g = np.random.default_rng(seed); A = T(x, 0, z) @ RY(yaw); y = 0; peak = g.uniform(-.25, .25) * L; lo, hi = -L / 2, L / 2
    while y < top and hi - lo > .7:
        s.box((hi - lo, .5, .86), A @ T((lo + hi) / 2, y + .25, 0), PALE, .04, "ruin", jit=.015, edge=1.06)
        y += .5; k = max(0, 1 - y / top) ** .8; a, b = peak + (-L / 2 - peak) * k + g.uniform(-.25, .25), peak + (L / 2 - peak) * k + g.uniform(-.25, .25)
        for u, v in ((lo, a), (b, hi)):       # what is left of the course above
            if v - u > .8 and g.random() < .75: q = g.uniform(.5, .75); s.box((q, g.uniform(.24, .36), .7), A @ T(g.uniform(u + q / 2, v - q / 2), y + .14, g.uniform(-.06, .06)) @ RY(g.uniform(-.25, .25)), PALE * .95, .06, "marble")
        lo, hi = max(lo, a), min(hi, b)
    for _ in range(int(L * .7)):
        a = g.uniform(-.6, .6) * L; b = g.choice([-1, 1]) * g.uniform(.8, 1.5); q = g.uniform(.25, .5)
        s.box((q * 1.4, q, q), A @ T(a, q * .4, b) @ RY(g.random() * 3) @ RZ(g.uniform(-.3, .3)), PALE * .92, .06, "marble")

def gateway(s, x, z, yaw):
    """Two columns with their beam, and one that lost its neighbours."""
    A = RY(yaw)
    for q in (-2.2, 2.2):
        p = A[:3, :3] @ np.array([q, 0, 0]); column(s, x + p[0], z + p[2], 5.0, True)
    B = T(x, 0, z) @ A
    s.box((3.3, .7, 1.25), B @ T(-1.35, 5.98, 0), PALE, .07, "marble"); s.box((3.0, .7, 1.25), B @ T(1.85, 5.98, 0), PALE, .07, "marble")
    s.box((3.9, .5, 1.5), B @ T(-.9, 6.58, 0) @ RZ(.02), PALE * .9, .07, "marble"); s.box((1.2, .5, 1.2), B @ T(1.9, 6.58, .1) @ RY(.2), PALE * .9, .07, "marble")

# ------------------------------------------------------------------ carpentry
def tower(s, x, z, d, TOP=5.0, R=2.9, RL=8.5, RW=1.3):
    """Archers' tower; its stairs run toward +x * d."""
    A = T(x, 0, z) @ (np.eye(4) if d > 0 else RY(math.pi)); s.M = A
    for a in (-1, 1):
        for b in (-1, 1):
            s.beam((a * 2.85, -.1, b * 2.85), (a * 2.5, TOP + 1.35, b * 2.5), .44, col=WOOD_D, bevel=.05)
            s.box((.62, .16, .62), T(a * 2.49, TOP + 1.42, b * 2.49), WOOD, .04, "wood")
    for a in (-1, 1):
        for y0, y1 in ((.5, 2.5), (2.7, 4.6)):
            r0, r1 = 2.85 - y0 * .055, 2.85 - y1 * .055
            s.beam((a * r0, y0, -r0), (a * r1, y1, r1), .2, .24, WOOD); s.beam((a * (r0 - .12), y0, r0), (a * (r1 - .12), y1, -r1), .2, .24, WOOD_L)
            s.beam((-r0, y0, a * r0), (r1, y1, a * r1), .2, .24, WOOD); s.beam((r0, y0, a * (r0 - .12)), (-r1, y1, a * (r1 - .12)), .2, .24, WOOD_L)
        s.beam((a * 2.72, 2.6, -2.8), (a * 2.72, 2.6, 2.8), .26, .3, WOOD_D); s.beam((-2.8, 2.6, a * 2.72), (2.8, 2.6, a * 2.72), .26, .3, WOOD_D)
        s.beam((a * 2.7, TOP - .42, -3.1), (a * 2.7, TOP - .42, 3.1), .3, .36, WOOD_D)
    n = 11
    for i in range(n):
        s.box((6.3 / n - .03, .2, 6.2), T(-3.15 + 6.3 * (i + .5) / n, TOP - .1, 0), mixc(WOOD, WOOD_L, rng.random()), .03, "wood", .08)
    def rail(a, b, n):        # upright boards between two posts, a cap on top
        a, b = np.array(a, float), np.array(b, float); L = np.linalg.norm(b - a); yaw = math.atan2(-(b - a)[2], (b - a)[0])
        for i in range(n):
            p = a + (b - a) * (i + .5) / n; h = 1.0 + rng.uniform(-.03, .05)
            s.box((L / n - .03, h, .13), T(p[0], TOP + h / 2, p[2]) @ RY(yaw), mixc(WOOD, WOOD_L, rng.random() * .8), .025, "wood", .1)
        s.beam(a + (0, TOP + 1.08, 0), b + (0, TOP + 1.08, 0), .3, .15, WOOD_D)
    rail((-R, 0, -R), (-R, 0, R), 10); rail((-R, 0, -R), (R, 0, -R), 10); rail((-R, 0, R), (R, 0, R), 10)
    rail((R, 0, -R), (R, 0, -RW - .15), 3); rail((R, 0, RW + .15), (R, 0, R), 3)
    n = 15
    for i in range(n):
        k = (i + .5) / n; s.box((RL / n + .12, .13, RW * 2 + .1), T(R + RL * k, TOP * (1 - k) - .06, 0), mixc(WOOD, WOOD_L, rng.random()), .03, "wood", .08)
    for b in (-1, 1):
        zb = b * (RW + .12)
        s.beam((R - .1, TOP - .25, zb), (R + RL + .1, -.2, zb), .2, .42, WOOD_D)
        for k in (.02, .34, .67, .98):
            px, py = R + RL * k, TOP * (1 - k); s.beam((px, py - .1, zb), (px, py + 1.05, zb), .17, col=WOOD_D)
        s.beam((R, TOP + 1.0, zb), (R + RL, 1.0, zb), .14, .16, WOOD_L)
    s.beam((R + RL * .5, 0, -RW), (R + RL * .5, 2.3, -RW), .24, col=WOOD_D); s.beam((R + RL * .5, 0, RW), (R + RL * .5, 2.3, RW), .24, col=WOOD_D)
    s.M = np.eye(4)

def bridge(s, x, z, yaw):
    A = T(x, 0, z) @ RY(yaw); s.M = A; n = 11; L = 11.
    for i in range(n):
        u = -L / 2 + L * (i + .5) / n; s.box((L / n - .05, .2, 7.7 + rng.uniform(-.15, .15)), T(u, .1 + .1 * math.cos(u / L * math.pi), 0) @ RY(rng.uniform(-.012, .012)), mixc(WOOD_D, WOOD * (.9, .93, .98), rng.random()), .04, "wood", .09, bottom=True)
    for b in (-1, 1):
        s.beam((-L / 2, -.16, b * 3.2), (L / 2, -.16, b * 3.2), .4, .4, WOOD_D)
        for u in (-5.2, 0, 5.2):
            s.tube([[(u, -1., b * 3.95), .22, .22], [(u, 1.15, b * 3.95), .2, .2], [(u, 1.22, b * 3.95), .14, .14]], 8, WOOD_D, "wood")
        pts = [(-5.2 + 10.4 * i / 8, 1.0 - .28 * math.sin(math.pi * ((i / 4) % 1 if i != 8 else 0)), b * 3.95) for i in range(9)]
        s.tube([[p, .06, .06] for p in pts], 5, ROPE)
    s.M = np.eye(4)

def rack(s, x, z):
    s.M = T(x, 0, z)
    for a in (-1.35, 1.35):
        s.beam((a, 0, -.55), (a, 1.5, .05), .16, col=WOOD_D); s.beam((a, 0, .55), (a, 1.5, -.05), .16, col=WOOD_D); s.beam((a, .32, -.5), (a, .32, .5), .12, col=WOOD_D)
    s.beam((-1.65, 1.38, 0), (1.65, 1.38, 0), .17, col=WOOD); s.beam((-1.6, .36, 0), (1.6, .36, 0), .26, .12, col=WOOD)
    s.M = np.eye(4)

def rune(s, x, z):
    """The round stone that gives strength: two low steps. The sign on it is laid by the game (TrojanMap._rune)."""
    s.M = T(x, 0, z); s.drum(3.42, 3.34, .05, n=40, col=PALE * .8, mat="carve", lip=.015); s.drum(3.2, 3.12, .1, n=40, col=PALE, mat="carve", lip=.03)
    s.M = np.eye(4)

SPRING = (9.9, 10.7)       # where each stream breaks out of the ground, and the way it runs
def cliff(s, M, size, planes, fate, moss=.45, ball=3):
    """One great piece of his split rock: a ball cut by flat planes, every edge chiselled light, moss at its foot."""
    g = np.random.default_rng(fate); v, f = ICO3 if ball == 3 else ICO[2]; p = v.copy() * np.array(size); hit = np.zeros(len(p))
    for n, d in planes:
        n = np.array(n, float); n /= np.linalg.norm(n); k = p @ n - d; p = p - np.where(k > 0, k, 0)[:, None] * n
    for n, d in planes:          # a corner that lies on two planes is an edge
        n = np.array(n, float); n /= np.linalg.norm(n); hit += np.abs(p @ n - d) < .05
    i0 = s.pts(p, M); W = np.array(s.v[i0:]); tone = g.uniform(.97, 1.03); side = 1 if np.linalg.det(M[:3, :3]) > 0 else -1
    for a in f:
        q = W[list(a)]; n = np.cross(q[1] - q[0], q[2] - q[0]); L = np.linalg.norm(n)
        if L < 1e-7: continue
        n *= side / L; c = np.ones(3) * (.86 + .12 * smooth(-.35, .6, n[1])) * tone; cs = []
        for k in a:
            y = W[k][1]; gr = smooth(moss + .22, moss - .22, y + .5 * (noise3(W[k] * 2.2 + 7) - .5)) * (.35 + .65 * (noise3(W[k] * 4 + 3) > .42))
            e = c * (1 + .34 * (hit[k] >= 2)); cs.append(np.clip(mixc(e, e * MOSS, gr), 0, 1))
        s.open.add(len(s.f)); s.face([i0 + k for k in a][::side], np.array(cs[::side]), "split")
ICO3 = ico(3); MOSS = np.array([.47, .60, .30])

def spring(s, m):
    """Yahya's spring (gemini/spring_design.jpg, Jan 2 2027): a boulder split by the water, its two halves leaning
    apart; a round pool in a ring of slabs thrown up on edge, more slabs lying round it, moss, reeds, and a gap where the water falls into the stream."""
    e = np.array([m * .77, .64]); w = np.array([-e[1], e[0]]) * m; at = lambda a, b: np.array([m * SPRING[0], SPRING[1]]) + e * a + w * b; g = np.random.default_rng(31); turn = math.atan2(-e[1], e[0])
    face = lambda a, b: np.array([[e[0], 0, w[0] * b, at(a, 0)[0]], [0, 1, 0, 0], [e[1], 0, w[1] * b, at(a, 0)[1]], [0, 0, 0, 1.]])       # x downstream, z away from the gap
    for b in (-1, 1):
        lean = RX(.20); TALL = 1.22
        def piece(c, size, planes, fate, moss=.45):
            M = face(0, b) @ T(*c) @ lean
            M = M @ np.diag((1, TALL, 1, 1.)); cliff(s, M, size, planes, fate, moss)
        piece((-.35, .75, 1.52), (1.25, 1.85, 1.2), [((.05, .03, -1), .86), ((.35, .8, -.1), 1.36), ((1, .25, .1), .98), ((.75, .45, .75), 1.02), ((-.2, .55, 1), 1.0), ((.3, -.15, 1), 1.02), ((-1, .3, .3), 1.06), ((.9, -.5, -.3), 1.0), ((.6, .75, .6), 1.24)], 5 + b)
        piece((-1.35, .78, 1.38), (1.0, 2.0, 1.05), [((.0, .06, -1), .68), ((-.35, .85, .1), 1.52), ((.25, .7, .75), 1.3), ((-1, .2, .1), .82), ((-.6, .3, .8), .92), ((.1, .1, 1), .9), ((1, .1, .2), .70), ((-.8, .2, -.7), .84)], 15 + b)
        piece((.52, .28, 1.78), (.62, .75, .7), [((.1, .0, -1), .5), ((.5, .9, 0), .62), ((1, .2, .2), .5), ((.2, .3, 1), .55), ((-.3, 1, .4), .64)], 25 + b, .5)
    R = 2.62; n = 15
    for k in range(n):       # the ring: slabs on edge, their inner side in the air
        q = .50 + (TAU - 1.0) * (k + .5) / n + g.uniform(-.03, .03); wet = smooth(1.25, .6, min(q, TAU - q)); o = e * math.cos(q) + w * math.sin(q); L = g.uniform(.98, 1.12); D = g.uniform(.78, .95); t = g.uniform(.30, .52) + .12 * (math.cos(q) < -.2)
        p = at(math.cos(q) * (R + D * .42), math.sin(q) * (R + D * .42)); M = T(p[0], .10 + math.sin(t) * D * .30 - .03 * wet, p[1]) @ RY(math.atan2(-o[1], o[0])) @ RZ(-t)
        col = np.ones(3) * g.uniform(.80, .95); col = mixc(col, col * MOSS, wet * .42)
        if k % 3 == 1:       # broken across
            h = g.uniform(-.12, .12)
            s.box((D, .26, L * (.5 + h) - .03), M @ T(0, 0, -L * (.25 - h / 2)) @ RY(.05), col, .06, "split"); s.box((D, .26, L * (.5 - h) - .03), M @ T(0, -.03, L * (.25 + h / 2)) @ RY(-.06) @ RZ(-.08), col * .97, .06, "split")
        else: s.box((D, .27, L), M @ RY(g.uniform(-.06, .06)), col, .065, "split")
        if g.random() < .40:          # moss hangs over its inner edge
            s.box((D * .22, .05, L * .62), M @ T(-D * .40, .125, 0) @ RY(.1), rgb("93a552") * g.uniform(.9, 1.1), .02, "split")
    for Ro, n, z in ((3.72, 17, .78), (4.58, 19, .7)):       # and those that lie flat round it, fewer the further out
        for k in range(n):
            q = k * TAU / n + g.uniform(-.06, .06)
            if min(q, TAU - q) < .62 or g.random() < (.12 if Ro < 4 else .38): continue
            r = Ro + g.uniform(-.1, .16); p = at(math.cos(q) * r, math.sin(q) * r); o = e * math.cos(q) + w * math.sin(q); L = z * g.uniform(.85, 1.3); D = z * g.uniform(.8, 1.05)
            M = T(p[0], .03, p[1]) @ RY(math.atan2(-o[1], o[0]) + g.uniform(-.16, .16)) @ RZ(g.uniform(-.07, .05)) @ RX(g.uniform(-.05, .05)); col = np.ones(3) * g.uniform(.80, .96)
            if k % 4 == 2: s.box((D * .55, .15, L), M @ T(-D * .24, 0, 0), col, .035, "split"); s.box((D * .42, .15, L * .9), M @ T(D * .29, -.02, .03) @ RY(.12), col, .035, "split")
            else: s.box((D, .16, L), M, col, .04, "split")
    for k in range(26):       # what it scattered
        q = g.uniform(.7, TAU - .7); r = g.uniform(3.3, 5.5); p = at(math.cos(q) * r, math.sin(q) * r); z = g.uniform(.09, .24); s.box((z * 1.4, z * .8, z), T(p[0], z * .25, p[1]) @ RY(g.random() * 6) @ RZ(g.uniform(-.4, .4)), np.ones(3) * g.uniform(.7, .92), z * .2, "split")
    def mossy(a, b, r, y, c=.5):
        p = at(a, b); M = T(p[0], y, p[1]) @ RY(g.random() * 6)
        cliff(s, M, (r, r * .72, r * .86), [(g.normal(size=3) * (1, .7, 1) + (0, .35, 0), r * g.uniform(.62, .8)) for _ in range(8)], int(g.integers(999)), c, 2)
    for a, b, r in ((.96, -1.34, .33), (1.82, .0, .30), (.72, 1.95, .27), (-.36, 1.85, .28)): mossy(a, b, r, .08, .30)          # in the pool, as in his picture
    for a, b, r in ((2.55, -1.25, .55), (2.62, 1.25, .58), (3.35, -1.75, .42), (3.5, 1.8, .46), (4.4, -2.5, .36), (4.9, 2.55, .42), (4.15, .55, .24)):       # where it falls into the stream
        mossy(a, b, r, -.12, .22); p = at(a, b); STONES.append((p[0], p[1], r * .8))
    for a, b in ((.35, -2.05), (.15, 2.1)):       # reeds
        for k in range(11):
            q = g.random() * TAU; r = g.uniform(.02, .2); p = at(a + math.cos(q) * r, b + math.sin(q) * r); h = g.uniform(.5, .95); d = np.array([math.cos(q), math.sin(q)]) * g.uniform(.12, .42)
            pts = [(p[0] + d[0] * u * u, .05 + h * (u - .22 * u * u), p[1] + d[1] * u * u) for u in (0, .35, .7, 1)]; s.tube([[c, r0, r0 * .35] for c, r0 in zip(pts, (.025, .03, .02, .004))], 4, rgb("5f8a3a") * g.uniform(.8, 1.15), "paint", caps=False, tip=rgb("a9b85a"))
        for k in range(3):
            p = at(a + g.uniform(-.14, .14), b + g.uniform(-.14, .14)); h = g.uniform(.85, 1.15); d = g.uniform(-.08, .08, 2); top = (p[0] + d[0], h, p[1] + d[1]); s.tube([[(p[0], .05, p[1]), .014, .014], [top, .011, .011]], 4, rgb("7f9a48"), "paint", caps=False)
            s.tube([[(top[0], h - .03, top[2]), .02, .02], [(top[0], h, top[2]), .042, .042], [(top[0], h + .2, top[2]), .042, .042], [(top[0], h + .23, top[2]), .012, .012], [(top[0], h + .33, top[2]), .006, .006]], 6, rgb("8a4f2a"), "paint")
    p = at(0, 0); BLOCKS.append((p[0], p[1], 3.15)); p = at(2.5, -1.2); BLOCKS.append((p[0], p[1], .5)); p = at(2.5, 1.2); BLOCKS.append((p[0], p[1], .5))

def ship(s, x, z, yaw, k=1.0):
    s.M = T(x, -.3, z) @ RY(yaw) @ np.diag([k, k, k, 1.]); N, M_ = 15, 5
    hull = lambda u, v: (lambda t, w: (t * 7.2, .1 + 2.0 * w + 2.0 * abs(t) ** 3.2 * (.35 + .65 * w), 0))(u * 2 - 1, abs(v * 2 - 1))
    def side(u, v):
        t = u * 2 - 1; w = v * 2 - 1; p = hull(u, v); wide = 1.9 * (1 - abs(t) ** 2.6) ** .7; return (p[0], p[1], wide * math.copysign(abs(w) ** .6, w))
    s.grid(lambda u, v: side(u, v), N, M_ * 2, lambda p: mixc(WOOD_D, WOOD, smooth(.2, 2.2, p[1])), "paint")
    s.grid(lambda u, v: side(1 - u, v), N, M_ * 2, lambda p: WOOD_D, "paint")
    for b in (-1, 1): s.tube([[side(i / 14, .5 + b * .5), .1, .1] for i in range(15)], 5, WOOD_L)
    s.tube([[(7.1, 4.0, 0), .2, .16], [(7.9, 5.4, 0), .16, .13], [(7.5, 6.1, 0), .2, .1]], 6, WOOD); s.tube([[(-7.1, 4.0, 0), .2, .16], [(-7.8, 5.6, 0), .15, .1], [(-7.0, 6.3, 0), .1, .08]], 6, WOOD)
    s.tube([[(0, .5, 0), .2, .2], [(0, 9.2, 0), .12, .12]], 7, WOOD_D); s.tube([[(.1, 8.5, -3.9), .09, .09], [(.1, 8.5, 3.9), .09, .09]], 6, WOOD_D)
    cl = rgb("f1e1c0")
    for f in (1, -1):
        s.grid(lambda u, v: (.25 + 1.3 * math.sin(math.pi * u) * math.sin(math.pi * (v * .85 + .1)), 8.4 - v * 5.2, (u - .5) * (7.6 - v * .6) * f), 8, 6, lambda p: cl * (.86 + .14 * (int((p[2] + 9) / .95) % 2)), "paint")
    for i in range(6):
        for b in (-1, 1): s.beam((-3.6 + i * 1.4, 1.9, b * 1.6), (-4.4 + i * 1.4, .1, b * 4.0), .09, .05, WOOD_L)
    s.M = np.eye(4)

# ------------------------------------------------------------------ castle
ROOF = {-1: (rgb("4a74b4"), rgb("345a94"), rgb("7499cf")), 1: (rgb("b5744b"), rgb("905637"), rgb("d39a6a"))}     # fired clay, and the blue of the west

TILE = {-1: "tile_blue", 1: "tile"}         # his sheet of roof tiles: four by four of them, one to each tile here

def slope(s, A, run, half, h, team, rows, taper=True, cw=.46):
    """Curved clay tiles in columns down one slope: from the ridge at (0, h) along +x to the eave at (run, 0), `half` wide
    to either side there; tapering to a point, or as wide at the ridge."""
    c, cd, cl = ROOF[team]; n = max(2, int(round(half * 2 / cw))); cw = half * 2 / n; wide = lambda t: half * t if taper else half
    for r in range(rows):
        t0, t1 = r / rows, (r + 1) / rows; x0, x1 = run * t0, run * t1; y0, y1 = h * (1 - t0), h * (1 - t1); w0, w1 = wide(t0), wide(t1)
        for i in range(n):
            z = -half + (i + .5) * cw
            if abs(z) - cw * .5 >= w1 - .02: continue
            cc = np.ones(3) * rng.uniform(.84, 1.0); P = []; tu, tv = int(rng.integers(4)) / 4, int(rng.integers(4)) / 4; zs = []
            for q, up in ((-.5, 0), (-.24, .11), (.24, .11), (.5, 0)): zs += [(np.clip(z + q * cw, -w, w) - z) / cw for w in (w0, w1)]; P += [(x0, y0 + up, np.clip(z + q * cw, -w0, w0)), (x1, y1 + up + .07, np.clip(z + q * cw, -w1, w1))]
            i0 = s.pts(P, A); lo, hi = cc * .8, cc; U = [(tu + (.5 + zs[k]) * .25, tv + (k % 2) * .25) for k in range(8)]
            for j, (u, v) in enumerate(((lo, hi), (hi, hi), (hi, lo))): s.face([i0 + j * 2, i0 + j * 2 + 2, i0 + j * 2 + 3, i0 + j * 2 + 1], np.array([u * .9, v * .9, v, u]), TILE[team], uv=[U[k] for k in (j * 2, j * 2 + 2, j * 2 + 3, j * 2 + 1)])
            s.face([i0 + 1, i0 + 3, i0 + 5, i0 + 7], mixc(cd, c, .3) * .62)
    P = [(run * .99, -.05, half * .99), (run * .99, -.05, -half * .99), (0, h - .06, 0)] if taper else [(run * .99, -.05, half * .99), (run * .99, -.05, -half * .99), (0, h - .06, -half), (0, h - .06, half)]
    i0 = s.pts(P, A); q = list(range(i0, i0 + len(P))); w = half      # boards under the tiles, seen from above and from below
    s.face(q, cd * .45); i0 = s.pts(np.array(P) - (0, .03, 0), A); q = list(range(i0, i0 + len(P)))      # two skins: Blender drops a second face on the same corners
    s.face(q[::-1], WOOD_D * .8, "wood", uv=[(w, 0), (0, 0), (w, 2), (0, 2)][:3] if taper else [(w, 0), (0, 0), (0, 2), (w, 2)])

def hips(s, M, corners, h, team, r=.13):
    """Round caps where two slopes meet, and the iron point on top."""
    cd = ROOF[team][1]
    for x, z in corners:
        for j in range(6): a, b = j / 6, (j + 1) / 6; s.tube([[(x * a, h * (1 - a) + .12, z * a), r * .8, r * .8], [(x * b, h * (1 - b) + .16, z * b), r, r]], 6, cd * (.9 + .25 * rng.random()), M=M, caps=False)
    s.tube([[(0, h, 0), .26, .26], [(0, h + .2, 0), .2, .2], [(0, h + .3, 0), .1, .1], [(0, h + .8, 0), .02, .02]], 8, IRON * 1.3, M=M)

def roof(s, M, w, d, h, team, rows=7, gable=False):
    """A pyramid of tiles, or two slopes with a ridge along z."""
    over = .4; w += over * 2; d += over * 2
    for k, run, span in (((0, w, d), (1, d, w), (2, w, d), (3, d, w)) if not gable else ((0, w, d), (2, w, d))): slope(s, M @ RY(k * math.pi / 2), run / 2, span / 2, h, team, rows, not gable)
    if gable:
        s.beam((M @ [0, h + .08, -d / 2, 1])[:3], (M @ [0, h + .08, d / 2, 1])[:3], .34, .26, ROOF[team][1], "paint")
        for b in (-1, 1):       # the stone under the slopes
            P = [(-w / 2 + over, 0, b * (d / 2 - over)), (w / 2 - over, 0, b * (d / 2 - over)), (0, h * .96, b * (d / 2 - over))]
            i0 = s.pts(P, M); s.face([i0, i0 + 1, i0 + 2][::b], STONE)
    else: hips(s, M, [(a * w / 2, b * d / 2) for a in (-1, 1) for b in (-1, 1)], h, team)

def cone(s, M, r, h, team, rows=8):
    """The eight-sided roof of a gate tower, its rafters showing under the eave."""
    half = r * math.tan(math.pi / 8)
    for k in range(8):
        A = M @ RY(k * math.pi / 4); slope(s, A, r, half, h, team, rows, cw=.4)
        for z in (-.8, 0, .8): s.beam((A @ [r * .62, h * .38 - .13, z * .5, 1])[:3], (A @ [r * .97, h * .03 - .13, z, 1])[:3], .14, .16, WOOD)
    hips(s, M, [(math.cos(a) * r / math.cos(math.pi / 8), math.sin(a) * r / math.cos(math.pi / 8)) for a in [(i + .5) * math.pi / 4 for i in range(8)]], h, team, .11)

def quoins(s, M, w, d, y0, y1, step=.62):
    """Cut stones up the four corners of a plastered tower, long and short by turns."""
    n = int((y1 - y0) / step)
    for a in (-1, 1):
        for b in (-1, 1):
            for i in range(n):
                l, m = (1.0, .62) if (i + (a * b > 0)) % 2 else (.62, 1.0); s.box((l, step - .05, m), M @ T(a * (w / 2 - l / 2 + .07), y0 + (i + .5) * step, b * (d / 2 - m / 2 + .07)), mixc(rgb("efd9b2"), rgb("d3b68a"), rng.random()), 0, jit=.04, bottom=True)

def bricks(s, M, w, h, n, y0=.4):
    """A few stones that show through the plaster, on the face that looks to local -x."""
    for _ in range(n):
        u, v = rng.uniform(-w / 2 + .5, w / 2 - .5), rng.uniform(y0, h - .4); a = rng.uniform(.5, 1.0)
        for i in range(int(rng.integers(1, 4))):
            s.box((.1, .34, a), M @ T(-.02, v + (i % 2) * .38, u + (i // 2) * (a + .05) + (i % 2) * .3), mixc(STONE2, BRICK, rng.random() * .8), .03, jit=.06)

def window(s, M, w=.6, h=1.3):
    s.box((.16, h, w), M @ T(-.02, 0, 0), rgb("3a2a22"), .02)
    for i in range(7):
        a = math.pi * i / 6; s.box((.3, .3, .26), M @ T(-.06, h / 2 + math.sin(a) * w * .5, math.cos(a) * (w * .5 + .12)) @ RX(-a), STONE2, .04)
    s.box((.1, .5, w), M @ T(-.03, h / 2, 0), rgb("3a2a22"), .1); s.box((.4, .2, w + .5), M @ T(-.1, -h / 2 - .08, 0), STONE2, .04)

def crown(s, a, b, y, team, band=True):
    """Merlons along a wall's top from a to b (flat points)."""
    a, b = np.array(a, float), np.array(b, float); L = np.linalg.norm(b - a); yaw = math.atan2(-(b - a)[1], (b - a)[0]); n = max(1, int(round(L / 1.7)))
    m = (a + b) / 2
    s.box((L + .5, .42, 1.5), T(m[0], y + .1, m[1]) @ RY(yaw), STONE2, .07, cell=2.2)
    for i in range(n):
        p = a + (b - a) * (i + .5) / n; s.box((L / n * .58, .95, 1.1), T(p[0], y + .76, p[1]) @ RY(yaw), STONE, .08)
        s.box((L / n * .58 + .14, .16, 1.24), T(p[0], y + 1.3, p[1]) @ RY(yaw), STONE2, .04, bottom=True)

FLAGS = []          # the cloth flies in the game (scripts/b3d/trojan_life.gd): where each pole ends

def flag(s, M, team, h=3.6):
    q = s.M @ M @ np.array([0, 0, 0, 1.]); thing(s, "flag", q[0], q[2], 0 if team < 0 else 1, q[1], h, [(9999, 0)])      # yaw: whose, size: how high its foot stands
    s.tube([[(0, 0, 0), .07, .07], [(0, h, 0), .05, .05]], 6, WOOD_D, M=M); s.drum(.12, .1, .18, M @ T(0, h, 0), 7, GOLD)
    A = s.M @ M; p = A @ np.array([0, h - .12, 0, 1]); FLAGS.append((*p[:3], 0 if team < 0 else 1))
    s.now = 255

def leaf(s, g, o, d, L, col):
    """One folded leaf from o along d: two halves about its rib."""
    d = d / np.linalg.norm(d); w = np.cross(d, g.normal(size=3)); w /= np.linalg.norm(w); up = np.cross(w, d); W = L * .36
    i = s.pts([o, o + d * L * .45 + w * W + up * W * .3, o + d * L, o + d * L * .45 - w * W + up * W * .3])
    s.face([i, i + 1, i + 2], np.array([col * .75, col, col * 1.1]).clip(0, 1), "leaf", True); s.face([i, i + 2, i + 3], np.array([col * .75, col * 1.1, col * .92]).clip(0, 1), "leaf", True)

def ivy(s, M, w, h, seed):
    """Ivy that climbs a face looking to local -x: a few stems that wander up, thick with leaves below and thin above."""
    g = np.random.default_rng(seed); dark, mid, lite = rgb("4f7034"), rgb("7f9f4b"), rgb("c0cc68"); old = s.M; s.M = old @ M; f0 = len(s.f)
    for k in range(5):
        z = (k - 2) / 2 * w / 2 + g.uniform(-.2, .2); y = 0.; top = h * (1 - .2 * abs(k - 2)) * g.uniform(.6, 1.0); lean = g.uniform(-.35, .35); p = np.array([-.03, 0, z])
        while y < top:
            q = np.array([-.03, y + .34, p[2] + lean * .34 + g.uniform(-.14, .14)]); i = s.pts([p + (0, 0, -.022), p + (0, 0, .022), q + (0, 0, .018), q + (0, 0, -.018)]); s.face([i, i + 1, i + 2, i + 3], rgb("5b4630")); t = y / top
            for _ in range(int(round(10 * (1 - t) ** .8 + 2))):
                o = mixc(p, q, g.random()) + (-.02, 0, g.normal() * .26 * (1.15 - t)); o[1] = max(.02, o[1]); u = g.random()
                leaf(s, g, o, np.array([-.55 - .4 * g.random(), g.uniform(-.9, .35), g.normal() * .8]), g.uniform(.2, .34), mixc(mixc(dark, mid, min(1, u * 1.5)), lite, max(0, u - .55) * 1.4) * (.82 + .2 * t))
            p = q; y += .34
    out = s.M[:3, :3] @ np.array([-1., 0, 0])
    for i in range(f0, len(s.f)):
        if s.mat[i] == "leaf": s.open.add(i); n = out + g.normal(size=3) * .28 + (0, .25, 0); s.nm[i] = np.tile(n / np.linalg.norm(n), (len(s.f[i]), 1))
    s.M = old

def shrub(s, x, z, r, seed):
    """A knee-high shrub at the foot of a wall: too small to hide in."""
    g = np.random.default_rng(seed); dark, mid, lite = rgb("49682f"), rgb("7a9a47"), rgb("bdc866"); v, f = ICO[1]; f0 = len(s.f); c = np.array([x, r * .45, z]); p = v * (1 + .3 * (noise3(v * 2.2 + seed % 97) - .5))[:, None] * r * (.82, .8, .95) + c; i0 = s.pts(p)
    for a in f: s.face([i0 + k for k in a], np.array([mixc(dark * .7, mid * .8, smooth(0, r * 1.2, p[k][1])) for k in a]), "leaf", True)
    for _ in range(int(150 * r)):
        d = g.normal(size=3); d[1] = abs(d[1]) * .9; d /= np.linalg.norm(d); o = c + d * r * (.78, .76, .9); o[1] = max(.03, o[1]); t = smooth(0, r * 1.5, o[1])
        for _ in range(2): leaf(s, g, o, d + g.normal(size=3) * .5 + (0, .3, 0), g.uniform(.18, .32), mixc(mixc(dark, mid, t), lite, max(0, t - .5) * 1.2) * g.uniform(.86, 1.14))
    s.open.update(range(f0, len(s.f)))

def castle(s, team):
    """Front at x = 88, looking to the field; yard inside up to 105; houses and towers behind."""
    base = T(team * 88, 0, 0) @ (np.eye(4) if team > 0 else RY(math.pi)); s.M = base
    c, cd, cl = TEAM[team]; W, G, H = 18., 4.6, 7.2; LIME, LIME2 = rgb("f4ecdc"), rgb("dccfb8")
    def ledge(a, b, y, out=1.0):
        """An oak beam on stone corbels under the battlements, from a to b (flat points)."""
        a, b = np.array(a, float), np.array(b, float); L = np.linalg.norm(b - a); yaw = math.atan2(-(b - a)[1], (b - a)[0]); m = (a + b) / 2; A = T(m[0], y, m[1]) @ RY(yaw); n = max(2, int(L / 1.5))
        s.box((L, .3, .34), A @ T(0, 0, out), WOOD, .05, "wood", cell=2, bottom=True)
        for i in range(n): s.box((.3, .42, .42), A @ T((i + .5) * L / n - L / 2, -.34, out - .02), WOOD_D, .06, "wood", bottom=True)
    def band(M, w, y): s.box((.16, .34, w), M @ T(-.05, y, 0), c, .03, cell=2.5)
    for b in (-1, 1):
        half = (W - G) / 2; zc = b * (G + half)
        s.box((1.9, H, half * 2), T(0, H / 2, zc), LIME, .08, "wall", cell=1.8)
        ledge((-.95, b * (G + 4)), (-.95, b * (W - 2.6)), H - .32, 0.); crown(s, (0, b * (G + 4)), (0, b * (W - 1.5)), H, team)
        s.box((2.5, .8, half * 2), T(0, .3, zc), LIME, .1, "wall", cell=2)
        # sides
        s.box((23, H, 1.9), T(11, H / 2, b * W), LIME, .08, "wall", cell=2.2); s.box((23, .8, 2.5), T(11, .3, b * W), LIME, .1, "wall", cell=2); crown(s, (1.5, b * W), (21.5, b * W), H, team)
        # gate towers, round, with an oak gallery under a tiled cone (Yahya's picture of the gate, Jan 2 2027)
        M = T(-.9, 0, b * (G + 2.3)); rings = [(-.1, 2.55), (1.0, 2.5), (1.3, 2.28), (3.2, 2.22), (5.2, 2.18), (7.2, 2.18), (8.6, 2.2)]
        for (y0, r0), (y1, r1) in zip(rings[:-1], rings[1:]): s.tube([[(0, y0, 0), r0, r0], [(0, y1, 0), r1, r1]], 20, LIME, "foot" if y0 < 1.2 else "block", caps=False, M=M, jit=0)
        s.drum(2.34, 2.34, .3, M @ T(0, 8.5, 0), 20, STONE2); s.drum(2.75, 2.75, .2, M @ T(0, 8.8, 0), 16, WOOD_D, mat="wood")
        for i in range(8):
            a = TAU * i / 8 + TAU / 16; q = np.array([math.cos(a), math.sin(a)]); q2 = np.array([math.cos(a + TAU / 8), math.sin(a + TAU / 8)]); P = lambda v, r, y: (M @ [v[0] * r, y, v[1] * r, 1])[:3]
            s.beam(P(q, 2.1, 7.7), P(q, 2.72, 8.8), .2, .2, WOOD_D); s.beam(P(q, 2.55, 8.9), P(q, 2.55, 11.1), .22, .22, WOOD)                 # a strut below, a post above
            s.beam(P(q, 2.55, 9.75), P(q2, 2.55, 9.75), .16, .14, WOOD); s.beam(P(q, 2.55, 11.0), P(q2, 2.55, 11.0), .24, .24, WOOD_D)
            s.beam(P(q * .985 + q2 * .015, 2.55, 8.95), P(q2, 2.55, 9.7), .1, .1, WOOD); s.beam(P(q, 2.55, 9.7), P(q2, 2.55, 8.95), .1, .1, WOOD); m2 = (q + q2) / 2 / np.linalg.norm((q + q2) / 2); [s.beam(P(u, 2.5, 10.2), P(u * .72 + v * .28, 2.42, 10.95), .13, .13, WOOD) for u, v in ((q, q2), (q2, q))]
            s.box((.9, .9, .8), M @ RY(-a) @ T(1.75, 9.3, 0), STONE, .08)
        cone(s, M @ T(0, 11.05, 0), 3.45, 3.3, team)
        # the long banner
        B = M @ T(-2.36, 5.6, 0); s.box((.08, 4.2, 1.5), B, c, .02, cell=1.2); s.box((.09, 4.2, .1), B @ T(-.02, 0, .6), GOLD, .01); s.box((.09, 4.2, .1), B @ T(-.02, 0, -.6), GOLD, .01)
        i0 = s.pts([(-.04, -2.1, -.75), (-.04, -2.1, 0), (-.04, -3.1, -.66), (-.04, -2.1, .75), (-.04, -3.1, .66)], B); [s.face(f, c) for f in ([i0 + 2, i0 + 1, i0], [i0 + 4, i0 + 3, i0 + 1])]
        s.beam((B @ [-.05, 2.15, -1, 1])[:3], (B @ [-.05, 2.15, 1, 1])[:3], .14, col=WOOD_D)
        for i in range(8):
            a = TAU * i / 8; s.box((.06, .3, .13), B @ T(-.06, .55, 0) @ RX(a) @ T(0, .47, 0), GOLD, .01)
        s.tube([[(-.02, 0, 0), .32, .32], [(-.12, 0, 0), .27, .27]], 10, GOLD, M=B @ T(0, .55, 0)); flag(s, M @ T(0, 14.9, 0), team, 2.2)
        # corner towers, square, steep tiled roofs
        for x, hh in ((.6, 11.), (22, 13.)):
            M = T(x, 0, b * W); s.box((5.2, 6.6, 5.2), M @ T(0, 3.3, 0), LIME, .0, "wall", cell=1.9); s.box((5.2, hh - 6.6, 5.2), M @ T(0, (hh + 6.6) / 2, 0), LIME, .1, "plaster", cell=1.9); s.box((5.5, .26, 5.5), M @ T(0, 6.62, 0), STONE2, .06, cell=2.4, bottom=True); s.box((5.8, 1.1, 5.8), M @ T(0, .5, 0), LIME, .14, "foot", cell=2.2); quoins(s, M, 5.2, 5.2, 1.05, 6.45); quoins(s, M, 5.2, 5.2, 6.8, hh - 3.1); s.box((5.5, .3, 5.5), M @ T(0, hh - 2.9, 0), WOOD, .05, "wood", cell=2.4); s.box((5.8, .4, 5.8), M @ T(0, hh, 0), STONE2, .08, cell=2.4)
            for k in range(4):
                Q = M @ RY(k * math.pi / 2)
                window(s, Q @ T(-2.62, hh - 1.5, 0))
            roof(s, M @ T(0, hh + .15, 0), 5.2, 5.2, 4.6, team); flag(s, M @ T(0, hh + 4.5, 0), team, 3.2)
    s.box((1.9, H, W * 2), T(22, H / 2, 0), LIME, .08, "wall", cell=2.2)
    # over the gate: an arch of cut stones
    s.box((2.6, 2.2, G * 2 + .8), T(0, 8.5, 0), LIME, .08, "block", cell=1.6); ledge((-1.3, -G), (-1.3, G), 9.25, 0.); crown(s, (-.3, -G + .4), (-.3, G - .4), 9.5, team)
    n = 15
    for i in range(n):
        a = math.pi * (i + .5) / n; yy, zz = 3.6 + math.sin(a) * 4.25, math.cos(a) * (G + .1)
        s.box((3.0, 1.15, .96), T(-.2, yy, zz) @ RX(-a + math.pi / 2) @ RX(0), mixc(STONE2, BRICK, rng.random() * .5), .08)
    for i in range(12):         # fill between the arch and the wall above it
        a0 = math.pi * i / 12; a1 = math.pi * (i + 1) / 12; P = []
        for x in (-1.0, 1.0):
            for a in (a0, a1): P += [(x, 3.6 + math.sin(a) * 4.0, math.cos(a) * G), (x, 7.6, math.cos(a) * G)]
        i0 = s.pts(P); s.face([i0, i0 + 1, i0 + 3, i0 + 2], LIME, "block"); s.face([i0 + 4, i0 + 6, i0 + 7, i0 + 5], LIME, "block"); s.face([i0, i0 + 2, i0 + 6, i0 + 4], STONE2 * .8)
    # ivy on the walls and low shrubs at their feet, as in his picture of the gate
    for b in (-1, 1):
        k = 40 + team * 7 + b; F = T(-.96, 0, 0); q = T(-.9, 0, b * (G + 2.3)); g = np.random.default_rng(k)
        ivy(s, F @ T(0, 0, b * (W - 3.3)), 2.6, 4.6 + g.random(), k); ivy(s, F @ T(0, 0, b * (G + 5.6)), 2.0, 3.6 + g.random(), k + 100)
        ivy(s, T(.6, 0, b * (W - 1.1)) @ T(-2.62, 0, 0), 1.3, 3.4 + g.random() * 1.6, k + 200); ivy(s, q @ RY(-b * 1.02) @ T(-2.27, 0, 0), .8, 4.2 + g.random(), k + 300)
        for x, z, r in ((-1.75, W - 4.0, .62), (-1.6, W - 5.3, .42), (-1.6, G + 5.9, .5), (-2.75, W - .2, .52)): shrub(s, x, b * z, r, int(g.integers(1e6)))
    # the yard: big flags of stone
    for i in range(10):
        for j in range(15):
            s.box((2.06, .1, 2.2), T(1.9 + i * 2.1, -.035 + rng.uniform(-.006, .01), -15.6 + j * 2.24), mixc(STONE2, rgb("d0b68f"), rng.random()), 0, jit=.025)
    # houses and the keep along the back, outside the players' yard
    def house(x, z, w, d, h, rh, yaw=0., win=1):
        M = T(x, 0, z) @ RY(yaw); s.box((w, h, d), M @ T(0, h / 2, 0), LIME, .08, "worn", cell=1.9); roof(s, M @ T(0, h, 0), w, d, rh, team, 6, True)
        for i in range(win): window(s, M @ T(-w / 2 - .02, h * .68, (i - (win - 1) / 2) * d / win), .7, 1.3)
    house(19.2, -11.5, 4.6, 7.5, 5.6, 2.8, 0, 2); house(19.2, 11.5, 4.6, 7.5, 6.4, 2.8, 0, 2); house(30, -9, 9, 11, 9, 4, 0, 3); house(30, 10, 8, 10, 10.5, 4, 0, 3)
    M = T(20, 0, 0); s.box((7, 15, 9), M @ T(0, 7.5, 0), LIME, .1, "worn", cell=2.1); quoins(s, M, 7, 9, 7.4, 11.6); s.box((7.4, .4, 9.4), M @ T(0, 12, 0), WOOD, .05, "wood", cell=2.4); s.box((7.8, .5, 9.8), M @ T(0, 15, 0), STONE2, .08, cell=2.4)
    for z in (-2.6, 0, 2.6): window(s, M @ T(-3.52, 9.6, z), .8, 1.6)
    window(s, M @ T(-3.52, 13.6, -1.5)); window(s, M @ T(-3.52, 13.6, 1.5)); roof(s, M @ T(0, 15.2, 0), 7, 9, 6.0, team, 9); flag(s, M @ T(0, 21, 0), team, 4.4)
    s.box((.3, 3.6, 2.2), M @ T(-3.5, 1.8, 0), WOOD_D, .05, "wood")
    s.M = np.eye(4)

def door(s, team):
    """The portcullis of his picture: black iron bars that run to points. Its middle bottom is the origin; the game slides it up."""
    dark, lite = IRON * .62, IRON * 1.15; n = 11; zs = [-4.1 + i * 8.2 / (n - 1) for i in range(n)]
    for z in zs:
        s.box((.15, 7.1, .17), T(0, 4.2, z), dark, .035, edge=1.9, bottom=True)
        A = T(0, 0, z); P = [(0, 0, 0), (.14, .42, 0), (0, .42, .17), (-.14, .42, 0), (0, .42, -.17), (0, .72, 0)]; i0 = s.pts(P, A)       # the point: a leaf of iron
        for k in range(4): a, b = 1 + k, 1 + (k + 1) % 4; c = mixc(dark, lite, .25 + .5 * (k in (1, 2))); s.face([i0, i0 + a, i0 + b], c); s.face([i0 + 5, i0 + b, i0 + a], c * .85)
    for y in (1.15, 2.35, 3.55, 4.75, 5.95, 7.15):
        s.box((.09, .24, 8.7), T(-.1, y, 0), dark * 1.1, .03, edge=1.8, bottom=True); s.box((.07, .2, 8.7), T(.1, y, 0), dark, .02, edge=1.6, bottom=True)
        for z in zs: s.tube([[(-.13, y, z), .075, .075], [(-.19, y, z), .045, .045]], 6, lite)
    s.box((.34, .4, 8.9), T(0, 7.7, 0), dark, .06, edge=1.7, bottom=True)

# ------------------------------------------------------------------ land
def near(line, p):
    a, b = line[:-1], line[1:]; v = b - a; t = np.clip(((p - a) * v).sum(1) / np.maximum((v * v).sum(1), 1e-9), 0, 1); return float(np.linalg.norm(p - a - v * t[:, None], axis=1).min())
def curve(pts, n=6):
    p = [np.array(q, float) for q in pts]; p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]; out = []
    for i in range(1, len(p) - 2):
        for t in np.arange(n) / n:
            out.append(.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    return np.array(out + [p[-2]])
# The horse's roads wind like paths in a garden (Yahya, Jan 2 2027, after a Paladins map). One half
# is drawn here; the other is its mirror, so both teams drive the same metres.
MIDDLE = curve([(0, 0), (9, 1.2), (18, 6.2), (27, 7.6), (36, 2.6), (44, -4.6), (53, -7.2), (62, -3.6), (68, -.6), (74, 0)])
NORTH = curve([(0, -36), (8, -39.6), (17, -40.8), (26, -36), (33, -29.6), (42, -27.6), (50, -32.6), (58, -33.6), (63, -27), (60, -19), (61, -11), (67, -4), (74, 0)])
SOUTH = curve([(0, 36), (8, 40), (17, 41), (24.6, 36.6), (30.6, 31.8), (37.5, 27.4), (46, 28.6), (53, 34), (61, 32.6), (63.5, 25), (59.5, 17.4), (61, 9.6), (67, 3.4), (74, 0)])
TO_N = curve([(0, 0), (0, -9), (-2.6, -16), (-3.4, -22), (1.8, -28.6), (1.4, -33), (0, -36)])
TO_S = curve([(0, 0), (0, 9), (2.6, 16), (3.4, 22), (-1.8, 28.6), (-1.4, 33), (0, 36)])
ROADS = [TO_N, TO_S, curve([(0, -36), (3, -44), (-3, -53), (0, -64)])]
for m in (-1, 1):
    ROADS += [L * (m, 1) for L in (MIDDLE, NORTH, SOUTH)] + [np.array([[m * 74., 0], [m * 92., 0]])]
# narrow trails for feet: between the circles, the towers and the gates
TRAILS = []
for m in (-1, 1):
    for L in ([(10, -8), (15, -14), (19, -21), (24, -27), (28, -34)], [(3, 24), (8, 27), (13, 26), (18, 30), (20, 38)], [(30, 7), (28.6, 11), (30.6, 15), (29, 20), (34, 27)],
              [(32, 5), (28, -4), (27, -10), (30.6, -15), (33, -22), (34, -28)], [(63, 20), (70, 17), (76, 12), (82, 9), (86, 3)], [(61, -15), (69, -17), (76, -13), (82, -9), (86, -3)],
              [(54, 34), (57, 42), (52, 50), (56, 58)], [(52, -33), (50, -40), (58, -47), (54, -56)], [(63, 28), (73, 32), (82, 29), (92, 33), (100, 30)], [(63, -26), (74, -29), (84, -27), (95, -33)]):
        TRAILS.append(curve(L) * (m, 1))
R1 = curve([(8.5, 9.5), (17, 16.5), (23, 20.5), (26.5, 26.5), (31.5, 33), (40, 41), (46, 52), (54, 62), (60, 76), (64, 96)])
RIVER = [R1 * (-1, 1), R1]
BRIDGE = (30.6, 31.8)

def hills(x, z):
    """Height of the land: flat where feet go, hills round it, the river's bed, the beach."""
    x, z = np.asarray(x, float), np.asarray(z, float); P = np.stack([x * .035 + 9, x * 0 + 4.5, z * .035 + 9], -1)
    n = noise3(P) * .6 + noise3(P * 2.3 + 5) * .3 + noise3(P * 5 + 1) * .1
    out = np.maximum(np.maximum(np.abs(x) - 124, 0), np.maximum(z - 59, 0)); east = np.maximum(np.abs(x) - 124, 0)
    h = smooth(0, 46, out) * (4 + n * 20) + smooth(2, 14, out) * n * 1.6
    north = smooth(-56, -70, z); cl = smooth(108, 128, np.abs(x)) * smooth(-34, -46, z) * smooth(-74, -62, z)       # bluffs over the beach
    h = h * (1 - north) - north * .9; h = h + cl * (4.5 + n * 3) 
    return h
def bed(x, z):
    d = np.full(np.shape(x), 99.); q = np.stack([x, z], -1)
    for L in RIVER:
        for a, b in zip(L[:-1:2], L[2::2]):
            v = b - a; t = np.clip(((q - a) @ v) / (v @ v), 0, 1); d = np.minimum(d, np.linalg.norm(q - a - t[..., None] * v, axis=-1))
    return d

GX0, GX1, GZ0, GZ1 = -150., 150., -64., 88.          # what the ground picture covers
def land(s):
    xs = np.unique(np.concatenate([np.arange(-240, 241, 7.5), np.arange(6, 67, 1.5), -np.arange(6, 67, 1.5)])); zs = np.unique(np.concatenate([np.arange(-76, 9, 4.), np.arange(8, 64, 1.5), np.arange(64, 170, 6.)]))
    X, Z = np.meshgrid(xs, zs); Y = hills(X, Z); d = bed(X, Z); inn = np.hypot(X, Z) > 12.5
    dip = smooth(3.0, 1.5, d) * inn; Y = Y * (1 - smooth(9, 3, d)) - .62 * dip
    nx = len(xs); i0 = s.pts(np.stack([X, Y, Z], -1).reshape(-1, 3)); g1, g2, rk = rgb("c9ad52"), rgb("c0923e"), rgb("b98558")
    U = (X - GX0) / (GX1 - GX0); V = (Z - GZ0) / (GZ1 - GZ0)
    C = np.ones((*X.shape, 3))
    gy, gx = np.gradient(Y, zs, xs); st = smooth(.45, .9, np.hypot(gx, gy)) * (d > 6)
    C = C * (1 - st[..., None] * (1 - rgb("d0a277"))); C *= (1 - .25 * smooth(.0, 1., dip))[..., None]
    for j in range(len(zs) - 1):
        for i in range(nx - 1):
            q = [(j, i), (j + 1, i), (j + 1, i + 1), (j, i + 1)]
            inside = xs[i] >= GX0 - .1 and xs[i + 1] <= GX1 + .1 and zs[j] >= GZ0 - .1 and zs[j + 1] <= GZ1 + .1
            tint = [C[t] if inside else C[t] * mixc(rgb("c2ab50"), rgb("8f9343"), noise3(np.array([X[t] * .05 + 9, 3, Z[t] * .05 + 9]))) for t in q]
            s.face([i0 + a * nx + b for a, b in q], np.array(tint), "ground" if inside else "far", True, [(U[t], V[t]) for t in q])

def headlands(s):
    """The far shores left and right of the open sea."""
    for m in (-1, 1):
        for k, (x, z, w, h, col) in enumerate(((150, -205, 120, 20, "b58a6c"), (215, -170, 120, 30, "a87c5f"), (95, -262, 90, 12, "c9a284"))):
            s.grid(lambda u, v: (m * (x + (u - .5) * w * 2 * m), -1 + h * math.sin(math.pi * u) ** 1.3 * math.sin(math.pi * v) * (.7 + .6 * noise3(np.array([u * 5 + k, v * 3, 1.]))), z + (v - .5) * 70), 20, 6, lambda p: mixc(rgb(col), rgb("dcb07a"), smooth(0, h, p[1]) * .5), "paint")

# ------------------------------------------------------------------ the whole field
BLOCKS = []
def free(x, z, r, room=3.0, dry=False):
    """The nearest place to (x, z) where a thing of radius r leaves the roads, the towers and their
    stairs, the circles, the racks, the bridge and the earlier things alone (eastern half)."""
    def bad(a, b):
        q = np.array([a, b], float)
        if dry and near(R1, q) < r + 2.6: return True
        if min(near(L, q) for L in ROADS) < r + room or math.hypot(a - BRIDGE[0], b - BRIDGE[1]) < r + 5.8: return True
        for c, d in ((19, -21), (13, 26)):
            if math.hypot(a - c, b - d) < r + 4: return True
        for c, d in ((9.5, 17.5), (82, 11), (82, -11)):
            if math.hypot(a - c, b - d) < r + 2.4: return True
        for d in (-15, 15):
            if abs(a - 43) < 4 + r and abs(b - d) < 4 + r or 28 < a < 43 and abs(b - d) < 2.4 + r: return True
        return any(math.hypot(a - c[0], b - c[1]) < r + c[2] + (.2 if room < 3.4 else .8) for c in BLOCKS if c[0] > 0)
    for k in range(400):
        a, b = x + .3 * k ** .5 * math.cos(k * 2.4), z + .3 * k ** .5 * math.sin(k * 2.4)
        if not bad(a, b): return a, b
    raise SystemExit("no room at %s" % ((x, z),))

def places():
    """Where everything stands on the eastern half; the western one is its mirror."""
    P = {}
    def put(kind, things, rad, room=3.0):
        P[kind] = []
        for t in things:
            q = rad(t) if callable(rad) else rad; x, z = free(t[0], t[1], q, room); BLOCKS.append((x, z, q)); P[kind].append((x, z, *t[2:]))
    def wall_(kind, things):
        P[kind] = []
        for x, z, yaw, L, top in things:
            n = max(1, int(round(L / 1.1)))
            at = [((i - (n - 1) / 2) * 1.1 * math.cos(yaw), -(i - (n - 1) / 2) * 1.1 * math.sin(yaw)) for i in range(n)]
            for k in range(900):
                a, b = x + .3 * k ** .5 * math.cos(k * 2.4), z + .3 * k ** .5 * math.sin(k * 2.4)
                if all(np.allclose(free(a + u, b + v, .7), (a + u, b + v)) for u, v in (at[0], at[-1], at[n // 2])): break
            else: raise SystemExit("no room for the wall at %s" % ((x, z),))
            P[kind].append((a, b, yaw, L, top)); BLOCKS.extend((a + u, b + v, .7) for u, v in at)
    for z in (-6.6, 6.6): BLOCKS.append((86.4, z, 2.1))          # the gate's two towers, the corners
    for z in (-18, 18): BLOCKS.append((88.4, z, 3.1))
    wall_("wall", ((29, -21, .5, 5.5, 2.5), (11.5, -27.5, -.25, 5, 2.0), (55.5, -41, -.45, 5, 2.8), (22, -4, .35, 5.4, 2.1), (40, 7.6, -.5, 5.4, 2.3), (52, 2, .2, 5.0, 1.9), (53, -16.5, 1.3, 4.5, 1.9), (52, 20, 1.2, 4.5, 2.0), (71, -12, .6, 4, 1.8)))
    P["gateway"] = [(44, -41, -.3)]; BLOCKS.extend((44 + math.cos(-.3) * q, -41 - math.sin(-.3) * q, .9) for q in (-2.2, 2.2))
    put("column", ((23.5, -26, 4.2), (8, -27, 2.2), (18, .5, 3.0), (32, -3, 4.6), (47, 3.4, 1.8), (66, 8, 3.4), (68, 42, 3.2), (36, -35, 3.6), (53, 11, 2.6)), .9)
    put("rock", ((32, 22.5, 2.0), (36, 21.4, 1.6), (29, 19.4, 1.3), (39.4, 21.8, 1.1), (18.5, 21.6, 1.1), (20.8, 25, 1.8), (19, 29, 1.4), (22.4, 29, 1.2), (36, 45, 2.1), (33, 47.6, 1.5), (47.5, 44, 1.9), (51, 47, 1.4), (38.5, 51.5, 1.7), (54, 54, 1.8), (45, 36, 1.3), (47, -22, 1.5), (68, -20, 1.4)), lambda t: t[2] * .95)
    put("olive", ((19, -47.5, 1.15), (26, -49, 1.25), (32, -45, 1.05), (68, -25, 1.2), (72, -33, 1.3), (78, -24, 1.1), (83, -33, 1.25), (51, -24, 1.1), (70, -42, 1.3), (77, -47, 1.2), (97, -27, 1.4), (100, -38, 1.3), (98, 27, 1.4), (97, 46, 1.3), (76, 46, 1.3), (54, 26, 1.0), (22, 48, 1.0), (73, 27, 1.2), (80, 36, 1.35), (71, 38, 1.15), (85, 25, 1.1), (88, 44, 1.3), (62, 51, 1.1), (9, 32, .8), (68, 17, 1.0)), .6, 4.4)
    put("cypress", ((37, -50, 8), (40, -46, 6.5), (13, -50, 7.2), (88, -43, 9), (62, -49, 8.2), (94, 36, 8.6), (80, 51, 7.5), (56, -25, 7), (67, 24, 7.5)), .6, 3.6)
    # the long roads pay for their length: a rack and a circle beside each of them
    for x, z in ((41, -34), (46, 34)): a, b = free(x, z, 1.4); EXTRA["rack"].append((a, b)); BLOCKS.append((a, b, 1.4))
    for x, z in ((50, -39), (49, 40)): a, b = free(x, z, 3.0, 2.4); EXTRA["rune"].append((a, b)); BLOCKS.append((a, b, 3.0))
    # the bushes men hide in: beside the roads, the circles and the towers, and nothing else in their leaves
    for x, z in THICKETS: a, b = free(x, z, 1.9, 2.2, True); BUSHES.append((a, b)); BLOCKS.append((a, b, 1.9))
    return P

EXTRA = {"rack": [], "rune": []}
THICKETS = ((13, -8), (15, 14), (30, -12), (35, 14), (48, -7), (59, 6), (61, -18), (60, 18), (25, -31), (62, -33), (28, 44), (64, 34), (76, -14))
BUSHES = []
STONES = []          # those that stand in the water: the foam goes round them (scripts/b3d/trojan_water.gd)

THINGS = []          # what an ultimate breaks (scripts/b3d/trojan_ruin.gd): kind, x, z, yaw, size, height, its BLOCKS. Its number is the alpha of its corners.
def thing(s, kind, x, z, yaw=0., size=1., tall=1., at=None):
    """From here to s.now = 255 every face belongs to this one."""
    at = at or [(x, z)]; s.now = len(THINGS); assert s.now < 255
    THINGS.append((kind, x, z, yaw, size, tall, [i for i, b in enumerate(BLOCKS) if any(math.hypot(b[0] - p[0], b[1] - p[1]) < .05 for p in at)]))

def field(s):
    P = places(); del BLOCKS[-4 - len(BUSHES):]; BLOCKS.extend((-x, z, r) for x, z, r in list(BLOCKS)); k = 0
    for m in (-1, 1):
        castle(s, m)
        for z in (-15, 15): thing(s, "tower", m * 43, z, 0, 2.9, 5.); tower(s, m * 43, z, -m); s.now = 255
        thing(s, "bridge", m * BRIDGE[0], BRIDGE[1], m * .62, 11., 1.); bridge(s, m * BRIDGE[0], BRIDGE[1], m * .62); s.now = 255
        for z in (-21, 26): rune(s, m * (19 if z < 0 else 13), z)
        for z in (-11, 11): thing(s, "rack", m * 82, z, 0, 1.6, 1.5); rack(s, m * 82, z)
        for x, z in EXTRA["rack"]: thing(s, "rack", m * x, z, 0, 1.6, 1.5); rack(s, m * x, z)
        s.now = 255
        for x, z in EXTRA["rune"]: rune(s, m * x, z)
        for x, z, q in P["olive"]: thing(s, "olive", m * x, z, 0, q * 1.22, 4.5 * q); olive(s, m * x, z, q * 1.22, 11 + k); k += 1
        for x, z, h in P["cypress"]: thing(s, "cypress", m * x, z, 0, 1., h); cypress(s, m * x, z, h, 40 + k); k += 1
        s.now = 255
        # behind the edge of the field: groves that close the view
        for _ in range(16):
            x = m * rng.uniform(8, 118); z = rng.uniform(64, 84); 
            if bed(np.array([x]), np.array([z]))[0] < 7: continue
            s.M = T(0, float(hills(np.array([x]), np.array([z]))[0]) - .1, 0); olive(s, x, z, 1.35, 200 + k, False) if rng.random() < .6 else cypress(s, x, z, rng.uniform(7, 10), 200 + k, False); k += 1
        for _ in range(7):
            x = m * rng.uniform(128, 150); z = rng.uniform(-36, 52); s.M = T(0, float(hills(np.array([x]), np.array([z]))[0]) - .1, 0); olive(s, x, z, 1.4, 300 + k, False); k += 1
        s.M = np.eye(4)
        for x, z, yaw, L, top in P["wall"]:
            n = max(1, int(round(L / 1.1))); u = [(i - (n - 1) / 2) * 1.1 for i in range(n)]
            thing(s, "wall", m * x, z, m * yaw, L, top, [(m * (x + q * math.cos(yaw)), z - q * math.sin(yaw)) for q in u]); wall(s, m * x, z, m * yaw, L, top, k); k += 1
        for x, z, yaw in P["gateway"]: thing(s, "gateway", m * x, z, m * yaw, 4.4, 6.8, [(m * (x + math.cos(yaw) * q), z - math.sin(yaw) * q) for q in (-2.2, 2.2)]); gateway(s, m * x, z, m * yaw)
        for x, z, h in P["column"]: thing(s, "column", m * x, z, 0, .56, h); column(s, m * x, z, h)
        for x, z, q in P["rock"]: thing(s, "rock", m * x, z, 0, q, q); rock(s, m * x, z, q, rng.uniform(.75, 1.0), mat="boulder")
        s.now = 255
        for _ in range(26):       # stones anywhere quiet
            x, z = m * rng.uniform(9, 84), rng.uniform(-52, 54); d = min(near(L, np.array([x, z])) for L in ROADS)
            if d < 5.6 or bed(np.array([x]), np.array([z]))[0] < 3.4 or any(math.hypot(x - b[0], z - b[1]) < b[2] + 1.6 for b in BLOCKS) or any(math.hypot(abs(x) - a, z - b) < 4 for q in EXTRA.values() for a, b in q) or any(math.hypot(abs(x) - a, z - b) < 2.6 for a, b in BUSHES) or math.hypot(abs(x) - 43, abs(z) - 15) < 7 or abs(abs(z) - 15) < 2.5 and 30 < abs(x) < 44: continue
            rock(s, x, z, rng.uniform(.18, .45), .6, cuts=5, mat="boulder")
        L = R1 * (m, 1)         # pebbles and stones in the water
        for i in range(2, len(L) - 16, 2):
            if math.hypot(L[i][0] - m * BRIDGE[0], L[i][1] - BRIDGE[1]) < 5: continue
            d = L[i + 1] - L[i]; d = np.array([-d[1], d[0]]) / np.linalg.norm(d)
            for q in (-1, 1):
                p = L[i] + d * q * rng.uniform(1.9, 2.7) + rng.uniform(-.5, .5, 2); kr = rng.uniform(.28, .6); rock(s, p[0], p[1], kr, .7, y=-.25, cuts=6, mat="wet"); STONES.append((p[0], p[1], kr))
        spring(s, m)
        ship(s, m * 42, -112, m * .5); ship(s, m * 78, -146, -m * .7, 1.2); ship(s, m * 88, -92, m * 1.2, .8)
    for x, z in ((9.5, 17.5), (-9.5, -17.5)): thing(s, "rack", x, z, 0, 1.6, 1.5); rack(s, x, z); s.now = 255
    headlands(s)

# ------------------------------------------------------------------ the horse
def blob(s, c, r, col, k=.12, sub=1, seed=0):
    """A lumpy ball: fleece, a head, a coal."""
    V, F = ICO[sub]; g = np.random.default_rng(seed); q = 1 + g.uniform(-k, k, len(V)); i = s.pts(V * np.array(r) * q[:, None] + np.array(c))
    up = np.array([.72, .72, .74]) * col
    for f in F: s.face([i + j for j in f], [mixc(up, col, smooth(-.7, .5, V[j][1])) * (1 + .1 * (q[j] - 1) / max(k, .01)) for j in f], sm=True)

def sheep(s):
    """Looks to +z, stands on y 0; the head is a piece of its own so it can graze."""
    w = rgb("f3e6cd"); dark = rgb("4a382c")
    blob(s, (0, .68, 0), (.34, .32, .52), w, .1, 2, 3)
    for i in range(16):
        a = i * 2.4; h = (i + .5) / 16; z = (h - .5) * .95; r = math.sqrt(max(0, 1 - (z / .56) ** 2)); blob(s, (.3 * r * math.cos(a), .72 + .24 * r * math.sin(a), z), (.15, .14, .16), w * (.94 + .1 * (i % 3) / 2), .12, 1, 9 + i)
    for x in (-.17, .17):
        for z in (-.3, .3): s.tube([[(x, .5, z), .07, .07], [(x * 1.05, .22, z), .045, .045], [(x * 1.05, .05, z), .05, .055], [(x * 1.05, 0, z), .045, .05]], 7, dark)
    blob(s, (0, .74, -.58), (.07, .13, .07), w, .1, 1, 5)

def sheep_head(s):
    """Turns about the root of its neck."""
    w = rgb("f3e6cd"); dark = rgb("4a382c")
    blob(s, (0, .05, .06), (.16, .18, .2), w, .1, 1, 4); blob(s, (0, .14, .28), (.11, .12, .19), dark, .04, 2, 6); blob(s, (0, .26, .18), (.13, .09, .12), w, .14, 1, 7)
    for b in (-1, 1): blob(s, (b * .17, .17, .19), (.1, .035, .05), dark * 1.15, .05, 1, 8); blob(s, (b * .085, .18, .38), (.022, .026, .02), rgb("fff3d8"), 0, 1, 2)

def brazier(s):
    """Yahya's picture: an open bowl of bent iron bars on feet, on a cut stone with a cap."""
    L1, L2 = rgb("dcc49c"), rgb("bda27a")
    s.box((.92, .16, .92), T(0, .08, 0), PALE * .9, .04, "marble")
    for j, (y, w) in enumerate(((.27, .74), (.47, .70), (.66, .67))): s.box((w, .19, w), T(0, y, 0), PALE * (1 - .1 * (j % 2)), .035, "marble")
    s.box((.86, .17, .86), T(0, .84, 0), PALE, .045, "marble")
    bar = [(.15, 1.06), (.32, 1.08), (.46, 1.18), (.53, 1.32), (.54, 1.44), (.60, 1.55)]
    for a in range(10):
        q = TAU * a / 10; c, d = math.cos(q), math.sin(q); s.tube([[(c * r, y, d * r), .032, .032] for r, y in bar], 5, IRON * .62)
        if a % 2: s.beam((c * .2, 1.08, d * .2), (c * .32, .92, d * .32), .07, .05, IRON * .6)
    for y, r in ((1.42, .54), (1.14, .42)):
        for i in range(14): a, b = TAU * i / 14, TAU * (i + 1) / 14; s.beam((math.cos(a) * r, y, math.sin(a) * r), (math.cos(b) * r, y, math.sin(b) * r), .07, .035, IRON * .7)
    s.tube([[(0, 1.07, 0), .24, .24], [(0, 1.14, 0), .38, .38], [(0, 1.2, 0), .36, .36]], 12, IRON * .5)
    for i in range(9): a = i * 2.4; r = .3 * math.sqrt(i / 9); blob(s, (r * math.cos(a), 1.23, r * math.sin(a)), (.12, .08, .12), rgb("e8602a") * (.5 + .16 * (i % 4)), .2, 1, 20 + i)

def bollard(s):
    """Rises out of the road where the horse is held."""
    s.tube([[(0, -.1, 0), .2, .2], [(0, .95, 0), .19, .19], [(0, 1.02, 0), .25, .25], [(0, 1.14, 0), .25, .25], [(0, 1.34, 0), .05, .05]], 10, GOLD * .8)
    for y in (.3, .62): s.tube([[(0, y, 0), .22, .22], [(0, y + .1, 0), .22, .22]], 10, IRON)

def cart(s):
    WOOD, WOOD_D, WOOD_L = CARVED
    for i in range(7): s.box((.4, .22, 5.7 + rng.uniform(-.06, .06)), T(-1.26 + i * .42, 1.1, 0), mixc(WOOD, WOOD_L, rng.random()), .035, "wood", .08, bottom=True)
    for x in (-1.42, 1.42): s.beam((x, 1.02, -2.9), (x, 1.02, 2.9), .26, .44, WOOD_D)
    for z in (-2.85, 2.85): s.beam((-1.5, 1.02, z), (1.5, 1.02, z), .28, .42, WOOD_D)
    for z in (-1.85, 1.85): s.tube([[(-1.75, .78, z), .13, .13], [(1.75, .78, z), .13, .13]], 8, IRON); s.beam((-1.2, .86, z), (1.2, .86, z), .4, .3, WOOD_D)
    s.tube([[(0, .95, 2.9), .12, .12], [(0, .72, 5.0), .1, .1], [(0, .6, 5.6), .17, .17], [(0, .58, 5.8), .1, .1]], 8, WOOD, "wood"); s.beam((-.9, .68, 5.05), (.9, .68, 5.05), .14, .14, WOOD_D)
    for x in (-.55, .55): s.beam((x, 1.0, 2.8), (x * .1, .78, 4.3), .14, .14, WOOD)
    for b in (-1, 1):
        s.tube([[(b * 1.5, 1.35 - .25 * math.sin(math.pi * i / 8), -2.6 + 5.2 * i / 8), .05, .05] for i in range(9)], 5, ROPE)
        for z in (-2.6, 2.6): s.tube([[(b * 1.45, 1.1, z), .12, .12], [(b * 1.45, 1.55, z), .1, .1]], 7, WOOD_D)

def wheel(s):
    WOOD, WOOD_D, WOOD_L = CARVED
    n = 20
    for i in range(n):
        a0, a1 = TAU * i / n + .01, TAU * (i + 1) / n - .01; P = [(x, r * math.sin(a), r * math.cos(a)) for x in (-.13, .13) for r in (.56, .8) for a in (a0, a1)]; i0 = s.pts(P); c = mixc(WOOD, WOOD_D, rng.random())
        for q, k in (((0, 1, 3, 2), 1), ((4, 6, 7, 5), 1), ((2, 3, 7, 6), .7), ((0, 4, 5, 1), .8)): s.face([i0 + t for t in q], c * k)
    for i in range(8): s.beam((0, 0, 0), (0, .6 * math.sin(TAU * i / 8), .6 * math.cos(TAU * i / 8)), .11, .11, WOOD_L)
    s.tube([[(-.24, 0, 0), .15, .15], [(-.2, 0, 0), .21, .21], [(.2, 0, 0), .21, .21], [(.24, 0, 0), .15, .15]], 10, WOOD_D)
    s.tube([[(-.28, 0, 0), .07, .07], [(.28, 0, 0), .07, .07]], 7, IRON)

def horse(s):
    """One carved body: tubes melted together in Blender (voxel remesh), then dressed."""
    WOOD, WOOD_D, WOOD_L = CARVED
    b = Shape()
    def tube(r, n=14): b.tube(r, n)
    tube([[(0, 3.55, -2.15), .3, .34], [(0, 3.62, -1.95), .72, .74], [(0, 3.66, -1.45), .98, .98], [(0, 3.56, -.7), .98, .94], [(0, 3.5, .1), .96, .9], [(0, 3.56, .9), 1.0, .98], [(0, 3.72, 1.45), .9, .98], [(0, 3.85, 1.85), .6, .72], [(0, 3.9, 2.05), .25, .35]], 18)
    tube([[(0, 3.9, 1.1), .74, .95], [(0, 4.6, 1.55), .58, .84], [(0, 5.25, 1.86), .45, .68], [(0, 5.85, 1.98), .37, .54], [(0, 6.3, 1.98), .32, .44]], 14)
    tube([[(0, 6.42, 1.68), .2, .22], [(0, 6.42, 1.9), .36, .42], [(0, 6.3, 2.25), .38, .45], [(0, 6.02, 2.7), .29, .33], [(0, 5.72, 3.1), .24, .26], [(0, 5.55, 3.32), .25, .25], [(0, 5.46, 3.46), .17, .16]], 14)
    for q in (-1, 1):
        tube([[(q * .3, 6.05, 2.12), .16, .26], [(q * .2, 5.85, 2.5), .14, .2]], 8)           # cheek
        tube([[(q * .6, 3.75, -1.45), .42, .66], [(q * .7, 3.1, -1.42), .37, .5], [(q * .72, 2.6, -1.3), .27, .32], [(q * .72, 2.25, -1.42), .2, .24], [(q * .72, 1.5, -1.38), .2, .22]], 12)
        tube([[(q * .58, 3.7, 1.15), .4, .55], [(q * .68, 3.0, 1.22), .31, .38], [(q * .7, 2.5, 1.26), .23, .27], [(q * .7, 1.5, 1.26), .2, .22]], 12)
    L = curve([(4.05, -1.9), (4.5, -2.3), (4.45, -2.8), (3.9, -3.1), (3.25, -3.05), (2.7, -2.85), (2.4, -3.05)], 4)
    tube([[(0, q[0], q[1]), w, w * 1.1] for q, w in zip(L, np.interp(np.linspace(0, 1, len(L)), [0, .3, .6, 1], [.18, .3, .3, .06]))], 10)
    o = to_object(b, "melt"); bpy.context.view_layer.objects.active = o; o.select_set(True)
    for kind, kw in (("REMESH", dict(mode="VOXEL", voxel_size=.065)), ("SMOOTH", dict(iterations=5, factor=.5)), ("DECIMATE", dict(ratio=.2))):
        mod = o.modifiers.new(kind, kind)
        for a, v in kw.items(): setattr(mod, a, v)
        bpy.ops.object.modifier_apply(modifier=mod.name)
    P = [(v.co.x, v.co.z, -v.co.y) for v in o.data.vertices]; i0 = s.pts(P); print("horse body faces", len(o.data.polygons))
    for f in o.data.polygons:
        s.face([i0 + k for k in f.vertices], np.array([mixc(WOOD * 1.02, WOOD_L * 1.04, smooth(2, 6.3, P[k][1])) for k in f.vertices]).clip(0, 1), "plank", True)
    bpy.data.objects.remove(o)
    for q in (-1, 1):
        for z, x in ((-1.4, .72), (1.26, .7)):       # cuffs and hooves
            s.tube([[(q * x, 1.2, z), .36, .4], [(q * x, 1.52, z), .28, .3]], 10, WOOD_D, "wood"); s.tube([[(q * x, 1.55, z), .29, .31], [(q * x, 1.7, z), .29, .31]], 10, WOOD)
            s.tube([[(q * x, 2.28, z + (-.02 if z < 0 else .0)), .29, .33], [(q * x, 2.44, z + (.04 if z < 0 else 0)), .29, .33]], 10, WOOD_D)
        s.tube([[(q * .2, 6.7, 1.82), .11, .07], [(q * .25, 6.95, 1.84), .1, .05], [(q * .24, 7.2, 1.9), .015, .015]], 7, WOOD)
        s.tube([[(q * .35, 6.33, 2.36), .1, .12], [(q * .42, 6.33, 2.38), .05, .07]], 8, rgb("2a1a12")); s.tube([[(q * .22, 5.62, 3.3), .05, .06], [(q * .26, 5.62, 3.32), .03, .03]], 6, rgb("3a2418"))
        s.tube([[(q * .36, 6.5, 1.95), .045, .045], [(q * .4, 6.1, 2.4), .045, .045], [(q * .3, 5.75, 2.85), .045, .045]], 5, ROPE)           # bridle and reins
        s.tube([[(q * .3, 5.75, 2.85), .045, .045], [(q * .62, 5.1, 2.2), .045, .045], [(q * .62, 4.85, 1.2), .045, .045], [(q * .3, 5.1, .45), .045, .045]], 5, ROPE)
    s.tube([[(.34 * math.cos(a), 5.78 + .3 * math.sin(a) * .85, 2.86 - .3 * math.sin(a) * .45) for a in [TAU * i / 12]][0] + () and [(.33 * math.cos(TAU * i / 12), 5.79 + .29 * math.sin(TAU * i / 12), 2.86 + .16 * math.sin(TAU * i / 12)), .05, .05] for i in range(13)], 5, ROPE)
    for i in range(10):            # the mane: carved plates
        t = i / 9; y, z = 4.7 + 2.0 * t, .82 + .85 * t ** .75
        s.box((.2, .46, .62), T(0, y, z) @ RX(-.75 + t * .35), mixc(WOOD_D, WOOD, .25 + .3 * (i % 2)), .05, "wood", bottom=True)
    s.box((.18, .3, .5), T(0, 6.78, 2.02) @ RX(.5), WOOD_D, .05, "wood", bottom=True)
    for z, rx, ry, y in ((-.95, 1.03, 1.0, 3.6), (.95, 1.06, 1.05, 3.58)):       # ropes round the barrel
        for dz in (0, .11): s.tube([[(rx * math.cos(TAU * i / 20), y + ry * math.sin(TAU * i / 20), z + dz), .065, .065] for i in range(21)], 5, ROPE)
    s.tube([[(1.02 * math.cos(math.pi * i / 10), 4.25 - 1.15 * math.sin(math.pi * i / 10) ** .7, 1.62 + .55 * math.sin(math.pi * i / 10)), .065, .065] for i in range(11)], 5, ROPE)
    red = rgb("8e2b33")
    s.grid(lambda u, v: (1.06 * math.sin((u - .5) * 2.3), 3.58 + 1.0 * math.cos((u - .5) * 2.3), -.72 + v * 1.35), 10, 3, lambda p: GOLD if abs(p[2] + .05) > .6 or p[1] < 4.05 else red, "paint", M=np.eye(4))
    s.box((.8, .14, .9), T(0, 4.62, -.1), red * .8, .06, bottom=True); s.box((.95, .5, .16), T(0, 4.78, -.6) @ RX(-.2), WOOD_D, .05, "wood", bottom=True)

def spear(s):
    s.tube([[(0, 0, -1.3), .035, .035], [(0, 0, 1.15), .032, .032]], 7, WOOD_L, "wood"); s.tube([[(0, 0, 1.05), .055, .055], [(0, 0, 1.25), .045, .045]], 7, GOLD)
    s.tube([[(0, 0, 1.22), .03, .02], [(0, 0, 1.38), .1, .025], [(0, 0, 1.72), .008, .008]], 6, rgb("b9d3e6"), sm=False)
    for i in range(5): s.tube([[(0, 0, -.25 + i * .09), .042, .042], [(0, 0, -.19 + i * .09), .042, .042]], 6, ROPE)

# ------------------------------------------------------------------ light, Blender objects, files
def split(fn, n):
    """Runs fn(i) for i < n on every core (the mesh is shared by fork)."""
    import multiprocessing as mp
    global _fn; _fn = fn
    if n < 4: return [fn(i) for i in range(n)]
    with mp.get_context("fork").Pool() as p: return p.map(_call, range(n), 1)
def _call(i): return _fn(i)

def shade(s, reach=5.0, rays=20, floor=True, skin=.22, deep=.78):
    """Darkens the corners where little sky is seen (rays cast against the mesh itself)."""
    V = np.array(s.v); tree = BVHTree.FromPolygons([Vector(v) for v in V], s.f, epsilon=0.0)
    d = np.random.default_rng(1).normal(size=(400, 3)); d /= np.linalg.norm(d, axis=1)[:, None]; n = len(s.f); parts = 1 if n < 9000 else 24
    def work(part):
        memo = {}; out = []
        for i in range(part * n // parts, (part + 1) * n // parts):
            q = V[list(s.f[i])]; nn = np.cross(q[1] - q[0], q[2] - q[0]); nn /= np.linalg.norm(nn) + 1e-12; mid = q.mean(0); col = []
            for v, c in zip(q, s.c[i]):
                key = (*np.round(v, 2), *np.round(nn, 1))
                if key not in memo:
                    o = v + (mid - v) * .12 + nn * .03; w = d[(int(abs(v[0] * 71 + v[1] * 37 + v[2] * 53)) * 37) % 380:][:rays]
                    w = np.where((w @ nn)[:, None] > 0, w, -w) + nn * .35; w /= np.linalg.norm(w, axis=1)[:, None]; hit = 0; O = Vector(o)
                    for r in w:
                        if floor and r[1] < 0 and o[1] / -r[1] < reach: hit += .55 * (1 - o[1] / -r[1] / reach); continue
                        h = tree.ray_cast(O, Vector(r), reach)
                        if h[0] is not None and h[3] > skin: hit += 1 - (h[3] / reach) ** .8
                    memo[key] = hit / len(w)
                a = memo[key] * (.3 if i in s.open else 1); col.append(np.asarray(c) * (1 - deep * a) * np.array([1, 1 - .10 * a, 1 - .14 * a]))
            out.append(col)
        return out
    s.c = [c for part in split(work, parts) for c in part]; print("shade", n, "faces"); return tree

KINDS = ["paint", "boulder", "wet", "marble", "ruin", "carve", "split"]       # the same order as TrojanMap.KINDS

def to_object(s, name, pick=None):
    idx = range(len(s.f)) if pick is None else pick
    # all stones of one field cell go out as one piece, each face naming its sheet by u: one draw instead of six
    if name.startswith(("f_", "sea")) and any(s.mat[i] in KINDS[1:] for i in idx):
        for i in idx:
            if s.mat[i] in KINDS: s.uv[i] = [((KINDS.index(s.mat[i]) + .5) / 8, .5)] * len(s.f[i]); s.mat[i] = "stones"
    remap = {}; vs, fs, keep = [], [], []
    for i in idx:
        t = []
        for k in s.f[i]:
            if k not in remap: remap[k] = len(vs); x, y, z = s.v[k]; vs.append((x, -z, y))
            t.append(remap[k])
        if len(set(t)) == len(t): fs.append(t); keep.append(i)
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); idx = keep
    names = []
    for i in idx:
        if s.mat[i] not in names: names.append(s.mat[i])
    for n in names: me.materials.append(bpy.data.materials.get(n) or material(n))
    me.polygons.foreach_set("material_index", [names.index(s.mat[i]) for i in idx]); me.polygons.foreach_set("use_smooth", [s.sm[i] for i in idx])
    col = np.array([c for i in idx for c in s.c[i]]).clip(0, 1); lin = np.where(col <= .04045, col / 12.92, ((col + .055) / 1.055) ** 2.4)
    at = me.color_attributes.new("Color", "BYTE_COLOR", "CORNER"); at.data.foreach_set("color", np.concatenate([lin, np.array([s.who[i] / 255 for i in idx for _ in s.c[i]])[:, None]], 1).ravel())
    uv = me.uv_layers.new(name="UVMap"); uv.data.foreach_set("uv", np.array([(u, 1 - v) for i in idx for u, v in s.uv[i]], float).ravel())
    me.update()
    if any(i in s.nm for i in idx):
        N = np.zeros((len(me.loops), 3), np.float32); me.corner_normals.foreach_get("vector", N.ravel()) if False else None; N = np.array([q.vector for q in me.corner_normals], np.float32); k = 0
        for i in idx:
            n = len(s.f[i])
            if i in s.nm: N[k:k + n] = s.nm[i][:, (0, 2, 1)] * (1, -1, 1)
            k += n
        me.normals_split_custom_set(N.tolist())
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o

def material(n):
    m = bpy.data.materials.new(n); m.use_nodes = True; nt = m.node_tree; a = nt.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Color"
    nt.links.new(a.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"]); nt.nodes["Principled BSDF"].inputs["Roughness"].default_value = 1; m.use_backface_culling = n != "leaf"; return m

def save(name, obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    p = "%s/%s.glb" % (OUT, name); bpy.ops.export_scene.gltf(filepath=p, export_format="GLB", use_selection=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False)
    print("MADE", name, sum(len(f.vertices) - 2 for o in obs for f in o.data.polygons), "triangles", os.path.getsize(p) // 1024, "KB")
    for o in obs: bpy.data.objects.remove(o)

if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n, fn in (("horse", horse), ("cart", cart), ("wheel", wheel), ("spear", spear), ("sheep", sheep), ("sheep_head", sheep_head), ("brazier", brazier), ("bollard", bollard), ("ship", lambda s: ship(s, 0, 0, 0)), ("thicket_0", lambda s: thicket(s, 5)), ("thicket_1", lambda s: thicket(s, 9, True)), ("door_blue", lambda s: door(s, -1)), ("door_red", lambda s: door(s, 1))):
        s = Shape(); fn(s); shade(s, floor=False, reach=1.6 if n != "horse" else 2.2, skin=0, deep=.5 if n in ("wheel", "cart") else .32 if "thicket" in n else .7); save(n, [to_object(s, n)])
    if "props" in sys.argv: sys.exit()
    s = Shape(); field(s); tree = shade(s)
    # the sky each spot of the ground sees: soft shade under trees, towers and walls
    N = 2.; gw, gh = int((GX1 - GX0) * N), int((GZ1 - GZ0) * N); g = np.random.default_rng(2); d = g.normal(size=(18, 3)); d[:, 1] = abs(d[:, 1]) + .25; d /= np.linalg.norm(d, axis=1)[:, None]; ao = np.zeros((gh, gw), np.float32)
    dirs = [Vector(q) for q in d]
    def row(j):
        out = np.zeros(gw, np.float32)
        for i in range(gw):
            o = Vector((GX0 + (i + .5) / N, .12, GZ0 + (j + .5) / N))
            for w in dirs:
                h = tree.ray_cast(o, w, 6.)
                if h[0] is not None: out[i] += 1 - h[3] / 6.
        return out / len(dirs)
    ao = np.array(split(row, gh), np.float32)
    np.save("/tmp/trojan_ao.npy", ao)          # so the ground alone can be painted again (trojan_ground.py)
    sys.path.insert(0, HERE); import trojan_ground; trojan_ground.paint(OUT, ao, ROADS, TRAILS, RIVER, (GX0, GX1, GZ0, GZ1))
    land(s)
    cells = {}
    for i, f in enumerate(s.f):
        x, _, z = np.mean([s.v[k] for k in f], 0); k = "land_%d" % (x > 0) if s.mat[i] in ("ground", "far") else ("sea_%d" % (x > 0) if z < -66 else "f_%d_%d" % (int((x + 240) // 30), int((z + 90) // 32)))
        if s.mat[i] not in ("ground", "far"):    # what the camera may have to look through stands by itself (scripts/occlusion_fader.gd)
            if abs(abs(z) - 15) < 3.5 and 30.6 < abs(x) < 46.6: k = "tower_%d" % ((x > 0) * 2 + (z > 0))
            elif math.hypot(abs(x) - 44, z + 41) < 3.4: k = "gateway_%d" % (x > 0)
            elif 83.5 < abs(x) < 91.5 and abs(z) < 21: k = "front_%d" % ((x > 0) * 2 + (z > 0))
        cells.setdefault(k, []).append(i)
    save("field", [to_object(s, k, v) for k, v in sorted(cells.items())])
    with open(os.path.join(HERE, "../scripts/b3d/trojan_layout.gd"), "w") as f:
        f.write("class_name TrojanLayout\n## Written by tools/trojan_blender.py with the map itself: do not edit by hand.\n\n## Round things nobody walks through: x, z, radius.\nconst BLOCKS := [\n")
        for b in BLOCKS: f.write("\tVector3(%.2f, %.2f, %.2f),\n" % b)
        f.write("]\n\n## The stones in the two streams: x, z, radius.\nconst STONES := [\n")
        for b in STONES: f.write("\tVector3(%.2f, %.2f, %.2f),\n" % b)
        f.write("]\n\n## The eastern stream; the western one is its mirror.\nconst RIVER := [\n"); [f.write("\tVector2(%.2f, %.2f),\n" % tuple(p)) for p in R1[::2]]; f.write("]\n\n## The roads of the eastern half, node to node: C plaza, N and S bends, J where they meet, H home.\nconst ROADS := {\n")
        for n, L in (("C>J", MIDDLE), ("N>J", NORTH), ("S>J", SOUTH), ("C>N", TO_N), ("C>S", TO_S)): f.write("\t\"%s\": [%s],\n" % (n, ", ".join("Vector2(%.2f, %.2f)" % tuple(p) for p in L[::2])))
        f.write("}\nconst BRIDGE := Vector2(%.2f, %.2f)\n" % BRIDGE)
        both = lambda l: ", ".join("Vector2(%.2f, %.2f)" % (m * x, z) for x, z in l for m in (-1, 1))
        f.write("\n## The circles and the spear racks; the last four of each stand on the long roads.\nconst RUNES := [%s]\n" % both([(19, -21), (13, 26)] + EXTRA["rune"]))
        f.write("\n## What an ultimate breaks: kind, place, yaw, size, height, its places in BLOCKS. Its number here is the alpha of its corners (255: nothing).\nconst THINGS := [\n")
        for k, x, z, yaw, q, t, b in THINGS: f.write("\t[\"%s\", Vector2(%.2f, %.2f), %.2f, %.2f, %.2f, %s],\n" % (k, x, z, yaw, q, t, b))
        f.write("]\n")
        f.write("const RACKS := [%s, %s]\n" % (both([(82, -11), (82, 11)]), "Vector2(9.5, 17.5), Vector2(-9.5, -17.5), " + both(EXTRA["rack"])))
        f.write("\n## The middles of the bushes men hide in, 1.9 m round.\nconst BUSHES := [%s]\n" % both(BUSHES))
        f.write("\n## Tops of the flag poles: x, y, z, team.\nconst FLAGS := [\n"); [f.write("\tVector4(%.2f, %.2f, %.2f, %d),\n" % q) for q in FLAGS]; f.write("]\n")
