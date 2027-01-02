"""Builds the Egypt arena pieces (map chapter 2: the temple on the Nile) in Blender, as GLB.
Run:  python3 tools/egypt_blender.py assets/3d/map/egypt      (needs: pip install bpy)
Pieces: column, obelisk, pylon, statue, wall, wall_broken, boat, awning, awning_torn, crate
Materials carry plain names (stone, stone_light, paint_blue, cloth_a, ...) so the game can
recolour a piece for the dark look of the arena. Z is up here; the exporter turns it to Y
up. Pieces stand on the ground with their middle at the origin; their front is -Y."""
import bpy, bmesh, math, random, sys
OUT = sys.argv[-1]

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, rgb, rough=0.95, two=False):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1); b.inputs["Roughness"].default_value = rough
    m.use_backface_culling = not two
    return m

def hexc(h):
    """a hex colour as linear rgb"""
    h = h.lstrip("#")
    def lin(v):
        v /= 255.0
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    return tuple(lin(int(h[i:i + 2], 16)) for i in (0, 2, 4))

def from_faces(verts, faces, mats, face_mat):
    me = bpy.data.meshes.new("m"); me.from_pydata(verts, [], faces); me.update()
    for m in mats: me.materials.append(m)
    for p, k in zip(me.polygons, face_mat): p.material_index = k
    o = bpy.data.objects.new("o", me); bpy.context.scene.collection.objects.link(o); return o

def finish(name):
    obs = [o for o in bpy.data.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join(); bpy.context.object.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    me = bpy.context.object.data
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    bpy.ops.export_scene.gltf(filepath="%s/%s.glb" % (OUT, name), export_format="GLB", export_apply=True)
    print("MADE", name, "tris", tris)

def lathe(profile, n, mats, mi=0, loc=(0, 0, 0), turn=0.0):
    """spins a profile [(radius, height), ...] round the z axis; closes the top"""
    V, F, M = [], [], []
    for r, z in profile:
        for k in range(n):
            a = math.tau * k / n + turn
            V.append((math.cos(a) * r + loc[0], math.sin(a) * r + loc[1], z + loc[2]))
    for i in range(len(profile) - 1):
        for k in range(n):
            a = i * n + k; b = i * n + (k + 1) % n
            F.append((a, b, b + n, a + n)); M.append(mi if not callable(mi) else mi(i, k))
    top = (len(profile) - 1) * n
    F.append(tuple(range(top, top + n))); M.append(mi if not callable(mi) else mi(len(profile) - 2, 0))
    return from_faces(V, F, mats, M)

def taper(w0, d0, w1, d1, z0, z1, loc, m, mats=None, rnd=None, jit=0.0):
    """a block whose top (w1 x d1) is smaller than its foot (w0 x d0): battered walls"""
    x, y = loc
    j = (lambda: rnd.uniform(-jit, jit)) if rnd else (lambda: 0.0)
    V = [(x - w0 / 2 + j(), y - d0 / 2 + j(), z0), (x + w0 / 2 + j(), y - d0 / 2 + j(), z0), (x + w0 / 2 + j(), y + d0 / 2 + j(), z0), (x - w0 / 2 + j(), y + d0 / 2 + j(), z0),
         (x - w1 / 2 + j(), y - d1 / 2 + j(), z1), (x + w1 / 2 + j(), y - d1 / 2 + j(), z1), (x + w1 / 2 + j(), y + d1 / 2 + j(), z1), (x - w1 / 2 + j(), y + d1 / 2 + j(), z1)]
    F = [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7), (3, 2, 1, 0)]
    return from_faces(V, F, [m], [0] * 6)

def block(size, loc, m, rnd=None, jit=0.0, rotz=0.0):
    o = taper(size[0], size[1], size[0], size[1], -size[2] / 2, size[2] / 2, (0, 0), m, rnd=rnd, jit=jit)
    o.location = loc; o.rotation_euler = (0, 0, rotz); return o

def rod(a, b, r, m, verts=5):
    dx, dy, dz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
    L = math.sqrt(dx * dx + dy * dy + dz * dz)
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=L, location=((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2))
    o = bpy.context.object
    o.rotation_euler = (0, math.acos(max(-1, min(1, dz / L))), math.atan2(dy, dx))
    o.data.materials.append(m); return o

STONE = "#d9b27c"; STONE_L = "#e8c892"; STONE_D = "#b98f5e"

def stones():
    return mat("stone", hexc(STONE)), mat("stone_light", hexc(STONE_L)), mat("stone_dark", hexc(STONE_D))

