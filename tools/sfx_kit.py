"""Helpers of the scripts that make battle sounds out of the game's own recordings and
filtered noise (ship_sounds.py, ult_sounds.py): no service, no cost."""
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
def loud(x, t):      # the start of the loudest stretch, t seconds long
    e = np.convolve(x * x, np.ones(int(t * R)), "valid"); return int(e.argmax())
