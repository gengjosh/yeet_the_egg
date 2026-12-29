"""Launch pad: five lanes of hot pink ramps, tusks and catapults.   python tools/models/launch_pad.py [quick]

x and z are world studs, y=0 is the platform (world y=1). +X points down the lane.
build_base() is the whole pad, build_catapult() one catapult around its own lane centre.
"""
import pathlib
import sys

import numpy as np

from sculpt import Mesh, figure, png, render, v

OUT = pathlib.Path(__file__).resolve().parents[2] / "assets" / "launch_pad"
LANES, GAPS = (-56, -28, 0, 28, 56), (-42, -14, 14, 42)
PINK, MAGENTA, WINE, PLUM = (236, 54, 112), (176, 26, 78), (112, 16, 60), (62, 24, 84)
ROSE = (248, 124, 164)
BLUSH, GOLD, AMBER, RUST = (240, 172, 196), (255, 206, 40), (255, 156, 18), (226, 88, 16)
CREAM, NEON_ORANGE, NEON_WHITE = (255, 240, 200), (255, 108, 10), (255, 246, 226)
VIOLET, LILAC = (128, 62, 178), (176, 96, 255)
FLOOR = .42  # top of the pink floor panels
PLATE_X = -13.6
RIM = ((-1.3, .2), (-1.05, 1.15), (-.6, 1.15), (0, .1))  # cross-section of the glowing edge


# SHAPES -----------------------------------------------------------------------
def tube(mesh, rings, cap=(True, True)):
    """Joins rings of equal length and turns every face away from the axis."""
    n, tris = len(rings[0]), []
    score = 0
    for low, high in zip(rings, rings[1:]):
        middle = (np.mean(low, axis=0) + np.mean(high, axis=0)) / 2
        for i in range(n):
            a, b, c, d = low[i], low[(i + 1) % n], high[(i + 1) % n], high[i]
            pair = [(a, b, c), (a, c, d)] if np.linalg.norm(a - c) <= np.linalg.norm(b - d) else [(a, b, d), (b, c, d)]
            for t in pair:
                score += np.dot(np.cross(t[1] - t[0], t[2] - t[0]), np.mean(t, axis=0) - middle)
            tris += pair
    for ring, last, wanted in ((rings[0], False, cap[0]), (rings[-1], True, cap[1])):
        if wanted:
            for i in range(1, n - 1):
                tris.append((ring[0], ring[i], ring[i + 1]) if last else (ring[0], ring[i + 1], ring[i]))
    for a, b, c in tris:
        mesh.tri(a, b, c) if score > 0 else mesh.tri(a, c, b)


def shrink(outline, d):
    """Moves every edge of a convex outline inwards by d."""
    p = np.array(outline, float)
    area = sum(a[0] * b[1] - a[1] * b[0] for a, b in zip(p, np.roll(p, -1, 0)))
    out = []
    for i in range(len(p)):
        e1, e2 = p[i] - p[i - 1], p[(i + 1) % len(p)] - p[i]
        n1, n2 = [np.array([-e[1], e[0]]) / np.linalg.norm(e) * np.sign(area) for e in (e1, e2)]
        out.append(p[i] + (n1 + n2) * d / (1 + np.dot(n1, n2)))
    return out


def slab(mesh, outline, low, high, bevel=.2, straight=None):
    """A bevelled tile lying on the floor. `straight` is how high the upright side goes."""
    up = lambda pts, y: [v(x, y, z) for x, z in pts]
    rings = [up(outline, low)] + ([up(outline, straight)] if straight else []) + [up(shrink(outline, bevel), high)]
    tube(mesh, rings, cap=(False, True))


def tusk(meshes, path, sizes, split, cut=.5, shape=None):
    """A leaning angular horn, darker at the root, tones meeting in a zigzag.

    path: centres. sizes: (length along x, width along z). split: ring where the tone changes.
    """
    shape = shape or [(1.15, 0), (.35, .95), (-.62, .8), (-1., .1), (-.55, -.86), (.42, -.9)]
    rings = []
    for k, (p, (sx, sz)) in enumerate(zip(path, sizes)):
        tilt = .22 if 0 < k < len(path) - 1 else 0
        rings.append([v(p[0] + x * sx, p[1] - x * sx * tilt, p[2] + z * sz) for x, z in shape])
    teeth = [cut, -cut * .7, cut * .5, -cut, cut * .7, -cut * .5]
    # Slide each corner along its own edge so the split stays on the surface.
    k, joint = split, []
    for i, t in enumerate(teeth):
        a, b = rings[k][i], rings[k + 1 if t > 0 else k - 1][i]
        joint.append(a + (b - a) * min(.8, abs(t) / max(1e-6, abs(b[1] - a[1]))))
    tube(meshes[0], rings[:k] + [joint], cap=(False, False))
    tube(meshes[1], [joint] + rings[k + 1:], cap=(False, True))
    return rings


