# Real two-handed moves for a soldier with a long pole weapon (war scythe, long axe, bardiche).
# python3 -I tools/b3d_pole.py CHAR.glb MOTIONS_DIR OUT.glb hold=x,y,z lhold=x,y,z height=2.3
#   weapon=W.glb size=2.2 grip=.55 low=.28
# CHAR = the output of b3d_ground.py. hold / lhold = the HOLD lines of b3d_grip.py. MOTIONS_DIR = the
# text-to-motion FBX files (Hunyuan Motion, SMPL-H skeleton): stance, slash_l, spin, chop, block.
# The weapon stands up along Y in its GLB and its blade points to -X. grip / low = how far up the
# pole the right and the left hand hold it (0 = lower end, 1 = top).
# For every key the table says where the pole's top points and which way the blade cuts; the right
# hand is turned to do that and the left hand is carried onto the pole by two-bone IK (it slides
# up the pole when it cannot reach, as a real hand does). Prints the "attach" numbers for
# char3d.gd and how far the left hand is from the pole.
import bpy, sys, os, math
import numpy as np
from mathutils import Vector, Quaternion, Matrix
char, mdir, out = sys.argv[1:4]
opt = dict(a.split("=", 1) for a in sys.argv[4:])
FPS = 30
LSIGN = float(opt.get("left", -1))        # 1: the left thumb points to the blade too
H = float(opt["height"]) / 1.8
# (time, motion, source frame, yaw: + = his right, pitch: + = up, cut, 1 = yaw follows his body)
# cut: T = the blade goes from his right to his left, C = it comes down
S0 = ("stance", 40, 38, 58, "T", 0)
SPIN = lambda t: [(t, "spin", 10, 100, 12, "T", 0), (t + .1, "spin", 18, 70, 2, "T", 1), (t + .28, "spin", 36, 45, -4, "T", 1),
    (t + .46, "spin", 54, 30, -6, "T", 1), (t + .55, "spin", 60, 10, -8, "T", 1), (t + .64, "spin", 63, -45, -8, "T", 1),
    (t + .8, "spin", 68, -70, -4, "T", 0)]
CLIPS = {
    "idle": [(0, "stance", 20, 38, 58, "T", 0), (1.3, "stance", 59, 38, 61, "T", 0), (2.6, "stance", 98, 38, 58, "T", 0)],
    "guard": [(0, "block", 44, 80, 14, "T", 0), (0.7, "block", 50, 80, 17, "T", 0), (1.4, "block", 44, 80, 14, "T", 0)],
    "strike": [(0, *S0), (0.26, "slash_l", 20, 110, 28, "T", 0), (0.42, "slash_l", 27, 70, 8, "T", 0), (0.55, "slash_l", 32, 5, -4, "T", 0),
        (0.66, "slash_l", 36, -55, -6, "T", 0), (0.84, "slash_l", 42, -95, 4, "T", 0), (1.2, *S0), (1.5, *S0)],
    "strike2": [(0, *S0), (0.24, "chop", 26, 20, 95, "C", 0), (0.44, "chop", 42, 5, 118, "C", 0), (0.58, "chop", 50, 0, 62, "C", 0),
        (0.68, "chop", 55, 0, 5, "C", 0), (0.8, "chop", 58, 0, -14, "C", 0), (1.0, "chop", 60, 0, -14, "C", 0), (1.5, *S0), (1.73, *S0)],
    "heavy": [(0, *S0)] + SPIN(.2) + [(1.4, *S0), (1.6, *S0)],
    "skill1": [(0, *S0), (0.2, "slash_l", 20, 110, 28, "T", 0), (0.34, "slash_l", 27, 70, 8, "T", 0), (0.46, "slash_l", 32, 5, -4, "T", 0),
        (0.56, "slash_l", 36, -55, -6, "T", 0), (0.72, "slash_l", 42, -80, 6, "T", 0)] + SPIN(1.0) + [
        (2.1, "chop", 30, 10, 100, "C", 0), (2.26, "chop", 42, 5, 120, "C", 0), (2.4, "chop", 50, 0, 62, "C", 0),
        (2.5, "chop", 56, 0, 0, "C", 0), (2.6, "chop", 60, 0, -14, "C", 0), (2.85, "chop", 62, 0, -14, "C", 0), (3.3, *S0)],
}
# sword clips that keep their legs and body; the arms carry the pole
CARRY = {"walk": (42, 56), "run": (55, 48), "hit": (40, 60), "hit2": (40, 60), "idle2": (38, 58), "turn": (38, 58), "turn180": (38, 58), "jump": (45, 55)}
# disc=1: a throwing disc in the right hand alone. The motions stay as they came (nothing to aim),
# grip = the middle of the disc's handle, and the disc stands out ahead of the knuckles.
DISC = "disc" in opt
if DISC:
    D0 = ("stance", 40, 0, 0, "T", 0); K = lambda t, m, f: (t, m, f, 0, 0, "T", 0)
    CLIPS = {
        "idle": [K(0, "stance", 20), K(1.3, "stance", 59), K(2.6, "stance", 98)],
        "guard": [K(0, "guard", 44), K(.7, "guard", 50), K(1.4, "guard", 44)],
        "strike": [(0, *D0), K(.2, "throw_f", 28), K(.38, "throw_f", 46), K(.54, "throw_f", 60), K(.72, "throw_f", 72), K(1.02, "catch", 50), K(1.24, "catch", 62), (1.55, *D0)],
        "strike2": [(0, *D0), K(.2, "throw_b", 28), K(.38, "throw_b", 44), K(.54, "throw_b", 60), K(.72, "throw_b", 72), K(1.02, "catch", 50), K(1.24, "catch", 62), (1.55, *D0)],
        "heavy": [(0, *D0), K(.2, "discus", 18), K(1.05, "discus", 66), K(1.17, "discus", 74), K(1.33, "discus", 80), K(1.62, "catch", 50), K(1.87, "catch", 62), (2.25, *D0)],
    }
    CARRY = {}
