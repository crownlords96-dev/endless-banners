#!/usr/bin/env python3
"""Sounds of four ultimates: Liu Che's storm, Constantine's Greek fire, Sejong's night and sun,
Eulji's flood. Made like ult_sounds.py from the game's own recordings and noise.
Run: python3 tools/sky_sounds.py, then import in Godot."""
from sfx_kit import *
from sfx_kit import R, rng

boom, quake, rocks = load("ult_boom_1"), load("quake_1"), load("boss_rocks_1")
thunder, thunder2, fire, water, gong = load("thunder_1"), load("thunder_2"), load("fire_1"), load("water_1"), load("gong_1")
sea, splash, clank = load("sea_in_1"), load("water_splash_1"), load("cannon_roll_1")
def out(t): return np.zeros(int(t * R))
def sec(t): return np.arange(int(t * R)) / R
def shape(b, pts): return b * np.interp(np.arange(len(b)) / R, [p[0] for p in pts], [p[1] for p in pts])
def drop(f0, f1, t, rate):       # a deep note that falls from f0 to f1
    k = sec(t); return np.sin(2 * np.pi * (f1 * k + (f0 - f1) * (1 - np.exp(-k * rate)) / rate))
def bell(f, t, d):               # a clear small bell
    k = sec(t); return sum(a * np.sin(2 * np.pi * f * m * k) * np.exp(-k * d * q) for m, a, q in [(1, 1, 1), (2.0, 0.4, 1.6), (3.01, 0.25, 2.4), (4.2, 0.12, 3.5)])
def gust(t, lo, hi, wob):        # wind that breathes
    b = band(noise(t), lo, hi); k = sec(t); return b[:len(k)] * (0.65 + 0.35 * np.sin(2 * np.pi * wob * k + 1.0))

# the clouds wind up: wind rising from low to high, a far roll of thunder
o = out(1.9); put(o, shape(gust(1.8, 60, 500, 1.3), [(0, 0), (0.9, 1), (1.8, 0.2)]), 0, 1.4)
put(o, shape(gust(1.6, 500, 2600, 2.1), [(0, 0), (1.0, 0.8), (1.6, 0)]), 0.2, 0.5)
put(o, band(pitch(thunder, 0.62), 30, 420)[:int(1.7 * R)], 0.1, 1.1); save("storm_rise_1", o, 0.8)
# the sword comes down through the air: a falling howl, iron singing
o = out(0.5); k = sec(0.42); ph = 2 * np.pi * np.cumsum(900 - 1500 * k) / R
put(o, np.sin(ph) * (k / 0.42) ** 1.5, 0, 0.35); b = band(noise(0.45), 700, 6000); put(o, shape(b, [(0, 0), (0.24, 1), (0.45, 0)]), 0, 0.9); save("sky_fall_1", o, 0.8)
# and stands: the ground splits, the blade rings on
o = out(3.0); k = sec(1.8); put(o, drop(110, 28, 1.8, 8) * np.exp(-k * 2.4), 0, 1.6); put(o, boom, 0, 0.7); put(o, pitch(quake, 0.85), 0.02, 0.6); put(o, rocks, 0.15, 0.6)
k = sec(2.6); ring = sum(a * np.sin(2 * np.pi * f * k + i) * np.exp(-k * d) for i, (f, a, d) in enumerate([(233, 1, 1.6), (236, 0.7, 1.7), (631, 0.7, 2.4), (1190, 0.45, 3.4), (1880, 0.25, 5)]))
put(o, ring, 0.01, 0.45); b = band(noise(0.2), 1500, 9000); put(o, b * env(len(b), 0.001, 0.12, 3), 0, 0.7); save("sword_quake_1", o, 0.95)
# a bolt right here: the crack first, then the roll
for i, t in enumerate([thunder, thunder2]):
    o = out(1.7); put(o, t[loud(t, 0.4):][:int(1.6 * R)], 0.03, 0.9)
    for j in range(5):
        c = band(noise(0.05), 1200, 10000); put(o, c * env(len(c), 0.0005, 0.045, 2), j * 0.018 + rng.uniform(0, 0.01), 1.1 - j * 0.15)
    k = sec(0.9); put(o, drop(95, 34, 0.9, 10) * np.exp(-k * 4), 0.01, 0.9); f = np.linspace(1, 0, len(o)) ** 1.3; save(f"storm_bolt_{i+1}", o * f, 0.9)
# far away, behind the walls
for i, t in enumerate([thunder, thunder2]):
    x = band(pitch(t, 0.7 - 0.08 * i), 30, 480)[:int(2.4 * R)]; n = len(x) / R
    save(f"storm_far_{i+1}", shape(x, [(0, 0), (0.25, 1), (n * 0.6, 0.6), (n, 0)]), 0.55)
# the sword goes home and the wind falls
o = out(1.4); b = band(noise(1.2), 400, 4200); put(o, shape(b, [(0, 0), (0.55, 1), (1.2, 0)]), 0, 0.7); put(o, shape(gust(1.3, 60, 420, 1.6), [(0, 0.8), (1.3, 0)]), 0, 1.2)
k = sec(1.1); put(o, np.sin(2 * np.pi * np.cumsum(260 + 520 * k) / R) * np.sin(np.pi * k / 1.1) ** 2, 0, 0.25); save("storm_out_1", o, 0.7)

