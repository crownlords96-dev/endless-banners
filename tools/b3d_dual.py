# Two swords, no shield: rewrites the clips of a body that borrows the sword-and-shield moves.
# python3 -I tools/b3d_dual.py CHAR.glb OUT.glb pos=x,y,z rot=x,y,z [height=2.3 size=1.1]
#   pos / rot = the "raw" numbers of the RIGHT sword; prints the numbers of the left one.
# strike2 = strike seen in a mirror (the left sword cuts); idle, walk, run, heavy, skill1, hit,
# victory: the left arm does what the right one does, a little later; guard: both swords crossed
# in front of the chest. Works on the file itself, so mesh and pictures stay as they are.
import sys,json,struct
import numpy as np
o=dict(x.split('=',1) for x in sys.argv[3:]); v3=lambda s:np.array([float(x) for x in s.split(',')])
raw=open(sys.argv[1],'rb').read(); n=struct.unpack('<I',raw[12:16])[0]; J=json.loads(raw[20:20+n]); B=bytearray(raw[28+n:])
N=J['nodes']; nm=[x.get('name','').split(':')[-1] for x in N]; ix={k:i for i,k in enumerate(nm)}
par=[-1]*len(N)
for i,x in enumerate(N):
    for c in x.get('children',[]): par[c]=i
def acc(i):
    a=J['accessors'][i]; w={'SCALAR':1,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]; assert a['componentType']==5126
    v=J['bufferViews'][a['bufferView']]; assert v.get('byteStride',w*4)==w*4
    return np.frombuffer(B,'<f4',a['count']*w,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,w).astype(float)
def put(i,X):
    a=J['accessors'][i]; v=J['bufferViews'][a['bufferView']]; X=np.asarray(X,'<f4')
    if len(X)==a['count']:
        k=v.get('byteOffset',0)+a.get('byteOffset',0); B[k:k+X.nbytes]=X.tobytes(); return i
    while len(B)%4: B.append(0)
    J['bufferViews'].append({'buffer':0,'byteOffset':len(B),'byteLength':X.nbytes}); B.extend(X.tobytes())
    J['accessors'].append({'bufferView':len(J['bufferViews'])-1,'componentType':5126,'count':len(X),'type':a['type'],
        'min':[float(x) for x in X.min(0)],'max':[float(x) for x in X.max(0)]}); return len(J['accessors'])-1
def R(q):
    x,y,z,w=np.asarray(q)/np.linalg.norm(q)
    return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
def Q(m):
    K=np.array([[m[0,0]-m[1,1]-m[2,2],0,0,0],[m[0,1]+m[1,0],m[1,1]-m[0,0]-m[2,2],0,0],[m[0,2]+m[2,0],m[1,2]+m[2,1],m[2,2]-m[0,0]-m[1,1],0],
        [m[2,1]-m[1,2],m[0,2]-m[2,0],m[1,0]-m[0,1],m[0,0]+m[1,1]+m[2,2]]])
    w,V=np.linalg.eigh((K+np.tril(K,-1).T)/3); return V[:,-1]
def ortho(m): u,_,v=np.linalg.svd(m); return u@v
def mix(a,b,t):   # turns a towards b
    qa,qb=Q(a),Q(b); qb=qb if qa@qb>=0 else -qb; return R(qa*(1-t)+qb*t)
