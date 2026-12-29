"""Neon City scenery: deep indigo blocks, thin neon seams.   python tools/models/neon_city.py

Every prop stands on y=0 at the origin and shows its best side to -Z.
CaveArch, WallDrip and Gate have their back on z=0 (the wall) and stick out towards -Z.
WallDrip is 14 tall: its flat top is y=14, its lowest tip y=0.
"""
import collections
import pathlib
import sys

import numpy as np

from sculpt import Mesh, figure, hit, png, render, v

OUT = pathlib.Path(__file__).resolve().parents[2] / "assets" / "neon_city"
DEEP, BODY, LIGHT = (82, 58, 150), (122, 98, 218), (176, 160, 255)
CYAN, PINK = (0, 235, 255), (255, 60, 220)
TEAL, TEAL_LOW = (38, 200, 196), (20, 128, 168)
SHELL, SHELL_MID, SHELL_LOW = (240, 240, 255), (188, 198, 255), (128, 138, 236)
DIRT, GRASS = (132, 82, 54), (66, 196, 30)  # Meadow's own colours, for the Gate

PALETTE = {
    "GroundA": (88, 66, 204), "GroundB": (64, 48, 160),
    "WallA": (44, 40, 108), "WallB": (34, 30, 86),
    "Hill": (56, 42, 136),
    "SkyTop": (38, 26, 104), "SkyHorizon": (236, 112, 214),
    "Ambient": (134, 122, 184), "Fog": (150, 92, 190),
}


# BUILDING BLOCKS ----------------------------------------------------------------
def turn(p, degrees, at=(0, 0, 0)):
    """Turns points around the upright line through `at`."""
    a = np.radians(degrees)
    m = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    return (np.asarray(p, float)) @ m.T + v(*at)


def ring(y, hx, hz, cut, at=(0, 0), spin=0., slope=(0., 0.)):
    """A box outline with cut corners, counter-clockwise from above. Uneven when `cut` is a list."""
    c = [cut] * 4 if np.isscalar(cut) else cut
    p = [(hx, hz - c[0]), (hx, -hz + c[1]), (hx - c[1], -hz), (-hx + c[2], -hz),
         (-hx, -hz + c[2]), (-hx, hz - c[3]), (-hx + c[3], hz), (hx - c[0], hz)]
    return [turn(v(x, y + slope[0] * x + slope[1] * z, z), spin, (at[0], 0, at[1])) for x, z in p]


def block(m, levels, at=(0, 0), spin=0., slope=(0., 0.)):
    """Stacked outlines (y, half x, half z, cut); only the top one follows `slope`."""
    last = len(levels) - 1
    m.loft([ring(*l, at=at, spin=spin, slope=slope if i == last else (0, 0)) for i, l in enumerate(levels)])


def brick(m, lo, hi, bevel, way="-z", spin=0., at=(0, 0, 0), skew=0., plain=False):
    """A box whose far end (towards `way`) is bevelled. `skew` slides that end up or along.
    `plain` slopes straight from back to front, for half the triangles."""
    lo, hi = v(*lo), v(*hi)
    k = {"x": 0, "y": 1, "z": 2}[way[-1]]
    near, far = (hi[k], lo[k]) if way[0] == "-" else (lo[k], hi[k])
    i, j = [n for n in range(3) if n != k]
    b = min(bevel, (hi[i] - lo[i]) * .45, (hi[j] - lo[j]) * .45)
    shoulder = far + (near - far) * min(.5, b / abs(near - far))
    rings = []
    for depth, inset in ((near, 0), (shoulder, 0), (far, b)):
        r = []
        for a, c in ((lo[i] + inset, lo[j] + inset), (hi[i] - inset, lo[j] + inset),
                     (hi[i] - inset, hi[j] - inset), (lo[i] + inset, hi[j] - inset)):
            p = v(0, 0, 0); p[i], p[j], p[k] = a, c + (skew if inset else 0), depth
            r.append(p)
        rings.append(r)
    if plain:
        rings = [rings[0], rings[2]]
    faces = [rings[0], rings[-1]]
    for a, c in zip(rings, rings[1:]):
        faces += [[a[n], a[(n + 1) % 4], c[(n + 1) % 4], c[n]] for n in range(4)]
    m.solid([[turn(p, spin, at) for p in f] for f in faces])