# Greek fire leaves the tower: the arm knocks, a roaring breath
o = out(1.2); put(o, crack(190, 0.2), 0, 0.9); put(o, crack(120, 0.25), 0.05, 0.8)
b = band(noise(1.1), 90, 1300); put(o, shape(b, [(0, 0), (0.09, 1), (0.4, 0.7), (1.1, 0)]), 0.05, 1.3)
b = band(noise(0.9), 1300, 6500); put(o, shape(b, [(0, 0), (0.12, 1), (0.9, 0)]), 0.05, 0.4); save("greek_throw_1", o, 0.8)
# the pot bursts, the oil catches with a deep whoomp and goes on burning
o = out(2.4); b = band(noise(0.12), 2200, 9500); put(o, b * env(len(b), 0.001, 0.1, 2), 0, 0.6)
for j in range(9): put(o, bell(rng.uniform(1500, 3600), 0.12, 32), rng.uniform(0, 0.09), 0.18)
k = sec(0.9); put(o, drop(120, 42, 0.9, 9) * np.exp(-k * 4), 0.02, 1.2); b = band(noise(1.6), 60, 1100); put(o, b * env(len(b), 0.05, 1.4, 2.2), 0.02, 1.5)
put(o, fire[:int(2.2 * R)], 0.08, 0.6); save("greek_land_1", o, 0.88)

# night falls: a low bowl, and stars coming out one by one
o = out(2.6); k = sec(2.5); put(o, (np.sin(2 * np.pi * 110 * k) + 0.6 * np.sin(2 * np.pi * 110.9 * k) + 0.5 * np.sin(2 * np.pi * 165 * k)) * np.minimum(1, k / 0.35) * np.exp(-k * 1.1), 0, 0.8)
put(o, shape(gust(2.2, 200, 1400, 0.9), [(0, 0), (0.8, 1), (2.2, 0)]), 0, 0.3)
for j, f in enumerate([1175, 1568, 1319, 2093, 1760, 2349, 2637]): put(o, bell(f, 0.9, 6), 0.35 + j * 0.24 + rng.uniform(0, 0.05), 0.2)
save("night_fall_1", o, 0.72)
# every twelfth of the hour: one star, one drop of the water clock
for i, f in enumerate([1568, 1760, 2093]):
    o = out(0.7); put(o, bell(f, 0.65, 8), 0.01, 0.8); put(o, bubble(520 + 60 * i, 0.07), 0, 0.5); save(f"star_tick_{i+1}", o, 0.5)
# the sun is born: a swelling golden chord with a roar under it
o = out(1.75); k = sec(1.7); g = (k / 1.7) ** 1.6
for f, a in [(147, 1), (220, 0.8), (294, 0.7), (370, 0.55), (440, 0.5), (587, 0.35), (880, 0.2)]:
    put(o, a * np.sin(2 * np.pi * f * k * 1.0 + 0.5 * np.sin(2 * np.pi * 5 * k)) * g, 0, 0.5)
b = band(noise(1.7), 80, 1200)[:len(k)]; put(o, b * g, 0, 1.0); save("sun_rise_1", o, 0.75)
# and comes down: gong, blast, a long bright fire
o = out(3.4); put(o, gong[:int(3.3 * R)], 0, 0.8); put(o, boom, 0, 0.8); k = sec(1.6); put(o, drop(130, 32, 1.6, 8) * np.exp(-k * 2.6), 0, 1.5)
b = band(noise(2.6), 300, 7000); put(o, b * env(len(b), 0.004, 2.2, 3), 0, 0.7); put(o, pitch(fire, 0.75)[:int(3.0 * R)], 0.05, 0.5)
for f in [587, 740, 880, 1175]: put(o, bell(f, 2.4, 1.8), 0, 0.22)
save("sun_strike_1", o, 0.95)

# the river gives way: a deep roar that grows, stones rolling in it
o = out(1.5); k = sec(1.45); b = band(noise(1.45), 40, 700)[:len(k)]; put(o, b * (0.15 + 0.85 * (k / 1.45) ** 1.4), 0, 1.6)
b = band(noise(1.45), 700, 5200)[:len(k)]; put(o, b * (k / 1.45) ** 2.2, 0, 0.6); put(o, pitch(rocks, 0.7)[:int(1.3 * R)], 0.1, 0.35)
for j in range(26): put(o, bubble(rng.uniform(180, 520), 0.09), rng.uniform(0.1, 1.35), rng.uniform(0.15, 0.4))
save("flood_rise_1", o, 0.85)
# the wave breaks over him
o = out(3.0); k = sec(1.2); put(o, drop(85, 30, 1.2, 9) * np.exp(-k * 3), 0, 1.4); b = band(noise(2.8), 60, 1500); put(o, b * env(len(b), 0.006, 2.6, 2.2), 0, 1.5)
b = band(noise(2.2), 1500, 8500); put(o, b * env(len(b), 0.01, 1.9, 2.6), 0.02, 0.8); put(o, splash, 0.02, 0.7); put(o, pitch(splash, 0.7), 0.2, 0.6); put(o, water, 0.1, 0.5)
for j in range(40): put(o, bubble(rng.uniform(250, 900), 0.07), 0.3 + 2.2 * rng.uniform(0, 1) ** 1.5, rng.uniform(0.1, 0.35))
save("flood_break_1", o, 0.93)
