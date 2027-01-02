# Gives a borrowed "draw" clip a proper bow arm: straight at the target, the fist upright
# round the grip (the thumb side up), so the bow stands in the hand instead of through it.
# python3 -I tools/b3d_archer.py CHAR.glb OUT.glb [clip=draw] [x=-0.05] [up=0.03]
# x = the side of the arrow's line on the 1.8 m body (- = his right), up = above the shoulder.
# carry=1: in every other clip (and before and after the draw) the bow is carried beside the body,
# its upper end ahead of him, instead of across his belly.
# The other hand is brought to the string by the game (BowDraw3D, "pull").
import bpy, sys
from mathutils import Matrix, Vector
src, out = sys.argv[1:3]; o = dict(a.split("=") for a in sys.argv[3:])
clip, CARRY, X, UP = o.get("clip", "draw"), "carry" in o, float(o.get("x", -.05)), float(o.get("up", .03))
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.fps = 30
bpy.ops.import_scene.gltf(filepath=src)
arm = [q for q in bpy.data.objects if q.type == 'ARMATURE'][0]
for q in list(bpy.data.objects):
    if q.type == 'MESH' and q.find_armature() != arm: bpy.data.objects.remove(q, do_unlink=True)
pb = {p.name.split(":")[-1]: p for p in arm.pose.bones}
tracks = [t.name for t in arm.animation_data.nla_tracks]
for t in list(arm.animation_data.nla_tracks): arm.animation_data.nla_tracks.remove(t)
W = arm.matrix_world
R = lambda m: m.to_quaternion().to_matrix()
rest = lambda n: W @ pb[n].bone.matrix_local
def frame(d, s):
    d = d.normalized(); s = (s - d * s.dot(d)).normalized(); return Matrix((d, s, d.cross(s))).transposed()
ss = lambda x: (lambda x: x * x * (3 - 2 * x))(max(0.0, min(1.0, x)))
def use(name):
    act = bpy.data.actions[name]; arm.animation_data.action = act
    if act.slots: arm.animation_data.action_slot = act.slots[0]
    return [int(round(x)) for x in act.frame_range]
f0, f1 = use(clip)
d0 = rest("LeftHand").translation - rest("LeftForeArm").translation; thumb = Vector((0, -1, 0)); up = Vector((0, 0, 1))
def turn(n, rot, w):
    now = W @ pb[n].matrix; q = now.to_quaternion().slerp(rot.to_quaternion(), w)
    m = Matrix.Translation(now.translation) @ q.to_matrix().to_4x4()
    pb[n].matrix = W.inverted() @ m; bpy.context.view_layer.update()
def carry(w):
    # the fist's thumb side looks ahead of the body, a little up and out, whatever the arm does
    if not CARRY or w <= 0: return
    body = R(W @ pb["Hips"].matrix) @ R(rest("Hips")).inverted()
    ahead = body @ Vector((.25, -1, .4))
    for n, part in (("LeftForeArm", .5), ("LeftHand", 1.0)):
        now = R(W @ pb[n].matrix); base = R(rest(n))
        d = now @ base.inverted() @ d0
        turn(n, frame(d, ahead) @ frame(d0, thumb).inverted() @ base, w * part)
def write(keys):
    last = {}
    for f, k in keys:
        for n, q in k.items():
            if n in last and q.dot(last[n]) < 0: q.negate()
            last[n] = q; pb[n].rotation_quaternion = q; pb[n].keyframe_insert("rotation_quaternion", frame=f)
BOWARM = ("LeftArm", "LeftForeArm", "LeftHand")
keys = []
for f in range(f0, f1 + 1):
    sc.frame_set(f); t = (f - f0) / (f1 - f0); w = ss((t - .18) / .22) * (1 - ss((t - .74) / .24))
    carry(1 - w)
    a, b, c = [(W @ pb[n].matrix).translation for n in ("LeftArm", "LeftForeArm", "LeftHand")]
    l1, l2 = (b - a).length, (c - b).length
    dx = X - a.x; full = (l1 + l2) * .985; to = Vector((dx, -max(.1, full * full - dx * dx - UP * UP) ** .5, UP)); L = to.length; d = to / L
    al = (l1 * l1 - l2 * l2 + L * L) / (2 * L); h = max(0, l1 * l1 - al * al) ** .5
    pole = Vector((.6, 0, -1)); pole = (pole - d * pole.dot(d)).normalized(); e = a + d * al + pole * h; c2 = a + to
    turn("LeftArm", ((b - a).rotation_difference(e - a)).to_matrix() @ R(W @ pb["LeftArm"].matrix), w)
    turn("LeftForeArm", frame(c2 - e, up) @ frame(d0, thumb).inverted() @ R(rest("LeftForeArm")), w)
    turn("LeftHand", frame(Vector((0, -1, 0)), up) @ frame(d0, thumb).inverted() @ R(rest("LeftHand")), w)
    keys.append((f, {n: pb[n].rotation_quaternion.copy() for n in ("LeftArm", "LeftForeArm", "LeftHand")}))
write(keys)
sc.frame_set(int(f0 + (f1 - f0) * .55))
for n in ("LeftArm", "LeftHand", "RightArm", "Head"): print("AT", n, [round(x, 3) for x in (W @ pb[n].matrix).translation])
for name in [n for n in tracks if CARRY and n != clip]:
    g0, g1 = use(name); keys = []
    for f in range(g0, g1 + 1):
        sc.frame_set(f); carry(1.0); keys.append((f, {n: pb[n].rotation_quaternion.copy() for n in BOWARM}))
    write(keys)
arm.animation_data.action = None
for n in tracks:
    a = bpy.data.actions[n]; t = arm.animation_data.nla_tracks.new(); t.name = n
    st = t.strips.new(n, int(round(a.frame_range[0])), a); st.name = n
for q in bpy.data.objects: q.select_set(True)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_animations=True, export_animation_mode='NLA_TRACKS', export_yup=True, export_image_format='AUTO')
print("DONE")
