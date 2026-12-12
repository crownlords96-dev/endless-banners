"""Procedural battle sound effects for Crown 96 (original, no samples).

python3 tools/make_sfx.py  ->  assets/sfx/<name>_<n>.ogg (3 variations each, mono 44.1 kHz)
Needs numpy, scipy and ffmpeg (libvorbis).
"""
import os, subprocess, tempfile, zlib
import numpy as np
from scipy.signal import butter, sosfilt
from scipy.io import wavfile

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sfx")
VARS = 3


def tvec(d):
    return np.arange(int(d * SR)) / SR


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "bandpass", fs=SR, output="sos"), x)


def lp(x, f, order=2):
    return sosfilt(butter(order, f, "lowpass", fs=SR, output="sos"), x)


def hp(x, f, order=2):
    return sosfilt(butter(order, f, "highpass", fs=SR, output="sos"), x)


def noise(d, rng):
    return rng.standard_normal(int(d * SR))


def sweep_noise(d, f0, f1, f2, rng, q=0.35, blocks=48):
    """Noise through a band-pass whose centre rises f0 -> f1 then falls to f2 (a whoosh)."""
    n = noise(d, rng)
    out = np.zeros_like(n)
    L = len(n)
    edges = np.linspace(0, L, blocks + 1).astype(int)
    for i in range(blocks):
        k = i / blocks
        c = f0 + (f1 - f0) * (k / 0.55) if k < 0.55 else f1 + (f2 - f1) * ((k - 0.55) / 0.45)
        a, b = max(edges[i] - 512, 0), min(edges[i + 1] + 512, L)
        seg = bp(n[a:b], c * (1 - q), c * (1 + q))
        s0 = edges[i] - a
        out[edges[i]:edges[i + 1]] = seg[s0:s0 + edges[i + 1] - edges[i]]
    return out


def bell(d, peak=0.55, sharp=2.0):
    k = tvec(d) / d
    e = np.where(k < peak, (k / peak) ** sharp, ((1 - k) / (1 - peak)) ** sharp)
    return e


def modal(d, f0, ratios, decays, amps, rng):
    t = tvec(d)
    x = np.zeros_like(t)
    for r, dc, a in zip(ratios, decays, amps):
        f = f0 * r * rng.uniform(0.985, 1.015)
        x += a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * np.exp(-t / dc)
    return x


def thump(d, f0, f1, dec, t=None):
    t = tvec(d)
    f = f1 + (f0 - f1) * np.exp(-t / 0.03)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-t / dec)


def click(d, rng, lo=1500, hi=9000, dec=0.004):
    t = tvec(d)
    return bp(noise(d, rng), lo, hi) * np.exp(-t / dec)


def place(buf, x, at):
    i = int(at * SR)
    j = min(len(buf), i + len(x))
    buf[i:j] += x[: j - i]


METAL = ([1.0, 2.76, 5.40, 8.93, 13.34], [0.45, 0.30, 0.18, 0.10, 0.06], [1.0, 0.6, 0.45, 0.3, 0.2])


def swing(rng, kind):
    if kind == "sword":
        d = rng.uniform(0.22, 0.28)
        x = sweep_noise(d, 700, rng.uniform(2600, 3400), 900, rng) * bell(d, 0.5, 2.2)
        x += 0.15 * hp(noise(d, rng), 6000) * bell(d, 0.5, 3)
    elif kind == "spear":
        d = rng.uniform(0.32, 0.40)
        x = sweep_noise(d, 350, rng.uniform(1300, 1700), 450, rng, 0.4) * bell(d, 0.55, 1.8)
    elif kind == "whirl":  # spear spun overhead: whooshes riding a rotor
        d = 0.55
        t = tvec(d)
        rot = 0.55 + 0.45 * np.sin(2 * np.pi * rng.uniform(7, 9) * t - 1.5) ** 2
        x = sweep_noise(d, 400, 1500, 600, rng, 0.45) * rot * bell(d, 0.5, 1.2)
    elif kind == "heavy":
        d = rng.uniform(0.38, 0.46)
        x = sweep_noise(d, 160, rng.uniform(600, 800), 220, rng, 0.5) * bell(d, 0.6, 1.6)
        x += 0.5 * lp(noise(d, rng), 200) * bell(d, 0.6, 2)
    else:  # dodge / dash
        d = 0.2
        x = sweep_noise(d, 900, 2400, 1600, rng, 0.5) * bell(d, 0.35, 1.5)
    return x


