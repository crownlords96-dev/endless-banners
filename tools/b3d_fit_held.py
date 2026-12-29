# python3 -I tools/b3d_fit_held.py CHARACTER.glb [shield distance from the arm, metres]
# Prints the "raw" numbers for char3d attach: mace in the right fist (rest pose), shield on the left forearm (guard pose)
import bpy,sys,math
from mathutils import Vector,Matrix
f=sys.argv[1]
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f)
a=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]
bn={b.name.split(':')[-1]:b for b in a.data.bones}
def euler(R):
    e=R.to_euler('ZXY'); return [round(math.degrees(x),1) for x in e]
def fit(B,X,Y,Z,at):
    Bi=B.inverted(); W=Matrix((X,Y,Z)).transposed()
    return [round(x,4) for x in Bi@at], euler(B.to_quaternion().to_matrix().inverted()@W)
B=a.matrix_world@bn['RightHand'].matrix_local
hold=Vector((-0.6878,-0.0993,0.7851)); L=.86   # HOLD of the right hand from b3d_fist.py; the weapon's length on the 1.8 m body
up=Vector((0,-1,0)); ex=Vector((1,0,0))
# the hand is .27 of the length up from the end
print('MACE',fit(B,ex,up,ex.cross(up),hold+up*L*(.5-.2)),'game size',L*2.3/1.8)
for act in bpy.data.actions:
    if act.name=='guard': g=act
a.animation_data_create(); 
for t in list(a.animation_data.nla_tracks): a.animation_data.nla_tracks.remove(t)
a.animation_data.action=g
if g.slots: a.animation_data.action_slot=g.slots[0]
f0,f1=g.frame_range; bpy.context.scene.frame_set(int((f0+f1)/2)); bpy.context.view_layer.update()
pb={p.name.split(':')[-1]:p for p in a.pose.bones}
B=a.matrix_world@pb['LeftForeArm'].matrix; w=a.matrix_world@pb['LeftHand'].head; e=a.matrix_world@pb['LeftForeArm'].head
d=(w-e).normalized(); print('GUARD forearm',e,w,'hip',a.matrix_world@pb['Hips'].head)
n=Vector((0,-1,0)); n=(n-d*n.dot(d)).normalized(); u=Vector((0,0,1)); u=(u-n*u.dot(n)).normalized()
print('normal',n,'up',u,'len',(w-e).length)
# model in Godot axes: face +Z, up +Y
r=B.to_quaternion().to_matrix().inverted()@n; q=(a.matrix_world@bn['LeftForeArm'].matrix_local).to_quaternion().to_matrix()@r
print('normal at rest (should point out/up, +x)',q)
off=float(sys.argv[2]) if len(sys.argv)>2 else .115
print('SHIELD',fit(B,u.cross(n),u,n,e+(w-e)*.6+n*off))
