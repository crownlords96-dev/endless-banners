# Original procedural chiptune loops for Crown 96 (written for this game).
import numpy as np, random, subprocess, sys
SR = 32000
def note_hz(m): return 440.0 * 2 ** ((m - 69) / 12)
def osc(kind, f, n, duty=0.5):
    t = np.arange(n) / SR
    ph = (t * f) % 1.0
    if kind == "sq": return np.where(ph < duty, 1.0, -1.0)
    if kind == "tri": return 1.0 - 4.0 * np.abs(ph - 0.5)
    if kind == "saw": return ph * 2 - 1
    return np.sin(2 * np.pi * ph)
def env(n, a=0.005, d=0.08, s=0.6, r=0.05):
    e = np.ones(n) * s
    A = int(a * SR); D = int(d * SR); R = int(r * SR)
    A = min(A, n); e[:A] = np.linspace(0, 1, A) if A else e[:A]
    if A + D < n: e[A:A + D] = np.linspace(1, s, D)
    if R < n: e[n - R:] *= np.linspace(1, 0, R)
    return e
def noise(n, decay):
    rng = np.random.default_rng(len(str(n)) + n)
    x = rng.uniform(-1, 1, n)
    return x * np.exp(-np.arange(n) / (decay * SR))

SCALES = {"maj": [0, 2, 4, 5, 7, 9, 11], "min": [0, 2, 3, 5, 7, 8, 10], "phr": [0, 1, 3, 5, 7, 8, 10]}
def chord_tones(root, mode, deg):
    sc = SCALES[mode]
    return [root + sc[(deg + i) % 7] + 12 * ((deg + i) // 7) for i in (0, 2, 4)]

def render(name, root, mode, bpm, prog, seed, lead_kind="sq", drums=1, bars_rep=4, lead_oct=12, intensity=1.0):
    random.seed(seed)
    beat = 60.0 / bpm
    step = beat / 2  # eighth notes
    bars = len(prog) * bars_rep
    total = int(bars * 4 * beat * SR)
    out = np.zeros(total)
    # phrase A and B melodies (8th-note grid), AABA form built from them
    def make_phrase():
        ph = []
        last = 4
        for deg in prog:
            ct = chord_tones(0, mode, deg)
            rhythm = random.choice([[2, 2, 2, 2], [1, 1, 2, 2, 2], [3, 1, 2, 2], [2, 1, 1, 4], [4, 2, 2], [1, 1, 1, 1, 2, 2]])
            notes = []
            for i, r in enumerate(rhythm):
                if i == 0 or random.random() < 0.55:
                    target = random.choice(ct) + random.choice([0, 0, 12])
                else:
                    target = last + random.choice([-2, -1, 1, 2])
                sc = SCALES[mode]
                o, pc = divmod(target, 12)
                pc = min(sc, key=lambda s: abs(s - pc))
                last = o * 12 + pc
                notes.append((last, r))
            ph.append(notes)
        return ph
    A = make_phrase(); B = make_phrase()
    form = [A, A, B, A][:bars_rep * 2] if bars_rep >= 2 else [A]
    t0 = 0
    seq = []
    for P in form:
        seq += P
    seq = seq[:bars]
    for bi in range(bars):
        deg = prog[bi % len(prog)]
        bar_start = int(bi * 4 * beat * SR)
        ct = chord_tones(root, mode, deg)
        # bass: eighths on root / fifth
        for i in range(8):
            m = ct[0] - 24 + (7 if i % 4 == 3 else 0)
            n = int(step * SR * 0.9)
            s = bar_start + int(i * step * SR)
            out[s:s + n] += 0.22 * intensity * osc("tri", note_hz(m), n) * env(n, d=0.05, s=0.7)
        # arpeggio pad (quiet, 16ths)
        for i in range(16):
            m = ct[i % 3] + (12 if (i // 3) % 2 else 0)
            n = int(step / 2 * SR * 0.8)
            s = bar_start + int(i * step / 2 * SR)
            out[s:s + n] += 0.05 * osc("sq", note_hz(m), n, 0.25) * env(n, d=0.03, s=0.3)
        # lead
        pos = 0
        for m, r in seq[bi]:
            n = int(r * step * SR * 0.92)
            s = bar_start + int(pos * step * SR)
            f = note_hz(root + m + lead_oct)
            vib = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * np.arange(n) / SR) * (np.arange(n) > SR * 0.12)
            tt = np.cumsum(np.full(n, f) * vib) / SR
            ph = tt % 1.0
            w = np.where(ph < 0.5, 1.0, -1.0) if lead_kind == "sq" else (1 - 4 * np.abs(ph - 0.5))
            out[s:s + n] += 0.13 * w * env(n, d=0.12, s=0.55, r=0.04)
            pos += r
        # drums
        if drums:
            for i in range(8):
                s = bar_start + int(i * step * SR)
                if i % 4 == 0:  # kick
                    n = int(0.12 * SR); tt = np.arange(n) / SR
                    f = 120 * np.exp(-tt * 25) + 45
                    out[s:s + n] += 0.35 * intensity * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt * 18)
                if i % 4 == 2 and drums > 1:  # snare
                    n = int(0.14 * SR)
                    out[s:s + n] += 0.16 * noise(n, 0.05)
                if drums > 0:  # hat
                    n = int(0.03 * SR)
                    out[s:s + n] += 0.04 * noise(n, 0.008)
    # gentle low-pass smoothing and normalise
    k = np.ones(3) / 3
    out = np.convolve(out, k, mode="same")
    out = out / max(1e-6, np.max(np.abs(out))) * 0.8
    pcm = (out * 32767).astype(np.int16)
    raw = f"/tmp/claude-0/music/{name}.raw"
    pcm.tofile(raw)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", raw,
                    "-c:a", "libvorbis", "-q:a", "3", f"/home/user/endless-banners/assets/music/{name}.ogg"], check=True)
    print(name, round(total / SR, 1), "s")

render("village", 60, "maj", 96, [0, 5, 3, 4, 0, 3, 4, 0], seed=96, lead_kind="tri", drums=1, intensity=0.8)
render("duel", 57, "min", 138, [0, 5, 2, 6, 0, 3, 4, 4], seed=7, drums=2)
render("boss", 62, "phr", 152, [0, 1, 0, 6, 5, 1, 4, 4], seed=1996, drums=2, intensity=1.1, lead_oct=12)
render("title", 55, "maj", 84, [0, 4, 5, 3, 0, 4, 3, 4], seed=12, lead_kind="tri", drums=0, intensity=0.7)
