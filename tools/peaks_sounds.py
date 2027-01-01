"""The five peaks of Digenes Akritas' ultimate, made for free from the game's own recordings.
Run: python3 tools/peaks_sounds.py, then import in Godot."""
import pathlib
src = pathlib.Path(__file__).with_name("ship_sounds.py").read_text()
exec(src[:src.index("\nwater, fire, rocks")], globals())          # its helpers only
rocks, quake, boom, heavy = (load(n + "_1") for n in ("boss_rocks", "quake", "ult_boom", "hit_heavy"))

# five peaks, one after another, each a little higher, over one long rumble
out = np.zeros(int(1.5 * R))
put(out, pitch(quake, 0.8), 0, 0.6)
for i in range(5):
    put(out, pitch(heavy, 0.55 + 0.07 * i), 0.1 * i, 0.75 + 0.06 * i); put(out, pitch(rocks, 0.9 + 0.1 * i), 0.1 * i + 0.01, 0.3)
save("peaks_rise_1", out)
# rock grinds on rock, louder as the fist closes, and it bursts
out = np.zeros(int(1.9 * R)); k = np.arange(int(0.36 * R)) / R
g = band(noise(0.36), 90, 900) * (0.55 + 0.45 * np.sign(np.sin(2 * np.pi * 34 * k + 3 * np.sin(2 * np.pi * 7 * k)))) * np.interp(k, [0, 0.2, 0.33, 0.36], [0.2, 1, 0.8, 0]); put(out, g, 0, 1.1)
put(out, pitch(heavy, 0.6), 0.19, 0.8)
put(out, pitch(boom, 0.8), 0.35, 1.1); put(out, pitch(rocks, 0.75), 0.37, 0.8); put(out, rocks, 0.55, 0.45)
save("peaks_grip_1", out, 0.9)
