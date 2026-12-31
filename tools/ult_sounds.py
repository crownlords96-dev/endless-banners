#!/usr/bin/env python3
"""Sounds of three ultimates: Kusunoki's straw army, Cleopatra's bow and Nile, Selim's battery.
Made like ship_sounds.py from the game's own recordings and noise. Run: python3 tools/ult_sounds.py,
then import in Godot."""
from sfx_kit import *
from sfx_kit import R, rng

boom, quake, heavy, rocks = load("ult_boom_1"), load("quake_1"), load("hit_heavy_1"), load("boss_rocks_1")
fire, bow, water = load("fire_1"), load("bow_1"), load("water_1")
def out(t): return np.zeros(int(t * R))
def sec(t): return np.arange(int(t * R)) / R
def shape(b, pts): return b * np.interp(np.arange(len(b)) / R, [p[0] for p in pts], [p[1] for p in pts])
def drop(f0, f1, t, rate):       # a deep note that falls from f0 to f1
    k = sec(t); return np.sin(2 * np.pi * (f1 * k + (f0 - f1) * (1 - np.exp(-k * rate)) / rate))
def straw(o, n, a, b, g):        # dry stalks rubbing and snapping
    for _ in range(n):
        q = rng.uniform(0.008, 0.05); c = band(noise(q), rng.uniform(1800, 3500), 9500)
        put(o, c * env(len(c), 0.002, q, 1.5), rng.uniform(a, b), g * rng.uniform(0.2, 1.0))

# the army stands up: a rush of straw and wind, wood knocking into place
o = out(1.7); b = band(noise(1.6), 500, 5200); put(o, shape(b, [(0, 0), (0.45, 1), (0.9, 0.6), (1.6, 0)]), 0, 0.45)
straw(o, 170, 0, 1.3, 0.8)
for j in range(11): put(o, crack(rng.uniform(260, 620)), 0.25 + j * 0.07 + rng.uniform(0, 0.03), rng.uniform(0.25, 0.6))
b = band(noise(1.4), 50, 260); put(o, shape(b, [(0, 0), (0.5, 1), (1.4, 0)]), 0, 1.6)
save("straw_rise_1", o, 0.8)
# a volley: nine strings a little apart, then the arrows over the head
o = out(0.9); c = bow[loud(bow, 0.2):][:int(0.5 * R)]
for j in range(9): put(o, pitch(c, rng.uniform(0.85, 1.25)), rng.uniform(0, 0.07), rng.uniform(0.35, 0.7))
b = band(noise(0.7), 1500, 7000); put(o, shape(b, [(0, 0), (0.12, 1), (0.3, 0.6), (0.7, 0)]), 0.05, 0.4)
save("straw_volley_1", o, 0.8)
# straw takes fire all at once: a breath in, then a hard whoosh and dry crackle
o = out(1.6); b = band(noise(0.25), 300, 2500); put(o, shape(b, [(0, 0), (0.25, 1)]), 0, 0.4)
b = band(noise(1.3), 60, 1300); put(o, shape(b, [(0, 0), (0.05, 1), (0.4, 0.6), (1.3, 0)]), 0.24, 1.5)
b = band(noise(1.0), 1200, 7000); put(o, shape(b, [(0, 0), (0.04, 1), (1.0, 0)]), 0.24, 0.35); straw(o, 210, 0.25, 1.5, 1.1)
put(o, fire[loud(fire, 0.8):], 0.24, 0.6)
save("straw_fire_1", o, 0.86)
# and bursts: one deep blast in a string of smaller ones, straw raining down
o = out(3.0); k = sec(1.3); put(o, drop(100, 36, 1.3, 9) * np.exp(-k * 3.4), 0.05, 1.3)
for j in range(9): b = band(noise(0.5), 60, 1400); put(o, b * env(len(b), 0.002, 0.42, 3), j * 0.028 + rng.uniform(0, 0.02), 0.75)
b = band(noise(2.4), 40, 800); put(o, b * env(len(b), 0.004, 2.2, 2.6), 0.04, 1.3); put(o, boom, 0.03, 0.7)
put(o, pitch(fire, 0.8), 0.2, 0.5); straw(o, 260, 0.4, 2.8, 0.6)
save("straw_blast_1", o, 0.92)

# the river wells up: a deep swell, then bubbling water
o = out(2.2); b = band(noise(2.1), 40, 420); put(o, shape(b, [(0, 0), (0.8, 1), (1.4, 0.7), (2.1, 0)]), 0, 1.3)
b = band(noise(2.1), 500, 3600); put(o, shape(b, [(0, 0), (0.7, 0.6), (1.1, 1), (2.1, 0)]), 0, 0.32); put(o, pitch(water, 0.8), 0.35, 0.6)
for j in range(48): put(o, bubble(rng.uniform(180, 760), 0.09), rng.uniform(0.05, 1.8), rng.uniform(0.2, 0.6))
save("nile_rise_1", o, 0.82)
# the bow is drawn: the wood creaks tighter and the string hums
def drawn(t, f0, f1, g):
    o = out(t); k = sec(t); at = 0.05
    while at < t * 0.8:
        q = at / t; put(o, crack(f0 + (f1 - f0) * q, 0.08), at, rng.uniform(0.35, 0.7) * (0.6 + q)); at += 0.085 * (1.2 - 0.7 * q) * rng.uniform(0.8, 1.2)
    ph = 2 * np.pi * np.cumsum(f0 * 0.5 + (f1 - f0) * 0.5 * k / t) / R
    put(o, (np.sin(ph) + 0.4 * np.sin(2 * ph)) * shape(np.ones(len(k)), [(0, 0), (t * 0.75, 1), (t, 0)]), 0, g); return o
