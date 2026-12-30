"""Reefmane Sea Dragon: a long-necked swimmer whose fins, mane and crown are a coral reef.

python tools/models/pet_kit.py reefmane_sea_dragon
"""
import numpy as np

from pet_clover_fox import curve
from pet_elderleaf_beetle import DOWN, UP, bent, fit, panel, rim, vein
from pet_kit import Parts, drop, eyes, hit, radial, ring
from pet_magma_dragon import scale, tube, unit
from pet_stainglass_swan import fan_of
from pet_stormfeather_phoenix import crystal
from sculpt import Mesh, v

NAME = "Reefmane Sea Dragon"
GIANT = True
ABYSS, TEAL, AQUA, FOAM = (14, 78, 104), (20, 138, 152), (64, 206, 190), (214, 250, 226)
PLUM, CORAL, ROSE, PEACH = (52, 18, 58), (232, 58, 88), (255, 112, 96), (255, 190, 140)
GLOW = (92, 240, 196)
LIFT = 1.9  # how far the neck carries the head above its drawn height


def frond(fill, edge, glow, at, turn, reach, start=.12, thick=.07, wide=.15, high=.13, forks=False):
    """A coral fan: rounded lobes side by side, each with a raised hem and a shining vein."""
    n = len(turn) - 1
    P = fan_of(turn, reach)
    for i in range(n):
        crown = [P(i + .27, .97), P(i + .5, 1.), P(i + .73, .97)] if forks else [P(i + .3, .99), P(i + .7, .99)]
        shape = [P(i, start), P(i + .01, .8)] + crown + [P(i + .99, .8), P(i + 1, start)]
        c = P(i + .5, .62)
        loop = lambda k, lift: [at(*(c + (p - c) * k), lift) for p in shape]
        fill.skin([loop(1., -thick), loop(1., thick), loop(.5, thick + .07)])
        rim(edge, at, shape, wide * (1.12 if i % 2 else 1.), high + .025 * (i % 2))
        if glow is not None:
            vein(glow, at, [P(i + .5, .3), P(i + .5, .74), P(i + .5, .93)], [wide * .6, wide * 1.15, 0], high + .05)
            if forks:
                for s, a, b in ((-1, .6, .82), (1, .68, .88)):
                    vein(glow, at, [P(i + .5, a), P(i + .5 + .28 * s, b)], [wide * .7, 0], high + .04)


