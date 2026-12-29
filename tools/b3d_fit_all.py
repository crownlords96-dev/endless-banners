# The "raw" numbers of Char3D attach for a body whose hands were closed by b3d_grip.py.
# Held things stand up along Z, their edge (or a bow's back) looks at -X, a shield's face at -Y.
# python3 -I tools/b3d_fit_all.py CHAR.glb height=2.3 hold=x,y,z  (HOLD Right; for a bow HOLD Left)
#   [weapon=W.glb size=1.1 grip=.2] [shield=S.glb ssize=1.0 off=.05]
#   [bow=B.glb size=1.3 grip=.5 clip=strike at=.56]
# grip = how far up the weapon the fist sits, 0 = its lower end. off = arm to the shield's back.
import bpy,sys,math
from mathutils import Vector,Matrix
o=dict(x.split('=',1) for x in sys.argv[2:]); H=float(o['height'])/1.8
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=sys.argv[1])
a=[x for x in bpy.data.objects if x.type=='ARMATURE'][0]
bn={b.name.split(':')[-1]:b for b in a.data.bones}; pb={p.name.split(':')[-1]:p for p in a.pose.bones}
R=lambda M:M.to_quaternion().to_matrix()
rest=lambda n:a.matrix_world@bn[n].matrix_local
now=lambda n:a.matrix_world@pb[n].matrix
def out(tag,B,X,Y,Z,at):
    e=(R(B).inverted()@Matrix((X,Y,Z)).transposed()).to_euler('ZXY')
    print(tag,'"pos":',[round(x,4) for x in B.inverted()@at],'"rot":',[round(math.degrees(x),1) for x in e])
def model(f):
    was=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f)
    n=[x for x in bpy.data.objects if x not in was]; V=[x.matrix_world@v.co for x in n if x.type=='MESH' for v in x.data.vertices]
    for x in n: bpy.data.objects.remove(x,do_unlink=True)
    lo=Vector([min(v[i] for v in V) for i in range(3)]); hi=Vector([max(v[i] for v in V) for i in range(3)])
    return V,(lo+hi)/2,hi-lo
def grip(f,size,g):   # from the fist's middle to the model's middle, in the model's Godot axes, on the 1.8 m body
    V,c,d=model(f); z=c.z-d.z/2+d.z*g; near=[v for v in V if abs(v.z-z)<d.z*.05]
    p=Vector(((min(v.x for v in near)+max(v.x for v in near))/2,(min(v.y for v in near)+max(v.y for v in near))/2,z))
    k=size/max(d)/H; q=(c-p)*k; print('GRIP',p,'middle',c,'dims',d); return Vector((q.x,q.z,-q.y))
def pose(clip,t):
    a.animation_data_create()
    for x in list(a.animation_data.nla_tracks): a.animation_data.nla_tracks.remove(x)
    g=bpy.data.actions[clip]; a.animation_data.action=g
    if g.slots: a.animation_data.action_slot=g.slots[0]
    f0,f1=g.frame_range; bpy.context.scene.frame_set(int(round(f0+(f1-f0)*t))); bpy.context.view_layer.update()
hold=Vector([float(x) for x in o['hold'].split(',')])
if 'weapon' in o:
    B=rest('RightHand'); arm=(rest('RightHand').translation-rest('RightForeArm').translation)
    Y=Vector((0,-1,0)); E=(arm-Y*arm.dot(Y)).normalized(); X=-E; Z=X.cross(Y)
    q=grip(o['weapon'],float(o['size']),float(o['grip'])); out('WEAPON',B,X,Y,Z,hold+X*q.x+Y*q.y+Z*q.z)
if 'shield' in o:
    V,c,d=model(o['shield']); pose('guard',.5); B=now('LeftForeArm'); w=now('LeftHand').translation; e=B.translation
    f=(w-e).normalized(); n=Vector((0,-1,0)); n=(n-f*n.dot(f)).normalized(); u=Vector((0,0,1)); u=(u-n*u.dot(n)).normalized()
    k=float(o['ssize'])/max(d)/H
    out('SHIELD',B,u.cross(n),u,n,e+(w-e)*.6+n*(float(o.get('off',.05))+d.y*k/2))
if 'bow' in o:
    hold=rest('LeftHand').inverted()@hold; pose(o.get('clip','strike'),float(o.get('at',.56)))
    B=now('LeftHand'); at=B@hold; sh=now('RightArm').translation; r=now('RightHand').translation
    F=Vector((at.x-sh.x,at.y-sh.y,0)).normalized(); Y=Vector((0,0,1)); X=-F; Z=X.cross(Y)
    q=grip(o['bow'],float(o['size']),float(o['grip'])); out('BOW',B,X,Y,Z,at+X*q.x+Y*q.y+Z*q.z)
    print('at',at,'shoulder',sh,'hand',r,'head',now('Head').translation,'elbow',now('RightForeArm').translation)
