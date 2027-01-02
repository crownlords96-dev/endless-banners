# The many kinds of movement in the Trojan Horse mode (Yahya, Jan 2 2027), cut out of two free libraries:
#   cmu   the Carnegie Mellon motion capture database as BVH (github.com/una-dinosauria/cmu-mocap; free for any use)
#   ual   Quaternius' Universal Animation Library, standard (github.com/J-Ponzo/gltf-universal-animation-library; CC0)
# python3 tools/trojan_motion.py CMU_DIR UAL_DIR OUT_DIR
# Every frame is kept as how each limb has turned since a T-pose, so scripts/b3d/trojan_motion.gd can put a move on
# any commander whatever his skeleton. Writes OUT_DIR/motion.json + motion.bin; then
#   godot --headless --path . --script tools/trojan_motion_pack.gd -- OUT_DIR
# makes assets/3d/trojan/motion.res of them.
import sys, os, json, glob
import numpy as np

BONES = ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head",
    "LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand", "RightShoulder", "RightArm", "RightForeArm", "RightHand",
    "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]
CMU = {"Spine": "LowerBack", "Spine1": "Spine", "Spine2": "Spine1", "Neck": "Neck", "Head": "Head"}
UAL = {"Hips": "DEF-hips", "Spine": "DEF-spine.001", "Spine1": "DEF-spine.002", "Spine2": "DEF-spine.003", "Neck": "DEF-neck", "Head": "DEF-head"}
for a, b in (("L", "Left"), ("R", "Right")):
    for x, y in (("shoulder", "Shoulder"), ("upper_arm", "Arm"), ("forearm", "ForeArm"), ("hand", "Hand"), ("thigh", "UpLeg"), ("shin", "Leg"),
            ("foot", "Foot"), ("toe", "ToeBase")):
        UAL[b + y] = "DEF-%s.%s" % (x, a)
LIMB = {"LeftArm": "LeftForeArm", "LeftForeArm": "LeftHand", "RightArm": "RightForeArm", "RightForeArm": "RightHand",
    "LeftUpLeg": "LeftLeg", "LeftLeg": "LeftFoot", "RightUpLeg": "RightLeg", "RightLeg": "RightFoot"}
IDEAL = {k: np.array([1.0, 0, 0]) if "Arm" in k and k[0] == "L" else np.array([-1.0, 0, 0]) if "Arm" in k else np.array([0, -1.0, 0]) for k in LIMB}

