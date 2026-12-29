"""Glitch Void props: dark hewn stone, split open by neon.   python tools/models/glitch_void.py [name ...]"""
import inspect
import pathlib
import sys

import numpy as np

import sculpt
from sculpt import Mesh, figure, look, png, raster, v

OUT = pathlib.Path(__file__).resolve().parents[2] / "assets" / "glitch_void"
DEEP, VOID, LILAC = (104, 62, 160), (138, 84, 204), (182, 128, 246)
PINK, CYAN = (255, 0, 200), (0, 255, 220)
SNOW, ICE = (238, 248, 255), (150, 208, 246)  # the tundra's side of the gate

PALETTE = {
    "GroundA": (58, 30, 100), "GroundB": (40, 20, 74),
    "WallA": (72, 38, 126), "WallB": (48, 24, 88),
    "Hill": (44, 22, 80),
    "SkyTop": (14, 6, 34), "SkyHorizon": (112, 34, 140),
    "Ambient": (128, 104, 168), "Fog": (74, 28, 108),
}


# SHAPES -----------------------------------------------------------------------
def unit(a):
    a = np.asarray(a, float)
    return a / np.linalg.norm(a)


def turn(yaw=0., pitch=0., roll=0.):
    """Rotation matrix from degrees: roll about Z, then pitch about X, then yaw about Y."""
    y, p, r = np.radians([yaw, pitch, roll])
    Y = np.array([[np.cos(y), 0, np.sin(y)], [0, 1, 0], [-np.sin(y), 0, np.cos(y)]])
    P = np.array([[1, 0, 0], [0, np.cos(p), -np.sin(p)], [0, np.sin(p), np.cos(p)]])
    R = np.array([[np.cos(r), -np.sin(r), 0], [np.sin(r), np.cos(r), 0], [0, 0, 1]])
    return Y @ P @ R


def facing(poly, way):
    """The polygon wound so that it faces `way`, and its normal."""
    m = np.mean(poly, axis=0)
    n = sum(np.cross(a - m, b - m) for a, b in zip(poly, poly[1:] + poly[:1]))
    return (poly, unit(n)) if n @ way > 0 else (poly[::-1], -unit(n))


def inset(poly, gap):
    """Moves every edge of a convex polygon inwards by `gap`, or as far as fits."""
    m = np.mean(poly, axis=0)
    pairs = list(zip(poly, poly[1:] + poly[:1]))
    reach = min(np.linalg.norm(np.cross(b - a, m - a)) / np.linalg.norm(b - a) for a, b in pairs)
    gap, out = min(gap, reach * .7), []
    for i, p in enumerate(poly):
        a, b = unit(poly[i - 1] - p), unit(poly[(i + 1) % len(poly)] - p)
        out.append(p + (a + b) * gap / max(np.linalg.norm(np.cross(a, b)), .2))
    return out


def merged(poly, short):
    """The polygon without its short edges, which would fold over when inset."""
    poly = list(poly)
    while len(poly) > 3:
        size = [np.linalg.norm(p - poly[k - 1]) for k, p in enumerate(poly)]
        k = int(np.argmin(size))
        if size[k] >= short:
            break
        poly[k - 1] = (poly[k] + poly[k - 1]) / 2
        del poly[k]
    return poly


def face(mesh, poly, way):
    poly, _ = facing(poly, way)
    for i in range(1, len(poly) - 1):
        mesh.tri(poly[0], poly[i], poly[i + 1])


def crust(mesh, poly, way, gap, lift, bevel, sink=0., dome=0., closed=False):
    """A bevelled plate lying over a face, leaving `gap` bare along every edge."""
    poly, n = facing(poly, way)
    low, high = [p - n * sink for p in inset(poly, gap)], [p + n * lift for p in inset(poly, gap + bevel)]
    k = len(poly)
    for i in range(k):
        j = (i + 1) % k
        mesh.tri(low[i], low[j], high[j]); mesh.tri(low[i], high[j], high[i])
    if dome:
        peak = np.mean(high, axis=0) + n * dome
        for i in range(k):
            mesh.tri(high[i], high[(i + 1) % k], peak)
    else:
        face(mesh, high, n)
    if closed:
        face(mesh, low, -n)
    return high, n


