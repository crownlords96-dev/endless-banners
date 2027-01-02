"""Lu Bu's Red Hare, built from nothing but numbers (no picture, no credits):
round cones melted together (a distance field), cut into a mesh, coloured by place, and
hung on a skeleton whose bones all point the same way, so scripts/b3d/red_hare3d.gd can
make it gallop and rear by turning each joint about its x axis.

    python3 tools/b3d_ult_horse.py assets/3d/fx/lu_bu_ult_horse.glb

Metres; +z is ahead, +y up, 1.55 high at the withers. Needs bpy, numpy, scikit-image."""
import sys
import numpy as np
from skimage import measure
import bpy

OUT = sys.argv[-1]
STEP = 0.019
lo, hi = np.array([-0.56, -0.03, -1.75]), np.array([0.56, 2.75, 1.75])

# bone -> (parent, where it turns)
B = {
    "body": (None, (0, 1.2, -0.45)),
    "chest": ("body", (0, 1.25, 0.0)),
    "neck1": ("chest", (0, 1.38, 0.58)), "neck2": ("neck1", (0, 1.72, 0.86)), "head": ("neck2", (0, 2.08, 1.06)),
    "tail1": ("body", (0, 1.45, -0.86)), "tail2": ("tail1", (0, 1.3, -1.12)), "tail3": ("tail2", (0, 1.02, -1.3)),
}
for s, x in (("L", 1), ("R", -1)):
    B["f1" + s] = ("chest", (x * .18, 1.18, .48))
    B["f2" + s] = ("f1" + s, (x * .185, .9, .42))
    B["f3" + s] = ("f2" + s, (x * .17, .5, .46))
    B["f4" + s] = ("f3" + s, (x * .17, .17, .44))
    B["h1" + s] = ("body", (x * .17, 1.24, -.5))
    B["h2" + s] = ("h1" + s, (x * .19, .92, -.36))
    B["h3" + s] = ("h2" + s, (x * .17, .56, -.72))
    B["h4" + s] = ("h3" + s, (x * .17, .17, -.66))

# round cones: bone, from, to, radii
C = [("body", (0, 1.2, -.05), (0, 1.24, -.5), .325, .335),
     ("body", (0, 1.3, -.5), (0, 1.33, -.72), .25, .16),
     ("chest", (0, 1.17, .1), (0, 1.19, .5), .325, .285),
     ("chest", (0, 1.4, .3), (0, 1.32, .05), .19, .19),
     ("neck1", (0, 1.32, .52), (0, 1.66, .82), .25, .175),
     ("neck2", (0, 1.66, .82), (0, 2.05, 1.05), .175, .125),
     ("neck2", (0, 1.88, .86), (0, 2.13, 1.0), .1, .075),      # the crest
     ("head", (0, 2.08, 1.1), (0, 1.92, 1.26), .13, .118),
     ("head", (0, 1.98, 1.2), (0, 1.67, 1.5), .1, .078),
     ("head", (0, 1.64, 1.5), (0, 1.62, 1.53), .083, .076)]
for s, x in (("L", 1), ("R", -1)):
    C += [("head", (x * .045, 1.93, 1.16), (x * .04, 1.85, 1.22), .1, .08),       # cheeks
          ("head", (x * .062, 2.16, 1.05), (x * .085, 2.33, 1.07), .042, .012),   # ears
          ("head", (x * .045, 1.68, 1.55), (x * .045, 1.67, 1.56), .038, .036),   # nostrils
          ("head", (x * .085, 2.03, 1.21), (x * .075, 2.0, 1.25), .035, .03),    # brows
          ("f1" + s, (x * .15, 1.22, .5), (x * .19, .92, .43), .185, .118),
          ("f2" + s, (x * .185, .9, .42), (x * .172, .54, .46), .115, .062),
          ("f2" + s, (x * .172, .52, .465), (x * .17, .47, .465), .07, .064),
          ("f3" + s, (x * .17, .48, .46), (x * .17, .2, .44), .054, .046),
          ("f4" + s, (x * .17, .18, .44), (x * .17, .15, .46), .062, .056),
          ("h1" + s, (x * .14, 1.24, -.52), (x * .19, .94, -.4), .25, .16),
          ("h2" + s, (x * .19, .96, -.42), (x * .175, .6, -.68), .165, .068),
          ("h2" + s, (x * .17, .62, -.73), (x * .17, .54, -.72), .055, .066),
          ("h3" + s, (x * .17, .54, -.72), (x * .17, .2, -.66), .06, .049),
          ("h4" + s, (x * .17, .18, -.66), (x * .17, .15, -.64), .064, .058)]