# name: file, from, to (seconds), and
#   loop=(shortest, longest)  the best seam between these lengths is looked for inside the window
#   go     "ahead": turned so that he travels ahead; "face": turned so that he looks ahead when it begins; "back": travels back;
#          "reach": turned so that his right hand goes ahead at its furthest (a fencer stands sideways)
#   fps, slow (stretches the time), bow (degrees added to the back, for the tired),
#   more (every limb turns so many times further than it did, for a blow that must be seen),
#   stride (the legs swing so many times wider: the men of the game walk fast)
CUTS = {
    "walk_strong": ("137_42", 2.5, 6.4, dict(loop=(0.9, 1.5), go="ahead", stride=1.5)),
    "walk_march": ("142_11", 3.0, 7.2, dict(loop=(0.8, 1.6), go="ahead", stride=1.3)),
    "walk_calm": ("142_13", 2.8, 7.4, dict(loop=(0.9, 1.5), go="ahead", stride=1.5)),
    "walk_macho": ("105_33", 2.6, 7.2, dict(loop=(0.9, 1.6), go="ahead", stride=1.45)),
    "walk_low": ("139_29", 2.4, 9.0, dict(loop=(1.0, 2.4), go="ahead", stride=1.5)),
    "walk_hurt": ("139_19", 0.8, 4.0, dict(loop=(0.8, 1.9), go="ahead", stride=1.4)),
    "walk_tired": ("136_01", 2.6, 7.2, dict(loop=(0.9, 1.6), go="ahead", stride=1.3, bow=8)),
    "run_long": ("16_35", 0.05, 1.3, dict(loop=(0.55, 0.9), go="ahead", stride=1.35, fps=30)),
    "run_fast": ("143_01", 0.02, 0.8, dict(loop=(0.5, 0.75), go="ahead", fps=30)),
    "run_jog": ("Jog_Fwd_Loop", 0, 9, dict(whole=True, go="face", fps=30)),
    "run_sprint": ("Sprint_Loop", 0, 9, dict(whole=True, go="face", fps=30)),
    "run_tired": ("Jog_Fwd_Loop", 0, 9, dict(whole=True, go="face", fps=30, bow=24, slow=1.12)),
    "idle_rest": ("139_02", 1.5, 7.7, dict(loop=(3.5, 6.0), go="face", fps=12)),
    "idle_look": ("77_04", 1.9, 7.3, dict(go="face", fps=15, slow=1.1)),
    "idle_hip": ("137_28", 16.6, 23.2, dict(go="face", fps=15)),
    "idle_strong": ("137_41", 4.6, 10.0, dict(loop=(3.0, 5.2), go="face", fps=12)),
    "idle_stretch": ("113_23", 0.4, 7.0, dict(go="face", fps=15, slow=0.75)),
    "idle_ready": ("140_06", 13.0, 20.0, dict(loop=(3.0, 6.0), go="face", fps=12)),
    "idle_tired": ("137_32", 24.0, 34.0, dict(loop=(3.0, 6.0), go="face", fps=12, bow=10)),
    "hit_chest": ("Hit_Chest", 0, 9, dict(go="face", fps=30, more=1.9, slow=1.25)),
    "hit_head": ("Hit_Head", 0, 9, dict(go="face", fps=30, more=2.7, slow=1.3)),
    "hit_back": ("22_12", 0.45, 1.25, dict(go="face", fps=30, more=1.6)),
    "cut_lunge": ("02_09", 5.9, 7.6, dict(go="reach", fps=30)),
    "cut_wide": ("Sword_Attack", 0, 9, dict(go="face", fps=30)),
    "cut_chop": ("79_01", 0.45, 1.75, dict(go="face", fps=30, more=1.15)),
    "kick": ("143_24", 1.95, 3.15, dict(go="face", fps=30)),
    "flip_back": ("88_01", 0.1, 1.2, dict(go="back", fps=30)),
    "flip_front": ("90_14", 3.6, 5.3, dict(go="ahead", fps=30)),
    "flip_side": ("90_08", 1.3, 2.35, dict(go="ahead", fps=30)),
    "wheel": ("49_06", 1.35, 3.2, dict(go="ahead", fps=30)),
    "leap": ("16_09", 2.0, 3.35, dict(go="ahead", fps=30)),
    "roll_low": ("Roll", 0, 9, dict(go="face", fps=30)),
    "rise_side": ("140_09", 0.8, 4.9, dict(go="lie", fps=20, slow=0.5)),
    "rise_knee": ("139_18", 0.8, 4.9, dict(go="lie", fps=20, slow=0.5)),
    "rise_hand": ("77_18", 0.9, 5.2, dict(go="lie", fps=20, slow=0.55)),
    "heal_drink": ("13_09", 0.4, 9.0, dict(go="face", fps=15, slow=0.45)),
    "heal_bind": ("Fixing_Kneeling", 0, 9, dict(whole=True, go="face", fps=15)),
    "push_low": ("81_06", 3.4, 9.0, dict(loop=(1.1, 2.9), go="ahead")),
    "push_arms": ("82_06", 2.6, 8.0, dict(loop=(1.1, 2.9), go="ahead")),
    "push_steady": ("Push_Loop", 0, 9, dict(whole=True, go="face", fps=20)),
}

def rot(ax, a):
    c, s = np.cos(a), np.sin(a); z = np.zeros_like(c); o = np.ones_like(c)
    M = {"X": [[o, z, z], [z, c, -s], [z, s, c]], "Y": [[c, z, s], [z, o, z], [-s, z, c]], "Z": [[c, -s, z], [s, c, z], [z, z, o]]}[ax]
    return np.moveaxis(np.array(M), [0, 1], [-2, -1])

