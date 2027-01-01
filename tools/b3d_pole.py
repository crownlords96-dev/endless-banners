# Real two-handed moves for a soldier with a long pole weapon (war scythe, long axe, bardiche).
# python3 -I tools/b3d_pole.py CHAR.glb MOTIONS_DIR OUT.glb hold=x,y,z lhold=x,y,z height=2.3
#   weapon=W.glb size=2.2 grip=.55 low=.28
# CHAR = the output of b3d_ground.py. hold / lhold = the HOLD lines of b3d_grip.py. MOTIONS_DIR = the
# text-to-motion FBX files (Hunyuan Motion, SMPL-H skeleton): stance, slash_l, spin, chop, block.
# The weapon stands up along Y in its GLB and its blade points to -X. grip / low = how far up the
# pole the right and the left hand hold it (0 = lower end, 1 = top).
# For every key the table says where the right fist is and where the pole's top points; both arms are
# solved from there (two-bone IK that looks for the elbow turning the wrist least), the pole is pushed
# out of his body and off the ground, and the left hand slides along it when it cannot reach.
# one=1: the blows are struck with the right hand alone (the war scythe soldier uses this).
# Prints the "attach" numbers for char3d.gd and, for each clip, (mean, most) of how far the hands are
# from the pole, how much the wrists bend and how deep the pole goes into him.
# Also makes walk_back, walk_l and walk_r: he goes back or aside and keeps facing his enemy.
import bpy, sys, os, math
import numpy as np
from mathutils import Vector, Quaternion, Matrix
char, mdir, out = sys.argv[1:4]
opt = dict(a.split("=", 1) for a in sys.argv[4:])
FPS = 30
LSIGN = float(opt.get("left", 1))        # -1: the left thumb points to the butt
H = float(opt["height"]) / 1.8
# Two-handed keys: (time, motion, source frame, (right, front, up), yaw, pitch, cut). The body and
# the legs come from the motion; the hands are placed here. (right, front, up) = where the right
# fist is, in metres from the middle of his shoulders, along the way his shoulders face; yaw (+ = his
# right) and pitch (+ = up) = where the pole's top points, from the same facing.
# cut: T = the blade goes from his right to his left, C = it comes down
R0 = ((.18, .45, -.07), 52, 56, "T")
SW = [((.34, .25, -.06), 92, 38, "T"), ((.06, .44, -.13), 53, 12, "T"), ((-.10, .52, -.10), 48, 4, "T"), ((-.15, .54, -.05), 46, 0, "T")]
S0 = ("stance", 40, *R0)
SWEEP = lambda t: [(t, "slash_l", 17, *SW[0]), (t + .16, "slash_l", 25, *SW[1]), (t + .29, "slash_l", 32, *SW[2]), (t + .4, "slash_l", 35.5, *SW[3]), (t + .58, "slash_l", 37, *SW[3])]
SPIN = lambda t: [(t, "spin", 10, (.23, .37, -.12), 77, 33, "T"), (t + .12, "spin", 18, *SW[2]), (t + .28, "spin", 36, *SW[3]),
    (t + .46, "spin", 54, *SW[3]), (t + .56, "spin", 61, *SW[2]), (t + .66, "spin", 65, (-.19, .47, -.18), 36, 16, "T"), (t + .8, "spin", 66, (-.19, .47, -.18), 36, 16, "T")]
CH = [((.01, .48, .30), 10, 95, "C"), ((-.04, .30, .42), 7, 123, "C"), ((0, .66, .14), 1, 72, "C"), ((0, .64, -.36), 14, 22, "C"), ((-.06, .63, -.37), 10, 19, "C")]
CHOP = lambda t: [(t, "chop", 26, *CH[0]), (t + .2, "chop", 42, *CH[1]), (t + .33, "chop", 49, *CH[2]), (t + .43, "chop", 53, *CH[3]), (t + .54, "chop", 55, *CH[4]), (t + .76, "chop", 55.5, *CH[4])]
G0 = ((.34, .42, -.13), 87, 26, "T")
# one=1: he strikes with the right hand alone. The left lets go as the blow starts, swings out as
# his balance (LF = where that fist goes for each place of the right one) and takes the pole again after it
ONE = "one" in opt
if ONE:
    SW = [((.39, .16, -.06), 111, 31, "T"), ((.29, .43, -.12), 72, 18, "T"), ((.09, .60, -.10), 36, 3, "T"), ((.03, .56, -.15), 14, 5, "T")]
    SP = [((.38, .22, -.06), 102, 25, "T"), ((-.02, .57, -.18), 28, 13, "T")]
    SPIN = lambda t: [(t, "spin", 10, *SP[0]), (t + .12, "spin", 18, *SW[2]), (t + .28, "spin", 36, *SW[3]), (t + .46, "spin", 54, *SW[3]),
        (t + .56, "spin", 61, *SW[2]), (t + .66, "spin", 65, *SP[1]), (t + .8, "spin", 66, *SP[1])]
    CH = [((.42, .37, .38), 5, 110, "C"), ((.37, .21, .50), 5, 136, "C"), ((.29, .69, .15), 4, 74, "C"), ((.25, .65, -.34), 7, 29, "C"), ((.27, .62, -.39), 6, 24, "C")]
    LF = dict(zip([k[0] for k in SW + SP + CH], [(-.18, .40, -.08), (-.42, .28, -.02), (-.60, .08, .12), (-.60, -.04, .16), (-.25, .36, -.10), (-.55, .12, 0),
        (-.30, .40, .02), (-.28, .42, .05), (-.42, .14, -.18), (-.42, -.10, -.30), (-.42, -.12, -.30)]))
