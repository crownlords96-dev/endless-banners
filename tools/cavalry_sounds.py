"""The charge of Cao Cao's horsemen: real-sounding horses (tools/cavalry_src, Higgsfield sound
effects; Yahya did not like the first, made-up neigh) mixed with the game's own blows.
Run: python3 tools/cavalry_sounds.py, then import in Godot."""
import pathlib
here = pathlib.Path(__file__)
src = here.with_name("ship_sounds.py").read_text()
exec(src[:src.index("\nwater, fire, rocks")], globals())          # its helpers only
neigh, snort, gallop, far = (load("../../tools/cavalry_src/" + n) for n in ("neigh", "snort", "gallop", "far"))
rocks, quake, heavy = (load(n) for n in ("boss_rocks_1", "quake_1", "hit_heavy_1"))

def cut(x, a, b): return x[int(a * R):int(b * R)]
def shape(x, *pts):      # volume over time: (second, level), ...
    return x * np.interp(np.arange(len(x)) / R, [p[0] for p in pts], [p[1] for p in pts])

# the ground hums, hooves come nearer; the first horse neighs, and the cry runs on into the charge
out = np.zeros(int(2.4 * R))
put(out, shape(cut(far, 0.6, 2.0), (0, 0.05), (0.95, 1), (1.4, 0)), 0, 0.8)
put(out, shape(band(cut(gallop, 0, 1.4), 0, 2500), (0, 0), (0.95, 0.8), (1.4, 0)), 0, 0.8)
put(out, shape(cut(neigh, 0.26, 2.15), (0, 0), (0.02, 1), (1.5, 0.9), (1.89, 0)), 0.4, 1.0)
save("cavalry_come_1", out, 0.85)
# they are here: hooves all round, then away
out = np.zeros(int(1.9 * R))
put(out, shape(cut(gallop, 0.9, 2.75), (0, 0.6), (0.5, 1), (0.95, 0.9), (1.8, 0)), 0, 1.3)
put(out, shape(band(cut(far, 1.0, 2.8), 0, 300), (0, 0.5), (0.6, 1), (1.8, 0)), 0, 0.5)
put(out, cut(snort, 0.1, 1.2), 0.75, 0.35)
save("cavalry_charge_1", out, 0.9)
# over him: a body of horse and iron
out = np.zeros(int(1.3 * R))
put(out, pitch(heavy, 0.6), 0, 1.2); put(out, pitch(quake, 1.1), 0, 0.5); put(out, rocks, 0.05, 0.3)
put(out, shape(cut(gallop, 1.6, 2.6), (0, 1), (0.4, 0.8), (1.0, 0)), 0, 0.9)
for i in range(8):
    f = rng.uniform(900, 2600); q = np.arange(int(0.12 * R)) / R
    put(out, (np.sin(2 * np.pi * f * q) + np.sin(2 * np.pi * f * 1.47 * q)) * np.exp(-q * 40), rng.uniform(0, 0.3), 0.12)
save("cavalry_trample_1", out, 0.95)
