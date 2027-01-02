"""The armoured horseman of Cao Cao's ultimate, built from numbers like Lu Bu's horse (no picture,
no credits): the same horse body (tools/b3d_ult_horse.py) in black with a lamellar barding and a
tiger skin, and a masked rider with a long lance. One mesh, one skeleton, so a wedge of them is cheap.

    python3 tools/b3d_cavalry.py assets/3d/fx/cao_cao_ult_rider.glb

Bones of the rider: "torso", "helm", "armR" (the lance turns with it), "cape1", "cape2"."""
import pathlib
src = pathlib.Path(__file__).with_name("b3d_ult_horse.py").read_text()
exec(src[:src.index("# the coat: blood red")], globals())          # the horse's shape and the helpers
B["torso"] = ("chest", (0, 1.74, -.08))
B["helm"] = ("torso", (0, 2.3, -.04))
B["armR"] = ("torso", (-.3, 2.17, -.05))
B["cape1"] = ("torso", (0, 2.2, -.2))
B["cape2"] = ("cape1", (0, 1.9, -.42))
TORSO = ["chest", "torso"]

def part(mat, d, c, bones, ratio, low=None):
    v, f = cut(d) if low is None else cut2(d, low)
    parts.append((mat, v, f, np.tile(c, (len(v), 1)) if isinstance(c, tuple) else c(v), bones, ratio))

# ---- the horse: black coat, iron hooves
v, f = cut(bod)
c = mixc((.055, .05, .055), (.024, .022, .026), (v[:, 1] - 1.0) / .5)
c = np.where((v[:, 1] < .36)[:, None], mixc((.5, .47, .42), (.05, .045, .05), (v[:, 1] - .26) / .1), c)          # white socks
blaze = (np.abs(v[:, 0]) < .035 + .02 * np.sin(v[:, 1] * 17)) & (v[:, 2] > 1.15) & (v[:, 1] > 1.66)
c = np.where(blaze[:, None], np.array([.55, .52, .47]), c)
parts.append(("coat", v, f, c, None, .13))
h = None
for b, at in HOOF:
    e = hoof(G, at); h = e if h is None else np.minimum(h, e)
part("coat", h, (.05, .045, .045), [n for n, _ in HOOF], .12)

x, y, z = np.abs(G[..., 0]), G[..., 1], G[..., 2]
def shell(t, *region):
    d = np.maximum(bod - t, -(bod + .012))
    for r in region: d = np.maximum(d, r)
    return d
STEEL, GOLD, BLUE, RED = (.2, .225, .28), (.78, .46, .1), (.03, .07, .22), (.42, .02, .025)
TRUNK = ["body", "chest"]
# barding: the chest and flanks, the croup, the neck, the face
flank = np.maximum(np.maximum(.93 - y, np.maximum(z - 1.0, -.68 - z)), (z * .8 + y * .6) - 1.47)
croup = np.maximum(np.maximum(1.0 - y, z + .28), -(z + .97))
neck = np.maximum(np.maximum((z * .8 + y * .6) * -1 + 1.4, y * .8 - z * .6 - 1.12), np.maximum(y - 1.98, z - 1.02))
part("steel", shell(.055, flank), STEEL, TRUNK, .1)
part("steel", shell(.05, neck), STEEL, ["chest", "neck1", "neck2"], .1)
face = shell(.03, x - .075, 1.7 - y, y - 2.2, (1.15 - z) * .9 - (y - 1.98) * .9)
part("steel", face, STEEL, ["head"], .12)
part("steel", np.minimum(shell(.068, np.abs(y - .955) - .025, np.maximum(z - 1.0, -.68 - z)), shell(.062, np.abs(y * .8 - z * .6 - 1.1) - .018, np.maximum(1.45 - y, y - 1.97))), GOLD, ["body", "chest", "neck1", "neck2"], .1)
# a tiger's skin over the croup
def tiger(v):
    s = np.sin(v[:, 2] * 34 + 2.2 * np.sin(v[:, 1] * 9) + 1.5 * np.sign(v[:, 0]) * np.sin(v[:, 1] * 5))
    return np.where((s > .45)[:, None], np.array([.03, .02, .02]), mixc((.8, .66, .42), (.72, .3, .05), (v[:, 1] - 1.02) / .16))
