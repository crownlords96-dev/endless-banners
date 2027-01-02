"""The three arrows and the great one of Antarah's ultimate, made for free from the game's own recordings.
Run: python3 tools/storm_sounds.py, then import in Godot."""
import pathlib
src = pathlib.Path(__file__).with_name("ship_sounds.py").read_text()
exec(src[:src.index("\nwater, fire, rocks")], globals())          # its helpers only
bow, arrow, quake, boom, heavy, rocks, spear = (load(n + "_1") for n in ("bow", "hit_arrow", "quake", "ult_boom", "hit_heavy", "boss_rocks", "whirl_spear"))

def air(t, lo, hi, env):        # wind round something that flies
    k = np.arange(int(t * R)) / R
    return band(noise(t), lo, hi)[:len(k)] * np.interp(k, *env)

# one of the three leaves: a heavy string, then the air behind it
out = np.zeros(int(0.7 * R))
put(out, pitch(bow, 0.72), 0, 1.0); put(out, air(0.5, 500, 3200, ([0, 0.06, 0.5], [0, 1, 0])), 0.04, 0.5)
save("storm_shot_1", out, 0.8)
# they wind round each other, faster and faster
out = np.zeros(int(0.6 * R))
for i, t in enumerate([0, 0.15, 0.27, 0.36, 0.43, 0.48]): put(out, air(0.16, 350 + 130 * i, 2200 + 500 * i, ([0, 0.07, 0.16], [0, 1, 0])), t * 0.95, 0.4 + 0.1 * i)
save("storm_wind_1", out, 0.75)
# and there is one: a deep blow and the string is drawn
out = np.zeros(int(0.9 * R))
put(out, pitch(boom, 1.2), 0, 0.7); put(out, pitch(bow, 0.5), 0.02, 0.9)
save("storm_one_1", out, 0.8)
# it comes down
out = np.zeros(int(0.35 * R))
put(out, air(0.3, 250, 2400, ([0, 0.2, 0.3], [0.2, 1, 0.2])), 0, 1.0)
save("storm_fall_1", out, 0.85)
# it stands in the ground: the blow, the breaking floor, the shaft that hums
out = np.zeros(int(2.0 * R)); k = np.arange(int(1.1 * R)) / R
put(out, pitch(arrow, 0.5), 0, 1.0); put(out, pitch(heavy, 0.6), 0, 0.9); put(out, pitch(boom, 0.7), 0.01, 0.9); put(out, pitch(quake, 0.8), 0.02, 0.6); put(out, rocks, 0.06, 0.5)
put(out, (np.sin(2 * np.pi * 86 * k) + 0.5 * np.sin(2 * np.pi * 173 * k)) * np.exp(-k * 4.2) * (0.6 + 0.4 * np.sin(2 * np.pi * 19.7 * k)), 0.05, 0.45)
save("storm_land_1", out, 0.95)