def horned(mesh, tip, path, widths, thick, face, at=.36):
    """A three-point spike whose last stretch is a separate, slightly fatter cap in another colour."""
    a, b, c = path
    k = b + (c - b) * at
    w = widths[1] * (1 - at)
    mesh.horn([a, b, k + (c - k) * .1], [widths[0], widths[1], w * .9], thick, np.asarray(face, float))
    tip.horn([k, k + (c - k) * .25, c], [w * 1.2, w * 1.1, 0], thick * w * 1.25 / widths[0], np.asarray(face, float))


def spike(mesh, path, widths, thick, face):
    mesh.horn(path, widths, thick, np.asarray(face, float))


# BASE -------------------------------------------------------------------------
def kite(sections, z, side=0):
    """Cross-sections along x: (x, foot half width, top half width, foot y, top y). side: keep one half."""
    rings = []
    for x, foot, top, y0, y1 in sections:
        l, r = (0 if side > 0 else 1), (0 if side < 0 else 1)
        rings.append([v(x, y0, z - foot * l), v(x, y1, z - top * l), v(x, y1, z + top * r), v(x, y0, z + foot * r)])
    return rings


def build_base():
    parts = []

    def part(*a, **k):
        m = Mesh(*a, **k); parts.append(m); return m

    base, low, deep = part("Base", PINK), part("BaseLow", MAGENTA), part("BaseDeep", WINE)
    rose = part("BaseLight", ROSE)
    trim, plate = part("Trim", PLUM), part("Plate", BLUSH)
    fin, finlow, fintip = part("Fin", PINK), part("FinLow", MAGENTA), part("FinTip", GOLD)
    orange, white = part("EdgeOrange", NEON_ORANGE, "Neon"), part("EdgeWhite", NEON_WHITE, "Neon")
    chevrons = [part(f"Chevron{i}", NEON_ORANGE, "Neon") for i in range(1, 5)]

    # FLOOR: a dark stepped foot, then one big pink arrow panel per lane.
    slab(deep, [(-20, -67), (-20, 67), (-17, 70), (3.5, 70), (6, 67), (6, -67), (3.5, -70), (-17, -70)], 0, .28, .7)
    for z in LANES:
        slab(low, [(-19.7, z - 5), (-19.7, z + 5), (-17.2, z + 13), (-8, z + 13), (-.6, z + 7.4), (-.6, z - 7.4), (-8, z - 13), (-17.2, z - 13)], .2, .36, .3)
        for s in (-1, 1):  # two leaves with a dark runway between them
            q = lambda *pts: [(x, z + s * w) for x, w in pts]
            slab(base, q((-18.6, 5.4), (-16.8, 11.6), (-16.2, 12.2), (-13.2, 12.2), (-10.4, 5.4)), .3, FLOOR, .25)
            slab(rose, q((-9.7, 5.4), (-12.5, 12.2), (-8.6, 12.2), (-7.2, 10.8), (-5, 5.4)), .3, FLOOR, .25)
            slab(base, q((-4.3, 5.4), (-6.2, 10), (-1.6, 6.2), (-1.4, 5.4)), .3, FLOOR, .2)
        # PLATE: a long eight-sided standing tile in a dark tray.
        tile = [(-4.4, -2), (-4.4, 2), (-2.4, 4), (1.6, 4), (4.4, 1.6), (4.4, -1.6), (1.6, -4), (-2.4, -4)]
        spot = lambda k: [(PLATE_X + x * k, z + w * k) for x, w in tile]
        slab(trim, [(-10.6, z - 4.5), (-10.6, z + 4.5), (-1.2, z + 3.6), (-.1, z + 2), (-.1, z - 2), (-1.2, z - 3.6)], .3, .44, .15)
        slab(trim, spot(1), .3, .46, .15)
        slab(rose, spot(.84), .4, .51, .15)
        slab(plate, spot(.62), .45, .57, .15)
        # CHEVRONS: 1 by the player, 4 by the edge.
        for i, m in enumerate(chevrons):
            tip, w, t = -7.2 + i * 2.35, 3.9 - i * .25, 1.15
            for s in (-1, 1):
                slab(m, [(tip, z), (tip - 2.3, z + s * w), (tip - 2.3 - t, z + s * w), (tip - t, z)], .34, .58, .1)

        # LAUNCH EDGE: an orange arrow with a raised white rim, zigzagging on round the ramps.
        slab(orange, [(0, z - 7.4), (0, z + 7.4), (2, z + 7.4), (5, z), (2, z - 7.4)], .2, .66, .15)
        for s in (-1, 1):
            tube(white, [[v(x + dx, y, z + s * w) for dx, y in RIM] for x, w in ((2.7, 7), (6, 0))])
    # Dark arrow tiles in the channels between lanes, aimed at the fins.
    for z in GAPS:
        for tip in (-14.6, -11.2):
            for s in (-1, 1):
                slab(trim, [(tip, z), (tip - 2, z + s * 2.4), (tip - 3.7, z + s * 2.4), (tip - 1.7, z)], .2, .46, .15)

    # DIVIDERS: kite-shaped ramps rising toward the lane, a fin bursting out of each.
    for z in GAPS:
        tall = 9.6 if abs(z) == 42 else 7.4
        tube(low, kite([(-10, .8, .5, .2, .45), (-4, 4.6, 3.8, .2, 1.3), (1.6, 6.2, 5.2, .2, 2.3), (3.2, 4.8, 3.9, .2, 2.3), (5, 1.4, 1, .2, 1.2)], z))
        for s in (-1, 1):  # the glowing edge runs on round the nose of the ramp
            tube(orange, [[v(x + dx, y, z + s * w) for dx, y in RIM] for x, w in ((2.7, 7), (6, 0))])
        tube(trim, kite([(-6.4, 1, .8, .7, 1.15), (-3, 3.3, 3.1, 1.2, 1.9), (1.9, 4.7, 4.4, 2., 2.8), (3.2, 3.7, 3.4, 2, 2.8), (4.6, 1, .8, 1, 1.8)], z))
        tube(base, kite([(-5.6, .7, .5, .9, 1.45), (-2.6, 2.8, 2.2, 1.7, 2.6), (1.6, 3.9, 3.2, 2.6, 3.9), (2.9, 3, 2.3, 2.6, 3.7), (4.3, .7, .5, 1.5, 2.3)], z))
        tusk((finlow, fin), [(-1.6, 2, z), (-1.3, 4.6, z), (.2, tall * .74, z), (2.6, tall, z)], [(2.9, 2), (2.8, 1.9), (2, 1.3), (.8, .5)], 1, cut=.9)
        spike(fintip, [v(.4, tall * .72, z), v(2.4, tall * .97, z), v(5.8, tall + 2, z)], [1.8, 2.3, 0], 1.1, (1, -.8, 0))
        for s in (-1, 1):
            spike(rose, [v(-1.4, 4.2, z + s * 1.5), v(-.2, tall * .66, z + s * 1.15), v(2.6, tall * .97, z + s * .3)], [1.2, 1.5, 0], .55, (0, .1, s))
            horned(finlow, fintip, [v(-.4, 2.4, z + s * 2.2), v(.5, 4.6, z + s * 3), v(5, tall * .86, z + s * 4.6)], [2.5, 2.3, 0], 1, (0, .3, s))
        for s in (-1, 1):  # claws over the nose
            spike(fin, [v(.6, 2.6, z + s * 2.6), v(2.6, 3.7, z + s * 2.9), v(5.2, 2.7, z + s * 2.2)], [1.7, 1.9, 0], .8, (.3, 1, s * .4))
        spike(deep, [v(1.6, 3, z), v(2.6, 4.4, z), v(5.2, 5.4, z)], [2.4, 2.2, 0], .9, (1, -.8, 0))

    # ENDS: stepped blocks climbing toward the lane into the tallest tusks.
    for s in (-1, 1):
        z = 70 * s
        def wall(mesh, rows, out=0.):
            tube(mesh, [[v(x, .1, z - s * out), v(x, y, z - s * (out + .35)), v(x, y, z - s * (w - .5)), v(x, .1, z - s * w)] for x, y, w in rows])
        wall(low, [(-19, .7, 1.5), (-18.4, 1.3, 1.7), (-14.4, 1.7, 1.8), (-13.8, 1.1, 1.8)], .2)
        wall(trim, [(-14, .9, 1.4), (-12.8, 1.1, 1.4)], .5)
        wall(low, [(-13, 1.4, 1.8), (-12.4, 2.2, 1.9), (-9, 2.7, 2.2), (-8.4, 2, 2.4)], .4)
        wall(low, [(-8.6, 2.2, 3), (-6.6, 3, 4.6), (-1, 3.8, 6.4), (3, 3.8, 6.4), (5.8, 1.4, 3)], .7)
        # Forward-leaning armour plates break up the outside.
        for mesh, x, w, h in ((base, -11.8, 1.9, 1.7), (base, -7, 2.4, 2.4), (rose, -2.9, 2.8, 3.1), (base, 1.9, 2.4, 3)):
            face = [(x - w / 2, .3), (x + w / 2 - .5, .3), (x + w / 2 + .9, h * .7), (x + w / 2 + .6, h), (x - w / 2 + .9, h)]
            back = [v(px, y, z - s * .9) for px, y in face]
            tube(mesh, [back, [v(px, y, z) for px, y in shrink(face, .25)]], cap=(False, True))
        c = 66.5 * s
        tube(trim, kite([(-7.6, .8, .6, 1.6, 3.2), (-5.4, 1.8, 1.6, 2, 3.8), (-.8, 2.8, 2.6, 3, 4.6), (2.6, 2.8, 2.6, 3, 4.6), (5, 1.2, 1, 2, 3)], c))
        tusk((finlow, fin), [(-2.6, 3.4, c), (-2.4, 7, c), (-.9, 10.2, c), (1.8, 12.4, c)], [(3.1, 2.4), (3, 2.3), (2.2, 1.7), (1, .7)], 1, cut=1.2)
        spike(fintip, [v(-.6, 10, c), v(1.5, 12.2, c), v(5.8, 14.6, c)], [2.2, 2.9, 0], 1.3, (1, -.8, 0))
        for k in (-1, 1):
            spike(rose, [v(-2.4, 6.6, c + k * 2), v(-1.2, 9.4, c + k * 1.6), v(1.8, 12.2, c + k * .5)], [1.7, 2.2, 0], .7, (0, .1, k))
        # Side blades layered like feathers round the root of the big one.
        horned(finlow, fintip, [v(.8, 4, c - s * 1.6), v(1.6, 6.6, c - s * 2.4), v(5.9, 10.4, c - s * 2.9)], [2.8, 2.7, 0], 1.1, (0, .2, -s))
        horned(finlow, fintip, [v(-5, 3, c - s * .6), v(-5.4, 5, c - s * .6), v(-3, 9.6, c - s * 1.7)], [2.2, 2.2, 0], 1, (-1, .3, -s * .6))
        spike(deep, [v(1.6, 4, c), v(3, 6, c), v(5.8, 7.2, c)], [3, 2.8, 0], 1.1, (1, -.8, 0))
    return parts


