"""Eggsistential Dread: something ancient peeking out of a cracked egg with one enormous curious eye.

python tools/models/pet_kit.py eggsistential_dread
"""
import numpy as np

from pet_clover_fox import curve
from pet_kit import INK, WHITE, Parts, crack, drop, finer, jag, radial, ring, v
from pet_magma_dragon import scale, surface, unit
from sculpt import Mesh

NAME = "Eggsistential Dread"
GIANT = True
SIZE, SHIFT, HEAD = .765, -.6, 1.06

ABYSS, VOID, GLOOM, LILAC = (48, 26, 84), (76, 42, 130), (118, 70, 190), (196, 158, 244)
SHELL, SHELL_LOW, GLOW = (250, 240, 226), (204, 178, 178), (255, 44, 128)
IRIS, IRIS_LIGHT = (222, 24, 112), (255, 128, 176)


def tentacle(skin, pads, path, wide, under, count=0, tip=None, steps=12, sides=7, rows=.42):
    """A tapering arm with a flat pale underside. `under` is the way its suckers look."""
    last, rings, spots = len(path) - 1, [], []
    for k, t in enumerate(np.linspace(0, last, steps)):
        p = curve(path, t)
        way = unit(curve(path, min(t + .05, last)) - curve(path, max(t - .05, 0)))
        ref = np.asarray(under(t / last) if callable(under) else under, float)
        low = unit(ref - way * np.dot(ref, way)); side = np.cross(way, low)
        r = wide * (1 - .8 * (t / last) ** 1.15) * (1.07 if k % 2 else .94)
        rings.append([p + (side * np.sin(a) * 1.02 + low * np.cos(a) * (.78 if np.cos(a) > 0 else 1.)) * r for a in (np.arange(sides) + .5) * 2 * np.pi / sides])
        spots.append((p, way, low, side, r))
    skin.skin(rings)
    for k in range(count):
        t = 1.6 + (steps - 3.2) * k / count
        i = int(t); f = t - i
        p, way, low, side, r = [a * (1 - f) + b * f for a, b in zip(spots[i], spots[i + 1])]
        way, low, side = unit(way), unit(low), unit(side)
        for s in (-1, 1):
            c = p + low * r * .55 + side * s * r * rows
            loop = lambda h, q: [c + low * h * r + (way * np.cos(a) + side * np.sin(a)) * q * r for a in np.arange(5) * 2 * np.pi / 5 + k]
            pads.skin([loop(0, .4), loop(.3, .36), loop(.18, .14)])
    if tip is not None:
        p, way, low, side, r = spots[-2]
        e = spots[-1][0]
        loop = lambda c, q: [c + (low * np.cos(a) + side * np.sin(a)) * q for a in np.arange(5) * 2 * np.pi / 5]
        d = unit(e - p)
        tip.skin([loop(e - d * .16, wide * .16), loop(e + d * .1, wide * .42), loop(e + d * wide * .8, wide * .3), [e + d * wide * 1.7] * 5])
    return spots


def pupil_shape(n, x, y, start=0.):
    return [(np.sin(a) * x * (1.03 if i % 2 else .98), np.cos(a) * y) for i, a in enumerate(start - np.arange(n) * 2 * np.pi / n)]


def small_eye(white, ink, at, out, size, up=v(0, 1, 0)):
    """A little lidless eye: neon with a slit."""
    N = unit(out); X = unit(np.cross(up, N)); Y = np.cross(N, X)
    f = (at, X, Y, N)
    ink.plate(f, pupil_shape(8, size * 1.25, size * 1.0), -.3, .05, .92)
    white.plate(f, pupil_shape(8, size * .98, size * .74), 0, .1, .9)
    ink.plate(f, [(0, size * .62), (-size * .24, 0), (0, -size * .62), (size * .24, 0)], .04, .14, .9)


