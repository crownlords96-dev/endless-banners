# Closes the half-curled hands of a Meshy body (A-pose, 1.8 m, skeleton "mixamo") round a
# grip, in the mesh itself, before b3d_retarget.py. For open flat hands use b3d_fist.py.
# python3 -I tools/b3d_grip.py BODY_RIGGED.glb OUT.glb [k=1] [thumb=25] [test]
# k scales how far the fingers curl, thumb is in degrees, test adds a bar in each fist.
# Finds the hole between the thumb and the fingers by itself. Prints HOLD = the middle of
# each closed hand (b3d_fit_held.py needs it).
import bpy,sys,math
from mathutils import Vector
f,out=sys.argv[1:3]; opt=dict(a.split('=') for a in sys.argv[3:] if '=' in a); test='test' in sys.argv
KK=float(opt.get('k',1)); TH=float(opt.get('thumb',25))
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=f)
a=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]
ob=max([o for o in bpy.data.objects if o.type=='MESH'],key=lambda o:len(o.data.vertices))
mw=ob.matrix_world; inv=mw.inverted()
def ss(x): x=max(0,min(1,x)); return x*x*(3-2*x)
def rot(p,piv,deg):
    g=math.radians(deg); r=p-piv
    return piv+Vector((r.x*math.cos(g)-r.y*math.sin(g),r.x*math.sin(g)+r.y*math.cos(g)))
for side,sg in(('Right',-1),('Left',1)):
    b=[b for b in a.data.bones if b.name.split(':')[-1]==side+'Hand'][0]; h=a.matrix_world@b.head_local
    # front picture in mm from the wrist: x away from the body, y down
    P=lambda p:Vector((sg*(p.x-h.x)*1000,(h.z-p.z)*1000))
    W=lambda q,y:Vector((h.x+sg*q.x/1000,y,h.z-q.y/1000))
    V=[]
    for v in ob.data.vertices:
        p=mw@v.co
        if p.x*sg>.42 and (p-h).length<.32: 
            q=P(p)
            if q.y>40: V.append((v,q,p.y))
    # the kilt or a thigh may be near: keep what hangs together outward of the body
    low=max(q.y for _,q,_ in V)
    # the hole: the widest gap in x among bands, inside the hand's own width
    best=(0,0,0); y=120
    while y<low-15:
        xs=sorted(q.x for _,q,_ in V if abs(q.y-y)<9)
        for i in range(len(xs)-1):
            g=xs[i+1]-xs[i]
            if g>best[0]: best=(g,(xs[i]+xs[i+1])/2,y)
        y+=4
    gap,mx,my=best
    thumb=[i for i in V if i[1].x<mx and i[1].y>my-45]; tlow=max(q.y for _,q,_ in thumb)
    fing=[i for i in V if (i[1].x>mx if i[1].y<=tlow+4 else True) and i[1].y>low-130]
    fing=[i for i in fing if not any(i is t for t in thumb if t[1].y<=tlow and t[1].x<mx)]
    tip=max(fing,key=lambda i:i[1].y)[1]; kn=max((i for i in V if abs(i[1].y-(low-115))<16),key=lambda i:i[1].x)[1]
    ax=(tip-kn).normalized(); n=Vector((-ax.y,ax.x));  n=n if n.x<0 else -n
    L=max((q-kn).dot(ax) for _,q,_ in fing)
    print(side,'gap',round(gap),'at',round(mx),round(my),'thumb to',round(tlow),'tip',[round(c) for c in tip],'knuckle',[round(c) for c in kn],'L',round(L),len(fing),len(thumb))
    pts=[[v,q.copy(),y] for v,q,y in fing]; s0=[(q-kn).dot(ax) for _,q,_ in pts]
    for cut,deg in((.72*L,50),(.45*L,45),(.2*L,12)):
        near=[(p[1]-kn).dot(n) for p,s in zip(pts,s0) if abs(s-cut)<16]
        d=(min(near)+max(near))/2 if near else 0
        piv=kn+ax*cut+n*d
        for p,s in zip(pts,s0):
            k=ss((s-cut+9)/18)
            if k>0: p[1]=rot(p[1],piv,deg*KK*k)
    for v,q,y in pts: v.co=inv@W(q,y)
    base=Vector((min(q.x for _,q,_ in thumb)*.5+mx*.5,my-40))
    for v,q,y in thumb:
        k=ss((q.y-(my-40))/45); v.co=inv@W(rot(q,base,-TH*k),y)
    ys=[y for _,_,y in fing]
    hq=kn+ax*L*float(opt.get('along',.42))+n*float(opt.get('deep',62))
    hold=W(hq,(min(ys)+max(ys))/2)
    print('HOLD',side,tuple(round(x,4) for x in hold))
    if test: bpy.ops.mesh.primitive_cylinder_add(radius=.02,depth=.35,location=hold,rotation=(math.pi/2,0,0),vertices=12)
ob.data.update()
# Meshy's picture is 3 MB: the same size again as an ordinary JPEG
import tempfile,os
for i in list(bpy.data.images):
    if i.size[0]<8: continue
    t=os.path.join(tempfile.mkdtemp(),'c.jpg'); i.filepath_raw=t; i.file_format='JPEG'; i.save(quality=84); n=bpy.data.images.load(t); n.name='Image_0'; n.pack()
    for m in bpy.data.materials:
        for nd in (m.node_tree.nodes if m.node_tree else []):
            if nd.type=='TEX_IMAGE' and nd.image==i: nd.image=n
bpy.ops.export_scene.gltf(filepath=out,export_format='GLB',export_image_format='JPEG',export_jpeg_quality=90)