def strip(m, path, wide, thick, face):
    """A thin square-edged seam along a path. `face` is outward: one way, or one per point."""
    path, rings = [v(*p) for p in path], []
    for n, p in enumerate(path):
        out = v(*(face[n] if np.ndim(face) == 2 else face)); out = out / np.linalg.norm(out)
        a, b = path[max(n - 1, 0)], path[min(n + 1, len(path) - 1)]
        side = np.cross(b - a, out); side = side / np.linalg.norm(side)
        w = (wide[n] if np.ndim(wide) else wide) / 2
        rings.append([p - side * w - out * thick * .6, p - side * w * .7 + out * thick, p + side * w * .7 + out * thick, p + side * w - out * thick * .6])
    m.skin(rings)


def prism(m, outline, z0, z1, bevel):
    """An outline in the XY plane pushed through z0..z1, both faces bevelled inwards."""
    p = np.array(outline, float); c = p.mean(0)
    span = np.abs(p - c).max(0)
    small = c + (p - c) * (1 - bevel / span)
    rings = [[v(x, y, z) for x, y in o] for o, z in ((small, z0), (p, z0 + bevel), (p, z1 - bevel), (small, z1))]
    m.skin(rings)


def kit(prefix, **colors):
    """Named meshes, one per colour. A name starting with Glow is neon."""
    return {k: Mesh(prefix + k, c, "Neon" if k.startswith("Glow") else "Stud") for k, c in colors.items()}


# TALL PROPS ----------------------------------------------------------------------
def tower():
    k = kit("Tower", Deep=DEEP, Body=BODY, Light=LIGHT, Glow=CYAN)
    d, b, l, g = k.values()
    # Three shifted boxes, each a bit lighter, each ending in a hard ledge.
    block(d, [(0, 6.5, 6.5, .9), (1.6, 6.5, 6.5, .9), (1.6, 5.5, 5.5, .9), (11, 5.2, 5.2, .9), (11, 6.2, 6.2, 1), (12.6, 6.2, 6.2, 1)])
    block(b, [(12.6, 4.6, 4.6, .8), (23, 4.2, 4.2, .8), (23, 5, 5, .9), (24.4, 5, 5, .9)], at=(.9, .5))
    block(l, [(24.4, 3.2, 3.2, .6), (29.4, 2.9, 2.9, .6)], at=(1.6, .8), slope=(.75, 0))
    # A lower shoulder block leans on one side, so no two sides match.
    block(b, [(0, 2.5, 3.6, .6), (17.5, 2.1, 3.2, .6)], at=(-4.9, .4), slope=(.8, 0))
    # Mast: a square blade on the high side of the cut roof.
    block(d, [(28.4, .9, .9, .25), (31.4, .8, .8, .2), (31.4, .45, .45, .1), (34.2, .3, .3, .08)], at=(3.4, .8))
    for spin in (0, 90, 180, 270):
        for x in (-2.35, 2.35):
            brick(b, (x - 1.75, 3.2, -6.5), (x + 1.75, 9.8, -4.8), .6, spin=spin, plain=True)
            brick(l, (x - 1.4, 14.8, -5.5), (x + 1.4, 21.6, -3.9), .5, spin=spin, at=(.9, 0, .5), plain=True)
    for spin in (0, 180):
        brick(b, (-1.6, 25.8, -4), (1.6, 28.4, -2.6), .5, spin=spin, at=(1.6, 0, .8), plain=True)
    # Two thin seams on the ledges, and one lit slot between the windows of the front and back.
    block(g, [(12.5, 4.85, 4.85, .85), (13, 4.85, 4.85, .85)], at=(.9, .5))
    block(g, [(24.3, 3.5, 3.5, .65), (24.8, 3.5, 3.5, .65)], at=(1.6, .8))
    for spin in (0, 180):
        brick(g, (-.25, 14.6, -4.8), (.25, 21.8, -4), .05, spin=spin, at=(.9, 0, .5), plain=True)
    return list(k.values())


