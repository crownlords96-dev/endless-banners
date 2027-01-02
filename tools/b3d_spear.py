# Real spear moves for a commander who borrows the sword-and-shield clips.
# python3 -I tools/b3d_spear.py CHAR.glb MOTIONS_DIR OUT.glb rot=x,y,z shield=x,y,z
#   MOTIONS_DIR = the text-to-motion FBX files (Hunyuan Motion in Higgsfield, SMPL-H skeleton):
#   low, over, lunge, stance;  rot / shield = the "raw" turns in char3d.gd.
# Rewrites strike (low thrust), strike2 (overhand thrust), heavy (deep lunge), skill1 (three
# thrusts), idle (spear stance) and guard; the other clips stay. The right hand is turned so
# that the spear's point looks at the enemy, whatever the wrist did in the motion, and the left
# forearm is rolled so that the shield shows the enemy its face.
# Without a shield:  both=x,y,z tall=H  puts the left hand on the shaft too (both = the weapon's
# "pos" in metres, tall = the commander's "height" in char3d.gd).
import bpy, sys, os, math, json, struct
import numpy as np
from mathutils import Vector, Quaternion, Matrix, Euler
char, mdir, out = sys.argv[1:4]
opt = dict(a.split("=", 1) for a in sys.argv[4:])
FPS = 30
# (time in the clip, motion, source frame, spear pitch: + looks down, yaw: + to his right, turn of the trunk: + to his right)
S0 = ("stance", 40)
CLIPS = {
    "idle": [(0, "stance", 20, -8, 0), (1.3, "stance", 59, -4, 0), (2.6, "stance", 98, -8, 0)],
    "guard": [(0, "low", 36, -6, 0), (0.7, "low", 39, -3, 0), (1.4, "low", 36, -6, 0)],
    # as long as the sword strikes they replace, so nobody hits faster for having a spear
    "strike": [(0, *S0, -8, 0), (0.22, "low", 34, -4, 0), (0.42, "low", 46, 0, 0), (0.55, "low", 60, 2, 0),
        (0.72, "low", 76, 2, 0), (1.04, "low", 108, -4, 0), (1.3, *S0, -8, 0), (1.5, *S0, -8, 0)],
    "strike2": [(0, *S0, -8, 0), (0.26, "over", 42, -2, 0), (0.5, "over", 57, 4, 0), (0.66, "over", 67, 10, 0),
        (0.86, "over", 70, 12, 0), (1.4, *S0, -8, 0), (1.73, *S0, -8, 0)],
    # three more normal blows, they come in no fixed order: to the face, a sweep from his right, a chop from above
    "strike3": [(0, *S0, -8, 0), (0.24, "low", 34, 2, 0), (0.44, "low", 46, -10, 0), (0.56, "low", 60, -17, 0),
        (0.72, "low", 74, -17, 0), (1.04, "low", 104, -8, 0), (1.3, *S0, -8, 0), (1.5, *S0, -8, 0)],
    "strike4": [(0, *S0, -8, 0), (0.34, "low", 32, -6, 68, 34), (0.44, "low", 33, -4, 60, 30), (0.56, "low", 40, 1, 4, -6), (0.68, "low", 46, 4, -48, -34),
        (0.84, "low", 46, 4, -56, -38), (1.3, *S0, -8, 0), (1.5, *S0, -8, 0)],
    "strike5": [(0, *S0, -8, 0), (0.3, "over", 42, -48, 0), (0.44, "over", 48, -60, 0), (0.58, "over", 62, 6, 0), (0.66, "over", 67, 24, 0),
        (0.84, "over", 70, 26, 0), (1.34, *S0, -8, 0), (1.5, *S0, -8, 0)],
    "heavy": [(0, *S0, -8, 0), (0.24, "lunge", 21, -4, 0), (0.46, "lunge", 42, -2, 0), (0.7, "lunge", 58, -10, 0),
        (0.78, "lunge", 64, -14, 0), (0.98, "lunge", 74, -14, 0), (1.4, *S0, -8, 0)],
    "skill1": [(0, *S0, -8, 0), (0.14, "low", 38, -3, 0), (0.36, "low", 60, 2, 0), (0.46, "low", 66, 2, 0),
        (0.8, "over", 50, 2, 0), (1.08, "over", 67, 10, 0), (1.2, "over", 70, 12, 0),
        (1.6, "lunge", 26, -4, 0), (1.8, "lunge", 42, -2, 0), (2.06, "lunge", 58, -10, 0), (2.14, "lunge", 64, -14, 0),
        (2.45, "lunge", 74, -14, 0), (2.95, *S0, -8, 0)],
}
if "both" in opt:      # the spear stance keeps the right hand too far back for two hands: he stands as in guard
    CLIPS = {c: [(t, "low", 33 + (f - 20) / 20, 1 + p, *y) if m == "stance" else (t, m, f, p, *y) for t, m, f, p, *y in k] for c, k in CLIPS.items()}