# ---------------------------------------------------------------- column
def column():
    """a papyrus column, 5.2 m: drum base, shaft in four drums, painted bands, flaring capital"""
    reset()
    s, sl, sd = stones()
    pb, pr, pg, py = mat("paint_blue", hexc("#2f4fb0")), mat("paint_red", hexc("#c2452c")), mat("paint_green", hexc("#2f9a58")), mat("paint_gold", hexc("#e0a63a"))
    n = 10
    lathe([(0.78, 0.0), (0.78, 0.22), (0.66, 0.26)], n, [sd])
    # foot: painted zigzag band (blue / green triangles by column)
    lathe([(0.60, 0.26), (0.58, 0.62), (0.57, 0.98)], n, [pb, pg], mi=lambda i, k: (i + k) % 2)
    lathe([(0.575, 0.98), (0.575, 1.06)], n, [pr])
    drums = [(1.06, 1.9), (1.9, 2.75), (2.75, 3.55)]
    for i, (z0, z1) in enumerate(drums):
        lathe([(0.56 - i * 0.012, z0), (0.55 - i * 0.012, z1 - 0.03), (0.53 - i * 0.012, z1)], n, [s if i % 2 == 0 else sl], turn=0.2 * i)
    # neck bands
    lathe([(0.545, 3.55), (0.545, 3.66)], n, [pr])
    lathe([(0.55, 3.66), (0.55, 3.78)], n, [py])
    lathe([(0.545, 3.78), (0.545, 3.90)], n, [pb])
    # the flaring bell, painted petals, and the slab on top
    lathe([(0.54, 3.90), (0.66, 4.25), (0.92, 4.62)], n, [pb, pg, pr, py], mi=lambda i, k: (k % 2) * 2 + i if i < 1 else (1 if k % 2 else 3))
    lathe([(0.95, 4.62), (0.98, 4.74), (0.90, 4.80)], n, [sl])
    lathe([(0.74, 4.80), (0.74, 5.2)], n, [s])
    finish("column")

# ---------------------------------------------------------------- obelisk
def obelisk():
    """a needle of stone with a golden tip, 9.5 m, on a stepped foot"""
    reset()
    s, sl, sd = stones()
    gold = mat("gold", hexc("#f2c23a"), rough=0.45)
    rnd = random.Random(3)
    taper(2.5, 2.5, 2.4, 2.4, 0.0, 0.45, (0, 0), sd)
    taper(1.9, 1.9, 1.8, 1.8, 0.45, 1.0, (0, 0), sl)
    taper(1.3, 1.3, 0.86, 0.86, 1.0, 8.3, (0, 0), s)
    taper(0.86, 0.86, 0.02, 0.02, 8.3, 9.5, (0, 0), gold)
    finish("obelisk")

# ---------------------------------------------------------------- pylon gate
def pylon():
    """the temple front: two battered towers with a cornice, a doorway between them.
    26 m wide, 13 m tall; the way through is 3.4 m wide and 6 m tall."""
    reset()
    s, sl, sd = stones()
    hole = mat("dark", hexc("#3a2c22"))
    rnd = random.Random(11)
    for sx in (-1, 1):
        cx = sx * 7.6
        taper(11.2, 6.0, 9.6, 4.4, 0.0, 11.6, (cx, 0), s)
        # the cornice: a roll, then the flaring lip
        taper(9.8, 4.6, 9.8, 4.6, 11.6, 11.9, (cx, 0), sd)
        taper(9.7, 4.5, 10.8, 5.6, 11.9, 12.9, (cx, 0), sl)
        taper(10.8, 5.6, 10.8, 5.6, 12.9, 13.1, (cx, 0), s)
        # a tall flag slot and a small window on the front and back
        for sy in (-1, 1):
            block((0.55, 0.12, 5.6), (cx - sx * 2.6, sy * 2.78, 4.4), sd)
            block((0.9, 0.12, 0.9), (cx + sx * 0.6, sy * 2.42, 8.6), hole)
        # a few blocks set a shade lighter or darker, so the face is not one flat sheet
        for k in range(9):
            w, h = rnd.uniform(1.2, 2.4), rnd.uniform(0.6, 1.0)
            z = rnd.uniform(1.0, 10.0)
            inset = 2.98 - 0.8 * z / 11.6 * 1.0
            x = cx + rnd.uniform(-3.6, 3.6)
            for sy in (-1, 1):
                block((w, 0.06, h), (x, sy * inset, z), sl if k % 2 else sd)
    # the doorway: jambs, lintel, its own little cornice
    for sx in (-1, 1):
        taper(1.3, 5.0, 1.3, 5.0, 0.0, 6.0, (sx * 2.35, 0), sl)
    taper(6.0, 5.0, 6.0, 5.0, 6.0, 7.1, (0, 0), s)
    taper(6.0, 5.0, 6.8, 5.8, 7.1, 7.8, (0, 0), sl)
    taper(6.8, 5.8, 6.8, 5.8, 7.8, 7.95, (0, 0), sd)
    finish("pylon")