BREATH = ("idle", "guard")
TRAVEL = 0.3
FACE = {"catch": -50}
SMPL = {"Pelvis": "Hips", "Spine1": "Spine", "Spine2": "Spine1", "Spine3": "Spine2", "Neck": "Neck", "Head": "Head"}
for a, b in (("L", "Left"), ("R", "Right")):
    for x, y in (("Hip", "UpLeg"), ("Knee", "Leg"), ("Ankle", "Foot"), ("Foot", "ToeBase"), ("Collar", "Shoulder"),
            ("Shoulder", "Arm"), ("Elbow", "ForeArm"), ("Wrist", "Hand")):
        SMPL[a + "_" + x] = b + y
LIMB = {"LeftArm": "LeftForeArm", "LeftForeArm": "LeftHand", "RightArm": "RightForeArm", "RightForeArm": "RightHand",
    "LeftUpLeg": "LeftLeg", "LeftLeg": "LeftFoot", "RightUpLeg": "RightLeg", "RightLeg": "RightFoot"}
plain = lambda n: n.split(":")[-1].replace("mixamorig", "").lstrip("_")

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; sc.render.fps = FPS
bpy.ops.import_scene.gltf(filepath=char)
ta = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
body = max([o for o in bpy.data.objects if o.type == 'MESH' and o.find_armature() == ta], key=lambda o: len(o.data.vertices))
for o in list(bpy.data.objects):
    if o not in (ta, body): bpy.data.objects.remove(o, do_unlink=True)
old = {t.name: t.strips[0].action for t in ta.animation_data.nla_tracks} if ta.animation_data.nla_tracks else {a.name: a for a in bpy.data.actions}
print("OLD", sorted(old))
for t in list(ta.animation_data.nla_tracks): ta.animation_data.nla_tracks.remove(t)
tw = ta.matrix_world.copy(); trot = tw.to_quaternion()
order = []
def walk(b):
    order.append(b)
    for c in b.children: walk(c)
for b in ta.data.bones:
    if b.parent is None: walk(b)
tb = {plain(b.name): b for b in order}
rest_t = {b.name: trot @ b.matrix_local.to_quaternion() for b in order}
for pb in ta.pose.bones: pb.rotation_mode = 'QUATERNION'

def fk_feet(loc, hip):       # lowest sole bone for a pose
    world, pos = {}, {}
    for b in order:
        q = loc[b.name]
        if b.parent:
            rl = b.parent.matrix_local.inverted() @ b.matrix_local
            world[b.name] = world[b.parent.name] @ (rl.to_quaternion() @ q); pos[b.name] = pos[b.parent.name] + world[b.parent.name] @ (rl.to_translation() * tw.to_scale().x)
        else:
            world[b.name] = trot @ b.matrix_local.to_quaternion() @ q; pos[b.name] = tw @ b.head_local + hip
    return min(pos[tb[k].name].z for k in ("LeftToeBase", "RightToeBase")), min(pos[tb[k].name].z + 0 for k in ("LeftFoot", "RightFoot")), world, pos