CLIPS = {
    "idle": [(0, "stance", 20, *R0), (1.3, "stance", 59, *R0), (2.6, "stance", 98, *R0)],
    "guard": [(0, "block", 44, *G0), (0.7, "block", 50, *G0), (1.4, "block", 44, *G0)],
    "strike": [(0, *S0)] + SWEEP(.26) + [(1.25, *S0), (1.5, *S0)],
    "strike2": [(0, *S0)] + CHOP(.24) + [(1.5, *S0), (1.73, *S0)],
    "heavy": [(0, *S0)] + SPIN(.2) + [(1.4, *S0), (1.6, *S0)],
    "skill1": [(0, *S0)] + SWEEP(.17) + SPIN(1.0) + CHOP(2.07) + [(3.2, *S0), (3.3, *S0)],
}
# sword clips that keep their legs and body; the arms carry the pole
CARRY = {k: R0 for k in ("walk", "hit", "hit2", "idle2", "turn", "turn180", "jump")}
CARRY["run"] = ((.20, .40, -.14), 50, 40, "T")
# disc=1: a throwing disc in the right hand alone. The motions stay as they came (nothing to aim),
# grip = the middle of the disc's handle, and the disc stands out ahead of the knuckles.
# hilt=1: a knife, dart or stick is held by its handle, its point past the thumb (roll= turns it there).
DISC = "disc" in opt
if DISC:
    N_ = ((0, 0, 0), 0, 0, "T"); D0 = ("stance", 40, *N_); K = lambda t, m, f: (t, m, f, *N_)
    CLIPS = {
        "idle": [K(0, "stance", 20), K(1.3, "stance", 59), K(2.6, "stance", 98)],
        "guard": [K(0, "guard", 44), K(.7, "guard", 50), K(1.4, "guard", 44)],
        "strike": [(0, *D0), K(.2, "throw_f", 28), K(.38, "throw_f", 46), K(.54, "throw_f", 60), K(.72, "throw_f", 72), K(1.02, "catch", 50), K(1.24, "catch", 62), (1.55, *D0)],
        "strike2": [(0, *D0), K(.2, "throw_b", 28), K(.38, "throw_b", 44), K(.54, "throw_b", 60), K(.72, "throw_b", 72), K(1.02, "catch", 50), K(1.24, "catch", 62), (1.55, *D0)],
        "heavy": [(0, *D0), K(.2, "discus", 18), K(1.05, "discus", 66), K(1.17, "discus", 74), K(1.33, "discus", 80), K(1.62, "catch", 50), K(1.87, "catch", 62), (2.25, *D0)],
    }
    # dual=1: a disc in each hand. The left hand's throws are the right hand's seen in a mirror ("~");
    # after the last one (skill1) no disc comes back
    if "dual" in opt: CLIPS.update({
        "strike2": [(0, *D0), K(.2, "~throw_f", 28), K(.38, "~throw_f", 46), K(.54, "~throw_f", 60), K(.72, "~throw_f", 72), K(1.02, "~catch", 50), K(1.24, "~catch", 62), (1.55, *D0)],
        "skill1": [(0, *D0), K(.2, "~discus", 36), K(.7, "~discus", 66), K(.82, "~discus", 74), K(.98, "~discus", 80), K(1.1, "~discus", 84), (1.5, *D0)]})
    CARRY = {}
BREATH = ("idle", "guard")
TRAVEL = 0.3
FACE = {"catch": -50, "~catch": 50}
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
for name in sorted({k[1].strip("~") for c in CLIPS.values() for k in c}):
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

MIR = lambda n: n.replace("Left", "#").replace("Right", "Left").replace("#", "Right")
def mirror(loc):                  # the same pose seen in a mirror
    world = fk_feet(loc, Vector())[2]; W = {}; out = {}; flip = lambda q: Quaternion((q.w, q.x, -q.y, -q.z))
    for b in order:
        n = tb[MIR(plain(b.name))].name; W[b.name] = flip(world[n] @ rest_t[n].inverted()) @ rest_t[b.name]
        up = W[b.parent.name] @ rest_t[b.parent.name].inverted() if b.parent else Quaternion()
        out[b.name] = (up @ rest_t[b.name]).inverted() @ W[b.name]
    return out
if "dual" in opt:
    for k in ("throw_f", "catch", "discus"): MO["~" + k] = [(mirror(l), Vector((-p.x, p.y, p.z))) for l, p in MO[k]]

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
RH, LH, RF, LF_, RA, LA = (tb[k].name for k in ("RightHand", "LeftHand", "RightForeArm", "LeftForeArm", "RightArm", "LeftArm"))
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
def aim(yaw, pitch, cut):
    y, p = math.radians(yaw), math.radians(pitch)
    top = Vector((-math.sin(y) * math.cos(p), -math.cos(y) * math.cos(p), math.sin(p)))
    if cut == "T": c = Vector((math.cos(y), -math.sin(y), 0))
    else: c = Vector((-math.sin(y) * math.sin(p), -math.cos(y) * math.sin(p), -math.cos(p)))
    return frame(top, -c)         # held things have their edge at -X
def heading(world, n):            # how far he has turned to his left, radians
    f = world[n] @ (rest_t[n].inverted() @ FRONT); return math.atan2(f.x, -f.y)
