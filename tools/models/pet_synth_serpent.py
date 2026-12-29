"""Synth Serpent: a coiled cobra whose hood is an equaliser.   python tools/models/pet_kit.py synth_serpent"""
import numpy as np

from pet_clover_fox import curve
from pet_kit import Parts, drop, eyes, hit, ring
from pet_magma_dragon import scale, surface, tube, unit
from sculpt import Mesh, v

NAME = "Synth Serpent"
GIANT = True
NIGHT, VIOLET, MAGENTA, HOT, PINK = (58, 26, 116), (124, 40, 186), (222, 52, 196), (255, 112, 214), (255, 206, 244)
CYAN, SUN, WHITE = (0, 236, 255), (255, 150, 70), (255, 250, 255)
SECTION = [(.34, 1.), (.84, .6), (1., -.06), (.84, -.62), (.4, -.92), (-.4, -.92), (-.84, -.62), (-1., -.06), (-.84, .6), (-.34, 1.)]

# The spine: once round on the ground, then up and forward. Each point: place, which way its back faces, thickness.
SPINE = [((2.1, 1.0, 2.0), (.2, 1, 0), .66), ((2.35, .92, .5), (.15, 1, 0), .88), ((1.35, .98, -1.35), (.1, 1, -.1), 1.0),
         ((-.75, 1.0, -1.6), (0, 1, -.1), 1.04), ((-2.15, 1.02, -.3), (-.1, 1, 0), 1.04), ((-1.75, 1.2, 1.3), (-.2, 1, .3), 1.02),
         ((-.5, 1.85, 1.75), (0, .7, 1), .98), ((.05, 2.8, 1.25), (0, .1, 1), .92), ((0, 3.7, .55), (0, .5, 1), .82), ((0, 4.6, 0), (0, .3, 1), .72)]
LINE, BACKS, SIZES = ([s[i] for s in SPINE] for i in range(3))


def frame(t, line=LINE, backs=BACKS, sizes=SIZES):
    """Middle, side, back, forward and thickness at a place on the spine."""
    end = len(line) - 1
    ahead = unit(curve(line, min(t + .05, end)) - curve(line, max(t - .05, 0)))
    i = min(int(t), end - 1)
    top = v(*backs[i]) * (1 - t + i) + v(*backs[i + 1]) * (t - i)
    side = unit(np.cross(top, ahead))
    return curve(line, t), side, np.cross(ahead, side), ahead, float(np.interp(t, range(end + 1), sizes))


def brick(mesh, at, x, y, n, wide, high, deep):
    """A lit segment: a bevelled bar with one corner cut."""
    mesh.plate((at, x, y, n), [(-wide / 2, -high / 2), (wide / 2, -high / 2), (wide / 2, high * .2), (wide * .32, high / 2), (-wide / 2, high / 2)], -deep, deep, .86)