LEFT = {"stance": ("low", 32)}      # holds the shield like that motion does
FACE = lambda m, f: 1.0 if m == "stance" else max(0.0, min(1.0, (50 - f) / 10)) if m == "low" else 0.0   # how much the shield is turned to the enemy
BREATH = ("idle", "guard")
TRAVEL = 0.3           # how much of a motion's own walking stays in the clip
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

# the spear's shaft (its +Y) in the hand bone, from the numbers in the glTF file itself
raw = open(char, 'rb').read(); n = struct.unpack('<I', raw[12:16])[0]; J = json.loads(raw[20:20 + n]); BIN = raw[28 + n:]
sk = J['skins'][0]; hi = [i for i, k in enumerate(sk['joints']) if plain(J['nodes'][k]['name']) == "RightHand"][0]
ac = J['accessors'][sk['inverseBindMatrices']]; bv = J['bufferViews'][ac['bufferView']]
at = bv.get('byteOffset', 0) + ac.get('byteOffset', 0) + hi * 64
bind = Matrix(np.frombuffer(BIN, '<f4', 16, at).reshape(4, 4).T.tolist()).inverted().to_quaternion()
rx, ry, rz = (math.radians(float(x)) for x in opt["rot"].split(","))
Rg = Matrix.Rotation(ry, 3, 'Y') @ Matrix.Rotation(rx, 3, 'X') @ Matrix.Rotation(rz, 3, 'Z')      # Godot's YXZ
if "tilt" in opt:      # a real fist holds a shaft aslant: its point leans this many degrees to where the forearm points
    hq = bind.inverted(); kid = J['nodes'][sk['joints'][hi]]; fore = Vector((0, 1, 0))      # the hand bone's own length = along the forearm
    sh_ = Rg @ Vector((0, 1, 0)); axis = sh_.cross(fore).normalized(); TILT = Matrix.Rotation(math.radians(float(opt["tilt"])), 3, axis)
    Rg = TILT @ Rg; pos_ = Vector([float(x) for x in opt["pos"].split(",")]); pv_ = pos_ - sh_ * pos_.dot(sh_)
    pos_ = pv_ + Rg @ Vector((0, 1, 0)) * pos_.dot(sh_)
    ex = math.asin(max(-1, min(1, -Rg[1][2]))); ey = math.atan2(Rg[0][2], Rg[2][2]); ez = math.atan2(Rg[1][0], Rg[1][1])
    print("ATTACH pos [%.4f, %.4f, %.4f] rot [%.1f, %.1f, %.1f]" % (*pos_, *(math.degrees(x) for x in (ex, ey, ez))))
    if "both" in opt: opt["both"] = ",".join(str(x) for x in pos_)
g = bind @ (Rg @ Vector((0, 1, 0)))
fi = [i for i, k in enumerate(sk['joints']) if plain(J['nodes'][k]['name']) == "LeftForeArm"][0]
bindf = Matrix(np.frombuffer(BIN, '<f4', 16, at + (fi - hi) * 64).reshape(4, 4).T.tolist()).inverted().to_quaternion()
gd = lambda t: (lambda x, y, z: Matrix.Rotation(y, 3, 'Y') @ Matrix.Rotation(x, 3, 'X') @ Matrix.Rotation(z, 3, 'Z'))(*(math.radians(float(v)) for v in t.split(",")))
nf_ = bindf @ (gd(opt.get("shield", "0,0,0")) @ Vector((0, 0, 1)))
SHIELD = rest_t[tb["LeftForeArm"].name].inverted() @ Vector((nf_.x, -nf_.z, nf_.y))
SHAFT = rest_t[tb["RightHand"].name].inverted() @ Vector((g.x, -g.z, g.y))

