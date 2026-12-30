# Puts one rigged character's moves on another body that came with its own skeleton and
# weights (Meshy through Higgsfield, skeleton "mixamo"). Unlike b3d_rig_from.py nothing is
# borrowed but the motion, so the body keeps its own proportions and its own skin weights.
# python3 -I tools/b3d_retarget.py MOVES.glb BODY_RIGGED.glb OUT.glb [clip,clip,...]
# Both stand in an A or T pose, face the same way and use Mixamo bone names.
import bpy, sys
from mathutils import Matrix, Quaternion, Vector
src_file, body_file, out = sys.argv[1:4]
only = sys.argv[4].split(",") if len(sys.argv) > 4 else []
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.fps = 30

def load(path):
    was = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in was]
    return [o for o in new if o.type == 'ARMATURE'][0], new

plain = lambda n: n.split(":")[-1].replace("mixamorig", "").lstrip("_")
sa, snew = load(src_file)
acts = [a for a in bpy.data.actions if not only or a.name in only]
ta, tnew = load(body_file)
body = max([o for o in tnew if o.type == 'MESH'], key=lambda o: len(o.data.vertices))
for o in snew + tnew:
    if o not in (sa, ta, body):
        bpy.data.objects.remove(o, do_unlink=True)
body.name = "Body"
ta.name = "Armature"
sb = {plain(b.name): b for b in sa.data.bones}
order = []            # parents first
def walk(b):
    order.append(b)
    for c in b.children: walk(c)
for b in ta.data.bones:
    if b.parent is None: walk(b)
sw, tw = sa.matrix_world.copy(), ta.matrix_world.copy()
srot, trot = sw.to_quaternion(), tw.to_quaternion()

# where a limb points at rest: the two bodies hold their arms and legs a little
# differently, and the moves are measured from the first one's rest pose
LIMB = {"LeftArm": "LeftForeArm", "LeftForeArm": "LeftHand", "RightArm": "RightForeArm", "RightForeArm": "RightHand",
    "LeftUpLeg": "LeftLeg", "LeftLeg": "LeftFoot", "RightUpLeg": "RightLeg", "RightLeg": "RightFoot"}
tb = {plain(b.name): b for b in ta.data.bones}
fix = {}
for a, b in LIMB.items():
    ds = (sw @ sb[b].head_local) - (sw @ sb[a].head_local)
    dt = (tw @ tb[b].head_local) - (tw @ tb[a].head_local)
    fix[a] = dt.rotation_difference(ds)
    print("REST", a, "off by", round(fix[a].angle * 57.3, 1), "degrees")
for side in ("Left", "Right"):
    fix[side + "Hand"] = fix[side + "ForeArm"]      # a hand goes with its forearm; feet stay flat
hip_k = (tw @ tb["Hips"].head_local).z / (sw @ sb["Hips"].head_local).z
print("HIPS", round(hip_k, 3), "MISSING", [plain(b.name) for b in order if plain(b.name) not in sb])
rest_t = {b.name: trot @ b.matrix_local.to_quaternion() for b in order}
rest_s = {n: srot @ b.matrix_local.to_quaternion() for n, b in sb.items()}

if sa.animation_data:
    for t in list(sa.animation_data.nla_tracks): sa.animation_data.nla_tracks.remove(t)
else:
    sa.animation_data_create()
ta.animation_data_create()
for pb in ta.pose.bones: pb.rotation_mode = 'QUATERNION'
made = []
for act in acts:
    sa.animation_data.action = act
    if hasattr(sa.animation_data, "action_slot") and act.slots:
        sa.animation_data.action_slot = act.slots[0]
    f0, f1 = (int(round(x)) for x in act.frame_range)
    name = act.name
    act.name = name + "_src"
    new = bpy.data.actions.new(name)
    ta.animation_data.action = new
    last = {}
    for f in range(f0, f1 + 1):
        sc.frame_set(f)
        world = {}
        for b in order:
            n = plain(b.name)
            pb = ta.pose.bones[b.name]
            up = world[b.parent.name] if b.parent else trot
            up_rest = rest_t[b.parent.name] if b.parent else trot
            still = up @ up_rest.inverted() @ rest_t[b.name]     # follows its parent
            if n in sb:
                now = srot @ sa.pose.bones[sb[n].name].matrix.to_quaternion()
                q = now @ rest_s[n].inverted() @ fix.get(n, Quaternion()) @ rest_t[b.name]
            else:
                q = still
            world[b.name] = q
            loc = still.inverted() @ q
            if b.name in last and loc.dot(last[b.name]) < 0.0: loc.negate()
            last[b.name] = loc.copy()
            pb.rotation_quaternion = loc
            pb.keyframe_insert("rotation_quaternion", frame=f)
            if n == "Hips":
                move = (sw @ sa.pose.bones[sb[n].name].head) - (sw @ sb[n].head_local)
                pb.location = rest_t[b.name].inverted() @ (move * hip_k) / tw.to_scale().x
                pb.keyframe_insert("location", frame=f)
    made.append((name, f0, new))
    print("CLIP", name, f0, f1)
ta.animation_data.action = None
for name, f0, a in made:
    t = ta.animation_data.nla_tracks.new(); t.name = name
    st = t.strips.new(name, f0, a); st.name = name
bpy.data.objects.remove(sa, do_unlink=True)
for a in list(bpy.data.actions):
    if a.name.endswith("_src"): bpy.data.actions.remove(a)
for o in bpy.data.objects: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_animations=True, export_animation_mode='NLA_TRACKS',
    export_yup=True, export_image_format='JPEG', export_jpeg_quality=88)
print("DONE")
