"""Lava Canyon scenery: burnt orange rock in blocky layers, neon only where there is lava.

`build_all()` returns {name: [Mesh, ...]}. Every prop stands at the origin with y=0 as its foot.
CaveArch and WallDrip sit on a wall whose face is z=0 and looks to -Z. WallDrip's top (y=14) is
the wall's upper edge. Gate looks the same from both sides, Neon City at -X and lava at +X.
Volcano pours its lava towards -X. Run this file to redraw assets/lava_canyon.
"""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from sculpt import Mesh, figure, hit, look, png, raster, render, v  # noqa: E402

OUT = Path(__file__).resolve().parents[2] / "assets" / "lava_canyon"

ORANGE, RUST, MAROON, CHAR = (226, 104, 46), (176, 68, 42), (116, 44, 42), (74, 42, 48)
LAVA, LAVA_LOW = (255, 146, 30), (232, 62, 18)
BONE, BONE_LOW = (244, 224, 190), (206, 168, 134)
NEON_BLUE, NEON_PURPLE = (52, 50, 146), (104, 62, 184)

PALETTE = {
    "GroundA": (150, 68, 46), "GroundB": (122, 50, 40),
    "WallA": (198, 88, 46), "WallB": (156, 60, 42),
    "Hill": (112, 46, 40),
    "SkyTop": (104, 62, 112), "SkyHorizon": (255, 172, 104),
    "Ambient": (156, 118, 108), "Fog": (236, 148, 98),
}


# BUILDING BLOCKS --------------------------------------------------------------
def tube(mesh, rings, bottom=True):
    """A closed solid through rings of equal length, always facing out. bottom=False leaves
    the first ring open, for shapes that stand on the ground."""
    rings = [np.asarray(r, float) for r in rings]
    n, tris = len(rings[0]), []
    for low, high in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            a, b, c, d = low[i], low[j], high[j], high[i]
            if np.linalg.norm(a - c) <= np.linalg.norm(b - d):
                tris += [(a, b, c), (a, c, d)]
            else:
                tris += [(a, b, d), (b, c, d)]
    caps = []
    for ring, flip in ((rings[0], True), (rings[-1], False)):
        m = ring.mean(0)
        fan = [(ring[0], ring[1], ring[2]), (ring[0], ring[2], ring[3])] if n == 4 else \
            [(m, ring[i], ring[(i + 1) % n]) for i in range(n)]
        caps.append([(a, c, b) if flip else (a, b, c) for a, b, c in fan])
    o = rings[0].mean(0)
    whole = tris + caps[0] + caps[1]
    out = sum(np.dot(a - o, np.cross(b - o, c - o)) for a, b, c in whole) > 0
    for a, b, c in (whole if bottom else tris + caps[1]):
        mesh.tri(a, b, c) if out else mesh.tri(a, c, b)


def outline(n, rx, rz, rng, rough=.12, turn=0.):
    """An uneven ring of (x, z)."""
    a = turn + (np.arange(n) + rng.uniform(-.22, .22, n)) / n * 2 * np.pi
    r = 1 + rng.uniform(-rough, rough, n)
    return np.stack([np.cos(a) * rx * r, np.sin(a) * rz * r], 1)


def stone(mesh, x, z, y0, y1, rx, rz, seed, n=7, top=.88, bevel=.22, lean=(0, 0), tilt=(0, 0),
          rough=.12, turn=0., bottom=True):
    """A chunky layer of rock: uneven sides, a bevelled upper edge, an optional leaning top."""
    ring = outline(n, rx, rz, np.random.RandomState(seed), rough, turn)
    lean, h = np.array(lean, float), y1 - y0

    def at(k, s, t):
        p = ring * s + lean * t
        return np.stack([x + p[:, 0], y0 + h * t + (ring[:, 0] * tilt[0] + ring[:, 1] * tilt[1]) * k, z + p[:, 1]], 1)
    cut = min(bevel * h, .3 * min(rx, rz)) / h
    tube(mesh, [at(0, 1, 0), at(1, top, 1 - cut), at(1, top - cut * h * .9 / min(rx, rz), 1)], bottom)


