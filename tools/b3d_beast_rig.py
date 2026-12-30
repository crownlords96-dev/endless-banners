"""Give a four-legged beast's still model (leaping, looking along glTF +z) bones and three
clips for battle3d's summons: "gather" (stands up, roars, crouches), "leap", "bound".
usage: python3 -I tools/b3d_beast_rig.py lion RAW.glb OUT.glb      (needs: pip install bpy)

Joints are read off the model by eye, in glTF axes (x to its left, y up, z forward), so a new
beast needs its own entry in BEASTS. Every bone turns only about the x axis; paws are placed
by a two-bone solve, so they stay where a pose puts them."""
import sys, math
import bpy, numpy as np
from mathutils import Vector, Matrix, Quaternion

BEASTS = {
    "lion": {
        "spine": [(0, .02, -.36), (0, -.02, -.12), (0, -.03, .14), (0, .06, .38), (-.03, .14, .58), (-.08, .14, .86)],
        "jaw": [(-.07, .10, .655), (-.09, -.04, .83)],
        "tail": [(0, .04, -.48), (-.05, .04, -.66), (-.04, .17, -.73), (0, .34, -.62), (.02, .47, -.70), (-.08, .50, -.93)],
        "fl": [(.20, -.03, .33), (.24, -.22, .40), (.20, -.23, .76), (.14, -.32, .92)],
        "fr": [(-.20, -.05, .33), (-.25, -.27, .42), (-.24, -.34, .74), (-.20, -.44, .89)],
        "hl": [(.12, -.03, -.35), (.16, -.25, -.30), (.16, -.31, -.57), (.17, -.52, -.74)],
        "hr": [(-.12, -.03, -.35), (-.15, -.23, -.32), (-.16, -.22, -.64), (-.18, -.46, -.81)],
        # the line between the jaws, seen from the side: from the hinge to between the teeth
        "bite": [(.10, .655), (.036, .87)], "jaw_back": .67,
    },
}
GROUND = -.565
SP = ["pelvis", "waist", "chest", "neck", "head"]

def B(p): return Vector((p[0], -p[2], p[1]))          # glTF -> Blender axes

which, src, out = sys.argv[-3:]
J = BEASTS[which]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
mesh = [o for o in bpy.data.objects if o.type == "MESH"][0]
bpy.context.view_layer.objects.active = mesh
mesh.select_set(True)
mesh.parent = None
bpy.ops.object.transform_apply()
# one skin again (the file splits it along the picture's seams), or the bones' heat finds no way
import bmesh
bm = bmesh.new(); bm.from_mesh(mesh.data)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
print("open edges:", sum(1 for e in bm.edges if not e.is_manifold), "of", len(bm.edges))
bm.to_mesh(mesh.data); bm.free()
for i in bpy.data.images:
    if i.size[0] > 1024: i.scale(1024, 1024)
for m in bpy.data.materials:
    b = [n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"][0]
    for l in list(m.node_tree.links):
        if l.to_node == b and l.to_socket.name != "Base Color": m.node_tree.links.remove(l)
    b.inputs["Metallic"].default_value = 0
    b.inputs["Roughness"].default_value = .6

# ------------------------------------------------------------------ bones
bones = {}      # name: (parent, head, tail)
for i, n in enumerate(SP): bones[n] = (SP[i - 1] if i else None, J["spine"][i], J["spine"][i + 1])
bones["jaw"] = ("head", *J["jaw"])
for i in range(5): bones[f"tail{i}"] = (f"tail{i-1}" if i else "pelvis", J["tail"][i], J["tail"][i + 1])
for leg in ("fl", "fr", "hl", "hr"):
    for i in range(3): bones[f"{leg}{i}"] = (f"{leg}{i-1}" if i else ("chest" if leg[0] == "f" else "pelvis"), J[leg][i], J[leg][i + 1])
arm = bpy.data.armatures.new("rig")
rig = bpy.data.objects.new("rig", arm)
bpy.context.scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
for n, (p, h, t) in bones.items():
    e = arm.edit_bones.new(n)
    e.head, e.tail = B(h), B(t)
    if p: e.parent = arm.edit_bones[p]
arm.edit_bones["jaw"].use_deform = False
bpy.ops.object.mode_set(mode="OBJECT")
mesh.select_set(True); rig.select_set(True)
bpy.ops.object.parent_set(type="ARMATURE_AUTO")

# ------------------------------------------------------------------ weights
V = np.array([v.co for v in mesh.data.vertices])
G = np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1)          # back in glTF axes
names = [g.name for g in mesh.vertex_groups]
W = np.zeros((len(V), len(names)))
for v in mesh.data.vertices:
    for g in v.groups: W[v.index, g.group] = g.weight
