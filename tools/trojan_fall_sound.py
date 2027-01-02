"""The sounds of what falls on the Trojan Horse field (Yahya, Jan 2 2027: "add sounds when things fall").
Three takes of each, made here with numpy, no samples.   python3 tools/trojan_fall_sound.py assets/sfx"""
import sys, wave, subprocess
import numpy as np
sr = 44100; g = np.random.default_rng(2701); TAU = 2 * np.pi

def save(name, x, peak=.8):
    n = int(.05 * sr); x[-n:] *= np.linspace(1, 0, n) ** 2; x = np.tanh(x / np.abs(x).max() * 1.5); x = x / np.abs(x).max() * peak
    with wave.open("/tmp/%s.wav" % name, "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((x * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", "/tmp/%s.wav" % name, "-c:a", "libvorbis", "-q:a", "3", "%s/%s.ogg" % (sys.argv[1], name)], check=True)
def band(d, lo, hi, soft=.35):
    n = int(d * sr); f = np.fft.rfftfreq(n, 1 / sr); F = np.fft.rfft(g.normal(size=n)); w = np.log2(np.maximum(f, 1)); a, b = np.log2(lo), np.log2(hi)
    F *= np.clip((w - a) / soft + 1, 0, 1) * np.clip((b - w) / soft + 1, 0, 1); x = np.fft.irfft(F, n); return x / (np.abs(x).max() + 1e-9)
T = lambda d: np.arange(int(d * sr)) / sr
def env(d, a, k): t = T(d); return np.minimum(1, t / a) * np.exp(-t * k)
def add(x, at, y, k=1.):
    i = max(0, int(at * sr)); y = y[:max(0, len(x) - i)]; x[i:i + len(y)] += y * k
def thud(f, k, d=.6, bend=.55): t = T(d); return np.sin(TAU * f * (t + bend * (1 - np.exp(-t * 18)) / 18)) * np.minimum(1, t / .002) * np.exp(-t * k)
def knock(f, k=26, d=.25):      # a beam that is struck: a few wooden modes
    t = T(d); x = sum(np.sin(TAU * f * r * g.uniform(.97, 1.03) * t + g.random() * 6) * np.exp(-t * k * q) * a for r, q, a in ((1, 1, 1), (2.7, 1.6, .55), (5.2, 2.6, .3), (8.1, 4, .14)))
    return x * np.minimum(1, t / .0012)
def snap(d=.05, lo=900, hi=7000): return band(d, lo, hi) * env(d, .0005, 90)
def crackle(x, a, b, n, lo=.1, hi=.6, f=(900, 7000)):      # fibres that tear, denser toward the end
    for q in a + (b - a) * g.random(n) ** .7: add(x, q, snap(g.uniform(.012, .05), f[0], f[1]), g.uniform(lo, hi))
def groan(d, f0, f1):      # wood that bends: a stick and slip whose pace wanders
    t = T(d); u = t / d; f = (f0 + (f1 - f0) * u) * (1 + .10 * np.interp(t, np.linspace(0, d, 9), g.uniform(-1, 1, 9))); p = np.cumsum(f) / sr
    saw = (p % 1) * 2 - 1; x = np.zeros_like(t)
    for fq, q, a in ((310, 22, 1.), (620, 18, .7), (1130, 16, .45), (2050, 12, .2)):       # the body it sings through
        fq *= g.uniform(.9, 1.1); k = T(.06); x += np.convolve(np.diff(saw, prepend=0), np.sin(TAU * fq * k) * np.exp(-k * fq / q * 3), "full")[:len(t)] * a
    return x / np.abs(x).max() * np.sin(np.pi * np.clip(u, 0, 1)) ** .6 * (.55 + .45 * np.interp(t, np.linspace(0, d, 12), g.random(12)))
def clatter(x, a, b, n, lo, hi, k=(.2, .8)):
    for q in np.sort(a + (b - a) * g.random(n) ** 1.5): add(x, q, knock(g.uniform(lo, hi), g.uniform(18, 34)), g.uniform(*k))
def stones(x, a, b, n, lo, hi, k=(.15, .7)):
    for q in a + (b - a) * g.random(n) ** 1.6:
        f = g.uniform(lo, hi); d = g.uniform(.03, .11); y = band(d, f * .6, f * 2.2) * env(d, .0008, 55 - min(40, 30 * lo / f)); add(x, q, y, g.uniform(*k))

