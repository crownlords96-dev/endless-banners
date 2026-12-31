"""Builds the oasis arena pieces (map chapter 1) in Blender, as GLB files.
Run:  python3 tools/oasis_blender.py assets/3d/map/oasis      (needs: pip install bpy)
Pieces: palm, palm_dead, tent, well, well_dry, walls (six stretches), pole, pole_torn,
jars, jars_broken, bucket, mesa_a, mesa_b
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

def finish(name, join=True):
    obs = [o for o in bpy.data.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if join:
        bpy.ops.object.join(); bpy.context.object.name = name
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
    bpy.ops.export_scene.gltf(filepath="%s/%s.glb" % (OUT, name), export_format="GLB", export_apply=True)
    print("MADE", name, "tris", tris)

def join_as(obs, name):
    """joins some objects into one and puts its origin on the ground under its middle"""
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join(); o = bpy.context.object; o.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    xs = [v.co.x for v in o.data.vertices]; ys = [v.co.y for v in o.data.vertices]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    for v in o.data.vertices: v.co.x -= cx; v.co.y -= cy
    o.location = (cx, cy, 0); return o

def lathe(profile, n, mats, mi=0, loc=(0, 0, 0), skip=None):
    """spins a profile [(radius, height), ...] round the z axis"""
    V, F, M = [], [], []
    for r, z in profile:
        for k in range(n):
            a = math.tau * k / n
            V.append((math.cos(a) * r + loc[0], math.sin(a) * r + loc[1], z + loc[2]))
    for i in range(len(profile) - 1):
        for k in range(n):
            if skip and skip(i, k): continue
            a = i * n + k; b = i * n + (k + 1) % n
            F.append((a, b, b + n, a + n)); M.append(mi if not callable(mi) else mi(i, k))
    return from_faces(V, F, mats, M)

def stone_block(size, loc, rotz, m, rnd, chip=0.0):
    """a block with knocked corners: every corner moved a little, one maybe broken off"""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    hit = rnd.randrange(8) if rnd.random() < chip else -1
    for i, v in enumerate(bm.verts):
        v.co.x *= size[0]; v.co.y *= size[1]; v.co.z *= size[2]
        v.co.x += rnd.uniform(-0.05, 0.05); v.co.y += rnd.uniform(-0.04, 0.04); v.co.z += rnd.uniform(-0.035, 0.035)
        if i == hit:
            v.co.x *= 0.55; v.co.z -= size[2] * (0.45 if v.co.z > 0 else -0.3); v.co.y *= 0.7
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.035, segments=1, affect="EDGES")
    me = bpy.data.meshes.new("b"); bm.to_mesh(me); bm.free(); me.materials.append(m)
    o = bpy.data.objects.new("b", me); bpy.context.scene.collection.objects.link(o)
    o.location = loc; o.rotation_euler = (rnd.uniform(-0.02, 0.02), rnd.uniform(-0.02, 0.02), rotz + rnd.uniform(-0.04, 0.04))
    return o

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
    trunk = mat("trunk", (0.012, 0.011, 0.014) if dead else (0.50, 0.31, 0.16))
    trunk2 = mat("trunk_ring", (0.022, 0.02, 0.026) if dead else (0.62, 0.42, 0.22))
    leaf = mat("leaf", (0.008, 0.008, 0.011) if dead else (0.20, 0.52, 0.17), two=True)
    leaf2 = mat("leaf_light", (0.018, 0.018, 0.022) if dead else (0.33, 0.66, 0.22), two=True)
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
            o = from_faces(v, f, st, [k] * 6)
            bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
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

# ------------------------------------------------------------------ the ring of broken walls
RING = 15.3
STRETCHES = [(-38.0, 30.0), (38.0, 30.0), (-90.0, 36.0), (90.0, 36.0), (-148.0, 44.0), (148.0, 44.0)]
def walls():
    reset(); rnd = random.Random(96)
    ms = [mat("wall", (0.58, 0.38, 0.21)), mat("wall_light", (0.68, 0.47, 0.27)), mat("wall_dark", (0.47, 0.30, 0.17))]
    bw, bh, bd = 1.12, 0.52, 0.8
    for n, (mid, span) in enumerate(STRETCHES):
        obs = []
        mid_r, span_r = math.radians(mid), math.radians(span)
        cols = int(span_r * RING / bw)
        tops = []
        for i in range(cols):
            edge = 1.0 - abs((i + 0.5) / cols - 0.5) * 2.0
            tops.append(max(1, min(5, int(1.0 + edge * 5.4 + rnd.uniform(-0.6, 0.7)))))
        for j in range(5):
            for i in range(cols + (j % 2)):
                # a row is whole only where the rows under it reach this high; odd rows sit half a block along
                c0 = max(0, min(cols - 1, i - (j % 2))); c1 = max(0, min(cols - 1, i))
                if tops[c0] <= j or tops[c1] <= j: continue
                t = (i + 0.5 - 0.5 * (j % 2)) / cols
                a = mid_r + (t - 0.5) * span_r
                top_row = tops[c0] == j + 1 or tops[c1] == j + 1
                r = RING + rnd.uniform(-0.04, 0.04)
                obs.append(stone_block((bw * rnd.uniform(0.9, 0.99), bd * rnd.uniform(0.9, 1.05), bh * 0.97),
                    (math.sin(a) * r, math.cos(a) * r, bh * (j + 0.5)), -a, ms[rnd.randrange(3)], rnd, 0.55 if top_row else 0.08))
        # fallen bricks and rubble at the foot, more at the broken ends
        for k in range(9):
            t = rnd.choice([rnd.uniform(-0.08, 0.2), rnd.uniform(0.8, 1.08), rnd.uniform(0, 1)])
            a = mid_r + (t - 0.5) * span_r
            r = RING + rnd.choice([-1, 1]) * rnd.uniform(0.7, 1.6)
            sz = rnd.uniform(0.25, 0.6)
            o = stone_block((sz, sz * rnd.uniform(0.6, 0.9), sz * rnd.uniform(0.45, 0.8)), (math.sin(a) * r, math.cos(a) * r, sz * 0.25), rnd.uniform(0, 6.28), ms[rnd.randrange(3)], rnd, 0.6)
            o.rotation_euler[0] = rnd.uniform(-0.3, 0.3); obs.append(o)
        join_as(obs, "wall_%d" % n)
    finish("walls", join=False)

# ------------------------------------------------------------------ banner pole
def pole(name, torn):
    reset(); rnd = random.Random(21)
    wood = mat("wood", (0.33, 0.20, 0.10)); wood2 = mat("wood_light", (0.45, 0.29, 0.15)); rope = mat("rope", (0.72, 0.60, 0.38))
    rag = mat("rag", (0.62, 0.58, 0.52), two=True); rock = mat("rock", (0.55, 0.38, 0.24))
    H = 4.3
    cone(0.11, 0.085, H * 0.55, (0, 0, H * 0.275), wood, verts=7)
    cone(0.085, 0.06, H * 0.45, (0.012, 0, H * 0.775), wood, verts=7, rot=(0, 0.012, 0.5))
    rod((-0.72, 0, H - 0.45), (0.72, 0, H - 0.47), 0.055, wood2, verts=6)
    for sx in (-1, 1):
        cone(0.075, 0.075, 0.08, (sx * 0.7, 0, H - 0.46), wood, verts=6, rot=(0, math.pi / 2, 0))
    for dz in (-0.07, 0.0, 0.07):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.1, minor_radius=0.022, major_segments=7, minor_segments=3, location=(0, 0, H - 0.46 + dz), rotation=(0.3 * dz * 10, 0, 0))
        bpy.context.object.data.materials.append(rope)
    for k in range(4):
        a = math.tau * k / 4 + 0.4
        stone_block((0.3, 0.24, 0.2), (math.cos(a) * 0.22, math.sin(a) * 0.22, 0.08), a, rock, rnd, 0.5)
    if torn:
        # what is left of the cloth: ragged strips hanging from the bar
        for k, (x0, w, L) in enumerate([(-0.5, 0.26, 1.0), (-0.16, 0.2, 0.5), (0.12, 0.3, 1.35), (0.46, 0.14, 0.7)]):
            V, F = [], []
            n = 5
            for i in range(n + 1):
                t = i / n; z = H - 0.5 - L * t
                sway = 0.05 * math.sin(t * 3 + k)
                ww = w * (1 - 0.55 * t) * (1.0 if i % 2 == 0 else 0.7)
                V += [(x0 - ww / 2 + sway, -0.06 - 0.04 * t, z), (x0 + ww / 2 + sway, -0.06 - 0.04 * t, z - (0.08 if i % 2 else 0))]
            for i in range(n): F.append((2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2))
            from_faces(V, F, [rag], [0] * len(F))
    finish(name)

# ------------------------------------------------------------------ jars and the bucket
JAR = [(0.0, 0.0), (0.16, 0.0), (0.3, 0.16), (0.36, 0.38), (0.33, 0.6), (0.2, 0.78), (0.15, 0.9), (0.2, 0.98), (0.16, 0.99), (0.11, 0.9)]
def jars(name, broken):
    reset(); rnd = random.Random(4)
    cl = [mat("clay", (0.55, 0.19, 0.08)), mat("clay_light", (0.66, 0.27, 0.11)), mat("clay_dark", (0.40, 0.13, 0.06))]
    inside = mat("inside", (0.05, 0.03, 0.02))
    def one(loc, s, k, tip=False, crack=False):
        prof = [(r * s, z * s) for r, z in JAR]
        o = lathe(prof, 8, cl + [inside], lambda i, kk: (k if i != 2 and i != 6 else (k + 1) % 3) if i < 8 else 3,
                  skip=(lambda i, kk: i in (3, 4) and kk in (1, 2)) if crack else None)
        for sx in (-1, 1):
            h = rod((sx * 0.2 * s, 0, 0.86 * s), (sx * 0.36 * s, 0, 0.62 * s), 0.035 * s, cl[(k + 2) % 3], verts=5)
            h.parent = o
        if tip:
            o.rotation_euler = (0, 1.45, 0.6); o.location = (loc[0], loc[1], 0.3 * s)
        else:
            o.location = loc
        return o
    one((0, 0, 0), 1.0, 0); one((0.75, 0.35, 0), 0.78, 1)
    if broken:
        one((-0.85, 0.4, 0), 0.9, 2, tip=True, crack=True)
        for k in range(5):
            box((0.16, 0.12, 0.03), (-1.3 + rnd.uniform(-0.3, 0.3), -0.2 + rnd.uniform(-0.3, 0.3), 0.02), cl[k % 3], rot=(rnd.uniform(-0.3, 0.3), 0, rnd.uniform(0, 3)))
    else:
        one((-0.7, 0.45, 0), 0.9, 2)
    finish(name)

def bucket():
    reset()
    wood = mat("wood", (0.40, 0.25, 0.12)); wood2 = mat("wood_light", (0.50, 0.33, 0.17)); iron = mat("iron", (0.2, 0.2, 0.22), 0.6)
    inside = mat("inside", (0.08, 0.05, 0.03))
    lathe([(0.0, 0.04), (0.22, 0.04), (0.22, 0.0), (0.25, 0.0), (0.33, 0.52), (0.29, 0.52), (0.21, 0.08), (0.0, 0.08)], 10, [wood, wood2, inside],
          lambda i, k: 2 if i >= 5 else k % 2)
    for z, r in ((0.12, 0.275), (0.42, 0.32)):
        bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=0.018, major_segments=10, minor_segments=3, location=(0, 0, z))
        bpy.context.object.data.materials.append(iron)
    for i in range(6):
        a0 = math.pi * i / 6; a1 = math.pi * (i + 1) / 6
        rod((math.cos(a0) * 0.31, 0, 0.5 + math.sin(a0) * 0.2), (math.cos(a1) * 0.31, 0, 0.5 + math.sin(a1) * 0.2), 0.014, iron, verts=4)
    finish("bucket")

# ------------------------------------------------------------------ a rocky hill for the horizon
def mesa(name, seed):
    from mathutils import noise, Vector
    reset(); rnd = random.Random(seed)
    rock = mat("rock", (0.50, 0.28, 0.14)); band = mat("rock_band", (0.62, 0.38, 0.20)); top = mat("rock_top", (0.72, 0.50, 0.29))
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1.0)
    o = bpy.context.object
    for m in (rock, band, top): o.data.materials.append(m)
    off = Vector((seed * 3.1, seed * 1.7, 0))
    for v in o.data.vertices:
        d = v.co.normalized()
        k = 1.0 + 0.32 * noise.noise(d * 1.6 + off) + 0.12 * noise.noise(d * 4.2 + off)
        x, y, z = d.x * k, d.y * k, d.z * k
        z = max(z, 0.0) * 1.15
        zq = round(z * 5.0) / 5.0                       # flat ledges: the layers of a desert hill
        z = zq * 0.72 + z * 0.28
        if z > 0.82: z = 0.82 + (z - 0.82) * 0.15        # a flat top
        shelf = 1.0 + 0.1 * math.sin(zq * 31.0)
        v.co = (x * shelf, y * shelf, z)
    for p in o.data.polygons:
        z = p.center.z
        p.material_index = 2 if (z > 0.78 and p.normal.z > 0.5) else (1 if int(z * 5.0 + 0.3) % 2 == 0 else 0)
    finish(name)

palm("palm", False); palm("palm_dead", True); tent(); well("well", False); well("well_dry", True)
walls(); pole("pole", False); pole("pole_torn", True); jars("jars", False); jars("jars_broken", True); bucket()
mesa("mesa_a", 1); mesa("mesa_b", 2)

