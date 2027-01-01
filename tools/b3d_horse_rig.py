# Gives an unrigged horse model (Meshy, standing, about 1.9 units long, head at -Y in Blender)
# a small skeleton, so the game can move its legs, neck and tail (Ghost3D.Horse):
#   Body, Neck, Tail, and for each leg FL / FR / HL / HR an upper and a lower bone.
# The legs are found by where the model splits under its belly; weights are by position.
# python3 -I tools/b3d_horse_rig.py HORSE.glb OUT.glb
import bpy, sys
import numpy as np
from mathutils import Vector
src, out = sys.argv[-2:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
ob = [o for o in bpy.data.objects if o.type == 'MESH'][0]
bpy.context.view_layer.objects.active = ob
ob.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
V = np.array([v.co for v in ob.data.vertices])
zlo, zhi = V[:, 2].min(), V[:, 2].max()
H = zhi - zlo
low = V[V[:, 2] < zlo + 0.14 * H]                    # only legs are down here (the tail ends higher)
ymid = (low[:, 1].min() + low[:, 1].max()) / 2
front, hind = low[low[:, 1] < ymid], low[low[:, 1] >= ymid]
belly = zlo + 0.40 * H                               # the legs leave the body about here
knee = zlo + 0.21 * H
ss = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))
arm = bpy.data.armatures.new("HorseRig")
ao = bpy.data.objects.new("HorseRig", arm)
bpy.context.scene.collection.objects.link(ao)
bpy.context.view_layer.objects.active = ao
bpy.ops.object.mode_set(mode='EDIT')
def bone(name, head, tail, parent=None):
    b = arm.edit_bones.new(name); b.head = Vector(head); b.tail = Vector(tail)
    if parent: b.parent = arm.edit_bones[parent]
    return b
ycen = (V[:, 1].min() + V[:, 1].max()) / 2
bone("Body", (0, ycen, belly + 0.1 * H), (0, ycen, belly + 0.3 * H))
legs = {}
for tag, grp in (("F", front), ("H", hind)):
    yl = float(np.median(grp[:, 1]))
    for side, sg in (("L", 1), ("R", -1)):
        s = grp[grp[:, 0] * sg > 0]
        xl = float(np.median(s[:, 0]))
        top = belly + 0.08 * H
        n = tag + side
        bone(n + "Up", (xl, yl, top), (xl, yl, knee), "Body")
        bone(n + "Low", (xl, yl, knee), (xl, yl, zlo), n + "Up")
        legs[n] = (xl, yl, float(s[:, 1].min()) - 0.07, float(s[:, 1].max()) + 0.07)
fy1 = max(l[3] for n, l in legs.items() if n[0] == "F")      # behind the front legs
hy1 = max(l[3] for n, l in legs.items() if n[0] == "H")      # behind the hind legs: the tail
neck_y = min(l[2] for n, l in legs.items() if n[0] == "F") + 0.02
neck_z = belly + 0.22 * H
bone("Neck", (0, neck_y + 0.05, neck_z), (0, V[:, 1].min(), zhi - 0.1 * H), "Body")
tail_top = belly + 0.36 * H
bone("Tail", (0, hy1 - 0.02, tail_top), (0, hy1 + 0.1, belly - 0.1 * H), "Body")
bpy.ops.object.mode_set(mode='OBJECT')
W = {n: np.zeros(len(V)) for n in ["Body", "Neck", "Tail"] + [l + p for l in legs for p in ("Up", "Low")]}
x, y, z = V[:, 0], V[:, 1], V[:, 2]
# tail: behind the hind legs and under the top of the rump
tail = (y > hy1 - 0.02) & (z < tail_top + 0.03) & (np.abs(x) < 0.09)
W["Tail"] = np.where(tail, ss(tail_top + 0.03, tail_top - 0.15, z) * ss(hy1 - 0.04, hy1 + 0.02, y), 0)
# neck and head: ahead of the front legs and above the chest
W["Neck"] = ss(neck_y + 0.12, neck_y - 0.12, y) * ss(neck_z - 0.1, neck_z + 0.12, z) * (1 - W["Tail"])
for n, (xl, yl, y0, y1) in legs.items():
    mine = (x * (1 if n[1] == "L" else -1) > 0) & (y > y0) & (y < y1) & ~tail
    leg = np.where(mine, ss(belly + 0.1 * H, belly - 0.06 * H, z), 0)
    lowk = ss(knee + 0.05 * H, knee - 0.05 * H, z)
    W[n + "Low"] = leg * lowk
    W[n + "Up"] = leg * (1 - lowk)
rest = sum(W[k] for k in W if k != "Body")
W["Body"] = np.clip(1 - rest, 0, 1)
for k, w in W.items():
    g = ob.vertex_groups.new(name=k)
    for i in np.nonzero(w > 0.001)[0]:
        g.add([int(i)], float(w[i]), 'REPLACE')
m = ob.modifiers.new("Armature", 'ARMATURE'); m.object = ao
ob.parent = ao
ob.name = "Horse"
print("LEGS", {k: [round(a, 3) for a in v] for k, v in legs.items()}, "belly", round(belly, 3), "knee", round(knee, 3),
    "counts", {k: int((w > 0.5).sum()) for k, w in W.items()})
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_yup=True, export_animations=False)
print("DONE")