# both hands: where the shaft passes the right hand, and the same grip mirrored for the left
BOTH = "both" in opt
if BOTH:
    zs = [(body.matrix_world @ v.co).z for v in body.data.vertices]; M = (max(zs) - min(zs)) / float(opt["tall"])
    pv = Vector([float(x) for x in opt["both"].split(",")]) * M; sh = Rg @ Vector((0, 1, 0))
    pv -= sh * pv.dot(sh); pw = bind @ pv; pw = Vector((pw.x, -pw.z, pw.y)); sw_ = Vector((g.x, -g.z, g.y))
    GRIP_R = rest_t[tb["RightHand"].name].inverted() @ pw
    mir = lambda v: Vector((-v.x, v.y, v.z))
    GRIP_L = rest_t[tb["LeftHand"].name].inverted() @ mir(pw); SHAFT_L = rest_t[tb["LeftHand"].name].inverted() @ mir(sw_)
    print("BOTH grip", [round(x, 3) for x in GRIP_L], "metre", round(M, 3))

LEFT_HOW = None          # (how far before the right hand, turn of the elbow): chosen once, in the stance
def left_on_shaft(loc, hip, want):
    """the left hand closes round the shaft in front of the right one, with a whole wrist too"""
    global LEFT_HOW
    ua, fa, ha = (tb[k].name for k in ("LeftArm", "LeftForeArm", "LeftHand"))
    _, _, W, P = fk_feet(loc, hip); rh = tb["RightHand"].name; at0 = P[rh] + W[rh] @ GRIP_R
    l1 = (P[fa] - P[ua]).length; l2 = (P[ha] - P[fa]).length; S = P[ua]
    relf, relh, relu = REL(fa), REL(ha), REL(ua); th0 = math.degrees((relh.inverted() @ Y).angle(SHAFT_L)); up0 = (rest_t[ua] @ Y).normalized()
    def one(d, sw):
        handq = W[ha]
        for _i in range(6):
            T = at0 + want * d * M - handq @ GRIP_L; v = T - S; D = min(v.length, (l1 + l2) * 0.985); n = v.normalized(); H = S + n * D
            pole = Vector((.55, .1, -1)); pole -= n * pole.dot(n); pole = Quaternion(n, math.radians(sw)) @ pole.normalized()
            c = max(-1, min(1, (l1 * l1 + D * D - l2 * l2) / (2 * l1 * D))); E = S + n * (l1 * c) + pole * (l1 * math.sqrt(1 - c * c))
            a = (H - E).normalized(); up = (E - S).normalized(); k = pole - up * pole.dot(up)
            qu = frame(up, k) @ frame(up0, Vector((0, 1, 0)) - up0 * up0.y).inverted() @ rest_t[ua]
            f0 = qu @ relf; f0 = (f0 @ Y).rotation_difference(a) @ f0; sh = f0 @ relh @ SHAFT_L
            p1 = sh - a * sh.dot(a); p2 = want - a * want.dot(a); rho = math.atan2(a.dot(p1.cross(p2)), p1.dot(p2))
            bend = math.degrees(a.angle(want)) - th0; bc = max(-38, min(25, bend))
            hh = Quaternion(a, rho) @ f0 @ relh; hh = Quaternion(a.cross(hh @ SHAFT_L).normalized(), math.radians(bc)) @ hh; handq = hh
        return v.length - D, bend, math.degrees(rho), qu, Quaternion(a, rho * .7) @ f0, hh
    if LEFT_HOW is None:
        best = []
        for d in (.2, .25, .3, .35, .4, .45, .5):
            for sw in range(-90, 91, 15):
                g_, b, r = one(d, sw)[:3]
                best.append(((g_ / .005) ** 2 + (max(0, -38 - b, b - 25) / 4) ** 2 + (b / 40) ** 2 + (max(0, abs(r) - 70) / 10) ** 2 + (r / 90) ** 2 + (sw / 60) ** 2 + ((d - .38) / .15) ** 2, d, sw, round(b), round(r)))
        best.sort(); LEFT_HOW = best[0][1:3]; print("LEFT HAND", best[0])
    d = LEFT_HOW[0]
    while True:
        gap, bend, r, qu, qf, hh = one(d, LEFT_HOW[1])
        if gap < .005 or d <= .2: break
        d -= .02
    loc[ua] = relu.inverted() @ W[tb["LeftArm"].parent.name].inverted() @ qu; loc[fa] = relf.inverted() @ qu.inverted() @ qf; loc[ha] = relh.inverted() @ qf.inverted() @ hh
    return d, gap, max(abs(bend), abs(r) - 50)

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
FINGERS = {b.name: ta.pose.bones[b.name].rotation_quaternion.copy() for b in order if any(x in b.name for x in ("Index", "Thumb", "Middle", "Ring", "Pinky"))}    # closed as they were
ta.animation_data.action = None
print("GROUND toe", round(TOE, 3), "ankle", round(ANK, 3))

