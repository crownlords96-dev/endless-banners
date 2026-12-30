"""Cleopatra's giant bow and its arrow (ultimate "Three Arrows of the Nile") from Yahya's picture.

    python3 -I tools/b3d_ult_bow.py PICTURE.jpg BOW.glb ARROW.glb [PREVIEW.png]

The picture shows the bow flat from the side: its outline is filled like a cushion on both
sides and wears the picture. Bow: 2 units high, grip at the origin, shoots along +z in the
game; no string (the game draws it, from (0, +-.80, -.27)). Arrow: 2 units long, tip at the
origin, flies along +z, painted from the bow's own gold and turquoise.
"""
import sys, math, os, tempfile
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import Delaunay

pic, out, out2 = sys.argv[1:4]
prev = sys.argv[4] if len(sys.argv) > 4 else ""
a = np.asarray(Image.open(pic).convert("RGB")).astype(float)
bg = np.median(a[:, :300].reshape(-1, 3), 0)
sat = a.max(2) - a.min(2)
mask = (np.abs(a - bg).sum(2) > 75) & ((sat > 22) | (a.mean(2) < 150))
mask = nd.binary_closing(nd.binary_opening(mask, iterations=2), iterations=3)
lb, n = nd.label(mask)
mask = lb == (1 + np.argmax(nd.sum(mask, lb, range(1, n + 1))))
mask = nd.binary_fill_holes(mask)
mask = nd.gaussian_filter(mask.astype(float), 2) > .55
ys, xs = np.where(mask); print("bow", xs.min(), xs.max(), ys.min(), ys.max())
# colours run on past the outline, so no grey rim shows
core = nd.binary_erosion(mask, iterations=8)
i = nd.distance_transform_edt(~core, return_distances=False, return_indices=True)
a = a[i[0], i[1]]
X0, X1, Y0, Y1 = 800, 1312, 0, 2048
sheet = np.concatenate([a[Y0:Y1, X0:X1], np.zeros((2048, 512, 3))], 1)
gold = a[500:560, 1000:1060].mean((0, 1)); turq = a[715:745, 1160:1210].mean((0, 1)); green = a[1000:1040, 1165:1200].mean((0, 1)); blue = a[1210:1240, 1190:1210].mean((0, 1))
rng = np.random.default_rng(2)
grain = nd.gaussian_filter(rng.normal(size=(2048, 128)), (60, 2)) * 5
for j, c in enumerate((gold, turq, green, blue)):
    sheet[:, 512 + j * 128:640 + j * 128] = c * (1 + grain[..., None] * .5)
sheet = sheet.clip(0, 255)
lum = sheet.mean(2)
Z = (nd.gaussian_filter(lum, 1.6) - nd.gaussian_filter(lum, 9)) / 255 * 10
gy, gx = np.gradient(Z); ln = np.sqrt(gx * gx + gy * gy + 1)
nrm = np.stack([-gx / ln, gy / ln, 1 / ln], -1) * .5 + .5
tmp = tempfile.mkdtemp(); fc, fn = os.path.join(tmp, "bow.jpg"), os.path.join(tmp, "bow_normal.jpg")
half = lambda v: Image.fromarray(v.astype("uint8")).resize((1024, 2048), Image.LANCZOS)
half(sheet).save(fc, quality=90); half(nrm * 255).save(fn, quality=88)