def spire():
    k = kit("Spire", Deep=DEEP, Body=BODY, Light=LIGHT, Glow=PINK)
    d, b, l, g = k.values()
    # One square blade wrung like a cloth: three chunks, each twisting 38 degrees, with hard ledges between.
    def wrung(m, y0, y1, r0, r1, spin, x0, x1):
        half = (y0 + y1) / 2, (r0 + r1) / 2 * .9
        m.loft([ring(y, r, r * .84, r * .14, ((x0 * (1 - t) + x1 * t), 0), spin + 38 * t)
                for y, r, t in ((y0, r0, 0), (*half, .5), (y1, r1, 1))])
    wrung(d, 0, 10, 4.9, 3, 0, 0, .5)
    wrung(b, 10, 18.4, 4.2, 2.3, 38, .5, .2)
    wrung(l, 18.4, 25, 2.95, 1.2, 76, .2, -.5)
    # Split tip: one tall shard, one short.
    block(l, [(24.8, .95, .85, .2), (26, .8, .7, .15), (28, .1, .1, .03)], at=(-.8, .1), spin=110)
    block(b, [(20.5, 1.1, 1, .2), (25, .7, .6, .15), (26.4, .1, .1, .03)], at=(.7, -.5), spin=80)
    # A raised root on two sides breaks the straight foot.
    block(d, [(0, 1.9, 1.5, .3), (5.4, 1.4, 1.1, .25)], at=(-4, -2.2), spin=20, slope=(.5, 0))
    block(b, [(0, 1.6, 1.4, .3), (3.4, 1.2, 1, .25)], at=(3.8, -3), spin=35, slope=(-.5, 0))
    for y, r, spin, x in ((9.6, 3.7, 38, .5), (18, 2.6, 76, .2)):
        block(g, [(y, r, r * .84, r * .14), (y + .4, r, r * .84, r * .14)], at=(x, 0), spin=spin)
    return list(k.values())


def gem(top, low, at, r, high, spin, sides=6):
    """A cut stone: broad flat table, short crown, sharp girdle, deep pointed belly."""
    uneven = [1, .92, 1.06, .95, 1.03, .9, 1.]
    def cut(y, s, off=0.):
        a = np.radians(np.arange(sides) * 360 / sides + spin + off)
        return [v(*at) + v(np.cos(t) * r * s * u, y * high, -np.sin(t) * r * s * u) for t, u in zip(a, uneven)]
    half = 180 / sides
    top.loft([cut(0, 1), cut(.08, 1), cut(.4, .62, half)])
    low.loft([cut(-.6, .16, half), cut(-.24, .7, half), cut(.02, .97)])
    return cut


