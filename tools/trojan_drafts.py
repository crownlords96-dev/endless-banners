"""DRAFTS for Yahya to look at (Jan 2 2027), not in the game: a catapult beside each castle, a cave behind a waterfall.
python3 tools/trojan_drafts.py assets/3d/map/trojan      then godot --headless --import --path ."""
import math
import numpy as np
from trojan_blender import *
from trojan_blender import T, RY, RX, RZ, Shape, shade, save, to_object, rock, WOOD, WOOD_D, WOOD_L, ROPE, IRON, PALE
g = np.random.default_rng(7)

def catapult(s):
    """It throws toward +x. The arm stands by itself: it turns round the axle at (0, 1.35, 0)."""
    s.drum(3.3, 3.15, .28, n=28, col=PALE * .9, mat="carve", lip=.05)
    s.M = T(0, .28, 0)
    for b in (-1, 1):
        s.beam((-2.5, .62, b * .95), (2.3, .62, b * .95), .34, .34, WOOD_D)
        s.beam((.35, .7, b * .95), (.35, 2.9, b * .95), .3, .3, WOOD); s.beam((-1.5, .75, b * .95), (.3, 2.5, b * .95), .2, .2, WOOD_L); s.beam((1.9, .75, b * .95), (.4, 2.5, b * .95), .2, .2, WOOD_L)
        s.drum(.3, .3, .2, T(0, 1.05, b * 1.2) @ RX(math.pi / 2 * b), 12, IRON, lip=.03)
        for x in (-1.8, 1.6):
            M = T(x, .5, b * 1.24) @ RX(math.pi / 2); s.drum(.52, .52, .16, M, 16, WOOD_D, mat="wood", lip=.03); s.drum(.56, .56, .1, M @ T(0, .03, 0), 16, IRON, lip=.02); s.drum(.13, .13, .28, M, 8, IRON, lip=.02)
    for x in (-2.35, -1.0, 1.0, 2.15): s.beam((x, .62, -.95), (x, .62, .95), .28, .28, WOOD)
    s.beam((.35, 2.9, -1.25), (.35, 2.9, 1.25), .42, .36, WOOD_D); s.tube([[(.16, 2.9, z), .25, .25] for z in np.linspace(-.5, .5, 5)], 8, ROPE)      # the padded bar the arm strikes
    for k in range(9): s.tube([[(.13 * math.cos(k * .7), 1.05 + .13 * math.sin(k * .7), -.95), .05, .05], [(.13 * math.cos(k * .7 + 2), 1.05 + .13 * math.sin(k * .7 + 2), .95), .05, .05]], 5, ROPE)
    s.tube([[(-2.2, 1.0, z), .12, .12] for z in (-1.2, 1.2)], 8, WOOD)      # the winch and its handles
    for b in (-1, 1):
        for a in range(4): s.beam((-2.2, 1.0, b * 1.25), (-2.2 + .5 * math.cos(a * 1.57 + .4), 1.0 + .5 * math.sin(a * 1.57 + .4), b * 1.25), .07, col=WOOD_L)
    s.M = np.eye(4)
    for x, y, z in ((-1.2, .5, 2.5), (-.55, .5, 2.55), (-1.85, .5, 2.2), (-.9, .5, 2.05), (-1.1, .95, 2.35)): rock(s, x, z, .33, .95, y=y - .1, cuts=7, mat="boulder")

def arm(s):
    """Lies back at rest, its bowl toward -x; turned 75 degrees it strikes the bar."""
    s.beam((.25, 0, 0), (-2.5, .0, 0), .26, .26, WOOD); s.beam((-.2, 0, 0), (-1.5, 0, 0), .34, .2, WOOD_D)
    for x in (-.5, -1.1, -1.9): s.tube([[(x - .07, 0, 0), .2, .2], [(x + .07, 0, 0), .2, .2]], 8, ROPE)
    s.drum(.3, .48, .2, T(-2.75, -.02, 0), 14, WOOD_D, mat="wood", lip=.04); rock(s, -2.75, 0, .36, .95, y=.22, cuts=8, mat="boulder")

def cave(s):
    """A cliff with a way through it along x; the water falls before its western mouth."""
    def r(x, z, q, tall, y=0., mat="boulder"): rock(s, x, z, q, tall, y=y, cuts=10, mat=mat)
    for x in np.arange(-6, 6.1, 2.4):            # both sides of the passage
        for b in (-1, 1):
            r(x + g.uniform(-.3, .3), b * 3.55, 2.1, 1.5, 0, "wet" if x < -2 else "boulder"); r(x, b * 3.1, 1.7, 1.0, 2.5)
            r(x + g.uniform(-.6, .6), b * 5.3, 2.2, g.uniform(.8, 1.2))
    for x in np.arange(-6.2, 6.3, 2.1):           # its roof
        for z in (-1.9, 0, 1.9): r(x + g.uniform(-.3, .3), z, 1.75, .75, 4.3 + g.uniform(0, .4))
    for x, z, q, y in ((-4, 0, 2.6, 5.4), (-1, 1.5, 2.8, 5.2), (2.2, -1, 2.4, 4.9), (4.6, 1, 2.0, 4.4), (0, -2.6, 2.2, 4.4), (-4.6, 3, 2.0, 4.4), (-4.2, -3.2, 2.0, 4.2)): r(x, z, q, .8, y)
    for a in range(13):                            # the pool's edge
        q = math.pi / 2 + a * math.pi / 12; rock(s, -8.6 + math.cos(q) * 3.0, math.sin(q) * 3.6, g.uniform(.4, .75), .7, y=-.15, cuts=7, mat="wet")
    for k in range(18): rock(s, g.uniform(-10, 9), g.choice([-1, 1]) * g.uniform(6.2, 8), g.uniform(.2, .6), .7, cuts=6, mat="boulder")

for n, fn in (("draft_catapult", catapult), ("draft_arm", arm), ("draft_cave", cave)):
    s = Shape(); fn(s); shade(s, floor=n != "draft_arm", reach=3.0, skin=0, deep=.6); save(n, [to_object(s, "f_" + n)])
