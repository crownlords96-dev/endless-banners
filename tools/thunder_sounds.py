"""The iron ball with a fuse of Hwang Jin's ultimate, made for free from the game's own recordings.
Run: python3 tools/thunder_sounds.py, then import in Godot."""
import pathlib
src = pathlib.Path(__file__).with_name("ship_sounds.py").read_text()
exec(src[:src.index("\nwater, fire, rocks")], globals())          # its helpers only
rocks, quake, boom, heavy = (load(n + "_1") for n in ("boss_rocks", "quake", "ult_boom", "hit_heavy"))

def iron(f, t, d):      # a thick hollow ball is struck
    k = np.arange(int(t * R)) / R
    return sum(g * np.sin(2 * np.pi * f * m * k + m) * np.exp(-k * d * (0.6 + 0.4 * m)) for m, g in [(1, 1), (1.51, 0.7), (2.32, 0.5), (3.6, 0.25)])

# it comes down: a whistle that sinks
out = np.zeros(int(0.55 * R)); k = np.arange(int(0.42 * R)) / R
put(out, np.sin(2 * np.pi * (1500 * k - 900 * k * k)) * np.interp(k, [0, 0.35, 0.42], [0.1, 0.5, 0]), 0, 0.6)
put(out, band(noise(0.42), 300, 2600) * np.interp(k, [0, 0.38, 0.42], [0.1, 1, 0]), 0, 0.8)
save("thunder_fall_1", out)
# a great weight of iron on sand, one dull ring, and it rocks
out = np.zeros(int(1.3 * R))
put(out, pitch(quake, 1.0), 0, 0.7); put(out, pitch(heavy, 0.55), 0, 1.0); put(out, iron(118, 0.9, 5.5), 0.005, 0.9); put(out, iron(131, 0.4, 9), 0.24, 0.35); put(out, rocks, 0.04, 0.3)
save("thunder_land_1", out)
# the fuse: it hisses and spits, and the iron knocks from inside faster and faster
out = np.zeros(int(0.78 * R)); k = np.arange(int(0.72 * R)) / R
spit = np.repeat(rng.random(len(k) // 400 + 1), 400)[:len(k)]
put(out, band(noise(0.72), 3200, 9500) * (0.35 + 0.65 * spit) * np.interp(k, [0, 0.05, 0.7, 0.72], [0, 0.5, 1, 0]), 0, 0.7)
for t, g in [(0.2, 0.35), (0.4, 0.5), (0.53, 0.65), (0.61, 0.8), (0.67, 0.95)]: put(out, iron(150, 0.16, 20), t, g * 0.7)
save("thunder_hiss_1", out, 0.75)
# heaven shakes
out = np.zeros(int(2.4 * R))
put(out, pitch(boom, 0.75), 0, 1.2); put(out, pitch(boom, 0.5), 0.02, 0.9); put(out, pitch(quake, 0.7), 0.03, 0.7); put(out, iron(210, 0.5, 9), 0, 0.5)
for i in range(16): put(out, iron(rng.uniform(500, 1500), 0.18, 24), 0.35 + abs(rng.normal(0, 0.5)), rng.uniform(0.06, 0.2))
save("thunder_burst_1", out, 0.95)
