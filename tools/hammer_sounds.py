"""The great hammer of Zaid's ultimate, made for free from the game's own recordings and made noise.
Run: python3 tools/hammer_sounds.py, then import in Godot."""
import pathlib
src = pathlib.Path(__file__).with_name("ship_sounds.py").read_text()
exec(src[:src.index("\nwater, fire, rocks")], globals())          # its helpers only
rocks, quake, boom, heavy = (load(n + "_1") for n in ("boss_rocks", "quake", "ult_boom", "hit_heavy"))

def air(t, lo, hi, env_):
    k = np.arange(int(t * R)) / R
    return band(noise(t), lo, hi)[:len(k)] * np.interp(k, *env_)
def bell(f, t, d):
    k = np.arange(int(t * R)) / R
    return sum(g * np.sin(2 * np.pi * f * r * k) * np.exp(-k * d * q) for r, g, q in ((1, 1, 1), (2.76, 0.5, 1.6), (5.4, 0.25, 2.4)))

# stone sets on stone up the handle, and the head rings when it is whole
out = np.zeros(int(1.6 * R))
for i in range(8): put(out, pitch(heavy, 0.9 + 0.07 * i), 0.1 + 0.1 * i, 0.16 + 0.03 * i); put(out, crack(420 + 60 * i, 0.08), 0.1 + 0.1 * i, 0.16)
put(out, air(1.0, 60, 400, ([0, 0.9, 1.0], [0, 1, 0])), 0, 0.5); put(out, bell(262, 0.7, 6), 0.98, 0.5)
save("hammer_form_1", out, 0.7)
# it is drawn back: a deep weight that groans
out = np.zeros(int(0.5 * R)); k = np.arange(int(0.44 * R)) / R
put(out, np.sin(2 * np.pi * (52 * k + 30 * k * k)) * np.interp(k, [0, 0.3, 0.44], [0, 1, 0]), 0, 0.8); put(out, air(0.44, 90, 700, ([0, 0.3, 0.44], [0, 1, 0.2])), 0, 0.7)
save("hammer_lift_1", out, 0.7)
# the swing
out = np.zeros(int(0.35 * R))
put(out, air(0.3, 110, 1500, ([0, 0.2, 0.3], [0.1, 1, 0.1])), 0, 1.0)
save("hammer_swing_1", out, 0.85)
# the blow rings, then the ground splits away from it, piece after piece
out = np.zeros(int(2.3 * R))
put(out, pitch(heavy, 0.48), 0, 1.1); put(out, pitch(boom, 0.6), 0, 1.2); put(out, bell(131, 1.4, 3.2), 0.01, 0.5); put(out, pitch(quake, 0.75), 0.03, 0.8)
for i in range(9): put(out, pitch(rocks, 1.15 - 0.06 * i), 0.08 + 0.07 * i, 0.55 - 0.045 * i)
save("hammer_slam_1", out, 0.95)
out = np.zeros(int(1.1 * R))
put(out, rocks, 0, 0.8); put(out, pitch(rocks, 1.3), 0.14, 0.5); put(out, pitch(rocks, 0.8), 0.3, 0.4)
save("hammer_crumble_1", out, 0.65)
