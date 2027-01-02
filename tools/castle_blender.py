"""Builds the pieces of the Arena (courtyard of an Arab castle) in Blender, as GLB files.
Run:  python3 tools/castle_blender.py assets/3d/arena/castle      (needs: pip install bpy)
Pieces: wall, arcade, tower, gate (its two door leaves are objects of their own, hinged), block,
door_small, balcony, lantern, bowl, rack, crate, trough, planter, keep.
Every ring piece looks into the arena along -Y, with its inner face on y = 0 and its
middle on x = 0; the ring has 24 of them, 19 m from the centre. Z is up here.
Material names are plain (stone, wood, brass, glow ...) so the game can recolour them."""
import bpy, bmesh, math, random, sys
OUT = sys.argv[-1]
N = 24                      # pieces in the ring
R = 19.0                    # inner face of the wall
T = 2.6                     # how thick the wall is
H = 7.0                     # wall height without the battlements
TAN = math.tan(math.pi / N)

def lin(hexc):
    """a picture colour (#rrggbb) as Blender's linear colour"""
    out = []
    for i in (1, 3, 5):
        c = int(hexc[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return tuple(out)

COLS = {"stone": "#cfae7e", "stone_light": "#dfc294", "stone_dark": "#a98a63", "shade": "#4a3a33",
    "wood": "#7a5034", "wood_dark": "#4b3124", "wood_light": "#9a6a44", "iron": "#3c3a3e",
    "brass": "#c9973a", "glow": "#ffd27a", "coal": "#ff8a2a", "water": "#4aa7c4", "soil": "#5b4636",
    "steel": "#b9bcc4"}

class B:
    """collects boxes and prisms into one mesh"""
    def __init__(self):
        self.V = []; self.F = []; self.M = []; self.names = []
    def mi(self, name):
        if name not in self.names: self.names.append(name)
        return self.names.index(name)
    def solid(self, bottom, top, m):
        """two rings of the same length, joined by side faces and capped"""
        n = len(bottom); a = len(self.V); k = self.mi(m)
        self.V += list(bottom) + list(top)
        self.F.append(tuple(a + i for i in range(n))[::-1]); self.M.append(k)
        self.F.append(tuple(a + n + i for i in range(n))); self.M.append(k)
        for i in range(n):
            j = (i + 1) % n
            self.F.append((a + i, a + j, a + n + j, a + n + i)); self.M.append(k)
    def box(self, c, s, m, rz=0.0):
        hx, hy = s[0] / 2, s[1] / 2
        cs, sn = math.cos(rz), math.sin(rz)
        ring = [(c[0] + x * cs - y * sn, c[1] + x * sn + y * cs) for x, y in ((-hx, -hy), (hx, -hy), (hx, hy), (-hx, hy))]
        self.solid([(x, y, c[2] - s[2] / 2) for x, y in ring], [(x, y, c[2] + s[2] / 2) for x, y in ring], m)
    def prism(self, poly, z0, z1, m):
        """a footprint [(x, y), ...] raised from z0 to z1"""
        self.solid([(x, y, z0) for x, y in poly], [(x, y, z1) for x, y in poly], m)
    def slab(self, poly_xz, y0, y1, m):
        """an outline drawn on the front [(x, z), ...] pushed from y0 to y1"""
        self.solid([(x, y1, z) for x, z in poly_xz], [(x, y0, z) for x, z in poly_xz], m)
    def cyl(self, c, z0, z1, r0, r1, n, m, a0=0.0):
        self.solid([(c[0] + math.cos(a0 + math.tau * i / n) * r0, c[1] + math.sin(a0 + math.tau * i / n) * r0, z0) for i in range(n)],
            [(c[0] + math.cos(a0 + math.tau * i / n) * r1, c[1] + math.sin(a0 + math.tau * i / n) * r1, z1) for i in range(n)], m)
    def rod(self, a, b, r, m, n=5):
        """a thin bar from point a to point b"""
        d = [b[i] - a[i] for i in range(3)]; L = math.sqrt(sum(x * x for x in d)); d = [x / L for x in d]
        up = (0, 0, 1) if abs(d[2]) < 0.9 else (1, 0, 0)
        u = [d[1] * up[2] - d[2] * up[1], d[2] * up[0] - d[0] * up[2], d[0] * up[1] - d[1] * up[0]]
        ul = math.sqrt(sum(x * x for x in u)); u = [x / ul for x in u]
        v = [d[1] * u[2] - d[2] * u[1], d[2] * u[0] - d[0] * u[2], d[0] * u[1] - d[1] * u[0]]
        ring = [[math.cos(math.tau * i / n) * r * u[k] + math.sin(math.tau * i / n) * r * v[k] for k in range(3)] for i in range(n)]
        self.solid([tuple(a[k] + p[k] for k in range(3)) for p in ring], [tuple(b[k] + p[k] for k in range(3)) for p in ring], m)
    def obj(self, name, origin=(0, 0, 0)):
        me = bpy.data.meshes.new(name)
        me.from_pydata([(x - origin[0], y - origin[1], z - origin[2]) for x, y, z in self.V], [], self.F); me.update()
        for n in self.names: me.materials.append(MATS[n])
        for p, k in zip(me.polygons, self.M): p.material_index = k
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); o.location = origin
        return o

MATS = {}
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()
    for n, h in COLS.items():
        m = bpy.data.materials.new(n); m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*lin(h), 1)
        b.inputs["Roughness"].default_value = 0.45 if n in ("brass", "steel", "water") else 0.95
        if n in ("glow", "coal"):
            b.inputs["Emission Color"].default_value = (*lin(h), 1); b.inputs["Emission Strength"].default_value = 1.6
        MATS[n] = m