def split(q, ax):                 # q = swing @ twist round ax
    t = Quaternion((q.w, *(ax * Vector((q.x, q.y, q.z)).dot(ax))))
    if t.magnitude < 1e-6: t = Quaternion()
    t.normalize(); t = t if t.w >= 0 else -t
    return q @ t.inverted(), t

stats = {}
plain_parent = {b.name: b.parent.name for b in order if b.parent}
def natural(loc, hip): return fk_feet(loc, hip)[2:]
tipi = V[np.argmin(V[:, 0])]; EDGE = Vector(tipi - gp) * KW         # the blade's point, from the fist
TOP = (hi[2] - gp[2]) * KW; BUTT = (gp[2] - lo[2]) * KW
UP = Vector((0, 0, 1)); Zq = lambda a: Quaternion((0, 0, 1), a)
def cols(x, y):                   # turn whose X is x and whose Y is the part of y across it
    x = x.normalized(); y = (y - x * y.dot(x)).normalized(); return Matrix((x, y, x.cross(y))).transposed().to_quaternion()
class Arm:                        # an arm: where its joints are at rest, bending towards FRONT
    def __init__(s, side):
        s.out = -1 if side == "Right" else 1
        s.a, s.f, s.h = (tb[side + k].name for k in ("Arm", "ForeArm", "Hand"))
        u, v = headw[s.f] - headw[s.a], headw[s.h] - headw[s.f]; s.L1, s.L2 = u.length, v.length
        s.Ra = cols(u, FRONT).inverted() @ rest_t[s.a]; s.Rf = cols(v, FRONT).inverted() @ rest_t[s.f]; s.Rh = rest_t[s.f].inverted() @ rest_t[s.h]
        s.H = HR if side == "Right" else HL; s.swivel = None
    # sh = shoulder, fist = where the fist goes, face = the way his shoulders face.
    # turn(natural hand turn) gives the hand's turn. Picks the elbow's place that turns the wrist least.
    def solve(s, sh, fist, face, turn, prev, pu, loose=False):      # loose = an empty hand: the elbow hangs back and out
        left = Vector((-face.y, face.x, 0)); best = None; mid_ = sh - left * s.out * .17
        for th in (range(-18, 19, 6) if loose else range(-60, 111, 6)):
            ql = None
            for it in range(12):
                wr = fist if ql is None else fist - ql @ s.H
                d = wr - sh; far = d.length; d.normalize(); r = max(min(far, (s.L1 + s.L2) * .995), abs(s.L1 - s.L2) + .02)
                c = max(-1, min(1, (s.L1 ** 2 + r * r - s.L2 ** 2) / (2 * s.L1 * r)))
                e1 = -face * .8 + left * s.out * .6 + UP * .15 if loose else -UP; e1 = e1 - d * e1.dot(d); e1 = e1.normalized() if e1.length > .05 else -face
                e2 = d.cross(e1); o = left * s.out; e2 = e2 if e2.dot(o) >= 0 else -e2
                w = e1 * math.cos(math.radians(th)) + e2 * math.sin(math.radians(th))
                el = sh + d * (s.L1 * c) + w * (s.L1 * math.sqrt(max(0, 1 - c * c))); wr = sh + d * r
                u, v = (el - sh).normalized(), (wr - el).normalized()
                qa = cols(u, -w) @ s.Ra; qf = cols(v, v.cross(u).cross(v) * -1 if u.cross(v).length > .08 else -w) @ s.Rf
                h0 = qf @ s.Rh; ql = turn(h0)
            miss = (wr + ql @ s.H - fist).length
            sw, tw_ = split(ql @ h0.inverted(), v); a = 2 * math.atan2(Vector((tw_.x, tw_.y, tw_.z)).dot(v), tw_.w)
            a = (a + math.pi) % (2 * math.pi) - math.pi
            cost = ang(sw) ** 2 + max(0, abs(math.degrees(a)) - 70) ** 2 * 3 + (th - (0 if loose else 25)) ** 2 * .12 + (miss * 100) ** 2 * 60
            un = pu @ rest_t[plain_parent[s.a]].inverted() @ rest_t[s.a]; u0 = un @ rest_t[s.a].inverted() @ (headw[s.f] - headw[s.a])
            _, tu = split(qa @ (u0.rotation_difference(u) @ un).inverted(), u); cost += max(0, ang(tu) - 60) ** 2 * 1.5     # the shoulder's skin folds beyond this
            e = el - mid_; cost += (max(0, .22 - Vector((e.x, e.y, 0)).length) * 100) ** 2 * 1.5                              # no elbow inside the chest
            if prev is not None: cost += (th - prev) ** 2 * .5
            if best is None or cost < best[0]: best = (cost, th, qa, qf, h0, ql, a, v, miss, ang(sw))
        return best
    def put(s, loc, world, best):
        _, th, qa, qf, h0, ql, a, v, miss, bend = best
        half = Quaternion(v, max(-1.6, min(1.6, a * .7))); qf = half @ qf; h0 = half @ h0; pu = world[plain_parent[s.a]]
        loc[s.a] = (pu @ rest_t[plain_parent[s.a]].inverted() @ rest_t[s.a]).inverted() @ qa
        loc[s.f] = (qa @ rest_t[s.a].inverted() @ rest_t[s.f]).inverted() @ qf; loc[s.h] = h0.inverted() @ ql
AR, AL = Arm("Right"), Arm("Left")
def facing(pos):                  # the way his shoulders face: radians to his left
    d = pos[LA] - pos[RA]; return math.atan2(d.y, d.x)