def holotree():
    k = kit("Holotree", Trunk=DEEP, Low=TEAL_LOW, Top=TEAL, Glow=PINK)
    t, low, top, g = k.values()
    block(t, [(0, 2.5, 2.5, .7), (1, 2.5, 2.5, .7), (1.5, 1.9, 1.9, .6)])
    def limb(path, widths):
        rings = []
        for p, w in zip(path, widths):
            rings.append([v(*p) + v(x * w, 0, z * w) for x, z in ((1, .2), (.35, -.9), (-.8, -.7), (-1, .3), (.1, 1))])
        t.skin(rings)
    limb([(0, 1.2, 0), (.5, 4, 0), (-.3, 7, 0), (.2, 10.4, 0)], [1.7, 1.3, 1.15, .9])
    limb([(.3, 4.6, 0), (2.4, 6, -.2), (3.4, 8, -.3)], [.95, .8, .6])
    limb([(-.2, 6, 0), (-2.2, 7, .4), (-3, 8.8, .5)], [.85, .7, .55])
    big = gem(top, low, (.1, 12.6, 0), 5.2, 8.5, 10)
    gem(top, low, (4.2, 9.2, -.7), 2.7, 4.8, 40, 5)
    gem(top, low, (-3.9, 9.6, .7), 2.3, 4.4, 0, 5)
    # One thin seam around the big stone.
    g.loft([big(.01, 1.025), big(.05, 1.025)])
    return list(k.values())


# SMALL PROPS ---------------------------------------------------------------------
def lamp():
    k = kit("Lamp", Deep=DEEP, Body=BODY, Glow=CYAN)
    d, b, g = k.values()
    block(d, [(0, 1.4, 1.4, .25), (.8, 1.4, 1.4, .25), (.8, .95, .95, .2), (1.6, .8, .8, .15)])
    def section(p, w, h):  # upright post bending over towards -Z
        return [v(*p) + v(x * w, y * h, z * h) for x, y, z in ((-1, 0, 1), (1, 0, 1), (1, 0, -1), (-1, 0, -1))]
    b.skin([section((0, 1, .3), .6, .6), section((0, 5.6, .5), .42, .42),
            [v(-.42, 7.7, .5), v(.42, 7.7, .5), v(.42, 6.9, -.2), v(-.42, 6.9, -.2)],
            [v(-.4, 8.3, -.8), v(.4, 8.3, -.8), v(.4, 7.5, -.8), v(-.4, 7.5, -.8)]])
    # Hood: a heavy wedge; the light is a thin slab tucked under it.
    block(d, [(7.6, 1.2, 2, .25), (8.2, 1.2, 2, .25), (8.8, .65, 1.3, .15)], at=(0, -1.6), slope=(0, .28))
    block(g, [(7.3, .8, 1.5, .12), (7.7, .95, 1.7, .15)], at=(0, -1.6))
    return list(k.values())


def vent():
    k = kit("Vent", Deep=DEEP, Body=BODY, Light=LIGHT, Glow=PINK)
    d, b, l, g = k.values()
    brick(d, (-2.35, 0, -1.9), (2.35, 3, 1.9), .1, "y", plain=True)
    # Four fat corner posts, a heavy lid and an off-centre stack with a cut top.
    for x in (-2, 2):
        for z in (-1.6, 1.6):
            block(b, [(0, .65, .65, .15), (.7, .55, .55, .15), (2.7, .5, .5, .12)], at=(x, z))
    brick(b, (-2.7, 2.55, -2.25), (2.7, 3.35, 2.25), .3, "y")
    block(l, [(3.3, 1.1, 1.2, .2), (4.1, .95, 1.05, .2)], at=(1.1, .3), slope=(.35, 0))
    for spin in (0, 180):
        for y in (.35, 1.2):
            brick(l, (-1.3, y, -2.35), (1.3, y + .7, -1.7), .2, spin=spin, skew=-.2)
        brick(g, (-1.3, 2.15, -1.98), (1.3, 2.35, -1.7), .04, spin=spin, plain=True)
    return list(k.values())