# --- the ground: where toes and ankles stand in the old idle
ta.animation_data.action = old["idle"]
if old["idle"].slots: ta.animation_data.action_slot = old["idle"].slots[0]
sc.frame_set(int(old["idle"].frame_range[0]))
zz = lambda k: (tw @ ta.pose.bones[tb[k].name].head).z
TOE = min(zz("LeftToeBase"), zz("RightToeBase")); ANK = min(zz("LeftFoot"), zz("RightFoot"))
ta.animation_data.action = None
print("GROUND toe", round(TOE, 3), "ankle", round(ANK, 3))

# --- read each motion as local turns of this body
MO = {}
for name in sorted({k[1] for c in CLIPS.values() for k in c}):
    was = set(bpy.data.objects); wa = set(bpy.data.actions)
    bpy.ops.import_scene.fbx(filepath=os.path.join(mdir, name + ".fbx"))
    new = [o for o in bpy.data.objects if o not in was]
    sa = [o for o in new if o.type == 'ARMATURE'][0]
    sb = {SMPL[b.name]: b for b in sa.data.bones if b.name in SMPL}
    sw = sa.matrix_world.copy(); srot = sw.to_quaternion()
    rest_s = {n: srot @ b.matrix_local.to_quaternion() for n, b in sb.items()}
    fix = {}
    for a, b in LIMB.items():
        ds = (sw @ sb[b].head_local) - (sw @ sb[a].head_local); dt = (tw @ tb[b].head_local) - (tw @ tb[a].head_local)
        fix[a] = dt.rotation_difference(ds)
    for side in ("Left", "Right"): fix[side + "Hand"] = fix[side + "ForeArm"]
    leg = lambda B, w: (w @ B["LeftUpLeg"].head_local - w @ B["LeftFoot"].head_local).length
    k = leg(tb, tw) / leg(sb, sw)
    f0, f1 = (int(round(x)) for x in sa.animation_data.action.frame_range)
    fr = []
    for f in range(f0, f1 + 1):
        sc.frame_set(f); world = {}; loc = {}
        for b in order:
            nm = plain(b.name); up = world[b.parent.name] if b.parent else trot; ur = rest_t[b.parent.name] if b.parent else trot
            still = up @ ur.inverted() @ rest_t[b.name]
            q = still
            if nm in sb and nm not in ("RightHand", "LeftHand", "LeftToeBase", "RightToeBase"):
                q = (srot @ sa.pose.bones[sb[nm].name].matrix.to_quaternion()) @ rest_s[nm].inverted() @ fix.get(nm, Quaternion()) @ rest_t[b.name]
            world[b.name] = q; loc[b.name] = still.inverted() @ q
        fr.append((loc, (sw @ sa.pose.bones[sb["Hips"].name].head) * k))
    MO[name] = fr
    for o in new: bpy.data.objects.remove(o, do_unlink=True)
    for a in list(bpy.data.actions):
        if a not in wa: bpy.data.actions.remove(a)
    print("MOTION", name, len(fr), "scale", round(k, 3))

def at_frame(m, f):
    f = max(0.0, min(len(MO[m]) - 1.001, f)); i = int(f); u = f - i; a, b = MO[m][i], MO[m][i + 1]
    loc = {n: a[0][n].slerp(b[0][n], u) for n in a[0]}
    if m in FACE:                 # a motion he does turned aside: face him forward
        q = Quaternion((0, 0, 1), math.radians(FACE[m])); h = tb["Hips"].name; r = rest_t[h]; loc[h] = r.inverted() @ q @ r @ loc[h]
    return loc, a[1].lerp(b[1], u)

ease = lambda u: u * u * (3 - 2 * u)
hips = tb["Hips"]
stand = tw @ hips.head_local

# --- the weapon in the fist: its own axes in the right hand bone at rest
def model(f):
    was = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f)
    n = [x for x in bpy.data.objects if x not in was]; V = np.array([tuple(x.matrix_world @ v.co) for x in n if x.type == 'MESH' for v in x.data.vertices])
    for x in n: bpy.data.objects.remove(x, do_unlink=True)
    return V
