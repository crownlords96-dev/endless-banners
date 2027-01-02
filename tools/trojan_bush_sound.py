#!/usr/bin/env python3
"""A body going into a big bush of the Trojan Horse field, and moving inside it: leaves and a twig or two.
Made with numpy, three takes each.   python3 tools/trojan_bush_sound.py assets/sfx"""
import os, subprocess, sys, wave
import numpy as np
sr = 44100; g = np.random.default_rng(77); TAU = 2 * np.pi
def save(name, x, peak):
    x = x / np.abs(x).max() * peak; p = "/tmp/%s.wav" % name
    with wave.open(p, "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((x * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", p, "-c:a", "libvorbis", "-q:a", "3", os.path.join(sys.argv[1], name + ".ogg")], check=True)
def leaves(d, n, shape, lo=1500, hi=9000):
    """n small brushes of noise, each its own pitch, thick where `shape` is high."""
    x = np.zeros(int((d + .2) * sr))
    while n > 0:
        at = g.random()
        if g.random() > shape(at): continue
        n -= 1; m = int(g.uniform(.018, .075) * sr); t = np.arange(m) / m
        f = np.fft.rfftfreq(m, 1 / sr); c = np.exp(g.uniform(np.log(lo), np.log(hi)))
        y = np.fft.irfft(np.fft.rfft(g.normal(size=m)) * np.exp(-(np.log((f + 1) / c) / .42) ** 2), m); y /= y.std() + 1e-9
        i = int(at * d * sr); x[i:i + m] += y * np.sin(np.pi * t ** .6) ** 2 * g.uniform(.2, 1) * (2600 / c) ** .35
    return x
def twig(x, at, k):
    t = np.arange(int(.05 * sr)) / sr; f = g.uniform(900, 1900); i = int(at * sr)
    x[i:i + len(t)] += (np.sin(TAU * f * t) + .6 * np.sin(TAU * f * 2.3 * t)) * np.exp(-t * 130) * k
for v in (1, 2, 3):
    x = leaves(.75, 120, lambda a: np.sin(np.pi * a ** .55) ** 1.4)
    for _ in range(g.integers(1, 4)): twig(x, g.uniform(.05, .4), g.uniform(2, 4))
    save("tbush_%d" % v, x, .75)
    save("tleaves_%d" % v, leaves(.34, 34, lambda a: np.sin(np.pi * a)), .6)
