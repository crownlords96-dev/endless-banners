"""Gorgo's giant shield (ultimate "Shield of Sparta") from Yahya's picture, without a 3D service.

    python3 -I tools/b3d_ult_shield.py PICTURE.jpg OUT.glb [PREVIEW.png]

The picture shows the shield at an angle. Its rings are circles in truth, so the view is
undone ring by ring (each ring has its own centre: the face is domed), which gives the face
as seen straight on. The body is turned on a lathe, the sun's rays and the sun are raised,
the fine carving goes into a normal map. The back is a bronze bowl lined with crimson.
Radius 1, face along +z in the game, standing upright.
"""
import sys, math, os, tempfile
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.optimize import least_squares

pic, out = sys.argv[1], sys.argv[2]
prev = sys.argv[3] if len(sys.argv) > 3 else ""
a = np.asarray(Image.open(pic).convert("RGB")).astype(float)

# ---- the red ring's two edges -> the view
red = (a[..., 0] - a[..., 1] > 70) & (a[..., 1] < 120) & (a[..., 2] < 120)
red = nd.binary_closing(nd.binary_opening(red, iterations=2), iterations=8)
inner, outer = [], []
for t in np.linspace(0, 2 * np.pi, 240, endpoint=False):
    r = np.arange(300, 900)
    x = (1120 + r * np.cos(t)).astype(int).clip(0, 2047)
    y = (1025 + r * np.sin(t)).astype(int).clip(0, 2047)
    m = np.where(red[y, x])[0]
    if len(m) > 40:
        inner.append((x[m[0]], y[m[0]]))
        outer.append((x[m[-1]], y[m[-1]]))
inner, outer = np.array(inner, float), np.array(outer, float)

def view(p, P):
    q = (P - 1024) / 1000
    w = 1 + p[6] * q[:, 0] + p[7] * q[:, 1]
    return np.stack([(p[0] * q[:, 0] + p[1] * q[:, 1] + p[2]) / w, (p[4] * q[:, 0] + p[3] * q[:, 1] + p[5]) / w], 1)

s = least_squares(lambda p: np.r_[np.hypot(*view(p, outer).T) - 1, np.hypot(*view(p, inner).T) - p[8], p[4] * 5],
    [1.6, 0, -.1, 1.55, 0, 0, 0, 0, .75], loss="soft_l1", f_scale=.01)
p = s.x
back = np.linalg.inv(np.array([[p[0], p[1], p[2]], [p[4], p[3], p[5]], [p[6], p[7], 1]]))
# each ring in that view: radius, centre x, y, half width, half height
K = np.array([[0, 767, 692, 0, 0], [217, 767, 705, 217, 215], [497, 767, 758, 497, 497], [580, 769, 782, 579, 582],
    [608, 772, 791, 608, 609], [722, 783, 823, 720, 722]], float)
N, EDGE = 1024, .985
u = (np.arange(N) + .5) / N * 2 - 1
X, Y = np.meshgrid(u, u)
rr = np.hypot(X, Y) / EDGE
r, th = np.minimum(rr * 722, 719), np.arctan2(Y, X)
cx, cy, rx, ry = [np.interp(r, K[:, 0], K[:, i]) for i in (1, 2, 3, 4)]
q = back @ np.stack([((cx + rx * np.cos(th)) / 768 - 1).ravel() * 1.36, ((cy + ry * np.sin(th)) / 768 - 1).ravel() * 1.36, np.ones(N * N)])
q = q[:2] / q[2] * 1000 + 1024
face = np.stack([nd.map_coordinates(a[..., k], [q[1], q[0]], order=1, mode="nearest").reshape(N, N) for k in range(3)], -1).clip(0, 255)
# the painter's light came from the upper left: even it out, the game has its own sun
lum = face.mean(2)
wide = nd.gaussian_filter(lum, 150)
face = (face * (wide.mean() / wide)[..., None] ** .5).clip(0, 255)

# ---- the raised rays: gold is yellower than bronze
gold = nd.gaussian_filter((face[..., 1] - face[..., 2]) / (face[..., 0] + 1), 3)
rn = rr * 722
rays = nd.binary_opening((gold > .30) & (rn > 214) & (rn < 478), iterations=3)
rays = nd.binary_closing(rays, iterations=5)
deep = np.minimum(nd.distance_transform_edt(rays), 16) / 16
H = nd.gaussian_filter(np.sin(deep * math.pi / 2), 2) * .030

