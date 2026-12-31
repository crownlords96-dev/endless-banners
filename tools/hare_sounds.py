"""The three sounds of Lu Bu's horse, cut from Higgsfield takes (neigh.wav, gallop.wav,
sweep.wav in the folder given): python3 tools/hare_sounds.py FOLDER"""
import subprocess, sys
import numpy as np
SR = 44100
def load(n):
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", f"{sys.argv[1]}/{n}.wav", "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(r, np.float32).copy()
def part(a, t0, t1, fin=.004, out=.08):
    a = a[int(t0 * SR):int(t1 * SR)].copy()
    a[:int(fin * SR)] *= np.linspace(0, 1, int(fin * SR))
    a[-int(out * SR):] *= np.linspace(1, 0, int(out * SR)) ** 1.5
    return a
def save(n, a):
    a = a / np.abs(a).max() * .79
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", f"assets/sfx/{n}_1.ogg"], input=a.astype(np.float32).tobytes(), check=True)
save("hare_neigh", part(load("neigh"), .42, 1.72, .02, .2))
save("hare_sweep", part(load("sweep"), 1.33, 1.98, .02, .1))
# one good hoof beat, set to the horse's own gait (red_hare3d.gd: 2.7 strides a second)
g = load("gallop")
at = int(np.abs(g).argmax())
beat = part(g, at / SR - .012, at / SR + .12, .003, .09)
t = np.arange(int(.13 * SR)) / SR
beat = beat / np.abs(beat).max() + 1.0 * np.pad(np.sin(2 * np.pi * (52 * t + 1.6 * (1 - np.exp(-t * 40)))) * np.exp(-t * 26), (0, 0))[:len(beat)] if len(beat) <= len(t) else beat
n = int(SR / 2.7)
loop = np.zeros(n * 2)
for s in range(2):
    for ph, v, p in ((0, .8, 1.0), (.13, .7, 1.08), (.5, 1.0, .94), (.62, .85, 1.03)):
        b = np.interp(np.arange(0, len(beat), p), np.arange(len(beat)), beat) * v
        i = (np.arange(len(b)) + int((s + ph) * n)) % len(loop)
        np.add.at(loop, i, b)
save("hare_gallop", loop)
