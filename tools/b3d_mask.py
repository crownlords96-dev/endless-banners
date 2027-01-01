"""Musashi's mask (Battle Pass season two) from Yahya's picture, without a 3D service.

    python3 -I tools/b3d_mask.py PICTURE.jpg BODY.glb OUT.glb CRACKS.png [PREVIEW.png]

The picture is a straight front view. The mask is laid over the front of the commander's own
head: his face, smoothed and moved forward, gives the shape, and a nose, brows, lips and
chin are raised where the picture has them. The eye slits are real holes. It is cut along
the cracks into pieces (nodes p0, p1, ...), so the game can break it; CRACKS.png holds
where each crack is and the week in which it shows (red = week * 25).
Vertices are in the body's own model space (the game hangs the pieces on the Head bone).
"""
import os
import sys
import tempfile

import bpy
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
from scipy.spatial import Delaunay

pic, body, out, crk = sys.argv[1:5]
prev = sys.argv[5] if len(sys.argv) > 5 else ""
N = 1932   # the size the points below were read in

# week -> polylines of the cracks; eyes, edges and lines meet, so that they cut pieces
CRACKS = {
    1: [[(1300, 925), (1335, 870), (1385, 800), (1370, 735), (1440, 660), (1500, 640)]],
    2: [[(1030, 170), (985, 290), (1045, 380), (1000, 450)]],
    3: [[(655, 955), (640, 1000), (598, 1085), (628, 1180), (560, 1270), (500, 1390)]],
    4: [[(1000, 450), (1065, 560), (1018, 680), (1055, 765)]],
    5: [[(1055, 765), (995, 850), (1020, 935)], [(1065, 560), (1160, 600), (1215, 560), (1300, 650), (1385, 740)]],
    6: [[(1020, 935), (1045, 1060), (995, 1180), (1065, 1265)]],
    7: [[(1065, 1265), (1095, 1360), (1185, 1430), (1235, 1510), (1350, 1560)], [(598, 1085), (690, 1130), (760, 1240), (700, 1330), (560, 1270)]],
    8: [[(1065, 1265), (955, 1395), (988, 1500), (925, 1620), (965, 1790)], [(640, 930), (625, 870), (560, 770), (585, 700), (420, 640)]],
    9: [[(1125, 965), (1085, 990), (1015, 930)], [(810, 965), (855, 990), (925, 1010), (1045, 995)], [(955, 1395), (830, 1330), (790, 1420), (700, 1470), (620, 1600)]],
}

im = Image.open(pic).convert("RGB").resize((N, N), Image.LANCZOS)
a = np.asarray(im).astype(float)
solid = a.min(2) < 236
solid = nd.binary_opening(nd.binary_closing(solid, iterations=3), iterations=3)
lab, n = nd.label(solid)
solid = lab == 1 + np.argmax(nd.sum(solid, lab, range(1, n + 1)))
hull = nd.binary_fill_holes(solid)
solid = nd.binary_erosion(solid, iterations=5)   # no white rim
eyes = nd.binary_erosion(hull, iterations=20) & ~solid
el, n = nd.label(eyes)
eyes = np.isin(el, 1 + np.argsort(-nd.sum(eyes, el, range(1, n + 1)))[:2])
face = nd.binary_erosion(hull, iterations=5) & ~eyes
ex = [c[1] for c in nd.center_of_mass(eyes, nd.label(eyes)[0], [1, 2])]
ey = nd.center_of_mass(eyes)[0]
print("eyes", ex, ey, "face", np.argwhere(face).min(0), np.argwhere(face).max(0))