def limb(mesh, path, sizes, n=5, seed=0, bottom=True, flat=1.):
    """An angular branch through `path`. flat < 1 squashes its cross-section."""
    rng, path, rings = np.random.RandomState(seed), [v(*p) for p in path], []
    ring = outline(n, 1, 1, rng, .1)
    ref = None
    for k, (p, s) in enumerate(zip(path, sizes)):
        way = path[min(k + 1, len(path) - 1)] - path[max(k - 1, 0)]
        way /= np.linalg.norm(way)
        if ref is None:
            ref = v(1, 0, 0) if abs(way[0]) < .8 else v(0, 0, 1)
        a = ref - way * np.dot(ref, way); a /= np.linalg.norm(a)
        ref, b = a, np.cross(way, a)
        rings.append(np.array([p + a * q[0] * s + b * q[1] * s * flat for q in ring]))
    if not bottom:
        rings[0][:, 1] = path[0][1]
    tube(mesh, rings, bottom)


def carve(mesh, outline_xy, back, front, bevel=.35):
    """A flat outline in x, y pulled out from z=back to z=front, its front edges bevelled."""
    p = np.array(outline_xy, float)
    m = p.mean(0)
    size = np.abs(p - m).max(0)
    inner = m + (p - m) * (1 - bevel / size)
    s = np.sign(front - back)
    ring = lambda q, z: np.column_stack([q, np.full(len(q), z)])
    tube(mesh, [ring(p, back), ring(p, front - s * bevel), ring(inner, front)])


def brick(mesh, x0, x1, y0, y1, z, bevel=.38):
    """A block bevelled on both its -Z and +Z faces."""
    p = np.array([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], float)
    m = p.mean(0); q = m + (p - m) * (1 - bevel / np.abs(p - m).max(0))
    ring = lambda q, z: np.column_stack([q, np.full(4, z)])
    tube(mesh, [ring(q, -z), ring(p, bevel - z), ring(p, z - bevel), ring(q, z)])


# TALL PROPS -------------------------------------------------------------------
def flat_tree():
    trunk, low, high = Mesh("Trunk", CHAR), Mesh("CanopyLow", RUST), Mesh("Canopy", ORANGE)
    limb(trunk, [(0, 0, 0), (.2, 1.3, 0), (-.7, 5, .2), (.5, 8.4, -.1), (.2, 11.6, 0)], [1.9, 1.15, .95, .95, .6], 6, 3, False)
    limb(trunk, [(-.5, 5.2, .1), (-3, 7, .5), (-3.7, 9.6, .6)], [.75, .7, .45], 5, 5)
    limb(trunk, [(.4, 7.4, 0), (3.2, 8.7, -.5), (4.2, 11.2, -.7)], [.75, .65, .4], 5, 6)
    for x, z, y, rx, rz, seed in ((-4, .7, 9.3, 3.7, 3.2, 21), (4.1, -.7, 10.9, 3.5, 3, 22), (.1, .1, 12.1, 5, 4.2, 23)):
        stone(low, x, z, y, y + 1.1, rx * .8, rz * .8, seed, 6, 1.22, .1, rough=.15)
        stone(high, x, z, y + 1., y + 2.6, rx, rz, seed, 6, .88, .3, tilt=(.06, .04), rough=.15)
    return [trunk, low, high]


def spike():
    tones = Mesh("RockLow", MAROON), Mesh("Rock", RUST), Mesh("RockTop", ORANGE)
    # Each layer starts wider than the one below ends, and slides further over.
    layers = [(0, 4.6, 4.7, 0, 0), (4.2, 8.8, 4.2, .4, 1), (8.4, 11.6, 2.9, 1.5, 0), (11.2, 15.8, 3, 2.9, 1), (15.2, 18.6, 2.1, 4.4, 2)]
    for k, (y0, y1, r, x, tone) in enumerate(layers):
        stone(tones[tone], x, 0, y0, y1, r, r * .8, 40 + k, 6, .84, .25, lean=(.7, 0), tilt=(-.12, .05), rough=.1, bottom=y0 > 0)
    stone(tones[2], 5.5, 0, 18, 22, 1.55, 1.25, 47, 5, .45, .3, lean=(1.8, 0))
    stone(tones[0], -3.6, -1.4, 0, 3.6, 2.2, 1.9, 48, 5, .75, lean=(-.4, 0), tilt=(.2, 0), bottom=False)
    stone(tones[1], -3.9, -1.4, 3.4, 6.4, 1.4, 1.2, 49, 5, .45, lean=(-.6, 0))
    return list(tones)