part("coat", shell(.06, croup), tiger, TRUNK, .22)
# saddle with two horns, blue cloth under it
part("steel", smin(cone(G, (-.17, 1.64, -.3), (.17, 1.64, -.3), .06, .06), cone(G, (-.07, 1.64, .25), (.07, 1.64, .25), .055, .055), .02), GOLD, TRUNK, .12)
# mane and tail, black
def lock(pts, r, flat=.5):
    d = None
    for i in range(len(pts) - 1):
        rr = lambda q: r * (1.0 - q) ** .7 * (0.55 + 1.2 * min(q * 2.5, .4)) + .006
        a, b = np.array(pts[i], np.float32), np.array(pts[i + 1], np.float32)
        s = np.array([1 / flat, 1, 1], np.float32)
        e = cone(G * s, a * s, b * s, rr(i / (len(pts) - 1)), rr((i + 1) / (len(pts) - 1))) * flat
        d = e if d is None else smin(d, e, .02)
    return d
def curve(a, m, b, n=6):
    a, m, b = map(np.array, (a, m, b))
    return [(1 - t) ** 2 * a + 2 * t * (1 - t) * m + t * t * b for t in np.linspace(0, 1, n)]
m = None
for p in [(0, 1.62, .6), (0, 1.76, .66), (0, 1.9, .74), (0, 2.04, .84), (0, 2.16, .95)]:
    e = lock(curve(p, np.array(p) + [0, .14, -.1], np.array(p) + [0, .1, -.3]), .085, .55)
    m = e if m is None else np.minimum(m, e)
part("coat", m, (.02, .018, .02), ["neck1", "neck2", "head"], .1)
t = None
for sd, out, end in ((0, -1.34, .42), (-1, -1.28, .62), (1, -1.28, .56)):
    e = lock(curve((sd * .03, 1.47, -.84), (sd * .14, 1.5, out + .05), (sd * .2, end, out - .12), 8), .15, .75)
    t = e if t is None else np.minimum(t, e)
part("coat", t, (.02, .018, .02), ["tail1", "tail2", "tail3"], .1)

# ---- the rider, in a box of his own
lo2, S2 = np.array([-.62, .9, -.5]), .015
ax2 = [np.arange(lo2[i], h, S2) for i, h in enumerate((.62, 3.1, .5))]
P = np.stack(np.meshgrid(*ax2, indexing="ij"), -1).astype(np.float32)
def cut2(d, _):
    v, f, _, _ = measure.marching_cubes(d, 0.0, spacing=(S2,) * 3)
    return v + lo2, f[:, ::-1]
def melt(cs, k=.04):
    d = None
    for a, c, ra, rb in cs:
        e = cone(P, a, c, ra, rb); d = e if d is None else smin(d, e, k)
    return d
