"""Liu Che's giant sword (ultimate "Sword of Heaven") from Yahya's picture.

    python3 -I tools/b3d_ult_sword.py PICTURE.jpg OUT.glb

The picture shows the sword flat, point down: the blade gets a ridge along its middle, the
hilt is filled like a cushion, both sides wear the picture. 1 unit long, the point at the
origin, the hilt up, the flat of the blade toward +z in the game.
"""
import sys, os, tempfile
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import Delaunay

pic, out = sys.argv[1:3]
a = np.asarray(Image.open(pic).convert("RGB")).astype(float)
yy, xx = np.mgrid[0:2048, 0:2048]
# the background is a soft gradient: compare with a smooth surface fitted to the borders
edge = np.ones((2048, 2048), bool); edge[40:-40, 500:-500] = False
A = np.stack([np.ones(edge.sum()), xx[edge] / 2048, yy[edge] / 2048, (xx[edge] / 2048) ** 2, (yy[edge] / 2048) ** 2], 1)[::97]
full = np.stack([np.ones(xx.size), xx.ravel() / 2048, yy.ravel() / 2048, (xx.ravel() / 2048) ** 2, (yy.ravel() / 2048) ** 2], 1)
bg = np.stack([(full @ np.linalg.lstsq(A, a[edge][::97, k], rcond=None)[0]).reshape(2048, 2048) for k in range(3)], -1)
mask = np.abs(a - bg).sum(2) > 34
mask = nd.binary_closing(mask, iterations=6)
mask = nd.binary_fill_holes(mask)
mask = nd.binary_opening(mask, iterations=4)
lb, n = nd.label(mask); mask = lb == (1 + np.argmax(nd.sum(mask, lb, range(1, n + 1))))
mask = nd.gaussian_filter(mask.astype(float), 3) > .55
ys, xs = np.where(mask); print("sword", xs.min(), xs.max(), ys.min(), ys.max())
core = nd.binary_erosion(mask, iterations=5)
i = nd.distance_transform_edt(~core, return_distances=False, return_indices=True)
a = a[i[0], i[1]]
X0, W = 770, 512
sheet = a[:, X0:X0 + W]
lum = sheet.mean(2)
Z = (nd.gaussian_filter(lum, 1.6) - nd.gaussian_filter(lum, 9)) / 255 * 9
gy, gx = np.gradient(Z); ln = np.sqrt(gx * gx + gy * gy + 1)
nrm = np.stack([-gx / ln, gy / ln, 1 / ln], -1) * .5 + .5
tmp = tempfile.mkdtemp(); fc, fn = os.path.join(tmp, "sword.jpg"), os.path.join(tmp, "sword_normal.jpg")
Image.fromarray(sheet.astype("uint8")).save(fc, quality=90); Image.fromarray((nrm * 255).astype("uint8")).save(fn, quality=86)

dist = nd.distance_transform_edt(mask)
R = np.where(np.arange(2048) > 790, 118.0, 55.0)[:, None]
round_ = np.sqrt(np.clip(1 - (1 - np.minimum(dist, R) / R) ** 2, 0, 1)) * 62
ridge = np.minimum(dist, 118) / 118 * 44 + np.minimum(dist, 10) / 10 * 6
k = np.clip((np.arange(2048)[:, None] - 770) / 30, 0, 1)
hgt = nd.gaussian_filter(np.where(mask, round_ * (1 - k) + ridge * k, 0), 3)
hgt[np.hypot(xx - 1008, yy - 188) < 48] += 12        # the jade in the pommel
hgt[(yy > 600) & (yy < 780) & mask & (dist > 14)] += 22   # the guard stands out thick
hgt = nd.gaussian_filter(hgt, 2)
ey, ex = np.where(mask & ~nd.binary_erosion(mask))
cell = {}
for x, y in zip(ex, ey): cell.setdefault((x // 11, y // 11), []).append((x, y))
keep = [np.mean(c, 0) for c in cell.values() if len(c) > 3]; ne = len(keep)
near = nd.binary_dilation(mask, iterations=3)
inner = [(x, y) for y in range(60, 2040, 19) for x in range(770 + (y // 19 % 2) * 9, 1290, 19) if dist[y, x] > 12]
pts = np.array(keep + inner, float)
ok = lambda p: near[int(p[1]), int(p[0])]
tri = [t for t in Delaunay(pts).simplices if ok(pts[t].mean(0)) and all(ok((pts[t[q]] + pts[t[q - 1]]) / 2) for q in range(3))]
S = 1 / (ys.max() - ys.min()); CX = 1024 - 0; CX = float(np.mean(xs[(ys > 1000) & (ys < 1500)])); Y1 = ys.max()
V, F, UV = [], [], []
for s in (1, -1):
    o = len(V)
    for j, (x, y) in enumerate(pts):
        d = 0 if j < ne else hgt[int(y), int(x)]
        V.append(((x - CX) * S, -s * d * S, (Y1 - y) * S)); UV.append(((x - X0) / W, 1 - y / 2048))
    for t in tri:
        A_, B, C = pts[t[0]], pts[t[1]], pts[t[2]]
        turn = (B[0] - A_[0]) * (A_[1] - C[1]) - (A_[1] - B[1]) * (C[0] - A_[0])      # y grows downward
        t = [int(o + q) for q in t]
        F.append(tuple(t if (turn > 0) == (s > 0) else t[::-1]))

import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)
m = bpy.data.materials.new("sword"); m.use_nodes = True
t = m.node_tree; b = t.nodes["Principled BSDF"]
b.inputs["Metallic"].default_value = .45; b.inputs["Roughness"].default_value = .36
i1 = t.nodes.new("ShaderNodeTexImage"); i1.image = bpy.data.images.load(fc); t.links.new(i1.outputs[0], b.inputs["Base Color"])
i2 = t.nodes.new("ShaderNodeTexImage"); i2.image = bpy.data.images.load(fn); i2.image.colorspace_settings.name = "Non-Color"
nm = t.nodes.new("ShaderNodeNormalMap"); t.links.new(i2.outputs[0], nm.inputs["Color"]); t.links.new(nm.outputs[0], b.inputs["Normal"])
me = bpy.data.meshes.new("Sword"); me.from_pydata(V, [], F); l = me.uv_layers.new()
for lp in me.loops: l.data[lp.index].uv = UV[lp.vertex_index]
me.materials.append(m); me.update()
for p in me.polygons: p.use_smooth = True
ob = bpy.data.objects.new("Sword", me); bpy.context.collection.objects.link(ob)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_image_format="AUTO", export_tangents=True)
print("triangles", len(F), os.path.getsize(out) // 1024, "KB")
