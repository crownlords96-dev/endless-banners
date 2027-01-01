"""The Viking longship of Harald's ultimate "Chains of the Fjord", built from nothing.

    python3 -I tools/b3d_longship.py assets/3d/fx/harald_ult_longship.glb

Bow toward +z in the game, waterline at y 0, 10 m long. Parts: Hull (planks, stems, deck, shields,
mast) and Sail (origin at the yard, so the game can drop it open).
"""
import sys, math, os
import bpy
out = sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
L = 4.3            # half the keel
PAL = {"oak": "#7a4a2b", "oak2": "#935d36", "dark": "#4a2c1c", "rope": "#c9a46a", "iron": "#59616e",
       "blue": "#2f7fb8", "white": "#e9e4d6", "gold": "#d9a441", "navy": "#1f3f66", "deck": "#a9774a"}
mats = {}
def mat(n):
    if n not in mats:
        m = bpy.data.materials.new(n); m.use_nodes = True
        h = PAL[n].lstrip("#"); c = [(int(h[i:i+2], 16) / 255) ** 2.2 for i in (0, 2, 4)]
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = .75 if n != "iron" else .45
        m.use_backface_culling = False; mats[n] = m
    return mats[n]

class B:
    def __init__(s): s.v, s.f, s.m, s.names = [], [], [], []
    def add(s, vs, fs, m):
        o = len(s.v); s.v += vs
        if m not in s.names: s.names.append(m)
        for f in fs: s.f.append([o + i for i in f]); s.m.append(s.names.index(m))
    def tube(s, path, rad, m, n=6, cap=True):
        """A bent bar: path of (x, y, z), radius per point (wide, thick)."""
        from mathutils import Vector
        P = [Vector(p) for p in path]; vs = []
        for i, p in enumerate(P):
            d = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
            x = Vector((1, 0, 0)) if abs(d.x) < .9 else Vector((0, 1, 0))
            y = d.cross(x).normalized(); x = y.cross(d).normalized()
            r = rad[i] if isinstance(rad, list) else rad
            r = r if isinstance(r, tuple) else (r, r)
            vs += [tuple(p + x * math.cos(math.tau * (k + .5) / n) * r[0] + y * math.sin(math.tau * (k + .5) / n) * r[1]) for k in range(n)]
        fs = [[i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k] for i in range(len(P) - 1) for k in range(n)]
        if cap: fs += [list(range(n))[::-1], [(len(P) - 1) * n + k for k in range(n)]]
        s.add(vs, fs, m)
    def make(s, name, sheet=False):
        me = bpy.data.meshes.new(name); me.from_pydata(s.v, [], s.f)
        for n in s.names: me.materials.append(mat(n))
        for p, i in zip(me.polygons, s.m): p.material_index = i
        me.validate(); ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
        bpy.context.view_layer.objects.active = ob; ob.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
        if sheet: bpy.ops.mesh.remove_doubles(threshold=.001)
        bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode="OBJECT")
        ob.select_set(False)
        return ob

# Blender: x beam, -y bow (glTF turns -y into +z), z up
h = B()
def rail(t): return .95 + .95 * abs(t) ** 2.6       # the rail sweeps up to the stems
def keel(t): return -.55 + .75 * abs(t) ** 3.2
def beam(t): return 1.12 * (1 - abs(t) ** 2.3) ** .8 if abs(t) < 1 else 0.0
NT, NS = 22, 6
def edge(t, k):
    """A point of the side: k 0 at the keel, 1 at the rail."""
    a = k * math.pi * .5
    return beam(t) * math.sin(a) ** .72 + .05, keel(t) + (rail(t) - keel(t)) * (1 - math.cos(a)) ** .92
for side in (1, -1):
    for s in range(NS):
        vs = []
        for i in range(NT + 1):
            t = -1 + 2 * i / NT
            x0, z0 = edge(t, s / NS); x1, z1 = edge(t, min(1, (s + 1.18) / NS))
            y = t * L * (1 + .06 * s / NS)
            # each plank laps over the one below
            vs += [(side * (x0 + .055), y, z0), (side * (x1 + .012), y, z1)]
        h.add(vs, [[2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1] for i in range(NT)], "oak" if s % 2 else "oak2")
    # rail
    h.tube([(side * (edge(-1 + 2 * i / NT, 1)[0] + .02), (-1 + 2 * i / NT) * L * 1.06, rail(-1 + 2 * i / NT) + .03) for i in range(NT + 1)], .07, "dark", 5)
    # shields, blue and white in turn
    for i in range(9):
        t = -.62 + 1.24 * i / 8
        x = side * (edge(t, 1)[0] + .13); y = t * L * 1.05; z = rail(t) - .1
        n, r = 14, .36
        for j in range(n):
            a, b = math.tau * j / n, math.tau * (j + 1) / n
            q = lambda c, rr, o: (x + side * o, y + math.cos(c) * rr, z + math.sin(c) * rr)
            four = int(j * 4 / n) % 2 == i % 2
            h.add([q(0, 0, .07), q(a, r * .9, .02), q(b, r * .9, .02)], [[0, 1, 2]], "blue" if four else "white")
            h.add([q(a, r * .88, .05), q(b, r * .88, .05), q(b, r, .01), q(a, r, .01)], [[0, 1, 2, 3]], "iron")
        h.tube([(x + side * .03, y, z), (x + side * .1, y, z), (x + side * .15, y, z)], [.11, .09, .03], "iron", 8)
