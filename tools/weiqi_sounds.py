"""The board and stones of Cao Cao's ultimate, made for free from the game's own recordings.
Run: python3 tools/weiqi_sounds.py, then import in Godot."""
import pathlib
src = pathlib.Path(__file__).with_name("ship_sounds.py").read_text()
exec(src[:src.index("\nwater, fire, rocks")], globals())          # its helpers only
rocks, quake, boom, heavy = (load(n + "_1") for n in ("boss_rocks", "quake", "ult_boom", "hit_heavy"))

def wood(f, t, d):      # a thick hollow board is knocked
    k = np.arange(int(t * R)) / R
    return sum(g * np.sin(2 * np.pi * f * m * k) * np.exp(-k * d * m) for m, g in [(1, 1), (2.42, 0.55), (4.1, 0.3)])
def click(t=0.012):
    c = band(noise(t), 1800, 9000); return c * np.linspace(1, 0, len(c)) ** 2

# the board pushes up through the sand
out = np.zeros(int(0.9 * R)); k = np.arange(int(0.5 * R)) / R
put(out, band(noise(0.5), 120, 1400) * np.interp(k, [0, 0.15, 0.4, 0.5], [0, 1, 0.5, 0]), 0, 0.7); put(out, pitch(quake, 1.2), 0, 0.4); put(out, wood(92, 0.4, 9), 0.34, 0.8)
save("weiqi_board_1", out)
# a stone on the board: two takes
for i, f in enumerate([205, 222]):
    out = np.zeros(int(0.5 * R))
    put(out, click(), 0, 1.0); put(out, wood(f, 0.4, 15), 0.001, 1.1); put(out, pitch(heavy, 0.8), 0, 0.35)
    save("weiqi_tock_%d" % (i + 1), out)
# the last move: the air goes, the hugest tock of all, the board splits
out = np.zeros(int(2.0 * R)); k = np.arange(int(0.2 * R)) / R
put(out, band(noise(0.2), 200, 3000) * (k / 0.2) ** 2, 0, 0.8)
put(out, click(0.03), 0.2, 1.2); put(out, wood(70, 1.0, 5), 0.2, 1.3); put(out, pitch(boom, 0.9), 0.2, 0.8); put(out, pitch(quake, 0.9), 0.21, 0.5)
for i in range(26): put(out, wood(rng.uniform(260, 800), 0.14, 30), 0.35 + abs(rng.normal(0, 0.4)), rng.uniform(0.08, 0.3))
save("weiqi_last_1", out, 0.95)