def hoodoo():
    low, mid, top = Mesh("RockLow", MAROON), Mesh("Rock", RUST), Mesh("RockTop", ORANGE)
    stone(low, 0, 0, 0, 3, 4.2, 3.8, 60, 7, .82, bottom=False)
    stone(mid, .3, 0, 2.8, 5.6, 2.9, 2.7, 61, 6, .9, tilt=(.1, 0))
    stone(low, -.3, .1, 5.2, 7.2, 2.1, 2, 62, 6, 1.05)
    stone(mid, .1, 0, 7, 10.4, 2.9, 2.6, 63, 6, .82, tilt=(-.1, .06))
    stone(low, .5, 0, 9.9, 12.4, 1.7, 1.6, 64, 6, 1.1)
    stone(mid, .5, 0, 12.2, 13.8, 3.3, 3, 65, 7, 1.2, .1)
    stone(top, .5, 0, 13.7, 15.9, 5.3, 4.5, 66, 6, .9, .3, tilt=(.08, 0), rough=.16)
    stone(mid, -.6, .3, 15.4, 17.7, 3.1, 2.7, 67, 5, .84, .3, tilt=(.1, .05), rough=.16)
    return [low, mid, top]


# SMALL PROPS ------------------------------------------------------------------
def rock():
    low, high = Mesh("RockLow", RUST), Mesh("Rock", ORANGE)
    stone(low, 0, 0, 0, 1.7, 2.7, 2.3, 80, 7, .95, .2, bottom=False)
    stone(high, .3, .1, 1.5, 4.4, 2.3, 2, 81, 6, .72, .35, lean=(.3, 0), tilt=(.22, .1))
    stone(high, -2, -1.2, 0, 1.9, 1.3, 1.1, 82, 5, .7, .35, tilt=(-.2, .1), bottom=False)
    return [low, high]


def ember():
    dark, lava = Mesh("Crust", CHAR), Mesh("Lava", LAVA, "Neon")
    # Two halves of one boulder, tipped apart: the flat broken sides face each other.
    half = np.array([(.35, -1.5), (1.3, -1.7), (2.2, -.6), (2, .9), (1.1, 1.7), (.35, 1.4)])
    for s, h, shove in ((1, 4, .1), (-1, 3.1, -.25)):
        ring = lambda y, k, out: np.array([(s * (.35 + (x - .35) * k + out), y + (x * .3 if y > 1 else 0), z * k + shove) for x, z in half])
        tube(dark, [ring(0, .95, 0), ring(h * .4, 1.08, .2), ring(h * .72, .8, .55), ring(h * .82, .45, .8)], False)
    stone(lava, 0, 0, 0, 2.5, .95, 1.25, 91, 5, .75, bottom=False, tilt=(.2, 0))
    stone(lava, .15, -1.75, 0, .75, .95, .85, 92, 5, .75, bottom=False)
    return [dark, lava]


def bones():
    bone, low = Mesh("Bone", BONE), Mesh("BoneLow", BONE_LOW)
    # A half-buried rib cage: the spine lies on the ground, the ribs hook up and inwards.
    for x, h, w, seed in ((-1.9, 3.4, 1.6, 1), (0, 4.7, 2.0, 2), (1.8, 3.7, 1.7, 3)):
        for s in (-1, 1):
            limb(bone, [(x, .55, s * .3), (x - .1, .9, s * w), (x + .1, h * .62, s * w * 1.12), (x + .5, h, s * w * .3)], [.55, .7, .58, .34], 4, 7, flat=.85)
        stone(low, x, 0, 0, 1.35, .72, .8, 100 + seed, 6, .7, .3, bottom=False)
    stone(low, 3, .1, 0, .9, .5, .5, 105, 5, .7, .3, bottom=False)
    return [bone, low]