# ---- his head: how far forward its front stands, seen from the front
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=body)
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
arm.data.pose_position = "REST"
bpy.context.view_layer.update()
m = [o for o in bpy.data.objects if o.type == "MESH" and len(o.data.vertices) > 5000][0]
m.data.calc_loop_triangles()
P = np.array([m.matrix_world @ v.co for v in m.data.vertices])
T = np.array([t.vertices for t in m.data.loop_triangles])
MM = 0.001
X0, Z0, W, H = -0.13, 1.36, 260, 360      # one cell = 1 mm
front = np.full((H, W), -9.0)
for t in T:
    p = P[t]
    if p[:, 2].max() < Z0 or p[:, 0].max() < X0 or p[:, 0].min() > X0 + W * MM or p[:, 1].min() > 0.02:
        continue
    q = np.stack([(p[:, 0] - X0) / MM, (p[:, 2] - Z0) / MM], 1)
    lo, hi = np.floor(q.min(0)).astype(int).clip(0), np.ceil(q.max(0)).astype(int)
    hi = np.minimum(hi, [W - 1, H - 1])
    if (hi < lo).any():
        continue
    gx, gy = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
    d = (q[1, 1] - q[2, 1]) * (q[0, 0] - q[2, 0]) + (q[2, 0] - q[1, 0]) * (q[0, 1] - q[2, 1])
    if abs(d) < 1e-9:
        continue
    u = ((q[1, 1] - q[2, 1]) * (gx - q[2, 0]) + (q[2, 0] - q[1, 0]) * (gy - q[2, 1])) / d
    v = ((q[2, 1] - q[0, 1]) * (gx - q[2, 0]) + (q[0, 0] - q[2, 0]) * (gy - q[2, 1])) / d
    ok = (u >= -0.01) & (v >= -0.01) & (u + v <= 1.01)
    y = -(u * p[0, 1] + v * p[1, 1] + (1 - u - v) * p[2, 1])
    s = front[lo[1]:hi[1] + 1, lo[0]:hi[0] + 1]
    s[ok] = np.maximum(s, y)[ok]

# picture -> metres: the slits sit on his eyes, the chin of the mask goes under his beard
EYE_X, EYE_Z, CX = 0.042, 1.553, -0.002
sx = 2 * EYE_X / (ex[1] - ex[0]) * 1.06
mid = (ex[0] + ex[1]) / 2
top, bot = np.argwhere(face).min(0)[0], np.argwhere(face).max(0)[0]
up, down = (1.668 - EYE_Z) / (ey - top), (EYE_Z - 1.397) / (bot - ey)
def world(p):
    p = np.asarray(p, float)
    return np.stack([CX + (p[:, 0] - mid) * sx, EYE_Z + np.where(p[:, 1] < ey, (ey - p[:, 1]) * up, (ey - p[:, 1]) * down)], 1)

# the shape: over everything of the face, smooth, bent back at the sides like a real mask
f = np.where(front < 0.03, 0.03, front)
f = nd.grey_dilation(f, footprint=np.hypot(*np.mgrid[-3:4, -3:4]) <= 3)
soft = nd.gaussian_filter(f, 6)
soft = np.maximum(soft, nd.gaussian_filter(np.maximum(f, soft), 4))
gz, gx = np.mgrid[0:H, 0:W] * MM
gx, gz = gx + X0 - CX, gz + Z0
bend = 0.139 - 11.5 * np.clip(np.abs(gx) - 0.012, 0, 1) ** 2 - 1.1 * np.clip(gz - 1.60, 0, 1) ** 1.4 - 0.9 * np.clip(1.44 - gz, 0, 1) ** 1.3
shape = nd.gaussian_filter(np.maximum(soft + 0.003, bend), 3)
shape = nd.gaussian_filter(np.maximum(shape, nd.grey_dilation(front, size=(5, 5)) + 0.004), 1.2)   # no hair through it

def bump(p, cx, cy, wx, wy):
    return np.exp(-((p[:, 0] - cx) / wx) ** 2 - ((p[:, 1] - cy) / wy) ** 2)
