#!/usr/bin/env python3
"""The sounds of the Trojan Horse's movements, made with numpy (no samples), three takes each: knees in the
grass and leather, a gulp, hands pressing a chest, the breath that comes back, a roll, a shield that breaks.
  python3 tools/trojan_move_sound.py assets/sfx"""
import os, re, sys
import numpy as np
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "trojan_field_sound.py")).read()
exec(src[:src.index("\nfor v in (1, 2, 3):")])       # the same small tools
g = np.random.default_rng(1452)
u = lambda a, b: g.uniform(a, b)
def voice(f, d, forms):
    """A throat: a buzz at pitch f(t), shaped by a few formants, with breath in it."""
    t = T(d); p = np.cumsum(f(t)) / sr; x = sum(np.sin(TAU * p * k) / k ** 1.1 for k in range(1, 26)) + g.normal(size=len(t)) * .5
    X = np.fft.rfft(x); q = np.fft.rfftfreq(len(t), 1 / sr)
    return np.fft.irfft(X * sum(a / (1 + ((q - c) / w) ** 2) for c, w, a in forms), len(t))

for v in (1, 2, 3):
    # knees and leather
    x = np.zeros(int(.5 * sr))
    for at, k in ((0, .6), (u(.09, .14), .45)):
        add(x, at, thud(u(75, 95), 30), k); t = T(.3); add(x, at, band(len(t), 700, 4200) * hit(t, .02, 17), .14)
    save("tkneel_%d" % v, tail(x, .06), .6)
    # a gulp: a bubble that climbs, the throat closing behind it
    x = np.zeros(int(.42 * sr)); t = T(.13); a, b = u(170, 210), u(430, 540)
    add(x, .03, np.sin(TAU * (a * t + (b - a) * t ** 2 / .26)) * np.sin(np.pi * t / .13) ** 1.5, .8); t = T(.05); add(x, 0, band(len(t), 300, 1500) * np.sin(np.pi * t / .05) ** 2, .12)
    add(x, .17, thud(u(120, 150), 40, .2), .5); t = T(.12); add(x, .2, band(len(t), 900, 3800) * np.sin(np.pi * t / .12) ** 2, .035); save("tgulp_%d" % v, tail(x), .7)
    # hands on a chest: a dull drum, cloth, a little air pushed out
    x = np.zeros(int(.5 * sr)); add(x, 0, thud(u(58, 68), 15, .45), 1.); add(x, .006, thud(u(118, 136), 26, .3), .35); t = T(.2); add(x, 0, band(len(t), 250, 1400) * hit(t, .006, 26), .2)
    t = T(.24); add(x, .06, band(len(t), 600, 1900) * np.sin(np.pi * t / .24) ** 2, .05); save("tpress_%d" % v, tail(x, .06), .85)
    # he breathes again: a sharp breath in, then a low groan
    x = np.zeros(int(1.15 * sr)); t = T(.42); add(x, 0, band(len(t), 800, 3600) * (t / .42) ** 1.6 * np.minimum(1, (.42 - t) / .03), .22)
    f0 = u(112, 134); y = voice(lambda t: f0 * (1.14 - .3 * t / .55) * (1 + .012 * np.sin(TAU * 27 * t)), .55, ((560, 90, 1), (980, 120, .6), (2400, 260, .12)))
    add(x, .5, y / np.abs(y).max() * np.sin(np.pi * T(.55) / .55) ** .8, .6); save("tgasp_%d" % v, tail(x, .05), .7)
    # a roll: cloth in the air, shoulder, back and feet on the ground
    x = np.zeros(int(.85 * sr)); t = T(.34); add(x, 0, band(len(t), 400, 2600) * np.sin(np.pi * t / .34) ** 2, .16)
    for at, f, k in ((.2, 74, .7), (.33, 62, .8), (.56, 96, .55)):
        add(x, at + u(-.02, .02), thud(f * u(.93, 1.07), 22), k); t = T(.2); add(x, at, band(len(t), 800, 4800) * hit(t, .014, 22), .12)
    for i in range(3): add(x, u(.2, .5), ring((u(1100, 1700), u(2500, 3300)), 38, .2), .05)
    save("troll_%d" % v, tail(x, .06), .75)
    # the shield gives way: the blow, the boards split, the rim rings, pieces come down
    x = np.zeros(int(1.5 * sr)); add(x, 0, thud(u(78, 90), 12, .6), 1.); t = T(.25); add(x, 0, band(len(t), 500, 5200) * hit(t, .0008, 20), .5)
    for i in range(14):
        at = .005 + .22 * g.random() ** 1.6; t = T(.07); add(x, at, band(len(t), 900, 4200) * hit(t, .0006, u(60, 110)), u(.15, .5))
    f = u(520, 640); add(x, 0, ring((f, f * 1.83, f * 2.71, f * 4.1), 7, .9), .22)
    for i in range(7):
        at = u(.42, 1.05); f = u(230, 420); add(x, at, ring((f, f * 1.7, f * 2.9), u(26, 40), .25), u(.1, .28) * (1.3 - at))
    save("tshield_break_%d" % v, tail(x, .1), .92)
