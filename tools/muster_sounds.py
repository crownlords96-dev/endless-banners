"""The sounds of Muster3D (the old commanders' ultimates), made for free from the game's own
recordings and made noise. Run: python3 tools/muster_sounds.py, then import in Godot."""
import pathlib
src = pathlib.Path(__file__).with_name("ship_sounds.py").read_text()
exec(src[:src.index("\nwater, fire, rocks")], globals())          # its helpers only
rocks, quake, boom, heavy, creak = (load(n + "_1") for n in ("boss_rocks", "quake", "ult_boom", "hit_heavy", "ship_creak"))

def air(t, lo, hi, env_):
    k = np.arange(int(t * R)) / R
    return band(noise(t), lo, hi)[:len(k)] * np.interp(k, *env_)
def bell(f, t, d):
    k = np.arange(int(t * R)) / R
    return sum(g * np.sin(2 * np.pi * f * r * k) * np.exp(-k * d * q) for r, g, q in ((1, 1, 1), (2.76, 0.5, 1.6), (5.4, 0.25, 2.4)))
# parts whirl in and lock, wood on wood and iron on iron, quicker and quicker
out = np.zeros(int(1.5 * R))
for i in range(3): put(out, air(0.5, 200 + 120 * i, 1800, ([0, 0.25, 0.5], [0, 1, 0])), 0.05 + 0.28 * i, 0.5)
at = 0.36
for i in range(9):
    put(out, crack(240 + 45 * i, 0.1), at, 0.55); put(out, pitch(heavy, 1.5 + 0.08 * i), at, 0.13)
    if i % 2: put(out, bell(520 + 60 * i, 0.3, 14), at, 0.14)
    at += 0.115 - 0.007 * i
save("muster_build_1", out, 0.65)
# whole: one deep lock, and it creaks back
out = np.zeros(int(0.75 * R))
put(out, pitch(heavy, 0.8), 0, 0.5); put(out, bell(196, 0.7, 6), 0, 0.5); put(out, creak[:int(0.6 * R)], 0.08, 0.6)
save("muster_whole_1", out, 0.65)
out = np.zeros(int(0.55 * R))
put(out, air(0.5, 90, 1300, ([0, 0.2, 0.5], [0.1, 1, 0])), 0, 1.0)
for i in range(6): put(out, pitch(rocks, 1.5)[:int(0.06 * R)], 0.035 * i, 0.4)
save("muster_go_1", out, 0.85)
out = np.zeros(int(1.5 * R))
put(out, pitch(heavy, 0.55), 0, 1.1); put(out, pitch(boom, 0.75), 0, 1.0); put(out, bell(147, 1.1, 4), 0, 0.35); put(out, crack(150, 0.25), 0, 0.8); put(out, pitch(quake, 0.9), 0.04, 0.45)
save("muster_hit_1", out, 0.95)
out = np.zeros(int(1.2 * R))
for i, t in enumerate((0, 0.1, 0.24, 0.42, 0.5, 0.63, 0.8)): put(out, crack(200 + 70 * (i * 3 % 5), 0.12), t, 0.6 - 0.05 * i); put(out, pitch(heavy, 1.4 + 0.1 * (i % 3)), t, 0.14)
put(out, bell(700, 0.4, 9), 0.5, 0.15); put(out, rocks, 0.05, 0.25)
save("muster_apart_1", out, 0.6)