def seg(p, q, a, b):              # nearest points of two segments
    u, v, w = q - p, b - a, p - a; A, B, C, D, E = u.dot(u), v.dot(v), u.dot(v), u.dot(w), v.dot(w); n = A * B - C * C
    s = max(0, min(1, (C * E - B * D) / n)) if n > 1e-9 else 0
    t = max(0, min(1, (C * s + E) / B)); s = max(0, min(1, (C * t - D) / A)); return p + u * s, a + v * t
def capsules(pos):
    P = lambda k: pos[tb[k].name]
    m = (P("LeftUpLeg") + P("RightUpLeg")) / 2; n = (P("LeftArm") + P("RightArm")) / 2; hd = P("Head") + (P("Head") - P("Neck")).normalized() * .09
    return [(m, n, .15), (n + (m - n) * .1, n + (m - n) * .45, .185), (hd, hd + UP * .02, .135), (P("LeftUpLeg"), P("LeftLeg"), .095), (P("RightUpLeg"), P("RightLeg"), .095)]
def place(loc, hip, G, W):        # G = fist (right, front, up) from the shoulders' middle, W = the weapon's turn, both from his facing
    _, _, world, pos = fk_feet(loc, hip); h = Zq(facing(pos)); mid_ = (pos[RA] + pos[LA]) / 2
    fist = mid_ + h @ Vector((-G.x, -G.y, G.z)); W = h @ W; caps = capsules(pos)
    for _ in range(8):            # the pole never goes through him, the blade never into the ground
        d = W @ UP; push = Vector()
        for a, b, r in caps:
            x, y = seg(fist - d * BUTT, fist + d * TOP, a, b); g = x - y
            if 1e-6 < g.length < r + .025 and (r + .025 - g.length) > push.length: push = g.normalized() * (r + .025 - g.length)
        low = min((fist + W @ EDGE).z, (fist + d * TOP).z, (fist - d * BUTT).z)
        if low < .05: push.z += .05 - low
        if push.length < 1e-4: break
        fist += push
    return fist, W, world, pos, h, caps
def hold_pole(loc, hip, G, W, HW, prev, free=None, w=0.0):      # w = how far the left hand has let go
    fist, W, world, pos, h, caps = place(loc, hip, G, W); face = h @ FRONT; d = W @ UP
    want = W @ HW.inverted(); b = AR.solve(pos[RA], fist, face, lambda h0: want, prev.get("R"), world[plain_parent[RA]])
    AR.put(loc, world, b); prev["R"] = b[1]; best = None
    for sp in (SPAN, SPAN * .9, SPAN * .8, SPAN * .7, SPAN * .6):     # a hand slides up the pole when it cannot reach
        l = AL.solve(pos[LA], fist - d * sp, face, lambda h0: (h0 @ LSH).rotation_difference(d * LSIGN) @ h0, prev.get("L"), world[plain_parent[LA]])
        if best is None or l[0] < best[0] - 200: best = l
        if l[8] < .004 and l[9] < 45: break
    AL.put(loc, world, best); prev["L"] = best[1]
    if w > 0:
        on = {n: loc[n].copy() for n in (LA, LF_, LH)}; at_ = (pos[RA] + pos[LA]) / 2 + h @ Vector((-free.x, -free.y, free.z))
        l = AL.solve(pos[LA], at_, face, lambda h0: h0, prev.get("F"), world[plain_parent[LA]], True); AL.put(loc, world, l); prev["F"] = l[1]
        for n in on: loc[n] = on[n].slerp(loc[n], w)
        if w > .02: best = (0,) * 10
        if w > .95:                # the pole must also miss the empty arm
            P = fk_feet(loc, hip)[3]; J = [P[LA] * .7 + P[LF_] * .3, P[LF_], P[LH]]
            stats.setdefault("pole into left arm (cm)", []).append(100 * max(0, max(.055 - (lambda q: (q[0] - q[1]).length)(seg(fist - d * BUTT, fist + d * TOP, J[i], J[i + 1])) for i in (0, 1))))
    st = lambda k, v: stats.setdefault(k, []).append(v)
    st("right hand off (cm)", b[8] * 100); st("left hand off (cm)", best[8] * 100); st("right wrist", b[9]); st("left wrist", best[9])
    st("pole into body (cm)", 100 * max(0, max(r - (lambda q: (q[0] - q[1]).length)(seg(fist - d * BUTT, fist + d * TOP, a, c)) for a, c, r in caps)))
    st("lowest (cm)", -100 * min((fist + W @ EDGE).z, (fist + d * TOP).z, 9))

# the roll of the weapon in the fist: the one that turns the right wrist least over all the keys
def cost(phi):
    HW = held(phi); s = 0
    for c, ks in CLIPS.items():
        for k in ks:
            loc, p = at_frame(k[1], k[2]); hip = Vector((0, 0, 0)); t = fk_feet(loc, hip); hip.z = -min(t[0] - TOE, t[1] - ANK)
            fist, W, world, pos, h, _ = place(loc, hip, Vector(k[3]), aim(*k[4:7])); want = W @ HW.inverted()
            s += min(AR.solve(pos[RA], fist, h @ FRONT, lambda h0: want, None, world[plain_parent[RA]])[0], 9000)
    return s
if DISC: HW = held(math.radians(float(opt.get("roll", 0)))) if "hilt" in opt else Rr.inverted() @ frame(A0, FRONT)
else:
    PHI = min([math.radians(x) for x in range(0, 360, 20)], key=cost); PHI = min([PHI + math.radians(x) for x in (-10, -5, 0, 5, 10)], key=cost); HW = held(PHI)
    print("ROLL in the fist", round(math.degrees(PHI)))
