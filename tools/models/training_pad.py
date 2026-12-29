"""Training pad: low bevelled tiers, a glowing star to stand on and a giant dumbbell.

python tools/models/training_pad.py        Origin: pad centre at ground. +X points down the lane.
"""
import pathlib
import sys

import numpy as np

from sculpt import Mesh, figure, png, raster, look, render, v

OUT = pathlib.Path(__file__).resolve().parents[2] / "assets" / "training_pad"
LIGHT, YELLOW, AMBER, ORANGE = (255, 214, 52), (255, 182, 24), (250, 138, 14), (222, 88, 16)
PURPLE, VIOLET, PLUM = (112, 48, 204), (156, 84, 246), (70, 26, 140)
PINK, ROSE, WINE = (255, 52, 146), (255, 122, 190), (200, 20, 108)
GLOW = (255, 196, 40)
FLOOR, GROOVE = .6, .46  # walking height, and the bottom of the cuts between tiles
FOOT = v(0, FLOOR, 17)  # the dumbbell bounces from here

# Invisible boxes (centre, size): three steps, four corners, the stand and the dumbbell.
COLLISION = [(v(0, .1, 0), v(26, .2, 44)), (v(0, .2, 0), v(24.6, .4, 42.6)), (v(0, .3, 0), v(23.2, .6, 41.2))]
COLLISION += [(v(12 * i, 1.6, 21 * j), v(2, 3.2, 2)) for i in (-1, 1) for j in (-1, 1)]
COLLISION += [(v(12 * i, .6, 18 * j), v(2, 1.2, 4)) for i in (-1, 1) for j in (-1, 1)]
COLLISION += [(v(9 * i, .6, 21 * j), v(4, 1.2, 2)) for i in (-1, 1) for j in (-1, 1)]
COLLISION += [(v(0, 1.4, 17), v(6, 2.8, 9.8)), (v(0, 5, 16.2), v(5.6, 5.2, 6.6)), (v(0, 9.2, 17.1), v(2.4, 4, 3)), (v(0, 14, 18.4), v(5.6, 6, 5.6))]


# FLAT PATTERNS: polygons are lists of (x, z) ------------------------------------
def cut(poly, p, n):
    """Keeps the side of a convex polygon that n points to."""
    out, p, n = [], np.asarray(p, float), np.asarray(n, float)
    for a, b in zip(poly, poly[1:] + poly[:1]):
        a, b = np.asarray(a, float), np.asarray(b, float)
        s, t = np.dot(a - p, n), np.dot(b - p, n)
        if s >= -1e-9:
            out.append(a)
        if (s > 1e-9 and t < -1e-9) or (s < -1e-9 and t > 1e-9):
            out.append(a + (b - a) * s / (s - t))
    return out


def shrink(poly, d):
    """Moves every edge of a convex polygon inwards by d."""
    out, m = list(poly), np.mean(poly, axis=0)
    for a, b in zip(poly, poly[1:] + poly[:1]):
        e = np.asarray(b) - a
        if np.hypot(*e) < 1e-6:
            continue
        n = v(-e[1], e[0]) / np.hypot(*e)
        n = n if np.dot(m - a, n) > 0 else -n
        out = cut(out, a + n * d, n)
    return out


def tile(mesh, poly, low, high, gap=.09, bevel=.13):
    """A flat paving tile with bevelled edges and a gap around it."""
    base = shrink(poly, gap)
    lid = shrink(base, bevel)
    if len(lid) != len(base) or len(lid) < 3:
        return
    lift = lambda ps, y: [v(x, y, z) for x, z in ps]
    a, b = lift(base, low), lift(lid, high)
    n = len(a)
    for i in range(n):
        j = (i + 1) % n
        for t in ((a[i], a[j], b[j]), (a[i], b[j], b[i])):
            up = np.cross(t[1] - t[0], t[2] - t[0])[1] > 0
            mesh.tri(*t) if up else mesh.tri(t[0], t[2], t[1])
    for i in range(1, n - 1):
        t = (b[0], b[i], b[i + 1])
        up = np.cross(t[1] - t[0], t[2] - t[0])[1] > 0
        mesh.tri(*t) if up else mesh.tri(t[0], t[2], t[1])


def flat(poly, y):
    return [v(x, y, z) for x, z in poly]