def both(cs): return [((s * a[0],) + a[1:], (s * c[0],) + c[1:], ra, rb) for s in (1, -1) for a, c, ra, rb in cs]
py, pz, px = P[..., 1], P[..., 2], P[..., 0]
DARK = (.07, .065, .08)
legs = both([((.14, 1.74, -.06), (.37, 1.52, .2), .115, .085), ((.37, 1.52, .2), (.385, 1.12, .07), .08, .058), ((.385, 1.07, .06), (.385, 1.03, .22), .06, .048)])
part("coat", melt(legs), DARK, ["chest"], .1, 1)
chest = melt([((-.06, 1.78, -.08), (-.07, 2.14, -.05), .165, .185), ((.06, 1.78, -.08), (.07, 2.14, -.05), .165, .185), ((0, 2.2, -.05), (0, 2.28, -.04), .17, .11)])
part("steel", chest, STEEL, TORSO, .12, 1)
skirt = melt(both([((.13, 1.76, -.06), (.34, 1.56, .12), .155, .125), ((.13, 1.74, -.14), (.28, 1.52, -.16), .14, .11)]))
part("steel", np.maximum(skirt, -melt(legs) - .0), STEEL, ["chest"], .1, 1)
belt = np.maximum(chest - .02, np.abs(py - 1.83) - .028)
mirror = np.maximum(np.hypot(px, py - 2.06) - .085, np.abs(chest - .004) - .014)
part("steel", np.minimum(belt, mirror), GOLD, TORSO, .12, 1)
part("steel", melt([((.28, 2.24, -.05), (.4, 2.05, -.05), .125, .1)]), STEEL, TORSO, .12, 1)
part("coat", melt([((.3, 2.17, -.05), (.43, 1.92, .0), .085, .07), ((.43, 1.92, .0), (.14, 1.88, .3), .068, .05), ((.13, 1.88, .31), (.11, 1.88, .34), .058, .052)]), DARK, TORSO, .12, 1)
part("steel", melt([((-.28, 2.24, -.05), (-.4, 2.05, -.05), .125, .1)]), STEEL, ["armR"], .12, 1)
part("coat", melt([((-.3, 2.17, -.05), (-.45, 1.92, -.16), .085, .07), ((-.45, 1.92, -.16), (-.42, 1.86, .1), .068, .052), ((-.42, 1.86, .12), (-.42, 1.86, .15), .062, .058)]), DARK, ["armR"], .12, 1)
# a helmet with a neck guard over an iron mask with two slits
skull = melt([((0, 2.47, -.03), (0, 2.5, -.03), .15, .145), ((0, 2.52, -.03), (0, 2.68, -.03), .12, .02)])
guard = np.maximum(np.maximum(cone(P, (0, 2.46, -.04), (0, 2.28, -.06), .155, .215), -cone(P, (0, 2.46, -.04), (0, 2.28, -.06), .13, .19)), np.maximum(2.25 - py, np.maximum(py - 2.47, pz - .04)))
part("steel", np.minimum(skull, guard), STEEL, ["helm"], .14, 1)
mask = melt([((0, 2.46, .0), (0, 2.36, .03), .125, .075), ((0, 2.43, .12), (0, 2.38, .13), .02, .024)], .03)
def mk(v):
    eye = (np.abs(v[:, 1] - 2.455 - np.abs(v[:, 0]) * .18) < .017) & (np.abs(np.abs(v[:, 0]) - .052) < .032) & (v[:, 2] > .05)
    return np.where(eye[:, None], np.array([.004, .004, .004]), np.array([.13, .13, .15]))
part("coat", mask, mk, ["helm"], .3, 1)
rim = np.maximum(skull - .016, np.abs(py - 2.475) - .018)
part("steel", np.minimum(rim, cone(P, (0, 2.68, -.03), (0, 2.74, -.03), .03, .018)), GOLD, ["helm"], .16, 1)
G = P
part("cloth", np.minimum(lock(curve((0, 2.73, -.03), (0, 3.0, -.06), (0, 2.78, -.36)), .1, .8), lock(curve((0, 2.73, -.03), (.04, 2.9, -.1), (.02, 2.6, -.32)), .08, .8)), RED, ["helm"], .12, 1)

# ---- by hand: the lance with its pennon, the cape
def tube(pts, n=7):
    v, f = [], []
    for zc, r in pts:
        for i in range(n):
            a = 2 * np.pi * i / n; v.append((LX + r * np.cos(a), LY + r * np.sin(a), zc))
    for j in range(len(pts) - 1):
        for i in range(n):
            a, b = j * n + i, j * n + (i + 1) % n
            f += [(a, b, b + n), (a, b + n, a + n)]
    return np.array(v), np.array(f)
