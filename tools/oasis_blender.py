"""Builds the oasis arena pieces (map chapter 1) in Blender, as GLB files.
Run:  python3 tools/oasis_blender.py assets/3d/map/oasis      (needs: pip install bpy)
Pieces: palm.glb, palm_dead.glb, tent.glb, well.glb, well_dry.glb
Materials carry plain names (cloth_a, cloth_b, leaf, ...) so the game can recolour
a piece for the dark look of the arena. Z is up here; the exporter turns it to Y up."""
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

def box(size, loc, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.object; o.scale = size; o.data.materials.append(m); return o

def cone(r1, r2, d, loc, m, verts=8, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=d, location=loc, rotation=rot)
    o = bpy.context.object; o.data.materials.append(m); return o

def rod(a, b, r, m, verts=5):
    """a thin cylinder from point a to point b"""
    dx, dy, dz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
    L = math.sqrt(dx * dx + dy * dy + dz * dz)
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=L, location=((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2))
    o = bpy.context.object
    o.rotation_euler = (0, math.acos(max(-1, min(1, dz / L))), math.atan2(dy, dx))
    o.data.materials.append(m); return o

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
    bpy.ops.object.join(); o = bpy.context.object; o.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    bpy.ops.export_scene.gltf(filepath="%s/%s.glb" % (OUT, name), export_format="GLB", export_apply=True)
    print("MADE", name, "tris", tris)

# ------------------------------------------------------------------ date palm
def frond(L, up, droop, yaw, wide, m_idx, rnd):
    """One palm leaf: a folded blade with a toothed edge that rises, then hangs."""
    n = 9
    cs, ls, rs = [], [], []
    x = z = 0.0
    ang = up
    for i in range(n + 1):
        t = i / n
        w = wide * math.sin(math.pi * (0.08 + 0.92 * t) ** 0.75) * (1.0 if i % 2 == 0 else 0.62)
        if i == n: w = 0.0
        cs.append((x, 0.0, z)); 
        # the sides hang below the rib; teeth point outward and down
        ls.append((x - 0.05, w, z - 0.32 * w)); rs.append((x - 0.05, -w, z - 0.32 * w))
        ang = up - droop * (t ** 1.3) * 1.0
        x += math.cos(ang) * L / n; z += math.sin(ang) * L / n
    verts = cs + ls + rs
    faces, fm = [], []
    for i in range(n):
        c0, c1 = i, i + 1; l0, l1 = n + 1 + i, n + 2 + i; r0, r1 = 2 * (n + 1) + i, 2 * (n + 1) + i + 1
        faces += [(c0, c1, l1, l0), (c1, c0, r0, r1)]; fm += [m_idx, 1 - m_idx if rnd.random() < 0.25 else m_idx]
    cy, sy = math.cos(yaw), math.sin(yaw)
    verts = [(v[0] * cy - v[1] * sy, v[0] * sy + v[1] * cy, v[2]) for v in verts]
    return verts, faces, fm

def palm(name, dead):
    reset(); rnd = random.Random(7 if dead else 3)
    trunk = mat("trunk", (0.10, 0.09, 0.11) if dead else (0.50, 0.31, 0.16))
    trunk2 = mat("trunk_ring", (0.15, 0.14, 0.16) if dead else (0.62, 0.42, 0.22))
    leaf = mat("leaf", (0.07, 0.07, 0.09) if dead else (0.20, 0.52, 0.17), two=True)
    leaf2 = mat("leaf_light", (0.12, 0.12, 0.14) if dead else (0.33, 0.66, 0.22), two=True)
    date = mat("dates", (0.85, 0.42, 0.10)); date2 = mat("dates_ripe", (0.72, 0.16, 0.08))
    H = 6.6; segs = 10
    x = 0.0; z = 0.0; tilt = 0.0
    for i in range(segs):
        t = i / segs
        h = H / segs
        r = 0.36 - 0.14 * t
        tilt = 0.02 + 0.16 * t if not dead else 0.03 + 0.2 * t
        cx = x + math.sin(tilt) * h / 2; cz = z + math.cos(tilt) * h / 2
        # each ring is wider at its top: the cut leaf bases of a date palm
        cone(r, r * 1.22, h * 1.02, (cx, 0, cz), trunk if i % 2 == 0 else trunk2, verts=7, rot=(0, tilt, i * 0.6))
        x += math.sin(tilt) * h; z += math.cos(tilt) * h
    cone(0.62, 0.3, 0.7, (0.0, 0, 0.3), trunk, verts=7)          # the swollen foot
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.42, location=(x, 0, z + 0.05))
    bpy.context.object.data.materials.append(trunk2)
    nf = 9 if dead else 13
    V, F, M = [], [], []
    for k in range(nf):
        yaw = math.tau * k / nf + rnd.uniform(-0.12, 0.12)
        low = k % 3 == 2
        if dead:
            v, f, fm = frond(rnd.uniform(2.3, 3.0), rnd.uniform(0.1, 0.5), rnd.uniform(1.9, 2.5), yaw, 0.42, k % 2, rnd)
        else:
            v, f, fm = frond(rnd.uniform(3.0, 3.7), 0.15 if low else rnd.uniform(0.6, 0.95), rnd.uniform(1.3, 1.6) if low else rnd.uniform(1.5, 2.0), yaw, 0.62, k % 2, rnd)
        base = len(V)
        V += [(p[0] + x, p[1], p[2] + z) for p in v]; F += [tuple(q + base for q in fc) for fc in f]; M += fm
    if not dead:
        # a short young leaf standing in the heart of the crown
        v, f, fm = frond(1.6, 1.35, 0.5, 0.4, 0.3, 1, rnd); base = len(V)
        V += [(p[0] + x, p[1], p[2] + z) for p in v]; F += [tuple(q + base for q in fc) for fc in f]; M += fm
    from_faces(V, F, [leaf, leaf2], M)
    if not dead:
        for k, yaw in enumerate((0.9, 3.4)):
            bx = x + math.cos(yaw) * 0.42; by = math.sin(yaw) * 0.42
            rod((x, 0, z - 0.1), (bx, by, z - 0.5), 0.035, trunk2)
            for j in range(9):
                bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.13,
                    location=(bx + rnd.uniform(-0.14, 0.14), by + rnd.uniform(-0.14, 0.14), z - 0.55 - 0.1 * j))
                bpy.context.object.data.materials.append(date if (j + k) % 2 == 0 else date2)
    finish(name)