def quat(M):                # matrices to x y z w
    from numpy import sqrt
    K = np.empty(M.shape[:-2] + (4, 4)); m = lambda i, j: M[..., i, j]
    K[..., 0, 0] = m(0, 0) - m(1, 1) - m(2, 2); K[..., 1, 1] = m(1, 1) - m(0, 0) - m(2, 2); K[..., 2, 2] = m(2, 2) - m(0, 0) - m(1, 1)
    K[..., 3, 3] = m(0, 0) + m(1, 1) + m(2, 2)
    K[..., 0, 1] = K[..., 1, 0] = m(0, 1) + m(1, 0); K[..., 0, 2] = K[..., 2, 0] = m(0, 2) + m(2, 0); K[..., 1, 2] = K[..., 2, 1] = m(1, 2) + m(2, 1)
    K[..., 0, 3] = K[..., 3, 0] = m(2, 1) - m(1, 2); K[..., 1, 3] = K[..., 3, 1] = m(0, 2) - m(2, 0); K[..., 2, 3] = K[..., 3, 2] = m(1, 0) - m(0, 1)
    return np.linalg.eigh(K)[1][..., -1]

def mat(q):
    x, y, z, w = np.moveaxis(q / np.linalg.norm(q, axis=-1, keepdims=True), -1, 0)
    return np.moveaxis(np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
        [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]), [0, 1], [-2, -1])

def between(a, b):          # the smallest turn from a to b
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b); v = np.cross(a, b); c = a @ b
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + K + K @ K / (1 + c)

