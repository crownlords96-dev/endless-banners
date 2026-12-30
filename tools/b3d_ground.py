# Puts a retargeted commander's soles on the ground. The game stands a commander on his
# lowest BONE; a Meshy body has 4-7 cm of foot under that bone, which sank into the sand.
# Every frame of every clip is lifted by the hips until the lowest point of his body is as
# high as the lowest point of the body the moves came from (never under the ground).
# python3 -I tools/b3d_ground.py MOVES.glb CHAR.glb OUT.glb      (after b3d_retarget.py)
import bpy, sys
import numpy as np
from mathutils import Vector
src, char, out = sys.argv[1:4]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; sc.render.fps = 30
def load(p):
    was = set(bpy.data.objects); wa = set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=p)
    new = [o for o in bpy.data.objects if o not in was]
    arm = [o for o in new if o.type == 'ARMATURE'][0]
    mesh = max([o for o in new if o.type == 'MESH' and o.find_armature() == arm], key=lambda o: len(o.data.vertices))
    acts = {a.name.split(".")[0]: a for a in bpy.data.actions if a not in wa}
    for o in new:
        if o not in (arm, mesh): bpy.data.objects.remove(o, do_unlink=True)
    for t in list(arm.animation_data.nla_tracks): arm.animation_data.nla_tracks.remove(t)
    zs = [(arm.matrix_world @ b.head_local).z for b in arm.data.bones]
    return arm, mesh, acts, min(zs), max(zs) - min(zs)
sa, sm, sacts, sz, sh = load(src)
ta, tm, tacts, tz, th = load(char)
def play(arm, act):
    arm.animation_data.action = act
    if act.slots: arm.animation_data.action_slot = act.slots[0]
def feet(mesh):   # the points that ride on the feet and shins; kilts and hands may dip lower
    g = {i.index: any(k in i.name for k in ("Foot", "Toe", "LeftLeg", "RightLeg")) for i in mesh.vertex_groups}
    return np.array([g.get(max(v.groups, key=lambda x: x.weight).group, False) if v.groups else False for v in mesh.data.vertices])
mask = {sm: feet(sm), tm: feet(tm)}
def low(mesh, lying):
    e = mesh.evaluated_get(bpy.context.evaluated_depsgraph_get())
    n = len(e.data.vertices); a = np.empty(n * 3, np.float32); e.data.vertices.foreach_get("co", a)
    m = np.array(e.matrix_world); a = a.reshape(-1, 3)
    z = a @ m[2, :3] + m[2, 3]
    return float(np.percentile(z, 3) if lying else z[mask[mesh]].min())   # a helmet spike may sink when he lies
hips = [p for p in ta.pose.bones if p.name.split(":")[-1].endswith("Hips")][0]
down = ((ta.matrix_world @ hips.bone.matrix_local).to_quaternion()).inverted() @ Vector((0, 0, 1)) / ta.matrix_world.to_scale().z
for name, act in tacts.items():
    ref = sacts[name]; play(ta, act); play(sa, ref)
    f0, f1 = (int(round(x)) for x in act.frame_range); r0 = int(round(ref.frame_range[0]))
    need = []; lie = name == 'death'
    for f in range(f0, f1 + 1):
        sc.frame_set(f - f0 + r0); want = max(0.0, (low(sm, lie) - sz) / sh) * th
        sc.frame_set(f); need.append(want - (low(tm, lie) - tz))
    n = np.array(need)
    # smooth it, but never let him under the ground again
    p = np.pad(n, 2, mode="edge"); s = np.convolve(p, np.ones(5) / 5, "valid")
    lift = np.maximum(s, n - 0.004)
    locs = []
    for f in range(f0, f1 + 1):
        sc.frame_set(f); locs.append(hips.location.copy())
    for i, f in enumerate(range(f0, f1 + 1)):
        hips.location = locs[i] + down * float(lift[i]); hips.keyframe_insert("location", frame=f)
    print("LIFT", name, "from", round(float(n.min()), 3), "to", round(float(n.max()), 3))
ta.animation_data.action = None
for a in sacts.values(): bpy.data.actions.remove(a)
bpy.data.objects.remove(sm, do_unlink=True); bpy.data.objects.remove(sa, do_unlink=True)
for name, act in tacts.items():
    act.name = name
    t = ta.animation_data.nla_tracks.new(); t.name = name
    st = t.strips.new(name, int(round(act.frame_range[0])), act); st.name = name
for o in bpy.data.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_animations=True, export_animation_mode='NLA_TRACKS',
    export_yup=True, export_image_format='AUTO')
print("DONE")
