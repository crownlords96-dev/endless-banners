# A throwing weapon in 3D straight from its flat picture (Yahya's Gemini side view on white):
# no model service needed. Outline -> Delaunay net -> thickness -> the picture on both sides.
# python3 -I tools/b3d_blade.py PICTURE OUT.glb [blade=0..1] [shaft=x0,x1,y0] [cut=y] [turn=deg]
#   blade = how far down the picture the blade goes (a roof with a sharp edge); below it is round.
#   blade=0 : all of it round (a stick). blade=1 : all of it blade (a star).
#   shaft = fins: from y0 (0..1) down everything outside the columns x0..x1 is thin, and the same
#   fins stand once more across. turn = turns the picture first, so that it stands on its handle.
#   cut = drops what the picture shows below this height.
# The weapon stands along Y with its point up, flat side to Z, longest side = 1, its middle at 0. Needs scipy, skimage.
import sys, os, tempfile
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import Delaunay
from skimage import measure, morphology
import bpy
src, out = sys.argv[1:3]
opt = dict(a.split("=", 1) for a in sys.argv[3:])
B = float(opt.get("blade", .6)); N = 1000
im = Image.open(src).convert("RGB")
if "turn" in opt: im = im.rotate(float(opt["turn"]), expand=True, fillcolor=(255, 255, 255), resample=Image.BICUBIC)
im.thumbnail((N, N), Image.LANCZOS); a = np.asarray(im).astype(float)
# the white around it (and seen through holes), not white parts inside
white = (a.min(2) > 243)
lab, n = nd.label(white); big = nd.sum(white, lab, range(1, n + 1)); edge = set(np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
bg = np.isin(lab, [i + 1 for i in range(n) if (i + 1) in edge or big[i] > 250])
m = nd.binary_erosion(~nd.binary_dilation(bg, iterations=1), iterations=1)
lab, n = nd.label(m); m = lab == 1 + int(np.argmax(nd.sum(m, lab, range(1, n + 1)))); m = nd.binary_dilation(m)
if "cut" in opt:
    ys = np.nonzero(m.any(1))[0]; m[int(ys[0] + float(opt["cut"]) * (ys[-1] - ys[0])):] = False
ys, xs = np.nonzero(m); y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max(); L = max(y1 - y0, x1 - x0); cx = (x0 + x1) / 2
# its colours run on past the outline, so that no white line shows
idx = nd.distance_transform_edt(~nd.binary_erosion(m, iterations=2), return_distances=False, return_indices=True)
tex = Image.fromarray(a[idx[0], idx[1]].astype(np.uint8))
p = np.pad(m, 2); dt = nd.distance_transform_edt(p)[2:-2, 2:-2]
sk = morphology.skeletonize(m); near = nd.distance_transform_edt(~sk, return_distances=False, return_indices=True); R = np.maximum(dt[near[0], near[1]], dt)
yy, xx = np.mgrid[:m.shape[0], :m.shape[1]]; f = (yy - y0) / (y1 - y0)
roof = np.minimum(dt * .30, L * .022)
rnd = .85 * np.sqrt(np.maximum(0, R * R - (R - dt) ** 2))
h = np.where(f < B, roof, rnd)
fin = None
if "shaft" in opt:
    s0, s1, sy = [float(v) for v in opt["shaft"].split(",")]; W = m.shape[1]; s0 *= W; s1 *= W; c = (s0 + s1) / 2; r = (s1 - s0) / 2
    sh = np.minimum(np.sqrt(np.maximum(0, r * r - (xx - c) ** 2)), dt * 1.3); low = f > sy; h = np.where(low, np.maximum(np.minimum(dt * .5, L * .006), sh), h); fin = (c, r, sy)
h = nd.gaussian_filter(h, 1.5)
pts, rim = [], 0
for co in measure.find_contours(np.pad(m, 1).astype(float), .5):
    co = measure.approximate_polygon(co - 1, 2.2)
    if len(co) < 5: continue
    for q, w in zip(co[:-1], co[1:]):
        k = max(1, int(np.hypot(*(w - q)) / 26)); pts += [q + (w - q) * i / k for i in range(k)]
rim = len(pts)
def add(q, gap):
    if all((q[0] - o[0]) ** 2 + (q[1] - o[1]) ** 2 > gap * gap for o in pts): pts.append(np.array(q, float))
for q in np.argwhere(sk & (dt > 5))[::3]: add(q, 15)
for lv in (.45,):
    for q in np.argwhere(np.abs(dt - lv * R) < .6)[::5]:
        if R[q[0], q[1]] > 12: add(q, 20)
if fin:
    for x in (fin[0] - fin[1], fin[0] - fin[1] * .7, fin[0], fin[0] + fin[1] * .7, fin[0] + fin[1]):
        for y in range(int(y0 + fin[2] * (y1 - y0)), y1, 28):
            if m[y, int(x)]: add((y, x), 7)
P = np.array(pts); T = Delaunay(P).simplices
def inside(t):
    q = P[t]; s = [(q.mean(0))] + [(q[i] + q[(i + 1) % 3]) / 2 * .8 + q.mean(0) * .2 for i in range(3)]
    ok = [m[int(round(v[0])), int(round(v[1]))] for v in s]; return ok[0] and sum(ok) >= 3
T = [t for t in T if inside(t)]
hh = np.array([0 if i < rim else h[int(q[0]), int(q[1])] for i, q in enumerate(P)])
H, W = m.shape
def co(q, z): return ((q[1] - cx) / L, (y1 - q[0]) / L, z / L)
V, UV, F = [], [], []
def side(s, tris, turn=False):
    base = len(V)
    for q, z in zip(P, hh):
        x, y, d = co(q, z * s); V.append((-d, y, x - (fin[0] - cx) / L) if turn else (x, y, d)); UV.append((q[1] / W, 1 - q[0] / H))
    for t in tris:
        a2, b, c2 = P[t]; cr = (b[1] - a2[1]) * (c2[0] - a2[0]) - (b[0] - a2[0]) * (c2[1] - a2[1])
        t = list(t) if cr * s < 0 else list(t)[::-1]; F.append([base + int(i) for i in t])
side(1, T); side(-1, T)
if fin:
    X = [t for t in T if all(abs(P[i][1] - fin[0]) > fin[1] * .68 and (P[i][0] - y0) / (y1 - y0) > fin[2] for i in t)]; side(1, X, True); side(-1, X, True)
VV = np.array(V); mid = (VV.min(0) + VV.max(0)) / 2; V = [tuple(v) for v in VV - mid]
bpy.ops.wm.read_factory_settings(use_empty=True)
me = bpy.data.meshes.new("w"); me.from_pydata([(x, -z, y) for x, y, z in V], [], F); uv = me.uv_layers.new(name="u")
for l in me.loops: uv.data[l.index].uv = UV[l.vertex_index]
t = os.path.join(tempfile.mkdtemp(), "c.jpg"); tex.resize((512, int(512 * H / W)) if W < H else (512, 512)).save(t, quality=88)
mt = bpy.data.materials.new("w"); mt.use_nodes = True; bs = mt.node_tree.nodes["Principled BSDF"]; bs.inputs["Roughness"].default_value = .5; bs.inputs["Metallic"].default_value = .15
ti = mt.node_tree.nodes.new("ShaderNodeTexImage"); ti.image = bpy.data.images.load(t); ti.image.name = "c"; mt.node_tree.links.new(ti.outputs[0], bs.inputs[0]); me.materials.append(mt)
mt.use_backface_culling = False
import bmesh
bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bm.to_mesh(me)
ob = bpy.data.objects.new("w", me); bpy.context.collection.objects.link(ob)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_image_format="AUTO")
print("BLADE", os.path.basename(out), len(me.polygons), "faces", os.path.getsize(out) // 1024, "KB")
