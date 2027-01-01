# Self-made sounds for the Keeper's ghost horse: every sample is computed here.
# python3 tools/keeper_sound.py assets/sfx
import numpy as np, wave, subprocess, sys, os, tempfile
sr = 44100
rng = np.random.default_rng(97)
def env(n, a, r):
    e = np.ones(n); na = int(a * sr); nr = int(r * sr)
    e[:na] = np.linspace(0, 1, na); e[-nr:] = np.linspace(1, 0, nr); return e
def lp(x, k):     # one-pole low pass
    y = np.zeros_like(x); s = 0.0
    for i in range(len(x)):
        s += k * (x[i] - s); y[i] = s
    return y
def save(name, x):
    x = x / np.abs(x).max() * 0.8
    tmp = os.path.join(tempfile.gettempdir(), name + ".wav")
    w = wave.open(tmp, "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr)
    w.writeframes((x * 32767).astype(np.int16).tobytes()); w.close()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "3", os.path.join(sys.argv[1], name + ".ogg")], check=True)
# neigh: a voice that climbs, shakes harder and harder, and falls away, with breath in it
T = 1.5; n = int(T * sr); t = np.arange(n) / sr; u = t / T
f = 650 + 950 * np.sin(np.pi * np.clip(u * 1.5, 0, 1)) ** 1.2 - 380 * np.clip(u - 0.55, 0, 1) * 2
vib = 1 + (0.02 + 0.09 * u) * np.sin(2 * np.pi * (8 + 6 * u) * t)
ph = 2 * np.pi * np.cumsum(f * vib) / sr
v = sum(np.sin(ph * h) / h ** 1.1 for h in (1, 2, 3, 4, 5, 7))
flut = 0.6 + 0.4 * np.abs(np.sin(2 * np.pi * (9 + 8 * u) * t))
breath = lp(rng.normal(size=n), 0.25) * 0.5
save("keeper_neigh", (v * flut + breath * (0.3 + u)) * env(n, 0.06, 0.45))
# one hoof on hard ground: a short low knock with a click on top
n = int(0.11 * sr); t = np.arange(n) / sr
knock = np.sin(2 * np.pi * (150 * t - 350 * t * t)) * np.exp(-t * 38)
click = lp(rng.normal(size=n), 0.6) * np.exp(-t * 160) * 0.7
save("keeper_hoof", knock + click)
# both forehooves coming down: a heavy thud, a rumble after it
n = int(0.6 * sr); t = np.arange(n) / sr
thud = np.sin(2 * np.pi * (85 * t - 55 * t * t)) * np.exp(-t * 9)
rumble = lp(rng.normal(size=n), 0.03) * np.exp(-t * 6) * 3.0
crack = lp(rng.normal(size=n), 0.5) * np.exp(-t * 60) * 0.6
save("keeper_stomp", thud + rumble + crack)
# a snort: a burst of breath
n = int(0.38 * sr); t = np.arange(n) / sr
sn = lp(rng.normal(size=n), 0.35) * (0.6 + 0.4 * np.sin(2 * np.pi * 34 * t)) * env(n, 0.02, 0.25)
save("keeper_snort", sn)
