"""The stone of Al-Zir Salim's ultimate "No Peace", made for free from the game's own recordings
and made noise. Run: python3 tools/stone_sounds.py, then import in Godot."""
import pathlib
src = pathlib.Path(__file__).with_name("ship_sounds.py").read_text()
exec(src[:src.index("\nwater, fire, rocks")], globals())          # its helpers only
rocks, quake, boom, heavy = (load(n + "_1") for n in ("boss_rocks", "quake", "ult_boom", "hit_heavy"))

def grind(t, lo, hi, rate):      # stone on stone: noise that catches and lets go
    x = band(noise(t), lo, hi); k = np.arange(len(x)) / R
    return x * (0.45 + 0.55 * np.abs(np.sin(2 * np.pi * rate * k + 2.0 * np.sin(k * 9)))) ** 2

# a stone as tall as a house pushes up through the sand
out = np.zeros(int(1.5 * R))
g = grind(1.3, 50, 700, 11); put(out, g * np.interp(np.arange(len(g)) / R, [0, 0.25, 0.8, 1.3], [0.2, 1, 0.8, 0]), 0, 1.1)
put(out, pitch(quake, 0.8), 0, 0.8); put(out, pitch(rocks, 0.85), 0.35, 0.5)
save("stone_rise_1", out)
# a sword through it: the ring of the blade, then the crack that runs across
for i in range(2):
    out = np.zeros(int(0.9 * R)); k = np.arange(int(0.8 * R)) / R
    f = 1050 + 190 * i
    put(out, sum(a * np.sin(2 * np.pi * f * m * k) * np.exp(-k * d) for m, a, d in [(1, 0.5, 6), (2.71, 0.35, 9), (5.1, 0.2, 15)]), 0, 0.7)
    b = band(noise(0.12), 1800, 11000); put(out, b * env(len(b), 0.02, 0.1), 0, 1.0)
    for j in range(7): put(out, crack(rng.uniform(140, 420), 0.1), 0.06 + 0.035 * j + rng.uniform(0, 0.02), 0.9 - 0.09 * j)
    save(f"stone_cut_{i+1}", out)
# the halves come down and break
out = np.zeros(int(2.0 * R))
put(out, pitch(boom, 0.75), 0, 1.0); put(out, pitch(heavy, 0.6), 0, 0.9); put(out, rocks, 0.06, 0.9); put(out, pitch(rocks, 1.25), 0.3, 0.5)
for i in range(18): put(out, crack(rng.uniform(110, 500), 0.14), 0.1 + abs(rng.normal(0, 0.45)), rng.uniform(0.2, 0.6))
save("stone_fall_1", out, 0.9)
