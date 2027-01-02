"""The ghoul of Ta'abbata's second ultimate, sculpted by numbers: no picture, no service, no cost.
pip install scikit-image fast-simplification; python3 tools/b3d_ghoul.py -> assets/3d/fx/ghoul_body.glb, ghoul_arm.glb
Metres, he looks along +Z, his feet are a column of sand at y 0. The arm is his left one (+X), its
shoulder at the origin. Vertex colour: R hollows, G eyes, B teeth and claws."""
import json, struct, sys, os
import numpy as np
from skimage.measure import marching_cubes
import fast_simplification as fs
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "3d", "fx")
rng = np.random.default_rng(7)

def grid(lo, hi, h):
    ax = [np.arange(a, b, h) for a, b in zip(lo, hi)]
    return np.stack(np.meshgrid(*ax, indexing="ij"), -1).astype(np.float32)
def smin(a, b, k): h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h)
def smax(a, b, k): return -smin(-a, -b, k)
def ball(p, c, r):
    r = np.broadcast_to(np.asarray(r, float), 3); q = (p - np.array(c)) / r; L = np.linalg.norm(q, axis=-1)
    return (L - 1) * r.min()
def cone(p, a, b, ra, rb):     # a capsule that changes its width
    a, b = np.array(a, float), np.array(b, float); d = b - a
    k = np.clip(((p - a) @ d) / (d @ d), 0, 1); return np.linalg.norm(p - a - k[..., None] * d, axis=-1) - (ra + (rb - ra) * k)
def wave(p, f, s):
    return sum(np.sin(p @ (rng.normal(size=3) * f) + rng.uniform(0, 6)) for _ in range(5)) * s / 5
def spikes(p, L):
    d = np.full(p.shape[:-1], 9.0, np.float32)
    for a, b, r in L: d = np.minimum(d, cone(p, a, b, r, 0.012))
    return d

def body(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]; m = p * np.array([1, 1, 1.0]); ax = np.abs(x); s = np.stack([ax, y, z], -1)
    # a whirl of sand he grows out of
    a = np.arctan2(z, x); k = np.clip(y / 2.7, 0, 1); rad = 1.9 * (1 - k) ** 1.6 + 0.72 + 0.13 * np.sin(a * 3 + y * 3.2) * (1.15 - k)
    d = np.maximum(np.hypot(x, z * 1.15) - rad, y - 2.9) * 0.75
    d = smin(d, ball(p, (0, 2.9, 0.1), (0.78, 0.9, 0.6)), 0.5)
    ribs = ball(p, (0, 3.95, 0.12), (1.28, 1.15, 0.88))
    ribs += 0.075 * np.clip(np.sin((y - 0.35 * ax) * 9.5), -0.3, 1) * np.clip(z * 1.6, 0, 1) * (y < 4.6)
    d = smin(d, ribs, 0.35)
    d = smin(d, ball(p, (0, 4.75, -0.42), (1.3, 0.72, 0.72)), 0.4)                  # the hunch
    d = smin(d, ball(s, (1.45, 4.72, 0.05), 0.56), 0.35)
    for i in range(5): d = smin(d, cone(p, (0, 3.2 + 0.47 * i, -0.72 - 0.1 * i), (0, 3.5 + 0.5 * i, -1.3 - 0.12 * i), 0.17, 0.02), 0.1)
    d = smin(d, cone(p, (0, 4.8, 0.3), (0, 5.25, 0.9), 0.5, 0.42), 0.25)             # neck, pushed forward
    # the head: a long skull, heavy brows, cheeks, a jaw that hangs open
    h = smin(ball(p, (0, 5.75, 1.05), (0.66, 0.72, 0.82)), ball(p, (0, 5.35, 1.45), (0.5, 0.45, 0.55)), 0.25)
    h = smin(h, cone(s, (0.12, 5.78, 1.84), (0.62, 6.02, 1.5), 0.13, 0.11), 0.1)
    h = smin(h, cone(s, (0.44, 5.42, 1.55), (0.6, 5.5, 1.1), 0.14, 0.12), 0.12)
    h = smax(h, -ball(s, (0.29, 5.62, 1.93), (0.21, 0.155, 0.3)), 0.05)
    h = smax(h, -ball(s, (0.07, 5.38, 2.05), (0.06, 0.12, 0.16)), 0.03)
    h = smin(h, cone(s, (0.58, 5.75, 0.9), (1.35, 6.15, 0.35), 0.17, 0.02), 0.08)    # ears
    for i, (ox, oz) in enumerate([(0, 1.0), (0.3, 0.8), (0.5, 0.45), (0, 0.5)]):        # torn hair, blown back
        h = smin(h, cone(s, (ox, 6.25 - 0.15 * ox, oz), (ox * 1.7, 6.75 - 0.3 * ox, oz - 0.95), 0.2, 0.02), 0.12)
    h = smax(h, -ball(p, (0, 4.98, 1.66), (0.38, 0.36, 0.5)), 0.05)
    j = smin(cone(s, (0.44, 5.1, 1.1), (0.3, 4.62, 1.6), 0.13, 0.12), cone(p, (-0.3, 4.62, 1.6), (0.3, 4.62, 1.6), 0.13, 0.13), 0.1)
    j = smin(j, cone(p, (0, 4.6, 1.72), (0, 4.36, 1.8), 0.13, 0.03), 0.08)
    d = smin(d, smin(h, j, 0.06), 0.12)
    teeth = spikes(s, [((0.1 + 0.1 * i, 5.2 - 0.012 * i, 1.92 - 0.1 * i), (0.1 + 0.095 * i, 4.94 + 0.03 * (i % 2) - (0.1 if i == 2 else 0), 1.9 - 0.1 * i), 0.055) for i in range(4)]
        + [((0.07 + 0.1 * i, 4.68, 1.7 - 0.05 * i), (0.07 + 0.1 * i, 4.92 + (0.07 if i == 2 else 0), 1.73 - 0.05 * i), 0.05) for i in range(3)])
    eyes = ball(s, (0.29, 5.61, 1.76), (0.15, 0.11, 0.13))
    return d + wave(p, 5, 0.035), eyes, teeth