save("bow_draw_1", drawn(0.95, 210, 420, 0.35), 0.62)
save("bow_giant_1", drawn(1.3, 120, 300, 0.6), 0.78)
# it lets go: a string as thick as a rope, and a shaft that roars through the air
def shot(t, f, k0, g):
    o = out(t); k = sec(0.6); put(o, np.sin(2 * np.pi * f * k * (1 + 0.15 * np.exp(-k * 30))) * np.exp(-k * 9), 0, 1.1)
    put(o, pitch(bow[loud(bow, 0.2):], k0), 0, 0.9); b = band(noise(t * 0.9), 180, 2600)
    put(o, shape(b, [(0, 0), (t * 0.25, 1), (t * 0.55, 0.45), (t * 0.9, 0)]), 0.03, g); return o
save("arrow_big_1", shot(0.85, 92, 0.7, 0.6), 0.82)
save("arrow_giant_1", shot(1.25, 58, 0.5, 1.0), 0.9)
# the giant one strikes the river: a thud on the bed, the water thrown up and falling back
o = out(2.6); k = sec(0.9); put(o, drop(110, 42, 0.9, 11) * np.exp(-k * 5), 0, 1.3); put(o, pitch(heavy, 0.6), 0, 0.9)
b = band(noise(2.2), 250, 5200); put(o, shape(b, [(0, 0), (0.05, 1), (0.5, 0.5), (1.1, 0.6), (2.2, 0)]), 0.02, 0.6)
put(o, pitch(water, 0.65), 0.08, 0.8); put(o, pitch(water, 0.9), 0.7, 0.4)
for j in range(40): put(o, bubble(rng.uniform(260, 1000)), rng.uniform(0.4, 2.3), rng.uniform(0.15, 0.4))
save("nile_burst_1", o, 0.92)

# the gun comes up: iron wheels grinding on stone
o = out(1.3); b = band(noise(1.2), 60, 500) * (0.6 + 0.4 * np.sin(2 * np.pi * 13 * sec(1.2))); put(o, shape(b, [(0, 0), (0.2, 1), (0.9, 0.8), (1.2, 0)]), 0, 1.2)
for j in range(9): put(o, crack(rng.uniform(140, 330), 0.14), 0.08 + j * 0.12, rng.uniform(0.3, 0.7))
def iron(f, t=0.5):
    k = sec(t); return sum(a * np.sin(2 * np.pi * f * m * k) * np.exp(-k * d) for m, a, d in [(1, 1, 9), (2.71, 0.6, 13), (5.2, 0.35, 20), (8.1, 0.2, 30)])
put(o, iron(310), 0.98, 0.8)
save("cannon_roll_1", o, 0.75)
# a shot: a dry crack and a short deep boom
for i in range(2):
    o = out(1.5); k = sec(0.8); put(o, drop(150 - 20 * i, 46, 0.8, 16) * np.exp(-k * 6), 0, 1.3)
    b = band(noise(0.25), 900, 9000); put(o, b * env(len(b), 0.001, 0.14, 3), 0, 0.8)
    b = band(noise(1.3), 50, 900); put(o, b * env(len(b), 0.002, 1.1, 3), 0, 1.2); put(o, boom, 0.01, 0.5); put(o, iron(240 + 40 * i, 0.4), 0.02, 0.25)
    save(f"cannon_fire_{i+1}", o, 0.88)
# the last one is charged: a rising roar, sparks, the iron starts to sing
o = out(1.55); k = sec(1.5); b = band(noise(1.5), 60, 900); put(o, b * (k / 1.5) ** 1.8, 0, 1.4)
ph = 2 * np.pi * np.cumsum(70 + 150 * (k / 1.5) ** 2) / R; put(o, (np.sin(ph) + 0.5 * np.sin(1.5 * ph)) * (k / 1.5) ** 1.5, 0, 0.5)
for j in range(70):
    at = 1.5 * rng.uniform(0, 1) ** 0.6; c = band(noise(0.012), 2000, 9500); put(o, c * env(len(c), 0.001, 0.011), at, 0.9)
save("cannon_charge_1", o, 0.8)
# and fired: twice as deep, with the roar of the ball climbing
o = out(2.4); k = sec(1.4); put(o, drop(130, 30, 1.4, 9) * np.exp(-k * 2.8), 0, 1.5)
b = band(noise(0.3), 700, 9000); put(o, b * env(len(b), 0.001, 0.2, 3), 0, 0.8); b = band(noise(2.2), 40, 1000); put(o, b * env(len(b), 0.003, 2.0, 2.6), 0, 1.4)
put(o, pitch(boom, 0.8), 0, 0.7); b = band(noise(1.4), 200, 1800); put(o, shape(b, [(0, 0), (0.4, 1), (1.4, 0)]), 0.2, 0.45); put(o, iron(150, 0.8), 0.02, 0.3)
save("cannon_giant_1", o, 0.94)
# it lands: the ground gives way, stones and fire
o = out(3.6); k = sec(2.0); put(o, drop(90, 26, 2.0, 7) * np.exp(-k * 2.0), 0, 1.6)
b = band(noise(3.0), 35, 700); put(o, b * env(len(b), 0.004, 2.8, 2.4), 0, 1.6); b = band(noise(0.5), 700, 8000); put(o, b * env(len(b), 0.002, 0.35, 3), 0, 0.5)
put(o, boom, 0, 0.8); put(o, pitch(quake, 0.8), 0.05, 0.7); put(o, rocks, 0.3, 0.6); put(o, pitch(rocks, 0.75), 0.9, 0.4); put(o, pitch(fire, 0.7), 0.15, 0.6)
save("cannon_quake_1", o, 0.95)