def finish(name):
    tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath="%s/%s.glb" % (OUT, name), export_format="GLB", export_apply=True)
    print("MADE", name, "tris", tris)

def half(y):
    """half the width of a ring piece, y metres behind its inner face"""
    return (R + y) * TAN

def arch(h, zs, k=0.3, n=5):
    """a pointed arch over an opening 2h wide that springs at zs: points left to right"""
    Rr = h * (1 + k)
    top = math.sqrt(Rr * Rr - (h * k) ** 2)
    a1 = math.atan2(top, -h * k)            # the angle of the apex seen from the right-hand centre
    left = []
    for i in range(n + 1):
        a = math.pi + (a1 - math.pi) * i / n
        left.append((h * k + math.cos(a) * Rr, zs + math.sin(a) * Rr))
    return left + [(-x, z) for x, z in reversed(left[:-1])]

def arch_fill(b, cx, h, zs, ztop, y0, y1, m):
    """the wall above an arched opening: from the arch up to ztop"""
    pts = arch(h, zs)
    for (xa, za), (xb, zb) in zip(pts[:-1], pts[1:]):
        b.slab([(cx + xa, za), (cx + xb, zb), (cx + xb, ztop), (cx + xa, ztop)], y0, y1, m)

def arch_band(b, cx, h, zs, y0, y1, m, wide=0.32):
    """the ring of lighter stones round an arch, and the two jambs under it"""
    pts = arch(h, zs); out = arch(h + wide, zs)
    for i in range(len(pts) - 1):
        b.slab([(cx + pts[i][0], pts[i][1]), (cx + pts[i + 1][0], pts[i + 1][1]), (cx + out[i + 1][0], out[i + 1][1]), (cx + out[i][0], out[i][1])], y0, y1, m)
    for s in (-1, 1):
        b.box((cx + s * (h + wide / 2), (y0 + y1) / 2, zs / 2), (wide, y1 - y0, zs), m)

def merlons(b, y, z, rnd=None, count=4, deep=0.55, tall=0.85, w=None):
    w = half(y) * 2 if w is None else w
    step = w / count
    for i in range(count):
        b.box((-w / 2 + step * (i + 0.5), y, z + tall / 2), (step * 0.58, deep, tall), "stone_light" if i % 2 else "stone")