# ------------------------------------------------------------------ desert tent
def tent():
    reset(); rnd = random.Random(5)
    ca = mat("cloth_a", (0.72, 0.19, 0.11), two=True); cb = mat("cloth_b", (0.89, 0.60, 0.22), two=True)
    cw = mat("cloth_wall", (0.58, 0.15, 0.10), two=True)
    dark = mat("inside", (0.10, 0.07, 0.06)); wood = mat("wood", (0.36, 0.22, 0.11)); rope = mat("rope", (0.74, 0.64, 0.44))
    chest = mat("chest", (0.42, 0.44, 0.48))
    LX, LY = 6.6, 5.0       # ridge runs along x; the open front looks to -y
    RIDGE, EAVE = 3.0, 1.55
    nx, ny = 8, 5
    V, F, M = [], [], []
    def roof_z(u, s):
        # s: 0 at the ridge .. 1 at the eave; the cloth sags between its poles
        sag = 0.26 * math.sin(math.pi * s) + 0.1 * abs(math.sin(math.pi * 2 * u)) * s
        return RIDGE - (RIDGE - EAVE) * s - sag
    for side in (-1, 1):
        base = len(V)
        for i in range(nx + 1):
            u = i / nx
            for j in range(ny + 2):
                s = min(j / ny, 1.0)
                over = 0.35 if j == ny + 1 else 0.0       # the hanging edge past the eave
                V.append((-LX / 2 + LX * u, side * (LY / 2 * s + over * 0.6), roof_z(u, s) - over))
        for i in range(nx):
            for j in range(ny + 1):
                a = base + i * (ny + 2) + j; b = a + ny + 2
                F.append((a, b, b + 1, a + 1) if side == 1 else (a, a + 1, b + 1, b)); M.append(i % 2)
    # gable ends and the back wall, the front left open between two short panels
    base = len(V)
    for sx in (-1, 1):
        x = sx * LX / 2 * 0.97
        b0 = len(V)
        V += [(x, -LY / 2, 0), (x, LY / 2, 0), (x, LY / 2, EAVE - 0.05), (x, 0, RIDGE - 0.1), (x, -LY / 2, EAVE - 0.05)]
        F.append((b0, b0 + 1, b0 + 2, b0 + 3, b0 + 4)); M.append(2)
    b0 = len(V)
    V += [(-LX / 2 * 0.97, LY / 2, 0), (LX / 2 * 0.97, LY / 2, 0), (LX / 2 * 0.97, LY / 2, EAVE), (-LX / 2 * 0.97, LY / 2, EAVE)]
    F.append((b0, b0 + 1, b0 + 2, b0 + 3)); M.append(2)
    for sx in (-1, 1):
        b0 = len(V)
        x0, x1 = sx * LX / 2 * 0.97, sx * 1.25
        V += [(x0, -LY / 2, 0), (x1, -LY / 2, 0), (x1 + sx * 0.35, -LY / 2, EAVE), (x0, -LY / 2, EAVE)]
        F.append((b0, b0 + 1, b0 + 2, b0 + 3)); M.append(2)
    from_faces(V, F, [ca, cb, cw], M)
    box((LX * 0.9, LY * 0.9, 0.04), (0, 0, 0.02), dark)                       # the shade inside
    box((LX * 0.5, 0.05, EAVE), (0, LY / 2 - 0.4, EAVE / 2), dark)
    box((0.9, 0.6, 0.5), (0.6, -0.9, 0.25), chest); box((0.94, 0.64, 0.08), (0.6, -0.9, 0.5), wood)
    # poles: three under the ridge poking through, four at the front corners
    for px in (-LX / 2 + 0.2, 0.0, LX / 2 - 0.2):
        rod((px, 0, 0), (px, 0, RIDGE + 0.35), 0.07, wood, verts=6)
    for px in (-LX / 2, -1.3, 1.3, LX / 2):
        rod((px, -LY / 2, 0), (px, -LY / 2, EAVE + 0.12), 0.06, wood, verts=6)
    # guy ropes down to pegs
    for sx in (-1, 1):
        for sy in (-1, 1):
            top = (sx * LX / 2, sy * LY / 2, EAVE)
            peg = (sx * (LX / 2 + 1.5), sy * (LY / 2 + 1.3), 0.0)
            rod(top, peg, 0.02, rope, verts=4)
            rod((peg[0], peg[1], 0), (peg[0] + sx * 0.12, peg[1] + sy * 0.1, 0.35), 0.05, wood, verts=5)
        rod((sx * LX / 2, 0, RIDGE), (sx * (LX / 2 + 2.0), 0, 0.0), 0.02, rope, verts=4)
        rod((sx * (LX / 2 + 2.0), 0, 0), (sx * (LX / 2 + 2.15), 0, 0.35), 0.05, wood, verts=5)
    finish("tent")