HOOF = [(b + s, (x * .17, 0.0, z)) for s, x in (("L", 1), ("R", -1)) for b, z in (("f4", .49), ("h4", -.61))]

ax = [np.arange(lo[i], hi[i], STEP) for i in range(3)]
G = np.stack(np.meshgrid(*ax, indexing="ij"), -1).astype(np.float32)

def cone(p, a, b, ra, rb):
    a, b = np.array(a, np.float32), np.array(b, np.float32)
    d = b - a
    t = np.clip(((p - a) @ d) / max(float(d @ d), 1e-9), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * d, axis=-1) - (ra + (rb - ra) * t)

def smin(a, b, k):
    h = np.clip(k - np.abs(a - b), 0, None) / k
    return np.minimum(a, b) - h * h * k * .25

def hoof(p, at):
    y = p[..., 1]
    r = .098 - .3 * np.clip(y, 0, .13)
    q = np.hypot(p[..., 0] - at[0], (p[..., 2] - at[2] + y * .35) * .92) - r
    return np.maximum(np.maximum(q, y - .125), .004 - y)

def body(p):
    d = None
    for (b, a, c, ra, rb) in C:
        e = cone(p, a, c, ra, rb)
        k = .035 if min(ra, rb) < .045 else (.05 if b[0] in "fh" and b[1] in "34" else .1)
        d = e if d is None else smin(d, e, k)
    # the barrel is flat at the sides, the belly tucks up behind
    return d

def weights(v, only=None):
    names = [n for n in B if only is None or n in only]
    D = np.full((len(v), len(names)), 9.0)
    for (b, a, c, ra, rb) in C + TAIL:
        if b in names:
            i = names.index(b)
            D[:, i] = np.minimum(D[:, i], cone(v, a, c, ra, rb))
    for b, at in HOOF:
        if b in names:
            i = names.index(b)
            D[:, i] = np.minimum(D[:, i], hoof(v, at) - .02)
    W = np.exp(-(D - D.min(1, keepdims=True)) / .03)
    # a leg never pulls the other one
    for s, sg in (("L", 1), ("R", -1)):
        for i, n in enumerate(names):
            if n[-1] == s and n[0] in "fh":
                W[:, i] *= np.clip(v[:, 0] * sg / .06 + .5, 0, 1)
    top = np.sort(W, 1)[:, -4][:, None] if len(names) > 4 else 0
    W[W < np.maximum(top, .02)] = 0
    W /= W.sum(1, keepdims=True)
    return names, W

TAIL = [("tail1", (0, 1.45, -.86), (0, 1.36, -1.08), .07, .1), ("tail2", (0, 1.36, -1.08), (0, 1.05, -1.3), .1, .13),
        ("tail3", (0, 1.05, -1.3), (0, .5, -1.38), .13, .03)]

def cut(d):
    v, f, _, _ = measure.marching_cubes(d, 0.0, spacing=(STEP,) * 3)
    return v + lo, f[:, ::-1]

def mixc(a, b, t):
    t = np.clip(t, 0, 1)[:, None]
    return np.array(a) * (1 - t) + np.array(b) * t

bod = body(G)
parts = []   # name, verts, faces, colours, only these bones

# the coat: blood red, darker above and black at the feet
v, f = cut(bod)
c = mixc((.40, .022, .014), (.2, .008, .01), (v[:, 1] - 1.2) / .5)
legs = (v[:, 1] < .62)
c = np.where(legs[:, None], mixc((.05, .02, .03), (.36, .02, .014), (v[:, 1] - .3) / .32), c)
nose = np.linalg.norm(v - np.array([0, 1.62, 1.56]), axis=1)
c = np.where((nose < .17)[:, None], mixc((.07, .02, .03), (.36, .02, .014), (nose - .09) / .08), c)
parts.append(("coat", v, f, c, None))

h = None
for b, at in HOOF:
    e = hoof(G, at)
    h = e if h is None else np.minimum(h, e)
