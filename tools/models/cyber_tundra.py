"""Cyber Tundra scenery: hewn ice, thick snow, one thin line of neon.   python tools/models/cyber_tundra.py [names]

build_all() returns {name: [Mesh, ...]}. Units are studs, every prop stands at the origin with y=0 as its foot.
Exceptions: WallDrip hangs, so y=0 is the top edge of the wall and it reaches down from there.
CaveArch and WallDrip belong on a wall whose plane is z=0 and which faces -Z. FrozenFall faces -X.
Gate looks the same from both sides, with lava at -X and tundra at +X, so it never needs turning.
"""
import pathlib
import sys

import numpy as np

import sculpt
from sculpt import Mesh, figure, look, png, raster, v

OUT = pathlib.Path(__file__).resolve().parents[2] / "assets" / "cyber_tundra"

SNOW, SHADE = (234, 246, 255), (164, 206, 250)
ICE_LIGHT, ICE, ICE_DEEP = (150, 216, 255), (78, 164, 255), (40, 102, 224)
ROCK, ROCK_LOW = (86, 128, 204), (54, 82, 158)
PINE, PINE_LOW, TRUNK = (34, 146, 134), (22, 104, 116), (92, 66, 84)
STEEL, NAVY, NEON = (74, 110, 190), (38, 56, 114), (90, 226, 255)
LAVA, LAVA_LOW = (222, 96, 34), (134, 40, 32)

PALETTE = {
    "GroundA": (226, 243, 255), "GroundB": (180, 219, 250),
    "WallA": (126, 176, 236), "WallB": (92, 142, 214),
    "Hill": (212, 234, 252),
    "SkyTop": (62, 118, 214), "SkyHorizon": (196, 230, 255),
    "Ambient": (150, 172, 208), "Fog": (200, 228, 252),
}


# SHAPES -----------------------------------------------------------------------
def shell(mesh, rings, low=True, high=True):
    """Joins rings of equal length and always turns the result outwards. A ring may be one repeated point."""
    n, sides, ends = len(rings[0]), [], ([], [])
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            sides += [(a[i], a[j], b[j]), (a[i], b[j], b[i])]
    for i in range(1, n - 1):
        ends[0].append((rings[0][0], rings[0][i + 1], rings[0][i]))
        ends[1].append((rings[-1][0], rings[-1][i], rings[-1][i + 1]))
    o = np.mean(rings[0], axis=0)
    flip = sum(np.dot(a - o, np.cross(b - o, c - o)) for a, b, c in sides + ends[0] + ends[1]) < 0
    for a, b, c in sides + (ends[0] if low else []) + (ends[1] if high else []):
        mesh.tri(a, c, b) if flip else mesh.tri(a, b, c)


def grown(ring, k, dy=0.):
    m = np.mean(ring, axis=0)
    return [m + (p - m) * v(k, 1, k) + v(0, dy, 0) for p in ring]


def footprint(cx, cz, sx, sz, rng, cut=.24, yaw=0., wild=.05):
    """A rectangle with two opposite corners hacked off."""
    a, b = cut * rng.uniform(.7, 1.3), cut * rng.uniform(.7, 1.3)
    pts = [(-1 + a, -1), (1, -1), (1, 1 - b), (1 - b, 1), (-1, 1), (-1, -1 + a)]
    if rng.random() < .5:
        pts = [(-x, z) for x, z in reversed(pts)]
    c, s = np.cos(np.radians(yaw)), np.sin(np.radians(yaw))
    out = []
    for x, z in pts:
        x, z = x * sx / 2 * (1 + rng.uniform(-wild, wild)), z * sz / 2 * (1 + rng.uniform(-wild, wild))
        out.append(v(cx + x * c + z * s, 0, cz - x * s + z * c))
    return out


def hewn(mesh, foot, y0, y1, rng, bevel=.6, taper=.9, tilt=0., low=False, high=True):
    """A rough-cut block on a footprint; returns its top ring so snow can sit on it."""
    lean = lambda p, k: p[0] * tilt * k
    body = [p + v(0, y0, 0) for p in foot]
    m = np.mean(body, axis=0)
    size = min(np.ptp([p[0] for p in foot]), np.ptp([p[2] for p in foot]))
    top = [m + (p - m) * v(taper, 1, taper) + v(0, y1 - y0 - bevel + (p[0] - m[0]) * tilt, 0) for p in body]
    lid = grown(top, 1 - 2 * bevel / size, bevel)
    shell(mesh, [body, top, lid], low=low, high=high)
    return top, lid