# --- read each motion as local turns of this body
MO = {}
for name in sorted({k[1] for c in CLIPS.values() for k in c} | {"stance"}):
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
            world[b.name] = q; loc[b.name] = FINGERS.get(b.name) or still.inverted() @ q
        fr.append((loc, (sw @ sa.pose.bones[sb["Hips"].name].head) * k))
    MO[name] = fr
    for o in new: bpy.data.objects.remove(o, do_unlink=True)
    for a in list(bpy.data.actions):
        if a not in wa: bpy.data.actions.remove(a)
    print("MOTION", name, len(fr), "scale", round(k, 3))

for m, (o, f) in LEFT.items():
    for i in range(len(MO[m])):
        for k in ("LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand"): MO[m][i][0][tb[k].name] = MO[o][f][0][tb[k].name].copy()

def at_frame(m, f):
    f = max(0.0, min(len(MO[m]) - 1.001, f)); i = int(f); u = f - i; a, b = MO[m][i], MO[m][i + 1]
    return {n: a[0][n].slerp(b[0][n], u) for n in a[0]}, a[1].lerp(b[1], u)

# ---- a wrist that does not break (Yahya, Jan 2): a fist round a shaft bends about 35 degrees
# one way and 20 the other, no more. So the hand does not turn to the enemy by itself: the
# elbow and the place of the hand are chosen (the arm stays less than straight) so that the
# forearm stands at a good angle to the shaft, and the forearm gives the roll.
ua_, fa_, ha_ = (tb[k].name for k in ("RightArm", "RightForeArm", "RightHand"))
REL = lambda n: (ta.data.bones[n].parent.matrix_local.inverted() @ ta.data.bones[n].matrix_local).to_quaternion()
Y = Vector((0, 1, 0)); RELF, RELH = REL(fa_), REL(ha_)
AX_H = RELH.inverted() @ Y                                   # the forearm seen from a straight hand
TH0 = math.degrees((AX_H).angle(SHAFT))                      # shaft to forearm in a straight wrist
LIM = (TH0 - 35, TH0 + 20)
print("WRIST straight: shaft stands", round(TH0), "degrees to the forearm")
RISE, LOW = (.08, .1) if BOTH else (9, 0)     # two hands hold it at the belt, not at the throat
STATES = [(sw, pb, dz, dx) for sw in range(-80, 81, 20) for pb in (0, .12, .24, .36, .48) for dz in (-.3, -.2, -.1, 0, .1, .2, .3) for dx in (0, .1)]

UP0 = (rest_t[ua_] @ Y).normalized()
def frame(y, k):
    k = k.normalized(); return Matrix((y, k, y.cross(k))).transposed().to_quaternion()

