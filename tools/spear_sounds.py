"""The great spear of Pelias' ultimate, made for free from the game's own recordings and made noise.
Run: python3 tools/spear_sounds.py, then import in Godot."""
import pathlib
src = pathlib.Path(__file__).with_name("ship_sounds.py").read_text()
exec(src[:src.index("\nwater, fire, rocks")], globals())          # its helpers only
rocks, quake, boom, heavy, fire = (load(n + "_1") for n in ("boss_rocks", "quake", "ult_boom", "hit_heavy", "fire"))

def air(t, lo, hi, env_):
    k = np.arange(int(t * R)) / R
    return band(noise(t), lo, hi)[:len(k)] * np.interp(k, *env_)
def roar(t, pts):              # a fire that is blown: the recorded one with a low flutter
    n = int(t * R); k = np.arange(n) / R; x = np.resize(fire, n)
    return (x * 0.7 + band(noise(t), 60, 420) * (0.6 + 0.4 * np.sin(2 * np.pi * 11 * k))) * np.interp(k, *pts)

# golden leaves ring open one after another while the spear of light grows
out = np.zeros(int(1.3 * R))
for i in range(13):
    f = 880 * 2 ** ([0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24, 26, 28][i] / 12); k = np.arange(int(0.4 * R)) / R
    put(out, (np.sin(2 * np.pi * f * k) + 0.4 * np.sin(2 * np.pi * f * 2.76 * k)) * np.exp(-k * 11), 0.1 + 0.06 * i, 0.16)
put(out, air(1.1, 120, 900, ([0, 0.9, 1.1], [0, 1, 0])), 0, 0.35)
save("spear_grow_1", out, 0.6)
# the throw: a whip of air, then fire takes hold of it
out = np.zeros(int(0.9 * R))
put(out, air(0.3, 500, 4500, ([0, 0.05, 0.3], [0, 1, 0])), 0, 1.0); put(out, roar(0.8, ([0, 0.15, 0.5, 0.8], [0, 1, 0.6, 0])), 0.06, 0.8)
save("spear_throw_1", out, 0.8)
# it hangs: the fire swells
out = np.zeros(int(0.5 * R))
put(out, roar(0.45, ([0, 0.3, 0.45], [0.2, 1, 0])), 0, 1.0); put(out, air(0.4, 200, 1400, ([0, 0.33, 0.4], [0, 1, 0])), 0, 0.5)
save("spear_hang_1", out, 0.75)
out = np.zeros(int(0.3 * R))
put(out, air(0.26, 250, 3000, ([0, 0.17, 0.26], [0.3, 1, 0.1])), 0, 1.0); put(out, roar(0.25, ([0, 0.17, 0.25], [0.5, 1, 0])), 0, 0.7)
save("spear_fall_1", out, 0.85)
# the blow, the breaking floor, bronze that rings, the fire after it
out = np.zeros(int(2.2 * R)); k = np.arange(int(1.3 * R)) / R
put(out, pitch(heavy, 0.55), 0, 1.0); put(out, pitch(boom, 0.66), 0, 1.1); put(out, pitch(quake, 0.8), 0.02, 0.5); put(out, pitch(rocks, 0.9), 0.05, 0.6)
put(out, sum(g * np.sin(2 * np.pi * f * k) * np.exp(-k * d) for f, g, d in ((196, 1, 3.5), (541, 0.6, 5), (1060, 0.35, 8))), 0.02, 0.3)
put(out, roar(1.9, ([0, 0.1, 1.0, 1.9], [0, 1, 0.5, 0])), 0.1, 0.45)
save("spear_land_1", out, 0.95)