def build():
    parts = Parts()

    # BODY: a deep-chested swimmer; the neck rises out of the shoulders in an S.
    body, hull = parts("Body", TEAL), Mesh("", 0)
    BAR = [(.34, 1.), (.84, .6), (1., 0), (.8, -.62), (.34, -1.), (-.34, -1.), (-.8, -.62), (-1., 0), (-.84, .6), (-.34, 1.)]
    spine = [(-1.9, 2.75, .7, .75), (-1.35, 2.6, 1.25, 1.2), (-.4, 2.4, 1.55, 1.3), (.7, 2.3, 1.45, 1.15), (1.7, 2.3, 1.05, .85), (2.5, 2.35, .7, .6)]
    hull.skin([[v(x * w, y + o * h, z) for x, o in BAR] for z, y, w, h in spine])
    path = [v(0, 2.6, -.9), v(0, 3.5, -2.0), v(0, 5.1, -1.75), v(0, 6.7, -1.0), v(0, 6.3 + LIFT, -1.4)]
    ts = np.linspace(0, 4, 9)
    tube(hull, [curve(path, t) for t in ts], [(1.1, 1.1), (1.08, 1.05), (.98, .95), (.86, .82), (.76, .72), (.68, .64), (.62, .58), (.6, .56), (.6, .56)], BAR, up=v(0, 0, 1))
    body.tris += hull.tris
    hull = [hull]
    top = parts("BodyTop", AQUA)
    for z in (-.8, -.05, .7, 1.4):
        for deg, mesh, l in ((104, body, 1.1), (68, top, 1.1), (32, body, 1.1)):
            for s in (-1, 1):
                t = np.radians(deg); out = v(np.sin(t) * s, np.cos(t), 0); c = v(0, 2.4, z + (.25 if mesh is body else 0))
                scale(mesh, hit(hull, c + out * 6, -out), out, v(0, -.2, 1), l, .92, .2, .26, blunt=.8)
    # NECK: scales in rings, a pale throat in front.
    belly = parts("Belly", FOAM)
    for k, t in enumerate(np.linspace(.65, 3.55, 11)):
        c, way = curve(path, t), unit(curve(path, t - .15) - curve(path, t + .15))
        front = unit(np.cross(v(1, 0, 0), way)); front = front if front[2] < 0 else -front
        for a in np.arange(0, 360, 51.43) + 25.7 * (k % 2):
            a = (a + 180) % 360 - 180
            out = v(1, 0, 0) * np.sin(np.radians(a)) + front * np.cos(np.radians(a))
            q = hit(hull, c + out * 1.9, -out)
            if q is None:
                continue
            mesh = belly if abs(a) < 50 else top if (k + int(abs(a) > 100)) % 2 else body
            scale(mesh, q, out, way, .95 - .035 * k, .88 - .04 * k, .16, .24, blunt=.85, point=.68)
    for z in (-1.2, -.1, 1.0):
        q = hit(hull, v(0, -4, z), UP)
        scale(belly, q, DOWN, v(0, 0, 1), 1.5, 1.9, .2, .1, blunt=.9, point=.68)
    for y, xs in ((2.1, (-.6, 0, .6)), (2.55, (-.8, -.3, .3, .8))):
        for x in xs:
            q = hit(hull, v(x, y, -6), v(0, 0, 1))
            scale(belly, q, v(x * .6, -.1, -1), DOWN, 1.0, .8, .18, .2, blunt=.85, point=.66)

    # HEAD: a gentle dragon with a short broad snout.
    hz = -1.6
    head = parts("Head", TEAL, on_head=True)
    head.loft([ring(5.35, .62, .6, .6, hz), ring(5.65, 1.15, 1.0, .95, hz, lift=[-.05, -.1, .1, -.04, -.1]),
               ring(6.2, 1.45, 1.14, 1.1, hz, lift=[.02, -.14, .08, -.12, .1]), ring(6.8, 1.26, 1.1, 1.1, hz, lift=[.06, .1, -.1, .12, -.1]),
               ring(7.25, .86, .76, .84, hz), ring(7.42, .42, .36, .46, hz)])
    skull = Mesh("", 0); skull.tris = list(head.tris); skull = [skull]
    eyes(parts, skull, (.74, 6.36, -2.5), 27, 1.04, rim=FOAM, iris=(236, 70, 96), light=(255, 190, 130))
    plum, foam = parts("HeadTrim", PLUM, on_head=True), parts("Snout", AQUA, on_head=True)
    shine, coral, peach = (parts(n, c, m, on_head=True) for n, c, m in (("HeadGlow", GLOW, "Neon"), ("Mane", CORAL, "Stud"), ("Crown", PEACH, "Stud")))
    box = lambda z, w, up, lo, k=.6: [v(-w, lo + .08, z), v(-w, (up + lo) / 2, z), v(-w * k, up, z), v(w * k, up, z), v(w, (up + lo) / 2, z), v(w, lo + .08, z), v(.14, lo, z), v(-.14, lo, z)]
    foam.skin([box(-2.3, .56, 6.4, 5.62), box(-2.85, .66, 6.08, 5.56), box(-3.3, .62, 5.94, 5.52), box(-3.62, .36, 5.8, 5.56)])
    head.skin([box(-2.2, .56, 5.62, 5.2), box(-2.9, .52, 5.62, 5.22), box(-3.36, .32, 5.58, 5.34)])
    for s in (-1, 1):
        plum.horn([v(.2 * s, 5.86, -3.5), v(.3 * s, 5.92, -3.54), v(.42 * s, 5.98, -3.4)], [.1, .16, 0], .1, v(0, .4, -1))
        plum.horn([v(0, 5.56, -3.62), v(.38 * s, 5.55, -3.44), v(.64 * s, 5.68, -3.0), v(.8 * s, 5.9, -2.6)], [.08, .1, .1, 0], .07, v(.4 * s, 0, -1))
        belly_tooth = v(.4 * s, 5.58, -3.34)
        parts[[m.name for m in parts].index("Glint")].horn([belly_tooth + UP * .06, belly_tooth - UP * .12, belly_tooth - UP * .36], [.18, .16, 0], .09, v(0, 0, -1))
        tube(plum, [v(.12 * s, 6.72, -2.6), v(.66 * s, 6.95, -2.62), v(1.18 * s, 7.06, -2.25), v(1.7 * s, 7.4, -1.6)], [(.15, .12), (.23, .17), (.2, .16), 0])
        # Barbels that drift back from the chin.
        tube(coral, [v(.4 * s, 5.4, -3.0), v(.75 * s, 5.0, -3.2), v(1.05 * s, 4.72, -2.95), v(1.5 * s, 4.75, -2.7)], [.15, .13, .1, .05])
        crystal(shine, v(1.42 * s, 4.74, -2.72), v(1.85 * s, 4.95, -2.62), .24)

        # GILL FRILLS: three fans one over the other behind each cheek.
        for k, (mesh, reach, lift) in enumerate(((coral, 2.95, .38), (peach, 2.1, .12), (coral, 1.35, -.12))):
            at = bent((.62 * s, 6.05, hz + .3 + lift), (s, .28, .42), (-.35 * s, .15, 1), lambda x, y: -.1 * x * x + .06 * y * y)
            turn = [18, 50, 78, 104, 134, 162] if k == 0 else [24, 58, 90, 122, 156] if k == 1 else [26, 68, 112, 154]
            if s < 0:
                turn = [180 - a for a in turn[::-1]]
            frond(mesh, plum, shine if k == 0 else None, at, turn, [reach * f for f in ((.72, .95, 1.05, 1.0, .8) if k == 0 else (.8, 1., 1., .8)[:len(turn) - 1])], start=.2, forks=k == 0)
    # CROWN: branching coral, tallest in the middle.
    def branch(root, tip, bend, w, kids):
        """A knobbly stem that forks; every end glows."""
        root, tip, bend = v(*root), v(*tip), v(*bend)
        pts = [root, root + (tip - root) * .33 + bend * .7, root + (tip - root) * .68 + bend, tip]
        tube(peach, [pts[0], pts[1], pts[1] * .4 + pts[2] * .6, pts[2], pts[3]], [w * 1.1, w * .78, w * .86, w * .56, w * .34], twist=.3)
        crystal(shine, tip - (tip - pts[2]) * .12, tip + unit(tip - pts[2]) * .5, w * 1.05)
        for at, to in kids:
            a = pts[1] + (pts[3] - pts[1]) * at; b = a + v(*to); m = a * .5 + b * .5 + v(to[0] * .15, -.06, 0)
            tube(peach, [a, m, b], [w * .55, w * .5, w * .28], twist=.3)
            crystal(shine, b - (b - m) * .15, b + unit(b - m) * .38, w * .85)
    branch((0, 7.2, -1.9), (0, 9.6, -1.7), (0, 0, -.18), .36, ((.05, (.5, .7, -.1)), (.35, (-.42, .6, -.1))))
    for s in (-1, 1):
        branch((.5 * s, 7.1, -1.65), (1.55 * s, 9.05, -1.4), (.2 * s, -.12, -.1), .34, ((.0, (.75 * s, .5, 0)), (.45, (-.2 * s, .75, -.1))))
        branch((.85 * s, 6.9, -1.35), (2.65 * s, 8.0, -.8), (.12 * s, -.22, .05), .28, ((.2, (.05 * s, .75, 0)),))
    # MANE: fans standing down the back of the neck, overlapping like roof tiles.
    fins, trim, light = parts("Fins", ROSE), parts("Trim", PLUM), parts("BodyGlow", GLOW, "Neon")
    finlow = fins
    at = bent((0, 6.6, hz + .75), (0, .45, 1), (1, 0, 0))
    frond(coral, plum, shine, at, [30, 76, 122, 168], [1.7, 2.1, 1.7], start=.1)
    for k, (t, reach) in enumerate(((3.35, 1.7), (2.75, 2.0), (2.1, 2.2), (1.4, 2.3), (.75, 2.1))):
        c, way = curve(path, t), unit(curve(path, t + .1) - curve(path, t - .1))
        back = unit(np.cross(way, v(1, 0, 0))); back = back if back[2] > 0 else -back
        at = bent(c + back * .3, unit(back + way * .35), (1, 0, 0), lambda x, y, k=k: .16 * (-1) ** k)
        frond(fins if k % 2 else finlow, trim, light, at, [28, 72, 116, 160], [reach * f for f in (.86, 1.04, .84)], start=.1)
    for z, reach in ((.0, 1.7), (.95, 1.5), (1.8, 1.1)):
        at = bent((0, 2.9, z), (0, 1, .7), (1, 0, 0), lambda x, y, z=z: .12 if z == .95 else -.1)
        frond(fins if z == .95 else finlow, trim, light, at, [40, 72, 104, 138], [reach, reach * 1.08, reach * .85], start=.1)

    # PADDLES: three layers of coral fans on each, the lowest widest.
    def paddle(name, pivot, along, normal, size, big):
        limb, deep, mid, edge, hot = (Mesh(name + e, c, m, pivot=pivot) for e, c, m in (("", TEAL, "Stud"), ("Low", CORAL if big else ROSE, "Stud"), ("Mid", ROSE, "Stud"), ("Claw", PLUM, "Stud"), ("Glow", GLOW, "Neon")))
        mid = mid if big else deep
        d = unit(along)
        tube(limb, [pivot - d * .7, pivot + d * .1, pivot + d * .9 * size, pivot + d * 1.55 * size], [(.5, .55), (.62, .56), (.5, .42), .2], BAR, up=v(*normal))
        n = unit(v(*normal) - d * np.dot(d, v(*normal)))
        for y, w in ((-.1, .95), (.45, .85), (.95, .7)):
            for f in (-1, 1):
                scale(limb, pivot + d * y * size + n * .42 * f, n * f, d, .9 * size, w * size, .2, .2)
        for mesh, reach, lift, turn, rays, lit in ((deep, 3.75, -.16, [16, 38, 60, 82, 104, 127, 150], (.62, .86, 1.0, 1.02, .9, .66), big),
                                                   (mid, 2.75, .08, [22, 46, 72, 98, 124, 148], (.7, .95, 1.03, .95, .7), False), (deep, 1.85, .3, [28, 68, 110, 150], (.84, 1.05, .82), False))[:3 if big else 2]:
            at = bent(pivot + d * .25, along, normal, lambda x, y, lift=lift: lift - .035 * y * y - .05 * x * x)
            frond(mesh, edge, hot if lit else None, at, turn, [reach * size * r for r in rays], start=.16, forks=lit, wide=.17)
        for m in (limb, deep, mid, edge, hot) if big else (limb, deep, edge):
            parts.pair(m)
    paddle("WingR", v(1.35, 2.45, -.75), v(1, .2, .22), v(.12, .7, -.72), 1.36, True)
    paddle("EarR", v(1.0, 2.2, 1.45), v(1, -.02, .75), v(.1, .8, -.5), .92, False)

    # TAIL: tapering, with a great fluke of fans raised at the end.
    pivot = v(0, 2.35, 2.0)
    tail, tdeep, tedge, tglow = (parts("Tail" + e, c, m, pivot=pivot) for e, c, m in (("", TEAL, "Stud"), ("Low", CORAL, "Stud"), ("Claw", PLUM, "Stud"), ("Glow", GLOW, "Neon")))
    tp = [v(0, 2.35, 1.7), v(0, 2.1, 2.9), v(0, 2.05, 3.9), v(0, 2.7, 4.7), v(0, 3.5, 4.8)]
    pts = [curve(tp, t) for t in np.linspace(0, 4, 9)]
    tube(tail, pts, [.82, .74, .64, .55, .48, .42, .37, .33, .28], BAR, up=v(1, 0, 0))
    stem = Mesh("", 0); stem.tris = list(tail.tris)
    for k in range(1, 7):
        way = unit(pts[k + 1] - pts[k - 1]); up = unit(np.cross(way, v(1, 0, 0)))
        for s in (-1, 1):
            for m in (.25, -.55):
                o = unit(v(s, 0, 0) + up * m); q = hit([stem], pts[k] + o * 2.5, -o)
                if q is not None:
                    scale(tail, q, o, way, .85 - .06 * k, .68 - .05 * k, .16, .24)
    end = pts[-1]
    for mesh, reach, lift, turn, rays, lit in ((tdeep, 3.1, .12, [-8, 22, 50, 77, 103, 130, 158, 188], (.7, .9, 1., 1.08, 1., .9, .7), True), (tdeep, 2.05, -.14, [6, 40, 73, 107, 140, 174], (.8, 1., 1.05, 1., .8), False)):
        at = bent(end - v(0, .35, 0), (0, 1, .25), (0, -.25, 1), lambda x, y, lift=lift: lift - .06 * (x * x + y * y))
        frond(mesh, tedge, tglow if lit else None, at, turn, [reach * r for r in rays], start=.12, forks=lit)
    # The eye sockets share the snout's colour: one draw call less.
    socket = next(m for m in parts if m.name == "EyeRim")
    foam.tris += socket.tris
    parts.remove(socket)
    for m in parts:
        if m.on_head:
            m.tris = [t + v(0, LIFT, 0) for t in m.tris]
    fit(parts, 7.75 / (max(t[:, 1].max() for m in parts for t in m.tris) - min(t[:, 1].min() for m in parts for t in m.tris)))
    return drop(parts)
