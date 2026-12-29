# Closes the open hands of a body made by Meshy (A-pose, 1.8 m, skeleton "mixamo") into
# fists, in the mesh itself, before the moves are put on it with b3d_retarget.py.
# python3 -I tools/b3d_fist.py BODY_RIGGED.glb OUT.glb [test]     test adds a bar in each fist
# Prints HOLD = the middle of each closed hand; b3d_fit_held.py needs the right one. The
# hand is read as a picture from the front, 420 points for .45 m; the numbers fit Baybars
# and another body in the same pose may need them moved a little.
import bpy,sys,math,numpy as np
from mathutils import Vector,Matrix
f,out=sys.argv[1:3]; test=len(sys.argv)>3
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=f)
a=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]
ob=max([o for o in bpy.data.objects if o.type=='MESH'],key=lambda o:len(o.data.vertices))
print('MESHXF',ob.matrix_world.to_scale(),ob.parent)
K=.45/420
mw=ob.matrix_world; inv=mw.inverted()
def ss(x): x=max(0,min(1,x)); return x*x*(3-2*x)
for side,sg in(('Right',-1),('Left',1)):
    b=[b for b in a.data.bones if b.name.split(':')[-1]==side+'Hand'][0]
    h=a.matrix_world@b.head_local;t=a.matrix_world@b.tail_local;c=h+(t-h)*.6
    # picture coordinates of the front view (left hand; the right one mirrored)
    P=lambda p:Vector((sg*(p.x-c.x)/K+210,(c.z-p.z)/K+210))
    def W(q,y): return Vector((c.x+sg*(q.x-210)*K,y,c.z-(q.y-210)*K))
    fing=[];th=[]
    for v in ob.data.vertices:
        p=mw@v.co
        if (p-c).length>.28 or p.x*sg<.45: continue
        q=P(p)
        if q.y>232 and q.x>185+(q.y-235)*.45: fing.append((v,q,p.y))
        elif q.y>205 and q.x<215 and q.x>120 and q.y<340: th.append((v,q,p.y))
    ys=[y for _,_,y in fing]; print(side,len(fing),len(th),'y',min(ys),max(ys),'qy',max(q.y for _,q,_ in fing))
    # outermost joint first; angles turn towards the palm (screen left)
    ax=Vector((.33,.944)); n=Vector((-.944,.33))     # along the fingers, towards the palm
    o=Vector((238,248))
    pts=[[v,q.copy(),y] for v,q,y in fing]
    L=max((q-o).dot(ax) for _,q,_ in pts); print('len',L)
    s0=[(q-o).dot(ax) for _,q,_ in pts]
    for cut,deg in((.74*L,70),(.45*L,72),(.16*L,58)):
        near=[(p[1]-o).dot(n) for p,s in zip(pts,s0) if abs(s-cut)<18]
        d=(min(near)+max(near))/2 if near else 0
        piv=o+ax*cut+n*d
        for p,s in zip(pts,s0):
            k=ss((s-cut+7)/14)
            if k<=0: continue
            r=p[1]-piv; g=math.radians(deg)*k   # screen y down: towards -x from down = clockwise
            p[1]=piv+Vector((r.x*math.cos(g)-r.y*math.sin(g),r.x*math.sin(g)+r.y*math.cos(g)))
    for v,q,y in pts: v.co=inv@W(q,y)
    TH=float(sys.argv[4]) if len(sys.argv)>4 else 14
    piv=Vector((180,212))
    for v,q,y in th:
        k=ss((q.y-215)/45); g=math.radians(TH)*k; r=q-piv
        q=piv+Vector((r.x*math.cos(g)-r.y*math.sin(g),r.x*math.sin(g)+r.y*math.cos(g)))
        v.co=inv@W(q,y)
    hold=W(Vector((201,276)),(min(ys)+max(ys))/2)
    print('HOLD',side,tuple(round(x,4) for x in hold))
    if test:
        bpy.ops.mesh.primitive_cylinder_add(radius=.027,depth=.35,location=hold,rotation=(math.pi/2,0,0),vertices=12)
ob.data.update()
bpy.ops.export_scene.gltf(filepath=out,export_format='GLB')