def sign():
    k = kit("Sign", Deep=DEEP, Body=BODY, Light=LIGHT, Glow=CYAN)
    d, b, l, g = k.values()
    for x, h in ((-1.7, 6.6), (.9, 7.2)):
        block(d, [(0, .9, 1, .15), (.7, .9, 1, .15), (.7, .5, .5, .12), (h, .4, .38, .1)], at=(x, 0))
    # Body of the arrow, then its head; both sides look the same.
    prism(b, [(-3.6, 4.5), (1.4, 4.3), (1.4, 7.0), (-3.9, 6.7), (-3.1, 5.6)], -.75, .75, .25)
    prism(l, [(1.0, 3.2), (4.4, 5.6), (1.0, 8.0)], -.95, .95, .3)
    for s in (-1, 1):
        for x in (-2.1, -.5):
            strip(g, [(x - .55, 4.95, s * .75), (x + .15, 5.62, s * .75), (x - .55, 6.3, s * .75)], .32, .14, (0, 0, s))
    return list(k.values())


# WALL PIECES ----------------------------------------------------------------------
def cave_arch():
    k = kit("CaveArch", Deep=DEEP, Body=BODY, Glow=CYAN)
    d, b, g = k.values()
    for s in (-1, 1):
        for m, x1, y0, y1, out in ((d, 8.6, 0, 3, 2.8), (b, 7.4, 3, 5.8, 2.2), (d, 8.0, 5.8, 8.6, 2.5)):
            brick(m, (min(s * 4.6, s * x1), y0, -out), (max(s * 4.6, s * x1), y1, 0), .4)
        # Wedge stones climb over the shoulder to the keystone.
        prism(b, [(s * 4.6, 8.6), (s * 7.6, 8.6), (s * 8.2, 12), (s * 6.2, 14), (s * 4.6, 11.1)], -2.3, 0, .35)
        prism(d, [(s * 4.6, 11.1), (s * 6.2, 14), (s * 4.4, 15), (s * 1.7, 14.4), (s * 1.3, 11.1)], -2.6, 0, .35)
        # A dark liner squares off the mouth and carries the thin inlay on its front edge.
        brick(d, (min(s * 4.5, s * 5), 0, -2.75), (max(s * 4.5, s * 5), 11, -.01), .05, plain=True)
        brick(g, (min(s * 4.55, s * 4.85), .3, -3), (max(s * 4.55, s * 4.85), 11.05, -2.65), .05, plain=True)
    prism(b, [(-1.4, 11.1), (1.4, 11.1), (2.3, 15.4), (0, 16.4), (-2.3, 15.4)], -2.8, 0, .4)
    brick(d, (-5, 11, -2.75), (5, 11.5, -.01), .05, plain=True)
    brick(g, (-4.85, 11.05, -3), (4.85, 11.35, -2.65), .05, plain=True)
    return list(k.values())


def wall_drip():
    k = kit("WallDrip", Low=PALETTE["GroundB"], Top=PALETTE["GroundA"])
    low, top = k.values()
    # x from, x to, bottom, how far it sticks out. The layers' joints never line up.
    for x0, x1, y, out in ((-5, -1.9, 8.6, 2.4), (-1.9, 1.5, 6.2, 3), (1.5, 5, 9.4, 2.6)):
        brick(top, (x0, y, -out), (x1, 14, 0), .5)
    for x0, x1, y, out in ((-5, -3.3, 5.2, 1.4), (-3.3, -.7, 2.6, 1.8), (-.7, 2.3, 0, 2.1), (2.3, 5, 4.4, 1.7)):
        brick(low, (x0, y, -out), (x1, 11, -.01), .4)
    return list(k.values())


