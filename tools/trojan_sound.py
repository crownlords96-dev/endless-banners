#!/usr/bin/env python3
"""The Trojan Horse cart's own sounds, made with numpy (no samples): the rolling of the wheels (a
loop), three creaks of the wood, the war horn of a castle that sees the horse come, the check-point's bell.
  python3 tools/trojan_sound.py assets/sfx"""
import os, subprocess, sys, wave
import numpy as np
sr = 44100; g = np.random.default_rng(1184)
def lp(x, k):
    y = np.empty_like(x); a = 0.
    for i, v in enumerate(x): a += (v - a) * k; y[i] = a
    return y
def env(n, a, r):
    t = np.arange(n) / sr; return np.minimum(1, t / a) * np.minimum(1, (n / sr - t) / r).clip(0)
def save(name, x, peak=.8):
    x = x / np.abs(x).max() * peak; p = "/tmp/%s.wav" % name
    with wave.open(p, "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((x * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", p, "-c:a", "libvorbis", "-q:a", "3", os.path.join(sys.argv[1], name + ".ogg")], check=True)
def put(x, at, y):
    i = int(at * sr); j = (np.arange(len(y)) + i) % len(x); np.add.at(x, j, y)          # wraps, so the loop has no seam
def knock(f, d, n=.16):
    t = np.arange(int(n * sr)) / sr; return np.sin(TAU * f * t * (1 - t)) * np.exp(-t * d) + .25 * np.sin(TAU * f * 2.76 * t) * np.exp(-t * d * 2)
TAU = 2 * np.pi
# wheels on a stony road, 5.2 s: a low rumble and pebbles knocking on the rims at no fixed beat
n = int(5.2 * sr); m = n + sr; r = g.normal(size=m); lo = lp(lp(r, .018), .03); mid = lp(r, .2) - lp(r, .05)
k = np.linspace(0, 1, sr) ** .5
def seam(x): y = x[:n].copy(); y[:sr] = y[:sr] * k + x[n:] * k[::-1]; return y
t = np.arange(n) / sr; lo = seam(lo) * (1 + .35 * np.sin(TAU * t * 5 / 5.2)); mid = seam(mid)
x = lo / lo.std() * .16 + mid / mid.std() * .018 * (1 + np.sin(TAU * t * 7 / 5.2))
for _ in range(46): put(x, g.uniform(0, 5.2), knock(g.uniform(70, 190), g.uniform(26, 60)) * g.uniform(.1, .5))
save("trojan_wheels", x, .7)
# old wood: stick and slip. A train of tiny clicks whose pace bends, rung through the plank's own notes
for v, (a, b, d) in enumerate(((34, 78, .95), (70, 40, .7), (26, 96, 1.25)), 1):
    n = int(d * sr); x = np.zeros(n + sr // 2); at = 0.
    while at < d:
        u = at / d; i = int(at * sr); x[i] += (.5 + .5 * np.sin(np.pi * u)) * g.uniform(.6, 1); at += 1 / ((a + (b - a) * u) * g.uniform(.93, 1.07))
    y = np.zeros_like(x); t = np.arange(int(.09 * sr)) / sr
    for f, q, w in ((410, 60, 1), (760, 70, .7), (1240, 95, .45), (1900, 130, .2)):
        f *= g.uniform(.9, 1.1); y += np.convolve(x, np.sin(TAU * f * t) * np.exp(-t * q))[:len(x)] * w
    save("trojan_creak_%d" % v, y[:n + sr // 8] * env(n + sr // 8, .05, .2), .6)
# the horn on the wall: two long notes, a fifth apart, three horns not quite together
def horn(f, d):
    n = int(d * sr); t = np.arange(n) / sr; out = np.zeros(n)
    for k in range(3):
        ph = TAU * np.cumsum(f * (1 + .004 * (k - 1)) * (1 - .05 * np.exp(-t * 9)) * (1 + .004 * np.sin(TAU * 5.1 * t + k))) / sr; br = np.minimum(1, t / .16) * (.75 + .25 * np.minimum(1, t / (d * .6)))
        for h in range(1, 12): out += np.sin(ph * h + k) * br ** (1 + h * .35) / h ** 1.05
    return out * env(n, .07, .3)
x = np.zeros(int(3.6 * sr)); put(x, 0, horn(110, 1.15)); put(x, 1.1, horn(165, 1.9)); e = x.copy()
for s, q in ((.17, .3), (.31, .2), (.47, .12)): e[int(s * sr):] += x[:-int(s * sr)] * q
save("trojan_horn", lp(np.tanh(e / np.abs(e).max() * 1.6), .35), .85)
# the road is held: an iron bar drops, a bronze bell
n = int(1.6 * sr); t = np.arange(n) / sr; x = np.zeros(n); q = knock(88, 16, .5); x[:len(q)] += q * 1.2
for f, w, d in ((392, .5, 2.6), (1080, .3, 4), (1690, .16, 6), (2480, .08, 9)): x += np.sin(TAU * f * t) * np.exp(-t * d) * w * np.minimum(1, t / .004)
save("trojan_hold", x * env(n, .002, .3), .75)
# the last two minutes: big skin drums, two bars of eight, a low one on the beat and smaller hands between
def skin(f, d, hit=.35):
    t = np.arange(int(d * sr)) / sr; y = np.sin(TAU * np.cumsum(f * (1 + .9 * np.exp(-t * 34))) / sr) * np.exp(-t * 3.4 / d)
    y += .45 * np.sin(TAU * f * 1.59 * t) * np.exp(-t * 7 / d) + .2 * np.sin(TAU * f * 2.3 * t) * np.exp(-t * 11 / d)
    return y + lp(g.normal(size=len(t)), .25) * np.exp(-t * 60) * hit * 3
b = .30; n = int(16 * b * sr); x = np.zeros(n)
for i, w in enumerate((1, 0, 0, .5, .85, 0, .4, 0, 1, 0, .55, 0, .9, .35, .45, .5)):
    if w: put(x, i * b + g.uniform(0, .008), skin(54 * g.uniform(.985, 1.015), .95) * w)
for i, w in enumerate((0, .3, .5, 0, 0, .35, 0, .5, 0, .35, 0, .5, 0, 0, .55, .6)):
    if w: put(x, i * b + g.uniform(0, .01), skin(112 * g.uniform(.98, 1.03), .38, .5) * w * .6)
e = x + .22 * np.roll(x, int(.11 * sr)) + .12 * np.roll(x, int(.23 * sr))
save("trojan_drums", np.tanh(e / np.abs(e).max() * 1.5), .8)