def polytope(planes):
    """Faces of the convex rock behind every (normal, distance) plane."""
    planes, faces = [(unit(n), d) for n, d in planes], []
    for i, (n, d) in enumerate(planes):
        a = unit(np.cross(n, v(0, 1, 0) if abs(n[1]) < .9 else v(1, 0, 0))); b = np.cross(n, a)
        poly = [n * d + (a * x + b * y) * 1e3 for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for j, (m, e) in enumerate(planes):
            if j == i or not poly:
                continue
            cut = []
            for p, q in zip(poly, poly[1:] + poly[:1]):
                s, t = p @ m - e, q @ m - e
                if s <= 0:
                    cut.append(p)
                if (s < 0 < t) or (t < 0 < s):
                    cut.append(p + (q - p) * s / (s - t))
            poly = cut
        clean = [p for k, p in enumerate(poly) if np.linalg.norm(p - poly[k - 1]) > 1e-4]
        if len(clean) > 2:
            faces.append((clean, n))
    return faces


def block(mesh, at, size, spin=None, bevel=.3, jitter=0., seed=0, skip=()):
    """A box with every edge and corner cut off. skip: sides nobody sees, such as (1, -1)."""
    rng, half = np.random.default_rng(seed), np.array(size, float) / 2
    spin, at = np.eye(3) if spin is None else spin, np.asarray(at, float)
    signs = [(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    nudge = {s: rng.uniform(-jitter, jitter, 3) for s in signs}
    def P(s, axis):
        p = half - bevel; p[axis] = half[axis]
        return at + spin @ (p * s + nudge[s])
    def out(mesh_face):
        face(mesh, mesh_face, np.mean(mesh_face, axis=0) - at)
    for axis in range(3):
        b, c = [k for k in range(3) if k != axis]
        for s in (-1, 1):
            if (axis, s) not in skip:
                ring = []
                for q, r in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    w = [0, 0, 0]; w[axis], w[b], w[c] = s, q, r
                    ring.append(P(tuple(w), axis))
                out(ring)
        for q in (-1, 1):  # the edges running along this axis
            for r in (-1, 1):
                if (b, q) in skip or (c, r) in skip:
                    pass
                ends = []
                for s in (-1, 1):
                    w = [0, 0, 0]; w[axis], w[b], w[c] = s, q, r
                    ends.append(tuple(w))
                out([P(ends[0], b), P(ends[1], b), P(ends[1], c), P(ends[0], c)])
    for s in signs:
        out([P(s, 0), P(s, 1), P(s, 2)])


def rough(count, wide, deep, y, seed, at=(0, 0), wobble=.16, lift=0., start=0.):
    """An uneven ring, counter-clockwise seen from above."""
    rng, pts = np.random.default_rng(seed), []
    for k in range(count):
        a = -(k + start + rng.uniform(-.22, .22)) / count * 2 * np.pi
        r = 1 + rng.uniform(-wobble, wobble)
        pts.append(v(at[0] + np.cos(a) * wide * r, y + rng.uniform(-lift, lift), at[1] + np.sin(a) * deep * r))
    return pts


def crystal(shell, core, foot, way, length, width, sides=5, seed=0, gap=.16, lift=.14, shoulder=.68):
    """A chopped crystal: a neon heart under dark plates, so only its edges glow."""
    rng, foot, way = np.random.default_rng(seed), np.asarray(foot, float), unit(way)
    a = unit(np.cross(way, v(.3, .1, 1))); b = np.cross(way, a)
    low, high = [], []
    for k in range(sides):
        t = (k + rng.uniform(-.2, .2)) / sides * 2 * np.pi
        d = a * np.cos(t) + b * np.sin(t)
        low.append(foot + d * width * .34)
        high.append(foot + d * width * rng.uniform(.46, .56) + way * length * (shoulder + rng.uniform(-.09, .09)))
    face(core, low, -way)
    tip = foot + way * length + (a * rng.uniform(-.2, .2) + b * rng.uniform(-.2, .2)) * width
    middle = foot + way * length * .5
    for i in range(sides):
        j = (i + 1) % sides
        for poly in ([low[i], low[j], high[j], high[i]], [high[i], high[j], tip]):
            out = np.mean(poly, axis=0) - middle
            out = out - way * (out @ way) * .6
            face(core, poly, out)
            crust(shell, poly, out, gap, lift, lift * .9, sink=.02)


# TALL -------------------------------------------------------------------------
def crystal_tree():
    trunk, low = Mesh("Trunk", VOID), Mesh("TrunkLow", DEEP)
    crown, glow = Mesh("Crown", LILAC), Mesh("Glow", PINK, "Neon")
    knee = rough(6, 1.5, 1.35, 4.6, 3, (.8, .1), lift=.4)
    low.loft([rough(6, 2.7, 2.4, 0, 1, wobble=.1), rough(6, 1.9, 1.75, 1.7, 2, (.1, 0), lift=.2), knee], cap=(False, False))
    trunk.loft([knee, rough(6, 1.2, 1.15, 7.4, 4, (-.4, .2), lift=.3), rough(6, 1.9, 1.8, 9.6, 5, (.1, 0), lift=.2)])
    for a, r in ((20, 4.6), (95, 3.9), (165, 4.5), (238, 4.1), (305, 4.3)):
        d = v(np.cos(np.radians(a)), 0, np.sin(np.radians(a)))
        low.horn([d * .5 + v(0, 2.3, 0), d * 2 + v(0, .8, 0), d * r + v(0, -.1, 0)], [2.0, 1.8, 0], .9, v(0, 1, 0) + d * .4)
    arms = [(v(-3.4, 10.6, .9), 1), (v(3.5, 9.6, -1.2), 2), (v(.8, 10.2, 3.2), 3)]
    for tip, seed in arms:
        trunk.horn([v(0, 7.2, 0), tip * v(.55, 0, .55) + v(0, 8.3, 0), tip], [1.3, 1.25, 1.0], .6, v(0, 1, .2))
    crystal(crown, glow, v(.1, 8.8, 0), v(.05, 1, .02), 9.3, 5.0, 6, 11)
    crystal(crown, glow, v(-2.8, 9.4, .7), v(-.62, 1, .2), 6.6, 3.7, 5, 12)
    crystal(crown, glow, v(2.9, 8.6, -1), v(.75, 1, -.3), 6.4, 3.7, 5, 13)
    crystal(crown, glow, v(.6, 9.2, 2.6), v(.15, .9, .8), 5.4, 3.2, 5, 14)
    crystal(crown, glow, v(-.4, 9.0, -1.4), v(-.25, .9, -.8), 5.8, 3.4, 5, 15)
    return [low, trunk, crown, glow]


def obelisk():
    low, high, glow = Mesh("StoneLow", DEEP), Mesh("Stone", VOID), Mesh("Glow", CYAN, "Neon")
    block(low, (0, .9, 0), (10, 2.2, 9), turn(8), .4, .15, 1)
    block(low, (.3, 2.6, 0), (7.6, 1.8, 7), turn(-6), .35, .12, 2)

    def ring(y, half, at, yaw, tilt=0., cut=.72):
        c = half * cut
        pts = [(half, -c), (c, -half), (-c, -half), (-half, -c), (-half, c), (-c, half), (c, half), (half, c)]
        return [turn(yaw) @ v(x, 0, z) + v(at[0], y + tilt * (x + at[0]), at[1]) for x, z in pts]
    # from, to, half width, sideways slip, twist, slope of the lower and upper cut
    cuts = [(3.4, 9.4, 2.9, (0, 0), 0, 0, .3), (9.8, 12.4, 2.65, (1.5, -.5), 0, .3, .3),
            (12.8, 18.6, 2.4, (-.35, .1), 0, .3, -.35), (19.0, 21.0, 2.15, (-1.5, .5), 0, -.35, -.35)]
    last = (21.4, 0, 1.95, (.2, 0), 0, -.35, 0)
    for k, (a, b, half, at, yaw, s, t) in enumerate(cuts):
        w = half * .93
        (low if k < 1 else high).loft([ring(a, half - .25, at, yaw, s), ring(a + .3, half, at, yaw, s),
                                       ring(b - .3, w, at, yaw, t), ring(b, w - .25, at, yaw, t)])
        nxt = (cuts + [last])[k + 1]
        mid = (np.array(at) + nxt[3]) / 2
        glow.loft([ring(b - .1, w * .84, mid, yaw, t), ring(nxt[0] + .1, w * .84, mid, yaw, t)])
    # The point is broken off to one side.
    high.loft([ring(21.4, 1.7, (.2, 0), 0, -.35), ring(21.7, 1.95, (.2, 0), 0, -.35), ring(23.6, 1.7, (.2, 0), 0, .25),
               [v(.95, 26, .2) + v(0, 0, d) for d in (-.5, -.5, -.5, -.5, .5, .5, .5, .5)]])
    return [low, high, glow]


def float_rock():
    pivot = v(0, 11, 0)
    base = Mesh("Base", DEEP)
    rock, top = Mesh("FloatRock", VOID, pivot=pivot), Mesh("FloatTop", LILAC, pivot=pivot)
    glow = Mesh("FloatGlow", CYAN, "Neon", pivot=pivot)
    # What it tore out of: a low crown of leaning teeth.
    for k, a in enumerate((10, 80, 150, 215, 290)):
        d = v(np.cos(np.radians(a)), 0, np.sin(np.radians(a)))
        base.horn([d * 2.2 - v(0, .4, 0), d * 3.1 + v(0, 1.0, 0), d * (4.2 + k % 2 * .5) + v(0, 2.3 + k % 3 * .5, 0)], [2.6, 2.3, 0], 1., d)
    rim = rough(7, 6.3, 5.4, 12.6, 21, wobble=.12, lift=.3)
    rock.loft([[v(.8, 4.2, .4)] * 7, rough(7, 1.7, 1.5, 6.4, 22, (.6, .2), lift=.5), rough(7, 3.9, 3.2, 8.4, 23, (-.2, .1), lift=.6),
               rough(7, 5.6, 4.7, 11, 24, lift=.5), rim], cap=(False, False))
    for x, z, y in ((-3.2, .9, 6.4), (2.9, -1.6, 7.2)):
        rock.horn([v(x * .9, 10.6, z), v(x, 8.6, z), v(x * .8, y, z)], [2.6, 2.0, 0], 1.0, v(0, 0, -1))
    # The lid hangs over the rock in blunt teeth.
    low = [p * v(1.08, 1, 1.08) - v(0, (.9, 2.3)[k % 2], 0) for k, p in enumerate(rim)]
    top.loft([low, [p * v(1.12, 1, 1.12) for p in rim], [p * v(.94, 1, .94) + v(0, 1.1, 0) for p in rim],
              [p * v(.9, 0, .9) + v(0, 13.9, 0) for p in rim]])
    top.loft([[p * v(.62, 0, .62) + v(-.9, y, .3) for p in rim] for y in (13.8, 14.7)] + [[p * v(.54, 0, .54) + v(-.9, 15, .3) for p in rim]])
    crystal(top, glow, v(-1.2, 14.2, .3), v(-.12, 1, .05), 5.9, 3.0, 5, 31)
    crystal(top, glow, v(1.1, 14.0, -.6), v(.6, 1, -.25), 4.0, 2.2, 5, 32)
    return [base, rock, top, glow]


# SMALL ------------------------------------------------------------------------
def small_crystal():
    base, shell, glow = Mesh("Base", DEEP), Mesh("Shell", VOID), Mesh("Glow", PINK, "Neon")
    for a, r in ((0, 1.9), (75, 1.6), (140, 1.9), (210, 1.7), (290, 1.8)):
        d = v(np.cos(np.radians(a)), 0, np.sin(np.radians(a)))
        base.horn([v(0, .5, 0) + d * .3, d * 1.0 + v(0, .7, 0), d * r - v(0, .1, 0)], [1.3, 1.3, 0], .55, v(0, 1, 0) + d * .3)
    crystal(shell, glow, v(0, .3, 0), v(.08, 1, 0), 4.8, 2.3, 5, 41, .07, .13)
    crystal(shell, glow, v(-.5, .3, -.3), v(-.75, 1, -.35), 3.1, 1.6, 5, 42, .06, .1)
    crystal(shell, glow, v(.5, .3, -.2), v(.8, 1, -.45), 2.6, 1.45, 5, 43, .06, .1)
    return [base, shell, glow]


def shard():
    low, high, glow = Mesh("StoneLow", DEEP), Mesh("Stone", VOID), Mesh("Glow", PINK, "Neon")
    tilt = turn(18, 0, -24)
    ring = lambda y, k, at=0., s=0.: [tilt @ v(x * k + at, y + s * x, z * k) for x, z in
                                      ((1.35, -.3), (.5, -.95), (-.8, -.8), (-1.35, .1), (-.6, .85), (.75, .7))]
    low.loft([[p * v(1, 0, 1) - v(0, .4, 0) for p in ring(-.5, 1.0)], ring(.5, 1.12), ring(1.5, 1.0, 0, .3)], cap=(False, True))
    glow.loft([ring(1.4, .8, 0, .3), ring(1.85, .8, .1, .3)], cap=(False, False))
    high.loft([ring(1.75, .92, .2, .3), ring(2.6, .98, .2, .3), ring(3.5, .62, .35, .5), ring(4.3, .1, .55)], cap=(True, True))
    # A smaller one knocked over the other way.
    lean = turn(-30, 0, 32)
    small = lambda y, k, at=0.: [lean @ v(x * k + at, y, z * k) + v(-1.7, 0, -.8) for x, z in ((1.1, -.3), (.3, -.85), (-.9, -.5), (-.8, .5), (.4, .8))]
    high.loft([small(-.9, .8), small(.9, .95), small(2.1, .6, -.1), small(2.7, .08, -.3)])
    for d, size, tall in ((v(1.5, 0, .8), 1.7, 1.0),):
        low.horn([d * .6 - v(0, .3, 0), d + v(0, tall * .4, 0), d * 1.35 + v(0, tall, 0)], [size, size, 0], .8, d)
    for m in (low, high, glow):
        m.tris = [t + v(0, .3, 0) for t in m.tris]
    return [low, high, glow]


def cube():
    low, high, glow = Mesh("CubeLow", DEEP), Mesh("Cube", LILAC), Mesh("Glow", CYAN, "Neon")
    t = turn(24)
    # One cube cut in three, the middle slice knocked out of line.
    block(low, t @ v(0, .6, 0), (3, 1.4, 3), t, .13)
    block(high, t @ v(.7, 1.85, -.45), (3, .9, 3), t, .13)
    block(low, t @ v(-.1, 2.95, .1), (3, 1.1, 3), t, .13)
    block(glow, t @ v(.05, 1.85, .05), (2.6, 1.2, 2.6), t, .08)
    block(high, t @ v(-2.3, .72, -.9), (1.5, 1.5, 1.5), turn(50, 0, 8), .12)
    block(high, t @ v(.7, 4.1, .4), (1.2, 1.2, 1.2), turn(5, 20, 25), .1)
    return [low, high, glow]


# WALL PIECES ------------------------------------------------------------------
def stone(mesh, outline, out, bevel=.45):
    """Straight sides up to the bevel, then a chamfered face `out` studs off the wall."""
    poly, n = facing([v(x, y, 0) for x, y in outline], v(0, 0, -1))
    mid, lid = [p + n * (out - bevel) for p in poly], [p + n * out for p in inset(poly, bevel)]
    k = len(poly)
    for a, b in ((poly, mid), (mid, lid)):
        for i in range(k):
            j = (i + 1) % k
            mesh.tri(a[i], a[j], b[j]); mesh.tri(a[i], b[j], b[i])
    face(mesh, lid, n)


def cave_arch():
    low, high, glow = Mesh("ArchLow", DEEP), Mesh("Arch", VOID), Mesh("Glow", PINK, "Neon")
    for s in (-1, 1):
        o = lambda pts: [(x * s, y) for x, y in pts]
        g = .25 if s > 0 else 0
        stone(low, o([(4.5, 0), (8.6 + g, 0), (8.2, 3.6 - g), (4.5, 3.9)]), 3.0)
        stone(high, o([(4.6, 3.9), (8.0, 3.6 - g), (7.6 + g, 7.4), (4.6, 7.0)]), 2.4)
        stone(low, o([(4.5, 7.0), (7.9, 7.4), (8.3 + g, 10.6), (4.5, 11.0)]), 2.8)
        stone(high, o([(4.5, 11.05), (8.2, 10.7), (6.9, 14.0 + g), (3.4, 14.8), (2.3, 11.05)]), 2.45)
    stone(low, [(-2.2, 11.05), (2.2, 11.05), (3.3, 15.4), (.6, 16.6), (-3.3, 15.2)], 2.75, .55)
    # A glowing chip in the keystone, just inside the 3-stud limit.
    crust(glow, [v(x, y, -2.7) for x, y in ((-1.0, 13.2), (0, 11.8), (1.05, 13.4), (.15, 15.2))], v(0, 0, -1), 0, .15, .3, sink=.3, dome=.12)
    return [low, high, glow]


def wall_drip():
    top, low = Mesh("Drip", LILAC), Mesh("DripLow", VOID)
    # from x, to x, height, lowest point, slope of the cut end, studs out. The wall's top edge is y=14.
    def hang(mesh, a, b, y1, y, s, out, bevel):
        stone(mesh, [(a, y1), (b, y1), (b, y + max(s, 0)), (a, y - min(s, 0))], out, bevel)
    for a, b, y, s, out in ((-5, -1.8, 11.2, -.5, 3.2), (-1.8, 1.4, 10.4, .6, 3.7), (1.4, 5, 11.4, -.7, 3.3)):
        hang(top, a, b, 14, y, s, out, .4)
    for a, b, y, s, out in ((-5, -3.1, 9.4, .7, 2.3), (-3.1, -.4, 6.4, -.8, 2.8), (.6, 2.9, 7.6, .8, 2.5), (2.9, 5, 9.6, -.5, 2.2)):
        hang(top, a, b, 12, y, s, out, .35)
    for a, b, y, s, out in ((-5, -3.8, 7.4, -.5, 1.3), (-3.8, -1.7, 3.0, .9, 1.7), (-1.7, .7, 0, -1.0, 1.3), (.7, 2.2, 4.6, .8, 1.8), (2.2, 4.1, 2.4, -.9, 1.2), (4.1, 5, 7.0, .6, 1.5)):
        hang(low, a, b, 12, y, s, out, .3)
    return [low, top]


def gate():
    snow, ice, void, deep = Mesh("Snow", SNOW), Mesh("Ice", ICE), Mesh("Void", VOID), Mesh("Deep", DEEP)
    # Tundra on -X, void on +X, their bricks laid through one another. Same front and back.
    rows = [(0, 2.2, 5.2, [(-5, -1.9, ice), (-1.9, 2.4, ice), (2.4, 5, deep)]),
            (2.2, 4.1, 4.2, [(-5, -3.0, snow), (-3.0, .3, void), (.3, 5, void)]),
            (4.1, 5.9, 3.3, [(-4.7, -.7, snow), (-.7, 1.9, snow), (1.9, 4.6, deep)])]
    seed = 0
    for y0, y1, deepz, bricks in rows:
        for a, b, mesh in bricks:
            seed += 1
            top = y1 - (.0, .35, .15)[seed % 3] * (y0 > 4)
            block(mesh, ((a + b) / 2, (y0 + top) / 2, 0), (b - a, top - y0, deepz + (.0, .5, -.4)[seed % 3]), turn((0, 3, -3)[seed % 3] * (y0 > 4)), .2, .09, seed)
    return [snow, ice, void, deep]


# LANDMARK ---------------------------------------------------------------------
def planet():
    R = 55.
    rng = np.random.default_rng(7)
    # Evenly spread directions, then knocked about so the plates come out uneven.
    count, ways = 30, []
    for k in range(count):
        y = 1 - 2 * (k + .5) / count
        a = k * 2.39996
        ways.append(unit(v(np.cos(a) * np.sqrt(1 - y * y), y, np.sin(a) * np.sqrt(1 - y * y)) + rng.normal(0, .17, 3)))
    planes = [(w, R * rng.uniform(.9, 1.0)) for w in ways]
    low, mid, high = Mesh("CrustLow", DEEP), Mesh("Crust", VOID), Mesh("CrustTop", LILAC)
    magma = Mesh("Magma", PINK, "Neon")
    wound = unit(v(-.8, .28, -.55))  # the broken side looks back down the lane
    for poly, n in polytope(planes):
        face(magma, [p * .89 for p in poly], n)
        near = n @ wound
        tone = low if n[1] < -.3 else mid if n[1] < .5 else high
        push = 0.
        poly = merged(poly, 11)
        if near > .93:  # only a sunken island is left here, adrift on the magma
            crust(low, [p * .9 for p in poly], n, 7, 2.5, 2.5, sink=2)
            continue
        if near > .62:
            push = 5 + 12 * (near - .62)
        shell = [p + n * push for p in poly]
        lid, m = crust(tone, shell, n, 3.3, 0, 2.2, sink=9, closed=True)
        # A smaller second step on the biggest plates.
        size = np.mean([np.linalg.norm(p - np.mean(lid, axis=0)) for p in lid])
        if size > 13:
            crust(tone, merged(lid, 8), n, size * .24, 3.0, 1.6, sink=.5)
    # Pieces drifting out of the wound.
    for k, (off, s) in enumerate(((v(-62, 26, -36), 9), (v(-56, 6, -56), 6.5), (v(-72, 12, -30), 5), (v(-44, 48, -42), 6))):
        r = np.random.default_rng(k + 60)
        rock = polytope([(unit(r.normal(size=3)), s * r.uniform(.6, 1)) for _ in range(7)] + [(v(*w), s) for w in np.vstack([np.eye(3), -np.eye(3)])])
        for poly, n in rock:
            face(mid if k % 2 else high, [p + off for p in poly], n)
    # The ring: broken slabs around a tilted octagon, some missing.
    ring = Mesh("Ring", (168, 112, 240))
    tilt = turn(28, 0, 0) @ turn(0, 14, -20)
    r = np.random.default_rng(5)
    edges, a = [], 0.
    while a < 352:
        edges.append((a, min(a + r.uniform(17, 34), 360))); a = edges[-1][1]
    for k, (a, b) in enumerate(edges):
        if k in (3, 9):
            continue
        a, b = np.radians([a + 1.6, b - 1.6])
        inner, outer, y = 66 + r.uniform(-2, 2), 84 + r.uniform(-5, 4), r.uniform(-1.5, 1.5)
        flat = [tilt @ v(np.cos(t) * q, y, np.sin(t) * q) for t, q in ((a, inner), (b, inner), (b, outer), (a, outer))]
        up = tilt @ v(0, 1, 0)
        for way in (up, -up):
            crust(ring, flat, way, 0, 3.0, 2.2)
    parts = [low, mid, high, magma, ring]
    return parts


BUILDERS = {"CrystalTree": crystal_tree, "Obelisk": obelisk, "FloatRock": float_rock,
            "Crystal": small_crystal, "Shard": shard, "Cube": cube,
            "CaveArch": cave_arch, "WallDrip": wall_drip, "Gate": gate, "Planet": planet}


def build_all():
    props = {name: make() for name, make in BUILDERS.items()}
    # The planet floats: its lowest point is 25 studs up.
    lift = v(0, 25 - min(t[:, 1].min() for m in props["Planet"] for t in m.tris), 0)
    for m in props["Planet"]:
        m.tris = [t + lift for t in m.tris]
        m.pivot = lift.copy() if m.pivot is None else m.pivot + lift
    return props


# PICTURES ---------------------------------------------------------------------
def night_render():
    """sculpt.render with this biome's sky and ground instead of the meadow's."""
    c = lambda k: "v(%f, %f, %f)" % tuple(x / 255 for x in PALETTE[k])
    code = inspect.getsource(sculpt.render)
    for old, new in (("v(.13, .52, .93)", c("SkyTop")), ("v(.55, .82, 1)", c("SkyHorizon")),
                     ("v(.22, .8, .14)", c("GroundA")), ("v(.13, .66, .1)", c("GroundB"))):
        assert old in code
        code = code.replace(old, new)
    space = dict(vars(sculpt)); exec(code, space)
    return space["render"]


def moved(meshes, by):
    out = []
    for m in meshes:
        k = Mesh(m.name, m.color, m.material); k.tris = [t + by for t in m.tris]; out.append(k)
    return out


def inside_out(meshes, views):
    """Share of visible pixels that show the back of a face, worst view."""
    tris = np.array([t for m in meshes for t in m.tris])
    n = np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0]); worst = 0.
    middle = (tris.min((0, 1)) + tris.max((0, 1))) / 2
    reach = np.linalg.norm(tris.max((0, 1)) - tris.min((0, 1))) / 2
    for way in views:
        way = unit(way)
        _, index = raster(tris, look(middle + way * reach * 3, middle), middle + way * reach * 3, 500, half=reach)
        seen = index[index >= 0]
        worst = max(worst, float(np.mean(n[seen] @ way < 0)))
    return worst


VIEWS = {"three": (-.62, .34, -.7), "back": (.7, .4, .6)}
AROUND = [(x, y, z) for x in (-1, .2, 1) for y in (.12, .7) for z in (-1, .3, 1)]
FRONT = [(x, y, -1) for x in (-.6, .01, .6) for y in (-.3, 0, .5)]
BELOW = [(x, -.6, z) for x in (-1, 0, 1) for z in (-1, .3)]


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    draw, props = night_render(), build_all()
    want = sys.argv[1:]
    cells = []
    for name, parts in props.items():
        pts = np.concatenate([np.array(m.tris).reshape(-1, 3) for m in parts])
        a, b = pts.min(0), pts.max(0)
        flat = name in ("CaveArch", "WallDrip")
        print(f"{name:12} {sum(len(m.tris) for m in parts):5} tris  size {np.round(b - a, 1)}  low {a.round(2)} high {b.round(2)}  "
              f"backfaces {inside_out(parts, FRONT if flat else AROUND):.4f} below {inside_out(parts, FRONT if flat else BELOW):.4f}  {({m.name: len(m.tris) for m in parts})}")
        if want and name not in want:
            continue
        middle, reach = (a + b) / 2, np.linalg.norm(b - a) / 2
        way = unit(v(-.45, .2, -.85) if flat else v(*VIEWS["three"]))
        cells.append(draw(parts, OUT / f"{name}.png", middle + way * reach * 4.2, middle, size=600, focal=3.7))
    if not want:  # the planet from the lane's height, close and from 1,500 studs
        planet_, up = props["Planet"], v(0, 80, 0)
        cells.append(draw(planet_, OUT / "Planet_lane.png", v(-300, 45, -20), up, size=600, focal=2.2))
        cells.append(draw(planet_, OUT / "Planet_far.png", v(-1450, 60, -380), up, size=600, focal=1.43 * 3))
    while len(cells) % 4:
        cells.append(np.zeros_like(cells[0]))
    png(OUT / "sheet.png", np.concatenate([np.concatenate(cells[i:i + 4], 1) for i in range(0, len(cells), 4)], 0))
    if not want or "scene" in want:
        x, scene = -46, []
        for name, step in (("WallDrip", 7), ("CrystalTree", 13), ("Crystal", 6), ("Obelisk", 11), ("Shard", 7), ("FloatRock", 12), ("Cube", 9), ("Gate", 12), ("CaveArch", 13)):
            x += step / 2 + 2; scene += moved(props[name], v(x, 0, 0)); x += step / 2
        scene.append(figure(-20, -5))
        wide = draw(scene, OUT / "lineup.png", v(8, 14, -150), v(8, 11, 0), size=1600, focal=2.7)
        png(OUT / "lineup.png", wide[440:1040])
        draw(props["Planet"] + [figure(-130, -60)], OUT / "Planet_low.png", v(-230, 8, -110), v(0, 85, 0), size=900, focal=2.0)
        draw(props["Planet"], OUT / "Planet_back.png", v(230, 150, 160), v(0, 80, 0), size=900, focal=2.2)