def edge(hx, hz, tooth=0.):
    """The pad outline, corners cut off, with broad angular tabs along the sides."""
    c, pts = 2.2, []
    quarter = [(hx, 4.6), (hx - tooth, 5.2), (hx - tooth, 9.4), (hx, 10.), (hx, 14.6), (hx - tooth, 15.2), (hx - tooth, hz - c),
               (hx - c, hz - tooth), (5.4, hz - tooth), (4.8, hz)]
    pts += quarter + [(-x, z) for x, z in quarter[::-1]] + [(-x, -z) for x, z in quarter] + [(x, -z) for x, z in quarter[::-1]]
    return pts[::-1]  # counter-clockwise seen from above


# BLOCKS -------------------------------------------------------------------------
def slab(cx, y, cz, hx, hz, c, tilt=(0, 0)):
    """An eight-sided block section with cut corners; tilt slopes it along x and z."""
    pts = [(hx, hz - c), (hx - c, hz), (c - hx, hz), (-hx, hz - c), (-hx, c - hz), (c - hx, -hz), (hx - c, -hz), (hx, c - hz)]
    return [v(cx + x, y + x * tilt[0] + z * tilt[1], cz + z) for x, z in pts]


LEAN = np.radians(16)
AXIS, ACROSS = v(0, np.cos(LEAN), np.sin(LEAN)), v(0, -np.sin(LEAN), np.cos(LEAN))
HEEL = FOOT + v(0, 1.3, -2.0)  # lower end of the dumbbell
UNEVEN = (1., .95, 1.03, .96, 1.02, .97)


def disc(s, r, sides=6, turn=.5, wide=.95):
    """A ring around the dumbbell's axis, s studs up from its lower end."""
    a = (np.arange(sides) + turn) * 2 * np.pi / sides
    k = np.array(UNEVEN[:sides]) * r
    return [HEEL + AXIS * s + v(1, 0, 0) * np.cos(t) * q * wide + ACROSS * np.sin(t) * q for t, q in zip(a, k)]


