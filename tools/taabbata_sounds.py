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

# the khanjar under the floor
out = np.zeros(int(1.3 * R)); put(out, shape(band(noise(1.2), 35, 150), [0, 0.9, 1.2], [0, 1, 0.5]), 0, 1.8); put(out, shape(band(noise(1.2), 900, 4200) * (np.sin(np.arange(int(1.2 * R)) / R * 2 * np.pi * 17) > 0.3), [0, 1.0, 1.2], [0, 1, 0]), 0, 0.25); save("khanjar_rumble_1", out, 0.7)
out = np.zeros(int(1.5 * R)); put(out, pitch(boom, 0.9), 0, 1.0); put(out, rocks, 0.0, 0.9); put(out, whip(0.2, 1500, 12000), 0, 0.8); put(out, ring(430, 1.2, 2.6), 0.03, 0.55); save("khanjar_burst_1", out, 0.9)
out = np.zeros(int(0.9 * R))
for i in range(3): put(out, whip(0.24, 180 + 60 * i, 2600 + 500 * i), 0.19 * i, 1.0)
put(out, pitch(rocks, 1.1), 0, 0.35); save("khanjar_turn_1", out, 0.7)
out = np.zeros(int(0.8 * R)); put(out, ring(980, 0.7, 3.5), 0, 0.5); put(out, ring(1470, 0.6, 4.5), 0.06, 0.3); save("khanjar_hush_1", out, 0.4)
out = np.zeros(int(0.35 * R)); put(out, shape(band(noise(0.3), 300, 7000), [0, 0.2, 0.3], [0, 1, 0.2]), 0, 1.0); save("khanjar_fall_1", out, 0.7)
out = np.zeros(int(2.1 * R)); put(out, pitch(boom, 0.65), 0, 1.0); put(out, pitch(rocks, 0.75), 0.02, 0.9); put(out, ring(310, 1.9, 1.6), 0.0, 0.7); put(out, ring(465, 1.6, 2.2), 0.02, 0.4); save("khanjar_land_1", out, 0.95)
