"""The Zeroth Hatchling: what came out of the very first egg. Six white wings, a sun
halo, a moon on its brow, and it still sits in the night sky it hatched from.

python tools/models/pet_kit.py the_zeroth_hatchling
"""
import numpy as np

from pet_clover_fox import bib
from pet_kit import Parts, drop, eyes, feather, hit, radial, ring
from pet_stormfeather_phoenix import plume
from sculpt import Mesh, v

NAME = "The Zeroth Hatchling"
GIANT = True
SCALE, HEAD = .83, 1.13
WHITE, PEARL, ICE, LILAC = (252, 252, 255), (212, 218, 250), (176, 212, 255), (140, 140, 236)
GOLD = (255, 206, 74)
NIGHT, DUSK, GLOW, SUN = (44, 30, 112), (84, 56, 178), (178, 120, 255), (255, 236, 130)


def unit(a):
    a = np.asarray(a, float)
    return a / np.linalg.norm(a)


def hoop(mesh, sections):
    """A closed tube that bites its own tail: equal sections, one after the other."""
    n, m, tris = len(sections[0]), len(sections), []
    for i in range(m):
        a, b = sections[i], sections[(i + 1) % m]
        for k in range(n):
            j = (k + 1) % n
            tris += [(a[k], a[j], b[j]), (a[k], b[j], b[k])]
    volume = sum(np.dot(a, np.cross(b, c)) for a, b, c in tris)
    for a, b, c in tris:
        mesh.tri(a, b, c) if volume > 0 else mesh.tri(a, c, b)


def star(mesh, o, X, Y, N, size, low, high, slim=.26, turn=0.):
    """A four-pointed star, taller than wide, raised to a point in the middle."""
    pts = []
    for k in range(8):
        a, r = turn + k * np.pi / 4, (1. if k % 4 == 2 else .74) if k % 2 == 0 else slim
        pts.append((np.cos(a) * r * size, np.sin(a) * r * size))
    mesh.plate((o, X, Y, N), pts, low, high, .8, .04)