# ------------------------------------------------------------------ the well
def well(name, dry):
    reset(); rnd = random.Random(11)
    st = [mat("stone", (0.50, 0.49, 0.48)), mat("stone_light", (0.60, 0.59, 0.57)), mat("stone_dark", (0.40, 0.39, 0.39))]
    wood = mat("wood", (0.40, 0.25, 0.12)); wood2 = mat("wood_light", (0.52, 0.34, 0.18))
    rope = mat("rope", (0.76, 0.64, 0.40)); iron = mat("iron", (0.22, 0.22, 0.24), 0.6)
    water = mat("water", (0.16, 0.58, 0.88), 0.15); pit = mat("pit", (0.04, 0.04, 0.05))
    def ring(r_in, r_out, z0, h, n, shift):
        # a course of separate wedge stones with thin gaps
        for i in range(n):
            a0 = math.tau * (i + shift) / n + 0.012; a1 = math.tau * (i + 1 + shift) / n - 0.012
            ri = r_in; ro = r_out * rnd.uniform(0.985, 1.02); zt = z0 + h * rnd.uniform(0.94, 1.03)
            v = [(math.cos(a0) * ri, math.sin(a0) * ri, z0), (math.cos(a1) * ri, math.sin(a1) * ri, z0),
                 (math.cos(a1) * ro, math.sin(a1) * ro, z0), (math.cos(a0) * ro, math.sin(a0) * ro, z0)]
            v += [(p[0], p[1], zt) for p in v]
            f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
            k = rnd.randrange(3)
            from_faces(v, f, st, [k] * 6)
    # two wide steps of paving stones, then the round wall in three courses
    ring(1.3, 3.3, 0.0, 0.26, 16, 0.0); ring(0.0, 1.32, 0.0, 0.24, 7, 0.3)
    ring(1.3, 2.5, 0.26, 0.26, 13, 0.5)
    for c in range(3):
        ring(0.92, 1.36, 0.52 + c * 0.36, 0.36, 11, 0.5 * c)
    ring(0.86, 1.44, 0.52 + 3 * 0.36, 0.12, 11, 0.25)              # the cap stones
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.93, depth=0.04, location=(0, 0, 0.75 if dry else 1.5))
    bpy.context.object.data.materials.append(pit if dry else water)
    # the frame: two posts, the beam, the roller with its rope, the crank
    for sx in (-1, 1):
        box((0.2, 0.2, 3.3), (sx * 1.62, 0, 1.65 + 0.26), wood, rot=(0, sx * -0.02, 0))
        box((0.3, 0.3, 0.12), (sx * 1.62, 0, 0.32), wood2)
    box((3.9, 0.22, 0.22), (0, 0, 3.55), wood2)
    rod((-1.55, 0, 3.05), (2.05, 0, 3.05), 0.07, wood, verts=6)
    rod((-0.35, 0, 3.05), (0.35, 0, 3.05), 0.17, rope, verts=8)
    rod((2.05, 0, 3.05), (2.05, 0, 2.68), 0.035, iron, verts=5); rod((2.05, 0, 2.68), (2.4, 0, 2.68), 0.035, iron, verts=5)
    for sx in (-1, 1):
        rod((sx * 1.62, -0.14, 3.45), (sx * 1.62, 0.14, 3.62), 0.045, rope, verts=5)      # lashings
    if dry:
        rod((0.05, 0, 3.0), (0.16, 0, 2.05), 0.03, rope, verts=5)                        # the broken rope
        rod((0.16, 0, 2.05), (0.1, 0.05, 1.8), 0.03, rope, verts=5)
    else:
        rod((0.0, 0, 3.0), (0.0, 0, 2.2), 0.03, rope, verts=5)
        cone(0.2, 0.27, 0.42, (0, 0, 2.0), wood2, verts=8)
        bpy.ops.mesh.primitive_torus_add(major_radius=0.25, minor_radius=0.02, major_segments=8, minor_segments=3, location=(0, 0, 2.1))
        bpy.context.object.data.materials.append(iron)
        # the spout and the stone channel that carries the water off the step (to -y)
        box((0.5, 1.5, 0.12), (-0.55, -2.0, 0.5), st[2], rot=(0.19, 0, 0))
        box((0.3, 1.5, 0.05), (-0.55, -2.0, 0.6), water, rot=(0.19, 0, 0))
        for sx in (-1, 1):
            box((0.1, 1.5, 0.2), (-0.55 + sx * 0.22, -2.0, 0.6), st[1], rot=(0.19, 0, 0))
        box((0.3, 0.9, 0.05), (-0.55, -3.1, 0.27), water, rot=(0.42, 0, 0))
    finish(name)

palm("palm", False); palm("palm_dead", True); tent(); well("well", False); well("well_dry", True)