for v in (1, 2, 3):
    u = g.uniform(.92, 1.08)
    x = np.zeros(int(.75 * sr)); add(x, 0, snap(.07, 500, 8000)); add(x, 0, knock(170 * u, 20), .9); add(x, .002, thud(88 * u, 14), .8); crackle(x, .02, .5, 20, .08, .5); add(x, .07 * u, snap(.06, 700, 6000), .8); add(x, .07 * u, knock(260 * u), .5); save("twoodcrack_%d" % v, x, .82)
    x = np.zeros(int(1.5 * sr)); add(x, 0, groan(1.45, 26 * u, 52 * u)); add(x, .25, groan(1.0, 61 * u, 38 * u), .5); crackle(x, .3, 1.45, 26, .1, .5); save("tgroan_%d" % v, x, .74)
    # the crown sweeps down, the trunk strikes, twigs after it
    x = np.zeros(int(1.7 * sr)); w = band(1.6, 700, 6500) * env(1.6, .03, 3.2); add(x, 0, w * (.6 + .4 * np.interp(T(1.6), np.linspace(0, 1.6, 40), g.random(40)))[:len(w)], .75); add(x, .10, thud(58 * u, 8, .8), 1.25); add(x, .10, band(.5, 60, 420) * env(.5, .003, 10), .9)
    add(x, .11, knock(120 * u, 14, .4), .6); crackle(x, .02, .9, 34, .12, .55); add(x, .46 * u, thud(74, 12), .35); save("ttreefall_%d" % v, x, .86)
    x = np.zeros(int(.8 * sr)); add(x, 0, snap(.05, 1500, 9000), .9); add(x, 0, band(.3, 90, 900) * env(.3, .001, 16)); add(x, 0, thud(66 * u, 12), 1.); stones(x, .03, .6, 26, 700, 3800); save("tstonecrack_%d" % v, x, .84)
    x = np.zeros(int(1.3 * sr)); stones(x, 0, 1.1, 60, 350, 3200, (.12, .6)); stones(x, 0, .5, 10, 160, 420, (.5, 1.)); add(x, 0, band(1.2, 120, 1400) * env(1.2, .01, 4.5), .35); save("tcrumble_%d" % v, x, .76)
    x = np.zeros(int(.8 * sr)); add(x, 0, thud(46 * u, 9, .75), 1.3); add(x, 0, band(.35, 70, 700) * env(.35, .001, 15), .9); add(x, .004, knock(210 * u, 30), .25); stones(x, .03, .55, 14, 600, 2600, (.08, .35)); save("tthud_%d" % v, x, .88)
    # a slap on the water, the hole that closes behind it, drops
    x = np.zeros(int(1.3 * sr)); add(x, 0, band(.5, 500, 7000) * env(.5, .002, 11)); add(x, .01, band(1.1, 300, 3800) * env(1.1, .08, 4.2), .6); add(x, .015, thud(72 * u, 11), .7)
    t = T(.28); add(x, .12 * u, np.sin(TAU * (150 * t + 420 * t * t)) * np.sin(np.pi * t / .28) ** 2, .55)
    for _ in range(13): q = g.uniform(.25, 1.05); d = g.uniform(.02, .05); t = T(d); f = g.uniform(600, 2100); add(x, q, np.sin(TAU * (f * t + f * 6 * t * t)) * np.sin(np.pi * t / d) ** 2, g.uniform(.06, .25))
    save("tsplash_%d" % v, x, .8)
    # a tower: it lets go, its beams come down on one another, the floor strikes last
    x = np.zeros(int(2.6 * sr)); add(x, 0, snap(.09, 400, 8000)); add(x, 0, groan(.7, 40, 80), .5); crackle(x, 0, 1.3, 46, .1, .6); clatter(x, .2, 2.1, 46, 90, 420, (.2, .95)); add(x, .52, thud(44 * u, 6, 1.1), 1.7); add(x, .52, band(1.2, 50, 600) * env(1.2, .005, 5), 1.1); add(x, .80 * u, thud(56, 8, .9), 1.1); add(x, .5, band(1.8, 400, 3500) * env(1.8, .2, 2.6), .25)
    save("twreck_%d" % v, x, .9)