M=np.diag([-1.,1,1]); mir=lambda n:n.replace('Left','#').replace('Right','Left').replace('#','Right')
sk=J['skins'][0]; IBM=acc(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
rest={nm[j]:np.linalg.inv(IBM[k]) for k,j in enumerate(sk['joints'])}; rr={k:ortho(m[:3,:3]) for k,m in rest.items()}
bones=[]                                             # parents first
def walk(i):
    if nm[i] in rest: bones.append(nm[i])
    for c in N[i].get('children',[]): walk(c)
walk(ix['Hips']); up={b:(nm[par[ix[b]]] if nm[par[ix[b]]] in rest else None) for b in bones}
LEFT=['LeftShoulder','LeftArm','LeftForeArm','LeftHand']
off={b:(np.linalg.inv(rest[up[b]])@rest[b])[:3,3] if up[b] else None for b in bones}
class Clip:
    def __init__(s,name):
        s.a=[a for a in J['animations'] if a['name']==name][0]; s.ch={(nm[c['target']['node']],c['target']['path']):s.a['samplers'][c['sampler']] for c in s.a['channels']}
        s.t=acc(s.ch['Hips','rotation']['input'])[:,0]; s.F=[]
        qs={b:acc(s.ch[b,'rotation']['output']) for b in bones}; ts={b:acc(s.ch[b,'rotation']['input'])[:,0] for b in bones}
        s.hip=acc(s.ch['Hips','translation']['output'])
        for t in s.t:
            G={}
            for b in bones:
                k=min(np.searchsorted(ts[b],t-1e-4),len(ts[b])-1); q=R(qs[b][k]); G[b]=q if not up[b] else G[up[b]]@q
            s.F.append(G)
    # D = how far a bone has turned from the standing pose, in the body's own axes
    def D(s,i,b): return s.F[i][b]@rr[b].T
    def write(s,d=None):   # local turns back into the clip d (default: itself)
        d=d or s
        for b in bones:
            X=np.array([Q(G[b] if not up[b] else G[up[b]].T@G[b]) for G in s.F])
            for i in range(1,len(X)):
                if X[i]@X[i-1]<0: X[i]=-X[i]
            c=d.ch[b,'rotation']; c['input']=s.tin; c['output']=put(c['output'],X); c['interpolation']='LINEAR'
        c=d.ch['Hips','translation']; c['input']=s.tin; c['output']=put(c['output'],s.hip); c['interpolation']='LINEAR'
    @property
    def tin(s): return s.ch['Hips','rotation']['input']
def pos(s,i):
    P={'Hips':s.hip[i]}
    for b in bones[1:]: P[b]=P[up[b]]+s.F[i][up[b]]@off[b]
    return P
def left_arm(s,late,loop,open_=0):   # the left arm repeats the right one `late` seconds later
    k=int(round(late/(s.t[1]-s.t[0]))); n=len(s.t); src=[{b:g.copy() for b,g in G.items()} for G in s.F]
    for i in range(n):
        j=(i-k)%(n-1) if loop else max(0,i-k); C=src[j]['Spine2']@rr['Spine2'].T; T=src[i]['Spine2']@rr['Spine2'].T
        for b in LEFT:
            r=mir(b); s.F[i][b]=T@(M@(C.T@src[j][r]@rr[r].T)@M)@rr[b]
    if loop:
        for b in LEFT: s.F[-1][b]=s.F[0][b].copy()
# --- the swords
H=float(o.get('height',2.3))/1.8; half=float(o.get('size',1.1))/H/2; p=v3(o['pos']); e=np.radians(v3(o['rot']))
cx,cy,cz=np.cos(e); sx,sy,sz=np.sin(e)
PR=np.array([[cy,0,sy],[0,1,0],[-sy,0,cy]])@np.array([[1,0,0],[0,cx,-sx],[0,sx,cx]])@np.array([[cz,-sz,0],[sz,cz,0],[0,0,1]])
PL=rr['LeftHand'].T@M@rr['RightHand']@PR@M; pl=rr['LeftHand'].T@M@rr['RightHand']@p
y=np.degrees(np.arctan2(PL[0,2],PL[2,2])); x=np.degrees(np.arcsin(-PL[1,2])); z=np.degrees(np.arctan2(PL[1,0],PL[1,1]))
print('LEFT "bone": "LeftHand", "pos":',[round(float(a),4) for a in pl],'"rot":',[round(float(a),1) for a in (x,y,z)])
W={'RightHand':(PR,p),'LeftHand':(PL,pl)}
def sword(s,i,h,P=None):
    P=P or pos(s,i); A,q=W[h]; G=s.F[i][h]; m=P[h]+G@q; d=G@A[:,1]; return m-d*half,m+d*half
def seg(a,b,c,d,n=24):
    t=np.linspace(0,1,n)[:,None]; X=a+(b-a)*t; Y=c+(d-c)*t; return np.linalg.norm(X[:,None]-Y[None],axis=2).min()
# --- moves
def apart(s): return [seg(*sword(s,i,'RightHand',P),*sword(s,i,'LeftHand',P)) for i in range(len(s.t)) for P in [pos(s,i)]]
Z={}
# the left arm's delay is the one that keeps the swords furthest from each other
for name,lates,loop in [('idle',(.5,.3,.8),1),('idle2',(.4,.2,.8,1.2,1.8,2.5),1),('walk',None,1),('run',None,1),('heavy',(0,.04,.07,.1,.14,.18),0),
        ('skill1',(0,.05,.1,.15,.2,.27,.33,.4),0),('hit',(.03,),0),('hit2',(.03,),0),('victory',(0,.08,.15),0),('jump',(0,.05,.1),0)]:
    best=None
    for late in lates or (None,):
        s=Clip(name); left_arm(s,s.t[-1]/2 if late is None else late,loop); g=apart(s); k=(-sum(x<.04 for x in g),min(g))
        if best is None or k>best[0]: best=(k,late,s)
    print(name,'delay',best[1],best[0]); s=best[2]; s.write(); Z[name]=s
s=Clip('strike'); m=Clip('strike'); idle=Z['idle']
for i in range(len(s.t)):
    for b in bones: m.F[i][b]=M@s.D(i,mir(b))@M@rr[b]
m.hip=s.hip*np.array([-1,1,1]); m.write(Clip('strike2')); Z['strike2']=m
s=Clip('guard'); g0=[{b:x.copy() for b,x in G.items()} for G in s.F]
face=lambda v:v/np.linalg.norm(v)
def aim(a,b):   # the shortest turn from a to b
    a,b=face(a),face(b); v=np.cross(a,b); c=a@b; K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+K+K@K/(1+c)
c3=lambda k,d:v3(o.get(k,d))
for i in range(len(s.t)):
    for b in bones:      # the trunk looks straight ahead: halfway to its own mirror image
        if b in('Spine','Spine1','Spine2','Neck','Head','HeadTop_End','headfront'):
            d=g0[i][b]@rr[b].T; s.F[i][b]=mix(d,M@d@M,.5)@rr[b]
    T=s.F[i]['Spine2']@rr['Spine2'].T
    for b in ('LeftShoulder','RightShoulder'): s.F[i][b]=T@rr[b]
    P=pos(s,i); mid=(P['LeftArm']+P['RightArm'])/2
    for S,sg,zz in (('Right',-1,0.),('Left',1,float(o.get('gap','.07')))):
        w=c3('hand','.27,-.24,.38'); goal=mid+np.array([sg*w[0],w[1],w[2]+zz]); A=P[S+'Arm']
        l1=np.linalg.norm(off[S+'ForeArm']); l2=np.linalg.norm(off[S+'Hand']); v=goal-A; d=min(np.linalg.norm(v),(l1+l2)*.985); v=face(v); goal=A+v*d
        pole=c3('pole','.55,-1,.0')*np.array([sg,1,1]); pole=face(pole-v*(pole@v)); c=(l1*l1+d*d-l2*l2)/(2*l1*d); el=A+v*l1*c+pole*l1*np.sqrt(max(0,1-c*c))
        # the shortest turns from the standing pose, then the wrist lays the blade across
        D1=aim(T@(rest[S+'ForeArm'][:3,3]-rest[S+'Arm'][:3,3]),el-A)@T; s.F[i][S+'Arm']=D1@rr[S+'Arm']
        D2=aim(D1@(rest[S+'Hand'][:3,3]-rest[S+'ForeArm'][:3,3]),goal-el)@D1; s.F[i][S+'ForeArm']=D2@rr[S+'ForeArm']
        want=c3('blade','.68,1,.12')*np.array([-sg,1,1]); Gh=D2@rr[S+'Hand']
        s.F[i][S+'Hand']=aim(Gh@W[S+'Hand'][0][:,1],want)@Gh
    if i in (0,len(s.t)//2): print('guard',i,'wrist turn',[round(float(np.degrees(np.arccos((np.trace(s.F[i][q+'ForeArm'].T@s.F[i][q+'Hand']@rr[q+'Hand'].T@rr[q+'ForeArm'])-1)/2)))) for q in('Right','Left')])
for b in bones: s.F[-1][b]=s.F[0][b].copy()
s.write(); Z['guard']=s
# children of the hands and the hair-free head follow by themselves; now look for touching swords
for k,s in Z.items():
    g=[]; hd=[]; lo=[]
    for i in range(len(s.t)):
        P=pos(s,i); a=sword(s,i,'RightHand',P); b=sword(s,i,'LeftHand',P); g.append(seg(*a,*b)); lo.append(min(a[1][1],b[1][1],a[0][1],b[0][1]))
        ch=(P['Spine'],P['Neck']+np.array([0,.16,0])); hd.append(min(seg(a[0]+(a[1]-a[0])*.25,a[1],*ch),seg(b[0]+(b[1]-b[0])*.25,b[1],*ch)))
    print('%-8s swords apart %.2f (frames under .03: %d of %d)  sword to body middle %.2f  lowest end %.2f'%(k,min(g),sum(x<.03 for x in g),len(g),min(hd),min(lo)))
J['buffers'][0]['byteLength']=len(B)
while len(B)%4: B.append(0)
js=json.dumps(J,separators=(',',':')).encode(); js+=b' '*(-len(js)%4)
open(sys.argv[2],'wb').write(struct.pack('<4sII',b'glTF',2,28+len(js)+len(B))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(B),b'BIN\0')+bytes(B))
