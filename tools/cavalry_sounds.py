"""The charge of Cao Cao's horsemen, made for free from the game's own recordings.
Run: python3 tools/cavalry_sounds.py, then import in Godot."""
import pathlib
src = pathlib.Path(__file__).with_name("ship_sounds.py").read_text()
exec(src[:src.index("\nwater, fire, rocks")], globals())          # its helpers only
hoof, neigh, snort, rocks, quake, heavy = (load(n) for n in ("keeper_hoof", "keeper_neigh", "keeper_snort", "boss_rocks_1", "quake_1", "hit_heavy_1"))

def thud(f, t=0.14):      # an iron shoe on packed sand
    k = np.arange(int(t * R)) / R
    return np.sin(2 * np.pi * f * k * (1 - 1.2 * k)) * np.exp(-k * 34) + band(noise(t), 500, 3000) * np.exp(-k * 80) * 0.35

def gallop(t, horses, loud):      # each horse: four quick beats and a gap, in its own time
    out = np.zeros(int((t + 0.4) * R))
    for h in range(horses):
        s = rng.uniform(0, 0.36); step = rng.uniform(0.345, 0.385); f = rng.uniform(62, 105)
        while s < t:
            for j, d in enumerate((0, 0.06, 0.16, 0.215)):
                at = s + d
                if at < t: put(out, thud(f * (1 + 0.09 * j)), at, loud(at) * (0.7, 0.8, 1, 0.9)[j]); put(out, pitch(hoof, 1.2 + 0.1 * (h % 3))[:int(0.16 * R)], at, loud(at) * 0.3)
            s += step
    return out
# far off: the ground begins to hum, then hooves, then a horse
out = np.zeros(int(1.5 * R))
g = gallop(1.05, 5, lambda a: 0.1 + 0.8 * (a / 1.05) ** 1.6); put(out, band(g, 0, 1600), 0, 1.0)
k = np.arange(int(1.2 * R)) / R
put(out, band(noise(1.2), 28, 110) * np.interp(k, [0, 1.05, 1.2], [0.1, 1, 0]), 0, 2.2)
put(out, pitch(neigh, 1.05), 0.35, 0.5)
save("cavalry_come_1", out, 0.8)
# they are here
out = np.zeros(int(1.9 * R))
put(out, gallop(1.35, 6, lambda a: np.interp(a, [0, 0.55, 0.9, 1.35], [0.7, 1, 0.8, 0.15])), 0, 1.0)
k = np.arange(int(1.4 * R)) / R
put(out, band(noise(1.4), 30, 130) * np.interp(k, [0, 0.6, 1.4], [0.6, 1, 0]), 0, 1.8)
put(out, pitch(neigh, 0.9), 0.02, 0.8); put(out, pitch(snort, 1.0), 0.75, 0.5)
save("cavalry_charge_1", out, 0.9)
# over him: a body of horse and iron
out = np.zeros(int(1.3 * R))
put(out, pitch(heavy, 0.6), 0, 1.2); put(out, pitch(quake, 1.1), 0, 0.6); put(out, rocks, 0.05, 0.35)
for i in range(9): put(out, thud(rng.uniform(55, 90), 0.18), 0.02 + 0.05 * i, 1.0 - 0.08 * i)
for i in range(8):
    f = rng.uniform(900, 2600); q = np.arange(int(0.12 * R)) / R
    put(out, (np.sin(2 * np.pi * f * q) + np.sin(2 * np.pi * f * 1.47 * q)) * np.exp(-q * 40), rng.uniform(0, 0.3), 0.16)
save("cavalry_trample_1", out, 0.95)
