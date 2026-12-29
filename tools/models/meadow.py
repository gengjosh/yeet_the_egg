"""Meadow biome props: big calm axe-cut shapes.   python tools/models/meadow.py [name ...]

Every prop stands at the origin with y=0 as its lowest point. Wall pieces have
the wall at z=0 and stick out towards -Z. The windmill looks towards -X.
"""
import pathlib
import sys

import numpy as np

import sculpt
from sculpt import figure, png, render, v

OUT = pathlib.Path(__file__).resolve().parents[2] / "assets" / "meadow"
LEAF_LOW, LEAF, LEAF_TOP = (38, 154, 38), (74, 196, 40), (124, 224, 56)
BARK = (134, 76, 40)
WHITE, WHITE_LOW = (250, 250, 250), (196, 214, 232)
ROCK, ROCK_LOW = (164, 216, 244), (104, 168, 216)
ARCH, ARCH_LOW = (172, 224, 252), (104, 178, 230)
GRASS, GRASS_LOW = (76, 206, 36), (34, 152, 22)
HEART = (255, 190, 24)
CREAM, CREAM_LOW, RED, RED_LOW = (255, 238, 196), (238, 200, 142), (226, 62, 40), (164, 36, 36)
WOOD, STONE, STONE_LOW = (112, 62, 38), (164, 200, 224), (106, 146, 184)


class Mesh(sculpt.Mesh):
    """Also remembers where each solid starts, so every one can be checked on its own."""
    def __init__(self, *a, **k):
        super().__init__(*a, **k); self.starts = []

    def solid(self, *a, **k):
        self.starts.append(len(self.tris)); super().solid(*a, **k)

    def loft(self, *a, **k):
        self.starts.append(len(self.tris)); super().loft(*a, **k)

    def skin(self, *a, **k):
        self.starts.append(len(self.tris)); super().skin(*a, **k)


# BUILDING BLOCKS ----------------------------------------------------------------
def boxy(c, y, w, d, cut=.3, spin=0., ups=(0,), jit=None, tilt=(0, 0)):
    """A level ring: a rectangle with chopped corners, eight points."""
    x, z, k = w / 2, d / 2, min(w, d) / 2 * cut * 2
    pts = [(x, z - k), (x, k - z), (x - k, -z), (k - x, -z), (-x, k - z), (-x, z - k), (k - x, z), (x - k, z)]
    a = np.radians(spin); ca, sa = np.cos(a), np.sin(a)
    out = []
    for i, (px, pz) in enumerate(pts):
        if jit is not None:
            px, pz = px * jit[i], pz * jit[i]
        out.append(v(c[0] + px * ca - pz * sa, y + ups[i % len(ups)] + tilt[0] * px + tilt[1] * pz, c[1] + px * sa + pz * ca))
    return out


def tuft(mesh, at, size, spin=0., seed=0, hem=.13, crown=.74, lean=(0, 0), cut=.17):
    """One leaf mass: a chunky block with a jagged hem, steep sides and a slanted, chopped top."""
    rng = np.random.default_rng(seed)
    (x, y, z), (w, h, d) = at, size
    jit = rng.uniform(.93, 1.06, 8)
    teeth = [h * hem * k * rng.uniform(.7, 1.3) for k in (1, -1, -.5, 1.1, -.9, .4, 1, -1.1)]
    slope = rng.uniform(.1, .2, 2) * rng.choice((-1, 1), 2)
    c = lambda t: (x + lean[0] * t, z + lean[1] * t)
    mesh.loft([boxy(c(0), y + h * .22, w * .7, d * .7, cut, spin),
               boxy(c(.1), y + h * .16, w, d, cut, spin, teeth, jit),
               boxy(c(.7), y + h * .72, w * .93, d * .93, cut, spin, jit=jit, tilt=slope),
               boxy(c(1), y + h, w * crown, d * crown, cut, spin, jit=jit, tilt=slope * .7)])