def build():
    parts = Parts()
    cuts = (.36, .6, .5, .66, .42, .55, .36, .6, .45, .58)
    grow = lambda *a, **k: finer(ring(*a, **k), at=cuts)

    # BODY: a bulk of shadow sitting in the lower half of its egg.
    body = parts("Body", VOID)
    body.loft([ring(1.05, .9, .9, .9), ring(1.5, 1.45, 1.4, 1.4), ring(2.3, 1.86, 1.78, 1.8), ring(3.0, 1.8, 1.72, 1.76), ring(3.5, 1.3, 1.2, 1.3)])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    shell, spark = parts("Shell", SHELL), parts("BodyGlow", GLOW, "Neon")
    front = lambda p: abs(np.degrees(np.arctan2(p[0], -p[2])))
    teeth = [.5, -.26, .28, -.32, .62, -.2, .34, -.3, .56, -.24]
    rim = grow(2.95, 2.22, 2.12, 2.12)
    # The front has broken away, so the belly shows.
    ups = [teeth[i % 10] - (.95 if front(p) < 12 else 1.0 if front(p) < 28 else .1 if front(p) < 45 else 0) for i, p in enumerate(rim)]
    shell.loft([grow(1.12, .95, .92, .92), grow(1.55, 1.72, 1.64, 1.64, lift=[.04, -.06, .06, -.04, .05]), grow(2.2, 2.14, 2.04, 2.04), jag(rim, ups),
                jag(grow(2.92, 1.94, 1.84, 1.84), ups, .9), grow(1.6, 1.5, 1.44, 1.44)])
    cup = [Mesh("", 0)]; cup[0].tris = list(shell.tris)
    for points, w in (([(64, 2.7), (56, 2.45), (66, 2.2), (55, 1.95), (62, 1.7)], .2), ([(66, 2.2), (80, 2.3), (88, 2.1)], .13),
                      ([(-70, 2.6), (-80, 2.35), (-68, 2.1), (-78, 1.8)], .2), ([(140, 2.7), (152, 2.45), (140, 2.15), (154, 1.85), (146, 1.6)], .22),
                      ([(152, 2.45), (168, 2.4), (178, 2.2)], .14), ([(-138, 2.55), (-126, 2.3), (-140, 2.05), (-130, 1.8)], .2)):
        crack(spark, cup, points, w)
    # BELLY: lilac plates in the gap, hem over hem.
    belly, under = parts("Belly", LILAC), parts("BellyLow", GLOOM)
    for row, (y, angles) in enumerate(((1.75, (-13, 13)), (2.1, (-24, 24, 0)), (2.45, (-13, 13)), (2.75, (-26, 26, 0)))):
        for a in angles:
            out = radial(a)
            scale(belly if row % 2 == 0 else under, surface(trunk, v(0, y, 0), out), out, v(0, -1, 0), .62, .9, .2, .3, blunt=.9, point=.7)
    # Two shy feelers hold on to the edge of the shell.
    for s in (-1, 1):
        for x, z, drop_, w in ((1.36, -1.85, .85, .3), (1.92, -1.3, .7, .25)):
            d = unit(v(x * s, 0, z))
            top = d * 2.15 + v(0, 3.05 if x < 1.5 else 3.3, 0)
            path = [d * 1.2 + v(0, 2.7, 0), top - d * .35 + v(0, .12, 0), top + d * .2, top + d * .32 - v(0, drop_, 0), top + d * .62 - v(0, drop_ + .1, 0)]
            tentacle(body, None, path, w, lambda t, d=d: -d if t > .5 else v(0, -1, 0), 0, spark, 9, 6)

    # HEAD: the shadow in the gap of the egg.
    head = parts("Head", ABYSS, on_head=True)
    head.loft([ring(2.7, 1.3, 1.2, 1.3), ring(3.2, 1.8, 1.7, 1.76), ring(4.1, 1.94, 1.82, 1.86, lift=[0, -.12, .12, -.12, .1]),
               ring(5.0, 1.8, 1.72, 1.76, lift=[0, .1, -.1, .12, -.1]), ring(5.8, 1.2, 1.15, 1.2)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    # THE EYE
    N = unit(v(0, .06, -1)); Xe = v(-1, 0, 0); Y = np.cross(N, Xe); Y = Y if Y[1] > 0 else -Y
    X = v(1, 0, 0)
    big = 1.14
    eye = (v(0, 4.08, -1.86), X * big, Y * big, N)
    lid, ink = parts("EyeRim", GLOOM, on_head=True), parts("Eyes", INK, "Gloss", on_head=True)
    iris, light, glint = parts("Iris", IRIS, "Gloss", on_head=True), parts("IrisGlow", IRIS_LIGHT, "Gloss", on_head=True), parts("Glint", WHITE, "Gloss", on_head=True)
    fire = parts("HeadGlow", GLOW, "Neon", on_head=True)
    move = lambda pts, dx, dy: [(x + dx, y + dy) for x, y in pts]
    lid.plate(eye, pupil_shape(12, 1.5, 1.36), -.6, .1, .93)
    ink.plate(eye, pupil_shape(12, 1.3, 1.18), 0, .17, .93)
    iris.plate(eye, pupil_shape(12, 1.06, .96), .1, .2, .95)
    crescent = [(np.sin(a) * .98, np.cos(a) * .88) for a in np.radians([112, 135, 158, 180, 202, 225, 248])]
    light.plate(eye, crescent + [(-.5, -.12), (0, -.2), (.5, -.12)], .14, .225, .95)
    # Rays in the iris and a pupil like a keyhole into the dark.
    ink.plate(eye, [(0, .8), (-.36, .56), (-.52, .1), (-.36, -.36), (0, -.72), (.36, -.36), (.52, .1), (.36, .56)], .15, .26, .95)
    fire.plate(eye, [(0, -.12), (-.1, -.3), (0, -.56), (.1, -.3)], .2, .29, .9)
    glint.plate(eye, move([(-.3, -.1), (-.24, .2), (-.02, .32), (.22, .2), (.26, -.06), (.02, -.24)], -.42, .46), .15, .32, .85)
    glint.plate(eye, move([(-.13, -.04), (-.08, .12), (.1, .13), (.14, -.04), (.02, -.14)], .52, -.34), .15, .3, .85)
    # LESSER EYES peer out all round.
    for a, y, size in ((66, 4.5, .3), (78, 3.85, .24), (-66, 4.5, .3), (-80, 3.9, .24), (148, 4.45, .34), (180, 3.95, .3), (-150, 4.35, .36), (112, 4.3, .26), (-114, 4.0, .28)):
        out = radial(a) + v(0, .05, 0)
        small_eye(fire, ink, surface(skull, v(0, y, 0), out) + unit(out) * .03, out, size)
    # SMOKE: ragged wisps rising round the sides and back.
    wisp = parts("Wisps", VOID, on_head=True)
    for a, y, l in ((52, 3.3, .9), (96, 3.4, 1.), (128, 3.4, 1.), (163, 3.3, .95), (197, 3.3, .95), (232, 3.4, 1.), (264, 3.4, 1.), (308, 3.3, .9)):
        out = radial(a)
        scale(wisp, surface(skull, v(0, y, 0), out), out, v(0, 1, 0), l * .8, .8, .2, .2, point=.7)

    # CAP: the upper half, lifted like a lid, its broken edge a row of teeth.
    cap, cry = parts("ShellCap", SHELL, on_head=True), parts("ShellCapLow", SHELL_LOW, on_head=True)
    edge = grow(5.05, 2.2, 2.12, 2.1, tilt=-.2)
    fangs = [.2, -.42, .12, -.6, .16, -.36, .2, -.66, .1, -.46]
    downs = [fangs[i % 10] + (.12 if front(p) < 30 else 0) for i, p in enumerate(edge)]
    cap.loft([grow(4.9, 1.4, 1.34, 1.34, tilt=-.2), jag(grow(5.05, 1.92, 1.84, 1.82, tilt=-.2), downs, .85), jag(edge, downs),
              grow(5.75, 2.0, 1.92, 1.9, tilt=-.18, lift=[.06, -.08, .08, -.06, .08]), grow(6.5, 1.45, 1.36, 1.36, tilt=-.12, lift=[-.06, .08, -.08, .08, -.06]), grow(7.0, .66, .6, .6)])
    dome = [Mesh("", 0)]; dome[0].tris = list(cap.tris)
    for points, w in (([(20, 6.7), (12, 6.45), (24, 6.2), (13, 5.95), (22, 5.7)], .2), ([(24, 6.2), (40, 6.15), (48, 5.95)], .14), ([(-32, 6.6), (-42, 6.35), (-30, 6.1), (-44, 5.8)], .18),
                      ([(100, 6.5), (90, 6.2), (103, 5.9), (92, 5.6)], .2), ([(-96, 6.6), (-108, 6.3), (-96, 6.0), (-106, 5.7)], .18),
                      ([(172, 6.6), (184, 6.3), (170, 6.0), (186, 5.65), (176, 5.35)], .24), ([(184, 6.3), (204, 6.2), (212, 6.0)], .14)):
        crack(fire, dome, points, w)

    # HORNS and a flame of shadow break through the top.
    def curl(points, widths, face, mesh):
        mesh.horn([v(*p) for p in points], widths, max(widths) * .42, face)
    dark = parts("Horns", ABYSS, on_head=True)
    for s in (-1, 1):
        tentacle(dark, cry, [(.8 * s, 6.1, -.2), (1.3 * s, 7.1, -.25), (2.05 * s, 7.75, -.2), (2.45 * s, 8.4, -.1), (2.1 * s, 9.1, -.1)], .5, v(0, 0, -1), 0, fire, 10, 6)
        for x, y, z, w in ((1.0, 6.45, -.62, .5), (1.28, 6.3, -.1, .5), (.95, 6.4, .4, .5)):
            d = unit(v(x * s, .6, z))
            scale(cry, v(x * s, y, z), d, v(.35 * s, 1, z * .3), .75, w, .18, .5)
    for x, z, tall, lean, w in ((0, -.4, 1.75, .12, .8), (.5, -.1, 1.25, .5, .62), (-.5, -.1, 1.45, -.45, .62), (.1, .5, 2.0, -.2, .8), (.55, .5, 1.5, .55, .6), (-.5, .55, 1.4, -.6, .6)):
        o = v(x, 6.6, z)
        curl([o, o + v(lean * .2, tall * .45, .02), o + v(lean, tall * .85, .2), o + v(lean * .5, tall * 1.25, .5)], [w * .8, w, w * .6, 0], v(0, .2, -1), dark)
    # ARMS: three great feelers a side, webbed with shadow, the highest nursing an egg of its own.
    pivot = v(1.0, 2.8, 1.0)
    arm, web, cups, tips, egg = (Mesh("WingR" + n, c, m, pivot=pivot) for n, c, m in (("", VOID, "Stud"), ("Low", ABYSS, "Stud"), ("Belly", LILAC, "Stud"), ("Glow", GLOW, "Neon"), ("Claw", SHELL, "Stud")))
    high = [(.7, 2.9, .9), (2.2, 3.5, 1.9), (3.8, 4.8, 2.2), (4.7, 6.2, 1.9), (4.6, 7.4, 1.6)]
    middle = [(.8, 2.6, .9), (2.6, 2.8, 1.8), (4.4, 3.8, 1.9), (5.6, 5.1, 1.6), (6.1, 6.4, 1.3), (5.6, 7.2, 1.1), (5.0, 6.8, 1.0)]
    lower = [(.8, 2.3, .9), (2.7, 2.0, 1.6), (4.6, 2.0, 1.6), (6.1, 2.8, 1.3), (6.9, 3.9, 1.0), (6.6, 4.8, .8), (6.0, 4.6, .8)]
    high, middle, lower = [[(x * .86 + .1, y, z) for x, y, z in path] for path in (high, middle, lower)]
    face = v(-.25, 0, -1)
    tentacle(arm, cups, high, .56, face, 7, None, 13)
    tentacle(arm, cups, middle, .56, face, 9, tips, 16)
    tentacle(arm, cups, lower, .54, face, 9, tips, 16)
    for one, two, far, far2 in ((high, middle, 3.1, 3.6), (middle, lower, 3.7, 3.4)):
        rows = []
        for k in range(8):
            t = k / 7
            a, b = curve(one, .25 + (far - .25) * t), curve(two, .25 + (far2 - .25) * t)
            m = (a + b) / 2
            if k == 7:  # the hem hangs in points between the arms
                m = m * .45 + (curve(one, far * .7) + curve(two, far2 * .7)) / 2 * .55
            m = m + v(0, 0, .22 * np.sin(np.pi * t))
            n = unit(face)
            rows.append([a + n * .05, m + n * .07, b + n * .05, b - n * .05, m - n * .07, a - n * .05])
        web.skin(rows)
    # The little egg.
    o = v(*high[-1]) + v(0, .3, 0)
    loop = lambda y, q: [o + v(np.cos(-k * np.pi / 5) * q, y, np.sin(-k * np.pi / 5) * q) for k in range(10)]
    bite = [.16, -.12] * 5
    egg.loft([loop(-.5, .24), loop(-.28, .5), jag(loop(.0, .62), bite), jag(loop(-.02, .5), bite), loop(-.25, .36)])
    egg.loft([loop(.42, .36), jag(loop(.52, .48), bite), jag(loop(.54, .6), bite), loop(.9, .42), loop(1.12, .16)])
    web.loft([loop(-.3, .34), loop(.05, .46), loop(.45, .46), loop(.8, .24)])
    small_eye(tips, web, o + v(-.08, .24, -.46), v(-.2, .05, -1), .36)
    small_eye(tips, web, o + v(.08, .24, .46), v(.2, .05, 1), .3)
    for m in (arm, web, cups, tips, egg):
        parts.pair(m)

    # FEET: it walks on its own feelers, tips curled up.
    pivot = v(.8, 1.5, 0)
    foot, soles, toe = (Mesh("FootR" + n, c, m, pivot=pivot) for n, c, m in (("", GLOOM, "Stud"), ("Belly", LILAC, "Stud"), ("Glow", GLOW, "Neon")))
    for path, w in (([(.6, 1.7, -.6), (1.2, 1.1, -1.4), (1.7, .42, -2.3), (2.5, .3, -3.1), (3.2, .7, -3.1), (3.0, 1.15, -2.7)], .56),
                    ([(.8, 1.7, .1), (2.1, 1.2, -.1), (3.1, .42, -.3), (4.1, .3, -.7), (4.7, .75, -1.0), (4.4, 1.2, -.8)], .54),
                    ([(.6, 1.7, .6), (1.6, 1.1, 1.5), (2.5, .42, 2.2), (3.4, .3, 2.7), (4.0, .7, 2.6), (3.8, 1.1, 2.2)], .54)):
        path = [(x if x < 1 else 1 + (x - 1) * .85, y, z * .85) for x, y, z in path]
        tentacle(foot, soles, path, w, lambda t: v(0, -1, 0) if t < .6 else v(.6, .2, 0), 0, toe, 13)
        # Suckers show along the outside, where they can be seen.
        way = unit(v(*path[3]) - v(*path[1])); out = unit(np.cross(way, v(0, 1, 0)))
        for t in (1.3, 1.8, 2.3, 2.8):
            c = curve(path, t); r = w * (1 - .8 * (t / 5) ** 1.15)
            for s in (-1, 1):
                n = unit(out * s + v(0, .1, 0)); side = unit(np.cross(n, v(0, 1, 0))); up = np.cross(side, n)
                ringed = lambda h, q: [c + n * r * h + (side * np.cos(a) + up * np.sin(a)) * q * r for a in np.arange(5) * 2 * np.pi / 5]
                soles.skin([ringed(.7, .42), ringed(1.14, .36), ringed(1.02, .14)])
    for m in (foot, soles, toe):
        parts.pair(m)

    # TAIL: the thickest feeler, plated with shell, curling over at the end.
    pivot = v(0, 1.9, 1.2)
    tail, tailpads, tailglow, plates = (parts("Tail" + n, c, m, pivot=pivot) for n, c, m in (("", VOID, "Stud"), ("Belly", LILAC, "Stud"), ("Glow", GLOW, "Neon"), ("Claw", SHELL, "Stud")))
    path = [(0, 2.0, .9), (0, 1.35, 2.6), (.15, .75, 3.9), (.35, 1.0, 5.2), (.3, 2.2, 6.1), (0, 3.5, 5.9), (-.25, 3.9, 5.0), (-.3, 3.3, 4.6)]
    tentacle(tail, tailpads, path, .82, lambda t: v(0, -.6, 1) if t > .4 else v(0, -1, 0), 0, tailglow, 18, 8)
    stem = [Mesh("", 0)]; stem[0].tris = list(tail.tris)
    for k, t in enumerate((1.0, 1.6, 2.2, 2.8, 3.4)):
        p, q = curve(path, t), curve(path, t + .1)
        way = unit(q - p); up = unit(np.cross(way, v(1, 0, 0))); up = up if np.dot(up, v(0, 1, -.6)) > 0 else -up
        scale(plates, surface(stem, p, up), up, way, 1.05 - k * .08, 1.05 - k * .1, .22, .34, glow=tailglow, point=.8)
    for k, t in enumerate((3.4, 3.9, 4.4, 4.9, 5.4)):
        p = curve(path, t); way = unit(curve(path, t + .1) - p)
        out = unit(np.cross(v(1, 0, 0), way)); out = out if np.dot(out, v(0, -.3, 1)) > 0 else -out
        at = surface(stem, p, out); r = .34 - k * .035
        for s in (-1, 1):
            c = at + v(.8 * r * s, 0, 0)
            ringed = lambda h, q: [c + out * h + (v(1, 0, 0) * np.cos(a) + way * np.sin(a)) * q * r for a in np.arange(5) * 2 * np.pi / 5]
            tailpads.skin([ringed(-.16, .8), ringed(.1, .7), ringed(.04, .28)])

    for m in parts:
        m.tris = [((t - v(0, 3, 0)) * HEAD + v(0, 3, 0) + v(0, 0, SHIFT) if m.on_head else t + v(0, 0, SHIFT)) * SIZE for t in m.tris]
        if m.pivot is not None:
            m.pivot = (m.pivot + v(0, 0, SHIFT)) * SIZE
    return drop(parts)
