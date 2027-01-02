"""The sounds of Ta'abbata's two ultimates, made for free from the game's own recordings and made
noise. Run: python3 tools/taabbata_sounds.py, then import in Godot."""
import pathlib
src = pathlib.Path(__file__).with_name("jingke_sounds.py").read_text()
exec(src[:src.index("\n# a heavy roll of parchment")].replace("__file__", repr(__file__)), globals())     # its helpers only

def howl(t, base, swing, rise=0.0, w=0.13):
    n0 = noise(t); k = len(n0); out = np.zeros(k); hop = 2048
    for i in range(0, k - hop * 2, hop):
        c = base + swing * np.sin(i / R * 2.6) + rise * i / R
        out[i:i + hop * 2] += band(n0[i:i + hop * 2], c * (1 - w), c * (1 + w)) * np.hanning(hop * 2)
    return out
def whip(t, lo, hi): return shape(band(noise(t), lo, hi), [0, t * 0.55, t], [0, 1, 0])

# night falls: a low breath, far crickets
out = np.zeros(int(1.5 * R)); put(out, shape(howl(1.4, 190, 40), [0, 0.5, 1.4], [0, 1, 0]), 0, 2.0)
k = np.arange(int(1.3 * R)) / R; put(out, np.sin(2 * np.pi * 4300 * k) * (np.sin(2 * np.pi * 27 * k) > 0.2) * np.sin(np.pi * k / 1.3) ** 2, 0.1, 0.05)
save("raid_night_1", out, 0.55)
# feet in the sand, faster than can be counted, going round from ear to ear
out = np.zeros(int(1.5 * R))
for i in range(30): put(out, whip(0.07, 500, 3800) * (0.55 + 0.45 * np.sin(i * 0.45)), 0.045 * i, 0.5); put(out, whip(0.06, 70, 240), 0.045 * i, 0.9)
put(out, shape(howl(1.4, 800, 260), [0, 0.2, 1.2, 1.4], [0, 1, 1, 0]), 0, 0.9); save("raid_run_1", out, 0.7)
for j in range(3):
    out = np.zeros(int(0.5 * R))
    for i in range(4): put(out, whip(0.07, 1500 + 300 * j, 9000), 0.045 * i, 0.5)
    put(out, whip(0.09, 200, 1500), 0.2, 1.3); put(out, ring(900 + 170 * j, 0.3, 12), 0.2, 0.25); save(f"raid_knife_{j + 1}", out, 0.55)
out = np.zeros(int(0.5 * R)); put(out, shape(howl(0.45, 260, 20, 200), [0, 0.1, 0.45], [0, 1, 0]), 0, 2.0); put(out, ring(1250, 0.4, 5), 0.05, 0.12); save("raid_hush_1", out, 0.4)
out = np.zeros(int(0.5 * R)); put(out, whip(0.24, 700, 9000), 0, 1.0); put(out, whip(0.3, 90, 400), 0, 1.2); save("raid_pass_1", out, 0.8)
out = np.zeros(int(1.5 * R)); put(out, ring(700, 1.3, 3.0), 0, 0.7); put(out, ring(940, 1.2, 3.4), 0.05, 0.5); put(out, pitch(boom, 1.1), 0, 0.7); put(out, whip(0.16, 2500, 12000), 0, 0.8); save("raid_cut_1", out, 0.9)

# the ghoul
out = np.zeros(int(2.1 * R)); put(out, shape(howl(2.0, 330, 130, 60), [0, 0.8, 2.0], [0, 1, 0]), 0, 2.0); put(out, shape(howl(2.0, 720, 200), [0, 1.0, 2.0], [0, 1, 0]), 0, 0.7); save("ghoul_wind_1", out, 0.6)
out = np.zeros(int(1.3 * R)); put(out, shape(band(noise(1.1), 45, 190), [0, 0.3, 0.9, 1.1], [0, 1, 0.8, 0]), 0, 1.5); put(out, shape(band(noise(1.1), 700, 5200), [0, 0.4, 1.1], [0, 1, 0]), 0, 0.45); put(out, pitch(rocks, 0.7), 0.1, 0.6); save("ghoul_rise_1", out, 0.8)
t = 1.3; k = np.arange(int(t * R)) / R; f = 78 + 34 * np.sin(np.pi * k / t) + 5 * np.sin(2 * np.pi * 23 * k); ph = 2 * np.pi * np.cumsum(f) / R
v = np.tanh(3.2 * (((ph / (2 * np.pi)) % 1) * 2 - 1 + 0.5 * np.sin(ph * 0.5))) * (0.65 + 0.35 * band(noise(t), 20, 70)[:len(k)] * 4).clip(0.1, 1.4)      # a throat
r = band(v, 260, 620) * 1.0 + band(v, 950, 1500) * 0.8 + band(v, 60, 240) * 0.8 + band(noise(t), 1500, 4500) * 0.25
out = np.zeros(int(1.5 * R)); put(out, shape(r, [0, 0.07, 0.7, t], [0, 1, 0.8, 0]), 0, 1.0); save("ghoul_roar_1", out, 0.85)
out = np.zeros(int(1.5 * R)); put(out, pitch(boom, 0.8), 0, 1.0); put(out, rocks, 0.02, 0.7); put(out, shape(band(noise(0.7), 500, 5000), [0, 0.03, 0.7], [0, 1, 0]), 0, 0.6); save("ghoul_slam_1", out, 0.9)
out = np.zeros(int(1.3 * R)); put(out, whip(0.2, 1200, 12000), 0, 1.0); put(out, ring(820, 1.1, 2.6), 0.07, 0.6); save("ghoul_cut_1", out, 0.8)
out = np.zeros(int(0.8 * R)); put(out, shape(r[:int(0.6 * R)], [0, 0.1, 0.6], [0, 0.8, 0]), 0, 0.5); put(out, shape(band(noise(0.7), 100, 900), [0, 0.5, 0.7], [0, 1, 0]), 0, 1.0); save("ghoul_fall_1", out, 0.6)
out = np.zeros(int(2.1 * R)); put(out, pitch(boom, 0.7), 0, 1.0); put(out, pitch(rocks, 0.8), 0.03, 0.9); put(out, shape(band(noise(1.7), 800, 6500), [0, 0.05, 0.5, 1.7], [0, 1, 0.5, 0]), 0.04, 0.7); save("ghoul_burst_1", out, 0.9)