def bar(mesh, a, b, wide, deep, up=(0, 1, 0), end=1., cut=.28):
    """A thick chamfered beam from a to b; `end` scales the far end."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    f = (b - a) / np.linalg.norm(b - a)
    s = np.cross(f, up); s /= np.linalg.norm(s)
    t = np.cross(s, f)
    def ring(p, k):
        x, y = wide / 2 * k, deep / 2 * k; q = min(x, y) * cut * 2
        return [p + s * i + t * j for i, j in ((x, q - y), (x, y - q), (x - q, y), (q - x, y), (-x, y - q), (-x, q - y), (q - x, -y), (x - q, -y))]
    mesh.skin([ring(a, 1), ring(b, end)])


def block(mesh, low, high, taper=.9, bevel=.18):
    """A brick with a narrower, bevelled top and no underside."""
    (x0, y0, z0), (x1, y1, z1) = low, high
    c, w, d = ((x0 + x1) / 2, (z0 + z1) / 2), x1 - x0, z1 - z0
    b = min(w, d, y1 - y0) * bevel
    q = lambda y, k, off: [v(c[0] + i * (w * k / 2 - off), y, c[1] + j * (d * k / 2 - off)) for i, j in ((1, 1), (1, -1), (-1, -1), (-1, 1))]
    mesh.loft([q(y0, 1, 0), q(y1 - b, taper, 0), q(y1, taper, b)], cap=(False, True))


def trunk(mesh, path, seed=0, sides=6):
    """Flared trunk: path of (x, y, z, radius); the lowest ring becomes a rooted star."""
    rng, rings = np.random.default_rng(seed), []
    jit = rng.uniform(.86, 1.14, sides)
    for k, (x, y, z, r) in enumerate(path):
        ring = []
        for i in range(sides):
            a = 2 * np.pi * (i + .2) / sides + k * .12
            rr = r * jit[i] * ((1.35 if i % 2 else .8) if k == 0 else 1)
            ring.append(v(x + np.cos(a) * rr, y, z - np.sin(a) * rr))
        rings.append(ring)
    mesh.loft(rings, cap=(False, True))


def prism(mesh, outline, back, front, bevel):
    """A stone standing out of a wall at z=0: outline in x and y, chiselled front, no back."""
    m = np.mean(outline, axis=0)
    def layer(z, off):
        out = []
        for x, y in outline:
            d = np.array([x, y]) - m
            out.append(v(*(m + d * (1 - off / np.linalg.norm(d))), z))
        return out
    n, rings = len(outline), [layer(back, 0), layer(front + bevel, 0), layer(front, bevel * 1.3)]
    faces = [[a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]] for a, b in zip(rings, rings[1:]) for i in range(n)]
    mesh.solid(faces + [rings[-1]])


# TREES --------------------------------------------------------------------------
def tree():
    return [Mesh("Trunk", BARK), Mesh("LeavesLow", LEAF_LOW), Mesh("Leaves", LEAF), Mesh("LeavesTop", LEAF_TOP)]


def oak():
    bark, low, mid, top = parts = tree()
    trunk(bark, [(0, 0, 0, 2.5), (.1, 1.5, 0, 1.6), (-.2, 5, .1, 1.25), (0, 8, 0, 1.6)], 3)
    bar(bark, v(0, 4.2, 0), v(3.6, 7.2, -1.6), 1.3, 1.3, end=.8)
    tuft(low, (-.6, 5.6, .4), (12.5, 4.6, 11.5), 8, 1)
    tuft(low, (4.6, 5.8, -2.2), (6.4, 3.8, 6.2), 32, 2)
    tuft(mid, (.5, 8.6, 0), (10.6, 4.4, 9.8), 24, 3)
    tuft(mid, (-4.2, 8, -2.6), (5.2, 3.6, 5.2), -14, 4)
    tuft(top, (-.4, 11.8, .3), (7.4, 4.2, 6.8), 44, 5, crown=.66)
    return parts


def tower():
    bark, low, mid, top = parts = tree()
    trunk(bark, [(0, 0, 0, 2.1), (0, 1.4, 0, 1.35), (.1, 5, 0, 1.15)], 5)
    tuft(low, (0, 3.6, 0), (9.6, 5.6, 9), 6, 11, crown=.7)
    tuft(low, (.3, 7.8, .1), (8.2, 5.2, 7.8), 38, 12, crown=.66)
    tuft(mid, (-.2, 11.6, -.1), (7, 5, 6.6), 12, 13, crown=.64)
    tuft(mid, (.2, 15, .1), (5.6, 4.4, 5.4), 46, 14, crown=.6)
    tuft(top, (0, 18, 0), (4.2, 4.2, 4), 20, 15, crown=.5)
    return parts


def lean():
    bark, low, mid, top = parts = tree()
    trunk(bark, [(-1.6, 0, 0, 2.2), (-1.3, 1.3, 0, 1.4), (.2, 4.2, 0, 1.1), (2.4, 7, .2, 1.2)], 8)
    bar(bark, v(-.7, 3, 0), v(-3.4, 5.4, .8), 1.1, 1.1, end=.8)
    tuft(low, (2.6, 5, .2), (9.4, 4, 8.6), 14, 21, lean=(.6, 0))
    tuft(low, (-3.8, 4.4, .9), (4.4, 3, 4.2), 30, 22)
    tuft(mid, (3.6, 7.4, -.1), (7.4, 3.8, 7), 40, 23, lean=(.5, 0))
    tuft(top, (4.4, 9.9, 0), (4.8, 3.2, 4.6), 12, 24, crown=.62, lean=(.5, 0))
    return parts


# SMALL PROPS ----------------------------------------------------------------------
def bush():
    low, top = parts = [Mesh("LeavesLow", LEAF_LOW), Mesh("LeavesTop", LEAF_TOP)]
    tuft(low, (-.7, -.4, .1), (3.8, 2.7, 3.6), 10, 31, hem=.08, crown=.66)
    tuft(low, (1.7, -.35, -.5), (3, 2.1, 2.8), 38, 32, hem=.08, crown=.66)
    tuft(top, (-.8, 1.5, .2), (2.9, 2.5, 2.7), 36, 33, hem=.2, crown=.6)
    tuft(top, (.5, -.3, -1.5), (1.9, 1.7, 1.7), -16, 34, hem=.08, crown=.6)
    return parts


def fence():
    post, rail = parts = [Mesh("Posts", WHITE), Mesh("Rails", WHITE_LOW)]
    for x, w, h, tip in ((-3.75, 1.6, 4.1, .2), (-1.25, 1.35, 3.6, -.2), (1.25, 1.55, 4.3, -.15), (3.75, 1.4, 3.75, .22)):
        q = lambda y, k, d: [v(x + i * w * k / 2, y, j * d / 2) for i, j in ((1, 1), (1, -1), (-1, -1), (-1, 1))]
        ridge = [v(x + tip + i * .16, h, j * .3) for i, j in ((1, 1), (1, -1), (-1, -1), (-1, 1))]
        post.loft([q(0, 1.12, 1.3), q(.7, .92, 1.), q(h - .95, 1, 1.), ridge], cap=(False, True))
    for y in (1.15, 2.45):
        bar(rail, v(-5, y, 0), v(5, y, 0), .56, .74)
    return parts


def rock():
    low, top = parts = [Mesh("RockLow", ROCK_LOW), Mesh("Rock", ROCK)]
    def boulder(mesh, rings, jit, cut, spin):
        mesh.loft([boxy((x, z), y, w, d, cut, spin, jit=jit, tilt=t) for x, z, y, w, d, t in rings], cap=(False, True))
    jit = (1.06, .94, 1.1, .96, .92, 1.08, 1., .9)
    boulder(low, [(0, 0, 0, 5, 4.2, (0, 0)), (0, 0, 1.5, 5.2, 4.4, (.12, .1)), (.1, 0, 2.1, 4.6, 3.8, (.2, .12))], jit, .2, 8)
    boulder(top, [(.3, .1, 1.5, 3.9, 3.2, (.2, .1)), (.5, .1, 3.4, 3.4, 2.8, (.42, .16)), (.7, .2, 4, 2, 1.7, (.42, .16))], jit[::-1], .18, 22)
    boulder(top, [(-2.6, -1.2, 0, 2.3, 2.1, (0, 0)), (-2.6, -1.2, 1.2, 2.1, 1.9, (-.3, .15)), (-2.5, -1.2, 1.6, 1.2, 1.1, (-.3, .15))], jit, .16, -24)
    return parts


def flower():
    leaf, petal, heart = parts = [Mesh("Stems", LEAF_LOW), Mesh("Petals", WHITE), Mesh("Hearts", HEART)]
    for (x, z), foot, y, r, turn, tip in (((-.1, -.1), (0, 0), 2.0, 1.0, 10, (-.35, -.5)), ((.95, .3), (.25, .1), 1.35, .74, 40, (.45, -.35)), ((-.75, .65), (-.2, .2), 1.15, .66, 0, (-.5, .3))):
        N = v(tip[0], 1, tip[1]); N /= np.linalg.norm(N)
        X = np.cross(N, v(0, 0, 1)); X /= np.linalg.norm(X); Y = np.cross(N, X)
        c = v(x, y, z)
        bar(leaf, v(foot[0], -.05, foot[1]), c, .26, .26, up=(0, 0, 1), cut=.2)
        for k in range(5):
            a = np.radians(turn + k * 72); d, s = X * np.cos(a) + Y * np.sin(a), Y * np.cos(a) - X * np.sin(a)
            petal.plate((c, d, s, N), [(.1, 0), (.6 * r, -.44 * r), (1.04 * r, -.26 * r), (1.1 * r, .2 * r), (.62 * r, .44 * r)], -.08 * r, .16 * r, .72)
        heart.plate((c, X, Y, N), [(r * .36 * np.cos(q), r * .36 * np.sin(q)) for q in np.arange(5) * 2 * np.pi / 5], 0, .3 * r, .6)
    for a, l in ((-150, 1.5), (-60, 1.4), (20, 1.5), (110, 1.3)):
        d = v(np.cos(np.radians(a)), 0, np.sin(np.radians(a)))
        leaf.horn([v(0, -.02, 0), d * l * .55 + v(0, .62, 0), d * l + v(0, .35, 0)], [.4, .72, 0], .16, v(0, 1, 0) - d * .4)
    return parts


# WALLS ------------------------------------------------------------------------------
def cave_arch():
    low, top = parts = [Mesh("ArchLow", ARCH_LOW), Mesh("Arch", ARCH)]
    # Outline points of every stone, then how far it sticks out.
    for mesh, out, pts in (
        (low, 2.9, [(-8.4, 0), (-4.4, 0), (-4.5, 3.6), (-7.9, 4.1)]),
        (top, 2.2, [(-7.5, 4.1), (-4.5, 3.6), (-4.5, 8.4), (-7.7, 9.6)]),
        (low, 2.6, [(-7.9, 9.7), (-4.5, 8.4), (-2.5, 10.8), (-3.15, 13.6), (-6.3, 13.2)]),
        (top, 3.0, [(-2.5, 10.8), (2.1, 11), (3.1, 15.3), (-.2, 16.2), (-3.5, 15.1)]),
        (low, 2.3, [(2.1, 11), (4.5, 8.2), (7.6, 9.4), (6.9, 12.2), (2.68, 13.5)]),
        (top, 2.0, [(4.5, 8.2), (4.5, 4.8), (7.3, 5.1), (7.4, 9.3)]),
        (low, 2.8, [(4.5, 4.8), (4.4, 0), (8.0, 0), (7.9, 5.2)]),
    ):
        prism(mesh, pts, .3, -out, .5)
    return parts


def wall_drip():
    low, top = parts = [Mesh("DripLow", GRASS_LOW), Mesh("Drip", GRASS)]
    H = 14.
    # (left, right, top, bottom on the left, bottom on the right, how far it sticks out), all measured down
    for mesh, columns in ((low, ((-5, -2.4, 3, 10.4, 10.9, .8), (-2.4, .6, 3, 14, 13.2, 1.3), (.6, 2.8, 3, 9, 8.6, .8), (2.8, 5, 3, 11.4, 12.2, 1.1))),
                          (top, ((-5, -3.4, 2.5, 6.6, 6.2, 1.5), (-3.4, -.4, 2.5, 8.6, 9.4, 2.1), (-.4, 1.7, 2.5, 6.4, 5.8, 1.6), (1.7, 5, 2.5, 8.2, 7.6, 2.2),
                                 (-5, -1.6, 0, 4.4, 4, 2.8), (-1.6, 2.2, 0, 3.4, 3.8, 3), (2.2, 5, 0, 4.8, 4.5, 2.7)))):
        for l, r, up, hl, hr, out in columns:
            T = H - up
            b = .4
            back = [v(l, T, 0), v(r, T, 0), v(r, H - hr, 0), v(l, H - hl, 0)]
            edge = [v(l, T, b - out), v(r, T, b - out), v(r, H - hr + .2, b - out), v(l, H - hl + .2, b - out)]
            face = [v(l + b * .6, T, -out), v(r - b * .6, T, -out), v(r - b * .6, H - hr + .9, -out), v(l + b * .6, H - hl + .9, -out)]
            mesh.solid([[p[i], p[(i + 1) % 4], q[(i + 1) % 4], q[i]] for p, q in ((back, edge), (edge, face)) for i in range(4)] + [face])
    return parts


# WINDMILL -----------------------------------------------------------------------------
HUB = v(-21.5, 56, 0)


def windmill():
    names = (("StoneLow", STONE_LOW), ("Stone", STONE), ("TowerLow", CREAM_LOW), ("Tower", CREAM), ("Red", RED), ("RedLow", RED_LOW), ("Wood", WOOD))
    stone_low, stone, wall_low, wall, red, red_low, wood = parts = [Mesh(*n) for n in names]
    sails, frame = Mesh("Sails", WHITE, pivot=HUB), Mesh("SailsFrame", RED, pivot=HUB)
    o = (0, 0)
    # Foot: two steps of stone, with big loose blocks breaking the outline.
    stone_low.loft([boxy(o, 0, 37, 37, .26), boxy(o, 3.6, 35.4, 35.4, .26), boxy(o, 4.4, 33.6, 33.6, .26)], cap=(False, True))
    stone.loft([boxy(o, 4.2, 32, 32, .27), boxy(o, 8, 30.4, 30.4, .27), boxy(o, 8.9, 28.4, 28.4, .27)], cap=(False, True))
    for mesh, x, z, w, d, h in ((stone, -13, -14, 9, 8, 5.6), (stone, 13, -14.5, 8, 9, 6.6), (stone, 14, 13, 8, 9, 5.4), (stone, -13.4, 14, 8, 8, 6.8),
                                (stone_low, -12.5, 11, 6, 7, 11), (stone_low, 12, -11, 6, 7, 11.4), (stone_low, -11, -12.4, 7, 5, 10.2), (stone_low, 11, 12, 7, 5, 10.6)):
        block(mesh, v(x - w / 2, 0, z - d / 2), v(x + w / 2, h, z + d / 2), .86)
    for k in range(3):
        block(stone if k % 2 else stone_low, v(-25 + k * 2.8, 0, -5.6 + k * .5), v(-12, 2.6 + k * 2.6, 5.6 - k * .5), .95, .22)
    # Tower: three tapering storeys, each stepping in above a red belt.
    wall_low.loft([boxy(o, 8, 27, 27, .27), boxy(o, 28, 22.4, 22.4, .27)], cap=(False, False))
    wall.loft([boxy(o, 28, 20.6, 20.6, .27), boxy(o, 50, 16, 16, .27)], cap=(False, False))
    red_low.loft([boxy(o, 24.6, 21.6, 21.6, .27), boxy(o, 27.2, 28.6, 28.6, .27), boxy(o, 28.8, 28.6, 28.6, .27), boxy(o, 29.4, 27.4, 27.4, .27)])
    red.loft([boxy(o, 40.2, 17.6, 17.6, .27), boxy(o, 40.8, 20, 20, .27), boxy(o, 42.6, 19.4, 19.4, .27), boxy(o, 43.2, 17, 17, .27)], cap=(False, False))
    ring = boxy(o, 29, 26.4, 26.4, .27)
    for a, b in zip(ring, ring[1:] + ring[:1]):
        block(red, a - v(.8, 0, .8), a + v(.8, 5, .8), .86)
        bar(red, a + v(0, 3.5, 0), b + v(0, 3.5, 0), .8, 1.1)
    # A few proud bricks, so the plaster is not bare.
    for sx, sz, offset, y, w in ((-1, -1, -1, 12.5, 6), (-1, -1, 1.6, 21, 4.6), (-1, 1, 1, 14, 6), (-1, 1, -1.6, 19.4, 4.6), (1, -1, 1.2, 13, 6), (1, 1, -1.2, 20, 6),
                                 (-1, -1, .6, 36, 4.4), (-1, 1, -.6, 45, 3.8), (1, -1, -.6, 46, 3.8), (1, 1, .6, 36, 4.4)):
        half = 13.5 - (y - 8) * .115 if y < 28 else 10.3 - (y - 28) * .1045
        N = v(sx, 0, sz) / 2 ** .5
        (wall if y < 28 else wall_low).plate((N * half * 1.032, v(-sz, 0, sx) / 2 ** .5, v(0, 1, 0), N),
                                             [(offset - w / 2, y), (offset + w / 2, y), (offset + w / 2, y + 2.6), (offset - w / 2, y + 2.6)], -.9, .5, .88)
    # Cap: three stepped roof tiers with hard straight slopes, light over dark eaves.
    for y0, y1, w0, w1, x0, x1 in ((52.6, 61, 27.4, 19.4, -14.2, 12.6), (60, 68, 21.6, 12.4, -15, 10.6), (67, 74, 14.4, 5, -15.8, 8.4)):
        long, mid = x1 - x0, (x0 + x1) / 2
        red_low.loft([boxy((mid, 0), y0 - .8, long - 3, w0 - 3, .1), boxy((mid, 0), y0 + .4, long - 1, w0 - 1, .1)], cap=(True, False))
        red.loft([boxy((mid, 0), y0 + .4, long, w0, .1), boxy((mid, 0), y0 + 1.9, long, w0, .1), boxy((mid + 1, 0), y1, long - 3, w1, .1)])
    red_low.loft([boxy(o, 48, 16.4, 16.4, .27), boxy(o, 51.6, 23, 22.6, .27), boxy(o, 53, 22, 21.6, .27)], cap=(False, False))
    gable = [(-6.4, 48.6), (-7.8, 51), (-7.8, 60), (-5, 64.6), (5, 64.6), (7.8, 60), (7.8, 51), (6.4, 48.6)]
    F = lambda x: (v(x, 0, 0), v(0, 0, 1), v(0, 1, 0), v(-1, 0, 0))
    wall.plate(F(-13.4), gable, -4, 2.8, .92)
    for x, h in ((-11, 78), (-4.5, 76.6), (2, 75.2)):
        block(red_low, v(x - 2.4, 72.6, -1.9), v(x + 2.4, h, 1.9), .8, .3)
    # Door and windows on the player's side, windows on the lane sides too.
    def opening(face, z, y, w, h, out, mesh_in, mesh_out):
        origin, X = (v(-out, 0, 0), v(0, 0, 1)) if face == "front" else (v(0, 0, out * face), v(1, 0, 0))
        N = origin / np.linalg.norm(origin)
        arch = lambda k: [(z - w / 2 - k, y - k), (z + w / 2 + k, y - k), (z + w / 2 + k, y + h * .68), (z + w * .2 + k * .5, y + h + k), (z - w * .2 - k * .5, y + h + k), (z - w / 2 - k, y + h * .68)]
        mesh_out.plate((origin, X, v(0, 1, 0), N), arch(1.1), -2.4, .5, .93)
        mesh_in.plate((origin, X, v(0, 1, 0), N), arch(0), 0, .9, .86)
    opening("front", 0, 9, 7, 11.6, 12.9, wood, red)
    opening("front", 0, 32.6, 4.4, 5.6, 9.9, wood, red_low)
    for s in (-1, 1):
        opening(s, 0, 15, 5, 7, 12.4, wood, red)
        opening(s, 0, 32.6, 4.4, 5.6, 9.9, wood, red_low)
    # Sails: a spar and three big boards each, a red one at the tip.
    bar(wood, v(-12, 56, 0), HUB + v(1.2, 0, 0), 4.4, 4.4)
    frame.plate((HUB, v(0, 0, 1), v(0, 1, 0), v(-1, 0, 0)), [(4.2 * np.cos(a), 4.2 * np.sin(a)) for a in np.radians(np.arange(6) * 60 + 15)], -1.4, 2.6, .6, .8)
    for k in range(4):
        a = np.radians(k * 90 + 18)
        d, s, n = v(0, np.sin(a), np.cos(a)), v(0, np.cos(a), -np.sin(a)), v(-1, 0, 0)
        bar(frame, HUB + d * 2, HUB + d * 34, 3, 2.4, up=n, end=.8)
        tilt = s * .985 - n * .17; face = n * .985 + s * .17
        f = (HUB, d, tilt, face)
        for mesh, r0, r1, w0, w1 in ((sails, 6.6, 15.4, 9.4, 11), (sails, 16, 24.6, 12, 13.4), (frame, 25.2, 33.4, 14.4, 13)):
            mesh.plate(f, [(r0, -.6), (r1, -.6), (r1, w1 - 1.2), (r1 - 1.2, w1), (r0, w0)], -.8, .9, .9, .3)
    return parts + [sails, frame]


PROPS = {"Oak": oak, "Tower": tower, "Lean": lean, "Bush": bush, "Fence": fence, "Rock": rock, "Flower": flower,
         "CaveArch": cave_arch, "WallDrip": wall_drip, "Windmill": windmill}


def build_all():
    props = {name: make() for name, make in PROPS.items()}
    for parts in props.values():
        lowest = min(t[:, 1].min() for m in parts for t in m.tris)
        for m in parts:
            m.tris = [t - v(0, lowest, 0) for t in m.tris]
            if m.pivot is not None:
                m.pivot = m.pivot - v(0, lowest, 0)
    return props


# CHECKS AND PICTURES ----------------------------------------------------------------------
def inside_out(mesh):
    """Triangles whose outward side points into their own solid (separate solids are judged alone)."""
    t = np.array(mesh.tris)
    group, bad = np.searchsorted(mesh.starts, np.arange(len(t)), side="right"), 0
    n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); n /= np.linalg.norm(n, axis=1, keepdims=True)
    for i in range(len(t)):
        s = t[group == group[i]]; o = v(.35, .33, .32) @ t[i] + n[i] * 1e-4
        e1, e2 = s[:, 1] - s[:, 0], s[:, 2] - s[:, 0]
        h = np.cross(n[i], e2); d = (e1 * h).sum(1); d = np.where(np.abs(d) < 1e-9, np.inf, d)
        q0 = o - s[:, 0]; a = (q0 * h).sum(1) / d; q = np.cross(q0, e1); b = (q @ n[i]) / d; far = (e2 * q).sum(1) / d
        bad += int(((a > 0) & (b > 0) & (a + b < 1) & (far > 0)).sum() % 2)
    return bad


def moved(parts, x, z, y=0., turn=0.):
    a = np.radians(turn); R = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    out = []
    for m in parts:
        c = Mesh(m.name, m.color, m.material); c.tris = [t @ R.T + v(x, y, z) for t in m.tris]; out.append(c)
    return out


def wall(x0, x1, height, dark=()):
    """A stand-in dirt wall for pictures of wall pieces, with dark cave holes."""
    m, hole = Mesh("Wall", (132, 82, 54), "Plain"), Mesh("Hole", (14, 16, 34), "Plain")
    q = lambda a, b, y, z: [v(a, 0, z), v(b, 0, z), v(b, y, z), v(a, y, z)]
    for mesh, a, b, y, z in [(m, x0, x1, height, 0)] + [(hole, c - 5, c + 5, 12, -.1) for c in dark]:
        p = q(a, b, y, z); mesh.tris += [np.array([p[0], p[2], p[1]]), np.array([p[0], p[3], p[2]])]
    return [m] + ([hole] if dark else [])


def shoot(name, parts):
    pts = np.concatenate([np.array(m.tris).reshape(-1, 3) for m in parts])
    size, at = pts.max(0) - pts.min(0), (pts.max(0) + pts.min(0)) / 2
    r = np.linalg.norm(size) / 2 * 1.05
    extra = []
    if name == "CaveArch":
        extra = wall(-14, 14, 20, (0,)) + [figure(-1.5, -5)]
    if name == "WallDrip":
        parts, extra = [m for x in (-10, 0, 10) for m in moved(parts, x, 0, 20)], wall(-15, 15, 34) + [figure(0, -5)]
        at, r = v(0, 17, 0), 20
    if name == "Fence":
        parts = parts + moved(parts, 10, 0); at = v(5, 2, 0); r = 9.5
    front = v(-1, .1, 0) if name in ("Windmill", "Oak", "Tower", "Lean") else v(0, .12, -1)
    images = []
    for shot, way in (("three_quarter", v(-.72, .36, -.62)), ("front", front)):
        way = way / np.linalg.norm(way)
        images.append(render(parts + extra, OUT / f"{name}_{shot}.png", at + way * r * 4.4, at, size=700, focal=4.0))
    return images


def lineup(p):
    row, x = [], 0
    for name, gap in (("Oak", 9), ("Lean", 16), ("Tower", 13), ("Bush", 11), ("Rock", 9), ("Flower", 5), ("Fence", 7)):
        x += gap; row += moved(p[name], x, 0)
    row += [figure(16.5, -6), figure(44, -1)] + moved(p["CaveArch"], 81, 6) + [m for i in range(8) for m in moved(p["WallDrip"], 5 + i * 10, 6, 20)]
    row += [t for m in [wall(0, 92, 34, (81,))] for t in moved(m, 0, 6)]
    image = render(row, OUT / "lineup.png", v(45, 20, -105), v(45, 14, 0), size=1400, focal=2.1)[330:1000]
    png(OUT / "lineup.png", image)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    props, only = build_all(), sys.argv[1:]
    for name, parts in props.items():
        pts = np.concatenate([np.array(m.tris).reshape(-1, 3) for m in parts])
        print(f"{name:9}", sum(len(m.tris) for m in parts), "size", (pts.max(0) - pts.min(0)).round(1), "from", pts.min(0).round(1),
              {m.name: (len(m.tris), m.color) for m in parts}, "inside-out", [inside_out(m) for m in parts],
              *{tuple(m.pivot.round(2)) for m in parts if m.pivot is not None})
    rows = []
    for name in only or PROPS:
        if name in PROPS:
            rows.append(np.concatenate(shoot(name, props[name]), 1))
    if not only or "views" in only:
        lineup(props)
        mill = props["Windmill"]
        render(mill + [figure(-60, 8)], OUT / "Windmill_low.png", v(-95, 6, 38), v(0, 40, 0), size=900, focal=1.43)
        # A Roblox camera (70 degrees tall) from 500 and 1,500 studs, the second also enlarged four times.
        for far, focal, tag in ((500, 1.43, "far_500"), (1500, 1.43, "far_1500"), (1500, 11, "far_1500_zoom")):
            render(mill, OUT / f"Windmill_{tag}.png", v(-far, 20, -60), v(0, 40, 0), size=600, focal=focal)
    if rows:
        if len(rows) % 2:
            rows.append(np.zeros_like(rows[0]))
        k = 2 if len(rows) <= 4 else 5
        sheet = np.concatenate([np.concatenate(rows[i::2], 0) for i in (0, 1)], 1)
        png(OUT / ("sheet.png" if not only else "_test.png"), sheet[::2, ::2])