v, f = cut(h)
parts.append(("hoof", v, f, mixc((.9, .3, .03), (.06, .04, .05), v[:, 1] / .05), [n for n, _ in HOOF]))

x, y, z = np.abs(G[..., 0]), G[..., 1], G[..., 2]
def shell(t, *region):
    d = np.maximum(bod - t, -(bod + .012))
    for r in region:
        d = np.maximum(d, r)
    return d
def band(q, w):
    return np.abs(q) - w

# saddle cloth with a gold hem, straps, the plate on the face
cloth = np.maximum(np.abs(z + .02) - .36, .98 - y)
v, f = cut(shell(.03, cloth))
parts.append(("cloth", v, f, mixc((.5, .02, .03), (.22, .01, .02), (v[:, 1] - 1.0) / .5), ["body", "chest"]))
hem = np.maximum(cloth, -np.maximum(np.abs(z + .02) - .315, 1.03 - y))
gold = [shell(.042, hem),
        shell(.03, band(z - .60 + (y - 1.2) * .35, .035), y - 1.52, .8 - y),                       # breast strap
        shell(.03, band((y - 1.42) * .8 + (z + .62) * .6, .03), z + .4, x * 0 + .9 - y),            # crupper
        shell(.022, band((z - 1.38) * .7 - (y - 1.8) * .7, .02), 1.5 - y, 1.1 - z),               # nose band
        shell(.022, band((z - 1.14) * .7 - (y - 2.02) * .7, .02), 1.6 - y, 1.0 - z),               # brow band
        shell(.03, x - .062 + np.abs(y - 1.95) * .12, 1.72 - y, y - 2.2, 2.03 - (y * .7 + z * .55), y * 0 + (1.15 - z) * .9 - (y - 1.98) * .9)]
g = gold[0]
for e in gold[1:]:
    g = np.minimum(g, e)
v, f = cut(g)
parts.append(("gold", v, f, np.tile((.8, .4, .06), (len(v), 1)), None))
# the saddle: a seat between two horns
seat = np.minimum(np.minimum(cone(G, (0, 1.545, -.2), (0, 1.52, .14), .09, .085), cone(G, (-.17, 1.61, -.27), (.17, 1.61, -.27), .06, .06)),
                  cone(G, (-.07, 1.62, .23), (.07, 1.62, .23), .055, .055))
seat = smin(seat, cone(G, (0, 1.68, -.28), (0, 1.62, -.27), .08, .1), .06)
v, f = cut(seat)
parts.append(("saddle", v, f, mixc((.10, .04, .03), (.75, .38, .08), (v[:, 1] - 1.6) / .1), ["body", "chest"]))
# eyes
e = np.minimum(cone(G, (.108, 1.985, 1.235), (.108, 1.98, 1.24), .025, .025), cone(G, (-.108, 1.985, 1.235), (-.108, 1.98, 1.24), .025, .025))
v, f = cut(e)
parts.append(("fire", v, f, np.tile((1.0, .8, .25), (len(v), 1)), ["head"]))

# mane, forelock and tail: solid locks that glow, yellow at the root, red at the tip
def lock(pts, r, flat=.5):
    d = None
    for i in range(len(pts) - 1):
        k = i / (len(pts) - 1)
        k2 = (i + 1) / (len(pts) - 1)
        rr = lambda q: r * (1.0 - q) ** .7 * (0.55 + 1.2 * min(q * 2.5, .4)) + .006
        a, b = np.array(pts[i], np.float32), np.array(pts[i + 1], np.float32)
        e = cone(G * np.array([1 / flat, 1, 1], np.float32), a * [1 / flat, 1, 1], b * [1 / flat, 1, 1], rr(k), rr(k2)) * flat
        d = e if d is None else smin(d, e, .02)
    return d
def curve(a, m, b, n=6):
    a, m, b = map(np.array, (a, m, b))
    return [(1 - t) ** 2 * a + 2 * t * (1 - t) * m + t * t * b for t in np.linspace(0, 1, n)]