def bricks(b, rnd, x0, x1, z0, z1, count, y=0.0):
    """a few stones that stand a finger proud of the wall, lighter or darker than it"""
    for _ in range(count):
        w = rnd.uniform(0.55, 0.95); hh = rnd.uniform(0.26, 0.36)
        b.box((rnd.uniform(x0 + w / 2, x1 - w / 2), y - 0.03, rnd.uniform(z0 + hh, z1 - hh)), (w, 0.1, hh), rnd.choice(["stone_light", "stone_dark", "stone_dark"]))

def body(b, z0, z1, y0=0.0, y1=T, m="stone"):
    b.prism([(-half(y0), y0), (half(y0), y0), (half(y1), y1), (-half(y1), y1)], z0, z1, m)

# ------------------------------------------------------------------ plain wall
def wall():
    reset(); b = B(); rnd = random.Random(7)
    body(b, 0, H)
    body(b, 0, 0.7, -0.14, 0.2, "stone_dark")            # the foot of the wall
    body(b, 5.6, 5.85, -0.1, 0.2, "stone_light")          # a string course
    body(b, H, H + 0.22, -0.12, T + 0.12, "stone_light")  # the walk on top
    merlons(b, 0.18, H + 0.22); merlons(b, T - 0.18, H + 0.22)
    bricks(b, rnd, -2.3, 2.3, 0.9, 5.4, 7)
    b.obj("wall"); finish("wall")

# ------------------------------------------------------------------ two storeys of arches
def arcade():
    reset(); b = B(); rnd = random.Random(11)
    w = half(0)
    deep = 1.9
    body(b, 0, H, deep, T, "stone_dark")                  # the gallery's back wall, in shade
    body(b, 3.45, 3.75, 0, deep)                          # the upper floor
    body(b, 3.45, 3.78, -0.1, 0.25, "stone_light")
    body(b, 6.75, H, 0, deep)                             # roof of the gallery
    body(b, H, H + 0.22, -0.12, T + 0.12, "stone_light")
    merlons(b, 0.18, H + 0.22); merlons(b, T - 0.18, H + 0.22)
    hb = 0.93                                             # half an arch opening
    for floor_z, zs, ztop in ((0.0, 2.05, 3.45), (3.75, 5.2, 6.75)):
        for cx in (-w / 2, w / 2):
            arch_fill(b, cx, hb, zs, ztop, 0.0, 0.5, "stone")
            arch_band(b, cx, hb, zs, -0.06, 0.0, "stone_light", 0.16) if floor_z else None
        # piers: one in the middle, half a one at each side
        for px, pw in ((0.0, w - 2 * hb), (-w + (w / 2 - hb) / 2, w / 2 - hb), (w - (w / 2 - hb) / 2, w / 2 - hb)):
            b.box((px, 0.25, (floor_z + ztop) / 2), (pw, 0.5, ztop - floor_z), "stone")
            b.box((px, 0.22, zs + 0.06), (pw + 0.1, 0.6, 0.16), "stone_light")      # the capital
            if floor_z == 0.0:
                b.box((px, 0.22, 0.2), (pw + 0.12, 0.62, 0.4), "stone_dark")
    # the wooden rail of the upper gallery
    for cx in (-w / 2, w / 2):
        b.box((cx, 0.3, 3.75 + 0.86), (2 * hb, 0.1, 0.1), "wood_dark")
        b.box((cx, 0.3, 3.75 + 0.2), (2 * hb, 0.07, 0.07), "wood_dark")
        for i in range(6):
            b.box((cx - hb + 2 * hb * (i + 0.5) / 6, 0.3, 3.75 + 0.45), (0.07, 0.07, 0.8), "wood")
    # a bench and a door in the shade of the lower gallery
    b.box((-w / 2, deep - 0.06, 1.15), (1.1, 0.12, 2.3), "wood_dark")
    b.box((-w / 2, deep - 0.1, 1.15), (0.9, 0.1, 2.1), "wood")
    b.box((w / 2, deep - 0.35, 0.45), (1.5, 0.45, 0.1), "wood")
    for s in (-1, 1):
        b.box((w / 2 + s * 0.6, deep - 0.35, 0.22), (0.1, 0.4, 0.44), "wood_dark")
    bricks(b, rnd, -2.2, 2.2, 6.8, 7.0, 0)
    b.obj("arcade"); finish("arcade")