def snowcap(mesh, ring, thick, hang, rng, over=1.1, crown=.72):
    """A thick slab of snow on a ring: overhanging, with a jagged hem. Its hidden underside stays open."""
    m = np.mean(ring, axis=0)
    fine = []
    for a, b in zip(ring, ring[1:] + ring[:1]):
        fine += [a, a + (b - a) * rng.uniform(.38, .62)]
    drop = [hang * (rng.uniform(.75, 1.2) if i % 2 else rng.uniform(.05, .35)) for i in range(len(fine))]
    out = grown(fine, over)
    inner = grown(fine, .94, -.02 * thick)
    hem = [p - v(0, d, 0) for p, d in zip(out, drop)]
    edge = [p + v(0, thick * .55, 0) for p in grown(out, .985)]
    lid = [p + v(0, thick * rng.uniform(.9, 1.15), 0) for p in grown(out, crown)]
    shell(mesh, [inner, hem, edge, lid], low=False)


def basis(way):
    way = way / np.linalg.norm(way)
    x = np.cross(way, v(.31, .2, .93)); x /= np.linalg.norm(x)
    return x, np.cross(way, x), way


def shard(mesh, a, b, r, rng, sides=5, at=(0, .7, 1), wide=(.8, 1, 0), chisel=0., low=False, skew=.0, uneven=.2, high=True):
    """An angular ice crystal from a to b: `at` are the ring places, `wide` their radii."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    x, y, w = basis(b - a)
    turn = rng.uniform(0, 6.28)
    angles = turn + (np.arange(sides) + rng.uniform(-.18, .18, sides)) * 2 * np.pi / sides
    k = rng.uniform(1 - uneven, 1 + uneven, sides)
    rings = []
    for t, s in zip(at, wide):
        c = a + (b - a) * t
        ring = [c + (x * np.cos(q) + y * np.sin(q)) * r * s * f for q, f in zip(angles, k)]
        if 0 < t < 1 and skew:  # slanted shoulders, no neat pencil points
            ring = [p + w * np.cos(q - turn) * r * skew for p, q in zip(ring, angles)]
        rings.append(ring)
    if wide[-1] == 0:
        off = (x * np.cos(turn) + y * np.sin(turn)) * r * chisel
        rings[-1] = [b + off] * sides
    shell(mesh, rings, low=low, high=high)
    return rings


def split_shard(lowmesh, highmesh, a, b, r, rng, where=.35, sides=5, belly=.72, skew=.3, chisel=.3):
    """One crystal in two tones that meet in a zigzag."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    x, y, w = basis(b - a)
    turn, L = rng.uniform(0, 6.28), np.linalg.norm(b - a)
    angles = turn + (np.arange(sides) + rng.uniform(-.18, .18, sides)) * 2 * np.pi / sides
    k = rng.uniform(.82, 1.18, sides)
    spoke = [x * np.cos(q) + y * np.sin(q) for q in angles]
    at = lambda t, s, off: [a + w * (L * t + o) + d * r * s * f for d, f, o in zip(spoke, k, off)]
    flat = np.zeros(sides)
    zig = np.array([(1 if i % 2 else -1) * rng.uniform(.5, 1) for i in range(sides)]) * r * .55
    foot, seam = at(0, .78, flat), at(where, .78 + .22 * where / belly, zig)
    shoulder = at(belly, 1, np.cos(angles - turn) * r * skew)
    shell(lowmesh, [foot, seam], low=False, high=False)
    shell(highmesh, [seam, shoulder, [b + spoke[0] * r * chisel] * sides], low=False)


def cut(mesh, outline, back, front, bevel=.35):
    """A bevelled block cut from an x-y outline, its broken-edged face towards -Z. No back face."""
    c = np.mean(outline, axis=0)
    ring = lambda z, k: [v(c[0] + (x - c[0]) * k, c[1] + (y - c[1]) * k, z) for x, y in outline]
    size = np.ptp(np.array(outline), axis=0).min()
    shell(mesh, [ring(back, 1), ring(front + bevel, 1), ring(front, 1 - 2 * bevel / size)], low=False)


def star(cx, cz, y, corner, side, turn, rng, droop, wild=.07):
    """A four-cornered jagged ring: far low corners, near high sides."""
    out = []
    for i in range(8):
        a = np.radians(turn + i * 45 + rng.uniform(-6, 6))
        r = (side if i % 2 else corner) * (1 + rng.uniform(-wild, wild))
        out.append(v(cx + np.cos(a) * r, y - (0 if i % 2 else droop) * rng.uniform(.8, 1.2), cz + np.sin(a) * r))
    return out