# attach numbers: the bone's own axes in the GLB are blender's turned by the bind pose
w2g = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
bone = (ta.matrix_world @ tb["RightHand"].matrix_local).to_quaternion()
B3 = bone.to_matrix(); Wm = (Rr @ HW).to_matrix(); X, Z = Wm.col[0], Wm.col[2]; Yg = Z; Zg = X.cross(Yg)
eul = (B3.inverted() @ Matrix((X, Yg, Zg)).transposed()).to_euler('ZXY')
at = v3(opt["hold"]) + (Rr @ HW) @ mid
print('WEAPON "size":', opt["size"], '"pos":', [round(x, 4) for x in (ta.matrix_world @ tb["RightHand"].matrix_local).inverted() @ at], '"rot":', [round(math.degrees(x), 1) for x in eul])

if "dual" in opt:                 # the left disc: the right one seen in a mirror
    S = Matrix.Diagonal((-1, 1, 1)); X, Z = S @ Wm.col[0] * (1 if "hilt" in opt else -1), S @ Wm.col[2]; Yg = Z; Zg = X.cross(Yg); bl = (ta.matrix_world @ tb["LeftHand"].matrix_local)
    eul = (bl.to_quaternion().to_matrix().inverted() @ Matrix((X, Yg, Zg)).transposed()).to_euler('ZXY')
    print('LEFT "pos":', [round(x, 4) for x in bl.inverted() @ (S @ at)], '"rot":', [round(math.degrees(x), 1) for x in eul])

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
    prev = {}; N = int(round(keys[-1][0] * FPS)); path = []
    for f in range(N + 1):        # the hands' way: straight between the keys, then rounded off
        t = f / FPS; i = max(j for j in range(len(keys)) if keys[j][0] <= t + 1e-6); j = min(i + 1, len(keys) - 1); A, B = keys[i], keys[j]
        u = 0.0 if i == j else max(0.0, min(1.0, (t - A[0]) / (B[0] - A[0]))); la_, lb_ = (LF.get(k[3]) if ONE else None for k in (A, B)); wa, wb = float(la_ is not None), float(lb_ is not None)
        path.append((Vector(A[3]).lerp(Vector(B[3]), u), aim(*A[4:7]).slerp(aim(*B[4:7]), u), Vector(la_ or lb_ or (-.2, .4, -.1)).lerp(Vector(lb_ or la_ or (-.2, .4, -.1)), u), max(0, min(1, (wa + (wb - wa) * u) * 1.5 - (.5 if wa < 1 and wb < 1 else 0)))))
    for _ in range(3):
        path = [path[f] if f in (0, N) else (path[f][0] * .5 + (path[f - 1][0] + path[f + 1][0]) * .25, path[f][1].slerp(path[f - 1][1].slerp(path[f + 1][1], .5), .5),
            path[f][2] * .5 + (path[f - 1][2] + path[f + 1][2]) * .25, path[f][3] * .5 + (path[f - 1][3] + path[f + 1][3]) * .25) for f in range(N + 1)]
    act = bpy.data.actions.new(cname); ta.animation_data.action = act; last = {}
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
        if not DISC: hold_pole(loc, hip, *path[f][:2], HW, prev, *path[f][2:])
        write(act, f, loc, hip, last)
    made[cname] = act; report(cname + " %.2f s" % (N / FPS))

# --- the sword clips he keeps, with the pole in both hands
for cname, (G_, *W_) in CARRY.items():
    if cname not in old: continue
    a = old[cname]; ta.animation_data.action = a
    if a.slots: ta.animation_data.action_slot = a.slots[0]
    f0, f1 = (int(round(x)) for x in a.frame_range); fr = []
    for f in range(f0, f1 + 1):
        sc.frame_set(f); fr.append(({b.name: ta.pose.bones[b.name].matrix_basis.to_quaternion() for b in order}, ta.pose.bones[hips.name].matrix_basis.to_translation()))
    act = bpy.data.actions.new(cname); ta.animation_data.action = act; last = {}; prev = {}
    for f, (loc, l) in enumerate(fr):
        hip = rest_t[hips.name] @ (l * tw.to_scale().x)
        hold_pole(loc, hip, Vector(G_), aim(*W_), HW, prev); write(act, f, loc, hip, last)
    made[cname] = act; report(cname)
