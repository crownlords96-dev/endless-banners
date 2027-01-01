"""The black water of Wenwu's ultimate, made for free from the game's own recordings and made noise.
It is nearly silent until the sword comes. Run: python3 tools/tide_sounds.py, then import in Godot."""
import pathlib
src = pathlib.Path(__file__).with_name("ship_sounds.py").read_text()
exec(src[:src.index("\nwater, fire, rocks")], globals())          # its helpers only
water, boom, heavy = (load(n + "_1") for n in ("water", "ult_boom", "hit_heavy"))

def tone(t, f0, f1, pts):
    k = np.arange(int(t * R)) / R
    return np.sin(2 * np.pi * (f0 * k + (f1 - f0) * k * k / (2 * t))) * np.interp(k, *pts)
# a deep breath of water that runs out, and one drop
out = np.zeros(int(1.4 * R))
put(out, tone(1.3, 48, 40, ([0, 0.5, 1.3], [0, 1, 0])), 0, 0.8); x = band(noise(1.3), 80, 600); put(out, x * np.interp(np.arange(len(x)) / R, [0, 0.6, 1.3], [0, 1, 0]), 0, 0.45)
put(out, bubble(620, 0.1), 1.1, 0.35)
save("tide_flow_1", out, 0.5)
# the edge: thin steel drawn through water, round him and gone
n = int(0.85 * R); k = np.arange(n) / R
out = np.zeros(int(0.95 * R))
turn = 0.55 + 0.45 * np.sin(2 * np.pi * 1.3 * k)
put(out, band(noise(0.85), 2600, 7000)[:n] * np.interp(k, [0, 0.15, 0.6, 0.74], [0, 1, 0.8, 0]) * turn, 0, 0.55)
put(out, sum(np.sin(2 * np.pi * f * k) for f in (2130, 3170, 4480)) * np.interp(k, [0, 0.15, 0.6, 0.8], [0, 0.16, 0.12, 0]) * turn, 0, 0.5)
put(out, band(noise(0.85), 200, 900)[:n] * np.interp(k, [0, 0.2, 0.6, 0.74], [0, 1, 0.7, 0]), 0, 0.4)
save("tide_edge_1", out, 0.45)
# and there it is: a great blade rings, the water goes up and comes down
out = np.zeros(int(2.2 * R)); k = np.arange(int(1.9 * R)) / R
put(out, pitch(boom, 0.7), 0, 1.0); put(out, pitch(heavy, 0.65), 0, 0.8)
put(out, sum(g * np.sin(2 * np.pi * f * k) * np.exp(-k * d) for f, g, d in ((311, 1, 2.2), (857, 0.7, 2.8), (1680, 0.5, 3.6), (2776, 0.3, 5))), 0.01, 0.42)
put(out, pitch(water, 0.8), 0.02, 0.9); x = band(noise(1.2), 500, 5000); put(out, x * env(len(x), 0.3, 0.85, 1.6), 0.25, 0.4)
save("tide_rise_1", out, 0.92)
out = np.zeros(int(1.0 * R))
put(out, tone(0.8, 60, 38, ([0, 0.3, 0.8], [0, 1, 0])), 0, 0.6); put(out, pitch(water, 0.6)[:int(0.9 * R)], 0, 0.35)
for i in range(4): put(out, bubble(380 + 90 * i, 0.08), 0.42 + 0.1 * i, 0.3)
save("tide_sink_1", out, 0.5)