# WALL PIECES ------------------------------------------------------------------
def cave_arch():
    low, mid, key = Mesh("ArchLow", MAROON), Mesh("Arch", RUST), Mesh("ArchKey", ORANGE)
    B = .5  # stones reach this far into the wall
    for s in (-1, 1):
        w = lambda *p: [(s * x, y) for x, y in p]
        carve(low, w((4.5, 0), (8.2, 0), (7.9, 2.9), (4.5, 3.1)), B, -3)
        carve(mid, w((4.5, 3.1), (7.3, 2.9), (7.5, 5.7), (4.5, 5.6)), B, -2.3)
        carve(low, w((4.5, 5.6), (7.9, 5.7), (8, 8.6), (4.5, 8.1)), B, -2.7)
        carve(mid, w((4.5, 8.1), (8, 8.6), (6.6, 12.1), (2.7, 11)), B, -2.4)
    carve(low, [(-2.7, 11), (-6.6, 12.1), (-2.9, 14), (-1.3, 11)], B, -2)
    carve(low, [(2.7, 11), (6.6, 12.1), (2.9, 14), (1.3, 11)], B, -2)
    carve(key, [(-1.3, 11), (0, 10.3), (1.3, 11), (2.6, 14.6), (.4, 15.6), (-2.3, 15)], B, -3, .5)
    return [low, mid, key]


def wall_drip():
    front, back = Mesh("Drip", ORANGE), Mesh("DripLow", RUST)
    # (left, right, lowest y at the left and right corner, how far it sticks out)
    for x0, x1, a, b, z in ((-5, -2.2, 8.6, 7.4, 2.1), (-2.2, 1.8, 4.6, 5.8, 3), (1.8, 5, 8, 7, 2.4)):
        carve(front, [(x0, a), (x1, b), (x1, 14), (x0, 14)], .4, -z, .5)
    for x0, x1, a, b, z in ((-5, -3.4, 5.2, 4.4, 1.4), (-3.4, -1, 1.4, 0, 1.9), (-1, 2.6, 3, 3.8, 1.3), (2.6, 5, 2.2, 1.2, 1.8)):
        carve(back, [(x0, a), (x1, b), (x1, 9.5), (x0, 9.5)], .4, -z, .45)
    return [front, back]


def gate():
    blue, purple = Mesh("NeonLow", NEON_BLUE), Mesh("NeonHigh", NEON_PURPLE)
    red, orange = Mesh("LavaLow", MAROON), Mesh("LavaHigh", ORANGE)
    N, P, R, O = blue, purple, red, orange
    courses = [
        (0, 1.6, [(-5, -2.2, N, 2.4), (-2.2, 1.4, P, 2.2), (1.4, 5, R, 2.5)]),
        (1.6, 3.1, [(-5, -3.6, P, 2.1), (-3.6, -1.2, N, 2.3), (-1.2, 2.6, O, 2.4), (2.6, 5, R, 2.1)]),
        (3.1, 4.6, [(-4.4, -1.8, P, 2.2), (-1.8, 1.2, N, 1.9), (1.2, 4.2, O, 2.2)]),
        (4.6, 5.9, [(-1.2, 2.2, O, 2)]),
    ]
    for y0, y1, row in courses:
        for x0, x1, m, z in row:
            brick(m, x0, x1, y0, y1, z)
    return [blue, purple, red, orange]


# LANDMARK ---------------------------------------------------------------------
TIERS = [  # y0, y1, radius, tone
    (0, 15, 64, 0), (14, 35, 50, 1), (34, 47, 39, 0), (46, 64, 31.5, 1), (63, 82, 25.5, 0),
]


