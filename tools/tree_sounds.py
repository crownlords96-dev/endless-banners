"""The tree of Osman's ultimate, made for free from the game's own recordings and made noise.
Run: python3 tools/tree_sounds.py, then import in Godot."""
import pathlib
src = pathlib.Path(__file__).with_name("ship_sounds.py").read_text()
exec(src[:src.index("\nwater, fire, rocks")], globals())          # its helpers only
rocks, quake, boom, heavy = (load(n + "_1") for n in ("boss_rocks", "quake", "ult_boom", "hit_heavy"))

def creak(t, f0, f1, rate0, rate1):
    """Wood under strain: it sticks and slips, each slip rings in the wood."""
    out = np.zeros(int((t + 0.2) * R)); at = 0.0
    while at < t:
        k = at / t
        f = (f0 + (f1 - f0) * k) * rng.uniform(0.94, 1.06)
        put(out, crack(f, 0.09), at, rng.uniform(0.5, 1.0) * (0.5 + 0.5 * k))
        at += 1.0 / (rate0 + (rate1 - rate0) * k) * rng.uniform(0.7, 1.3)
    return out
def rustle(t):
    x = band(noise(t), 2200, 9000); k = np.arange(len(x)) / R
    return x * (0.55 + 0.45 * np.interp(k, np.arange(0, t + 0.05, 0.05), rng.random(len(np.arange(0, t + 0.05, 0.05)))))

# roots push out of the sand and close on him, then strain while the ground heaves
out = np.zeros(int(1.0 * R))
put(out, pitch(quake, 1.0), 0, 0.5); put(out, pitch(rocks, 1.2), 0.0, 0.5)
put(out, creak(0.34, 150, 300, 30, 60), 0.02, 0.8); put(out, creak(0.42, 90, 210, 24, 90), 0.34, 1.1)
save("tree_roots_1", out)
# the trunk breaks out, the boughs open with cracks, the leaves rush
out = np.zeros(int(2.0 * R))
put(out, pitch(boom, 0.72), 0, 1.1); put(out, pitch(heavy, 0.55), 0, 0.9); put(out, pitch(rocks, 0.8), 0.03, 0.6)
for i in range(7): put(out, crack(rng.uniform(95, 190), 0.16), 0.05 + 0.055 * i, 0.9 - 0.07 * i)
r = rustle(1.3); put(out, r * env(len(r), 0.22, 1.05, 1.5), 0.15, 0.5)
save("tree_burst_1", out, 0.9)
# it goes back: a low groan, leaves, sand that settles
out = np.zeros(int(1.2 * R))
put(out, creak(0.6, 190, 80, 60, 22), 0, 0.6); r = rustle(1.0); put(out, r * env(len(r), 0.15, 0.8, 1.5), 0, 0.5)
put(out, pitch(rocks, 0.85), 0.4, 0.45)
save("tree_back_1", out, 0.6)
