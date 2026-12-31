"""One side of Constantine's castle (ultimate "Walls of the New Rome") from Yahya's picture.

    python3 -I tools/b3d_ult_wall.py PICTURE.jpg OUT.glb [PREVIEW.png]

The flat stone faces of the picture are straightened (each by its four corners) into one
sheet, and the wall, gate and tower are built as simple solids wearing them. The game sets
four of these around the commander. Metres; the hinge (foot of the wall, its middle) is the
origin, the outer face looks along +z in the game, the tower stands at the +x end.
"""
import sys, math, os, tempfile
import numpy as np
from PIL import Image
from scipy import ndimage as nd

pic, out = sys.argv[1], sys.argv[2]
prev = sys.argv[3] if len(sys.argv) > 3 else ""
im = Image.open(pic).convert("RGB")
k = im.width / 1932

def rect(q, w, h):
    A, B = [], []
    for (x, y), (X, Y) in zip([(0, 0), (w, 0), (w, h), (0, h)], q):
        X *= k; Y *= k
        A += [[x, y, 1, 0, 0, 0, -X * x, -X * y], [0, 0, 0, x, y, 1, -Y * x, -Y * y]]; B += [X, Y]
    return im.transform((w, h), Image.PERSPECTIVE, np.linalg.solve(np.array(A, float), np.array(B, float)), Image.BICUBIC)

wall = rect([(553, 1066), (1228, 1109), (1228, 1661), (553, 1564)], 1024, 660).crop((0, 0, 1024, 646))
front = rect([(1270, 506), (1588, 504), (1584, 1200), (1263, 1184)], 420, 920)
plain = rect([(1263, 1040), (1585, 1052), (1582, 1645), (1260, 1603)], 420, 760)
head = rect([(1229, 350), (1610, 329), (1612, 436), (1229, 444)], 512, 130)
base = rect([(1236, 1613), (1590, 1652), (1588, 1738), (1236, 1687)], 512, 130)
body = rect([(1534, 280), (1606, 276), (1606, 322), (1534, 324)], 140, 110)
cap = rect([(1532, 254), (1606, 249), (1606, 266), (1532, 270)], 160, 44)

W, H = 2048, 1024
AT = {"wall": (0, 0), "front": (1032, 0), "plain": (1460, 0), "head": (0, 654), "base": (518, 654), "body": (0, 792), "cap": (150, 792)}
sheet = Image.new("RGB", (W, H), (160, 145, 118))
for n in AT:
    p = globals()[n]
    sheet.paste(p.resize((p.width + 8, p.height + 8)), (AT[n][0] - 4, AT[n][1] - 4)); sheet.paste(p, AT[n])
SZ = {n: globals()[n].size for n in AT}
a = np.asarray(sheet).astype(float)
# lighter mortar shadows: the game's sun and the relief make their own
lum = a.mean(2)
a = (a * (1.03 + .10 * np.clip((120 - lum) / 120, 0, 1))[..., None]).clip(0, 255)
Z = (nd.gaussian_filter(lum, 1.3) - nd.gaussian_filter(lum, 11)) / 255 * 9
gy, gx = np.gradient(Z)
ln = np.sqrt(gx * gx + gy * gy + 1)
nrm = np.stack([-gx / ln, gy / ln, 1 / ln], -1) * .5 + .5
tmp = tempfile.mkdtemp()
fc, fn = os.path.join(tmp, "stone.jpg"), os.path.join(tmp, "stone_normal.jpg")
Image.fromarray(a.astype("uint8")).save(fc, quality=88); Image.fromarray((nrm * 255).astype("uint8")).save(fn, quality=85)

V, F, UV = [], [], []
def quad(pts, n, uv):
    """pts in game-ish axes (x right, z up, d outward); uv = pixels in part n"""
    i = len(V)
    V.extend((x, -d, z) for x, z, d in pts); F.append(tuple(range(i, i + len(pts))))
    ox, oy = AT[n]
    UV.extend(((ox + u) / W, 1 - (oy + v) / H) for u, v in uv)