# --- stepping back, made here: he keeps facing his enemy, the feet step under him
# (a planted foot slides at one speed, the other is lifted past it), the rest is his stance
class Leg:
    def __init__(s, side):
        s.out = 1 if side == "Left" else -1
        s.a, s.f, s.h, s.t = (tb[side + k].name for k in ("UpLeg", "Leg", "Foot", "ToeBase"))
        u, v = headw[s.f] - headw[s.a], headw[s.h] - headw[s.f]; s.L1, s.L2 = u.length, v.length
        s.Ra = cols(u, FRONT).inverted() @ rest_t[s.a]; s.Rf = cols(v, FRONT).inverted() @ rest_t[s.f]
        s.toe = headw[s.t] - headw[s.h]; s.toe = Vector((0, -Vector((s.toe.x, s.toe.y, 0)).length, s.toe.z)); s.rest = headw[s.t] - headw[s.h]
    def put(s, loc, world, hipj, ankle, yaw, pitch):       # yaw = toes turned out, pitch = heel up
        face = Zq(yaw * s.out) @ FRONT; d = ankle - hipj; r = min(d.length, (s.L1 + s.L2) * .998); d.normalize()
        c = max(-1, min(1, (s.L1 ** 2 + r * r - s.L2 ** 2) / (2 * s.L1 * r))); w = (face - d * face.dot(d)).normalized()
        knee = hipj + d * (s.L1 * c) + w * (s.L1 * math.sqrt(max(0, 1 - c * c))); ank = hipj + d * r
        qa = cols(knee - hipj, w) @ s.Ra; qf = cols(ank - knee, w) @ s.Rf; pu = world[plain_parent[s.a]]
        flat = Vector((s.rest.x, s.rest.y, 0)).rotation_difference(FRONT)
        qh = Zq(yaw * s.out) @ Quaternion((1, 0, 0), pitch) @ flat @ rest_t[s.h]
        loc[s.a] = (pu @ rest_t[plain_parent[s.a]].inverted() @ rest_t[s.a]).inverted() @ qa
        loc[s.f] = (qa @ rest_t[s.a].inverted() @ rest_t[s.f]).inverted() @ qf
        loc[s.h] = (qf @ rest_t[s.f].inverted() @ rest_t[s.h]).inverted() @ qh; loc[s.t] = Quaternion()
        return (ankle - ank).length
STEP = {   # way he goes, half a step, seconds for both feet, feet apart, toes out (left, right), lift
    "walk_back": (Vector((0, 1, 0)), .30, .8, .15, (.35, .25), .075)}
DUTY = .56
SOLE = max(ANK, TOE + max(headw[tb[k + "Foot"].name].z - headw[tb[k + "ToeBase"].name].z for k in ("Left", "Right")))     # an ankle over a flat foot
for cname, (way, A_, T_, wide, out_, lift) in STEP.items():
    N = int(round(T_ * FPS)); act = bpy.data.actions.new(cname); ta.animation_data.action = act; last = {}; prev = {}; off_ = 0; low_ = []
    base_, _ = at_frame("stance", 40); t0 = fk_feet(base_, Vector()); drop = -min(t0[0] - TOE, t0[1] - ANK); legs = (Leg("Left"), Leg("Right"))
    for f in range(N + 1):
        ph = f / N; loc = {n: q.copy() for n, q in base_.items()}; a = 2 * math.pi * ph
        # the body: a small dip at each step, the weight over the planted foot, the chest turning against the hips
        hip = Vector((-.018 * math.sin(a), 0, drop - (.035 if cname == "walk_back" else .07) - .012 * math.cos(2 * a)))
        for k, q in (("Spine", .05), ("Spine1", .03)):
            n = tb[k].name; loc[n] = loc[n] @ Quaternion(rest_t[n].inverted() @ UP, q * math.cos(a) * (1 if cname == "walk_back" else .5))
        _, _, world, pos = fk_feet(loc, hip); mid_ = Vector((pos[hips.name].x - hip.x, pos[hips.name].y + .01, 0))
        for i, L in enumerate(legs):
            p = (ph + .5 * i) % 1.0
            if p < DUTY: k, z = 1 - 2 * p / DUTY, 0
            else: v = (p - DUTY) / (1 - DUTY); k, z = -1 + 2 * ease(v), math.sin(math.pi * v)
            off_ = max(off_, L.put(loc, world, pos[L.a], mid_ + Vector((wide * L.out, 0, SOLE + lift * z)) + way * (A_ * k), out_[i], .25 * z))
        if not DISC: hold_pole(loc, hip, Vector(R0[0]), aim(*R0[1:]), HW, prev)
        write(act, f, loc, hip, last); t = fk_feet(loc, hip); low_.append(min(t[0] - TOE, t[1] - ANK))
    made[cname] = act; report(cname)
    print("STEP", cname, "ground speed %.2f m/s" % (2 * A_ / (DUTY * T_) * H), "foot misses %.1f cm" % (off_ * 100), "lowest sole %.1f cm" % (min(low_) * 100))
# --- to the sides: his own forward walk turned to where he goes. The feet walk that way (one passes ahead of the
# other), the toes and the hips turn only part of the way, the back untwists and the chest stays on his enemy
SIDE = {"walk_l": 1, "walk_r": -1}; GO, TOES, HIPS, STRIDE = math.radians(90), math.radians(58), math.radians(46), .92
a = old["walk"]; ta.animation_data.action = a
if a.slots: ta.animation_data.action_slot = a.slots[0]
f0, f1 = (int(round(x)) for x in a.frame_range); W = []
for f in range(f0, f1 + 1):
    sc.frame_set(f); W.append({k: ((tw @ ta.pose.bones[tb[k].name].matrix).to_quaternion(), tw @ ta.pose.bones[tb[k].name].head) for k in ("Hips", "LeftFoot", "RightFoot")})