# ------------------------------------------------------------------ tower
def tower(name="tower", r=2.75, tall=10.6, n=12):
    reset(); b = B(); rnd = random.Random(3)
    a0 = -math.pi / 2 - math.pi / n                       # a flat side looks into the arena
    c = (0, 0)
    b.cyl(c, 0, 0.8, r + 0.18, r + 0.12, n, "stone_dark", a0)
    b.cyl(c, 0.8, tall, r, r * 0.97, n, "stone", a0)
    b.cyl(c, tall, tall + 0.35, r * 0.97, r + 0.32, n, "stone_light", a0)     # the crown leans out
    b.cyl(c, tall + 0.35, tall + 0.75, r + 0.32, r + 0.32, n, "stone", a0)
    b.cyl(c, tall + 0.75, tall + 0.8, r + 0.1, r + 0.1, n, "stone_dark", a0)
    for i in range(14):
        a = math.tau * i / 14
        b.box((math.cos(a) * (r + 0.1), math.sin(a) * (r + 0.1), tall + 0.75 + 0.42), (0.72, 0.5, 0.85), "stone_light" if i % 2 else "stone", a + math.pi / 2)
    flat = r * math.cos(math.pi / n)                      # distance of a flat side from the middle
    for i in range(n):
        a = math.tau * i / n - math.pi / 2                # the middle of each flat side; side 0 looks along -y
        ux, uy = math.cos(a), math.sin(a)
        rot = a + math.pi / 2
        if i % 2 == 0:
            b.box((ux * (flat - 0.02), uy * (flat - 0.02), 4.6), (0.22, 0.12, 1.0), "shade", rot)      # arrow slit
            b.box((ux * (flat - 0.05), uy * (flat - 0.05), tall - 1.75), (0.5, 0.14, 1.0), "shade", rot)   # window under the crown
            b.box((ux * (flat - 0.04), uy * (flat - 0.04), tall - 1.2), (0.34, 0.14, 0.24), "shade", rot)
            b.box((ux * flat, uy * flat, tall - 2.32), (0.7, 0.2, 0.12), "stone_light", rot)
    for _ in range(16):
        i = rnd.randrange(n); a = math.tau * i / n - math.pi / 2
        z = rnd.uniform(1.2, tall - 2.8)
        if i % 2 == 0 and 3.8 < z < 5.4: continue
        w = rnd.uniform(0.5, 0.8)
        b.box((math.cos(a) * flat, math.sin(a) * flat, z), (w, 0.1, 0.3), rnd.choice(["stone_light", "stone_dark"]), a + math.pi / 2)
    b.obj(name); finish(name)