def box(x0, x1, z0, z1, d0, d1, n, uv=None, sides="fblrtu", n2=None, uv2=None, taper=0.0):
    """uv = (u0, v0, u1, v1) of the front; the other sides wear n2/uv2 (or the same)"""
    uv = uv or (0, 0, *SZ[n]); n2 = n2 or n; uv2 = uv2 or (uv if n2 == n else (0, 0, *SZ[n2]))
    r = lambda q: [(q[0], q[3]), (q[2], q[3]), (q[2], q[1]), (q[0], q[1])]
    t = taper     # the lower front edge drawn back (corbels)
    if "f" in sides: quad([(x0, z0, d1 - t), (x1, z0, d1 - t), (x1, z1, d1), (x0, z1, d1)], n, r(uv))
    if "b" in sides: quad([(x1, z0, d0), (x0, z0, d0), (x0, z1, d0), (x1, z1, d0)], n2, r(uv2))
    if "r" in sides: quad([(x1, z0, d1 - t), (x1, z0, d0), (x1, z1, d0), (x1, z1, d1)], n2, r(uv2))
    if "l" in sides: quad([(x0, z0, d0), (x0, z0, d1 - t), (x0, z1, d1), (x0, z1, d0)], n2, r(uv2))
    if "t" in sides: quad([(x0, z1, d1), (x1, z1, d1), (x1, z1, d0), (x0, z1, d0)], n2, r(uv2))
    if "u" in sides: quad([(x0, z0, d0), (x1, z0, d0), (x1, z0, d1 - t), (x0, z0, d1 - t)], n2, r(uv2))

def merlon(x, d, z, w, dep, h):
    box(x - w / 2, x + w / 2, z, z + h, d - dep / 2, d + dep / 2, "body", sides="fblr")
    o, c0, c1 = .035, z + h, z + h + .075
    box(x - w / 2 - o, x + w / 2 + o, c0, c0 + .045, d - dep / 2 - o, d + dep / 2 + o, "cap", (0, 18, 160, 44), "fblru")
    lo = [(x - w / 2 - o, d + dep / 2 + o), (x + w / 2 + o, d + dep / 2 + o), (x + w / 2 + o, d - dep / 2 - o), (x - w / 2 - o, d - dep / 2 - o)]
    hi = [(x - w / 2 + .02, d + dep / 2 - .02), (x + w / 2 - .02, d + dep / 2 - .02), (x + w / 2 - .02, d - dep / 2 + .02), (x - w / 2 + .02, d - dep / 2 + .02)]
    for i in range(4):
        j = (i + 1) % 4
        quad([(lo[i][0], c0 + .045, lo[i][1]), (lo[j][0], c0 + .045, lo[j][1]), (hi[j][0], c1, hi[j][1]), (hi[i][0], c1, hi[i][1])], "cap", [(0, 18), (160, 18), (150, 2), (10, 2)])
    quad([(p[0], c1, p[1]) for p in hi], "cap", [(8, 16), (150, 16), (150, 2), (8, 2)])

# ---- the wall: front projection of the straightened panel
WW, WH = 3.8, 2.3
sx, sz = WW / 1024, WH / 646
PX = lambda u: u * sx - WW / 2
PZ = lambda v: (646 - v) * sz
WALL, ARCH, DOOR, BACK = 0.0, .09, -.14, -.46
def sheetq(pts, d):      # flat pieces of the front, given in panel pixels
    quad([(PX(u), PZ(v), d) for u, v in pts], "wall", pts)
CX, CY, n = 553, 350, 14
inn = [(385, 646)] + [(CX - 168 * math.cos(t), CY - 143 * math.sin(t)) for t in np.linspace(0, math.pi, n)] + [(721, 646)]
ou = [(293, 646)] + [(CX - 256 * math.cos(t), CY - 196 * math.sin(t)) for t in np.linspace(0, math.pi, n)] + [(805, 646)]
sheetq([(0, 646), (293, 646), (297, 350), (297, 0), (0, 0)], WALL)
sheetq([(805, 646), (1024, 646), (1024, 0), (809, 0), (809, 350)], WALL)
for i in range(1, n):
    (x0, y0), (x1, y1) = ou[i], ou[i + 1]
    sheetq([(x0, y0), (x1, y1), (x1, 0), (x0, 0)], WALL)
def ribbon(c, d0, d1, turn):
    for i in range(len(c) - 1):
        p = [(PX(c[i][0]), PZ(c[i][1]), d0), (PX(c[i + 1][0]), PZ(c[i + 1][1]), d0), (PX(c[i + 1][0]), PZ(c[i + 1][1]), d1), (PX(c[i][0]), PZ(c[i][1]), d1)]
        quad(p[::-1] if turn else p, "body", [(0, 100), (130, 100), (130, 10), (0, 10)])
