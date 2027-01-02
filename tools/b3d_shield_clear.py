# Keeps a long weapon's shaft out of the shield: in the frames where the two would cross, the
# shield arm swings aside from the shoulder and comes back softly.
# python3 -I tools/b3d_shield_clear.py CHAR.glb OUT.glb height=2.3 wpos=x,y,z wrot=x,y,z size=2.1
#   spos=x,y,z srot=x,y,z ssize=1.0 [clips=strike,strike2,heavy,skill1] [thick=.1]
#   wpos / wrot, spos / srot = the "raw" numbers of the weapon and the shield (b3d_fit_all.py).
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'b3d_dual.py')).read().split('# --- the swords')[0])   # the GLB reader, Clip, pos
H=float(o['height'])/1.8
def held(p,r):
    e=np.radians(v3(r)); cx,cy,cz=np.cos(e); sx,sy,sz=np.sin(e)
    return np.array([[cy,0,sy],[0,1,0],[-sy,0,cy]])@np.array([[1,0,0],[0,cx,-sx],[0,sx,cx]])@np.array([[cz,-sz,0],[sz,cz,0],[0,0,1]]),v3(p)
WB,WP=held(o['wpos'],o['wrot']); SB,SP=held(o['spos'],o['srot'])
half=float(o['size'])/H/2; rad=float(o['ssize'])/H/2; th=float(o.get('thick','.1'))/H/2+.02
T=np.linspace(-1,1,60)[:,None]
ARM=['LeftArm']
for b in bones:
    if up[b] in ARM: ARM.append(b)
def turn(ax,a):
    K=np.array([[0,-ax[2],ax[1]],[ax[2],0,-ax[0]],[-ax[1],ax[0],0]]); return np.eye(3)+np.sin(a)*K+(1-np.cos(a))*K@K
def gap(P,G,D,E):   # metres (on the 1.8 m body) between shaft and shield: the arm turns by D, the forearm by E on top
    h=G['RightHand']; S=P['RightHand']+h@WP+T*half*(h@WB[:,1])
    B=E@D@G['LeftForeArm']; c=P['LeftArm']+D@(P['LeftForeArm']-P['LeftArm'])+B@SP; q=(S-c)@(B@SB)
    return np.maximum(np.linalg.norm(q[:,:2],axis=1)-rad,abs(q[:,2])-th).min()
I=np.eye(3)
WAYS=[(1,0),(0,1),(1,1),(1,-1),(.5,1),(.5,-1)]   # how much of the turn the shoulder and the elbow take
A=[np.array(a,float)/np.linalg.norm(a) for a in np.ndindex(3,3,3) for a in [np.array(a)-1] if any(a)]
W=np.radians(np.arange(0,76,4))
for name in o.get('clips','strike,strike2,heavy,skill1').split(','):
    s=Clip(name); n=len(s.t); P=[pos(s,i) for i in range(n)]; before=sum(gap(P[i],s.F[i],I,I)<0 for i in range(n))
    if not before: print(name,'clear'); continue
    dt=s.t[1]-s.t[0]; r=max(1,int(round(.1/dt))); best=None
    for ax,wy in [(x,y) for x in A for y in WAYS]:
        two=lambda w:(turn(ax,w*wy[0]),turn(ax,w*wy[1]))
        need=np.zeros(n)
        for i in range(n):
            if gap(P[i],s.F[i],I,I)<.01:
                need[i]=next((w for w in W if gap(P[i],s.F[i],*two(w))>.01),np.radians(90))
        e=np.array([need[max(0,i-r):i+r+1].max() for i in range(n)]); k=np.hanning(2*r+3)[1:-1]; k/=k.sum()
        e=np.convolve(np.pad(e,r,mode='edge'),k,'valid'); left=sum(gap(P[i],s.F[i],*two(e[i]))<0 for i in range(n))
        key=(left,(e.max()+e.mean()*2)*(wy[0]**2+wy[1]**2)**.5)
        if best is None or key<best[0]: best=(key,ax,e,wy)
    (left,_),ax,e,wy=best
    for i in range(n):
        D,E=turn(ax,e[i]*wy[0]),turn(ax,e[i]*wy[1])
        for b in ARM: s.F[i][b]=(D if b=='LeftArm' else E@D)@s.F[i][b]
    s.write(); print(name,'frames through the shield',before,'->',left,'of',n,'axis',ax.round(1),'shoulder / elbow',wy,'most',round(float(np.degrees(e.max()))),'deg')
J['buffers'][0]['byteLength']=len(B)
while len(B)%4: B.append(0)
js=json.dumps(J,separators=(',',':')).encode(); js+=b' '*(-len(js)%4)
open(sys.argv[2],'wb').write(struct.pack('<4sII',b'glTF',2,28+len(js)+len(B))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(B),b'BIN\0')+bytes(B))