# ------------------------------------------------------------------ the gate
GATE_H = 1.75               # half the doorway
GATE_ZS = 3.0               # where its arch springs
GATE_W = 9.4                # the gatehouse is wider than one ring piece: it stands in front of its neighbours
GATE_D = 3.6
def gate():
    reset(); b = B(); rnd = random.Random(5)
    top = H + 1.9
    w = GATE_W / 2
    pts = arch(GATE_H, GATE_ZS)
    for s in (-1, 1):                                     # two piers and the wall over the arch
        b.box((s * (GATE_H + w) / 2, GATE_D / 2, top / 2), (w - GATE_H, GATE_D, top), "stone")
        b.box((s * (GATE_H + 0.42 + w) / 2, 0.0, 0.35), (w - GATE_H - 0.42, 0.3, 0.7), "stone_dark")
        b.box((s * (w - 0.18), -0.06, top / 2), (0.36, 0.14, top), "stone_light")          # corner stones
        b.box((s * 3.05, -0.03, top - 1.05), (0.5, 0.12, 0.5), "shade")                    # a small window
        b.box((s * 3.05, -0.05, top - 1.38), (0.74, 0.16, 0.1), "stone_light")
    arch_fill(b, 0, GATE_H, GATE_ZS, top, 0.0, GATE_D, "stone")
    arch_band(b, 0, GATE_H, GATE_ZS, -0.16, 0.0, "stone_light", 0.42)
    b.box((0, 0.0, top - 2.2), (GATE_W, 0.2, 0.22), "stone_light")
    b.box((0, GATE_D / 2, top + 0.11), (GATE_W + 0.3, GATE_D + 0.3, 0.22), "stone_light")
    merlons(b, 0.2, top + 0.22, count=8, w=GATE_W); merlons(b, GATE_D - 0.2, top + 0.22, count=8, w=GATE_W)
    for s in (-1, 1):
        for k in range(3):
            b.box((s * (w - 0.1), 0.9 + k * 0.9, top + 0.22 + 0.42), (0.55, 0.52, 0.85), "stone")
    bricks(b, rnd, -w + 0.5, -GATE_H - 0.7, 1.0, top - 2.6, 5); bricks(b, rnd, GATE_H + 0.7, w - 0.5, 1.0, top - 2.6, 5)
    # the passage behind the doors, dark inside, with a far arch in the evening light
    L = 7.0
    b.box((0, GATE_D + L / 2, -0.05), (2 * GATE_H + 0.8, L, 0.1), "stone_dark")
    for s in (-1, 1):
        b.box((s * (GATE_H + 0.3), GATE_D + L / 2, 3.0), (0.4, L, 6.0), "shade")
    b.box((0, GATE_D + L / 2, 5.6), (2 * GATE_H + 0.8, L, 0.4), "shade")
    b.box((0, GATE_D + L + 0.1, 3.0), (2 * GATE_H + 0.8, 0.2, 6.0), "shade")
    b.slab([(-0.75, 0.0)] + arch(0.75, 1.9) + [(0.75, 0.0)], GATE_D + L - 0.06, GATE_D + L + 0.02, "stone_dark")
    b.obj("gate")
    # the iron grille behind the doors: an object of its own, down here; the game draws it up
    g = B()
    for i in range(8):
        g.box((-GATE_H + 2 * GATE_H * (i + 0.5) / 8, 1.2, 2.3), (0.07, 0.07, 4.6), "iron")
        g.box((-GATE_H + 2 * GATE_H * (i + 0.5) / 8, 1.2, 0.06), (0.12, 0.12, 0.14), "steel")
    for k in range(7):
        g.box((0, 1.2, 0.5 + k * 0.62), (2 * GATE_H, 0.07, 0.07), "iron")
    g.obj("grille", (0, 1.2, 0))
    # the two leaves: origin on the hinge, so the game can swing them
    for s, nm in ((-1, "door_l"), (1, "door_r")):
        d = B()
        hp = [(x, z) for x, z in pts if (x <= 0.001 if s < 0 else x >= -0.001)]
        if s < 0: outline = [(-GATE_H, 0.0)] + hp + [(0.0, 0.0)]
        else: outline = [(0.0, 0.0)] + hp + [(GATE_H, 0.0)]
        d.slab(outline, 0.3, 0.44, "wood")
        for i in range(4):                                # planks: thin dark lines
            x = s * GATE_H * (i + 1) / 5
            d.box((x, 0.29, 1.5), (0.035, 0.03, 3.0), "wood_dark")
        for z in (0.55, 1.7, 2.85):                       # iron bands with studs
            d.box((s * GATE_H / 2, 0.275, z), (GATE_H - 0.12, 0.05, 0.2), "iron")
            for i in range(5):
                d.cyl((s * GATE_H * (i + 0.5) / 5, 0.0), 0, 0, 0, 0, 3, "steel") if False else None
                d.box((s * GATE_H * (i + 0.5) / 5, 0.24, z), (0.09, 0.05, 0.09), "steel")
        d.box((s * 0.22, 0.24, 1.25), (0.1, 0.1, 0.34), "brass")       # the ring handle
        d.obj(nm, (s * GATE_H, 0.37, 0.0))
    finish("gate")