# CATAPULT ---------------------------------------------------------------------
HOOK = (.5, 6.8, 4.4)  # where the band meets each arm; the sling turns about this height


def build_catapult():
    frame, framelow = Mesh("Frame", VIOLET), Mesh("FrameLow", PLUM)
    arm, armlow, armtip = Mesh("Arm", AMBER), Mesh("ArmLow", RUST), Mesh("ArmTip", CREAM)
    sling = Mesh("Sling", LILAC, pivot=v(HOOK[0], HOOK[1], 0))
    # A low arrow-shaped sill joins the two sides under the egg.
    for s in (-1, 1):
        slab(framelow, [(.2, 0), (-.7, 3.9 * s), (-1.9, 3.9 * s), (-1, 0)], .3, 1., .2)
        foot = [(-2.3, 4.8), (-1.6, 3.5), (1.9, 3.5), (3.1, 4.8), (1.9, 6.9), (-1.6, 6.9)]
        slab(framelow, [(x, z * s) for x, z in foot], .2, 1.5, .35, straight=1.1)
        block = [(-1.9, 4.9), (-1.3, 3.9), (1.6, 3.9), (2.6, 4.9), (1.5, 6.6), (-1.3, 6.6)]
        slab(frame, [(x, z * s) for x, z in block], 1.4, 2.9, .5, straight=2.3)
        # ARM: kinked back at the elbow, then thrown forward.
        shape = [(1.15, 0), (.35, .95 * s), (-.62, .8 * s), (-1., .1 * s), (-.55, -.86 * s), (.42, -.9 * s)]
        tusk((armlow, arm), [(-.1, 2.3, 5.2 * s), (-.3, 4.6, 5.4 * s), (.4, 7, 5.4 * s), (2.3, 9.2, 5.2 * s)],
             [(1.6, 1.35), (1.85, 1.45), (1.55, 1.3), (.85, .75)], 1, cut=.5, shape=shape)
        spike(armtip, [v(1.3, 8.2, 5.3 * s), v(2.5, 9.7, 5.2 * s), v(5.4, 11.6, 4.9 * s)], [1.5, 1.95, 0], 1, (1, -.8, 0))
        spike(armtip, [v(-.8, 5, 5.5 * s), v(-2, 5.9, 5.6 * s), v(-2.7, 8, 5.7 * s)], [1.3, 1.3, 0], .7, (-1, -.3, 0))
        spike(arm, [v(1.2, 2.2, 5.2 * s), v(2.4, 4, 5.2 * s), v(5, 5.6, 5.2 * s)], [1.9, 1.8, 0], .8, (1, 0, 0))
        # Band: a flat angular strap from the hook down to the pouch.
        a, b = v(HOOK[0], HOOK[1], HOOK[2] * s), v(-2.2, 2.3, 1.6 * s)
        tube(sling, [[p + v(-.35, -h, 0), p + v(.4, -h * .4, 0), p + v(.35, h, 0), p + v(-.4, h * .4, 0)] for p, h in ((a, .75), (a * .5 + b * .5 + v(0, -.4, 0), .5), (b, .8))])
    cup = [(-2.3, .6), (-1.5, 1.2), (1.5, 1.2), (2.3, .6), (1.4, -1), (-1.4, -1)]
    tube(sling, [[v(x, 2.3 + y * k, z * k) for z, y in cup] for x, k in ((-3.3, .55), (-2.8, 1), (-1.9, .95), (-2.2, .55))])
    return [framelow, frame, armlow, arm, armtip, sling]