def build():
    parts = []

    def part(*a, **k):
        m = Mesh(*a, **k); parts.append(m); return m

    # STEPS: each tier shows a bevelled lip and tucks under the next one.
    def tier(mesh, outer, low, high, inner):
        soft = [(x * (1 - .16 / 13), z * (1 - .16 / 22)) for x, z in outer]
        mesh.loft([flat(outer, low), flat(outer, high - .09), flat(soft, high), flat(inner, high)], cap=(False, False))
    e1, e2, e3, e4 = edge(13, 22, .6), edge(12.35, 21.35, .6), edge(11.7, 20.7, .6), edge(10.7, 19.7, 0)
    base, step, trim = part("BaseLow", ORANGE), part("BaseMid", AMBER), part("Trim", PURPLE)
    tier(base, e1, 0, .22, e2)
    tier(step, e2, .22, .42, e3)
    tier(trim, e3, .42, FLOOR, e4)
    trim.loft([flat(e4, FLOOR), flat(e4, GROOVE)], cap=(False, False))
    step.loft([flat(e4, GROOVE), flat([(x * .3, z * .3) for x, z in e4], GROOVE)], cap=(False, True))

    # FLOOR: big tiles fanning out from the star.
    gold, sun = part("Floor", YELLOW), part("FloorLight", LIGHT)
    rim = [(6.6, 3.6), (3.4, 8.2), (-3.4, 8.2), (-6.6, 3.6), (-6.6, -3.6), (-3.4, -8.2), (3.4, -8.2), (6.6, -3.6)]
    outer = [(10.1, 17.2), (8.2, 19.1), (-8.2, 19.1), (-10.1, 17.2), (-10.1, -17.2), (-8.2, -19.1), (8.2, -19.1), (10.1, -17.2)]
    for i in range(8):
        a, b = np.array(rim[i]), np.array(rim[(i + 1) % 8])
        out = (a + b) / 2
        n = v(-(b - a)[1], (b - a)[0]); n = n if np.dot(n, out) > 0 else -n
        p = cut(outer, a, n)
        for q, other in ((a, b), (b, a)):
            s = v(-q[1], q[0]); s = s if np.dot(s, other) > 0 else -s
            p = cut(p, (0, 0), s)
        if i in (1, 5):  # the two long ends get broken up by chevron cuts
            z = np.sign(out[1])
            tile(sun, cut(p, (0, 11.4 * z), (0, -z)), GROOVE, FLOOR)
            far = cut(p, (0, 11.4 * z), (0, z))
            for x in (-1, 1):
                tile(gold, cut(far, (0, 0), (x, 0)), GROOVE, FLOOR)
        else:
            tile(gold if i % 2 else sun, p, GROOVE, FLOOR)

    # STAR: a sunken purple dish with a glowing eight-pointed star.
    well = part("Inset", PLUM)
    frame = shrink(rim, .1)
    ring = shrink(rim, .8)
    trim.loft([flat(frame[::-1], GROOVE), flat(shrink(rim, .25)[::-1], FLOOR), flat(ring[::-1], FLOOR), flat(shrink(rim, .95)[::-1], GROOVE)], cap=(False, False))
    well.loft([flat(shrink(rim, .9)[::-1], GROOVE + .01), flat([(x * .2, z * .2) for x, z in rim][::-1], GROOVE + .01)], cap=(False, True))
    glow = part("Glow", GLOW, "Neon")
    star = []
    for i in range(16):
        a = i * np.pi / 8
        r = (1. if i % 4 == 0 else .74) if i % 2 == 0 else .5
        star.append((np.cos(a) * r * 5.2, np.sin(a) * r * 6.6))
    star = star[::-1]
    halo = part("GlowRim", AMBER)
    wide = [(x * 1.13 + np.sign(x) * .08, z * 1.11 + np.sign(z) * .08) for x, z in star]
    halo.loft([flat(wide, GROOVE), flat([(x * .97, z * .97) for x, z in wide], FLOOR - .04)], cap=(False, True))
    glow.loft([flat(star, GROOVE), flat([(x * .95, z * .95) for x, z in star], FLOOR)], cap=(False, True))

    # CORNERS: thick L-shaped blocks with a golden cap.
    block, cap = part("Corner", VIOLET), part("CornerLow", PLUM)
    knob = part("CornerCap", LIGHT)
    for i in (-1, 1):
        for j in (-1, 1):
            x, z = 11.95 * i, 20.95 * j
            cap.skin([slab(x, 0, z, 1.04, 1.04, .3), slab(x, 1.2, z, 1.04, 1.04, .3), slab(x, 1.4, z, .85, .85, .2)])
            block.skin([slab(x, 1.3, z, .78, .78, .2), slab(x, 2.2, z, 1.03, 1.03, .3), slab(x, 2.45, z, .8, .8, .2)])
            # A chopped golden gem, its tip pushed towards the pad.
            foot, belt = [[v(x + q * k, y, z + w * k) for q, w in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for k, y in ((.62, 2.4), (.86, 2.8))]
            tip = [v(x - .2 * i + q, 3.75 + .12 * w * j, z - .2 * j + w * .8) for q, w in ((-.2, -.2), (.2, -.2), (.2, .2), (-.2, .2))]
            knob.skin([foot, belt, tip])
            for along in (0, 1):
                # Two blades lying along the edge, sharp end away from the corner.
                w = v(0, 0, -j) if along else v(-i, 0, 0)
                side = v(1, 0, 0) if along else v(0, 0, 1)
                o = v(x, 0, z)
                def wedge(mesh, steps):
                    mesh.skin([[o + w * d - side * q + v(0, y, 0), o + w * d + side * q + v(0, y, 0), o + w * d + side * q * .9 + v(0, y + h * .45, 0),
                                o + w * d + v(0, y + h, 0), o + w * d - side * q * .9 + v(0, y + h * .45, 0)] for d, q, y, h in steps])
                wedge(cap, ((.5, 1.03, 0, 1.0), (4.6, 1.03, 0, .95), (6.6, .3, 0, .45)))
                wedge(block, ((.5, .86, .45, 1.5), (2.4, .86, .45, 1.15), (4.7, .1, .45, .5)))

    # STAND: a stepped plinth with two claws holding the lower weight.
    low, mid, top = part("FeatureStandLow", PLUM, pivot=FOOT), part("FeatureStand", PURPLE, pivot=FOOT), part("FeatureStandLight", VIOLET, pivot=FOOT)
    c = FOOT
    low.skin([slab(0, GROOVE, c[2], 3., 4.9, 1.2), slab(0, 1.1, c[2], 3., 4.9, 1.2), slab(0, 1.35, c[2], 2.75, 4.6, 1.1)])
    mid.skin([slab(0, 1.3, c[2], 2.5, 4.3, 1.), slab(0, 1.8, c[2], 2.5, 4.3, 1.), slab(0, 2.1, c[2], 2.1, 3.9, .9)])
    for s in (-1, 1):
        z = c[2] + s * 4.0
        mid.skin([slab(0, 1.4, z - s * .4, 2.2, 1.2, .5), slab(0, 2.5, z - s * .1, 2.0, .9, .4, (0, -.1 * s))])
        for x in (-1.15, 1.15):  # paired claws, curling over the weights
            tall = 5.2 if s > 0 else 4.2
            z = c[2] + s * 3.95
            top.horn([v(x, 1.8, z - s * .2), v(x * 1.15, 2.6 + tall * .12, z + s * .12), v(x * 1.1, tall, z - s * .5)], [2.1, 2.3, 0], .85, v(x * .25, .1, s))

    # DUMBBELL: stacked weights, darker at the bottom.
    dark, pink, rose = part("FeatureWeightLow", WINE, pivot=FOOT), part("FeatureWeight", PINK, pivot=FOOT), part("FeatureWeightLight", ROSE, pivot=FOOT)
    bar, grip = part("FeatureBar", LIGHT, pivot=FOOT), part("FeatureGrip", PURPLE, pivot=FOOT)

    def weight(mesh, s, thick, r, bevel=.28):
        mesh.skin([disc(s, r - bevel), disc(s + bevel, r), disc(s + thick - bevel, r), disc(s + thick, r - bevel)])
    weight(dark, .4, 1.3, 2.1); weight(dark, 1.9, 1.45, 2.8); weight(pink, 3.55, 1.75, 3.45)
    weight(rose, 10., 1.75, 3.45); weight(pink, 11.95, 1.45, 2.8); weight(rose, 13.6, 1.2, 2.1)
    bar.skin([disc(0, 1.05), disc(14.9, 1.05), disc(15.4, .75)])
    for s in (5.1, 9.6):
        bar.skin([disc(s, 1.65), disc(s + .6, 1.65)])
    grip.skin([disc(6.2, 1.1), disc(6.35, 1.3), disc(8.95, 1.3), disc(9.1, 1.1)])
    return parts


def inside_out(meshes, eyes, at, size=700):
    """Pixels per mesh where the nearest face points away from the camera; should be none."""
    tris = np.concatenate([np.array(m.tris) for m in meshes])
    owner = np.concatenate([[k] * len(m.tris) for k, m in enumerate(meshes)])
    normal = np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0])
    bad = {}
    for eye in eyes:
        _, index = raster(tris, look(eye, at), eye, size, focal=2.)
        seen, count = np.unique(index[index >= 0], return_counts=True)
        for t, c in zip(seen, count):
            if np.dot(normal[t], eye - tris[t].mean(0)) < 0 and c > 3:
                name = meshes[owner[t]].name
                bad[name] = bad.get(name, 0) + int(c)
    return bad


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    parts = build()
    people = [figure(x, z, FLOOR) for x, z in ((0, 0), (-5, -8), (4, -14), (-6, 9), (6, 7))]
    behind = v(-.6, .78, -.35)
    shots = {"behind": (v(-29, 8.5, -3), v(0, 5, 4), 1.35), "three_quarter": (v(-40, 25, -36), v(0, 4.5, 2), 2.6),
             "above": (v(-14, 62, -1), v(0, 0, 0), 2.5), "side": (v(3, 9, -52), v(0, 6, 0), 2.7),
             "front": (v(38, 20, -24), v(0, 5, 3), 2.2), "corner": (v(-27, 9, -31), v(-10, 1.5, -19), 2.4), "feature": (v(-24, 11, 4), v(0, 8.5, 17), 2.1)}
    only = sys.argv[1:] or list(shots)
    size = 900
    images = {n: render(parts + people, OUT / f"{n}.png", *shots[n][:2], size=size, focal=shots[n][2], sun=behind) for n in only}
    if len(images) == len(shots):
        rows = [np.concatenate([images[n] for n in row], 1) for row in (("behind", "three_quarter", "above"), ("side", "front", "feature"))]
        png(OUT / "sheet.png", np.concatenate(rows, 0))
    eyes = [v(np.cos(a) * 45, h, np.sin(a) * 45) for a in np.arange(12) * np.pi / 6 for h in (3, 20, 60)]
    print("inside out:", inside_out(parts, eyes, v(0, 5, 0)) or "none")
    for m in parts:
        p = np.array(m.tris).reshape(-1, 3)
        print(f"{m.name:18} {len(m.tris):5} {m.color} {m.material} {p.min(0).round(2)} {p.max(0).round(2)}")
    print("triangles", sum(len(m.tris) for m in parts))
