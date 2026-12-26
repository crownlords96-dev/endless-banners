# Binds a new body model to an already rigged character's skeleton and moves (no Mixamo).
# python3 -I tools/b3d_rig_from.py RIGGED.glb BODY.glb OUT.glb [yaw=-90] [height_k=1] [head_z=0] [fist=Left|Right|Left,Right] [fist_deg=62]
#   height_k  the new body's height against the rigged one's (a tall crest: more than 1)
#   head_z    metres: everything above it is the head and helmet, one rigid piece
#   fist      hands to shape closed in the body itself: Left:80,Right:55 (degrees per joint);
#             Left:80:arm also moves that hand onto the forearm bone. Prints HOLD = where the
#             closed hand holds, for placing the weapon
import bpy, sys, math, mathutils
src, body, out = sys.argv[1:4]
yaw = float(sys.argv[4]) if len(sys.argv) > 4 else -90.0
kh = float(sys.argv[5]) if len(sys.argv) > 5 else 1.0
head_z = float(sys.argv[6]) if len(sys.argv) > 6 else 0.0
fists = [x for x in (sys.argv[7] if len(sys.argv) > 7 else "").split(",") if x]   # Left, Right or both
fist_deg = float(sys.argv[8]) if len(sys.argv) > 8 else 62.0
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
old = [o for o in bpy.data.objects if o.type == 'MESH']
skinned = [o for o in old if any(m.type == 'ARMATURE' for m in o.modifiers)]
print('MESHES', [(o.name, len(o.data.vertices)) for o in old], [o.name for o in skinned])
def bounds(obs):
    vs = [o.matrix_world @ v.co for o in obs for v in o.data.vertices]
    return mathutils.Vector([min(v[i] for v in vs) for i in range(3)]), mathutils.Vector([max(v[i] for v in vs) for i in range(3)])
mn0, mx0 = bounds(skinned)
print("OLD", mn0, mx0, "arm scale", arm.scale[:], arm.rotation_euler[:])
# bone landmarks in world space (rest)
def head(n):
    for b in arm.data.bones:
        if b.name.split(":")[-1].replace("mixamorig", "").lstrip("_") == n or b.name.endswith(n):
            return arm.matrix_world @ b.head_local
    return None
for n in ["Hips", "Head", "LeftHand", "RightHand", "LeftFoot", "LeftShoulder", "LeftArm", "LeftForeArm"]:
    print("BONE", n, head(n))
acts = list(bpy.data.actions)
print("ACTIONS", [(a.name, tuple(a.frame_range)) for a in acts])
src_mesh = skinned[0]
for o in old:
    if o != src_mesh: bpy.data.objects.remove(o, do_unlink=True)
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=body)
new = [o for o in bpy.data.objects if o not in before]
meshes = [o for o in new if o.type == 'MESH']
for o in bpy.data.objects: o.select_set(o in meshes)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1: bpy.ops.object.join()
ob = bpy.context.view_layer.objects.active
bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
R = mathutils.Matrix.Rotation(math.radians(yaw), 4, 'Z')
ob.data.transform(R @ ob.matrix_world); ob.matrix_world = mathutils.Matrix()
mn, mx = bounds([ob])
s = (mx0.z - mn0.z) / (mx.z - mn.z) * kh
for v in ob.data.vertices:
    p = v.co
    v.co = mathutils.Vector(((p.x - (mn.x + mx.x) / 2) * s + (mn0.x + mx0.x) / 2, (p.y - (mn.y + mx.y) / 2) * s + (mn0.y + mx0.y) / 2, (p.z - mn.z) * s + mn0.z))
ob.data.update()
mn, mx = bounds([ob]); print("NEW", mn, mx, "scale", s)
for o in new:
    if o != ob: bpy.data.objects.remove(o, do_unlink=True)
ob.name = "Body"
# rest pose, no animation, while binding
if arm.animation_data:
    arm.animation_data.action = None
    for t in list(arm.animation_data.nla_tracks): arm.animation_data.nla_tracks.remove(t)
for pb in arm.pose.bones:
    pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.rotation_euler = (0, 0, 0); pb.scale = (1, 1, 1)