V = model(opt["weapon"]); lo, hi = V.min(0), V.max(0); dim = hi - lo
G, LOW = float(opt["grip"]), float(opt.get("low", 0)); KW = float(opt["size"]) / max(dim) / H
near = V[abs(V[:, 2] - (lo[2] + dim[2] * G)) < dim[2] * .05]
gp = np.array([(near[:, 0].min() + near[:, 0].max()) / 2, (near[:, 1].min() + near[:, 1].max()) / 2, lo[2] + dim[2] * G])
mid = Vector((lo + hi) / 2 - gp) * KW             # fist to the model's middle (blender axes: blade -X, top +Z)
SPAN = dim[2] * (G - LOW) * KW
v3 = lambda s: Vector([float(x) for x in s.split(",")])
RH, LH, RF, LF, RA, LA = (tb[k].name for k in ("RightHand", "LeftHand", "RightForeArm", "LeftForeArm", "RightArm", "LeftArm"))
headw = {b.name: tw @ b.head_local for b in order}
Rr, Rl = rest_t[RH], rest_t[LH]
HR = Rr.inverted() @ (v3(opt["hold"]) - headw[RH]); HL = Rl.inverted() @ (v3(opt["lhold"]) - headw[LH])
FRONT = Vector((0, -1, 0)); arm0 = (headw[RH] - headw[RF]); A0 = (arm0 - FRONT * arm0.dot(FRONT)).normalized(); B0 = FRONT.cross(A0)
ang = lambda q: math.degrees(2 * math.acos(min(1.0, abs(q.w))))
LSH = Rl.inverted() @ FRONT
def frame(top, cut):              # turn that carries (X = its back, Z = its top) there
    z = top.normalized(); x = (cut - z * cut.dot(z)).normalized(); y = z.cross(x)
    return Matrix((x, y, z)).transposed().to_quaternion()
def held(phi):                    # the weapon's turn in the hand bone when it is rolled by phi in the fist
    return Rr.inverted() @ frame(FRONT, A0 * math.cos(phi) + B0 * math.sin(phi))
def aim(k):
    y, p = math.radians(k[3]), math.radians(k[4])
    top = Vector((-math.sin(y) * math.cos(p), -math.cos(y) * math.cos(p), math.sin(p)))
    if k[5] == "T": cut = Vector((math.cos(y), -math.sin(y), 0))
    else: cut = Vector((-math.sin(y) * math.sin(p), -math.cos(y) * math.sin(p), -math.cos(p)))
    return frame(top, -cut)       # held things have their edge at -X
def heading(world, n):            # how far he has turned to his left, radians
    f = world[n] @ (rest_t[n].inverted() @ FRONT); return math.atan2(f.x, -f.y)
def split(q, ax):                 # q = swing @ twist round ax
    t = Quaternion((q.w, *(ax * Vector((q.x, q.y, q.z)).dot(ax))))
    if t.magnitude < 1e-6: t = Quaternion()
    t.normalize(); t = t if t.w >= 0 else -t
    return q @ t.inverted(), t