def build():
    parts = build_base()
    for z in LANES:
        for m in build_catapult():
            c = Mesh(m.name, m.color, m.material, pivot=None if m.pivot is None else m.pivot + v(0, 0, z))
            c.tris = [t + v(0, 0, z) for t in m.tris]
            parts.append(c)
    return parts


# Invisible boxes: (centre, size) in the same axes as the base. First one is the standing surface.
COLLISION = [((-7, .25, 0), (26, .5, 140))]
for _z in GAPS:
    COLLISION += [((-3.5, .9, _z), (3, 1.8, 5)), ((1.5, 1.5, _z), (7, 3, 9)), ((.8, 5.5, _z), (5, 5, 4))]
for _s in (-1, 1):
    COLLISION += [((-13, 1, 69.1 * _s), (12, 2, 1.8)), ((-.5, 2, 67 * _s), (12, 4, 6)), ((-1.5, 8, 66.9 * _s), (7, 10, 4))]
for _z in LANES:
    COLLISION += [((.4, 4.4, _z + 5.2 * _s), (4.6, 8.8, 3)) for _s in (-1, 1)]


# PICTURES ---------------------------------------------------------------------
SHOTS = {
    "eye": (v(-29, 12, 0), v(6, 3.2, 0), 1.35),
    "front": (v(27, 15, 24), v(0, 3, 47), 1.35),
    "top": (v(-7.01, 118, -28), v(-7, 0, -28), 3.0),
    "side": (v(-4, 9, -98), v(-5, 5, -40), 2.6),
    "lane": (v(24, 7, -20), v(0, 3.4, -7), 1.7),
    "end": (v(-26, 13, 40), v(0, 5, 62), 1.5),
    "back": (v(-62, 40, 62), v(-4, 0, 0), 1.7),
    "wide": (v(62, 34, 62), v(-4, 0, 8), 1.5),
}


def pictures(names, size, ss):
    parts = build() + [figure(PLATE_X, z, .5) for z in LANES]
    if "check" in sys.argv:
        for m in parts:
            m.material = "Plain"
    return {n: render(parts, OUT / f"{n}.png", SHOTS[n][0], SHOTS[n][1], size, SHOTS[n][2], ss) for n in names}


def report():
    base, cat = build_base(), build_catapult()
    count = lambda ms: sum(len(m.tris) for m in ms)
    print("base", count(base), "catapult", count(cat), "total", count(base) + 5 * count(cat))
    for m in base + cat:
        p = np.array(m.tris).reshape(-1, 3)
        print(f"{m.name:11}{len(m.tris):5} {m.color} {m.material:5} {p.min(0).round(2)} {p.max(0).round(2)}", "" if m.pivot is None else m.pivot)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    report()
    quick = "quick" in sys.argv
    images = pictures(SHOTS, 700 if quick else 900, 1 if quick else 2)
    rows = [np.concatenate([images[n] for n in list(SHOTS)[i:i + 2]], 1) for i in range(0, len(SHOTS), 2)]
    png(OUT / "sheet.png", np.concatenate(rows[:2], 0))
    png(OUT / "sheet_more.png", np.concatenate(rows[2:], 0))