for i in range(len(ou) - 1):
    sheetq([ou[i], inn[i], inn[i + 1], ou[i + 1]], ARCH)
ribbon(ou, WALL, ARCH, True)
ribbon(inn, DOOR, ARCH, False)
sheetq(inn[::-1], DOOR)
P = lambda u0, v0, u1, v1, d, d0=WALL, **q: box(PX(u0), PX(u1), PZ(v1), PZ(v0), d0, d, "wall", (u0, v0, u1, v1), n2="body", **q)
P(497, 132, 608, 208, ARCH + .05, sides="flrtu")                 # keystone
for u0, u1 in ((283, 387), (719, 812)):
    P(u0, 348, u1, 398, ARCH + .04, sides="flrtu"); P(u0, 590, u1, 646, ARCH + .04, sides="flrt")
P(0, 566, 284, 646, .07, sides="flrt"); P(812, 562, 1024, 646, .07, sides="flrt")
P(0, 0, 1024, 26, .20, sides="fu")                               # brick string course
for c in (64, 180, 297, 415, 535, 652, 768, 885, 1000):
    P(c - 23, 28, c + 19, 76, .18, sides="flru", taper=.12)
quad([(WW / 2, 0, BACK), (-WW / 2, 0, BACK), (-WW / 2, WH, BACK), (WW / 2, WH, BACK)], "wall", [(0, 646), (1024, 646), (1024, 0), (0, 0)])
box(-WW / 2, WW / 2, 0, WH, BACK, WALL, "plain", (0, 0, 420, 420), "l")      # its end and its foot, seen when it falls
box(-WW / 2, WW / 2, 0, .01, BACK, .07, "base", sides="u")
box(-WW / 2, WW / 2, WH - .001, WH, BACK, .20, "head", sides="t")
box(-WW / 2, WW / 2, WH, WH + .15, .0, .20, "head", (0, 2, 512, 62), "fbt"); box(-WW / 2, WW / 2, WH, WH + .10, BACK - .04, BACK + .1, "head", (0, 2, 512, 62), "fbtu")
for i in range(7):
    merlon(-WW / 2 + (i + .5) * WW / 7, .10, WH + .15, .30, .20, .24)

# ---- the tower
TX, TW = WW / 2 + .60, 1.30
TD = -.23
S0, S1, HB = .30, 3.05, 3.47
h = TW / 2
def ring4(fn):
    """the same thing on the four sides; side 0 looks outward, 1 to +x, 2 inward, 3 to -x"""
    for s in range(4):
        c, q = round(math.cos(s * math.pi / 2)), round(math.sin(s * math.pi / 2))
        i = len(V); fn(s)
        for j in range(i, len(V)):
            x, y, z = V[j]; d = -y
            V[j] = (TX + x * c + d * q, -(TD + d * c - x * q), z)
def side(s):
    if s < 2: quad([(-h, S0, h), (h, S0, h), (h, S1, h), (-h, S1, h)], "front", [(0, 916), (420, 916), (420, 2), (0, 2)])
    else: quad([(-h, S0, h), (h, S0, h), (h, S1, h), (-h, S1, h)], "plain", [(0, 758), (420, 758), (420, 2), (0, 2)])
    b = h + .09
    quad([(-b, 0, b), (b, 0, b), (b, S0 + .03, b), (-b, S0 + .03, b)], "base", [(0, 128), (512, 128), (512, 12), (0, 12)])
    quad([(-b, S0 + .03, b), (b, S0 + .03, b), (h, S0 + .06, h), (-h, S0 + .06, h)], "base", [(0, 14), (512, 14), (500, 2), (10, 2)])
    g = h + .17
    quad([(-g, S1, g), (g, S1, g), (g, HB, g), (-g, HB, g)], "head", [(0, 129), (512, 129), (512, 1), (0, 1)])
    quad([(-h, S1, h), (h, S1, h), (g, S1, g), (-g, S1, g)], "body", [(0, 100), (130, 100), (130, 60), (0, 60)])
    for i in range(5):
        c = -h + .09 + i * (TW - .18) / 4
        box(c - .07, c + .07, S1 - .23, S1 + .01, h - .01, g - .015, "wall", (41, 28, 83, 76), "flru", n2="body", taper=.13)
    i0 = 0
    for c in (-g + .19, 0):
        merlon(c, g - .15, HB, .38, .30, .28)
    if s < 2:      # the banner hangs a hand's breadth off the stone
        u = lambda x: (x / 420 - .5) * TW
        z = lambda y: S1 - (y - 2) / 914 * (S1 - S0)
        cols, rows = [99, 134, 169, 203, 238, 272, 307], [92, 200, 330, 460, 608]
        dd = lambda x, y: h + .035 + .022 * math.sin((x - 99) / 208 * math.pi * 3) * (y - 60) / 550
        for A, B in zip(cols[:-1], cols[1:]):
            for R, T in zip(rows[:-1], rows[1:]):
                p = [(A, T), (B, T), (B, R), (A, R)]
                quad([(u(x), z(y), dd(x, y)) for x, y in p], "front", p)
            tip = lambda x: 608 + (1 - abs(x - 203) / 104) * 110
            p = [(A, tip(A)), (B, tip(B)), (B, 608), (A, 608)]
            quad([(u(x), z(y), dd(x, min(y, 608))) for x, y in p], "front", p)
        box(u(72), u(346), z(82), z(64), h + .01, h + .065, "front", (134, 66, 272, 82), "flrtu")