# ---- the cushion
dist = nd.distance_transform_edt(mask)
R = 62.0
hgt = nd.gaussian_filter(np.where(mask, np.sqrt(np.clip(1 - (1 - np.minimum(dist, R) / R) ** 2, 0, 1)), 0) * 58, 3)
hgt[(np.hypot((np.arange(2048)[None] - 1180) / 44, (np.arange(2048)[:, None] - 1024) / 62) < 1)] += 14      # the gem
edge = mask & ~nd.binary_erosion(mask)
ey, ex = np.where(edge)
cell = {}
for x, y in zip(ex, ey): cell.setdefault((x // 10, y // 10), []).append((x, y))
keep = [np.mean(c, 0) for c in cell.values() if len(c) > 3]
near = nd.binary_dilation(mask, iterations=3)
inner = [(x, y) for y in range(40, 2020, 17) for x in range(800 + (y // 17 % 2) * 8, 1300, 17) if dist[y, x] > 11]
pts = np.array(keep + inner, float); ne = len(keep)
tri = [t for t in Delaunay(pts).simplices if near[tuple(pts[t].mean(0)[::-1].astype(int))] and all(near[tuple(((pts[t[q]] + pts[t[q - 1]]) / 2)[::-1].astype(int))] for q in range(3))]
S = 1 / 950.0
V, F, UV = [], [], []
for s in (1, -1):
    for j, (x, y) in enumerate(pts):
        d = 0 if j < ne else hgt[int(y), int(x)]
        V.append((s * d * S, -(x - 1135) * S, (1024 - y) * S)); UV.append(((x - X0) / 1024, 1 - y / 2048))
    o = (s < 0) * len(pts)
    for t in tri:
        A, B, C = (np.array([V[o + q][1], V[o + q][2]]) for q in t)
        turn = (B[0] - A[0]) * (C[1] - A[1]) - (B[1] - A[1]) * (C[0] - A[0])
        t = [int(o + q) for q in t]
        F.append(tuple(t if (turn > 0) == (s > 0) else t[::-1]))

# ---- the arrow
AV, AF, AU = [], [], []
def patch(pts, j, uv=None):
    o = len(AV); AV.extend(pts); AF.append(tuple(range(o, o + len(pts))))
    uv = uv or [(.2, .2), (.8, .2), (.8, .8), (.2, .8)][:len(pts)]
    AU.extend(((512 + j * 128 + 8 + u * 112) / 1024, v) for u, v in uv)
def lathe(prof, j, seg=10):
    for (z0, r0), (z1, r1) in zip(prof[:-1], prof[1:]):
        for i in range(seg):
            c = [2 * math.pi * q / seg for q in (i, i + 1)]
            patch([(r0 * math.cos(c[0]), -z0, r0 * math.sin(c[0])), (r1 * math.cos(c[0]), -z1, r1 * math.sin(c[0])), (r1 * math.cos(c[1]), -z1, r1 * math.sin(c[1])), (r0 * math.cos(c[1]), -z0, r0 * math.sin(c[1]))], j, [(i / seg, .1), (i / seg, .9), (i / seg + .1, .9), (i / seg + .1, .1)])
lathe([(-.42, .0), (-.42, .038), (-.45, .044), (-1.96, .030), (-2.0, .036), (-2.0, 0)], 0)
for z in (-.50, -1.42, -1.98): lathe([(z + .03, .03), (z + .02, .058), (z - .02, .058), (z - .03, .03)], 0)
lathe([(-.56, .03), (-.57, .050), (-.70, .048), (-.71, .03)], 1); lathe([(-1.24, .03), (-1.25, .046), (-1.33, .046), (-1.34, .03)], 3)
def blade(ang):          # broad head with a raised spine
    c, s = math.cos(ang), math.sin(ang)
    out_ = [(0, 0), (.055, -.13), (.150, -.40), (.075, -.36), (.04, -.44)]
    for w in (1, -1):
        for (r0, z0), (r1, z1) in zip(out_[:-1], out_[1:]):
            t = .032
            p = [(r0 * c, -z0, r0 * s), (r1 * c, -z1, r1 * s), (-s * w * t, -(z1 - .02), c * w * t), (-s * w * t * (z0 < -.01), -z0, c * w * t * (z0 < -.01))]
            patch(p if w > 0 else p[::-1], 2 if r0 < .06 and z0 > -.2 else 0)
for q in range(4): blade(q * math.pi / 2)
for q in range(3):       # feathers
    c, s = math.cos(q * 2.0944 + math.pi / 2), math.sin(q * 2.0944 + math.pi / 2)
    f = [(.03, -1.50), (.15, -1.64), (.165, -1.98), (.10, -1.90), (.03, -1.92)]
    for w in (1, -1):
        p = [(r * c - s * w * .004, -z, r * s + c * w * .004) for r, z in f]
        patch(p if w > 0 else p[::-1], 1, [(.1, .1), (.5, .3), (.9, .9), (.6, .8), (.1, .8)])

import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)
m = bpy.data.materials.new("bow"); m.use_nodes = True
t = m.node_tree; b = t.nodes["Principled BSDF"]
b.inputs["Metallic"].default_value = .35; b.inputs["Roughness"].default_value = .42
i1 = t.nodes.new("ShaderNodeTexImage"); i1.image = bpy.data.images.load(fc); t.links.new(i1.outputs[0], b.inputs["Base Color"])
i2 = t.nodes.new("ShaderNodeTexImage"); i2.image = bpy.data.images.load(fn); i2.image.colorspace_settings.name = "Non-Color"
nm = t.nodes.new("ShaderNodeNormalMap"); t.links.new(i2.outputs[0], nm.inputs["Color"]); t.links.new(nm.outputs[0], b.inputs["Normal"])
def solid(nm_, v, f, uv, smooth, path):
    me = bpy.data.meshes.new(nm_); me.from_pydata(v, [], f); l = me.uv_layers.new()
    for lp in me.loops: l.data[lp.index].uv = uv[lp.vertex_index]
    me.materials.append(m); me.update()
    for p in me.polygons: p.use_smooth = smooth
    ob = bpy.data.objects.new(nm_, me); bpy.context.collection.objects.link(ob)
    bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    ob.modifiers.new("t", "TRIANGULATE"); bpy.ops.object.modifier_apply(modifier="t")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB", export_yup=True, export_image_format="AUTO", export_tangents=True)
    print(nm_, "triangles", len(ob.data.polygons), os.path.getsize(path) // 1024, "KB")
    return ob
bow = solid("Bow", V, F, UV, True, out)
arrow = solid("Arrow", AV, AF, AU, False, out2)

if prev:
    from mathutils import Vector
    sc = bpy.context.scene; arrow.location = (0, -.9, 0)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.6, .6, .65, 1)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3; sun.rotation_euler = (.8, 0, .5); bpy.context.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); bpy.context.collection.objects.link(cam); sc.camera = cam
    sc.view_settings.view_transform = "Standard"
    sc.render.engine = "CYCLES"; sc.cycles.samples = 12; sc.cycles.device = "CPU"
    sc.render.resolution_x = sc.render.resolution_y = 700
    sh = []
    for i, at in enumerate([(5, .3, .2), (2.6, 4, 1.2), (1.6, -2.4, .5)]):
        cam.location = at; cam.rotation_euler = (Vector((0, -.15, 0)) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(tmp, "p%d.png" % i); bpy.ops.render.render(write_still=True); sh.append(Image.open(sc.render.filepath).convert("RGB"))
    o_ = Image.new("RGB", (2100, 700))
    for i, x in enumerate(sh): o_.paste(x, (700 * i, 0))
    o_.save(prev)