# ------------------------------------------------------------------ a small side door
def door_small():
    reset(); b = B()
    h = 0.72; zs = 1.7
    pts = arch(h, zs)
    arch_band(b, 0, h, zs, -0.14, 0.02, "stone_light", 0.22)
    b.slab([(-h, 0.0)] + pts + [(h, 0.0)], -0.05, 0.02, "wood_dark")
    for i in range(3):
        b.box((-h + 2 * h * (i + 1) / 4, -0.06, 0.95), (0.03, 0.03, 1.9), "wood")
    for z in (0.5, 1.5):
        b.box((0, -0.07, z), (2 * h - 0.06, 0.04, 0.13), "iron")
    b.box((0.4, -0.1, 1.05), (0.08, 0.08, 0.2), "brass")
    b.box((0, -0.1, 0.06), (2 * h + 0.5, 0.3, 0.12), "stone_dark")
    b.obj("door_small"); finish("door_small")

# ------------------------------------------------------------------ the lattice balcony
def balcony():
    reset(); b = B()
    w, d, hh = 2.5, 1.05, 2.3                            # hangs on the wall: back on y = 0, floor at z = 0
    b.box((0, -d / 2, 0.06), (w + 0.2, d + 0.1, 0.12), "wood_dark")
    b.box((0, -d / 2, hh), (w + 0.3, d + 0.15, 0.16), "wood_dark")
    b.box((0, -d / 2, hh + 0.14), (w + 0.1, d + 0.05, 0.12), "wood")
    for sx in (-1, 1):
        for y in (-d, -0.02):
            b.box((sx * w / 2, y, hh / 2), (0.14, 0.14, hh), "wood_dark")
    def panel(cx, cy, along, wide):
        # a dark board behind, a lighter grid in front, a solid skirt below
        ax, ay = along
        nx, ny = ay, -ax
        rot = math.atan2(ay, ax)
        b.box((cx, cy, hh / 2), (wide, 0.04, hh - 0.2), "shade", rot)
        b.box((cx + nx * 0.04, cy + ny * 0.04, 0.42), (wide, 0.06, 0.6), "wood", rot)
        for i in range(1, 6):
            t = -wide / 2 + wide * i / 6
            b.box((cx + ax * t + nx * 0.04, cy + ay * t + ny * 0.04, 1.42), (0.05, 0.05, 1.4), "wood_light", rot)
        for i in range(1, 6):
            b.box((cx + nx * 0.045, cy + ny * 0.045, 0.72 + 1.4 * i / 6), (wide, 0.05, 0.05), "wood_light", rot)
    panel(0, -d, (1, 0), w - 0.14)
    panel(-w / 2, -d / 2, (0, 1), d - 0.14)
    panel(w / 2, -d / 2, (0, -1), d - 0.14)
    for sx in (-1, 1):                                   # the two brackets under it
        b.rod((sx * (w / 2 - 0.3), -0.02, -0.75), (sx * (w / 2 - 0.3), -d + 0.1, 0.0), 0.07, "wood_dark", 4)
        b.box((sx * (w / 2 - 0.3), -0.05, -0.4), (0.14, 0.1, 0.8), "wood_dark")
    b.obj("balcony"); finish("balcony")

# ------------------------------------------------------------------ lanterns and fire
def lantern():
    reset(); b = B()
    # hangs from an arm on the wall: the wall is y = 0, the arm's foot is the origin
    b.box((0, -0.02, 0), (0.16, 0.06, 0.4), "iron")
    b.rod((0, 0, 0.12), (0, -0.85, 0.12), 0.035, "iron", 4)
    b.rod((0, -0.02, -0.16), (0, -0.55, 0.1), 0.028, "iron", 4)
    for i in range(4):
        b.box((0, -0.8, 0.04 - i * 0.13), (0.05, 0.05, 0.1), "iron", 0.78 * (i % 2))
    z = -0.5
    c = (0, -0.8)
    b.cyl(c, z - 0.02, z + 0.16, 0.2, 0.03, 6, "brass")
    b.cyl(c, z - 0.06, z - 0.02, 0.22, 0.22, 6, "brass")
    b.cyl(c, z - 0.46, z - 0.06, 0.13, 0.17, 6, "glow")
    b.cyl(c, z - 0.52, z - 0.46, 0.19, 0.19, 6, "brass")
    b.cyl(c, z - 0.64, z - 0.52, 0.03, 0.14, 6, "brass")
    for i in range(6):
        a = math.tau * (i + 0.5) / 6 + math.pi / 6
        b.rod((c[0] + math.cos(a) * 0.14, c[1] + math.sin(a) * 0.14, z - 0.46), (c[0] + math.cos(a) * 0.18, c[1] + math.sin(a) * 0.18, z - 0.06), 0.016, "brass", 3)
    b.obj("lantern"); finish("lantern")