def build():
    parts = Parts()

    # COIL
    body = parts("Body", MAGENTA)
    def coil(mesh, stops, line=LINE, backs=BACKS, sizes=SIZES):
        rings = []
        for k, t in enumerate(stops):
            c, s, u, _, r = frame(t, line, backs, sizes)
            rings.append([c + (s * x + u * y) * r * (1.04 if (i + k) % 2 else .96) for i, (x, y) in enumerate(SECTION)])
        mesh.skin(rings)
        return [mesh]
    coil(body, np.linspace(0, 9, 28))
    solid = [Mesh("", 0)]
    solid[0].tris = list(body.tris)
    def skin(t, degrees):
        c, s, u, f, r = frame(t)
        a = np.radians(degrees)
        out = s * np.sin(a) + u * np.cos(a)
        return hit(solid, c + out * .05, out), out, f, r
    # Scales point towards the tail: dark low ones, bright flanks, dark back plates with lit rims.
    low, light, plates, glow = parts("BodyLow", VIOLET), parts("BodyTop", HOT), parts("Plates", NIGHT), parts("BodyGlow", CYAN, "Neon")
    for t in np.arange(.4, 8.3, .42):
        for s in (-1, 1):
            at, out, f, r = skin(t, 100 * s)
            scale(low, at, out, -f, .95 * r + .1, .85 * r, .2, .24)
    for t in np.arange(.2, 8.5, .42):
        for s in (-1, 1):
            at, out, f, r = skin(t, 62 * s)
            scale(light, at, out, -f, .95 * r + .1, .8 * r, .22, .3)
    for t in np.arange(.4, 8.0, .56):
        at, out, f, r = skin(t, 0)
        scale(plates, at, out, -f, 1.25 * r, 1.12 * r, .26, .34, glow=glow)

    # BELLY: broad shields down the throat, hem over hem.
    belly = parts("Belly", PINK)
    for t in np.arange(6.5, 8.9, .32):
        c, s, u, f, r = frame(t)
        ring_at = lambda k, out: [c - f * k + (s * np.sin(a) - u * np.cos(a)) * (r * wide + o) for a, wide, o in
                                  [(a, .98 - .1 * abs(a), out) for a in (-1.1, -.6, 0, .6, 1.1)] + [(a, .8, -.1) for a in (1.0, 0, -1.0)]]
        belly.skin([ring_at(-.42, -.02), ring_at(.0, .12), ring_at(.36, .24)])

    # TAIL: lifts off the ground, curls up and ends in a lit rattle.
    pivot = v(2.12, 1.0, 1.9)
    tail, tailtop, tailclaw, tailglow = parts("Tail", MAGENTA, pivot=pivot), parts("TailMid", HOT, pivot=pivot), parts("TailLow", NIGHT, pivot=pivot), parts("TailGlow", CYAN, "Neon", pivot=pivot)
    line = [(2.3, .95, 1.0), (2.1, 1.0, 2.0), (1.8, .95, 3.0), (2.0, 1.25, 4.0), (2.5, 2.15, 4.55), (2.85, 3.1, 4.4)]
    backs = [(0, 1, 0), (0, 1, 0), (0, 1, 0), (0, .8, 1), (0, 0, 1), (0, 0, 1)]
    sizes = [.5, .7, .6, .48, .36, .3]
    coil(tail, np.linspace(.2, 5, 14), line, backs, sizes)
    for t in np.arange(1.3, 4.6, .5):
        c, s, u, f, r = frame(t, line, backs, sizes)
        scale(tailclaw, c + u * r * .9, u, f, 1.3 * r, 1.25 * r, .22, .32)
        for way in (-1, 1):
            scale(tailtop, c + (s * way + u * .35) * r * .85, s * way + u * .35, f, 1.2 * r, .95 * r, .18, .3)
    c, s, u, f, r = frame(5, line, backs, sizes)
    for k, w in enumerate((.95, 1.2, .95, .6)):
        o = c + f * (.05 + k * .42)
        loop = lambda d, g: [o + f * d + (s * x + u * y) * w * g for x, y in ((-.5, -.2), (-.22, -.5), (.22, -.5), (.5, -.2), (.5, .2), (.22, .5), (-.22, .5), (-.5, .2))]
        tailclaw.skin([loop(-.16, .5), loop(0, .62), loop(.3, .5)])
        tailglow.skin([loop(.04, .7), loop(.12, .98), loop(.24, .8)])
    tailclaw.horn([c + f * 1.5, c + f * 1.9, c + f * 2.4 + u * .3], [.4, .44, 0], .26, u)

    # HEAD: a broad flat wedge with heavy cheeks.
    hz = -.8
    head = parts("Head", MAGENTA, on_head=True)
    head.loft([ring(4.0, .7, .8, .8, hz), ring(4.28, 1.36, 1.3, 1.1, hz, lift=[.0, -.1, .1, -.04, -.1]),
               ring(4.8, 1.82, 1.42, 1.3, hz, lift=[.02, -.14, .1, -.14, .12]), ring(5.42, 1.56, 1.36, 1.3, hz, lift=[.04, .1, -.1, .12, -.1]),
               ring(5.92, 1.04, .98, 1.1, hz, lift=[-.04, .06, -.06, .06, -.04]), ring(6.08, .5, .5, .6, hz)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    eyes(parts, skull, (.98, 5.0, hz - 1.0), 30, 1.16, rim=HOT, iris=(0, 120, 210), light=(60, 240, 255))
    snout, jaw = parts("Muzzle", HOT, on_head=True), parts("Jaw", PINK, on_head=True)
    def box(z, wide, top, bottom, slope=.55):
        m = (top + bottom) / 2
        return [v(-wide, bottom, z), v(-wide * 1.02, m, z), v(-wide * slope, top, z), v(0, top + .07, z - .08), v(wide * slope, top, z), v(wide * 1.02, m, z), v(wide, bottom, z), v(0, bottom - .1, z - .1)]
    snout.skin([box(-1.7, .74, 5.3, 4.42), box(-2.35, .82, 5.0, 4.36), box(-2.85, .66, 4.82, 4.38), box(-3.12, .3, 4.66, 4.44)])
    jaw.skin([box(-1.5, .8, 4.45, 3.98), box(-2.3, .7, 4.38, 4.0), box(-2.8, .4, 4.34, 4.14)])
    dark, lit, fangs = parts("HeadPlates", NIGHT, on_head=True), parts("HeadGlow", CYAN, "Neon", on_head=True), parts("Fangs", WHITE, on_head=True)
    for s in (-1, 1):
        lit.horn([v(.14 * s, 4.68, -3.02), v(.26 * s, 4.76, -3.0), v(.42 * s, 4.86, -2.82)], [.08, .15, 0], .1, v(0, .3, -1))
        fangs.horn([v(.42 * s, 4.5, -2.84), v(.43 * s, 4.24, -2.96), v(.4 * s, 3.86, -2.86)], [.26, .24, 0], .13, v(0, 0, -1))
        # Heavy lids, raked back into fins.
        tube(dark, [v(.12 * s, 5.5, -2.2), v(.75 * s, 5.68, -2.24), v(1.45 * s, 5.76, -1.75), v(2.2 * s, 6.05, -1.0)], [(.16, .13), (.24, .17), (.24, .18), 0])
        # Cheek scales.
        for a, y, l, w in ((96, 4.95, 1.2, .74), (92, 4.42, 1.1, .7)):
            out = v(np.sin(np.radians(a)) * s, 0, -np.cos(np.radians(a)))
            scale(snout, surface(skull, v(0, y, hz), out), out, v(.4 * s, .1, 1), l, w, .22, .5)
    tongue = parts("Tongue", CYAN, "Neon", on_head=True)
    tongue.horn([v(0, 4.36, -2.6), v(0, 4.3, -3.2), v(0, 4.12, -3.55)], [.2, .22, .2], .07, v(0, 1, -.2))
    for s in (-1, 1):
        tongue.horn([v(.03 * s, 4.16, -3.45), v(.14 * s, 4.04, -3.75), v(.32 * s, 4.1, -4.05)], [.16, .15, 0], .07, v(0, 1, -.2))
    # Crown plates and a lit stone on the brow.
    for x, y, z, l, w in ((0, 0, -1.65, .9, .8), (-.55, 0, -1.1, .95, .74), (.55, 0, -1.1, .95, .74), (0, 0, -.8, 1.0, .84)):
        scale(dark, hit(skull, v(x, 9, z), v(0, -1, 0)), v(x * .5, 1, 0), v(x * .3, 0, 1), l, w, .22, .24, sink=.1, glow=lit)
    at = hit(skull, v(0, 5.55, -9), v(0, 0, 1))
    scale(dark, at, v(0, .4, -1), v(0, 1, .2), .85, .62, .2, .2)
    scale(lit, at + v(0, .1, -.22), v(0, .4, -1), v(0, 1, .2), .58, .36, .18, .2)

    # HOOD: a cupped, jagged shield behind the head: dark back, violet lining, equaliser columns.
    hood, lining = parts("Hood", NIGHT, on_head=True), parts("HoodMid", VIOLET, on_head=True)
    bars, peaks = parts("HoodGlow", CYAN, "Neon", on_head=True), parts("HoodPeak", HOT, "Neon", on_head=True)
    edge = [(2.6, .8, 0), (2.95, 1.9, -.2), (3.25, 1.8, 0), (3.7, 3.2, .0), (4.05, 2.8, 0), (4.6, 4.1, .3), (5.05, 3.4, 0), (5.5, 4.0, .7), (5.85, 2.55, 0), (6.15, 3.15, 1.0), (6.45, 1.6, 0), (6.7, 1.6, .85), (6.8, .5, .4)]
    def deep(x, y):
        return .85 + .1 * (y - 4.6) - .125 * x * x
    ks = (-1, -.72, -.38, 0, .38, .72, 1)
    def sheetring(y, w, up, front, back):
        # Only the outer corners are pulled up into points.
        pts = [(k * w, y + up * abs(k) ** 6) for k in ks]
        thin = lambda k: 1 - .7 * abs(k) ** 3
        return [v(x, h, deep(x, y) - front * thin(k)) for (x, h), k in zip(pts, ks)] + [v(x, h, deep(x, y) + back * thin(k)) for (x, h), k in zip(pts[::-1], ks[::-1])]
    hood.skin([sheetring(y, w, up, .13, .3) for y, w, up in edge])
    lining.skin([sheetring(y, w * .84, up * .8, .26, 0) for y, w, up in edge[1:-1]])
    for s in (-1, 1):
        for x, base, count in ((2.2, 3.98, 3), (2.68, 3.98, 5), (3.16, 4.3, 3)):
            for k in range(count):
                y = base + k * .4
                n = unit(v(-.25 * x * s, .1, -1))
                X = unit(np.cross(v(0, 1, 0), n))
                brick(peaks if k == count - 1 else bars, v(x * s, y, deep(x, y) - .3), X, np.cross(n, X), n, .42, .3, .07)
    # Ribs on the back, one to every point, with scales between them.
    ribs = parts("HoodRib", MAGENTA, on_head=True)
    for x, y in ((3.0, 3.72), (3.85, 4.86), (3.75, 6.1), (2.95, 7.0), (1.5, 7.4)):
        for s in (-1, 1):
            k0 = 1.3 / np.hypot(x, y - 4.4)  # clear of the sun
            path = [v(x * s * k, 4.4 + (y - 4.4) * k + .25 * np.sin(np.pi * k), 0) for k in (k0, k0 * .6 + .4, .85, 1.03)]
            ribs.horn([q + v(0, 0, deep(q[0], q[1]) + o) for q, o in zip(path, (.24, .3, .26, .12))], [.5, .5, .36, 0], .24, v(.2 * x * s, 0, 1))
    for x, y, l, w in ((2.35, 4.35, 1.1, .85), (2.2, 5.35, 1.1, .85), (1.45, 6.1, 1.0, .8), (1.65, 3.55, 1.0, .8), (0, 6.2, 1.0, .85)):
        for s in ((-1, 1) if x else (1,)):
            q = v(x * s, y, deep(x, y) + .22)
            scale(lining, q, v(.25 * x * s, 0, 1), v(x * s, (y - 4.6) * 1.2, 0), l, w, .24, .3)
    # A striped sun on the back of the hood.
    sun = parts("HoodSun", SUN, "Neon", on_head=True)
    for y0, y1 in ((5.3, 6.15), (4.82, 5.14), (4.42, 4.66), (4.1, 4.26)):
        half = lambda y: np.sqrt(max(1.42 ** 2 - (y - 4.95) ** 2, 0))
        rows = [y0, (y0 + y1) / 2, y1]
        sun.skin([[v(k * half(y), y, deep(k * half(y), y) + d * (1 - .2 * abs(k))) for k, d in ((-1, .05), (-.5, .05), (.5, .05), (1, .05), (1, .42), (.5, .5), (-.5, .5), (-1, .42))] for y in rows])
    # CREST: three stepped fins over the crown.
    crest = parts("Crest", HOT, on_head=True)
    for x, z, h, lean in ((0, -.9, 1.35, 0), (-.5, -.6, 1.05, -.45), (.5, -.6, 1.05, .45)):
        crest.horn([v(x, 5.7, z), v(x + lean * .4, 6.3, z + .1), v(x + lean, 5.95 + h, z + .75)], [.5, .6, 0], .22, v(lean, .3, -1))
    return drop(parts)
