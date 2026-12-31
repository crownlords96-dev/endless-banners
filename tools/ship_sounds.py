#!/usr/bin/env python3
"""Sounds of Tariq's ship ultimate and of walking in its water, mixed from the game's own
recordings (assets/sfx/water, fire, boss_rocks, ult_boom...) and made noise. No service, no cost.
Run: python3 tools/ship_sounds.py   -> assets/sfx/<name>_<n>.ogg, then import in Godot."""
import subprocess, os
import numpy as np
from scipy.signal import butter, sosfilt, resample
R = 44100
D = os.path.join(os.path.dirname(__file__), "..", "assets", "sfx")
rng = np.random.default_rng(96)

def load(n):
    b = subprocess.run(["ffmpeg", "-v", "error", "-i", f"{D}/{n}.ogg", "-ac", "1", "-ar", str(R), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(b, np.float32).astype(float)
    return x / max(1e-6, abs(x).max())
def band(x, lo, hi):
    if lo: x = sosfilt(butter(2, lo, "hp", fs=R, output="sos"), x)
    if hi: x = sosfilt(butter(2, hi, "lp", fs=R, output="sos"), x)
    return x
def noise(t): return rng.standard_normal(int(t * R))
def pitch(x, k): return resample(x, int(len(x) / k))
def env(n, a, d, p=2.0):
    t = np.arange(n) / R
    return np.minimum(1, t / a) * np.maximum(0, 1 - np.maximum(0, t - a) / d) ** p
def put(out, x, at, g=1.0):
    i = int(at * R); m = min(len(x), len(out) - i)
    if m > 0: out[i:i + m] += x[:m] * g
def bubble(f, t=0.06):
    k = np.arange(int(t * R)) / R
    return np.sin(2 * np.pi * (f * k + f * 6.0 * k * k)) * np.exp(-k * 55)
def crack(f, t=0.12):
    # a plank: a click that rings at two wooden notes
    n = int(t * R); k = np.arange(n) / R
    return (np.sin(2 * np.pi * f * k) + 0.6 * np.sin(2 * np.pi * f * 2.76 * k)) * np.exp(-k * 45) + band(noise(t), 900, 6000) * np.exp(-k * 90) * 0.5
def save(name, x, peak=0.8):
    x = np.tanh(x / max(1e-6, np.percentile(abs(x), 99.8)) * 0.9)
    f = int(0.02 * R); x[-f:] *= np.linspace(1, 0, f)
    x = x / abs(x).max() * peak
    p = subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(R), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", f"{D}/{name}.ogg"], input=x.astype(np.float32).tobytes(), check=True)
    print(name, round(len(x) / R, 2), "s")

water, fire, rocks, boom = load("water_1"), load("fire_1"), load("boss_rocks_1"), load("ult_boom_1")
fire2, quake, heavy = load("fire_2"), load("quake_1"), load("hit_heavy_1")
def loud(x, t):      # the start of the loudest stretch, t seconds long
    e = np.convolve(x * x, np.ones(int(t * R)), "valid"); return int(e.argmax())

# a step in shin-deep water: the foot goes in, the water closes over it, drops fall back
for i in range(3):
    out = np.zeros(int(0.46 * R))
    s = loud(water, 0.4); cut = water[max(0, s + int(i * 0.17 * R)):][:int(0.6 * R)]
    cut = pitch(cut, 1.35 + 0.18 * i)[:len(out)]
    put(out, cut * env(len(cut), 0.008, 0.36), 0, 0.8)
    b = band(noise(0.3), 500, 4200); put(out, b * env(len(b), 0.004, 0.16, 2.5), 0, 0.42)
    lo = band(noise(0.2), 90, 420); put(out, lo * env(len(lo), 0.003, 0.11), 0, 1.0)
    for j in range(5): put(out, bubble(rng.uniform(420, 1100)), 0.05 + rng.uniform(0, 0.22), rng.uniform(0.1, 0.28))
    save(f"water_step_{i+1}", out)
# a body or a jump landing in it
for i in range(2):
    out = np.zeros(int(1.0 * R))
    put(out, pitch(water, 0.92 + 0.16 * i)[loud(pitch(water, 0.92 + 0.16 * i), 0.7):][:int(0.95 * R)] * 1.0, 0, 0.8)
    out *= env(len(out), 0.006, 0.95, 1.4)
    b = band(noise(0.7), 300, 5200); put(out, b * env(len(b), 0.006, 0.55, 2.2), 0, 0.6)
    lo = band(noise(0.35), 50, 260); put(out, lo * env(len(lo), 0.004, 0.25), 0, 1.6)
    for j in range(12): put(out, bubble(rng.uniform(350, 1300)), 0.15 + rng.uniform(0, 0.6), rng.uniform(0.08, 0.22))
    save(f"water_splash_{i+1}", out)
# the sea runs in, the sea runs out
n = int(2.7 * R); t = np.arange(n) / R
sw = np.interp(t, [0, 0.9, 1.5, 2.7], [0, 1, 0.75, 0])
out = band(noise(2.7), 60, 700) * sw * 1.1 + band(noise(2.7), 900, 5200) * sw ** 2 * (0.3 + 0.16 * np.sin(2 * np.pi * 2.3 * t))
put(out, pitch(water, 0.6)[: int(2.6 * R)], 0.25, 0.7 * out.std() / water.std())
save("sea_in_1", out)
sw = np.interp(t, [0, 0.12, 1.4, 2.7], [0, 0.9, 0.5, 0])
out = band(noise(2.7), 200, 2400) * sw * (0.6 + 0.3 * np.sin(2 * np.pi * 5 * t))
for j in range(34): put(out, bubble(rng.uniform(220, 900), 0.09), rng.uniform(0.2, 2.2), rng.uniform(0.3, 0.9) * out.std() * 3)
save("sea_out_1", out)
# her timbers: stick and slip, a groan of rope and oak
for i in range(2):
    T = 1.5; n = int(T * R); x = np.zeros(n); p = 0.05
    while p < T - 0.1:
        k = p / T; f = 34 + 46 * np.sin(np.pi * k) + 12 * i
        x[int(p * R)] = rng.uniform(0.6, 1.0) * np.sin(np.pi * k) ** 0.7; p += 1 / f * rng.uniform(0.86, 1.16)
    k = np.arange(int(0.05 * R)) / R
    ring = sum(g * np.sin(2 * np.pi * f * k) * np.exp(-k * d) for f, g, d in [(310 + 40 * i, 1, 70), (640, 0.7, 90), (1130 + 90 * i, 0.45, 130), (2050, 0.2, 190)])
    out = np.convolve(x, ring)[:n] + band(noise(T), 60, 240) * 0.05
    save(f"ship_creak_{i+1}", out, 0.62)
# the blow: hull on sand, planks breaking, water thrown up
out = np.zeros(int(2.4 * R))
put(out, boom[loud(boom, 0.5) // 2:], 0, 0.8); put(out, pitch(heavy, 0.6), 0, 1.0); put(out, pitch(rocks, 1.1), 0.05, 0.5)
for j in range(22): put(out, crack(rng.uniform(170, 620)), abs(rng.normal(0, 0.28)), rng.uniform(0.3, 0.9))
b = band(noise(2.0), 300, 4800); put(out, b * env(len(b), 0.05, 1.7, 2.4), 0.08, 0.35)
put(out, pitch(water, 0.75), 0.2, 0.6)
save("ship_crash_1", out, 0.9)
# she catches fire, and burns on (this one loops)
out = np.zeros(int(1.3 * R)); b = band(noise(1.2), 80, 1500)
put(out, b * np.interp(np.arange(len(b)) / R, [0, 0.35, 1.2], [0, 1, 0]) ** 1.5, 0, 1.0); put(out, fire[loud(fire, 0.8):][:int(1.1 * R)], 0.1, 0.8)
save("fire_catch_1", out * env(len(out), 0.02, 1.27, 0.7))
T = 4.0; n = int((T + 0.5) * R); t = np.arange(n) / R
lull = 0.75 + 0.25 * band(noise(T + 0.5), 0, 3) / 0.012
out = band(noise(T + 0.5), 45, 380) * np.clip(lull, 0.4, 1.3) * 1.0 + band(noise(T + 0.5), 400, 2600) * 0.12
s1 = np.tile(fire2, 4)[:n]; out += band(s1, 200, 6000) * out.std() * 1.4
for j in range(95):
    q = int(rng.uniform(0.002, 0.012) * R); c = band(noise(q / R + 0.01), 1200, 9000); c *= np.exp(-np.arange(len(c)) / R * 420)
    put(out, c, rng.uniform(0, T + 0.4), rng.uniform(0.2, 1.4) * out.std() * 4)
for j in range(9): put(out, crack(rng.uniform(260, 700), 0.09), rng.uniform(0, T), rng.uniform(0.2, 0.5) * out.std() * 3)
f = int(0.5 * R); w = np.linspace(0, 1, f); loop = out[: int(T * R)].copy(); loop[:f] = loop[:f] * np.sqrt(w) + out[int(T * R):][:f] * np.sqrt(1 - w)
x = np.tanh(loop / np.percentile(abs(loop), 99.8)); x = x / abs(x).max() * 0.7
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(R), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", f"{D}/fire_burn_1.ogg"], input=x.astype(np.float32).tobytes(), check=True); print("fire_burn_1 loop", T)
# the wreck blows up: a deep blast, fire rolling up, planks and drops raining down
out = np.zeros(int(3.2 * R)); k = np.arange(int(1.4 * R)) / R
put(out, np.sin(2 * np.pi * (34 * k + 60 * (1 - np.exp(-k * 9)) / 9)) * np.exp(-k * 3.2), 0, 1.3)
b = band(noise(2.6), 40, 900); put(out, b * env(len(b), 0.004, 2.4, 2.6), 0, 1.5)
b = band(noise(0.6), 800, 9000); put(out, b * env(len(b), 0.002, 0.4, 3), 0, 0.5)
put(out, boom, 0, 0.7); put(out, pitch(fire, 0.7), 0.1, 0.7); put(out, rocks, 0.35, 0.35)
for j in range(26): put(out, crack(rng.uniform(200, 800)), rng.uniform(0.25, 2.3), rng.uniform(0.12, 0.45))
for j in range(16): put(out, bubble(rng.uniform(300, 900)), rng.uniform(0.9, 2.7), 0.2)
save("ship_blast_1", out, 0.92)