# ---- the lathe: radius, height of the face
PROF = np.array([[0, .315], [.10, .31], [.20, .285], [.245, .262], [.25, .285], [.29, .287], [.30, .245], [.40, .222], [.52, .185],
    [.66, .13], [.672, .15], [.688, .15], [.70, .115], [.80, .068], [.806, .095], [.838, .095], [.846, .052], [.945, .02], [.952, .06],
    [.985, .066], [1.0, .045]])
lathe = lambda x: np.interp(x, PROF[:, 0], PROF[:, 1])
fine = (nd.gaussian_filter(lum, 1.2) - nd.gaussian_filter(lum, 7)) / 255 * .02
Z = H + fine
gy, gx = np.gradient(Z, 2 / N)
nx, ny, nz = -gx * 1.0, gy * 1.0, np.ones_like(gx)
ln = np.sqrt(nx * nx + ny * ny + 1)
nrm = np.stack([nx / ln, ny / ln, nz / ln], -1) * .5 + .5

# ---- the back: bronze rim, crimson lining with worn spots, straps come as geometry
rng = np.random.default_rng(4)
grain = nd.gaussian_filter(rng.normal(size=(N, N)), 14) * 14 + nd.gaussian_filter(rng.normal(size=(N, N)), 2) * 1.5
bronze = face[(rn > 640) & (rn < 700)].mean(0)
lining = np.array([104, 24, 24.])
k = np.clip((rr - .86) / .015, 0, 1)[..., None]
inside = lining * (1 + .55 * grain[..., None] * .4) * (1.12 - .35 * rr[..., None].clip(0, 1))
rim = bronze * 1.05 * (1 + .25 * grain[..., None] * .3)
backp = (inside * (1 - k) + rim * k)
for ring in (.30, .58):      # two sewn seams
    seam = np.exp(-((rr - ring) / .006) ** 2)[..., None]
    backp = backp * (1 - .45 * seam)
backp = backp.clip(0, 255)

tmp = tempfile.mkdtemp()
def save(nm, arr, mode="RGB"):
    f = os.path.join(tmp, nm)
    Image.fromarray(arr.astype("uint8"), mode).save(f, quality=90)
    return f
f_face, f_nrm, f_back = save("face.jpg", face), save("normal.jpg", nrm * 255), save("back.jpg", backp)

import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)

def material(nm, col, nrmf="", metal=.4, rough=.42):
    m = bpy.data.materials.new(nm); m.use_nodes = True
    t = m.node_tree; b = t.nodes["Principled BSDF"]
    b.inputs["Metallic"].default_value = metal; b.inputs["Roughness"].default_value = rough
    im = t.nodes.new("ShaderNodeTexImage"); im.image = bpy.data.images.load(col); t.links.new(im.outputs[0], b.inputs["Base Color"])
    if nrmf:
        ni = t.nodes.new("ShaderNodeTexImage"); ni.image = bpy.data.images.load(nrmf); ni.image.colorspace_settings.name = "Non-Color"
        nm_ = t.nodes.new("ShaderNodeNormalMap"); t.links.new(ni.outputs[0], nm_.inputs["Color"]); t.links.new(nm_.outputs[0], b.inputs["Normal"])
    return m

def disc(nm, rings, seg, zf, mat, flip):
    """rings -> a round sheet; (x, z up, -y toward the viewer in Blender = +z in the game)"""
    v, f, uv = [], [], []
    v.append((0, -zf(0, 0, 0), 0)); uv.append((.5, .5))
    for R in rings:
        for i in range(seg):
            t = 2 * math.pi * i / seg; x, y = R * math.cos(t), R * math.sin(t)
            v.append((x, -zf(R, x, y), y)); uv.append((x * EDGE / 2 + .5, y * EDGE / 2 + .5))
    for i in range(seg):
        f.append((0, 1 + i, 1 + (i + 1) % seg))
        for j in range(len(rings) - 1):
            o, n = 1 + j * seg, 1 + (j + 1) * seg; k_ = (i + 1) % seg
            f.append((o + i, n + i, n + k_, o + k_))
    if flip:
        f = [tuple(reversed(t)) for t in f]
    me = bpy.data.meshes.new(nm); me.from_pydata(v, [], f)
    l = me.uv_layers.new()
    for lp in me.loops: l.data[lp.index].uv = uv[lp.vertex_index]
    me.materials.append(mat)
    for q_ in me.polygons: q_.use_smooth = True
    ob = bpy.data.objects.new(nm, me); bpy.context.collection.objects.link(ob)
    return ob

