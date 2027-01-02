# Closes the half-open hands of a body that already has its moves (Tripo + Mixamo skeleton,
# A-pose) into fists, in the mesh itself, and lets the finger bones rest. Made for Philip II.
# python3 -I tools/b3d_curl.py CHAR.glb OUT.glb tall=<height> ahead=<m> [dx=46 dy=84] [test]
# Prints ATTACH = "pos" (metres) and "rot" in char3d.gd for a spear whose middle is `ahead`
# metres in front of the right fist. dx, dy = the hole in the fist, mm from the knuckles and
# the finger tips; `test` puts a bar through both.
import bpy,sys,math,json,struct
import numpy as np
from mathutils import Vector,Matrix
f,out=sys.argv[1:3]; test='test' in sys.argv; opt=dict(x.split('=') for x in sys.argv[3:] if '=' in x)
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f)
a=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]
ob=max([o for o in bpy.data.objects if o.type=='MESH' and o.find_armature()==a],key=lambda o:len(o.data.vertices))
for o in list(bpy.data.objects):
    if o not in (a,ob): bpy.data.objects.remove(o,do_unlink=True)
mw=ob.matrix_world; inv=mw.inverted()
ss=lambda x:(lambda x:x*x*(3-2*x))(max(0,min(1,x)))
def rot(p,c,d):
    g=math.radians(d); r=p-c; return c+Vector((r.x*math.cos(g)-r.y*math.sin(g),r.x*math.sin(g)+r.y*math.cos(g)))
g={x.index:x.name for x in ob.vertex_groups}
for side,sg in(('Right',-1),('Left',1)):
    h=a.matrix_world@a.data.bones['mixamorig:%sHand'%side].head_local
    V=[]
    for v in ob.data.vertices:
        if sum(e.weight for e in v.groups if side+'Hand' in g[e.group])<.5: continue
        p=mw@v.co; V.append([v,Vector((sg*(p.x-h.x)*1000,(h.z-p.z)*1000)),p.y])
    low=max(q.y for _,q,_ in V); out_=max(q.x for _,q,_ in V)
    L=115.0; kn=Vector((out_-14,low-L))
    thumb=[i for i in V if i[1].x<out_-62 and i[1].y>low-130]
    tl=max((i[1].y for i in thumb),default=0)
    fing=[i for i in V if i[1].y>low-L-10 and i not in thumb]
    print(side,'low',round(low),'out',round(out_),'thumb',len(thumb),round(tl),'fing',len(fing))
    s0=[i[1].y-kn.y for i in fing]
    for cut,deg in((.66*L,62),(.33*L,66),(.02*L,30)):
        near=[i[1].x for i,s in zip(fing,s0) if abs(s-cut)<16]; c=Vector(((min(near)+max(near))/2,kn.y+cut))
        for i,s in zip(fing,s0):
            k=ss((s-cut+9)/18)
            if k>0: i[1]=rot(i[1],c,deg*k)
    for v,q,y in fing+thumb: v.co=inv@Vector((h.x+sg*q.x/1000,y,h.z-q.y/1000))
    fy=[y for v,q,y in fing]; my_=(min(fy)+max(fy))/2
    hole=Vector((out_-float(opt.get('dx',46)),low-float(opt.get('dy',84))))
    hw=Vector((h.x+sg*hole.x/1000,my_,h.z-hole.y/1000))
    if side=='Right':
        R=open(f,'rb').read(); n=struct.unpack('<I',R[12:16])[0]; J=json.loads(R[20:20+n]); B=R[28+n:]
        sk=J['skins'][0]; hi=[k for k,x in enumerate(sk['joints']) if J['nodes'][x]['name'].endswith('RightHand')][0]
        ac=J['accessors'][sk['inverseBindMatrices']]; bv=J['bufferViews'][ac['bufferView']]
        M=Matrix(np.frombuffer(B,'<f4',16,bv.get('byteOffset',0)+ac.get('byteOffset',0)+hi*64).reshape(4,4).T.tolist())
        pa=J['accessors'][[p for m in J['meshes'] for p in m['primitives']][0]['attributes']['POSITION']]; lo,hi_=pa['min'],pa['max']
        co=[mw@v.co for v in ob.data.vertices]; zmin,zmax=min(c.z for c in co),max(c.z for c in co); sc_=(hi_[1]-lo[1])/(zmax-zmin)
        xm=min(c.x for c in co); ym=max(c.y for c in co)
        gl=Vector((lo[0]+(hw.x-xm)*sc_, lo[1]+(hw.z-zmin)*sc_, lo[2]+(ym-hw.y)*sc_))
        k=M.to_scale().x; tall=float(opt['tall']); m2=tall/(hi_[1]-lo[1])/k       # bone units to metres
        Rm=M.to_3x3().normalized()
        fw=Rm@Vector((0,0,1)); up=Rm@Vector((0,1,0)); xx=fw.cross(up)
        pos=(M@gl)*m2+fw*float(opt['ahead'])
        # Godot YXZ euler of a basis with columns xx, fw, up
        b=Matrix((xx,fw,up)).transposed()
        ex=math.asin(-b[1][2]); ey=math.atan2(b[0][2],b[2][2]); ez=math.atan2(b[1][0],b[1][1])
        print('ATTACH "pos": [%.4f, %.4f, %.4f], "rot": [%.1f, %.1f, %.1f]'%(*pos,*(math.degrees(e) for e in (ex,ey,ez))))
    if test: bpy.ops.mesh.primitive_cylinder_add(radius=.014,depth=.5,location=hw,rotation=(math.pi/2,0,0),vertices=12)
ob.data.update()
# the fingers were moved by bones that carry the whole hand: they now stay as modelled
for act in bpy.data.actions:
    for ly in act.layers:
        for st in ly.strips:
            for cb in st.channelbags:
                for fc in list(cb.fcurves):
                    if 'HandIndex' in fc.data_path or 'HandThumb' in fc.data_path: cb.fcurves.remove(fc)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=out,export_format='GLB',export_animation_mode='NLA_TRACKS',export_image_format='JPEG',export_jpeg_quality=90)