def volcano():
    low, mid = Mesh("RockLow", MAROON), Mesh("Rock", RUST)
    lava, crust, tones = Mesh("Lava", LAVA, "Neon"), Mesh("LavaLow", LAVA_LOW, "Neon"), (low, mid)
    body = Mesh("Body", MAROON)
    for k, (y0, y1, r, tone) in enumerate(TIERS):
        for m in (tones[tone], body):
            stone(m, 0, 0, y0, y1, r, r * .94, 200 + k, 9, .86, .16, rough=.07, bottom=k > 0)
    # Shoulders of rock in two steps, leaning on the terraces, break up the outline.
    for deg, dist, y0, y1, r, tone, seed in (
            (62, 52, 0, 22, 18, 1, 1), (112, 54, 0, 19, 16, 1, 2), (248, 54, 0, 23, 17, 1, 3), (303, 52, 0, 19, 19, 1, 4), (8, 52, 0, 24, 20, 1, 5),
            (88, 37, 14, 42, 14, 0, 6), (275, 37, 14, 40, 14, 0, 7), (335, 36, 14, 43, 15, 0, 8), (32, 36, 14, 41, 14, 0, 9),
            (100, 27, 34, 59, 11, 0, 10), (262, 27, 34, 61, 11, 0, 11), (0, 27, 34, 60, 13, 0, 12), (318, 28, 34, 57, 10, 0, 13)):
        a = np.radians(deg); c, s = np.cos(a), np.sin(a)
        stone(tones[tone], c * dist, s * dist, y0, y1, r, r * .85, 220 + seed, 5, .8, .16,
              lean=(-c * 3, -s * 3), tilt=(-c * .12, -s * .12), turn=seed * 1.3, bottom=y0 > 0)
        if y0 == 0:
            stone(low, c * (dist + 9) - s * 9, s * (dist + 9) + c * 9, 0, y1 * .45, r * .55, r * .5, 240 + seed, 5, .82, .2, bottom=False)
    # Broken crater: one thick wall of uneven slabs, highest at the back, open towards the players.
    cuts = [-146, -104, -62, -24, 20, 58, 104, 143]
    for k, (a0, a1, h0, h1) in enumerate(zip(cuts, cuts[1:], (92, 101, 97, 110, 98, 104, 90), (98, 94, 108, 103, 105, 95, 95))):
        def ring(y0, y1, outer, inner, trim=0):
            return [v(np.cos(np.radians(d)) * r, y, np.sin(np.radians(d)) * r) for d, r, y in
                    ((a0 + trim, outer, y0), (a1 - trim, outer, y1), (a1 - trim, inner, y1), (a0 + trim, inner, y0))]
        far = 26 + (k % 3) * 1.2
        tube(low if k % 2 else mid, [ring(62, 62, far, 12), ring(h0 - 4, h1 - 4, far - 6, 13.5), ring(h0, h1, far - 9, 15, 4)])
    stone(crust, 0, 0, 80, 87, 16, 16, 270, 8, .95, .1)

    def surface(deg, y, wide):
        a = np.radians(deg); d, s = v(np.cos(a), 0, np.sin(a)), v(-np.sin(a), 0, np.cos(a))
        found = [hit([body], d * 200 + s * wide * k + v(0, y, 0), -d) for k in (-.45, 0, .45)]
        return max(np.dot(p, d) for p in found if p is not None)

    def stream(mesh, first, degs, widths, start=None, thick=2.6):
        """Lava stepping down the terraces from tier `first` to the ground."""
        path = list(start or [])
        for k in range(first, -1, -1):
            y0, y1, r, _ = TIERS[k]
            floor = TIERS[k - 1][1] if k else 0
            deg, w, cut = degs[first - k], widths[first - k], .16 * (y1 - y0)
            path += [(deg, surface(deg, y1 - .1, w), y1, w * .9), (deg, surface(deg, y1 - cut, w), y1 - cut, w),
                     (deg, surface(deg, floor + .5, w), floor, w * 1.1)]
        for k in range(1, len(path)):  # lava only ever runs outwards, so the ribbon cannot fold
            d, r, y, w = path[k]
            path[k] = (d, max(r, path[k - 1][1] + 1.6), y, w)
        pts = [v(np.cos(np.radians(d)) * r, y, np.sin(np.radians(d)) * r) for d, r, y, _ in path]
        rings = []
        for k, (d, r, y, w) in enumerate(path):
            a = np.radians(d); out, side = v(np.cos(a), 0, np.sin(a)), v(-np.sin(a), 0, np.cos(a))
            ns = []
            for i in (k - 1, k):
                if 0 <= i < len(pts) - 1:
                    way = pts[i + 1] - pts[i]; f = np.array([np.dot(way, out), way[1]]); f /= np.linalg.norm(f)
                    ns.append(np.array([-f[1], f[0]]))
            m = np.mean(ns, 0); m = m / max(np.dot(m, m), .5)
            up = out * m[0] + v(0, m[1], 0)
            rings.append([pts[k] - side * w / 2 - up * 1.5, pts[k] - side * w * .4 + up * thick,
                          pts[k] + side * w * .4 + up * thick, pts[k] + side * w / 2 - up * 1.5])
        tube(mesh, rings)

    # Each stream is a hot core on a wider, redder bed, sliding sideways at every terrace.
    for first, degs, widths, start, pool in (
            (4, [178, 186, 175, 183, 179], [13, 11, 15, 17, 22], [(180, 6, 87.5, 13), (180, 17, 87, 14)], (-68, -1, 9, 18)),
            (2, [221, 226, 220], [7, 9, 11], None, (-50, -43, 9, 10)),
            (2, [141, 135, 140], [7, 9, 11], None, (-51, 43, 9, 10))):
        stream(crust, first, degs, [w * 1.4 + 2 for w in widths], start, 1.8)
        stream(lava, first, degs, widths, start, 3.4)
        x, z, rx, rz = pool
        stone(crust, x, z, 0, 2.4, rx, rz, 281, 7, .88, .4, bottom=False)
        stone(lava, x + 2, z, 0, 3.4, rx * .7, rz * .7, 282, 6, .85, .4, bottom=False)
    parts = [low, mid, crust, lava]
    for m in parts:
        old, m.tris = m.tris, []
        for t in old:  # 140 studs wide at most, nothing below the ground
            m.tri(*np.column_stack([t[:, 0] * .93, np.maximum(t[:, 1], 0), t[:, 2] * .93]))
    return parts