# PROPS ------------------------------------------------------------------------
def pine():
    rng = np.random.default_rng(4)
    trunk, low, high, snow = Mesh("Trunk", TRUNK), Mesh("NeedlesLow", PINE_LOW), Mesh("Needles", PINE), Mesh("Snow", SNOW)
    hewn(trunk, footprint(0, 0, 2.6, 2.4, rng, .3), 0, 5, rng, .3, .8, high=False)
    # (hem height, reach, height, sideways lean, turn)
    tiers = [(3.6, 6.4, 6.0, 0, 0, 8), (7.6, 5.3, 5.4, .25, -.1, 50), (11.4, 4.1, 4.8, .1, .2, 15), (15.0, 2.8, 5.0, .4, 0, 62)]
    for k, (y, r, h, x, z, turn) in enumerate(tiers):
        mesh = low if k < 2 else high
        hem = star(x, z, y, r, r * .66, turn, rng, .9)
        mid = [v(x, y + h * .42, z) + (p - v(x, p[1], z)) * .62 for p in hem]
        top = [v(x + .1, y + h * .86, z) + (p - v(x, p[1], z)) * .05 for p in hem]
        under = [v(x, y + .5, z) + (p - v(x, p[1], z)) * .3 for p in hem]
        shell(mesh, [under, hem, mid, top])
        # Snow: a thick slab lying on the tier, its own jagged edge short of the needles.
        rim = [m * .5 + e * .5 + v(0, .28 + (0 if i % 2 else -.35), 0) for i, (m, e) in enumerate(zip(mid, hem))]
        lip = [p * v(1, 1, 1) + v(0, .75, 0) for p in grown(rim, .97)]
        peak = [q + v(0, .7 if k < 3 else .3, 0) for q in grown(mid, .72, h * .16)]
        tip = [v(x + .1, y + h * (1.0 if k < 3 else 1.1), z)] * 8
        tuck = [m + v(0, -.2, 0) for m in grown(mid, .9)]
        shell(snow, [tuck, rim, lip, peak, tip], low=False)
    return [trunk, low, high, snow]


def ice_spire():
    rng = np.random.default_rng(11)
    deep, mid, light, snow = Mesh("IceDeep", ICE_DEEP), Mesh("Ice", ICE), Mesh("IceLight", ICE_LIGHT), Mesh("Snow", SNOW)
    split_shard(deep, light, (0, -.2, 0), (1.6, 24, .5), 3.3, rng, .3, 6, .74)
    split_shard(deep, mid, (-1.5, -.2, 1.6), (-2.6, 19.5, 2.4), 2.5, rng, .32, 5, .8)
    for a, lean, L, r, top in ((200, 6.2, 16.5, 2.5, mid), (20, 6.8, 13, 2.3, mid), (285, 5.2, 11, 2.1, light),
                               (100, 5.6, 14, 2.2, mid), (330, 6.4, 7, 1.7, mid), (150, 6.6, 7.5, 1.7, light)):
        d = v(np.cos(np.radians(a)), 0, np.sin(np.radians(a)))
        split_shard(deep, top, d * 1.9 + v(0, -.2, 0), d * (1.9 + lean) + v(0, L, 0), r, rng, .34)
    for a, r, s, h in ((45, 4.6, 4.4, 1.5), (165, 4.2, 4.8, 1.9), (255, 4.4, 4.6, 1.4), (315, 4.2, 3.6, 1.8)):
        q = np.radians(a)
        hewn(snow, footprint(np.cos(q) * r, np.sin(q) * r, s, s * .8, rng, .3, -a), 0, h, rng, .6, .8)
    return [deep, mid, light, snow]