def bump(x, y):
    return H[int(np.clip((1 - y * EDGE) / 2 * N, 0, N - 1)), int(np.clip((x * EDGE + 1) / 2 * N, 0, N - 1))]

rings = sorted(set(np.round(np.r_[PROF[1:, 0], np.linspace(.05, .24, 5), np.linspace(.31, .65, 14), .75, .89], 4)))
m_face = material("face", f_face, f_nrm)
m_back = material("back", f_back, "", .15, .7)
disc("Face", rings, 112, lambda R, x, y: float(lathe(R)) + bump(x, y), m_face, False)
# the bowl behind it, 5 cm thick, then the edge between the two
bowl = lambda R, x, y: float(np.interp(R, [0, .3, .6, .86, .87, .99, 1.0], [.25, .185, .10, -.005, -.03, -.045, -.03]))
disc("Back", [.1, .2, .3, .45, .6, .75, .86, .87, .99, 1.0], 112, bowl, m_back, True)
v, f, uv = [], [], []
for i in range(112):
    t = 2 * math.pi * i / 112; x, y = math.cos(t), math.sin(t)
    for z in (.045, .015, -.03):
        R = 1.0 if z != .015 else 1.012
        v.append((x * R, -z, y * R)); uv.append((x * .975 * EDGE / 2 + .5, y * .975 * EDGE / 2 + .5))
for i in range(112):
    n = (i + 1) % 112
    for j in (0, 1): f.append((i * 3 + j, i * 3 + j + 1, n * 3 + j + 1, n * 3 + j))
me = bpy.data.meshes.new("Edge"); me.from_pydata(v, [], f); l = me.uv_layers.new()
for lp in me.loops: l.data[lp.index].uv = uv[lp.vertex_index]
me.materials.append(m_face)
for q_ in me.polygons: q_.use_smooth = True
bpy.context.collection.objects.link(bpy.data.objects.new("Edge", me))
# the arm band and the hand grip of a hoplite's shield
for nm, x0, w, h in (("Band", -.02, .30, .16), ("Grip", .62, .13, .05)):
    vv, ff = [], []
    n = 14
    for i in range(n + 1):
        t = math.pi * i / n
        for y in (-h, h):
            for d in (1.0, 1.12):
                vv.append((x0 + math.cos(t) * w * d * .5, .0 - float(bowl(abs(x0), 0, 0)) + math.sin(t) * w * d * .75, y * .5))
    for i in range(n):
        A, B = i * 4, i * 4 + 4
        for c, d in ((0, 1), (1, 3), (3, 2), (2, 0)): ff.append((A + c, A + d, B + d, B + c))
    me = bpy.data.meshes.new(nm); me.from_pydata(vv, [], ff); l = me.uv_layers.new()
    for lp in me.loops: l.data[lp.index].uv = (.5 + .46 * math.cos(lp.index % 7 * .1), .5 + .46 * math.sin(lp.index % 7 * .1))
    me.materials.append(m_back); me.update()
    bpy.context.collection.objects.link(bpy.data.objects.new(nm, me))
bpy.ops.object.select_all(action="SELECT")
for o in bpy.context.selected_objects:
    bpy.context.view_layer.objects.active = o
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.object.mode_set(mode="OBJECT")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_image_format="AUTO", export_tangents=True)
print("triangles", sum(len(o.data.polygons) * 2 for o in bpy.data.objects if o.type == "MESH"), os.path.getsize(out) // 1024, "KB")

if prev:
    sc = bpy.context.scene
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.6, .6, .65, 1)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3; sun.rotation_euler = (.8, 0, .5); bpy.context.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); bpy.context.collection.objects.link(cam); sc.camera = cam
    from mathutils import Vector
    sc.render.engine = "CYCLES"; sc.cycles.samples = 12; sc.cycles.device = "CPU"
    sc.render.resolution_x = sc.render.resolution_y = 560
    sh = []
    for i, at in enumerate([(1.6, -3.6, .7), (3.6, -1.3, .4), (-1.3, 3.7, .7)]):
        cam.location = at; cam.rotation_euler = (Vector((0, 0, 0)) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(tmp, "p%d.png" % i); bpy.ops.render.render(write_still=True); sh.append(Image.open(sc.render.filepath).convert("RGB"))
    im = Image.new("RGB", (560 * 3, 560))
    for i, x in enumerate(sh): im.paste(x, (560 * i, 0))
    im.save(prev)