def build_all():
    return {"FlatTree": flat_tree(), "Spike": spike(), "Hoodoo": hoodoo(), "Rock": rock(), "Ember": ember(), "Bones": bones(),
            "CaveArch": cave_arch(), "WallDrip": wall_drip(), "Gate": gate(), "Volcano": volcano()}


# CHECKS AND PICTURES ----------------------------------------------------------
def check(name, meshes):
    """Every loose piece must be closed (or open only at the ground) and enclose positive volume."""
    bad = []
    for m in meshes:
        key = lambda p: tuple(np.round(p, 4))
        edges, parent = {}, {}

        def find(p):
            while parent.setdefault(p, p) != p:
                p = parent[p]
            return p
        for t in m.tris:
            k = [key(p) for p in t]
            for a, b in zip(k, k[1:] + k[:1]):
                edges[(a, b)] = edges.get((a, b), 0) + 1
                parent[find(a)] = find(b)
        for (a, b), c in edges.items():
            if edges.get((b, a), 0) != c and (abs(a[1]) > .01 or abs(b[1]) > .01):
                bad.append(f"{m.name} open edge {a} {b}")
        volume = {}
        for t in m.tris:
            r = find(key(t[0]))
            volume[r] = volume.get(r, 0) + np.dot(t[0], np.cross(t[1], t[2])) / 6
        bad += [f"{m.name} inside out ({x:.2f})" for x in volume.values() if x <= 0]
    # And by eye: no back face may be the nearest thing seen from any side.
    tris = np.concatenate([np.array(m.tris) for m in meshes])
    lo, hi = tris.reshape(-1, 3).min(0), tris.reshape(-1, 3).max(0)
    c, far = (lo + hi) / 2, np.linalg.norm(hi - lo) * 2
    n = np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0])
    for deg in range(0, 360, 45):
        for up in (.12, .8):
            eye = c + v(np.cos(np.radians(deg)), up, np.sin(np.radians(deg))) * far
            _, index = raster(tris, look(eye, c), eye, 300, focal=3.4)
            seen, count = np.unique(index[index >= 0], return_counts=True)
            wrong = ((eye - tris[seen, 0]) * n[seen]).sum(1) < 0
            if count[wrong].sum() > 6:
                bad.append(f"back faces from {deg}/{up}: {count[wrong].sum()} px")
    return bad


def moved(meshes, x, z=0., y=0., turn=0.):
    a = np.radians(turn); R = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    out = []
    for m in meshes:
        c = Mesh(m.name, m.color, m.material); c.tris = [t @ R.T + v(x, y, z) for t in m.tris]; out.append(c)
    return out