def arm(p):
    E, W = np.array([1.05, -1.5, -0.1]), np.array([1.0, -3.0, 0.75])
    d = smin(ball(p, (0, 0, 0), 0.52), cone(p, (0, 0, 0), E, 0.4, 0.27), 0.25)
    d = smin(d, cone(p, E, W, 0.34, 0.2), 0.16); d = smin(d, cone(p, E + [0.05, 0.1, -0.1], E + [0.3, 0.55, -0.6], 0.17, 0.02), 0.1)
    palm = W + [0, -0.3, 0.16]; d = smin(d, ball(p, palm, (0.38, 0.36, 0.24)), 0.16)
    claws = []
    for i, dx in enumerate((-0.33, -0.11, 0.13, 0.36)):
        k = palm + [dx, -0.28, 0.08]; m = k + [dx * 0.55, -0.42, 0.24]; t = m + [dx * 0.1, -0.34, 0.02]; c = t + [0, -0.36, -0.2]
        d = smin(d, smin(cone(p, k, m, 0.125, 0.1), cone(p, m, t, 0.1, 0.085), 0.03), 0.09); claws.append((t, c, 0.085))
    k = palm + [-0.36, 0.05, 0.1]; m = k + [-0.3, -0.2, 0.3]; d = smin(d, cone(p, k, m, 0.13, 0.1), 0.1); claws.append((m, m + [0.02, -0.36, 0.1], 0.09))
    return d + wave(p, 5, 0.03), np.full(p.shape[:-1], 9.0), spikes(p, claws)

def make(name, fn, lo, hi, h, tris):
    p = grid(lo, hi, h); d, eyes, teeth = fn(p); full = np.minimum(np.minimum(d, eyes), teeth)
    v, t, _, _ = marching_cubes(full, 0.0, spacing=(h,) * 3); v = v + np.array(lo); t = t[:, ::-1]
    v, t = fs.simplify(v.astype(np.float32), t.astype(np.int32), target_count=tris, agg=3)
    n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); vol = np.einsum("ij,ij->i", v[t[:, 0]], n).sum()
    if vol < 0: t = t[:, ::-1]; n = -n
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
    def at(f, q): i = np.clip(np.round((q - np.array(lo)) / h).astype(int), 0, np.array(f.shape) - 1); return f[i[:, 0], i[:, 1], i[:, 2]]
    mid = v[t].mean(1)
    # hollows: how much of him is in front of a face
    ao = np.mean([at(full, mid + n * r) < r * 0.8 for r in (0.15, 0.3, 0.5)], 0)
    near = np.stack([at(d, mid), at(eyes, mid), at(teeth, mid)], 1).argmin(1)
    col = np.stack([ao, near == 1, near == 2, np.ones(len(t))], 1)
    P = v[t].reshape(-1, 3).astype("<f4"); N = np.repeat(n, 3, 0).astype("<f4"); C = np.repeat((col * 255).astype("u1"), 3, 0)
    blob = P.tobytes() + N.tobytes() + C.tobytes(); c = len(P)
    j = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": name}],
        "meshes": [{"primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "COLOR_0": 2}, "material": 0}]}], "materials": [{"name": "sand"}],
        "buffers": [{"byteLength": len(blob)}], "bufferViews": [{"buffer": 0, "byteOffset": 0, "byteLength": c * 12}, {"buffer": 0, "byteOffset": c * 12, "byteLength": c * 12}, {"buffer": 0, "byteOffset": c * 24, "byteLength": c * 4}],
        "accessors": [{"bufferView": 0, "componentType": 5126, "count": c, "type": "VEC3", "min": P.min(0).tolist(), "max": P.max(0).tolist()},
            {"bufferView": 1, "componentType": 5126, "count": c, "type": "VEC3"}, {"bufferView": 2, "componentType": 5121, "normalized": True, "count": c, "type": "VEC4"}]}
    js = json.dumps(j).encode(); js += b" " * (-len(js) % 4); blob += b"\0" * (-len(blob) % 4)
    open(f"{OUT}/{name}.glb", "wb").write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(blob)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + blob)
    print(name, len(t), "faces", os.path.getsize(f"{OUT}/{name}.glb") // 1024, "KB", P.min(0).round(2), P.max(0).round(2))
make("ghoul_body", body, (-2.9, -0.3, -2.9), (2.9, 7.2, 2.9), 0.045, 9000)
make("ghoul_arm", arm, (-1.0, -5.0, -1.2), (2.2, 0.9, 2.2), 0.045, 3200)