def arm_pose(W, P, want, st, full=False, roll=None):
    """(cost, upper arm, forearm, hand) in the world for one choice of elbow and hand"""
    sw, pb, dz, dx = st; m_ = (P[fa_] - P[ua_]).length / 0.30
    S, E0, H0 = P[ua_], P[fa_], P[ha_]; l1, l2 = (E0 - S).length, (H0 - E0).length
    H = H0 + (-want * pb + Vector((-dx, 0, dz))) * m_; v = H - S; D = min(v.length, (l1 + l2) * 0.97); n = v.normalized()
    near = abs(l1 - l2) * 1.05 + 0.3 * l1
    if D < near and not full: return (1e6, 0)
    D = max(D, near); H = S + n * D
    pole = Vector((-.45, .3, -1)); pole -= n * pole.dot(n)        # an elbow hangs down, a little out and back
    pole = Quaternion(n, math.radians(sw)) @ pole.normalized()
    c = max(-1, min(1, (l1 * l1 + D * D - l2 * l2) / (2 * l1 * D))); E = S + n * (l1 * c) + pole * (l1 * math.sqrt(1 - c * c))
    a = (H - E).normalized(); th = math.degrees(a.angle(want)); bend = th - TH0
    over = max(0, LIM[0] - th, th - LIM[1])
    # the upper arm rolls so that the elbow bends the way an elbow bends: with the arms spread it points back
    up = (E - S).normalized(); k = pole - up * pole.dot(up); qu = frame(up, k) @ frame(UP0, Vector((0, 1, 0)) - UP0 * UP0.y).inverted() @ rest_t[ua_]
    f0 = qu @ RELF; f0 = (f0 @ Y).rotation_difference(a) @ f0          # the forearm as the elbow alone leaves it
    sh = f0 @ RELH @ SHAFT; p1 = sh - a * sh.dot(a); p2 = want - a * want.dot(a)
    rho = math.atan2(a.dot(p1.cross(p2)), p1.dot(p2)) if p2.length > 1e-4 else 0.0
    R = math.degrees(rho)
    # the elbow must stay out of the chest (his right = -x)
    chest = P[tb["Spine2"].name]; inw = max(0, (E.x - (S.x + 0.12 * l1)) / l1)
    cost = (over / 3.5) ** 2 + (bend / 40) ** 2 + (max(0, abs(R - ROLL0) - 60) / 12) ** 2 + ((R - ROLL0) / 90) ** 2 + (sw / 55) ** 2 + (pb / .28) ** 2 + ((dz + LOW) / .2) ** 2 + (max(0, dz) / RISE) ** 2 + (dx / .14) ** 2 + (inw / .25) ** 2
    if not full: return (cost, R)
    if roll is not None: rho = math.radians(roll)
    qf = Quaternion(a, rho * 0.7) @ f0; hh = Quaternion(a, rho) @ f0 @ RELH
    # no blow is worth a broken wrist: past the limit the point looks a little aside instead
    bend = max(LIM[0] - TH0, min(LIM[1] - TH0, bend)); sh = hh @ SHAFT
    hh = Quaternion(a.cross(sh).normalized(), math.radians(bend)) @ hh
    return cost, qu, qf, hh, bend, R, th
ROLL0 = float(opt.get("roll0", 0))

def smooth(r, th):
    """the roll means nothing while the forearm lies along the shaft: those frames follow their neighbours"""
    w = np.sin(np.radians(np.array(th, float))) ** 4 + 1e-4; z = np.exp(1j * np.radians(np.array(r, float))) * w
    for _ in range(5):
        pad = np.concatenate([z[:1], z, z[-1:]]); z = pad[:-2] * .25 + pad[1:-1] * .5 + pad[2:] * .25
    return np.degrees(np.angle(z))