ring4(side)
box(TX - h - .09, TX + h + .09, 0, .01, TD - h - .09, TD + h + .09, "base", sides="u")
quad([(TX - h - .17, HB, TD + h + .17), (TX + h + .17, HB, TD + h + .17), (TX + h + .17, HB, TD - h - .17), (TX - h - .17, HB, TD - h - .17)], "plain", [(0, 420), (420, 420), (420, 0), (0, 0)])

import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)
m = bpy.data.materials.new("stone"); m.use_nodes = True
t = m.node_tree; b = t.nodes["Principled BSDF"]
b.inputs["Metallic"].default_value = 0; b.inputs["Roughness"].default_value = .9
i1 = t.nodes.new("ShaderNodeTexImage"); i1.image = bpy.data.images.load(fc); t.links.new(i1.outputs[0], b.inputs["Base Color"])
i2 = t.nodes.new("ShaderNodeTexImage"); i2.image = bpy.data.images.load(fn); i2.image.colorspace_settings.name = "Non-Color"
nm = t.nodes.new("ShaderNodeNormalMap"); t.links.new(i2.outputs[0], nm.inputs["Color"]); t.links.new(nm.outputs[0], b.inputs["Normal"])
me = bpy.data.meshes.new("Wall"); me.from_pydata(V, [], F); l = me.uv_layers.new()
for lp in me.loops: l.data[lp.index].uv = UV[lp.vertex_index]
me.materials.append(m); me.update()
ob = bpy.data.objects.new("Wall", me); bpy.context.collection.objects.link(ob)
bpy.context.view_layer.objects.active = ob; ob.select_set(True)
md = ob.modifiers.new("t", "TRIANGULATE"); bpy.ops.object.modifier_apply(modifier="t")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_image_format="AUTO", export_tangents=True)
print("triangles", len(ob.data.polygons), os.path.getsize(out) // 1024, "KB")

if prev:
    from mathutils import Vector
    sc = bpy.context.scene
    for r in range(1, 4):      # the whole castle
        o = ob.copy(); bpy.context.collection.objects.link(o)
        a_ = r * math.pi / 2; o.rotation_euler = (0, 0, a_); D = 2.73
        o.location = (0, 0, 0); o["r"] = r
    D = WW / 2 + .60 + .23
    for o in bpy.data.objects:
        a_ = o.rotation_euler[2]; o.location = (D * math.sin(a_), -D * math.cos(a_), 0)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.6, .6, .65, 1)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3; sun.rotation_euler = (.8, 0, .5); bpy.context.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); bpy.context.collection.objects.link(cam); sc.camera = cam
    sc.render.engine = "CYCLES"; sc.cycles.samples = 12; sc.cycles.device = "CPU"
    sc.render.resolution_x = sc.render.resolution_y = 760
    sh = []
    for i, (at, to) in enumerate([((3.4, -13, 3.6), (0, 0, 1.6)), ((-9, -9, 7.5), (0, 0, 1.2)), ((0, 1.9, 1.7), (0, -3, 1.3))]):
        cam.location = at; cam.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = 50 if i < 2 else 22
        sc.render.filepath = os.path.join(tmp, "p%d.png" % i); bpy.ops.render.render(write_still=True); sh.append(Image.open(sc.render.filepath).convert("RGB"))
    o_ = Image.new("RGB", (760 * 3, 760))
    for i, x in enumerate(sh): o_.paste(x, (760 * i, 0))
    o_.save(prev)
