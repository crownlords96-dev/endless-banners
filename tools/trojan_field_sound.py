#!/usr/bin/env python3
"""The Trojan Horse field's own sounds, made with numpy (no samples), three takes each: feet on grass, stone
and wood, two bodies running into each other, a body against the cart, arrows that miss, jars and planks that
break, barrels that knock; the loops of the field, the river and the fires; the map's parchment.
  python3 tools/trojan_field_sound.py assets/sfx"""
import os, subprocess, sys, wave
import numpy as np
sr = 44100; g = np.random.default_rng(1250); TAU = 2 * np.pi
def save(name, x, peak=.8, q="3"):
    x = np.asarray(x); x = x / np.abs(x).max() * peak; p = "/tmp/%s.wav" % name
    with wave.open(p, "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((x * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", p, "-c:a", "libvorbis", "-q:a", q, os.path.join(sys.argv[1], name + ".ogg")], check=True)
def band(n, lo, hi, soft=.35):
    """Noise between two pitches, its edges soft; it wraps, so a loop made of it has no seam."""
    f = np.fft.rfftfreq(n, 1 / sr) + 1e-6; o = np.log2(f)
    s = 1 / (1 + np.exp(-(o - np.log2(lo)) / soft * 3)) / (1 + np.exp((o - np.log2(hi)) / soft * 3))
    x = np.fft.irfft(np.fft.rfft(g.normal(size=n)) * s, n); return x / x.std()
def T(d): return np.arange(int(d * sr)) / sr
def hit(t, a, k): return np.minimum(1, t / a) * np.exp(-t * k)
def add(x, at, y, k=1.):
    i = int(at * sr); m = min(len(y), len(x) - i)
    if m > 0: x[i:i + m] += y[:m] * k
def wrap(x, at, y): np.add.at(x, (np.arange(len(y)) + int(at * sr)) % len(x), y)
def thud(f, k, d=.4, bend=.5):
    t = T(d); return np.sin(TAU * f * (t + bend * (1 - np.exp(-t * 30)) / 30)) * hit(t, .002, k)
def ring(fs, k, d=.5):
    t = T(d); return sum(np.sin(TAU * f * t + g.uniform(0, 6)) * np.exp(-t * k * (1 + i * .5)) / (1 + i * .6) for i, f in enumerate(fs)) * np.minimum(1, t / .0008)
def tail(x, d=.03): n = int(d * sr); x = x.copy(); x[-n:] *= np.linspace(1, 0, n); return x

for v in (1, 2, 3):
    u = lambda a, b: g.uniform(a, b)
    # grass: the heel, then blades brushed aside
    x = np.zeros(int(.3 * sr)); t = T(.28); add(x, 0, thud(u(62, 78), 42), .5)
    add(x, .004, band(len(t), 900, 5200) * hit(t, .018, u(20, 28)), .16); add(x, u(.05, .08), band(len(t), 2400, 8000) * hit(t, .012, 34), .08); save("tstep_grass_%d" % v, tail(x), .62)
    # stone: a hard sole, a grain of sand under it
    x = np.zeros(int(.26 * sr)); add(x, 0, thud(u(105, 135), 48), .6); t = T(.2); add(x, 0, band(len(t), 1300, 4200) * hit(t, .001, 90), .3)
    add(x, u(.03, .05), band(len(t), 3200, 9000) * hit(t, .006, 48), .07); save("tstep_stone_%d" % v, tail(x), .66)
    # wood: the plank answers
    f = u(150, 190); x = np.zeros(int(.34 * sr)); add(x, 0, ring((f, f * 1.62, f * 2.9, f * 4.3), u(20, 26), .32), .5); t = T(.1); add(x, 0, band(len(t), 700, 3000) * hit(t, .001, 70), .2); save("tstep_wood_%d" % v, tail(x), .7)
    # two bodies: flesh and leather low, bronze plates a blink later, a breath pushed out
    x = np.zeros(int(.62 * sr)); add(x, 0, thud(u(70, 88), 17, .5), 1.); t = T(.3); add(x, 0, band(len(t), 180, 1100) * hit(t, .003, 26), .42)
    for i in range(3): add(x, u(.008, .07), ring((u(900, 1500), u(2100, 2900), u(3600, 5200)), u(22, 34), .35), u(.1, .2))
    t = T(.34); add(x, .07, band(len(t), 480, 1500) * np.sin(np.pi * np.minimum(1, t / .3)) ** 2, .07); save("tbump_%d" % v, tail(x, .08), .85)
    # against the cart: the same body, and a big hollow box of cedar
    x = np.zeros(int(.7 * sr)); f = u(84, 100); add(x, 0, ring((f, f * 1.9, f * 3.1, f * 4.7), 13, .65), .9); t = T(.2); add(x, 0, band(len(t), 250, 1600) * hit(t, .002, 34), .32); save("tcart_%d" % v, tail(x, .1), .8)
    # an arrow that stays in wood: the knock, then the shaft shivers
    x = np.zeros(int(.5 * sr)); f = u(290, 360); add(x, 0, ring((f, f * 2.3, f * 3.7), 44, .2), .8); t = T(.42); q = u(38, 50)
    add(x, .004, np.sin(TAU * u(210, 250) * t) * (.55 + .45 * np.sin(TAU * q * t)) * np.exp(-t * 11), .3); save("tarrow_wood_%d" % v, tail(x), .72)
    # ...and in the ground
    x = np.zeros(int(.34 * sr)); add(x, 0, thud(u(120, 150), 38, .3), .6); t = T(.3); add(x, 0, band(len(t), 700, 4200) * hit(t, .002, 30), .24); save("tarrow_ground_%d" % v, tail(x), .62)
    # a clay jar: the crack, then shards that ring and roll out
    x = np.zeros(int(1.0 * sr)); t = T(.2); add(x, 0, band(len(t), 900, 6000) * hit(t, .0008, 40), .5); add(x, 0, thud(170, 26), .5)
    for i in range(17):
        at = .01 + .62 * g.random() ** 2.1; f = u(1200, 3900); add(x, at, ring((f, f * 1.47, f * 2.33), u(38, 70), .2), .4 * (1 - at) ** 1.6 * u(.4, 1))
    save("tpot_%d" % v, tail(x, .1), .8)
    # planks that give way
    x = np.zeros(int(.9 * sr)); add(x, 0, thud(95, 18), .7)
    for i in range(11):
        at = .36 * g.random() ** 1.7; f = u(240, 820); add(x, at, ring((f, f * 1.7, f * 2.8), u(30, 56), .2), u(.3, .7) * (1 - at)); t = T(.06); add(x, at, band(len(t), 1200, 5200) * hit(t, .0006, 80), .28)
    save("tplank_%d" % v, tail(x, .1), .8)
    # an empty barrel knocked
    x = np.zeros(int(.5 * sr)); f = u(118, 156); add(x, 0, ring((f, f * 1.52, f * 2.4, f * 3.6), 19, .46), .8); t = T(.06); add(x, 0, band(len(t), 500, 2200) * hit(t, .001, 60), .22); save("tbarrel_%d" % v, tail(x), .74)