# ---------------------------------------------------------------- seated statue
def statue():
    """a king on his throne, hands on his knees, in big plain blocks; 5.4 m. Faces -Y."""
    reset()
    s, sl, sd = stones()
    taper(3.6, 4.6, 3.4, 4.4, 0.0, 0.5, (0, 0), sd)            # plinth
    taper(2.6, 2.0, 2.5, 1.9, 0.5, 2.3, (0, 0.9), s)           # throne seat
    taper(2.6, 0.6, 2.5, 0.5, 2.3, 3.9, (0, 1.6), s)           # throne back
    for sx in (-1, 1):
        taper(0.62, 0.75, 0.56, 0.7, 0.5, 2.15, (sx * 0.55, -0.55), sl)     # shins
        taper(0.68, 1.5, 0.66, 1.5, 2.15, 2.72, (sx * 0.55, 0.05), sl)      # thighs
        taper(0.7, 0.95, 0.7, 0.6, 0.5, 0.72, (sx * 0.55, -1.0), sl)        # feet
        taper(0.4, 0.42, 0.36, 0.4, 2.9, 4.05, (sx * 1.02, 0.55), sl)       # upper arms
        taper(0.36, 1.1, 0.34, 1.1, 2.72, 2.98, (sx * 0.98, 0.0), sl)       # forearms on the knees
    taper(1.7, 0.85, 1.9, 0.9, 2.72, 4.1, (0, 0.72), sl)       # chest
    taper(0.5, 0.45, 0.46, 0.42, 4.1, 4.32, (0, 0.72), s)      # neck
    taper(0.82, 0.8, 0.74, 0.74, 4.32, 5.1, (0, 0.68), sl)     # head
    # the striped head cloth: a cap, two lappets on the chest, a fall behind
    taper(1.22, 0.9, 1.0, 0.8, 4.78, 5.28, (0, 0.74), s)
    for sx in (-1, 1):
        taper(0.34, 0.3, 0.46, 0.34, 3.72, 4.9, (sx * 0.56, 0.5), s)
    taper(1.2, 0.3, 1.0, 0.3, 4.0, 5.0, (0, 1.2), s)
    taper(0.16, 0.5, 0.12, 0.2, 3.95, 4.36, (0, 0.2), s)       # the chin beard
    finish("statue")

# ---------------------------------------------------------------- low block wall
def wall(broken):
    """a stretch of low wall, 7 m long, 1.5 m tall, three courses and a post at each end"""
    reset()
    s, sl, sd = stones()
    rnd = random.Random(21 if broken else 7)
    mats = [s, sl, sd]
    for course in range(3):
        z = 0.25 + course * 0.5
        x = -3.5 + (0.0 if course % 2 == 0 else -0.45)
        while x < 3.5:
            w = rnd.uniform(0.8, 1.15)
            x0, x1 = max(x, -3.5), min(x + w, 3.5)
            if x1 - x0 > 0.15:
                gone = broken and (x0 > -0.6 + course * 0.75 and x0 < 2.6 - course * 0.2)
                if not gone:
                    block((x1 - x0 - 0.03, 0.72, 0.47), ((x0 + x1) / 2, rnd.uniform(-0.03, 0.03), z), mats[rnd.randrange(3)], rnd, 0.025)
            x += w
    for sx in (-1, 1):
        if broken and sx > 0:
            continue
        block((0.95, 0.95, 1.9), (sx * 3.6, 0, 0.95), sl, rnd, 0.02)
        block((1.1, 1.1, 0.22), (sx * 3.6, 0, 1.98), s, rnd, 0.02)
    if broken:
        for k in range(6):
            block((rnd.uniform(0.5, 0.9), rnd.uniform(0.45, 0.7), rnd.uniform(0.3, 0.45)), (rnd.uniform(0.2, 3.4), rnd.uniform(-1.5, -0.5), 0.18), mats[rnd.randrange(3)], rnd, 0.03, rnd.uniform(0, 3))
    finish("wall_broken" if broken else "wall")