def depth(p):
    w = world(p)
    y = nd.map_coordinates(shape, [(w[:, 1] - Z0) / MM, (w[:, 0] - X0) / MM], order=1, mode="nearest")
    x, v = p[:, 0], p[:, 1]
    nose = np.clip((v - 900) / 300, 0, 1) * np.clip((1290 - v) / 60, 0, 1) * np.exp(-((x - mid) / (40 + 55 * np.clip((v - 900) / 330, 0, 1))) ** 2)
    y = y + 0.013 * nose
    y += 0.005 * (bump(p, 700, 800, 190, 55) + bump(p, 1232, 800, 190, 55))          # brows
    y += 0.004 * (bump(p, 620, 1100, 120, 90) + bump(p, 1312, 1100, 120, 90))        # cheekbones
    y += 0.005 * (bump(p, mid, 1385, 130, 28) + bump(p, mid, 1455, 130, 30)) + 0.005 * bump(p, mid, 1610, 130, 70)
    y -= 0.004 * (bump(p, 715, 945, 150, 60) + bump(p, 1235, 945, 150, 60))
    return y

# ---- points: the outline, the slits and the cracks closely, the rest loosely
def edge(mask, step):
    b = mask & ~nd.binary_erosion(mask)
    p = np.argwhere(b)[:, ::-1].astype(float)
    keep = []
    for q in p:
        if not keep or np.min(np.hypot(*(np.array(keep) - q).T)) >= step:
            keep.append(q)
    return np.array(keep)
def along(line, step, jag):
    rs = np.random.RandomState(int(line[0][0]))
    pts = []
    for p, q in zip(line[:-1], line[1:]):
        p, q = np.array(p, float), np.array(q, float)
        k = max(1, int(np.hypot(*(q - p)) / step))
        for i in range(k):
            o = np.array([q[1] - p[1], p[0] - q[0]]) / np.hypot(*(q - p)) * (rs.uniform(-jag, jag) if i else 0)
            pts.append(p + (q - p) * i / k + o)
    return pts + [np.array(line[-1], float)]
lines = {w: [along(l, 26, 7) for l in ls] for w, ls in CRACKS.items()}
cut = Image.new("L", (N, N), 0)
for ls in lines.values():
    for l in ls:
        ImageDraw.Draw(cut).line([tuple(p) for p in l], fill=255, width=3)
part, n = nd.label(face & (np.asarray(cut) == 0))
big = [i for i in range(1, n + 1) if (part == i).sum() > 4000]
print("pieces", len(big), [(int((part == i).sum())) for i in big])
near = nd.distance_transform_edt(~np.isin(part, big), return_indices=True)[1]
part = part[near[0], near[1]]

outer = edge(nd.binary_fill_holes(face), 34)
slit = edge(nd.binary_dilation(eyes, iterations=1), 16)
cp = np.array([p for ls in lines.values() for l in ls for p in l if 0 <= p[0] < N and 0 <= p[1] < N and hull[int(p[1]), int(p[0])]])
pts = [*outer, *slit]
for p in cp:
    if np.min(np.hypot(*(np.array(pts) - p).T)) > 9:
        pts.append(p)