def bowl():
    reset(); b = B()
    c = (0, 0)
    up = 0.62                                            # it stands on a tall iron stool
    b.cyl(c, 0.62 + up, 0.7 + up, 0.2, 0.46, 8, "iron")
    b.cyl(c, 0.7 + up, 0.92 + up, 0.46, 0.62, 8, "iron")
    b.cyl(c, 0.92 + up, 0.97 + up, 0.66, 0.66, 8, "iron")
    b.cyl(c, 0.9 + up, 0.99 + up, 0.5, 0.42, 8, "coal")
    for i in range(4):
        a = math.tau * i / 4 + 0.5
        b.rod((math.cos(a) * 0.5, math.sin(a) * 0.5, 0.0), (math.cos(a) * 0.3, math.sin(a) * 0.3, 0.68 + up), 0.04, "iron", 4)
        b.box((math.cos(a) * 0.5, math.sin(a) * 0.5, 0.03), (0.14, 0.14, 0.06), "iron", a)
    b.cyl(c, 0.42, 0.46, 0.44, 0.44, 8, "iron")
    b.cyl(c, 0.95, 0.99, 0.37, 0.37, 8, "iron")
    b.obj("bowl"); finish("bowl")

# ------------------------------------------------------------------ props at the foot of the wall
def rack():
    reset(); b = B()
    for sx in (-1, 1):
        b.rod((sx * 0.95, -0.45, 0), (sx * 0.95, 0.05, 1.5), 0.05, "wood", 4)
        b.rod((sx * 0.95, 0.45, 0), (sx * 0.95, 0.05, 1.5), 0.05, "wood", 4)
    b.rod((-1.05, 0.05, 1.45), (1.05, 0.05, 1.45), 0.045, "wood_dark", 4)
    b.rod((-1.0, -0.3, 0.45), (1.0, -0.3, 0.45), 0.04, "wood_dark", 4)
    for i in range(3):
        x = -0.5 + i * 0.5
        b.rod((x, -0.42, 0.02), (x, 0.12, 2.25), 0.028, "wood_light", 4)
        b.cyl((x, 0.16), 2.25, 2.62, 0.075, 0.0, 4, "steel")
    for sx in (-1, 1):                                   # two round shields lean on the lower bar
        cx, cy, cz = sx * 0.5, -0.44, 0.5
        for r0, r1, y0, y1, m in ((0.44, 0.44, 0.0, 0.05, "wood_dark"), (0.37, 0.34, 0.05, 0.09, "steel"), (0.12, 0.05, 0.09, 0.17, "brass")):
            ring0 = [(cx + math.cos(math.tau * i / 10) * r0, cy - y0, cz + math.sin(math.tau * i / 10) * r0) for i in range(10)]
            ring1 = [(cx + math.cos(math.tau * i / 10) * r1, cy - y1, cz + math.sin(math.tau * i / 10) * r1) for i in range(10)]
            b.solid(ring0, ring1, m)
    b.obj("rack"); finish("rack")

def crate():
    reset(); b = B()
    s = 0.9
    b.box((0, 0, s / 2), (s - 0.08, s - 0.08, s - 0.08), "wood")
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box((sx * (s / 2 - 0.05), sy * (s / 2 - 0.05), s / 2), (0.1, 0.1, s), "wood_dark")
        for z in (0.05, s - 0.05):
            b.box((sx * (s / 2 - 0.05), 0, z), (0.1, s, 0.1), "wood_dark")
            b.box((0, sx * (s / 2 - 0.05), z), (s, 0.1, 0.1), "wood_dark")
    for sy in (-1, 1):
        b.rod((-s / 2 + 0.08, sy * (s / 2 - 0.03), 0.1), (s / 2 - 0.08, sy * (s / 2 - 0.03), s - 0.1), 0.04, "wood_dark", 4)
    b.obj("crate"); finish("crate")