# ---------------------------------------------------------------- reed boat
def boat():
    """a Nile boat with rising ends, 6 m long"""
    reset()
    hull, hull_d, rope = mat("wood", hexc("#a9793f")), mat("wood_dark", hexc("#7c5528")), mat("rope", hexc("#d8c08a"))
    n = 9
    V, F, M = [], [], []
    for i in range(n):
        t = i / (n - 1) * 2 - 1                     # -1 .. 1 along the boat
        x = t * 3.0
        w = 0.78 * (1 - abs(t) ** 2.4) + 0.03       # half width
        rise = 0.95 * abs(t) ** 2.6                 # the ends curl up
        V += [(x, -w, 0.55 + rise), (x, -w * 0.62, 0.12 + rise), (x, 0, 0.0 + rise), (x, w * 0.62, 0.12 + rise), (x, w, 0.55 + rise),
              (x, w * 0.82, 0.5 + rise), (x, 0, 0.22 + rise), (x, -w * 0.82, 0.5 + rise)]
    for i in range(n - 1):
        a, b = i * 8, (i + 1) * 8
        for k in range(8):
            k2 = (k + 1) % 8
            F.append((a + k, b + k, b + k2, a + k2)); M.append(0 if k < 4 else 1)
    from_faces(V, F, [hull, hull_d], M)
    for x in (-1.0, 0.0, 1.0):
        block((0.16, 1.2 - abs(x) * 0.25, 0.08), (x, 0, 0.5), hull_d)
    for x in (-2.55, 2.55):
        block((0.08, 0.22, 0.22), (x, 0, 1.08), rope)
    rod((0.4, 0.1, 0.55), (-1.9, 1.3, 0.9), 0.045, hull_d)       # an oar laid across
    finish("boat")

# ---------------------------------------------------------------- market awning
def awning(torn):
    """a cloth shade on four poles, 4.2 x 3.2 m, sagging in the middle"""
    reset()
    wood = mat("wood", hexc("#7a4f2a")); rope = mat("rope", hexc("#d8c08a"))
    ca, cb = mat("cloth_a", hexc("#2fb7b4"), two=True), mat("cloth_b", hexc("#f6f1e4"), two=True)
    rnd = random.Random(5)
    hx, hy = 2.1, 1.6
    tops = {}
    for sx in (-1, 1):
        for sy in (-1, 1):
            h = 2.55 if sy > 0 else 2.15
            lean = 0.08
            rod((sx * (hx + lean), sy * (hy + lean), 0), (sx * hx, sy * hy, h), 0.07, wood)
            block((0.2, 0.2, 0.12), (sx * hx, sy * hy, h - 0.12), rope)
            tops[(sx, sy)] = h
    nx, ny = 8, 5
    V, F, M = [], [], []
    for j in range(ny + 1):
        for i in range(nx + 1):
            u, v = i / nx, j / ny
            x, y = (u * 2 - 1) * hx, (v * 2 - 1) * hy
            z = tops[(-1, -1)] * (1 - v) + tops[(-1, 1)] * v
            z -= 0.34 * math.sin(math.pi * u) * math.sin(math.pi * v)
            if torn:
                z -= 0.5 * max(0.0, u - 0.55) * (1 - v) + rnd.uniform(-0.04, 0.04)
            V.append((x, y, z))
    for j in range(ny):
        for i in range(nx):
            if torn and ((i in (5, 6) and j in (1, 2)) or (i == 7 and j == 0) or (i == 2 and j == 3)):
                continue
            a = j * (nx + 1) + i
            F.append((a, a + 1, a + nx + 2, a + nx + 1)); M.append(i % 2)
    from_faces(V, F, [ca, cb], M)
    finish("awning_torn" if torn else "awning")

def crate():
    reset()
    w, wd = mat("wood", hexc("#a9793f")), mat("wood_dark", hexc("#7c5528"))
    block((1.0, 1.0, 0.8), (0, 0, 0.4), w)
    for z in (0.08, 0.72):
        block((1.06, 1.06, 0.12), (0, 0, z), wd)
    for sx in (-1, 1):
        for sy in (-1, 1):
            block((0.12, 0.12, 0.8), (sx * 0.5, sy * 0.5, 0.4), wd)
    finish("crate")

column(); obelisk(); pylon(); statue(); wall(False); wall(True); boat(); awning(False); awning(True); crate()