def box(mesh, x0, x1, y0, y1, z0, z1):
    tube(mesh, [[v(x0, y, z0), v(x1, y, z0), v(x1, y, z1), v(x0, y, z1)] for y in (y0, y1)])


def floor(half, tile=10, x=0., z=0.):
    """A patch of this biome's checkerboard, so colours are judged on the right ground."""
    pair = Mesh("A", PALETTE["GroundA"]), Mesh("B", PALETTE["GroundB"])
    k = int(np.ceil(half / tile))
    for i in range(-k, k):
        for j in range(-k, k):
            box(pair[(i + j) % 2], x + i * tile, x + (i + 1) * tile, -.5, .03, z + j * tile, z + (j + 1) * tile)
    return list(pair)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    props, shots = build_all(), {}
    for name, meshes in props.items():
        p = np.concatenate([np.array(m.tris).reshape(-1, 3) for m in meshes])
        print(name, sum(len(m.tris) for m in meshes), {m.name: len(m.tris) for m in meshes},
              "size", np.round(p.max(0) - p.min(0), 1), "low", np.round(p.min(0), 1), check(name, meshes) or "ok")
        if name == "Volcano":
            continue
        scene, h = list(meshes), p[:, 1].max()
        if name == "CaveArch":
            wall, dark = Mesh("Wall", PALETTE["WallA"]), Mesh("Dark", (40, 20, 26))
            for b in ((-12, -4.5, 0, 18), (4.5, 12, 0, 18), (-4.5, 4.5, 11, 18)):
                box(wall, *b, 0, 4)
            box(dark, -4.5, 4.5, 0, 11, 3.5, 4); scene += [wall, dark]
        if name == "WallDrip":
            wall = Mesh("Wall", PALETTE["WallB"]); box(wall, -15, 15, -6, 14, 0, 3)
            scene = [q for x in (-10, 0, 10) for q in moved(meshes, x)] + [wall]; scene = [q for q in moved(scene, 0, 0, 6)]; h = 20
        reach = max(h, np.ptp(p[:, 0]), 5)
        reach = 17 if name == "WallDrip" else reach
        at = v(0, h * .48, 0)
        shots[name] = render(scene + floor(max(reach, 10)), OUT / f"{name}.png", at + v(-.62, .34, -.9) * reach * 3, at, size=700, focal=4)
    line, x = [], -46.
    for name, w in (("FlatTree", 15), ("Spike", 13), ("Hoodoo", 12), ("Rock", 7), ("Ember", 6), ("Bones", 7), ("Gate", 12), ("CaveArch", 18)):
        line += moved(props[name], x + w / 2); x += w + 1
    line += [figure(-31.2, -3), figure(42, -1)]
    shots["lineup"] = render(line + floor(50), OUT / "lineup.png", v(-14, 22, -118), v(0, 6, 0), size=1400, focal=2.35)[400:960]
    big = props["Volcano"] + floor(90, 30)
    shots["volcano_low"] = render(big + [figure(-120, -8)], OUT / "Volcano_low.png", v(-150, 6, -30), v(0, 50, 0), size=900, focal=1.7)
    shots["volcano_side"] = render(big, OUT / "Volcano_side.png", v(-210, 130, -190), v(0, 46, 0), size=900, focal=3.6)
    shots["volcano_back"] = render(big, OUT / "Volcano_back.png", v(230, 90, 170), v(0, 46, 0), size=900, focal=3.6, sun=(.5, .78, .5))
    shots["volcano_far"] = render(big, OUT / "Volcano_far.png", v(-1490, 40, -180), v(0, 78, 0), size=900, focal=9)
    fit = lambda im, w: im[np.linspace(0, len(im) - 1, w * len(im) // im.shape[1]).astype(int)][:, np.linspace(0, im.shape[1] - 1, w).astype(int)]
    small = [fit(shots[n], 560) for n in props if n != "Volcano"] + [fit(shots[n], 560) for n in ("volcano_low", "volcano_side", "volcano_far")]
    rows = [np.concatenate(small[i:i + 4], 1) for i in range(0, 12, 4)]
    png(OUT / "sheet.png", np.concatenate(rows + [fit(shots["lineup"], 2240)], 0))


if __name__ == "__main__":
    main()