crest = [((0, 1.55, .56), .8), ((0, 1.68, .63), .9), ((0, 1.81, .7), 1.0), ((0, 1.95, .78), 1.0), ((0, 2.07, .86), .95), ((0, 2.17, .95), .85)]
m = None
root = []
rng = np.random.default_rng(5)
for i, (p, k) in enumerate(crest):
    for sd in (-1, 0, 1):
        p2 = np.array(p) + [sd * .03, 0, 0]
        L = .46 * k * (1.0 if sd == 0 else .8)
        e = lock(curve(p2, p2 + [sd * .1, .2 * k, -L * .45], p2 + [sd * .16, (.26 if sd == 0 else .02) * k + rng.uniform(-.05, .05), -L]), .1 * k, .55)
        m = e if m is None else np.minimum(m, e)
        root.append(p2)
for sd in (-1, 1):
    p2 = np.array([sd * .03, 2.2, 1.08])
    m = np.minimum(m, lock(curve(p2, p2 + [sd * .05, .14, .08], p2 + [sd * .1, .1, -.18]), .07, .6))
    root.append(p2)
v, f = cut(m)
r = np.min([np.linalg.norm(v - q, axis=1) for q in root], 0)
def fire(t):
    c = mixc((1.0, .78, .22), (1.0, .36, .03), t / .5)
    return np.where((t > .5)[:, None], mixc((1.0, .36, .03), (.62, .04, .01), (t - .5) / .5), c)
parts.append(("fire", v, f, fire(r / .42), ["chest", "neck1", "neck2", "head"]))
t = None
for sd, out, end in ((0, -1.34, .42), (-1, -1.28, .62), (1, -1.28, .56), (-.5, -1.5, .75), (.5, -1.46, .5)):
    e = lock(curve((sd * .03, 1.47, -.84), (sd * .14, 1.5, out + .05), (sd * .2, end, out - .12), 8), .15, .75)
    t = e if t is None else np.minimum(t, e)
v, f = cut(t)
parts.append(("fire", v, f, fire(np.linalg.norm(v - np.array([0, 1.45, -.86]), axis=1) / 1.05), ["tail1", "tail2", "tail3"]))

# ---- Blender: meshes, skeleton, file
bpy.ops.wm.read_factory_settings(use_empty=True)
def bl(p):
    p = np.asarray(p)
    return np.stack([p[..., 0], -p[..., 2], p[..., 1]], -1)
arm = bpy.data.armatures.new("horse")
rig = bpy.data.objects.new("horse", arm)
bpy.context.scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
for n, (par, at) in B.items():
    b = arm.edit_bones.new(n)
    b.head = bl(at)
    b.tail = bl(at) + np.array([0, 0, .1])
    b.roll = 0
    if par:
        b.parent = arm.edit_bones[par]
bpy.ops.object.mode_set(mode="OBJECT")
RATIO = {"coat": .17, "gold": .2, "cloth": .12, "fire": .13, "saddle": .15, "hoof": .2}
mats = {}
for n in ("coat", "fire", "gold"):
    m = bpy.data.materials.new(n)
    m.use_nodes = True
    vc = m.node_tree.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Col"
    m.node_tree.links.new(vc.outputs[0], m.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    mats[n] = m
total = 0
obs = []
for name, v, f, c, only in parts:
    me = bpy.data.meshes.new(name)
    me.from_pydata(bl(v).tolist(), [], f.tolist())
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    a.data.foreach_set("color", np.concatenate([c, np.ones((len(c), 1))], 1).astype(np.float32).ravel())
    names, W = weights(v, only)
    for i, n in enumerate(names):
        g = ob.vertex_groups.new(name=n)
        for j in np.nonzero(W[:, i])[0]:
            g.add([int(j)], float(W[j, i]), "REPLACE")
    me.materials.append(mats.get(name, mats["coat"]))
    me.shade_smooth()
    bpy.context.view_layer.objects.active = ob
    s = ob.modifiers.new("s", "SMOOTH"); s.factor = .5; s.iterations = 2
    d = ob.modifiers.new("d", "DECIMATE"); d.ratio = RATIO[name]
    for q in ("s", "d"):
        bpy.ops.object.modifier_apply(modifier=q)
    total += len(me.polygons)
    obs.append(ob)
for o in bpy.context.selected_objects:
    o.select_set(False)
for o in obs:
    o.select_set(True)
bpy.context.view_layer.objects.active = obs[0]
bpy.ops.object.join()
ob = obs[0]
ob.name = "red_hare"
ob.parent = rig
ob.modifiers.new("a", "ARMATURE").object = rig
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_animations=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_yup=True)
print("faces", total)