def gate():
    k = kit("Gate", Dirt=DIRT, Grass=GRASS, Deep=DEEP, Light=LIGHT)
    dirt, grass, deep, light = k.values()
    # Courses of bricks: Meadow from the left, City from the right, joints zigzagging.
    rows = [(0, 1.7, 3.4, [-5, -1.6, 1.4, 3.2, 5], 2), (1.7, 3.3, 2.9, [-5, -3.2, -1.2, 2.0, 5], 2),
            (3.3, 4.3, 2.4, [-5, -2.2, .8, 3.4, 5], 2)]
    for n, (y0, y1, out, cuts, own) in enumerate(rows):
        for i, (a, c) in enumerate(zip(cuts, cuts[1:])):
            wide = .25 * ((i + n) % 2)
            brick(dirt if i < own else deep, (a, y0, -out - wide), (c, y1, 0), .28)
    for a, c, h, m, drop in ((-5, -3.2, 5.6, grass, 0), (-3.2, -1, 5.2, grass, .7), (-1, .8, 5.7, grass, .3), (.8, 3, 5.3, light, .7), (3, 5, 6, light, 0)):
        brick(m, (a, 4.3 - drop, -3), (c, h, 0), .3)
    for m in k.values():  # the same again behind, so one model suits both walls
        m.tris = list(m.tris) + [t[[0, 2, 1]] * v(1, 1, -1) for t in m.tris]
    return list(k.values())


# LANDMARK --------------------------------------------------------------------------
EGG_AT, EGG_LOW, EGG_HIGH, EGG_WIDE = v(0, 0, 0), 56., 110., 19.
EGG = [(0, .42), (.1, .72), (.26, .95), (.42, 1.), (.6, .89), (.77, .64), (.91, .34), (1., .08)]


def egg_tower():
    k = kit("EggTower", Deep=DEEP, Body=BODY, Light=LIGHT, Shell=SHELL, ShellMid=SHELL_MID, ShellLow=SHELL_LOW, GlowBand=CYAN, GlowCrack=PINK)
    d, b, l, s3, s2, s1, band, crack = k.values()
    # Steps, narrowing up to a neck that opens into a cup.
    block(d, [(0, 22, 22, 3), (5, 22, 22, 3), (5, 19, 19, 3), (18, 18, 18, 3), (18, 20.5, 20.5, 3.2), (22, 20.5, 20.5, 3.2)])
    block(b, [(22, 15.2, 15.2, 2.6), (38, 13.8, 13.8, 2.6), (38, 16.2, 16.2, 2.8), (41.5, 16.2, 16.2, 2.8)])
    block(l, [(41.5, 10.8, 10.8, 2), (51, 9.8, 9.8, 2), (55, 14, 14, 4), (59, 15, 15, 4.4)])
    # Two unequal side towers keep the outline lively.
    block(d, [(0, 6.5, 8, 2), (31, 5.8, 7, 1.8)], at=(-20, 2), slope=(.5, 0))
    block(b, [(0, 5.5, 6.5, 1.8), (25, 5, 6, 1.6)], at=(20, -4), slope=(-.55, 0))
    for spin in (0, 90, 180, 270):
        for x in (-9.2, 0, 9.2):
            brick(b, (x - 3.6, 6.8, -21.4), (x + 3.6, 16.4, -17), 1.3, spin=spin, plain=True)
        for x in (-5.6, 5.6):
            brick(l, (x - 4.2, 25, -17), (x + 4.2, 36, -12.5), 1.3, spin=spin, plain=True)
        brick(b, (-5.4, 43.8, -12.6), (5.4, 49.6, -9), 1.1, spin=spin, plain=True)
    for y, h, c in ((21.8, 16.2, 2.8), (41.3, 12, 2.2)):
        block(band, [(y, h, h, c), (y + 1.3, h, h, c)])
    # The egg: eight uneven sides, every ring turned half a step so it reads as cut facets.
    uneven = [1, .94, 1.04, .96, 1.02, .93, 1.05, .97]
    def around(n):
        f, r = EGG[n]
        a = np.radians(np.arange(8) * 45 + 22.5 * n)
        return [v(np.cos(t) * r * EGG_WIDE * u, EGG_LOW + f * (EGG_HIGH - EGG_LOW), -np.sin(t) * r * EGG_WIDE * u) for t, u in zip(a, uneven)]
    rings = [around(n) for n in range(len(EGG))]
    s1.loft(rings[:3]); s2.loft(rings[2:5]); s3.loft(rings[4:])
    # Claws: four fat prongs of the cup hug the shell, two reaching higher.
    for n in range(4):
        way = turn(v(0, 0, -1), n * 90 + 45)
        tall = 84 if n % 2 else 77
        path = [way * r + v(0, y, 0) for r, y in ((14, 55), (17.6, 63), (19.8, 70), (19.6, tall))]
        l.horn(path, [9, 10, 7.5, 1.2], 3, way)
    # Cracks: jagged seams laid on the facets.
    shell = [s1, s2, s3]
    def seam(points, wide):
        path, out, w = [], [], []
        for (a0, y0), (a1, y1) in zip(points, points[1:]):
            for t in (0, 1 / 3, 2 / 3):
                path.append((a0 + (a1 - a0) * t, y0 + (y1 - y0) * t))
        path.append(points[-1]); spots = []
        for n, (a, y) in enumerate(path):
            way = turn(v(0, 0, -1), -a)
            spots.append(hit(shell, v(0, y, 0), way)); out.append(way + v(0, (y - 78) / 40, 0))
            w.append(wide * (1 - .75 * n / (len(path) - 1)))
        strip(crack, spots, w, .7, out)
    for turned in (0, 128, 238):
        seam([(turned + a, y) for a, y in ((4, 107), (-14, 100), (10, 94), (-10, 86), (8, 79), (-6, 72))], 3.6)
        seam([(turned + a, y) for a, y in ((10, 94), (32, 91), (44, 83), (60, 84))], 2.8)
        seam([(turned + a, y) for a, y in ((-10, 86), (-30, 84), (-38, 76))], 2.4)
    return list(k.values())