def trough():
    reset(); b = B()
    L, w, hh = 2.4, 1.0, 0.62
    b.box((0, 0, 0.12), (L, w, 0.24), "stone_dark")
    for sy in (-1, 1):
        b.box((0, sy * (w / 2 - 0.09), hh / 2 + 0.1), (L, 0.18, hh), "stone")
    for sx in (-1, 1):
        b.box((sx * (L / 2 - 0.09), 0, hh / 2 + 0.1), (0.18, w - 0.36, hh), "stone")
    b.box((0, 0, hh + 0.08), (L + 0.08, 0.2, 0.06), "stone_light", 0) if False else None
    b.box((0, 0, hh - 0.05), (L - 0.36, w - 0.36, 0.04), "water")
    b.obj("trough"); finish("trough")

def planter():
    reset(); b = B()
    s = 1.3
    b.box((0, 0, 0.3), (s, s, 0.6), "stone")
    b.box((0, 0, 0.62), (s + 0.12, s + 0.12, 0.12), "stone_light")
    b.box((0, 0, 0.06), (s + 0.1, s + 0.1, 0.12), "stone_dark")
    b.box((0, 0, 0.67), (s - 0.2, s - 0.2, 0.06), "soil")
    b.obj("planter"); finish("planter")

# ------------------------------------------------------------------ the square block with the balcony
def block():
    reset(); b = B(); rnd = random.Random(9)
    top = H + 2.0
    w = half(0) + 0.35
    b.box((0, 1.1, top / 2), (2 * w, 3.8, top), "stone")             # stands 0.8 m out of the wall line
    b.box((0, -0.82, 0.35), (2 * w + 0.1, 0.16, 0.7), "stone_dark")
    for s in (-1, 1):
        b.box((s * (w - 0.18), -0.84, top / 2), (0.36, 0.12, top), "stone_light")
    b.box((0, -0.84, top - 1.6), (2 * w, 0.12, 0.22), "stone_light")
    b.box((0, 1.1, top + 0.11), (2 * w + 0.3, 4.1, 0.22), "stone_light")
    for y in (-0.6, 2.8):
        for i in range(5):
            b.box((-w + 2 * w * (i + 0.5) / 5, y, top + 0.22 + 0.42), (0.68, 0.55, 0.85), "stone_light" if i % 2 else "stone")
    for s in (-1, 1):
        for k in range(2):
            b.box((s * (w - 0.1), 0.55 + k * 1.15, top + 0.22 + 0.42), (0.55, 0.6, 0.85), "stone")
    for i in range(8):
        wd = rnd.uniform(0.55, 0.9)
        b.box((rnd.uniform(-w + 0.8, w - 0.8), -0.82, rnd.uniform(0.9, top - 2.0)), (wd, 0.1, 0.3), rnd.choice(["stone_light", "stone_dark"]))
    b.obj("block"); finish("block")

# ------------------------------------------------------------------ the keep behind the walls
def keep():
    reset(); b = B()
    b.box((0, 0, 7), (11, 9, 14), "stone")
    b.box((0, 0, 14.3), (11.8, 9.8, 0.6), "stone_light")
    for i in range(7):
        for y in (-4.7, 4.7):
            b.box((-5.1 + i * 1.7, y, 15.1), (1.0, 0.6, 1.0), "stone")
    for i in range(5):
        for x in (-5.7, 5.7):
            b.box((x, -3.4 + i * 1.7, 15.1), (0.6, 1.0, 1.0), "stone")
    for i in range(3):
        b.box((-3.0 + i * 3.0, -4.52, 10.5), (0.7, 0.1, 1.5), "shade")
    b.box((7.2, 1.0, 9.5), (4.0, 4.0, 19.0), "stone_dark")
    b.box((7.2, 1.0, 19.3), (4.7, 4.7, 0.6), "stone_light")
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box((7.2 + sx * 1.9, 1.0 + sy * 1.9, 20.1), (0.9, 0.9, 1.0), "stone")
    b.obj("keep"); finish("keep")

for f in (wall, arcade, tower, gate, block, door_small, balcony, lantern, bowl, rack, crate, trough, planter, keep):
    f()