rs = np.random.RandomState(4)
inn = nd.binary_erosion(face, iterations=14)
for y in range(150, N, 40):
    for x in range(400, 1540, 40):
        q = np.array([x + (y // 40 % 2) * 20, y]) + rs.uniform(-6, 6, 2)
        if inn[int(q[1]), int(q[0])] and np.min(np.hypot(*(np.array(pts) - q).T)) > 24:
            pts.append(q)
pts = np.array(pts)
tri = Delaunay(pts).simplices
c = pts[tri].mean(1).astype(int)
tri = tri[face[c[:, 1], c[:, 0]]]
c = pts[tri].mean(1).astype(int)
own = part[c[:, 1], c[:, 0]]
w = world(pts)
y = depth(pts)
V = np.stack([w[:, 0], -y, w[:, 1]], 1)
print("points", len(pts), "triangles", len(tri), "size", np.ptp(V, 0))

# ---- pictures: colours (white outside becomes the rim's grey), and the cracks
x0, x1, y0, y1 = 420, 1512, 170, 1768
col = np.asarray(im)[y0:y1, x0:x1]
bad = ~nd.binary_erosion(hull, iterations=6)[y0:y1, x0:x1] | nd.binary_dilation(eyes, iterations=3)[y0:y1, x0:x1]
k = nd.distance_transform_edt(bad, return_indices=True)[1]
tw, th = 700, 1024
tex = Image.fromarray(col[k[0], k[1]]).resize((tw, th), Image.LANCZOS)
ci = Image.new("L", (N, N), 0)
for wk in sorted(CRACKS, reverse=True):
    for l in lines[wk]:
        for i in range(len(l) - 1):
            ImageDraw.Draw(ci).line([tuple(l[i]), tuple(l[i + 1])], fill=wk * 25, width=9 if i < len(l) - 2 else 6)
ci.crop((x0, y0, x1, y1)).resize((tw, th), Image.NEAREST).save(crk, optimize=True)
uv = np.stack([(pts[:, 0] - x0) / (x1 - x0), 1 - (pts[:, 1] - y0) / (y1 - y0)], 1)

tmp = tempfile.mkdtemp()
tex.save(os.path.join(tmp, "mask_c.jpg"), quality=90)
bpy.ops.wm.read_factory_settings(use_empty=True)
mat = bpy.data.materials.new("mask")
mat.use_nodes = True
nt = mat.node_tree
ti = nt.nodes.new("ShaderNodeTexImage")
ti.image = bpy.data.images.load(os.path.join(tmp, "mask_c.jpg"))
bs = [n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"][0]
bs.inputs["Roughness"].default_value = 0.35
nt.links.new(ti.outputs[0], bs.inputs["Base Color"])
THICK = 0.005
for i, pid in enumerate(big):
    t = tri[own == pid]
    ids = np.unique(t)
    at = {j: k for k, j in enumerate(ids)}
    nv = len(ids)
    back = V[ids] + np.array([0, THICK, 0])
    vs = np.r_[V[ids], back]
    fs, ed = [], {}
    for q in t:
        q = [at[j] for j in q]
        nrm = np.cross(vs[q[1]] - vs[q[0]], vs[q[2]] - vs[q[0]])
        if nrm[1] > 0:
            q = q[::-1]
        fs.append(q)
        for e in zip(q, q[1:] + q[:1]):
            ed[e] = 1
    rim = [[b, a_, a_ + nv, b + nv] for a_, b in ed if (b, a_) not in ed]
    me = bpy.data.meshes.new("p%d" % i)
    me.from_pydata([tuple(p) for p in vs], [], [list(map(int, q)) for q in fs + rim])
    ul = me.uv_layers.new()
    for lp in me.loops:
        ul.data[lp.index].uv = uv[ids[lp.vertex_index % nv]]
    me.materials.append(mat)
    me.shade_flat() if hasattr(me, "shade_flat") else None
    o = bpy.data.objects.new("p%d" % i, me)
    bpy.context.scene.collection.objects.link(o)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_image_format="JPEG", export_jpeg_quality=88, export_animations=False)
print(os.path.getsize(out))
if prev:
    import math
    old = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=body)
    [bpy.data.objects.remove(o) for o in list(bpy.data.objects) if o.name.startswith("Icosphere")]
    [setattr(o.data, "pose_position", "REST") for o in bpy.data.objects if o.type == "ARMATURE"]
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 12
    sc.render.resolution_x = sc.render.resolution_y = 600
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (.8, .8, .8, 1)
    shots = []
    for i, ang in enumerate([0, 40, 90, -30]):
        cd = bpy.data.cameras.new("c")
        cd.type = "ORTHO"
        cd.ortho_scale = 0.42
        co = bpy.data.objects.new("c", cd)
        r = math.radians(ang)
        co.location = (-2 * math.sin(r), -2 * math.cos(r), 1.56)
        co.rotation_euler = (math.pi / 2, 0, -r)
        sc.collection.objects.link(co)
        sc.camera = co
        sc.render.filepath = os.path.join(tmp, "s%d.png" % i)
        bpy.ops.render.render(write_still=True)
        shots.append(Image.open(sc.render.filepath).convert("RGB"))
    sheet = Image.new("RGB", (2400, 600))
    for i, s in enumerate(shots):
        sheet.paste(s, (600 * i, 0))
    sheet.save(prev)