bpy.context.view_layer.update()
# the weights come from the rigged character's own skin (the nearest point of its
# surface): both bodies stand in the same pose at the same size. Blender's automatic
# weights tear a Tripo shell made of many loose pieces.
for o in bpy.data.objects: o.select_set(False)
ob.select_set(True); bpy.context.view_layer.objects.active = ob
dt = ob.modifiers.new('dt', 'DATA_TRANSFER')
dt.object = src_mesh
dt.use_vert_data = True
dt.data_types_verts = {'VGROUP_WEIGHTS'}
dt.vert_mapping = 'POLYINTERP_NEAREST'
dt.layers_vgroup_select_src = 'ALL'
dt.layers_vgroup_select_dst = 'NAME'
bpy.ops.object.datalayout_transfer(modifier='dt')
bpy.ops.object.modifier_apply(modifier='dt')
bpy.data.objects.remove(src_mesh, do_unlink=True)
arm.select_set(True); bpy.context.view_layer.objects.active = arm
bpy.ops.object.parent_set(type='ARMATURE')
arm.select_set(False); bpy.context.view_layer.objects.active = ob
bpy.ops.object.mode_set(mode='WEIGHT_PAINT')
bpy.ops.object.vertex_group_smooth(group_select_mode='ALL', factor=0.5, repeat=4)
bpy.ops.object.vertex_group_limit_total(group_select_mode='ALL', limit=4)
bpy.ops.object.vertex_group_normalize_all(lock_active=False)
bpy.ops.object.mode_set(mode='OBJECT')
def weights(v):
    return {e.group: e.weight for e in v.groups if e.weight > 0.0005}
def put(idx, w):
    for g in ob.vertex_groups:
        if g.index in w: g.add(idx, w[g.index], 'REPLACE')
        else: g.remove(idx)
# A closed hand, shaped into the body itself: for a hand that always holds something
# (an archer's bow hand) when the borrowed skeleton cannot bend its fingers. The part of
# the hand past the knuckles is rolled toward the palm in three joints; it stays on the
# Hand bone, so nothing can tear.
for spec in fists:
    part = spec.split(":")
    side = part[0]
    deg = float(part[1]) if len(part) > 1 and part[1] else fist_deg
    stiff = len(part) > 2 and part[2] == "arm"
    hand = [g for g in ob.vertex_groups if g.name.split(":")[-1] == side + "Hand"]
    hb = [b for b in arm.data.bones if b.name.split(":")[-1] == side + "Hand"]
    fb = [b for b in arm.data.bones if b.name.split(":")[-1] == side + "ForeArm"]
    if not hand or not hb or not fb:
        continue
    mw = ob.matrix_world
    inv = mw.inverted()
    wrist = arm.matrix_world @ hb[0].head_local
    axis = (wrist - arm.matrix_world @ fb[0].head_local).normalized()
    # the hand is measured back from its own fingertips: the borrowed wrist joint may sit
    # anywhere in the new forearm
    near = [v for v in ob.data.vertices if ((mw @ v.co) - wrist).length < 0.45 and ((mw @ v.co) - wrist).dot(axis) > -0.05
            and ((mw @ v.co).x > 0) == (wrist.x > 0)]
    tip = max(((mw @ v.co) - wrist).dot(axis) for v in near)
    size = 1.0 if kh <= 0 else (mx0.z - mn0.z) * kh / 1.8      # joints of a 1.8 m figure, scaled
    block = [v for v in near if ((mw @ v.co) - wrist).dot(axis) > tip - 0.10 * size]
    side_x = -1.0 if wrist.x > 0 else 1.0            # the palm of an A-pose hand looks at the body
    palm = mathutils.Vector((side_x, 0.0, 0.0))
    palm = (palm - axis * palm.dot(axis)).normalized()
    hinge = axis.cross(palm).normalized()
    mid = sum(((mw @ v.co) for v in block), mathutils.Vector()) / len(block)
    along = {v.index: ((mw @ v.co) - wrist).dot(axis) for v in block}
    # the outermost joint first: each later one then carries the bent part with it
    for back, k in ((0.026, 0.75), (0.052, 1.05), (0.088, 1.0)):
        cut = tip - back * size
        at = wrist + axis * cut
        at = at + palm * (mid - at).dot(palm) + hinge * (mid - at).dot(hinge)   # the joint line runs through the middle of the hand
        rot = mathutils.Matrix.Rotation(math.radians(deg * k), 4, hinge)
        for v in block:
            if along[v.index] > cut:
                v.co = inv @ (at + rot @ ((mw @ v.co) - at))
    # where the closed hand holds: the hollow between the bent fingers and the palm, in the
    # Hand bone's own space (what an attached weapon's "pos" is measured in, at this height)
    knuckle = wrist + axis * (tip - 0.088 * size)
    knuckle = knuckle + palm * (mid - knuckle).dot(palm) + hinge * (mid - knuckle).dot(hinge)
    hold = knuckle + palm * 0.03 * size - axis * 0.005
    bm = (arm.matrix_world @ hb[0].matrix_local).inverted()
    print("FIST", side, deg, "verts", len(block), "tip", round(tip, 3), "hold", [round(x, 3) for x in (bm @ hold)],
          "hinge", [round(x, 2) for x in (bm.to_3x3() @ hinge)], "palm", [round(x, 2) for x in (bm.to_3x3() @ palm)], "height", round((mx0.z - mn0.z) * kh, 3))
    if stiff:
        # "Left:80:arm": the borrowed Hand bone is not a hand (Attila's was rigged along his
        # bow), so the whole hand rides on the forearm instead
        fa = [g for g in ob.vertex_groups if g.name.split(":")[-1] == side + "ForeArm"][0]
        gone = [g.index for g in ob.vertex_groups if (side + "Hand") in g.name]
        n = 0
        for v in ob.data.vertices:
            w = weights(v)
            t = sum(x for g, x in w.items() if g in gone)
            if t > 0.0:
                w = {g: x for g, x in w.items() if g not in gone}
                w[fa.index] = w.get(fa.index, 0.0) + t
                put([v.index], w)
                n += 1
        print("STIFF", side, "hand verts moved to the forearm", n)
    gl = lambda v: [round(v.x, 4), round(v.y, 4), round(v.z, 4)]
    print("HOLD", side, "at", gl(hold), "hinge", gl(hinge), "axis", gl(axis), "palm", gl(palm))