LX, LY = -.42, 1.86
v, f = tube([(-1.1, .005), (-1.08, .024), (2.3, .02), (2.32, .002)])
parts.append(("coat", v, f, np.tile((.16, .05, .03), (len(v), 1)), ["armR"], 1))
v, f = tube([(2.14, .03), (2.3, .036), (2.32, .03)])
parts.append(("steel", v, f, np.tile(GOLD, (len(v), 1)), ["armR"], 1))
v, f = tube([(2.3, .026), (2.4, .03), (2.46, .07), (2.56, .066), (3.0, .003)], 4)
v[:, 0] = LX + (v[:, 0] - LX) * .32
parts.append(("steel", v, f, np.tile((.72, .78, .86), (len(v), 1)), ["armR"], 1))
def sheet(fn, nu, nv):
    v = np.array([fn(i / nu, j / nv) for j in range(nv + 1) for i in range(nu + 1)], float)
    f = []
    for j in range(nv):
        for i in range(nu):
            a = j * (nu + 1) + i; f += [(a, a + 1, a + nu + 2), (a, a + nu + 2, a + nu + 1)]
    return v, np.array(f)
v, f = sheet(lambda s, t: (LX, LY - .02 - s * .34 * (1 - .75 * t), 2.1 - t * .85 - s * .05), 2, 8)
parts.append(("cloth", v, f, np.tile(RED, (len(v), 1)), ["armR"], 1))
v, f = sheet(lambda s, t: ((s - .5) * (.46 + .5 * t), 2.27 - .62 * t ** 1.15 - .05 * abs(s - .5), -.2 - .5 * t + .09 * np.cos(s * 18) * t), 8, 8)
parts.append(("cloth", v, f, np.where((v[:, 1] < 1.69)[:, None], np.array(GOLD), np.array(BLUE)), ["cape1", "cape2"], 1))

def own_weights(v, only):
    """Rider and hand-made parts: by plain rule, not by the nearest horse cone."""
    if only == ["cape1", "cape2"]:
        t = np.clip((2.2 - v[:, 1]) / .5, 0, 1); return only, np.stack([1 - t, t], 1)
    if only == TORSO:
        t = np.clip((v[:, 1] - 1.7) / .14, 0, 1); return only, np.stack([1 - t, t], 1)
    if len(only) == 1:
        return only, np.ones((len(v), 1))
    return weights(v, only)

def uv(v, mat):
    """Where a plate lies: along the surface, in metres (bind pose, so nothing swims)."""
    rider = (v[:, 1] > 1.5) & (np.abs(v[:, 2]) < .45) & ((v[:, 1] > 1.95) | (np.abs(v[:, 0]) < .5) & (v[:, 1] > 1.62))
    u = np.where(rider, np.arctan2(v[:, 0], v[:, 2] + .06) * .2, v[:, 2] + np.where(v[:, 2] > 0, -1, 1) * np.abs(v[:, 0]))
    return np.stack([u, v[:, 1]], 1)

tail = src[src.index("# ---- Blender: meshes"):]
tail = tail.replace('RATIO = {"coat": .17, "gold": .2, "cloth": .12, "fire": .13, "saddle": .15, "hoof": .2}', "")
tail = tail.replace('("coat", "fire", "gold")', '("coat", "steel", "cloth")').replace("for name, v, f, c, only in parts", "for name, v, f, c, only, ratio in parts")
tail = tail.replace("weights(v, only)", "own_weights(v, only) if only else weights(v, [n for n in B if n not in ('torso', 'helm', 'armR', 'cape1', 'cape2')])")
tail = tail.replace("s = ob.modifiers.new", "if ratio == 1:\n        total += len(me.polygons); uvs(me); obs.append(ob); continue\n    s = ob.modifiers.new")
tail = tail.replace("d.ratio = RATIO[name]", "d.ratio = ratio * .42").replace("    total += len(me.polygons)\n    obs", "    print(name, len(me.polygons)); uvs(me)\n    total += len(me.polygons)\n    obs")
tail = tail.replace('"red_hare"', '"cavalry"')
def uvs(me):
    co = np.zeros(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    at = uv(np.stack([co[:, 0], co[:, 2], -co[:, 1]], 1), None)
    li = np.zeros(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", li)
    me.uv_layers.new(name="UV").data.foreach_set("uv", at[li].astype(np.float32).ravel())
exec(tail, globals())