stats = {}
def hold_pole(loc, hip, W, HW):   # W = the weapon's turn in the world. Changes loc.
    _, _, world, pos = fk_feet(loc, hip)
    want = W @ HW.inverted()
    # right arm: the roll goes to the forearm as far as it can, the rest to the wrist
    ax = (pos[RH] - pos[RF]).normalized(); turn = want @ world[RH].inverted(); sw, tws = split(turn, ax)
    a = 2 * math.atan2(Vector((tws.x, tws.y, tws.z)).dot(ax), tws.w); a = max(-1.75, min(1.75, a * .75))
    half = Quaternion(ax, a); nf = half @ world[RF]; loc[RF] = loc[RF] @ (world[RF].inverted() @ nf)
    nh = half @ world[RH]; loc[RH] = loc[RH] @ (nh.inverted() @ want)
    st = stats.setdefault("wrist", []); st.append(ang(nh.rotation_difference(want)))
    grip = pos[RH] + want @ HR; top = W @ Vector((0, 0, 1))
    # left arm: two-bone IK to the pole
    la, lf = headw[LA] - headw[LF], headw[LF] - headw[LH]; L1, L2 = la.length, lf.length
    sh = pos[LA]; el0 = pos[LF].copy(); pu = world[plain_parent[LA]]
    def reach(t):                 # arm and hand for the pole point t; the hand turns with the arm it hangs on
        ql = world[LH]
        for _ in range(5):
            ql = (ql @ LSH).rotation_difference(top * LSIGN) @ ql; wr = t - ql @ HL
            far = (wr - sh).length; dv = (wr - sh).normalized(); r = max(min(far, (L1 + L2) * .985), abs(L1 - L2) + .02)
            c = max(-1, min(1, (L1 * L1 + r * r - L2 * L2) / (2 * L1 * r)))
            pole = el0 - sh + Vector((.12, .05, -.18)); pole = (pole - dv * pole.dot(dv)).normalized()
            el = sh + dv * (L1 * c) + pole * (L1 * math.sqrt(1 - c * c)); wr = sh + dv * r
            qa = ((pos[LF] - pos[LA]).rotation_difference(el - sh)) @ world[LA]
            f_ = qa @ world[LA].inverted() @ world[LF]; cur = f_ @ (rest_t[LF].inverted() @ (headw[LH] - headw[LF]))
            qf = cur.rotation_difference(wr - el) @ f_; h0 = qf @ rest_t[LF].inverted() @ rest_t[LH]; last_ = ql; ql = h0
        return far, wr, last_, qa, qf, h0, el
    best = None
    for s in np.linspace(SPAN, .12, 14):
        t = grip - top * float(s); R_ = reach(t)
        if best is None or R_[0] < best[0][0]: best = (R_, t)
        if R_[0] < (L1 + L2) * .985: best = (R_, t); break
    (far, wr, ql, qa, qf, h0, el), t = best
    ax = (wr - el).normalized(); sw, tws = split(ql @ h0.inverted(), ax)
    a = 2 * math.atan2(Vector((tws.x, tws.y, tws.z)).dot(ax), tws.w); half = Quaternion(ax, max(-1.75, min(1.75, a * .75)))
    qf = half @ qf; h0 = half @ h0
    loc[LA] = (pu @ rest_t[plain_parent[LA]].inverted() @ rest_t[LA]).inverted() @ qa
    loc[LF] = (qa @ rest_t[LA].inverted() @ rest_t[LF]).inverted() @ qf
    loc[LH] = h0.inverted() @ ql
    miss = (wr + ql @ HL - t).length; stats.setdefault("left hand off the pole (cm)", []).append(miss * 100)
    stats.setdefault("lwrist", []).append(ang(h0.rotation_difference(ql)))
plain_parent = {b.name: b.parent.name for b in order if b.parent}
def natural(loc, hip): return fk_feet(loc, hip)[2:]

# the roll of the weapon in the fist: the one that turns the wrist least over all the keys
def cost(phi):
    HW = held(phi); s = 0
    for c, ks in CLIPS.items():
        for k in ks:
            loc, p = at_frame(k[1], k[2]); w, po = natural(loc, Vector()); W = aim(k)
            if k[6]: W = Quaternion((0, 0, 1), heading(w, hips.name)) @ W
            ax = (po[RH] - po[RF]).normalized(); sw, t = split((W @ HW.inverted()) @ w[RH].inverted(), ax)
            s += ang(sw) ** 2 + max(0, ang(t) - 80) ** 2
    return s
if DISC: HW = Rr.inverted() @ frame(A0, FRONT)
else:
    phis = [math.radians(x) for x in range(0, 360, 15)]; PHI = min(phis, key=cost); HW = held(PHI)
    print("ROLL in the fist", round(math.degrees(PHI)), "mean wrist cost", round(math.sqrt(cost(PHI) / sum(len(k) for k in CLIPS.values()))))
# attach numbers: the bone's own axes in the GLB are blender's turned by the bind pose
w2g = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
bone = (ta.matrix_world @ tb["RightHand"].matrix_local).to_quaternion()
B3 = bone.to_matrix(); Wm = (Rr @ HW).to_matrix(); X, Z = Wm.col[0], Wm.col[2]; Yg = Z; Zg = X.cross(Yg)
eul = (B3.inverted() @ Matrix((X, Yg, Zg)).transposed()).to_euler('ZXY')
at = v3(opt["hold"]) + (Rr @ HW) @ mid
print('WEAPON "size":', opt["size"], '"pos":', [round(x, 4) for x in (ta.matrix_world @ tb["RightHand"].matrix_local).inverted() @ at], '"rot":', [round(math.degrees(x), 1) for x in eul])

def write(act, f, loc, hip, last):
    for b in order:
        q = loc[b.name].copy()
        if b.name in last and q.dot(last[b.name]) < 0: q.negate()
        last[b.name] = q; pb = ta.pose.bones[b.name]; pb.rotation_quaternion = q; pb.keyframe_insert("rotation_quaternion", frame=f)
    pb = ta.pose.bones[hips.name]; pb.location = rest_t[hips.name].inverted() @ hip / tw.to_scale().x
    pb.keyframe_insert("location", frame=f)