REF = None
def solve_arm(frames, ends=None):
    """the cheapest choice over the whole clip, without jumps; then smoothed"""
    import itertools
    X = np.array(STATES, float) / np.array([40, .12, .12, .12]); n = len(STATES)
    CR = np.array([[arm_pose(W, P, w, st) for st in STATES] for W, P, w in frames[::2]]); C, RL = CR[..., 0], CR[..., 1]
    JUMP = ((X[:, None] - X[None]) ** 2).sum(-1) * 0.8
    if ends is not None:      # every blow begins and ends in the stance of "idle"
        far = ((X - X[ends]) ** 2).sum(-1) * 50; C[0] += far; C[-1] += far
    best = C[0]; back = []
    for q, c in enumerate(C[1:]):       # the forearm may not spin round between two frames either
        t = best[:, None] + JUMP + ((RL[q][:, None] - RL[q + 1][None]) / 25) ** 2; k = t.argmin(0); back.append(k); best = t[k, np.arange(n)] + c
    path = [int(best.argmin())]
    for k in reversed(back): path.append(int(k[path[-1]]))
    st = np.array([STATES[i] for i in reversed(path)], float)
    st = np.stack([np.interp(np.arange(len(frames)), np.arange(len(st)) * 2, st[:, q]) for q in range(4)], 1)
    for _ in range(4):
        pad = np.vstack([st[:1], st, st[-1:]]); st = pad[:-2] * .25 + pad[1:-1] * .5 + pad[2:] * .25
    full = [arm_pose(W, P, w, st[q], True) for q, (W, P, w) in enumerate(frames)]
    return st, smooth([x[5] for x in full], [x[6] for x in full])