print("no weight:", int((W.sum(1) < 1e-4).sum()), "of", len(V))
def seg(p, a, b):
    a, b = np.array(a), np.array(b); t = np.clip(((p - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
    return np.linalg.norm(p - (a + t[:, None] * (b - a)), axis=1)
bare = np.where(W.sum(1) < 1e-4)[0]
if len(bare):
    D = np.stack([seg(G[bare], *bones[n][1:]) for n in names], 1); W[bare, D.argmin(1)] = 1
W /= W.sum(1, keepdims=True)
ix = {n: i for i, n in enumerate(names)}
# neighbours, for smoothing
E = np.array([e.vertices[:] for e in mesh.data.edges])
key = np.round(G, 4); _, same = np.unique(key, axis=0, return_inverse=True); same = same.ravel()
n_u = same.max() + 1
Eu = same[E]
def smooth(A, k, m=None):
    U = np.zeros((n_u, A.shape[1])); c = np.bincount(same, minlength=n_u)[:, None]
    np.add.at(U, same, A); U /= c
    for _ in range(k):
        N = np.zeros_like(U); d = np.zeros((n_u, 1))
        np.add.at(N, Eu[:, 0], U[Eu[:, 1]]); np.add.at(N, Eu[:, 1], U[Eu[:, 0]])
        np.add.at(d, Eu[:, 0], 1); np.add.at(d, Eu[:, 1], 1)
        U = .5 * U + .5 * N / np.maximum(d, 1)
    R = U[same]
    return R if m is None else np.where(m[:, None], R, A)
x, y, z = G.T
ss = lambda a, b, v: np.clip((v - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((v - a) / (b - a), 0, 1))
# the head with its crown and the mane never follow a leg
face = ss(.50, .62, z) * ss(-.16, -.06, y)
legs = [ix[n] for n in names if n[:2] in ("fl", "fr")]
lift = W[:, legs].sum(1) * face
W[:, legs] *= (1 - face)[:, None]; W[:, ix["head"]] += lift
W = smooth(W, 3)
# the lower jaw
(hy, hz), (ty, tz) = J["bite"]
line = hy + (z - hz) * (ty - hy) / (tz - hz)
jaw = (z > J["jaw_back"]) & (y < line) & (y > -.16) & (np.abs(x - J["jaw"][0][0]) < .13) & ~(W[:, legs].sum(1) > .3)
jw = np.zeros((len(V), 1)); jw[jaw] = 1
jw = smooth(jw, 2)
jw = np.where(jaw & (z > J["jaw_back"] + .05), np.maximum(jw[:, 0], .95), np.where((y > line + .004) & (z > J["jaw_back"] + .05), 0, jw[:, 0]))
print("jaw vertices", int(jaw.sum()))
W = np.concatenate([W * (1 - jw)[:, None], jw[:, None]], 1); names.append("jaw")
for i, n in enumerate(names):
    g = mesh.vertex_groups.get(n) or mesh.vertex_groups.new(name=n)
    g.remove(range(len(V)))
top = np.argsort(-W, 1)[:, :4]
for v in range(len(V)):
    w = W[v, top[v]]; w = w / w.sum()
    for k, q in zip(top[v], w):
        if q > .004: mesh.vertex_groups[names[k]].add([v], float(q), "REPLACE")
arm.bones["jaw"].use_deform = True

# ------------------------------------------------------------------ poses
# up / fwd: the body's shift; spine angles in degrees, nose up is positive; jaw: 0 as modelled,
# minus shuts it; legs: toe (forward, up) and the way the paw points
REST = {"up": 0, "fwd": 0, "pelvis": 0, "waist": 0, "chest": 0, "neck": 0, "head": 0, "jaw": 0, "tail": (0, 0, 0, 0, 0)}
for leg in ("fl", "fr", "hl", "hr"):
    a, b = J[leg][2], J[leg][3]
    REST[leg] = (b[2], b[1], math.degrees(math.atan2(b[1] - a[1], b[2] - a[2])))
def P(**k): return {**REST, **k}
g = GROUND + .03
STAND = P(up=.0, pelvis=0, chest=4, neck=6, head=-4, jaw=-24, tail=(-25, -10, 0, 5, 5), fl=(.46, g, -25), fr=(.50, g, -25), hl=(-.30, g, -48), hr=(-.38, g, -48))
CLIPS = {
    # name: length, [(time, pose)]
    "gather": (.88, [
        (0, P(**{**STAND, "up": -.10, "pelvis": 8, "neck": -14, "head": -10})),
        (.30, STAND),
        (.44, P(**{**STAND, "up": -.02, "pelvis": 2, "neck": -8, "head": -12, "jaw": -26, "tail": (-10, 0, 5, 8, 10)})),
        # the roar: chest and head thrown up, one paw off the ground
        (.58, P(**{**STAND, "up": .04, "pelvis": 9, "chest": 14, "neck": 17, "head": 6, "jaw": 13, "tail": (-40, -25, -20, -10, 0), "fl": (.62, -.30, -35)})),
        (.70, P(**{**STAND, "up": .0, "pelvis": 5, "chest": 8, "neck": 14, "head": 4, "jaw": 9, "tail": (-30, -15, -5, 0, 0), "fl": (.56, g, -25)})),
        (.88, P(**{**STAND, "up": -.17, "fwd": -.10, "pelvis": -7, "waist": -2, "chest": 6, "neck": 2, "head": -4, "jaw": -12, "tail": (5, 10, 10, 0, 0), "fl": (.50, g, -25), "fr": (.56, g, -25), "hl": (-.22, g, -40), "hr": (-.30, g, -40)})),
    ]),
    "leap": (.42, [
        (0, P(**{**STAND, "up": -.17, "fwd": -.10, "pelvis": -7, "waist": -2, "chest": 6, "neck": 2, "head": -4, "jaw": -12, "tail": (5, 10, 10, 0, 0), "fl": (.50, g, -25), "fr": (.56, g, -25), "hl": (-.22, g, -40), "hr": (-.30, g, -40)})),
        # springs off its hind legs, front paws tucked under
        (.10, P(pelvis=4, chest=8, neck=8, head=2, jaw=-6, fl=(.52, -.30, -75), fr=(.58, -.34, -70), hl=(-.82, -.50, -50), hr=(-.86, -.44, -50), tail=(15, 10, 0, 0, 0))),
        (.24, P(neck=6, head=6, jaw=9, fl=(.93, -.18, -5), fr=(.90, -.26, -10), hl=(-.84, -.34, -40), hr=(-.88, -.30, -40), tail=(5, 5, 5, 0, 0))),
        (.42, P(pelvis=-4, waist=-3, chest=-4, neck=4, head=12, jaw=12, fl=(.92, -.26, -25), fr=(.88, -.36, -25), hl=(-.62, -.44, -60), hr=(-.68, -.40, -60), tail=(-20, -10, 0, 0, 0))),
    ]),
    "bound": (.40, [
        (0, P(pelvis=-4, waist=-3, chest=-4, neck=4, head=12, jaw=12, fl=(.92, -.26, -25), fr=(.88, -.36, -25), hl=(-.62, -.44, -60), hr=(-.68, -.40, -60), tail=(-20, -10, 0, 0, 0))),
        # bites, front paws strike the ground, hind legs swing under it
        (.07, P(up=-.03, pelvis=6, waist=5, chest=-4, neck=-8, head=-10, jaw=-26, fl=(.62, -.50, -40), fr=(.66, -.52, -40), hl=(-.36, -.46, -70), hr=(-.42, -.42, -70), tail=(-30, -15, -5, 0, 0))),
        (.20, P(up=.0, pelvis=10, waist=8, chest=-4, neck=0, head=-4, jaw=-22, fl=(.36, -.48, -80), fr=(.42, -.50, -80), hl=(.02, -.46, -30), hr=(-.06, -.44, -30), tail=(-35, -20, -10, 0, 0))),
        (.40, P(pelvis=2, neck=4, jaw=-8, fl=(.90, -.24, -15), fr=(.86, -.32, -15), hl=(-.80, -.42, -45), hr=(-.84, -.38, -45), tail=(0, 0, 0, 0, 0))),
    ]),
}
def flat(p):
    o = []
    for k in REST: o += list(p[k]) if isinstance(p[k], tuple) else [p[k]]
    return np.array(o, float)
def unflat(a):
    p, i = {}, 0
    for k in REST:
        if isinstance(REST[k], tuple): p[k] = tuple(a[i:i + len(REST[k])]); i += len(REST[k])
        else: p[k] = a[i]; i += 1
    return p
def at(keys, t):
    T = [k[0] for k in keys]; A = [flat(k[1]) for k in keys]
    i = min(max(np.searchsorted(T, t, "right") - 1, 0), len(T) - 2)
    d = lambda j: np.zeros_like(A[0]) if j in (0, len(T) - 1) else np.where((A[j + 1] - A[j]) * (A[j] - A[j - 1]) > 0, (A[j + 1] - A[j - 1]) / (T[j + 1] - T[j - 1]), 0)
    h = T[i + 1] - T[i]; s = (t - T[i]) / h
    return unflat((2*s**3-3*s**2+1)*A[i] + (s**3-2*s**2+s)*h*d(i) + (-2*s**3+3*s**2)*A[i+1] + (s**3-s**2)*h*d(i+1))
yz = lambda p: np.array([p[2], p[1]], float)
ang = lambda v: math.atan2(v[1], v[0])
rot = lambda v, a: np.array([v[0]*math.cos(a) - v[1]*math.sin(a), v[0]*math.sin(a) + v[1]*math.cos(a)])
def solve(p):
    """-> {bone: turn about x in the world, radians, nose up +}, body shift"""
    r = math.radians; T = {}; H = {}
    T["pelvis"] = r(p["pelvis"]); H["pelvis"] = yz(J["spine"][0]) + [p["fwd"], p["up"]]
    def child(n, turn):
        q, h, _ = bones[n]; T[n] = turn; H[n] = H[q] + rot(yz(h) - yz(bones[q][1]), T[q])
    child("waist", T["pelvis"] + r(p["waist"])); child("chest", T["waist"] + r(p["chest"]))
    child("neck", T["chest"] + r(p["neck"])); child("head", T["neck"] + r(p["head"])); child("jaw", T["head"] - r(p["jaw"]))
    for i in range(5): child(f"tail{i}", T[bones[f"tail{i}"][0]] + r(p["tail"][i]))
    for leg in ("fl", "fr", "hl", "hr"):
        a, b, c, d = (yz(q) for q in J[leg])
        q = bones[leg + "0"][0]; hip = H[q] + rot(a - yz(bones[q][1]), T[q])
        z_, y_, pa = p[leg]; v = np.array([math.cos(r(pa)), math.sin(r(pa))])
        end = np.array([z_, y_]) - v * np.linalg.norm(d - c)
        l1, l2 = np.linalg.norm(b - a), np.linalg.norm(c - b)
        to = end - hip; L = min(max(np.linalg.norm(to), abs(l1 - l2) + .02), (l1 + l2) * .995)
        k = math.acos((l1*l1 + L*L - l2*l2) / (2*l1*L)) * (-1 if leg[0] == "f" else 1)   # elbow behind, knee before
        a1 = ang(to) + k; knee = hip + l1 * np.array([math.cos(a1), math.sin(a1)])
        end = hip + to / np.linalg.norm(to) * L
        near = lambda t, base: base + (t - base + math.pi) % (2 * math.pi) - math.pi
        T[leg + "0"] = near(a1 - ang(b - a), T[q]); T[leg + "1"] = near(ang(end - knee) - ang(c - b), T[leg + "0"]); T[leg + "2"] = near(r(pa) - ang(d - c), T[leg + "1"])
    return T, p
bpy.context.scene.render.fps = 30
rig.animation_data_create()
for b in rig.pose.bones: b.rotation_mode = "QUATERNION"
rest = {n: arm.bones[n].matrix_local.to_3x3() for n in bones}
for name, (length, keys) in CLIPS.items():
    act = bpy.data.actions.new(name); rig.animation_data.action = act
    n = round(length * 60)
    for f in range(n + 1):
        T, p = solve(at(keys, length * f / n))
        for b, (q, _, _) in bones.items():
            # local turn = parent's world turn undone, then the bone's own, in its rest axes
            w = Matrix.Rotation(-(T[b] - (T[q] if q else 0)), 3, "X")
            pb = rig.pose.bones[b]
            pb.rotation_quaternion = (rest[b].inverted() @ w @ rest[b]).to_quaternion()
            pb.keyframe_insert("rotation_quaternion", frame=f / 2)
        pb = rig.pose.bones["pelvis"]
        pb.location = rest["pelvis"].inverted() @ Vector((0, -p["fwd"], p["up"]))
        pb.keyframe_insert("location", frame=f / 2)
    tr = rig.animation_data.nla_tracks.new(); tr.name = name
    st = tr.strips.new(name, 0, act); st.name = name
    rig.animation_data.action = None
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_image_format="JPEG", export_jpeg_quality=88, export_animation_mode="NLA_TRACKS", export_force_sampling=False)
print("done", len(bones), "bones")