# deck and thwarts
vs = []
for i in range(NT + 1):
    t = -1 + 2 * i / NT
    w = max(.02, edge(t, .62)[0] - .03); vs += [(-w, t * L, .12 + .7 * abs(t) ** 3), (w, t * L, .12 + .7 * abs(t) ** 3)]
h.add(vs, [[2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2] for i in range(NT)], "deck")
for t in (-.55, -.3, .3, .55):
    w = edge(t, .85)[0]; h.tube([(-w, t * L, .55), (w, t * L, .55)], (.12, .05), "oak2", 4)
# the stems: up out of the keel in one sweep, ending in a carved spiral
for e in (-1, 1):
    tall = 1.0 if e < 0 else .8
    path = [(0, e * L * .55, keel(.55) - .02), (0, e * L * .8, keel(.8) - .04), (0, e * L * .97, keel(.97) + .05), (0, e * L * 1.09, rail(1) - .55),
            (0, e * L * 1.13, rail(1) + .1), (0, e * L * 1.13, rail(1) + .1 + .75 * tall)]
    rad = [(.07, .1), (.09, .14), (.1, .2), (.1, .23), (.1, .2), (.09, .16)]
    c = (e * L * 1.13 - e * .4, rail(1) + .15 + 1.1 * tall)       # centre of the curl
    for i in range(1, 27):
        a = math.tau * i / 15.0; r = .46 * (1 - i / 32)
        path.append((0, c[0] + e * math.cos(a) * r, c[1] + math.sin(a) * r)); rad.append((.085 - .001 * i, .13 * (1 - i / 40)))
    h.tube(path, rad, "dark", 6)
    h.tube([(-.12, c[0], c[1]), (.12, c[0], c[1])], .12, "gold", 8)
    for z in (.25, .45):       # gold bands on the neck
        h.tube([(0, e * L * 1.13, rail(1) + z), (0, e * L * 1.13, rail(1) + z + .07)], (.125, .2), "gold", 6)
    # the iron ring the chains are made fast to
    n = 12; ring = [(math.cos(math.tau * i / n) * .24, e * L * 1.17, rail(1) - .35 + math.sin(math.tau * i / n) * .24) for i in range(n + 1)]
    h.tube(ring, .055, "iron", 5, False)
# mast, yard, stays
h.tube([(0, .2, 0), (0, .2, 5.5)], [.13, .08], "oak2", 8)
h.tube([(0, .2, 5.5), (0, .2, 5.72)], [.13, .03], "gold", 8)
h.tube([(-2.35, .1, 5.0), (0, .08, 5.05), (2.35, .1, 5.0)], [.05, .085, .05], "dark", 6)
for x, y in ((1.0, 1.9), (-1.0, 1.9), (0, -4.6), (0, 4.6)):
    h.tube([(0, .2, 5.3), (x, y, 1.05 if x else 1.9)], .022, "rope", 4)
hull = h.make("Hull")
# the sail: a full belly, blue and white stripes, a gold hem
s = B(); NX, NZ = 16, 9
def cloth(i, k):
    u = i / NX * 2 - 1; v = k / NZ
    return (u * (2.2 + .15 * v), -(.75 * math.sin(math.pi * min(1, v * .92)) ** .8 * (1 - .55 * u * u)) - .06 * math.sin(u * 9) * v, -v * 3.15 - .12 * (1 - u * u) * v)
for i in range(NX):
    for k in range(NZ):
        s.add([cloth(i, k), cloth(i + 1, k), cloth(i + 1, k + 1), cloth(i, k + 1)], [[0, 1, 2, 3]], "gold" if k == NZ - 1 else "blue" if (i // 2) % 2 else "white")
sail = s.make("Sail", True); sail.location = (0, .02, 4.98)
for p in sail.data.polygons: p.use_smooth = True
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True)
print("LONGSHIP", sum(len(o.data.polygons) for o in (hull, sail)), "faces", os.path.getsize(out) // 1024, "KB")
if os.environ.get("LOOK"):
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 12; sc.render.resolution_x, sc.render.resolution_y = 960, 700
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.6, .7, .9, 1)
    su = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); su.data.energy = 3; su.rotation_euler = (.7, .3, .5); sc.collection.objects.link(su)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
    from mathutils import Vector
    cam.location = (9.5, -10.5, 5); cam.rotation_euler = (Vector((0, 0, 2.2)) - cam.location).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = 34
    sc.render.filepath = os.environ["LOOK"]; bpy.ops.render.render(write_still=True)