def hit(rng, kind):
    if kind == "sword":
        d = 0.6
        x = 0.45 * modal(d, rng.uniform(950, 1300), *METAL, rng)
        place(x, 1.2 * click(0.05, rng, 2000, 12000, 0.006), 0)
        place(x, 0.9 * thump(0.25, 220, 70, 0.06), 0)
        place(x, 0.4 * lp(noise(0.12, rng), 1800) * np.exp(-tvec(0.12) / 0.03), 0)
    elif kind == "spear":
        d = 0.4
        x = 1.0 * thump(d, 260, 80, 0.07)
        place(x, 0.8 * bp(noise(0.15, rng), 400, 3500) * np.exp(-tvec(0.15) / 0.025), 0)
        place(x, 0.25 * modal(0.3, rng.uniform(1500, 1900), *METAL, rng), 0.005)
    elif kind == "heavy":
        d = 0.7
        x = 1.3 * thump(d, 160, 45, 0.14)
        place(x, 0.9 * lp(noise(0.3, rng), 1200) * np.exp(-tvec(0.3) / 0.06), 0)
        place(x, 0.35 * modal(0.5, rng.uniform(380, 520), *METAL, rng), 0)
    elif kind == "arrow":  # arrow thunks into a target
        d = 0.35
        x = 0.9 * modal(d, rng.uniform(260, 340), [1, 2.3, 3.9], [0.05, 0.03, 0.02], [1, .5, .3], rng)
        place(x, 0.8 * click(0.03, rng, 800, 6000, 0.004), 0)
        place(x, 0.6 * thump(0.2, 180, 90, 0.04), 0)
        t = tvec(0.25)  # shaft quiver
        place(x, 0.12 * np.sin(2 * np.pi * 190 * t) * np.sin(2 * np.pi * 28 * t) * np.exp(-t / 0.08), 0.02)
    elif kind == "crit":
        d = 0.9
        x = 0.5 * modal(d, rng.uniform(800, 1000), [1, 2.76, 5.4, 8.93, 13.3, 17.9], [0.7, 0.5, 0.3, 0.18, 0.1, 0.07], [1, .7, .5, .35, .25, .2], rng)
        place(x, 1.4 * thump(0.5, 200, 40, 0.12), 0)
        place(x, 1.0 * click(0.06, rng, 2000, 14000, 0.008), 0)
        place(x, 0.35 * hp(noise(0.4, rng), 5000) * np.exp(-tvec(0.4) / 0.1), 0.01)
    else:  # block: blade on shield, bright long ring
        d = 0.9
        x = 0.55 * modal(d, rng.uniform(1500, 1900), [1, 2.76, 5.4, 8.93], [0.6, 0.4, 0.25, 0.15], [1, .7, .5, .3], rng)
        place(x, 1.2 * click(0.05, rng, 3000, 14000, 0.005), 0)
        place(x, 0.4 * thump(0.2, 300, 120, 0.05), 0)
    return x


def bow(rng):
    d = 0.5
    x = np.zeros(int(d * SR))
    # Karplus-Strong twang of the string
    f = rng.uniform(95, 130)
    N = int(SR / f)
    buf = rng.uniform(-1, 1, N)
    tw = np.zeros(int(0.35 * SR))
    for i in range(len(tw)):
        tw[i] = buf[i % N]
        buf[i % N] = 0.497 * (buf[i % N] + buf[(i + 1) % N])
    place(x, 0.9 * lp(tw, 2500), 0)
    place(x, 0.6 * click(0.02, rng, 600, 5000, 0.003), 0)
    place(x, 0.5 * swing(rng, "dodge"), 0.03)
    return x


def fall(rng):
    d = 1.0
    x = np.zeros(int(d * SR))
    place(x, 1.4 * thump(0.6, 120, 38, 0.13), 0)
    place(x, 1.0 * lp(noise(0.35, rng), 700) * np.exp(-tvec(0.35) / 0.07), 0)
    place(x, 0.5 * thump(0.3, 90, 40, 0.06), rng.uniform(0.12, 0.18))  # second bounce of the body
    for _ in range(int(rng.uniform(30, 45))):  # chainmail and plates rattling
        at = abs(rng.normal(0.06, 0.12))
        if at < 0.85:
            place(x, rng.uniform(0.05, 0.22) * click(0.02, rng, 3000, 12000, rng.uniform(0.002, 0.006)), at)
    place(x, 0.25 * lp(noise(0.8, rng), 400) * np.exp(-tvec(0.8) / 0.25), 0.05)  # dust
    return x


def drop(rng):
    d = 1.0
    x = np.zeros(int(d * SR))
    at, g = 0.0, 1.0
    f0 = rng.uniform(700, 1000)
    for _ in range(int(rng.integers(3, 5))):  # weapon bounces on the ground
        place(x, g * 0.4 * modal(0.4, f0 * rng.uniform(0.95, 1.05), *METAL, rng), at)
        place(x, g * 0.6 * click(0.03, rng, 1500, 9000, 0.004), at)
        place(x, g * 0.5 * thump(0.12, 200, 90, 0.03), at)
        at += rng.uniform(0.12, 0.2) * g
        g *= rng.uniform(0.45, 0.6)
    return x


def master(x, peak):
    x = hp(x, 35)
    fade = int(0.01 * SR)
    x[-fade:] *= np.linspace(1, 0, fade)
    return x / (np.max(np.abs(x)) + 1e-9) * peak


SOUNDS = {
    "swing_sword": (lambda r: swing(r, "sword"), 0.55),
    "swing_spear": (lambda r: swing(r, "spear"), 0.6),
    "whirl_spear": (lambda r: swing(r, "whirl"), 0.55),
    "swing_heavy": (lambda r: swing(r, "heavy"), 0.65),
    "dodge": (lambda r: swing(r, "dodge"), 0.5),
    "hit_sword": (lambda r: hit(r, "sword"), 0.85),
    "hit_spear": (lambda r: hit(r, "spear"), 0.85),
    "hit_heavy": (lambda r: hit(r, "heavy"), 0.9),
    "hit_arrow": (lambda r: hit(r, "arrow"), 0.8),
    "crit": (lambda r: hit(r, "crit"), 0.95),
    "block": (lambda r: hit(r, "block"), 0.8),
    "bow": (bow, 0.75),
    "fall": (fall, 0.9),
    "drop": (drop, 0.6),
}


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, (fn, peak) in SOUNDS.items():
        for v in range(VARS):
            rng = np.random.default_rng(zlib.crc32(name.encode()) % 100000 * 10 + v)
            x = master(fn(rng), peak)
            with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as f:
                wavfile.write(f.name, SR, (x * 32767).astype(np.int16))
            dst = os.path.join(OUT, "%s_%d.ogg" % (name, v + 1))
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f.name, "-c:a", "libvorbis", "-q:a", "4", dst], check=True)
            os.unlink(f.name)
    print("wrote", len(SOUNDS) * VARS, "files to", os.path.abspath(OUT))


if __name__ == "__main__":
    main()