def beacon():
    rng = np.random.default_rng(7)
    navy, steel, snow, neon = Mesh("Navy", NAVY), Mesh("Steel", STEEL), Mesh("Snow", SNOW), Mesh("Glow", NEON, "Neon")
    square = lambda s, c=.3: [v(x * s / 2, 0, z * s / 2) for x, z in
                              ((-1 + c, -1), (1 - c, -1), (1, -1 + c), (1, 1 - c), (1 - c, 1), (-1 + c, 1), (-1, 1 - c), (-1, -1 + c))]
    hewn(navy, square(7.6), 0, 2.2, rng, .5, .94)
    hewn(steel, square(5.6), 2.2, 4.4, rng, .5, .9)
    # Four leaning corner posts around one thin glowing core.
    for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        ring = lambda y, out, s: [v(x * out + dx * s, y, z * out + dz * s) for dx, dz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        shell(navy, [ring(0, 3.0, 1.05), ring(4.6, 2.5, .95), ring(6.4, 1.45, .84), ring(13.4, 1.3, .72)], False, False)
    shell(neon, [[v(x * .8, y, z * .8) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for y in (4.3, 13.3)], False, False)
    band = lambda y0, y1, s: hewn(steel, square(s), y0, y1, rng, .35, .96, low=True)
    band(7.6, 9.4, 5)
    shell(neon, [[p + v(0, y, 0) for p in square(k)] for y, k in ((12.1, 4.4), (12.25, 4.75), (12.65, 4.75), (12.85, 4.4))])
    top, lid = hewn(steel, square(5.8), 12.8, 15.4, rng, .6, 1.08, low=True)
    top2, lid2 = hewn(navy, square(3.6), 15.2, 17, rng, .5, .85)
    snowcap(snow, lid2, 1.0, .9, rng, 1.25, .6)
    ledge = [v(x, 15.3, z) for x, z in ((-3.2, -3.1), (.6, -3.2), (.9, -1), (-.8, 1), (-1, 3.2), (-3.2, 3.1))]
    snowcap(snow, ledge, .8, 1.1, rng, 1.04, .8)
    for a, r, s, h in ((40, 4.0, 4.4, 2.4), (170, 4.1, 5, 3.2), (285, 4.1, 4.4, 1.8)):
        q = np.radians(a)
        hewn(snow, footprint(np.cos(q) * r, np.sin(q) * r, s, s * .75, rng, .35, -a), 0, h, rng, .8, .72)
    return [navy, steel, snow, neon]


def crystal():
    rng = np.random.default_rng(3)
    deep, light, snow = Mesh("IceDeep", ICE_DEEP), Mesh("IceLight", ICE_LIGHT), Mesh("Snow", SNOW)
    split_shard(deep, light, (0, -.1, 0), (.5, 5.2, .1), .95, rng, .34)
    for a, lean, L, r in ((190, 1.9, 3.4, .75), (350, 2.0, 2.7, .7), (90, 1.5, 2.6, .65), (275, 1.4, 1.9, .6)):
        d = v(np.cos(np.radians(a)), 0, np.sin(np.radians(a)))
        split_shard(deep, light, d * .5 + v(0, -.1, 0), d * (.5 + lean) + v(0, L, 0), r, rng, .36)
    for a, s in ((230, 1.9), (45, 1.7)):
        q = np.radians(a)
        hewn(snow, footprint(np.cos(q) * 1.2, np.sin(q) * 1.2, s, s * .8, rng, .35, -a), 0, .7, rng, .3, .75)
    return [deep, light, snow]


def snow_rock():
    rng = np.random.default_rng(8)
    low, rock, snow = Mesh("RockLow", ROCK_LOW), Mesh("Rock", ROCK), Mesh("Snow", SNOW)
    base = footprint(0, 0, 6, 5, rng, .5, 12, .1)
    hewn(low, base, 0, 2.0, rng, .7, .9, .1)
    top, lid = hewn(rock, footprint(-.5, .2, 4.7, 4.3, rng, .5, -16, .1), 1.2, 4.0, rng, .5, .82, .14)
    snowcap(snow, top, 1.15, 1.2, rng, 1.12, .66)
    side = footprint(3.0, -1.6, 2.8, 2.6, rng, .4, 30)
    top, _ = hewn(low, side, 0, 1.7, rng, .35, .85)
    snowcap(snow, top, .55, .5, rng, 1.1, .7)
    return [low, rock, snow]


def drift():
    shade, snow = Mesh("SnowShade", SHADE), Mesh("Snow", SNOW)
    # Slices along x: (x, front z, back z, crest height, crest z)
    cuts = [(-4.5, -.5, .5, .25, .1), (-3.0, -1.9, 1.3, 1.5, .5), (-.9, -2.5, 1.7, 3.0, .75), (1.2, -2.1, 1.8, 2.0, .5), (2.9, -1.7, 1.4, 2.3, .55), (4.5, -.4, .5, .2, .1)]
    low, high = [], []
    for i, (x, f, b, h, c) in enumerate(cuts):
        zig = .34 if i % 2 else .52
        a, d = v(x, h * zig, f * .84 + c * .16), v(x, h * .5, b * .9 + c * .1)
        low.append([v(x, 0, f), a, d, v(x, 0, b)])
        high.append([a, v(x - .15, h * .86, f * .4 + c * .6), v(x, h, c), d])
    shell(shade, low); shell(snow, high)
    rng = np.random.default_rng(6)
    hewn(snow, footprint(-2.7, -1.6, 2.6, 1.7, rng, .5, 14, .1), 0, 1.15, rng, .4, .74, .12)
    hewn(shade, footprint(2.9, -1.5, 1.9, 1.5, rng, .5, -20, .1), 0, .95, rng, .35, .76, -.1)
    return [shade, snow]


def cave_arch():
    rng = np.random.default_rng(5)
    deep, mid, light, snow = Mesh("IceDeep", ICE_DEEP), Mesh("Ice", ICE), Mesh("IceLight", ICE_LIGHT), Mesh("Snow", SNOW)
    # Clear opening: x -4.5..4.5, y 0..11, only its two top corners are cut off by the shoulders.
    for s, heights, widths in ((-1, (3.9, 7.4), (4.2, 3.5, 3.1)), (1, (3.3, 6.9), (3.9, 3.3, 3.4))):
        X = lambda pts: [(x * s, y) for x, y in pts]
        a, b = heights
        w = [4.5 + k for k in widths]
        cut(deep, X([(4.5, 0), (w[0], 0), (w[0] - .3, a - .5), (w[0] - .9, a), (4.5, a)]), 0, -2.9)
        cut(mid, X([(4.5, a), (w[1], a), (w[1] + .2, b - .3), (w[1] - .4, b), (4.5, b)]), 0, -2.4)
        cut(light if s < 0 else mid, X([(4.5, b), (w[2], b), (w[2] - .1, 11.2), (4.5, 9.7)]), 0, -2.75)
        cut(mid if s < 0 else light, X([(4.5, 9.7), (w[2] + .1, 11.2), (6.4, 14.6), (3.1, 11)]), 0, -2.3)
    cut(light, [(3.1, 11), (5.0, 13.1), (4.2, 15.3), (1.2, 15.0), (1.3, 11)], 0, -2.7)
    cut(mid, [(1.3, 11), (1.3, 15.9), (-1.7, 15.9), (-1.2, 11)], 0, -2.8)
    cut(light, [(-3.1, 11), (-1.2, 11), (-1.5, 15.0), (-4.4, 15.2), (-5.0, 13.1)], 0, -2.5)
    # Snow lies on the crown in three stepped slabs.
    def lump(x0, x1, y0, y1, front):
        ring = lambda y, z, k: [v((x0 + x1) / 2 + (x - (x0 + x1) / 2) * k, y, q) for x, q in ((x0, 0), (x1, 0), (x1, z), (x0, z))]
        teeth = [0, 0, -.9, -.3] if x0 > 0 else [0, 0, -.2, -1.0]
        shell(snow, [[p + v(0, t, 0) for p, t in zip(ring(y0, front, 1), teeth)], ring(y1 - .6, front, .98), ring(y1, front + .6, .8)])
    lump(-7.2, -1.9, 14.4, 16.4, -2.9); lump(1.4, 6.9, 14.3, 16.1, -3); lump(-2.5, 2.2, 15.5, 17.4, -3)
    for x, L, r in ((-2.4, 1.9, .5), (.3, 1.2, .42), (2.3, 1.6, .46)):
        shard(light, (x, 11.3, -1.5), (x, 11 - L, -1.5), r, rng, 4, (0, .35, 1), (1, .9, 0))
    return [deep, mid, light, snow]


def wall_drip():
    rng = np.random.default_rng(2)
    shade, snow, ice = Mesh("SnowShade", SHADE), Mesh("Snow", SNOW), Mesh("Ice", ICE)
    # The brow: thick bevelled blocks of different depth, flush on top so terraces stay flat.
    for x0, x1, out, low in ((-5, -1.6, 2.5, -3.5), (-1.6, 1.4, 1.95, -2.7), (1.4, 5, 2.7, -4.1)):
        m, w = (x0 + x1) / 2, (x1 - x0) / 2
        ring = lambda z, k, t: [v(m - w * k, t, z), v(m + w * k, t, z), v(m + w * k, low * (.45 + .55 * k), z), v(m - w * k, low * (.45 + .55 * k), z)]
        shell(snow, [ring(0, 1, 0), ring(-out + .55, 1, 0), ring(-out, .8, -.5)], low=False)
    # Hanging blocks: (left, right, bottom, thickness, mesh)
    for i, (x0, x1, bottom, thick, mesh) in enumerate(((-5, -2.3, -8, 1.95, snow), (-2.3, -.2, -11.4, 1.3, shade), (-.2, 2.7, -6.4, 1.7, snow), (2.7, 5, -9.6, 1.45, shade))):
        s = 1 if i % 2 else -1
        ring = lambda z, k, d: [v((x0 + x1) / 2 + (x - (x0 + x1) / 2) * k, y, z) for x, y in
                                ((x0, -2), (x1, -2), (x1, bottom + (.7 if s > 0 else 0) + d), (x0, bottom + (.7 if s < 0 else 0) + d))]
        shell(mesh, [ring(0, 1, 0), ring(-thick + .5, 1, 0), ring(-thick, .74, .6)], low=False)
    for x, y, L, r, z in ((-3.9, -7.8, 3.4, .75, -.95), (-1.3, -11, 3.0, .6, -.68), (1.1, -6.2, 4.6, .85, -.9), (3.9, -9.2, 2.3, .55, -.75)):
        shard(ice, (x, y + .7, z), (x + .1, y - L, z), r, rng, 4, (0, .35, 1), (1, .92, 0))
    return [shade, snow, ice]


def gate():
    rng = np.random.default_rng(9)
    lava, burnt, snow, ice = Mesh("Lava", LAVA), Mesh("LavaLow", LAVA_LOW), Mesh("Snow", SNOW), Mesh("Ice", ICE)
    rows = [(0, 2.1, 2.3, [(-5, -1.9, burnt), (-1.9, 1.2, burnt), (1.2, 5, ice)]),
            (2.1, 4.0, 2.0, [(-5, -3.1, lava), (-3.1, -.6, burnt), (-.6, 2.6, ice), (2.6, 5, snow)]),
            (4.0, 5.5, 1.75, [(-4.8, -1.8, lava), (-1.8, .9, lava), (.9, 4.6, snow)])]
    for y0, y1, deep, bricks in rows:
        for x0, x1, mesh in bricks:
            d = deep * rng.uniform(.82, 1.08)
            foot = footprint((x0 + x1) / 2, 0, x1 - x0, d * 2, rng, .16, 0, .02)
            hewn(mesh, foot, y0, y1 - .02, rng, .32, .97)
    snowcap(snow, [v(x, 5.35, z) for x, z in ((1.1, -1.75), (4.4, -1.75), (4.4, 1.75), (1.1, 1.75))], .62, .9, rng, 1.13, .8)
    return [lava, burnt, snow, ice]


# LANDMARK ---------------------------------------------------------------------
def frozen_fall():
    rng = np.random.default_rng(21)
    low, rock, snow = Mesh("RockLow", ROCK_LOW), Mesh("Rock", ROCK), Mesh("Snow", SNOW)
    deep, mid, light = Mesh("IceDeep", ICE_DEEP), Mesh("Ice", ICE), Mesh("IceLight", ICE_LIGHT)

    def crag(mesh, x, z, sx, sz, y0, y1, cap=0., taper=.93):
        top, lid = hewn(mesh, footprint(x, z, sx, sz, rng, .22, rng.uniform(-3, 3), .04), y0, y1, rng, min(3, (y1 - y0) * .2, cap * .6 or 3), taper)
        if cap:
            snowcap(snow, top, cap, cap * 1.5, rng, 1.05, .84)
    # Cliff: a tall left tower, a lower right one, stepped shoulders and the wall behind the water.
    crag(low, 14, 0, 26, 52, 0, 40); crag(rock, 15, 0, 24, 50, 38, 80, 3.5)
    crag(low, 10, -37, 34, 34, 0, 30); crag(rock, 13, -43, 28, 18, 29, 58, 4); crag(rock, 9, -27, 30, 16, 29, 69, 4); crag(rock, 14, -34, 23, 23, 50, 95, 5)
    crag(low, 10, 37, 34, 32, 0, 24); crag(rock, 13, 43, 28, 17, 23, 46, 4); crag(rock, 9, 28, 30, 15, 23, 57, 4); crag(rock, 14, 34, 22, 22, 40, 80, 5)
    crag(low, 6, -49, 24, 12, 0, 40, 3.5); crag(low, 5, 49, 24, 12, 0, 32, 3.5)
    crag(low, -9, -33, 15, 18, 0, 20, 3.5); crag(low, -8, 34, 14, 17, 0, 14, 3.5)
    crag(low, 0, 0, 18, 44, 0, 40)
    # Slabs sticking out of the tower faces break up the big planes.
    for x, z, sx, sz, y0, y1, c in ((-3, -42, 8, 11, 38, 52, 2), (-7, -28, 8, 9, 40, 53, 2), (3, -39, 6, 10, 70, 82, 2),
                                    (-3, 42, 8, 11, 29, 42, 2), (-7, 29, 8, 8, 30, 41, 2), (4, 38, 6, 9, 58, 69, 2)):
        crag(rock, x, z, sx, sz, y0, y1, c)

    for x, z, sx, sz, y1 in ((-9, -47, 10, 9, 13), (-9, 45, 10, 10, 9)):
        crag(low, x, z, sx, sz, 0, y1, 2)
    # Snow banked behind the lip of both falls.
    crag(snow, 8, 1, 17, 40, 80, 91, taper=.8); crag(snow, 14, -5, 16, 20, 88, 96, taper=.75)

    def column(mesh, x, z, top, foot, r, drip=True):
        """A frozen strand; a drip ends in a point, the others run into the ledge or the pool."""
        a, b = (x + 1.5, top, z), (x, foot, z)
        if drip:
            shard(mesh, a, b, r, rng, 5, (0, .12, .62, 1), (.7, 1, .9, 0), uneven=.18, low=True)
        else:
            shard(mesh, a, b, r, rng, 5, (0, .1, .72, 1), (.7, 1, .95, 1.35), uneven=.18, low=True, high=False)
    # Upper fall, three layers deep.
    for z, r in ((-17, 5.5), (-8.5, 6), (0, 6), (9, 6), (17, 5.5)):
        column(deep, 0, z, 82 + rng.uniform(-2, 2), 36, r, False)
    for z, r, foot in ((-13, 4.4, 47), (-4, 4.8, 37), (5, 4.4, 50), (13, 4.6, 40)):
        column(mid, -4, z, 84 + rng.uniform(-2.5, 1.5), foot, r)
    for z, r, foot in ((-8.5, 3.4, 53), (1, 3.7, 44), (9.5, 3.2, 58)):
        column(light, -6.5, z, 86 + rng.uniform(-3, 2), foot, r)
    # Lower fall, wider, spilling off the ledge.
    for z, r in ((-22, 6), (-13, 6.5), (-4, 6.5), (6, 6.5), (15, 6.5), (23, 5.5)):
        column(deep, -9, z, 42 + rng.uniform(-2, 2), 0, r, False)
    for z, r, foot in ((-18, 4.8, 9), (-8.5, 5.2, 0), (1, 5, 13), (10.5, 5.2, 0), (19.5, 4.6, 11)):
        column(mid, -13.5, z, 44 + rng.uniform(-3, 2), foot, r, foot > 0)
    for z, r, foot in ((-13.5, 3.7, 14), (-3.5, 4, 5), (6, 3.7, 18), (15, 3.8, 8)):
        column(light, -17, z, 45 + rng.uniform(-3, 3), foot, r)
    # Pool: cracked plates, tipped every way, with a few shards forced upright.
    for x, z, r, h, tilt, mesh in ((-25, -22, 9, 3, .10, mid), (-27, -5, 10, 2.4, -.08, light), (-26, 12, 9, 3.2, .12, mid), (-23, 27, 8, 2.6, -.1, light),
                                   (-36, -14, 8, 2, .1, light), (-38, 3, 8, 2.2, -.12, mid), (-36, 20, 8, 1.8, .1, light), (-22, -38, 7, 2.4, -.1, light)):
        hewn(mesh, footprint(x, z, r * 1.9, r * 1.75, rng, .45, rng.uniform(-40, 40), .12), 0, h + 1, rng, .7, .95, tilt)
    for x, z, dx, dz, L, r in ((-24, -31, -4, -4, 14, 2.8), (-31, 13, -4, 2, 12, 2.6), (-30, -14, -5, -1, 9, 2.4), (-20, 36, -3, 4, 13, 2.8)):
        split_shard(deep, light, (x, 0, z), (x + dx, L, z + dz), r, rng, .36)
    return [low, rock, snow, deep, mid, light]


MAKERS = {"Pine": pine, "IceSpire": ice_spire, "Beacon": beacon, "Crystal": crystal, "SnowRock": snow_rock, "Drift": drift,
          "CaveArch": cave_arch, "WallDrip": wall_drip, "Gate": gate, "FrozenFall": frozen_fall}


def build_all():
    out = {}
    for name, make in MAKERS.items():
        out[name] = make()
        if name != "WallDrip":  # nobody sees what lies flat on the ground or below it
            for m in out[name]:
                m.tris = [t for t in m.tris if not (t[:, 1].max() < .02)]
                for t in m.tris:
                    t[:, 1] = np.maximum(t[:, 1], 0)
                m.tris = [t for t in m.tris if np.linalg.norm(np.cross(t[1] - t[0], t[2] - t[0])) > 1e-6]
    return out


# PICTURES AND CHECKS ----------------------------------------------------------
def moved(meshes, x=0, y=0, z=0, turn=0., scale=1.):
    c, s = np.cos(np.radians(turn)), np.sin(np.radians(turn))
    spin, out = np.array([[c, 0, -s], [0, 1, 0], [s, 0, c]]) * scale, []
    for m in meshes:
        k = Mesh(m.name, m.color, m.material)
        k.tris = [t @ spin + v(x, y, z) for t in m.tris]
        out.append(k)
    return out


def shoot(meshes, name, eye, at, **k):
    """sculpt.render with this biome's ground and sky in place of the green lawn."""
    unit = lambda n: tuple(c / 255 for c in PALETTE[n])
    swap = {(.22, .8, .14): unit("GroundA"), (.13, .66, .1): unit("GroundB"), (.13, .52, .93): unit("SkyTop"), (.55, .82, 1): unit("SkyHorizon")}
    sculpt.v = lambda *a: v(*swap.get(a, a))
    try:
        return sculpt.render([m for m in meshes if m.tris], OUT / f"{name}.png", np.array(eye, float), np.array(at, float), **k)
    finally:
        sculpt.v = v


def wall(height=34, width=40, hole=False):
    """A stand-in canyon wall, for pictures only."""
    out = [Mesh("WallA", PALETTE["WallA"]), Mesh("WallB", PALETTE["WallB"]), Mesh("Dark", (20, 26, 56), "Plain")]
    def quad(m, x0, x1, y0, y1, z=0):
        a, b, c, d = v(x0, y0, z), v(x1, y0, z), v(x1, y1, z), v(x0, y1, z)
        m.tri(a, c, b); m.tri(a, d, c)
    for i in range(-width // 20, width // 20):
        for j in range(4):
            quad(out[(i + j) % 2], i * 10, i * 10 + 10, j * 10, min(j * 10 + 10, height))
    if hole:
        quad(out[2], -4.5, 4.5, 0, 11, -.05)
    return out


def backfaces(meshes, skip):
    """Share of the visible surface that is seen from behind, over many cameras."""
    tris = np.array([t for m in meshes for t in m.tris])
    n = np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0])
    lo, hi = tris.reshape(-1, 3).min(0), tris.reshape(-1, 3).max(0)
    c, r = (lo + hi) / 2, np.linalg.norm(hi - lo) / 2
    worst = 0.
    for a in range(0, 360, 45):
        for h in (-.25, .1, .9):
            d = v(np.cos(np.radians(a + 10)), h, np.sin(np.radians(a + 10)))
            if (skip == "z" and d[2] > -.1) or (h < 0 and (skip != "z" or lo[1] > -1)):
                continue
            d /= np.linalg.norm(d); b = look(c + d, c)
            _, index = raster(tris, b, c + d * r * 3, 300, half=r)
            seen = index[index >= 0]
            worst = max(worst, float((n[seen] @ d < 0).mean()))
    return worst


VIEWS = {  # eye, target, zoom
    "Pine": ((-22, 17, -34), (0, 9.6, 0), 3.4), "IceSpire": ((-24, 16, -36), (0, 11, 0), 3.2), "Beacon": ((-19, 15, -30), (0, 8.6, 0), 3.4),
    "Crystal": ((-7, 5.4, -10), (0, 2.2, 0), 3.4), "SnowRock": ((-8, 6.5, -11), (0, 2.3, 0), 3.0), "Drift": ((-7, 5.5, -12), (0, 1.1, 0), 2.7),
    "CaveArch": ((-16, 9, -32), (0, 8.4, 0), 3.3), "WallDrip": ((-20, 21, -36), (0, 27, 0), 3.2), "Gate": ((-8, 7.5, -16), (0, 2.6, 0), 2.8),
}


def pictures(props, only):
    images = {}
    for name, (eye, at, focal) in VIEWS.items():
        if only and name not in only:
            continue
        scene = props[name]
        if name == "CaveArch":
            scene = moved(scene) + wall(hole=True)
        elif name == "WallDrip":
            scene = [m for x in (-10, 0, 10) for m in moved(scene, x, 34)] + wall()
        images[name] = shoot(scene, name, eye, at, focal=focal, size=700)
    if not only or "FrozenFall" in only:
        fall = props["FrozenFall"]
        plain = [Mesh(m.name, m.color, "Plain") for m in fall]  # studs only flicker at this range
        for p, m in zip(plain, fall):
            p.tris = m.tris
        images["FrozenFall"] = shoot(fall + [figure(-60, 6)], "FrozenFall", (-185, 62, -95), (-4, 44, 0), focal=2.9, size=900)
        images["FrozenFall_low"] = shoot(fall + [figure(-70, -6)], "FrozenFall_low", (-135, 7, 18), (0, 43, 0), focal=2.0, size=900)
        images["FrozenFall_far"] = shoot(plain, "FrozenFall_far", (-1500, 60, 0), (0, 45, 0), focal=10, size=900)
        images["FrozenFall_far_1x"] = shoot(plain, "FrozenFall_far_1x", (-1500, 60, 0), (0, 45, 0), focal=1.6, size=900)
    if not only or "lineup" in only:
        row, x = [], -47
        for name, w in (("Drift", 11), ("Crystal", 8), ("SnowRock", 10), ("Pine", 15), ("IceSpire", 17), ("Beacon", 12), ("CaveArch", 17), ("Gate", 13)):
            row += moved(props[name], x + w / 2, 0, 0); x += w
        row += [figure(-26, -3), figure(26.5, -3), figure(-9.5, -9)]
        images["lineup"] = shoot(row, "lineup", (-14, 22, -118), (1, 9, 0), focal=2.35, size=1600)[540:1000]
        png(OUT / "lineup.png", images["lineup"])
    return images


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    props, only = build_all(), sys.argv[1:]
    for name, meshes in props.items():
        p = np.concatenate([np.array(m.tris).reshape(-1, 3) for m in meshes])
        print(f"{name:11}{sum(len(m.tris) for m in meshes):5} tris  size", np.round(np.ptp(p, axis=0), 1), "low", np.round(p.min(0), 1), "high", np.round(p.max(0), 1),
              f"backfaces {backfaces(meshes, 'z' if name in ('CaveArch', 'WallDrip') else ''):.4f}", {m.name: len(m.tris) for m in meshes})
    images = pictures(props, only)
    if not only:
        order = [*VIEWS]
        rows = [np.concatenate([images[n] for n in order[i:i + 3]], 1) for i in (0, 3, 6)]
        png(OUT / "sheet.png", np.concatenate(rows, 0))