def build_all():
    return {"Tower": tower(), "Spire": spire(), "Holotree": holotree(), "Lamp": lamp(), "Vent": vent(), "Sign": sign(),
            "CaveArch": cave_arch(), "WallDrip": wall_drip(), "Gate": gate(), "EggTower": egg_tower()}


# CHECKS AND PICTURES ---------------------------------------------------------------
def check(m):
    """Counts open edges, and separate closed pieces that are inside out."""
    key = lambda p: tuple(np.round(p, 3) + 0.)
    edges, lead = collections.Counter(), {}
    def find(p):
        while lead.setdefault(p, p) != p:
            p = lead[p]
        return p
    for t in m.tris:
        a, b, c = map(key, t)
        for p, q in ((a, b), (b, c), (c, a)):
            edges[p, q] += 1; lead[find(p)] = find(q)
    volume = collections.Counter()
    for t in m.tris:
        volume[find(key(t[0]))] += np.dot(t[0], np.cross(t[1], t[2])) / 6
    return sum(max(0, n - edges[q, p]) for (p, q), n in edges.items()), sum(x <= 0 for x in volume.values())


def moved(meshes, at, spin=0.):
    out = []
    for m in meshes:
        c = Mesh(m.name, m.color, m.material)
        c.tris = [turn(t, spin, at) for t in m.tris]
        out.append(c)
    return out


def shoot(props, only=None):
    images = {}
    for name, meshes in props.items():
        if only and name not in only:
            continue
        p = np.concatenate([np.array(m.tris).reshape(-1, 3) for m in meshes])
        mid, r = (p.min(0) + p.max(0)) / 2, np.linalg.norm(p.max(0) - p.min(0)) / 2
        eye = mid + v(-.62, .3, -1) / np.linalg.norm(v(-.62, .3, -1)) * r * 4.2
        images[name] = render(meshes, OUT / f"{name}.png", eye, mid, size=600, focal=3.9)
    return images