def smooth(q, n):           # a moving average over n frames, for turns (x y z w) or places
    if n < 2: return q
    q = q.copy()
    if q.shape[-1] == 4:
        for f in range(1, len(q)): q[f] *= np.where((q[f] * q[f - 1]).sum(-1, keepdims=True) < 0, -1, 1)
    k = np.hanning(n + 2)[1:-1]; k /= k.sum(); pad = np.concatenate([q[:1]] * (n // 2) + [q] + [q[-1:]] * (n // 2))
    return sum(k[i] * pad[i:i + len(q)] for i in range(n))

def bvh(path):
    T = open(path).read().split("MOTION"); t = T[0].split(); J, st, i, cur = [], [], 0, None
    while i < len(t):
        k = t[i]
        if k in ("ROOT", "JOINT"): J.append(dict(n=t[i + 1], p=next((x for x in reversed(st) if x is not None), -1))); cur = len(J) - 1; i += 2
        elif k == "End": cur = None; i += 2
        elif k == "{": st.append(cur); i += 1
        elif k == "}": st.pop(); i += 1
        elif k == "OFFSET":
            if cur is not None: J[cur]["o"] = np.array([float(x) for x in t[i + 1:i + 4]])
            i += 4
        elif k == "CHANNELS": n = int(t[i + 1]); J[cur]["c"] = t[i + 2:i + 2 + n]; i += 2 + n
        else: i += 1
    L = T[1].strip().split("\n"); dt = float(L[1].split()[-1]); D = np.array([[float(x) for x in l.split()] for l in L[2:] if l.strip()])
    c, W, P = 0, [], []
    for j in J:
        R = np.broadcast_to(np.eye(3), (len(D), 3, 3)); tr = np.broadcast_to(j["o"], (len(D), 3)).copy()
        for ch in j["c"]:
            v = D[:, c]; c += 1
            if "position" in ch: tr[:, "XYZ".index(ch[0])] = v
            else: R = R @ rot(ch[0], np.radians(v))
        if j["p"] < 0: W.append(R); P.append(tr)
        else: W.append(W[j["p"]] @ R); P.append(P[j["p"]] + np.einsum("fij,fj->fi", W[j["p"]], tr))
    at = {j["n"]: i for i, j in enumerate(J)}; ix = [at[CMU.get(b, b)] for b in BONES]
    W, P = np.array(W)[ix], np.array(P)[ix]
    return W[:, 1:], P[:, 1:], W[:, 0], P[:, 0], dt      # the first frame is the T-pose

class Gltf:
    def __init__(self, d):
        p = glob.glob(os.path.join(d, "**", "*.gltf"), recursive=True)[0]; self.j = json.load(open(p))
        self.b = open(os.path.join(os.path.dirname(p), self.j["buffers"][0]["uri"]), "rb").read()
        self.up = {c: i for i, n in enumerate(self.j["nodes"]) for c in n.get("children", [])}
        self.ix = [next(i for i, n in enumerate(self.j["nodes"]) if n.get("name") == UAL[b]) for b in BONES]
        W, P = self.pose("A_TPose", np.array([0.0])); self.rest = W[:, 0], P[:, 0]
    def acc(self, i):
        a = self.j["accessors"][i]; v = self.j["bufferViews"][a["bufferView"]]; n = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
        return np.frombuffer(self.b, "<f4", a["count"] * n, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, n)
    def length(self, nm):
        a = next(x for x in self.j["animations"] if x["name"] == nm); return max(self.acc(s["input"]).max() for s in a["samplers"])
    def pose(self, nm, ts):
        a = next(x for x in self.j["animations"] if x["name"] == nm); ch = {}
        for c in a["channels"]: ch[c["target"]["node"], c["target"]["path"]] = a["samplers"][c["sampler"]]
        def val(n, path, d):
            if (n, path) not in ch: return np.broadcast_to(np.array(self.j["nodes"][n].get(path, d), float), (len(ts), len(d)))
            s = ch[n, path]; t = self.acc(s["input"])[:, 0]; v = self.acc(s["output"]).astype(float)
            if path == "rotation":
                v = v.copy()
                for f in range(1, len(v)):
                    if v[f] @ v[f - 1] < 0: v[f] *= -1
            return np.stack([np.interp(ts, t, v[:, k]) for k in range(v.shape[1])], -1)
        memo = {}
        def world(n):
            if n not in memo:
                R, T, S = mat(val(n, "rotation", [0, 0, 0, 1])), val(n, "translation", [0, 0, 0]), val(n, "scale", [1, 1, 1])
                M = R * S[:, None, :]
                if n in self.up: PM, PT = world(self.up[n]); T = PT + np.einsum("fij,fj->fi", PM, T); M = PM @ M
                memo[n] = M, T
            return memo[n]
        W = np.array([world(i)[0] for i in self.ix]); W = W / np.linalg.norm(W, axis=-2, keepdims=True)
        return W, np.array([world(i)[1] for i in self.ix])

B = {b: i for i, b in enumerate(BONES)}
cmu_dir, ual_dir, out = sys.argv[1:4]
ual = Gltf(ual_dir); blob = b""; index = {}; only = sys.argv[4:]
for name, (src, t0, t1, o) in CUTS.items():
    if only and name not in only: continue
    if src[0].isdigit():
        W, P, Wr, Pr, dt = bvh(glob.glob(os.path.join(cmu_dir, "data", "*", src + ".bvh"))[0])
        floor = np.percentile(np.minimum(P[B["LeftToeBase"], :, 1], P[B["RightToeBase"], :, 1]), 4)
        a, b = int(t0 / dt), min(W.shape[1], int(t1 / dt)); W, P = W[:, a:b], P[:, a:b]
        q = smooth(np.moveaxis(quat(W), 0, 1), 9); W = np.moveaxis(mat(q), 1, 0); P = np.moveaxis(smooth(np.moveaxis(P, 0, 1), 9), 1, 0)
    else:
        dt = 1 / 60; T = ual.length(src); ts = np.arange(0, T + 1e-6, dt); W, P = ual.pose(src, ts); Wr, Pr = ual.rest; floor = Pr[B["LeftToeBase"], 1]
    hip = Pr[B["Hips"], 1] - Pr[B["LeftToeBase"], 1]
    D = W @ np.swapaxes(Wr, -1, -2)[:, None]
    for k, c in LIMB.items(): D[B[k]] = D[B[k]] @ between(IDEAL[k], Pr[B[c]] - Pr[B[k]])
    for s in ("Left", "Right"): D[B[s + "Hand"]] = D[B[s + "Hand"]] @ between(IDEAL[s + "ForeArm"], Pr[B[s + "Hand"]] - Pr[B[s + "ForeArm"]])
    H = P[B["Hips"]].copy(); rest_toe = Pr[B["LeftToeBase"], 1]; rest_ank = Pr[B["LeftFoot"], 1] - rest_toe
    low = np.minimum(np.minimum(P[B["LeftToeBase"], :, 1], P[B["RightToeBase"], :, 1]), np.minimum(P[B["LeftFoot"], :, 1], P[B["RightFoot"], :, 1]) - rest_ank) - floor
    N = D.shape[1]
    seam = None
    if "loop" in o:      # where the same step comes round again
        R = D[[B[x] for x in ("Hips", "Spine1", "LeftArm", "RightArm", "LeftForeArm", "RightForeArm", "LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot")]]
        yaw = np.arctan2(D[0][:, 0, 2], D[0][:, 2, 2]); R = rot("Y", -yaw)[None] @ R
        F = np.moveaxis(R, 0, 1).reshape(N, -1); V = np.gradient(F, axis=0) * 12; F = np.concatenate([F, V], 1)
        lo, hi = (int(x / dt) for x in o["loop"]); best = None
        for i in range(0, max(1, N - lo), 2):
            js = np.arange(i + lo, min(N, i + hi), 2)
            if len(js) == 0: continue
            e = np.abs(F[js] - F[i]).mean(1); k = int(e.argmin())
            if best is None or e[k] < best[0]: best = (e[k], i, js[k])
        seam, i, j = best; D, H, low = D[:, i:j + 1], H[i:j + 1], low[i:j + 1]; N = D.shape[1]
    move = H[-1] - H[0]; move[1] = 0
    face = np.arctan2(D[0][:, 0, 2], D[0][:, 2, 2])
    far = np.linalg.norm(move)
    if o["go"] in ("ahead", "back"): yaw = np.arctan2(move[0], move[2]) + (np.pi if o["go"] == "back" else 0)
    elif o["go"] == "lie":               # his head is behind him when he lies on his back: as TrojanPose lays him
        v = P[B["Hips"], a * 0] - P[B["Head"], 0]; yaw = np.arctan2(v[0], v[2])
    elif o["go"] == "reach":
        v = P[B["RightHand"]] - P[B["Hips"]] if src[0].isdigit() else 0; g = int(np.hypot(v[:, 0], v[:, 2]).argmax()); yaw = np.arctan2(v[g, 0], v[g, 2])
    else: yaw = face[:max(2, int(0.1 / dt))].mean() if "loop" not in o else np.arctan2(np.sin(face).mean(), np.cos(face).mean())
    off = np.degrees((face[0] - yaw + np.pi) % (2 * np.pi) - np.pi)
    D = rot("Y", -yaw) @ D
    side = rot("Y", -yaw) @ (H - H[0] - move * np.linspace(0, 1, N)[:, None]).T     # the sway beside the straight line he goes
    sway = side.T / hip
    if "loop" in o or o.get("whole"):    # the seam is closed over its last fifth
        q = np.moveaxis(quat(D), 0, 1); m = max(2, int(N * 0.2)); u = np.linspace(0, 1, m); u = (u * u * (3 - 2 * u))
        for f in range(m):
            g = N - m + f; a_ = q[g]; b_ = q[0] * np.where((q[0] * a_).sum(-1, keepdims=True) < 0, -1, 1); c = a_ * (1 - u[f]) + b_ * u[f]; q[g] = c / np.linalg.norm(c, axis=-1, keepdims=True)
            H[g, 1] = H[g, 1] * (1 - u[f]) + H[0, 1] * u[f]; low[g] = low[g] * (1 - u[f]) + low[0] * u[f]
        D = np.moveaxis(mat(q), 1, 0)
    if o.get("more"):
        q = np.moveaxis(quat(D @ np.swapaxes(D[:, :1], -1, -2)), 0, 1); q = q * np.where(q[..., 3:] < 0, -1, 1)
        g = np.arccos(q[..., 3].clip(-1, 1)); ax = q[..., :3] / np.maximum(np.linalg.norm(q[..., :3], axis=-1, keepdims=True), 1e-9); g = g * o["more"]
        for x in ("LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot"): g[:, B[x]] /= o["more"]
        q = np.concatenate([ax * np.sin(g)[..., None], np.cos(g)[..., None]], -1); D = np.moveaxis(mat(q), 1, 0) @ D[:, :1]
    if o.get("stride"):
        for x in ("LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot"):
            y = D[B[x]] @ np.array([0, -1.0, 0]); a_ = np.arctan2(y[:, 2], -y[:, 1]); d = (a_ - a_.mean()) * (o["stride"] - 1) * (1.0 if "Up" in x else 0.5 if "Foot" in x else 0.75)
            D[B[x]] = rot("X", -d) @ D[B[x]]
        far *= 1 + (o["stride"] - 1) * 0.85
    if o.get("whole") and far < 0.05 * hip:      # he runs on the spot: as far as the foot on the ground slides back
        z = np.stack([P[B[x], :N, 2] for x in ("LeftFoot", "RightFoot")]); y = np.stack([P[B[x], :N, 1] for x in ("LeftToeBase", "RightToeBase")])
        v = -np.gradient(z, axis=1) / dt; on = (y < y.min() + 0.035 * hip) & (v > 0); far = float(np.median(v[on])) * (N - 1) * dt if on.any() else 0.0
    if o.get("bow"):
        for k, s in (("Spine", 0.4), ("Spine1", 0.75), ("Spine2", 1.0), ("Neck", 1.2), ("Head", 0.9), *[(x + y, 1.0) for x in ("Left", "Right") for y in ("Shoulder", "Arm")],
                *[(x + y, 0.3) for x in ("Left", "Right") for y in ("ForeArm", "Hand")]):
            D[B[k]] = rot("X", np.radians(o["bow"] * s)) @ D[B[k]]
    fps = o.get("fps", 20); T = (N - 1) * dt * o.get("slow", 1.0); n = max(2, int(round(T * fps)) + 1); ix = np.linspace(0, N - 1, n)
    q = np.moveaxis(quat(D), 0, 1)
    for f in range(1, N): q[f] *= np.where((q[f] * q[f - 1]).sum(-1, keepdims=True) < 0, -1, 1)
    i0 = np.floor(ix).astype(int).clip(0, N - 2); u = (ix - i0)[:, None, None]; q = q[i0] * (1 - u) + q[i0 + 1] * u; q /= np.linalg.norm(q, axis=-1, keepdims=True)
    at = lambda v: np.interp(ix, np.arange(N), v)
    Y = np.stack([at(sway[:, 0]), at((H[:, 1] - floor) / hip), at(sway[:, 2]), at(low / hip)], 1)
    a8 = np.round(q * 32767).astype("<i2").tobytes(); b8 = Y.astype("<f4").tobytes()
    index[name] = {"at": len(blob), "frames": n, "long": round(float(T), 4), "loop": "loop" in o or bool(o.get("whole")), "far": round(float(far / hip), 4)}
    blob += a8 + b8
    print("%-13s %5.2f s %3d frames  goes %.2f hips  starts looking %4d deg off  hips %.2f..%.2f  low %.2f..%.2f%s" % (name, T, n, far / hip, off, Y[:, 1].min(), Y[:, 1].max(), Y[:, 3].min(), Y[:, 3].max(),
        "" if seam is None else "  seam %.3f" % seam))
os.makedirs(out, exist_ok=True)
open(os.path.join(out, "motion.bin"), "wb").write(blob); json.dump({"bones": BONES, "clips": index}, open(os.path.join(out, "motion.json"), "w"))
print(len(blob) // 1024, "KB")
