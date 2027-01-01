"""The steel crescent of Bali Bey's ultimate, made for free from the game's own recordings and
made notes. Run: python3 tools/crescent_sounds.py, then import in Godot."""
import pathlib
src = pathlib.Path(__file__).with_name("ship_sounds.py").read_text()
exec(src[:src.index("\nwater, fire, rocks")], globals())          # its helpers only
rocks, quake, boom, heavy, block = (load(n + "_1") for n in ("boss_rocks", "quake", "ult_boom", "hit_heavy", "block"))

def ring(f, t, d):      # a great blade that sings
    k = np.arange(int(t * R)) / R
    return sum(g * np.sin(2 * np.pi * f * m * k + m) * np.exp(-k * d * (0.5 + 0.5 * m)) for m, g in [(1, 1), (2.76, 0.6), (5.4, 0.35), (8.9, 0.2)])

# down out of the sky, turning: the air beats three times, lower each time it comes round
out = np.zeros(int(0.75 * R)); k = np.arange(int(0.6 * R)) / R
w = band(noise(0.6), 250, 3800) * (0.25 + 0.75 * np.sin(np.pi * 5 * k) ** 2) * np.interp(k, [0, 0.45, 0.6], [0.15, 1, 0]); put(out, w, 0, 1.0)
put(out, np.sin(2 * np.pi * (900 * k - 520 * k * k)) * np.interp(k, [0, 0.5, 0.6], [0, 0.35, 0]), 0, 0.5)
save("crescent_fall_1", out)
# into the sand, and it sings
out = np.zeros(int(1.5 * R))
put(out, pitch(quake, 1.1), 0, 0.7); put(out, pitch(heavy, 0.7), 0, 0.9); put(out, rocks, 0.03, 0.35); put(out, ring(196, 1.4, 3.2), 0.01, 0.75)
save("crescent_land_1", out)
# the horns shut: steel slides on steel, one clang, the pieces rain
out = np.zeros(int(1.7 * R))
s = band(noise(0.16), 2500, 12000); put(out, s * np.interp(np.arange(len(s)) / R, [0, 0.13, 0.16], [0.1, 1, 0]), 0, 0.9)
put(out, ring(262, 1.3, 4.5), 0.13, 1.3); put(out, ring(393, 1.0, 6.5), 0.135, 0.8); put(out, pitch(block, 0.65), 0.13, 1.0); put(out, pitch(boom, 0.9), 0.13, 0.9)
for i in range(22): put(out, ring(rng.uniform(900, 2600), 0.2, 26), 0.3 + abs(rng.normal(0, 0.4)), rng.uniform(0.08, 0.25))
save("crescent_shut_1", out, 0.9)