def scene(props):
    """A stretch of wall with everything in its place, to judge the set together."""
    s = kit("", WallA=PALETTE["WallA"], WallB=PALETTE["WallB"], GroundA=PALETTE["GroundA"], GroundB=PALETTE["GroundB"])
    for i in range(24):
        x = -120 + i * 10
        for j in range(4):
            brick(s["WallA" if (i + j) % 2 else "WallB"], (x, j * 8.5, 0), (x + 10, j * 8.5 + 8.5, 6), .01, plain=True)
        for j in range(12):
            brick(s["GroundA" if (i + j) % 2 else "GroundB"], (x, -.5, -120 + j * 10), (x + 10, .1, -110 + j * 10), .01, "y", plain=True)
        for t in range(3):
            brick(s["GroundA" if (i + t) % 2 else "GroundB"], (x, 33 + t * 10, t * 14), (x + 10, 34 + t * 10, t * 14 + 14), .01, "y", plain=True)
            brick(s["WallB" if (i + t) % 2 else "WallA"], (x, 34 + t * 10, t * 14 + 14), (x + 10, 44 + t * 10, t * 14 + 20), .01, plain=True)
    out = list(s.values())
    for i in range(24):
        out += moved(props["WallDrip"], (-115 + i * 10, 20, 0), 0)
    out += moved(props["Gate"], (-13, .1, 0)) + moved(props["CaveArch"], (-30, .1, 0)) + moved(props["CaveArch"], (14, .1, 0))
    for n, x, y, z, spin in (("Tower", -40, 34, 7, 0), ("Holotree", -22, 34, 7, 0), ("Spire", -4, 34, 7, 0), ("Sign", 12, 34, 6, 0),
                             ("Holotree", 26, 34, 7, 130), ("Tower", 44, 34, 7, 180), ("Lamp", -2, .1, -4, 0), ("Vent", 28, .1, -4, 0), ("Lamp", 36, .1, -4, 0), ("Vent", -44, .1, -4, 20)):
        out += moved(props[n], (x, y, z), spin)
    return out + [figure(0, -12, .1)]


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    props = build_all()
    for name, meshes in props.items():
        p = np.concatenate([np.array(m.tris).reshape(-1, 3) for m in meshes])
        print(name, sum(len(m.tris) for m in meshes), "size", np.round(p.max(0) - p.min(0), 1), "x", np.round([p[:, 0].min(), p[:, 0].max()], 2),
              "y", np.round([p[:, 1].min(), p[:, 1].max()], 2), "z", np.round([p[:, 2].min(), p[:, 2].max()], 2))
        print("   ", [(m.name, len(m.tris), m.color, m.material) for m in meshes], "open/inside-out", [check(m) for m in meshes])
    if "check" in sys.argv:
        return
    im = shoot(props)
    line, x = [], 0
    for n in ("Vent", "Lamp", "Sign", "Gate", "CaveArch", "WallDrip", "Holotree", "Spire", "Tower"):
        p = np.concatenate([np.array(m.tris).reshape(-1, 3) for m in props[n]])
        line += moved(props[n], (x - p[:, 0].min(), 0, 0)); x += np.ptp(p[:, 0]) + 3
    line += [figure(-4, 0)]
    c = x / 2 - 4
    line = render(line, OUT / "lineup.png", v(c - 30, 34, -170), v(c, 15, 0), size=1400, focal=2.7)
    png(OUT / "lineup.png", line[300:1000])
    render(scene(props), OUT / "scene.png", v(-46, 12, -78), v(0, 27, 0), size=1200, focal=1.5)
    e = props["EggTower"]
    low = render(e + [figure(-30, -60)], OUT / "EggTower_low.png", v(-55, 6, -120), v(0, 55, 0), size=600, focal=1.9)
    far = render(e, OUT / "EggTower_far.png", v(-1480, 60, -240), v(0, 55, 0), size=600, focal=1.43 * 4)
    names = [n for n in props if n != "EggTower"]
    tiles = [im[n] for n in names] + [im["EggTower"], low, far]
    png(OUT / "sheet.png", np.concatenate([np.concatenate(tiles[i:i + 4], 1) for i in range(0, 12, 4)], 0))


if __name__ == "__main__":
    main()
