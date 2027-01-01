"""The iron of Baybars' ultimate "Broken Chains", made for free: iron rings (sums of dying notes)
over the game's own recordings. Run: python3 tools/chain_sounds.py, then import in Godot."""
import re, pathlib
src = pathlib.Path(__file__).with_name("ship_sounds.py").read_text()
exec(src[:src.index("\nwater, fire, rocks")], globals())          # its helpers only
clat = [load(f"clatter_{i}") for i in (1, 2, 3)]
boom, heavy, block = load("ult_boom_1"), load("hit_heavy_1"), load("block_1")

def clink(f, t=0.3, d=16):
    k = np.arange(int(t * R)) / R
    x = sum(g * np.sin(2 * np.pi * f * m * k + m) * np.exp(-k * d * (0.6 + 0.4 * m)) for m, g in [(1, 1), (2.32, 0.7), (4.25, 0.45), (6.63, 0.25)])
    n = band(noise(t), 1500, 9000) * np.exp(-k * 160) * 0.6
    return x + n

# out of the sand: a heavy chain runs over an edge, faster and faster, then whips tight
out = np.zeros(int(1.7 * R)); t = 0.05; j = 0
while t < 1.25:
    put(out, clink(rng.uniform(300, 720), 0.22, 26), t, rng.uniform(0.35, 0.8)); t += 0.085 - 0.045 * t / 1.25 + rng.uniform(0, 0.012); j += 1
g = band(noise(1.3), 60, 420); put(out, g * np.interp(np.arange(len(g)) / R, [0, 0.4, 1.3], [0.2, 1, 0]), 0, 0.9)
put(out, clat[0], 0.1, 0.5); put(out, clat[1], 0.6, 0.5)
put(out, clink(170, 0.5, 9), 1.2, 1.5)
save("chains_rise_1", out)
# torn apart: one great clang, links raining on the sand
out = np.zeros(int(1.9 * R))
put(out, clink(118, 1.4, 4.5), 0, 1.6); put(out, clink(207, 1.0, 7), 0.01, 1.0); put(out, pitch(block, 0.6), 0, 0.9); put(out, pitch(heavy, 0.7), 0, 0.8)
for i in range(26): put(out, clink(rng.uniform(420, 1500), 0.2, 24), 0.12 + abs(rng.normal(0, 0.5)), rng.uniform(0.12, 0.42))
put(out, clat[2], 0.35, 0.6); put(out, clat[0], 0.7, 0.4)
save("chains_snap_1", out, 0.9)
