# Self-made sounds of the castle courtyard: every sample is computed here, nothing is taken from a library.
#   castle_amb   evening wind over the walls, fire bowls crackling, cloth banners flapping, a far night bird
#   castle_gate  a heavy wooden gate swings open: low creak of the hinges, then the leaves thud on the stone
# Run:  python3 tools/castle_sound.py assets/sfx
import numpy as np, wave, subprocess, sys
sr=44100
rng=np.random.default_rng(1996)
def loopnoise(n,lo,hi):
    f=np.fft.rfftfreq(n,1/sr); sp=(rng.normal(size=f.size)+1j*rng.normal(size=f.size))
    band=np.exp(-0.5*((np.log(np.maximum(f,1))-np.log((lo*hi)**0.5))/(np.log(hi/lo)/2.5))**2)
    x=np.fft.irfft(sp*band,n); return x/np.abs(x).max()
def save(name,x,peak=0.7):
    x=x/np.abs(x).max()*peak
    w=wave.open('/tmp/%s.wav'%name,'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr)
    w.writeframes((x*32767).astype(np.int16).tobytes()); w.close()
    subprocess.run(['ffmpeg','-y','-loglevel','error','-i','/tmp/%s.wav'%name,'-c:a','libvorbis','-q:a','2',sys.argv[1]+'/%s.ogg'%name],check=True)
# ---- the courtyard
T=16.0; n=int(sr*T); t=np.arange(n)/sr
def lfo(k,ph=0): return 0.5+0.5*np.sin(2*np.pi*k*t/T+ph)
wind=loopnoise(n,160,800)*(0.3+0.7*lfo(1))*0.8+loopnoise(n,600,2600)*0.25*lfo(3,1.3)**2
fire=loopnoise(n,300,1800)*(0.5+0.5*np.abs(loopnoise(n,4,18)))*0.32
crack=np.zeros(n)
for c in rng.uniform(0.05,T-0.1,150):
    d=t-c; m=(d>0)&(d<0.02)
    crack[m]+=rng.normal(size=m.sum())*np.exp(-d[m]*rng.uniform(250,600))*rng.uniform(0.15,0.7)
flap=np.zeros(n)
for c in rng.uniform(0.5,T-1.2,9):
    for j in range(int(rng.integers(2,4))):
        c2=c+j*rng.uniform(0.16,0.28); d=t-c2; m=(d>0)&(d<0.14)
        flap[m]+=rng.normal(size=m.sum())*np.sin(np.pi*d[m]/0.14)**2*rng.uniform(0.3,0.6)
k=np.exp(-np.arange(400)/60.0); flap=np.convolve(flap,k/k.sum(),'same')      # cloth is dull, not hissy
bird=np.zeros(n)
for c in (4.3,11.8):
    for j in range(2):
        d=t-(c+j*0.42); m=(d>0)&(d<0.3)
        bird[m]+=np.sin(2*np.pi*(1500-500*d[m]/0.3)*d[m])*np.sin(np.pi*d[m]/0.3)**2*0.5
save('castle_amb',wind+fire+0.5*crack+2.2*flap+0.1*bird)
# ---- the gate
T=2.4; n=int(sr*T); t=np.arange(n)/sr
f=70+25*np.sin(2*np.pi*1.3*t)+40*t                                 # the hinges groan and rise a little
ph=2*np.pi*np.cumsum(f)/sr
groan=(np.sign(np.sin(ph))*0.4+np.sin(ph*2.01)*0.3+np.sin(ph*3.98)*0.2)*np.abs(np.sin(2*np.pi*9*t))**0.6
groan*=np.clip(t/0.15,0,1)*np.clip((1.75-t)/0.3,0,1)
rub=loopnoise(n,900,3500)*0.25*np.clip(t/0.2,0,1)*np.clip((1.75-t)/0.3,0,1)*(0.5+0.5*np.abs(np.sin(2*np.pi*6*t)))
thud=np.zeros(n)
for c,a in ((1.78,1.0),(1.9,0.7)):
    d=t-c; m=d>0
    thud[m]+=a*(np.sin(2*np.pi*(62-20*d[m])*d[m])*np.exp(-d[m]*9)+0.5*rng.normal(size=m.sum())*np.exp(-d[m]*40))
save('castle_gate',0.55*groan+rub+1.3*thud,0.8)
# ---- the count: one beat of a big skin drum for each number (1, 2, 3)
T=0.7; n=int(sr*T); t=np.arange(n)/sr
skin=np.sin(2*np.pi*(88*t+38*(1-np.exp(-t*30))/30))*np.exp(-t*7)          # the pitch drops as the skin settles
over=np.sin(2*np.pi*176*t)*np.exp(-t*16)*0.35
stick=rng.normal(size=n)*np.exp(-t*90)*0.5
save('count_drum',skin+over+stick,0.85)
# ---- things break: a clay jar shatters, a wooden crate splinters
T=0.7; n=int(sr*T); t=np.arange(n)/sr
jar=np.zeros(n)
for c in np.concatenate(([0.0],rng.uniform(0.01,0.32,22))):
    d=t-c; m=d>0; f0=rng.uniform(1800,5200)
    jar[m]+=np.sin(2*np.pi*f0*d[m])*np.exp(-d[m]*rng.uniform(35,90))*rng.uniform(0.2,0.9)*(1.0 if c==0 else 0.5)
jar+=rng.normal(size=n)*np.exp(-t*45)*0.8+np.sin(2*np.pi*140*t)*np.exp(-t*25)*0.6
save('castle_jar',jar,0.8)
box=np.zeros(n)
for c in np.concatenate(([0.0],rng.uniform(0.01,0.25,9))):
    d=t-c; m=d>0
    box[m]+=rng.normal(size=m.sum())*np.exp(-d[m]*rng.uniform(40,110))*rng.uniform(0.3,1.0)
k=np.exp(-np.arange(120)/22.0); box=np.convolve(box,k/k.sum(),'same')
box+=np.sin(2*np.pi*(95-30*t)*t)*np.exp(-t*14)*0.9+np.sin(2*np.pi*310*t)*np.exp(-t*30)*0.3
save('castle_crate',box,0.85)