def build():
    parts = Parts()
    down = v(0, -1, 0)

    # BODY: upright and deep-chested, narrow at the neck.
    low, body, belly = parts("BodyLow", LILAC), parts("Body", PEARL), parts("Belly", ICE)
    body.loft([ring(.95, .6, .5, .6, .05), ring(1.4, 1.2, 1.05, 1.15, .05, lift=[.05, -.08, .06, -.04, .08]),
               ring(2.2, 1.46, 1.3, 1.3, 0, lift=[-.06, .1, -.08, .1, -.06]), ring(3.0, 1.3, 1.2, 1.1, -.05, lift=[.08, -.06, .1, -.08, .06]),
               ring(3.6, .92, .85, .85, -.08), ring(4.1, .7, .64, .7, -.1)])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    for t, h, span, n, out in ((1.95, 1.0, 50, 4, .2), (2.5, 1.5, 58, 5, .28), (2.98, 2.05, 54, 4, .34), (3.42, 2.6, 50, 3, .4)):
        bib(belly, trunk, v(0, 0, 0), t, h, span, n, .26, out)
    for a in (112, 146, 180, 214, 248):
        feather(low, trunk, a, 2.9, down, 1.1, .85, .2, lift=.42)
    for a in (98, 129, 163, 197, 231, 262):
        feather(body, trunk, a, 3.5, down, 1.15, .8, .2, lift=.42)

    # HEAD: a broad calm face, wide at the cheeks.
    head = parts("Head", WHITE, on_head=True)
    head.loft([ring(3.6, .8, .7, .7, -.1), ring(3.95, 1.5, 1.24, 1.2, -.1, lift=[-.06, -.12, .14, -.04, -.1]),
               ring(4.55, 1.86, 1.42, 1.4, -.1, lift=[.02, -.14, .1, -.14, .12]), ring(5.25, 1.62, 1.4, 1.38, -.08, lift=[.06, .12, -.1, .14, -.1]),
               ring(5.85, 1.1, .96, 1.05, 0), ring(6.1, .55, .5, .6, .05)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    eyes(parts, skull, (.84, 4.66, -1.25), 23, size=1.36, rim=GOLD, iris=(112, 62, 224), light=(255, 190, 240))
    gold = parts("HeadGold", GOLD, on_head=True)
    pearl, lilac = parts("Mane", PEARL, on_head=True), parts("ManeLow", LILAC, on_head=True)
    # Heavy, gentle lids and an old one's long brows.
    for s in (-1, 1):
        pearl.horn([v(.26 * s, 5.3, -1.62), v(.86 * s, 5.48, -1.72), v(1.5 * s, 5.44, -1.4), v(2.0 * s, 5.2, -.9)], [.28, .44, .4, .12], .24, v(.4 * s, .25, -1))
        gold.horn([v(.22 * s, 5.36, -1.4), v(.95 * s, 5.72, -1.5), v(1.9 * s, 5.86, -1.05), v(2.7 * s, 5.68, -.5), v(3.3 * s, 6.1, .0)], [.2, .34, .34, .26, 0], .2, v(.4 * s, .3, -1))
        # Cheeks: long plumes swept out and down, lighter over darker.
        for a, y, dy, length, w, lift in ((80, 4.95, .1, 1.5, .62, .45), (78, 4.5, -.3, 1.75, .74, .5), (76, 4.12, -.75, 1.5, .7, .45)):
            feather(head, skull, a * s, y, radial((a + 50) * s) + v(0, dy, 0), length, w, .22, lift, blunt=.8)
        for a, y, dy, length, w, lift in ((104, 4.75, -.2, 1.8, .74, .5), (102, 4.25, -.7, 1.8, .74, .5)):
            feather(lilac, skull, a * s, y, radial((a + 40) * s) + v(0, dy, 0), length, w, .2, lift, blunt=.7)
    # Beard: the oldest chick of all.
    for x, tip, w in ((-.62, 3.0, .5), (.62, 3.0, .5), (-.3, 2.6, .52), (.3, 2.6, .52)):
        pearl.horn([v(x * .8, 4.05, -1.15), v(x, 3.55, -1.62), v(x * 1.05, tip, -1.72)], [w * .8, w, 0], .2, v(x * .3, 0, -1))
    head.horn([v(0, 4.05, -1.2), v(0, 3.4, -1.8), v(.05, 2.7, -1.95), v(0, 2.2, -1.7)], [.5, .62, .42, 0], .24, v(0, .1, -1))
    snout = lambda z, w, up, mid, bottom: [v(-w, mid, z), v(-w * .5, up, z), v(w * .5, up, z), v(w, mid, z), v(0, bottom, z)]
    gold.skin([snout(-1.2, .42, 4.72, 4.32, 4.2), snout(-1.75, .34, 4.56, 4.26, 4.16), [v(0, 3.92, -2.25)] * 5])
    gold.skin([snout(-1.2, .34, 4.26, 4.1, 3.9), snout(-1.65, .25, 4.2, 4.08, 3.88), [v(0, 3.86, -1.95)] * 5])
    # Back of the head: tiers down the nape.
    for a in (130, 163, 197, 230):
        feather(lilac, skull, a, 4.35, down, 1.3, .84, .2, .55)
    for a in (118, 149, 180, 211, 242):
        feather(pearl, skull, a, 4.95, down, 1.25, .8, .2, .5)
    for a in (133, 164, 196, 227):
        feather(head, skull, a, 5.55, down, 1.2, .74, .2, .5)

    # MOON: a crescent that grows out of the brow, with the first star between its points.
    spark = parts("HeadGlow", GLOW, "Neon", on_head=True)
    for s in (-1, 1):
        gold.horn([v(0, 5.75, -.95), v(.85 * s, 6.05, -.85), v(1.35 * s, 6.75, -.7), v(1.2 * s, 7.5, -.55), v(.72 * s, 8.1, -.45)], [.5, .62, .56, .4, 0], .28, v(.1 * s, .2, -1))
    gold.plate((v(0, 5.72, -1.32), v(1, 0, 0), unit(v(0, 1, .35)), unit(v(0, .35, -1))), [(-.36, .0), (-.2, .36), (0, .52), (.2, .36), (.36, .0), (.2, -.36), (0, -.6), (-.2, -.36)], -.35, .1, .85)
    spark.plate((v(0, 5.72, -1.36), v(1, 0, 0), unit(v(0, 1, .35)), unit(v(0, .35, -1))), [(-.2, .02), (0, .34), (.2, .02), (0, -.42)], -.2, .14, .7, .1)
    first = parts("Star", SUN, "Neon", on_head=True)
    star(first, v(0, 7.15, -.65), v(1, 0, 0), v(0, 1, 0), v(0, 0, -1), .62, 0, .2)
    star(first, v(0, 7.15, -.65), v(-1, 0, 0), v(0, 1, 0), v(0, 0, 1), .62, 0, .2)

    # HALO: a sun wheel behind the head: a gold ring, a ring of light and sixteen rays.
    centre = v(0, 5.15, 1.75)
    lean = unit(v(0, 1, .22)); N = np.cross(v(1, 0, 0), lean)
    P = lambda a, r, d=0.: centre + (v(1, 0, 0) * np.sin(a) + lean * np.cos(a)) * r + N * d
    turn = np.pi * 2 / 32
    hoop(gold, [[P(k * turn, 2.42, .0), P(k * turn, 2.58, .2), P(k * turn, 2.86 + .06 * (k % 2), .12), P(k * turn, 2.86 + .06 * (k % 2), -.12), P(k * turn, 2.58, -.2)] for k in range(32)])
    hoop(first, [[P(k * turn, 2.16, 0), P(k * turn, 2.28, .09), P(k * turn, 2.46, 0), P(k * turn, 2.28, -.09)] for k in range(32)])
    for k in range(16):
        a = (k + .5) * np.pi / 8
        if abs(np.degrees(a) - 180) < 40:
            continue  # the lowest rays would stand in the shell
        big = k % 2 == 0
        gold.horn([P(a, 2.7), P(a, 3.0), P(a, 3.75 if big else 3.35)], [.36, .46 if big else .34, 0], .14, N)
    for a in np.radians((-112, -67, -22, 22, 67, 112)):
        for s in (1, -1):
            spark.plate((P(a, 2.66, .16 * s), P(a, 1) - centre, np.cross(N, P(a, 1) - centre), N * s), [(-.26, 0), (-.13, .22), (.13, .22), (.26, 0), (.13, -.22), (-.13, -.22)], -.1, .12, .7, .06)

    # WINGS: three pairs like a seraph, one raised, one spread wide, one folded down.
    pivot = v(1.0, 3.1, .5)
    wing, mid, tip, gild, night, light = (Mesh("WingR" + n, c, m, pivot=pivot) for n, c, m in (("", WHITE, "Stud"), ("Mid", ICE, "Stud"), ("Low", LILAC, "Stud"), ("Tip", GOLD, "Stud"), ("Claw", NIGHT, "Stud"), ("Glow", GLOW, "Neon")))
    def fan(at, yaw, ends, width, tones=None):
        """One wing: blades from a short arm; ends are (outward, up), first to last."""
        long, middle, short = tones or (wing, mid, tip)
        t = np.radians(yaw)
        U, D = v(np.cos(t), 0, np.sin(t)), v(np.sin(t), 0, -np.cos(t))
        at = v(*at)
        Q = lambda p, d: at + U * p[0] + v(0, p[1], 0) + D * (d + .03 * p[0] ** 2)
        ends = [np.array(e, float) for e in ends]
        lead = unit(ends[0])
        roots = [lead * (1.5 - 1.5 * i / (len(ends) - 1)) for i in range(len(ends))]
        def lay(mesh, i, k, d, w, thick):
            a = roots[int(i)] * (1 - i % 1) + roots[min(int(i) + 1, len(ends) - 1)] * (i % 1)
            b = ends[int(i)] * (1 - i % 1) + ends[min(int(i) + 1, len(ends) - 1)] * (i % 1)
            b = a + (b - a) * k
            bow = np.array([-(b - a)[1], (b - a)[0]]) * -.09
            return plume(mesh, Q(a, d * .6), Q(b, d), w, thick, D, U * bow[0] + v(0, bow[1], 0))
        for i in range(len(ends)):
            at_blade = lay(long, i, 1., .05 * (-1) ** i, width, .17)
            for s in (1, -1) if tones else ():
                for k, size, high in ((.84, .2, .1), (.7, .32 - .1 * (i % 2), .16)):
                    star(light, at_blade(k), U * s, v(0, 1, 0), D * s, size, 0, high)
        for s in (1, -1):
            for i in range(len(ends) - 1):
                lay(middle, i + .5, .72, .24 * s, width * .86, .14)
            for i in range(len(ends) - 1):
                lay(short, i + .3, .48, .4 * s, width * .76, .14)
            for i in range(len(ends) - 1):
                lay(gild, i + .2, .27, .55 * s, width * .66, .14)
        # The arm: a gilded bone along the leading edge.
        arm = [Q(lead * k, 0) for k in (-.5, .5, 1.3, 2.1)]
        gild.horn(arm, [.7, .85, .7, 0], .62, D)
    fan((1.15, 3.5, .7), 30, ((2.5, 5.3), (3.6, 4.7), (4.5, 3.7), (4.8, 2.5)), 1.15, (night, tip, wing))
    fan((1.25, 2.9, .5), 14, ((5.3, 1.5), (5.7, .5), (5.3, -.4), (4.3, -1.0)), 1.08)
    fan((1.1, 2.3, .4), 34, ((4.1, -.9), (3.7, -1.6), (2.9, -2.0)), .95)
    for m in (wing, mid, tip, gild, night, light):
        parts.pair(m)

    # SHELL: the cradle of the first night: open in front, towering behind, gold on its broken edge.
    shell, rim, sky = parts("Shell", NIGHT), parts("ShellRim", GOLD), parts("ShellGlow", GLOW, "Neon")
    angles = [k * 15 + (3 if k % 2 else -2) for k in range(24)]
    tooth = (.3, -.25, .15, -.3, .42, -.15)
    def edge(k):
        a = min(abs(angles[k] % 360), 360 - abs(angles[k] % 360))
        return float(np.interp(a, (0, 40, 80, 120, 150, 180), (1.15, 1.5, 2.1, 2.5, 3.5, 4.0))) + tooth[k % 6] * (.6 if a < 60 else 1.1)
    wide = lambda y: float(np.interp(y, (.6, 1., 1.6, 2.4, 3.2, 4.2), (.85, 1.45, 1.95, 2.25, 2.3, 2.1)))
    S = lambda k, y, off=0.: radial(angles[k]) * (wide(y) + off) * v(1, 1, .95) + v(0, y, .1)
    hoop(shell, [[S(k, .6), S(k, .6 + (edge(k) - .6) * .3), S(k, .6 + (edge(k) - .6) * .66), S(k, edge(k)), S(k, edge(k) - .05, -.28), S(k, .6 + (edge(k) - .6) * .5, -.28), S(k, .62, -.3)] for k in range(24)])
    hoop(rim, [[S(k, edge(k) - .2, .07), S(k, edge(k) + .1, .07), S(k, edge(k) + .1, -.34), S(k, edge(k) - .2, -.34)] for k in range(24)])
    # Constellations on the outside, all the way round.
    def on(a, y):
        d = radial(a)
        return hit([shell], d * 9 + v(0, y, 0), -d), d
    signs = (((150, 3.1, .3), (168, 2.7, .2), (186, 3.3, .42), (205, 2.6, .24), (214, 3.0, .22)),
             ((112, 1.85, .28), (128, 1.45, .2), (146, 1.75, .3), (162, 1.3, .2)),
             ((248, 1.8, .3), (232, 1.4, .22), (216, 1.75, .26), (200, 1.35, .2)),
             ((60, .98, .2), (84, 1.1, .24)), ((-60, .98, .2), (-84, 1.1, .24)))
    for group in signs:
        spots = [on(a, y) for a, y, _ in group]
        for (p, d), (_, _, size) in zip(spots, group):
            star(sky, p, unit(np.cross(d, v(0, 1, 0))), v(0, 1, 0), d, size, -.12, .1)
        for (a, y, _), (b, w, _) in zip(group, group[1:]):
            pts = [on(a + (b - a) * t, y + (w - y) * t) for t in (0, .25, .5, .75, 1)]
            sky.horn([p + d * .0 for p, d in pts], [.05, .07, .07, .07, .05], .05, pts[2][1])

    # TAIL: three comets that rise behind the shell.
    pivot = v(0, 2.0, 1.6)
    tail, tailmid, tailglow = (parts("Tail" + n, c, m, pivot=pivot) for n, c, m in (("", WHITE, "Stud"), ("Mid", LILAC, "Stud"), ("Glow", GLOW, "Neon")))
    for a, reach, rise, size in ((0, 3.6, 3.3, 1.1), (34, 3.4, 2.3, 1.), (-34, 3.4, 2.3, 1.)):
        d = radial(180 - a)
        path = [v(0, 1.75, 1.3), v(0, 1.35, 1.3) + d * reach * .45, v(0, 1.75, 1.3) + d * reach * .85, v(0, 1.3 + rise * .55, 1.3) + d * reach * 1.1, v(0, 1.3 + rise, 1.3) + d * reach * .98]
        up = unit(v(0, 1, 0) - d * .7)
        tail.horn(path, [.6, .85, 1.0 * size, .8 * size, 0], .26, up)
        for s in (1, -1):
            side = np.cross(up, d) * s
            tailmid.horn([path[1], path[2] + side * .35 - up * .1, path[3] + side * .75 - up * .05, path[3] + side * .95 + v(0, .85, 0)], [.5, .7, .55, 0], .18, up)
        face = unit(v(0, .25, 0) - d); X = unit(np.cross(v(0, 1, 0), face))
        Y = np.cross(face, X)
        for s in (1, -1):
            star(tailglow, path[4] + v(0, .1, 0), X * s, Y, face * s, .68 * size, -.02, .14)

    # LEGS: feathered thighs and gold talons.
    pivot = v(.8, 1.3, -.1)
    foot, thigh = Mesh("FootR", GOLD, pivot=pivot), Mesh("FootRLow", PEARL, pivot=pivot)
    loop = lambda x, y, z, r: [v(x + np.cos(.3 + k * np.pi / 3) * r * (1.1 if k % 2 else .95), y, z - np.sin(.3 + k * np.pi / 3) * r * 1.1) for k in range(6)]
    thigh.loft([loop(.85, .55, -.15, .36), loop(.85, .95, -.12, .56), loop(.75, 1.5, -.05, .5)])
    for a in range(0, 360, 60):
        d = radial(a + 20)
        thigh.horn([v(.82, 1.15, -.1) + d * .42, v(.85, .8, -.12) + d * .62, v(.85, .3, -.12) + d * .52], [.4, .5, 0], .14, d)
    foot.loft([loop(.88, .1, -.12, .34), loop(.88, .75, -.12, .28)])
    def pad(p, w, high, way):
        r = v(-way[2], 0, way[0]) * w / 2
        return [p - r, p + r, p + r * .8 + v(0, high * .7, 0), p + v(0, high, 0), p - r * .8 + v(0, high * .7, 0)]
    for a, length, w in ((-32, 1.0, .4), (4, 1.2, .46), (40, 1.0, .4), (180, .7, .36)):
        d = radial(a); p = v(.88, 0, -.15)
        foot.skin([pad(p + d * .02, w * .9, .42, d), pad(p + d * length * .55, w, .46, d), pad(p + d * length * .85, w * .7, .32, d), pad(p + d * length, w * .4, .16, d)])
        foot.horn([p + d * length * .74 + v(0, .16, 0), p + d * (length + .14) + v(0, .26, 0), p + d * (length + .42) + v(0, .02, 0)], [.2, .24, 0], .13, v(0, 1, 0))
    for m in (foot, thigh):
        parts.pair(m)

    # The head grows round the neck; then all of it shrinks into the box every creature must fit.
    neck = v(0, 3.8, -.1)
    for m in parts:
        m.tris = [((t - neck) * HEAD + neck if m.on_head else t) * SCALE for t in m.tris]
        if m.pivot is not None:
            m.pivot = m.pivot * SCALE
    return drop(parts)
