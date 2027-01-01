# Self-made arena sound for the oasis: every sample is computed here, nothing is taken from a library.
import numpy as np, wave, subprocess, sys
sr=44100; T=16.0; n=int(sr*T); t=np.arange(n)/sr
rng=np.random.default_rng(96)
def loopnoise(lo,hi):
    # band-limited noise that loops seamlessly (built in the frequency domain)
    f=np.fft.rfftfreq(n,1/sr); sp=(rng.normal(size=f.size)+1j*rng.normal(size=f.size))
    band=np.exp(-0.5*((np.log(np.maximum(f,1))-np.log((lo*hi)**0.5))/(np.log(hi/lo)/2.5))**2)
    x=np.fft.irfft(sp*band,n); return x/np.abs(x).max()
def lfo(k,ph=0): return 0.5+0.5*np.sin(2*np.pi*k*t/T+ph)   # whole cycles in the loop
def save(name,x):
    x=x/np.abs(x).max()*0.7
    w=wave.open('/tmp/%s.wav'%name,'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr)
    w.writeframes((x*32767).astype(np.int16).tobytes()); w.close()
    subprocess.run(['ffmpeg','-y','-loglevel','error','-i','/tmp/%s.wav'%name,'-c:a','libvorbis','-q:a','2',sys.argv[1]+'/%s.ogg'%name],check=True)
# dark: a hollow wind over an empty place, a low drone, and breathy whispers that come and go
wind=loopnoise(180,900)*(0.35+0.65*lfo(2))+loopnoise(500,2200)*0.35*lfo(3,1.0)**2
drone=0.25*np.sin(2*np.pi*55*t)*(0.6+0.4*lfo(1))+0.12*np.sin(2*np.pi*82.5*t)*lfo(2,2.0)
wh=loopnoise(1800,5200)
env=np.zeros(n)
for c in rng.uniform(1,T-1.5,7):
    L=rng.uniform(0.5,1.1); m=(t>c)&(t<c+L)
    syl=np.abs(np.sin(2*np.pi*rng.uniform(3,5)*(t[m]-c)))**1.5   # syllable-like pulses
    env[m]+=np.sin(np.pi*(t[m]-c)/L)**2*syl
save('oasis_dark_amb',wind+drone+0.22*wh*env)
# lit: a soft breeze, running water, a few birds
breeze=loopnoise(250,1400)*(0.3+0.4*lfo(2,0.7))*0.5
water=loopnoise(900,6000)*(0.55+0.45*np.abs(loopnoise(3,14)))*0.55
drops=np.zeros(n)
for c in rng.uniform(0.2,T-0.3,60):
    f0=rng.uniform(900,2200); d=t-c; m=(d>0)&(d<0.09)
    drops[m]+=np.sin(2*np.pi*(f0+f0*4*d[m])*d[m])*np.exp(-d[m]*55)*rng.uniform(0.2,0.6)
birds=np.zeros(n)
for c in rng.uniform(0.5,T-2,6):
    f0=rng.uniform(2600,4200)
    for j in range(int(rng.integers(2,5))):
        d=t-(c+j*rng.uniform(0.13,0.2)); m=(d>0)&(d<0.1)
        birds[m]+=np.sin(2*np.pi*(f0+rng.uniform(-900,1400)*d[m]/0.1)*d[m])*np.sin(np.pi*d[m]/0.1)**2*0.5
save('oasis_lit_amb',breeze+water+0.5*drops+0.3*birds)