def report(c):
    print("CLIP", c, {k: (round(sum(v) / len(v)), round(max(v))) for k, v in stats.items()}); stats.clear()

made = {}
for cname, keys in CLIPS.items():
    base = {}; run = 0
    for i, k in enumerate(keys):
        if i and keys[i - 1][1] != k[1]: run = i
        base[i] = run
    N = int(round(keys[-1][0] * FPS)); act = bpy.data.actions.new(cname); ta.animation_data.action = act; last = {}
    for f in range(N + 1):
        t = f / FPS; i = max(j for j in range(len(keys)) if keys[j][0] <= t + 1e-6); j = min(i + 1, len(keys) - 1)
        A, B = keys[i], keys[j]; u = 0.0 if i == j else max(0.0, min(1.0, (t - A[0]) / (B[0] - A[0])))
        def off(ki, p):
            o = MO[keys[base[ki]][1]][int(keys[base[ki]][2])][1]; d = p - o
            return Vector((d.x * TRAVEL, d.y * TRAVEL, 0.0))
        if A[1] == B[1]:
            loc, p = at_frame(A[1], A[2] + (B[2] - A[2]) * u); mv = off(i, p)
        else:
            e = ease(u); la, pa = at_frame(A[1], A[2]); lb, pb_ = at_frame(B[1], B[2])
            loc = {n: la[n].slerp(lb[n], e) for n in la}; mv = off(i, pa).lerp(off(j, pb_), e)
        if cname in BREATH:
            br = math.sin(2 * math.pi * f / N)
            for k, a in (("Spine1", 1.6), ("Neck", -1.2)):
                n = tb[k].name; ax_ = rest_t[n].inverted() @ Vector((1, 0, 0)); loc[n] = loc[n] @ Quaternion(ax_, math.radians(a) * br)
        hip = Vector((mv.x, mv.y, 0.0)); toe, ank, world, pos = fk_feet(loc, hip); hip.z = -min(toe - TOE, ank - ANK)
        yaw = heading(world, hips.name); qa_, qb_ = aim(A), aim(B)
        if A[6] or B[6]:
            z = Quaternion((0, 0, 1), yaw); qa_ = z @ qa_ if A[6] else qa_; qb_ = z @ qb_ if B[6] else qb_
        W = qa_.slerp(qb_, u if cname not in BREATH else ease(u))
        if not DISC: hold_pole(loc, hip, W, HW)
        write(act, f, loc, hip, last)
    made[cname] = act; report(cname + " %.2f s" % (N / FPS))

# --- the sword clips he keeps, with the pole in both hands
arms = {tb[s + k].name: at_frame("stance", 40)[0][tb[s + k].name] for s in ("Left", "Right") for k in ("Shoulder", "Arm", "ForeArm", "Hand")}
for cname, (yaw, pit) in CARRY.items():
    if cname not in old: continue
    a = old[cname]; ta.animation_data.action = a
    if a.slots: ta.animation_data.action_slot = a.slots[0]
    f0, f1 = (int(round(x)) for x in a.frame_range); fr = []
    for f in range(f0, f1 + 1):
        sc.frame_set(f); fr.append(({b.name: ta.pose.bones[b.name].matrix_basis.to_quaternion() for b in order}, ta.pose.bones[hips.name].matrix_basis.to_translation()))
    act = bpy.data.actions.new(cname); ta.animation_data.action = act; last = {}
    for f, (loc, l) in enumerate(fr):
        loc.update({k: v.copy() for k, v in arms.items()}); hip = rest_t[hips.name] @ (l * tw.to_scale().x)
        w = fk_feet(loc, hip)[2]
        W = Quaternion((0, 0, 1), heading(w, tb["Spine2"].name)) @ aim((0, "", 0, yaw, pit, "T", 0))
        hold_pole(loc, hip, W, HW); write(act, f, loc, hip, last)
    made[cname] = act; report(cname)
ta.animation_data.action = None
for name, a in {**{k: v for k, v in old.items() if k not in made}, **made}.items():
    if name in old and name in made: old[name].name = name + "_old"; a.name = name
    t = ta.animation_data.nla_tracks.new(); t.name = name; s = t.strips.new(name, 0, a); s.name = name
for a in list(bpy.data.actions):
    if a.name.endswith("_old"): bpy.data.actions.remove(a)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_animations=True, export_animation_mode='NLA_TRACKS',
    export_yup=True, export_image_format='JPEG', export_jpeg_quality=88)
print("DONE")