# the parchment of the map
x = np.zeros(int(.55 * sr)); t = T(.5); e = np.zeros(len(t))
for i in range(26): e += np.exp(-((t - g.uniform(.01, .42)) / g.uniform(.004, .016)) ** 2) * g.uniform(.3, 1)
add(x, 0, band(len(t), 1500, 8500) * e, .4); add(x, 0, band(len(t), 300, 1200) * np.exp(-((t - .12) / .09) ** 2), .16); save("tmap", tail(x, .05), .5)
# a tap on bronze, for the buttons
x = np.zeros(int(.22 * sr)); add(x, 0, ring((690, 1730, 3120), 34, .2), .5); add(x, 0, thud(210, 60, .12), .5); save("ttap", tail(x), .55)

# --- loops: everything wraps
def slow(n, lo, hi, k):
    t = np.arange(n) / n; y = sum(np.sin(TAU * (i * t + g.random())) / i ** .6 for i in range(1, k)); y = (y - y.min()) / (y.max() - y.min()); return lo + (hi - lo) * y
# the open field: sea wind in two heights, the sea far off, gulls and a few crickets
n = int(24 * sr); x = band(n, 140, 620) * slow(n, .25, 1, 7) * .5 + band(n, 900, 2600) * slow(n, .05, .6, 9) ** 1.6 * .16 + band(n, 60, 260) * slow(n, .1, 1, 5) ** 2 * .4
def gull(f, d):
    t = T(d); ph = TAU * np.cumsum(f * (1 + .32 * np.sin(np.pi * np.minimum(1, t / d * 1.15)) - .22 * t / d)) / sr
    return (np.sin(ph) + .5 * np.sin(2 * ph) + .3 * np.sin(3 * ph)) * np.sin(np.pi * t / d) ** .7
for at, c in ((3.1, 3), (11.4, 2), (18.7, 4)):
    f = g.uniform(820, 1080)
    for i in range(c): wrap(x, at + i * .42, gull(f * (1 - .04 * i), .3) * .11 * .85 ** i)
save("tfield_loop", x, .5, "2")
# the river: a low run and round drops
n = int(9 * sr); x = band(n, 260, 1100) * slow(n, .7, 1, 12) * .3 + band(n, 1500, 5000) * slow(n, .4, 1, 30) * .07
for i in range(150):
    f = g.uniform(380, 1300); t = T(g.uniform(.03, .08)); wrap(x, g.uniform(0, 9), np.sin(TAU * f * t * (1 + 2.2 * t)) * np.exp(-t * 55) * np.minimum(1, t / .002) * g.uniform(.15, .7))
save("triver_loop", x, .6, "2")
# a fire in a bronze bowl
n = int(7 * sr); x = band(n, 70, 330) * slow(n, .5, 1, 24) * .3 + band(n, 900, 3200) * slow(n, .2, .8, 40) * .045
for i in range(95):
    t = T(.03); wrap(x, g.uniform(0, 7), band(len(t), 1100, 7000) * np.exp(-t * g.uniform(140, 420)) * g.uniform(.1, 1) ** 2 * .9)
save("tfire_loop", x, .6, "2")
# a fight seen from afar lives by its echo: one long breath of iron, used when many fight out of sight
n = int(11 * sr); x = band(n, 90, 420) * .1
for i in range(46):
    f = g.uniform(700, 2300); wrap(x, g.uniform(0, 11), ring((f, f * 1.9), g.uniform(12, 26), .4) * g.uniform(.05, .3)); wrap(x, g.uniform(0, 11), thud(g.uniform(70, 130), 20) * g.uniform(.1, .35))
e = x.copy()
for s, q in ((.21, .5), (.37, .35), (.58, .22)): e += np.roll(x, int(s * sr)) * q
X = np.fft.rfft(e); f = np.fft.rfftfreq(n, 1 / sr); save("tfar_loop", np.fft.irfft(X / (1 + (f / 900) ** 2), n), .6, "2")