ta.animation_data.action = None
hz = sum(w["Hips"][1].z for w in W) / len(W); hx = sum(w["Hips"][1].x for w in W) / len(W)
sp_ = sorted(abs(W[f + 1][k][1].y - W[f][k][1].y) for k in ("LeftFoot", "RightFoot") for f in range(len(W) - 1) if W[f + 1][k][1].z < ANK + .03 and W[f][k][1].z < ANK + .03 and W[f + 1][k][1].y > W[f][k][1].y)
pace = sp_[len(sp_) // 2] * FPS * STRIDE * H
base_, _ = at_frame("stance", 40); t0 = fk_feet(base_, Vector()); W0, P0 = t0[2], t0[3]
for cname, sg in SIDE.items():
    act = bpy.data.actions.new(cname); ta.animation_data.action = act; last = {}; prev = {}; miss = 0; low_ = []
    for f, w in enumerate(W):
        loc = {n: q.copy() for n, q in base_.items()}; hq, hp = w["Hips"]; sway = heading({hips.name: hq}, hips.name)
        want = {"Hips": Zq(sg * HIPS) @ hq, "Spine": Zq(sg * HIPS * .62 + sway * .3) @ W0[tb["Spine"].name], "Spine1": Zq(sg * HIPS * .28 - sway * .2) @ W0[tb["Spine1"].name], "Spine2": Zq(-sway * .5) @ W0[tb["Spine2"].name]}
        up_, ur_ = trot, trot
        for k in ("Hips", "Spine", "Spine1", "Spine2"):
            n = tb[k].name; loc[n] = (up_ @ ur_.inverted() @ rest_t[n]).inverted() @ want[k]; up_, ur_ = want[k], rest_t[n]
        at0 = tw @ hips.head_local; hip = Zq(sg * GO) @ Vector((hp.x - hx, 0, 0)) * .7 + Vector((0, 0, hz + (hp.z - hz) * .7 - .045 - at0.z))
        _, _, world, pos = fk_feet(loc, hip)
        for side in ("Left", "Right"):
            L = Leg(side); fq, fp = w[side + "Foot"]; d = Vector((fp.x - hx, fp.y * STRIDE, 0)); an = Vector((at0.x, at0.y, 0)) + Zq(sg * GO) @ d + UP * fp.z
            miss = max(miss, L.put(loc, world, pos[L.a], an, sg * TOES * L.out, 0))
            qf = world[plain_parent[L.a]] @ rest_t[plain_parent[L.a]].inverted() @ rest_t[L.a] @ loc[L.a]
            qf = qf @ rest_t[L.a].inverted() @ rest_t[L.f] @ loc[L.f]; loc[L.h] = (qf @ rest_t[L.f].inverted() @ rest_t[L.h]).inverted() @ (Zq(sg * TOES) @ fq)
        t = fk_feet(loc, hip); low_.append(min(t[0] - TOE, t[1] - ANK))
        if not DISC: hold_pole(loc, hip, Vector(R0[0]), aim(*R0[1:]), HW, prev)
        write(act, f, loc, hip, last)
    made[cname] = act; report(cname)
    print("STEP", cname, "ground speed %.2f m/s" % pace, "foot misses %.1f cm" % (miss * 100), "lowest sole %.1f cm" % (min(low_) * 100))
# --- hook=1: his heavy blow is a pull. A long lunge brings the blade behind the enemy's neck, then he walks
# back two steps with the enemy on the blade. The feet stand still on the sand while they are down, so the game
# has to carry him back by the same BACK (unit body metres, +front) this clip leaves out
if "hook" in opt:
    def curve(keys):              # smooth way through (time, value)
        def at(t):
            i = max([j for j in range(len(keys)) if keys[j][0] <= t + 1e-6] or [0]); j = min(i + 1, len(keys) - 1); a, b = keys[i], keys[j]
            u = 0.0 if i == j else ease(max(0.0, min(1.0, (t - a[0]) / (b[0] - a[0])))); m = lambda x, y: x + (y - x) * u
            return tuple(m(x, y) for x, y in zip(a[1], b[1])) if isinstance(a[1], tuple) else m(a[1], b[1])
        return at
    END, FAR = 1.6, .70
    BACK = curve([(0, 0.0), (.60, 0.0), (1.20, -FAR), (END, -FAR)])
    HIPF = curve([(0, 0.0), (.26, -.10), (.46, .62), (.56, .62), (.92, -.26), (1.24, -FAR), (END, -FAR)])
    DIP = curve([(0, 0.0), (.26, .05), (.46, .20), (.56, .20), (.74, .12), (.92, .13), (1.24, .02), (END, 0.0)])
    LEAN = curve([(0, 0.0), (.26, -.10), (.46, .42), (.56, .38), (.78, -.18), (.95, -.16), (1.25, 0.0), (END, 0.0)])   # + = forward
    TURN = curve([(0, 0.0), (.26, -.55), (.46, .30), (.56, .25), (.92, -.60), (1.3, 0.0), (END, 0.0)])                # + = to his left
    # the fist in the world: right, front, up; the pole's top: yaw to his right, pitch up
    FIST = curve([(.26, (.55, -.05, 1.38)), (.37, (.56, .75, 1.42)), (.46, (.26, 1.36, 1.29)), (.56, (.24, 1.36, 1.29)), (.92, (.30, .28, 1.24)), (1.04, (.46, .06, 1.34))])
    POLE = curve([(.26, (100.0, 30.0)), (.37, (62.0, 18.0)), (.46, (2.0, 5.0)), (.56, (0.0, 5.0)), (.92, (2.0, 5.0)), (1.04, (28.0, 34.0))])
    FREE = curve([(0, 0.0), (.12, 0.0), (.28, 1.0), (1.08, 1.0), (1.36, 0.0), (END, 0.0)])
    MIX = curve([(0, 0.0), (END, 0.0)])       # how far the blade points down instead of to his left
    if not ONE:                   # both hands: the blade comes over the shoulder and down behind the neck, his chest and legs pull
        LEAN = curve([(0, 0.0), (.26, -.08), (.46, .30), (.56, .27), (.78, -.10), (.95, -.08), (1.25, 0.0), (END, 0.0)])
        TURN = curve([(0, 0.0), (.26, -.35), (.46, .28), (.56, .28), (.74, .35), (.92, .17), (1.3, 0.0), (END, 0.0)])
        FIST = curve([(.26, (.40, .0, 1.36)), (.37, (.30, .70, 1.26)), (.46, (.03, 1.34, 1.13)), (.56, (.03, 1.34, 1.13)), (.74, (.04, .78, 1.10)), (.92, (.09, .37, 1.07)), (1.04, (.12, .12, 1.10)), (1.26, (.18, -.25, 1.36))])
        POLE = curve([(.26, (112.0, 38.0)), (.37, (55.0, 40.0)), (.46, (13.0, 34.0)), (.92, (13.0, 34.0)), (1.04, (24.0, 40.0)), (1.26, (52.0, 56.0))])
        MIX = curve([(.26, 0.0), (.46, .33), (.92, .33), (1.12, 0.0), (END, 0.0)])
    act = bpy.data.actions.new("heavy"); ta.animation_data.action = act; last = {}; prev = {}; low_ = []; miss = 0; N = int(round(END * FPS))
    base_, _ = at_frame("stance", 40); t0 = fk_feet(base_, Vector()); drop = -min(t0[0] - TOE, t0[1] - ANK); P0 = fk_feet(base_, Vector((0, 0, drop)))
    foot0 = {k: (P0[3][tb[k + "Foot"].name].copy(), P0[2][tb[k + "Foot"].name].copy()) for k in ("Left", "Right")}
    lead = min(foot0, key=lambda k: foot0[k][0].y); rear = "Right" if lead == "Left" else "Left"
    print("HOOK lead foot", lead, {k: tuple(round(x, 2) for x in v[0]) for k, v in foot0.items()}, "blade ahead of the fist %.2f, point %.2f aside" % (TOP, abs(EDGE.x)))
    STEPS = {lead: [(0, 0.0), (.24, 0.0), (.44, .80), (.60, .80), (.86, -FAR), (END, -FAR)], rear: [(0, 0.0), (.94, 0.0), (1.20, -FAR), (END, -FAR)]}
    for f in range(N + 1):
        t = f / FPS; loc = {n: q.copy() for n, q in base_.items()}; back = BACK(t)
        for k, sh in (("Hips", .35), ("Spine", .25), ("Spine1", .25), ("Spine2", .15)):
            n = tb[k].name; loc[n] = loc[n] @ Quaternion(rest_t[n].inverted() @ UP, TURN(t) * sh) @ Quaternion(rest_t[n].inverted() @ Vector((1, 0, 0)), LEAN(t) * sh)
        n = tb["Neck"].name; loc[n] = loc[n] @ Quaternion(rest_t[n].inverted() @ UP, -TURN(t) * .7) @ Quaternion(rest_t[n].inverted() @ Vector((1, 0, 0)), -LEAN(t) * .6)
        hip = Vector((0, -(HIPF(t) - back), drop - DIP(t))); _, _, world, pos = fk_feet(loc, hip)
        for k in (lead, rear):
            L = Leg(k); at_, fq = foot0[k]; keys = STEPS[k]; x = curve(keys)(t); z = 0
            for (a_, xa), (b_, xb) in zip(keys, keys[1:]):
                if xa != xb and a_ < t < b_: z = math.sin(math.pi * (t - a_) / (b_ - a_))
            stretch = max(0, HIPF(t) - .15 - x) if k == rear else 0; heel = min(.55, stretch * 1.1)
            tl = (headw[tb[k + "Foot"].name] - headw[tb[k + "ToeBase"].name]).length
            an = at_ + Vector((0, -(x - back) - heel * .05, .10 * z + math.sin(heel) * tl * .85))
            yaw = -heading({L.h: fq}, L.h) if k == "Right" else heading({L.h: fq}, L.h)
            miss = max(miss, L.put(loc, world, pos[L.a], an, yaw, heel + .2 * z))
        h = Zq(facing(fk_feet(loc, hip)[3])); s0 = fk_feet(loc, hip)[3]; mid2 = (s0[RA] + s0[LA]) / 2
        g_ = FIST(t); y_, p_ = POLE(t); g_ = Vector((-g_[0], -(g_[1] - back), g_[2])) - mid2; g_ = h.inverted() @ g_; g_ = Vector((-g_.x, -g_.y, g_.z))
        w_ = h.inverted() @ aim(y_, p_, "T").slerp(aim(y_, p_, "C"), MIX(t))
        into = ease(max(0, min(1, t / .26))) if t < .26 else 1 - ease(max(0, min(1, (t - 1.04) / (END - .14 - 1.04))))
        g_ = Vector(R0[0]).lerp(g_, into); w_ = aim(*R0[1:]).slerp(w_, into)
        hold_pole(loc, hip, g_, w_, HW, prev, Vector((-.50, .02, .02)), FREE(t) if ONE else 0.0)
        if "keys" in opt and f % 2 == 0: print("K %.2f" % t, {k: round(v[-1], 1) for k, v in stats.items() if v})
        write(act, f, loc, hip, last); q = fk_feet(loc, hip); low_.append(min(q[0] - TOE, q[1] - ANK))
    made["heavy"] = act; report("heavy (hook) %.2f s" % END)
    print("HOOK foot misses %.1f cm" % (miss * 100), "lowest sole %.1f cm" % (min(low_) * 100), "carry him back %.2f m from 0.60 to 1.20 s" % (FAR * H))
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