# the head and helmet are one rigid piece: a face must not bend with the shoulders
if head_z > 0.0:
    hg = [g for g in ob.vertex_groups if g.name.split(":")[-1] == "Head"][0].index
    cx = sum(v.co.x for v in ob.data.vertices if v.co.z > head_z) / max(1, sum(1 for v in ob.data.vertices if v.co.z > head_z))
    for v in ob.data.vertices:
        t = min(1.0, max(0.0, (v.co.z - (head_z - 0.05)) / 0.05))
        if t <= 0.0 or (t < 1.0 and abs(v.co.x - cx) > 0.13):
            continue
        w = {g: x * (1.0 - t) for g, x in weights(v).items()}
        w[hg] = w.get(hg, 0.0) + t
        put([v.index], w)
# a Tripo shell repeats its vertices along the texture seams: the copies of one point
# must move as one, or the seams open
same = {}
for v in ob.data.vertices:
    same.setdefault((round(v.co.x, 4), round(v.co.y, 4), round(v.co.z, 4)), []).append(v.index)
for idx in same.values():
    if len(idx) < 2: continue
    acc = {}
    for i in idx:
        for g, x in weights(ob.data.vertices[i]).items(): acc[g] = acc.get(g, 0.0) + x
    tot = sum(acc.values()) or 1.0
    put(idx, {g: x / tot for g, x in acc.items()})
print("SEAMS welded groups", sum(1 for i in same.values() if len(i) > 1))
empty = sum(1 for v in ob.data.vertices if len(v.groups) == 0)
print("BOUND groups", len(ob.vertex_groups), "verts without weights", empty, "of", len(ob.data.vertices))
if empty:
    from mathutils import kdtree
    good = [v for v in ob.data.vertices if len(v.groups) > 0]
    kd = kdtree.KDTree(len(good))
    for i, v in enumerate(good): kd.insert(v.co, i)
    kd.balance()
    for v in ob.data.vertices:
        if len(v.groups) == 0:
            g = good[kd.find(v.co)[1]]
            for e in g.groups:
                ob.vertex_groups[e.group].add([v.index], e.weight, 'REPLACE')
if not arm.animation_data: arm.animation_data_create()
for a in acts:
    t = arm.animation_data.nla_tracks.new(); t.name = a.name
    st = t.strips.new(a.name, int(a.frame_range[0]), a); st.name = a.name
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_animations=True, export_animation_mode='NLA_TRACKS', export_yup=True, export_image_format='JPEG')
print("DONE")