ease = lambda u: u * u * (3 - 2 * u)
hips = tb["Hips"]
stand = tw @ hips.head_local
made = {}
for cname, keys in CLIPS.items():
    # every run of one motion starts under his own feet
    base, cur = {}, None; runs = []
    for i, k in enumerate(keys):
        if i == 0 or keys[i - 1][1] != k[1]: runs.append(i)
        base[i] = runs[-1]
    N = int(round(keys[-1][0] * FPS)); act = bpy.data.actions.new(cname); ta.animation_data.action = act
    last = {}; bend = roll = 0.0; faces = []; grips = []
    reach = None
    pre, ARM = [], None; rolls = []; ends = []
    for go in ((-1, 0, 1) if BOTH else (-1, 1)):
      if ARM is None and pre: ARM, RS = solve_arm(pre, None if cname in BREATH else REF)
      if cname == "idle" and REF is None and ARM is not None: REF = int(((np.array(STATES) - ARM[0]) ** 2 / np.array([40, .12, .12, .12]) ** 2).sum(-1).argmin())
      if BOTH and go == 1:       # the left hand lets go before a thrust it cannot follow, and comes back after it
        ok = [1.0 if x[1] < 0.01 and x[2] < 50 else 0.0 for x in grips]; W_ = 5
        ok = [min(ok[max(0, q - W_):q + W_ + 1]) for q in range(N + 1)]
        reach = [sum(ok[max(0, min(N, q + e))] for e in range(-W_ + 1, W_)) / (2 * W_ - 1) for q in range(N + 1)]; grips = []; last = {}
      for f in range(N + 1):
          t = f / FPS; i = max(j for j in range(len(keys)) if keys[j][0] <= t + 1e-6); j = min(i + 1, len(keys) - 1)
          A, B = keys[i], keys[j]; u = 0.0 if i == j else (t - A[0]) / (B[0] - A[0])
          def off(ki, p):
              o = MO[keys[base[ki]][1]][int(keys[base[ki]][2])][1]; d = p - o
              return Vector((d.x * TRAVEL, d.y * TRAVEL, 0.0))
          if A[1] == B[1]:
              loc, p = at_frame(A[1], A[2] + (B[2] - A[2]) * u); mv = off(i, p); hz = p.z
          else:            # cross from one motion to the next while both stand near their key
              e = ease(u); la, pa = at_frame(A[1], A[2]); lb, pb_ = at_frame(B[1], B[2])
              loc = {n: la[n].slerp(lb[n], e) for n in la}; mv = off(i, pa).lerp(off(j, pb_), e); hz = pa.z + (pb_.z - pa.z) * e
          pit, yaw = (math.radians(A[q] + (B[q] - A[q]) * ease(u)) for q in (3, 4))
          if cname in BREATH:
              br = math.sin(2 * math.pi * f / N)
              for k, a in (("Spine1", 1.6), ("Neck", -1.2), ("LeftArm", 1.2), ("RightArm", 1.2)):
                  n = tb[k].name; ax_ = rest_t[n].inverted() @ Vector((1, 0, 0)); loc[n] = loc[n] @ Quaternion(ax_, math.radians(a) * br)
          tk = [A[5] if len(A) > 5 else 0, B[5] if len(B) > 5 else 0]; tk = math.radians(tk[0] + (tk[1] - tk[0]) * ease(u))
          if tk:           # the trunk turns with a sweep, a third in each part of the back
              for k in ("Spine", "Spine1", "Spine2"):
                  n = tb[k].name; ax_ = rest_t[n].inverted() @ Vector((0, 0, 1)); loc[n] = loc[n] @ Quaternion(ax_, -tk / 3)
              n = tb["Neck"].name; ax_ = rest_t[n].inverted() @ Vector((0, 0, 1)); loc[n] = loc[n] @ Quaternion(ax_, tk * .8)
          hip = Vector((mv.x, mv.y, 0.0))
          toe, ank, world, pos = fk_feet(loc, hip)
          hip.z = -min(toe - TOE, ank - ANK)
          # the spear looks at the enemy (-Y here): the hand takes the smallest turn that does it
          want = Vector((-math.sin(yaw) * math.cos(pit), -math.cos(yaw) * math.cos(pit), -math.sin(pit)))
          hb, fb = tb["RightHand"].name, tb["RightForeArm"].name
          toe, ank, world, pos = fk_feet(loc, hip)
          if go == -1: pre.append((world, pos, want)); continue
          _, qu, qf, nh, bd, rl_, _ = arm_pose(world, pos, want, ARM[f], True, RS[f]); off_ = math.degrees((nh @ SHAFT).angle(want)); rolls.append(rl_)
          pu = world[tb["RightArm"].parent.name]
          loc[ua_] = REL(ua_).inverted() @ pu.inverted() @ qu; loc[fa_] = RELF.inverted() @ qu.inverted() @ qf; loc[ha_] = RELH.inverted() @ qf.inverted() @ nh
          bend = max(bend, abs(bd)); ends.append((round(t, 2), round(bd), round(rl_), 'aim off', round(off_), *[float(round(x, 2)) for x in ARM[f]]))
          w = FACE(*A[1:3]) + (FACE(*B[1:3]) - FACE(*A[1:3])) * ease(u); sb_, shb = tb["LeftForeArm"].name, tb["LeftHand"].name
          ax = (pos[shb] - pos[sb_]).normalized(); face = world[sb_] @ SHIELD; to = Vector((0, -1, 0))
          a_, b_ = face - ax * face.dot(ax), to - ax * to.dot(ax)
          if BOTH:
              keep = {k: loc[tb[k].name].copy() for k in ("LeftArm", "LeftForeArm", "LeftHand")}
              held = left_on_shaft(loc, hip, nh @ SHAFT); grips.append(held)
              if go:
                  for k, q in keep.items(): loc[tb[k].name] = q.slerp(loc[tb[k].name], ease(reach[f]))
          elif w > 0 and b_.length > 0.15:
              an = math.atan2(ax.dot(a_.cross(b_)), a_.dot(b_)); roll = max(roll, abs(math.degrees(an)))
              loc[sb_] = loc[sb_] @ (world[sb_].inverted() @ Quaternion(ax, an * w) @ world[sb_])
          faces.append(round(face.y, 1))
          if not go: continue
          for b in order:
              q = loc[b.name].copy()
              if b.name in last and q.dot(last[b.name]) < 0: q.negate()
              last[b.name] = q; pb = ta.pose.bones[b.name]; pb.rotation_quaternion = q; pb.keyframe_insert("rotation_quaternion", frame=f)
          pb = ta.pose.bones[hips.name]; pb.location = rest_t[hips.name].inverted() @ hip / tw.to_scale().x
          pb.keyframe_insert("location", frame=f)
    if "show" in opt: print("ARM", cname, *ends[-N - 1::int(opt["show"])], sep="\n   ")
    made[cname] = act; print("CLIP", cname, N / FPS, "s  largest wrist turn", round(bend), "shield roll", round(roll), "degrees")
    if grips: print("  both hands on it:", "".join(str(int(round(x * 9))) for x in reach)); print("  left hand %.2f-%.2f m before the right, misses by %.3f, wrist %d" % (min(x[0] for x in grips), max(x[0] for x in grips), max(x[1] for x in grips), max(x[2] for x in grips)))
    else: print("  shield looked at the enemy (-1 = yes) before the roll:", faces[::4])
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
