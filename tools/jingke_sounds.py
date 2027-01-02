"""The sounds of Jing Ke's two ultimates, made for free from the game's own recordings and made
noise. Run: python3 tools/jingke_sounds.py, then import in Godot."""
import pathlib
src = pathlib.Path(__file__).with_name("ship_sounds.py").read_text()
exec(src[:src.index("\nwater, fire, rocks")], globals())          # its helpers only
water, wind, ice, boom, heavy, rocks = (load(n + "_1") for n in ("water", "wind", "ice", "ult_boom", "hit_heavy", "boss_rocks"))

def ring(f, t, d=5.0):       # steel
    k = np.arange(int(t * R)) / R
    return sum(a * np.sin(2 * np.pi * f * m * k) * np.exp(-k * d * (0.6 + m * 0.4)) for m, a in [(1, 0.5), (2.76, 0.35), (5.4, 0.2), (8.9, 0.08)])
def shape(x, pts, vals): return x * np.interp(np.arange(len(x)) / R, pts, vals)

# a heavy roll of parchment runs open: dry crackle over a low rumble
out = np.zeros(int(1.0 * R))
put(out, shape(band(noise(0.75), 60, 260), [0, 0.1, 0.55, 0.75], [0, 1, 0.8, 0]), 0, 1.2)
p = band(noise(0.75), 1400, 7500); g = (rng.random(len(p) // 90 + 1) ** 5).repeat(90)[:len(p)]
put(out, shape(p * g, [0, 0.08, 0.6, 0.75], [0, 1, 1, 0]), 0, 2.4)
put(out, shape(band(noise(0.25), 900, 6000), [0, 0.03, 0.25], [0, 1, 0]), 0.58, 0.5)
save("map_roll_1", out)
# the dagger comes out of it
out = np.zeros(int(1.3 * R))
put(out, shape(band(noise(0.45), 2500, 12000), [0, 0.3, 0.45], [0.1, 1, 0]), 0, 0.7); put(out, ring(620, 1.1, 3.0), 0.16, 0.8)
save("map_blade_1", out, 0.7)
# and nails it to the ground
out = np.zeros(int(1.9 * R))
put(out, pitch(boom, 0.85), 0, 1.0); put(out, pitch(heavy, 0.7), 0, 0.8); put(out, ring(410, 1.5, 2.4), 0.02, 0.7); put(out, rocks, 0.08, 0.5)
save("map_nail_1", out, 0.9)
# the wind of the Yi: a howl that climbs
out = np.zeros(int(2.9 * R)); k = np.arange(int(2.8 * R)) / R
n0 = noise(2.8); how = np.zeros(len(k)); hop = 2048
for i in range(0, len(k) - hop * 2, hop):       # a narrow band that wanders
    c = 420 + 260 * np.sin(i / R * 2.1) + 130 * i / R
    how[i:i + hop * 2] += band(n0[i:i + hop * 2], c * 0.86, c * 1.16) * np.hanning(hop * 2)
put(out, shape(how, [0, 0.8, 2.2, 2.8], [0, 1, 1, 0]), 0, 2.2); put(out, shape(np.resize(wind, len(k)), [0, 0.8, 2.2, 2.8], [0, 1, 0.8, 0]), 0, 0.5)
save("yi_wind_1", out, 0.7)
# the river runs in
out = np.zeros(int(1.1 * R)); w = np.resize(water, R)
put(out, shape(w, [0, 0.3, 0.8, 1.0], [0, 1, 0.7, 0]), 0, 1.0)
save("yi_river_1", out, 0.6)
# and freezes: many small cracks that run outwards
for j in range(2):
    out = np.zeros(int(1.0 * R)); put(out, pitch(ice, 1.0 + 0.1 * j), 0, 0.7)
    for i in range(26): put(out, crack(rng.uniform(900, 4200), 0.07), 0.02 + 0.7 * (i / 26) ** 1.5 + rng.uniform(0, 0.02), rng.uniform(0.2, 0.6))
    save(f"yi_freeze_{j + 1}", out, 0.7)
# all the knives at once
out = np.zeros(int(0.9 * R))
for i in range(14): put(out, shape(band(noise(0.2), 1800 + 200 * i, 7000 + 300 * i), [0, 0.08, 0.2], [0, 1, 0]), 0.02 * i, 0.35); put(out, ring(rng.uniform(900, 1900), 0.5, 11), 0.05 + 0.02 * i, 0.12)
save("yi_knives_1", out, 0.75)
# ice and steel meet
out = np.zeros(int(1.8 * R)); put(out, boom, 0, 0.9); put(out, pitch(ice, 0.7), 0, 1.0); put(out, pitch(ice, 1.3), 0.12, 0.6)
for i in range(16): put(out, ring(rng.uniform(1400, 3800), 0.6, 9), 0.03 + abs(rng.normal(0, 0.3)), rng.uniform(0.06, 0.2))
save("yi_burst_1", out, 0.9)
