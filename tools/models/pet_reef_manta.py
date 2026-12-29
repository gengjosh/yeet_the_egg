"""Reef Manta: a gentle giant with a garden on its back and a night sky on its belly.

python tools/models/pet_kit.py reef_manta
"""
import numpy as np

from pet_clover_fox import curve
from pet_coral_seahorse import coral
from pet_kit import Parts, drop, eyes, hit, radial, ring
from pet_magma_dragon import BARREL, scale, surface, tube, unit
from sculpt import Mesh, v

NAME = "Reef Manta"
GIANT = True
GROW = 1.1
DEEP, INDIGO, VIOLET, LAVENDER = (52, 34, 134), (84, 58, 206), (126, 94, 244), (182, 160, 255)
PEARL, LILAC, GLOW = (244, 240, 255), (204, 194, 250), (72, 255, 214)
PINK, PINK_TIP, ORANGE, ORANGE_TIP, MOSS = (255, 78, 140), (255, 178, 196), (255, 138, 42), (255, 220, 112), (44, 190, 132)
# It rears up so its belly shows: AHEAD points to the head, BACK out of its back.
SIDE, AHEAD, BACK = v(1, 0, 0), unit(v(0, .66, -.75)), unit(v(0, .75, .66))
MIDDLE = v(0, 3.1, .2)


def at(x, a, b):
    return MIDDLE + SIDE * x + AHEAD * a + BACK * b


def wing_line(s):
    """Middle line of the wing at s (0 root, 1 tip): front edge, back edge, how high it is lifted."""
    front = 1.55 + .75 * np.sin(np.pi * min(s * 1.05, 1) ** .9) - 2.3 * s ** 2.4
    chord = 4.3 * (1 - s) ** .62 + .12
    return front, front - chord, .35 * np.sin(np.pi * s) * -1 + 3.1 * s ** 2


def wing_point(s, c, off=0.):
    """c runs from the front edge (0) to the back edge (1)."""
    front, back, lift = wing_line(s)
    return at(.7 + 4.3 * s ** .95, front + (back - front) * c, off) + v(0, lift, -.5 * s ** 2)


def bush(stem, tips, root, way, side, size, width):
    """A spreading fan of coral: a bent trunk, arms to both sides and twigs on the arms."""
    way, side = unit(way), unit(side)
    a, b = root + way * size * .3 - side * size * .03, root + way * size * .62 + side * size * .05
    coral(stem, tips, [root - way * width, a, b, root + way * size], width, .95)
    for o, lean, long, w in ((a, 1.1, .55, .8), (a, -1.0, .62, .8), (b, -.95, .36, .66), (b, .9, .34, .66)):
        d = unit(way + side * lean)
        m = o + d * size * long * .55
        coral(stem, tips, [o - d * width * .3, m, m + unit(way + side * lean * .35) * size * long * .55], width * w, .95)
        if w > .7:
            coral(stem, tips, [m - d * .05, m + unit(way * .35 + side * lean) * size * .24], width * .6, .95)


def build():
    parts = Parts()

    # BODY: a flat, broad lozenge.
    body, low = parts("Body", INDIGO), parts("BodyLow", DEEP)
    spine = [(-2.3, .35, .3), (-1.7, .9, .55), (-.8, 1.5, .85), (.3, 1.85, 1.05), (1.3, 1.7, 1.0), (2.0, 1.2, .8), (2.4, .6, .5)]
    body.skin([[at(x * w, a, y * h) for x, y in BARREL] for a, w, h in spine])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    # Broad plates run down the back.
    top = parts("BodyTop", VIOLET)
    for row, (a, xs) in enumerate(((-1.5, (-.35, .35)), (-.8, (-.9, 0, .9)), (-.1, (-1.2, -.42, .42, 1.2)), (.7, (-1.15, 0, 1.15)), (1.4, (-.7, .7)))):
        for x in xs:
            out = BACK + SIDE * x * .45
            p = surface(trunk, at(x * .5, a, 0), out)
            scale(top if row % 2 else low, p, out, -AHEAD, 1.15, 1.0, .24, .3)

    # BELLY: pearly plates, hem over hem, with glowing gills and a trail of stars.
    belly, under, glow = parts("Belly", PEARL), parts("BellyLow", LILAC), parts("BellyGlow", GLOW, "Neon")
    face = -BACK
    skin = [Mesh("", 0)]
    for row, (a, xs) in enumerate(((-1.75, (0,)), (-1.3, (-.45, .45)), (-.8, (-.75, .75, 0)), (-.25, (-1.15, 1.15, -.4, .4)), (.35, (-1.3, 1.3, -.7, .7, 0)), (.95, (-1.2, 1.2, -.42, .42)))):
        for x in xs:
            out = face + SIDE * x * .4
            p = surface(trunk, at(x * .75, a + .35, 0), out)
            mesh = belly if row % 2 else under
            scale(mesh, p, out, -AHEAD, 1.05, 1.0, .24, .26, blunt=.8, point=.7)
    skin[0].tris = list(belly.tris) + list(under.tris)

    def lay(x, a, shape, size):
        """A flat glowing shape on the belly."""
        o = hit(trunk + skin, at(x, a, -5), BACK)
        if o is not None:
            glow.plate((o, -SIDE, AHEAD, face), [(p * size, q * size) for p, q in shape], -.14, .07, .85)
    star = [(np.sin(-k * np.pi / 4) * (1 if k % 2 == 0 else .42), np.cos(k * np.pi / 4) * (1 if k % 2 == 0 else .42)) for k in range(8)]
    dot = [(np.sin(-k * np.pi / 3), np.cos(k * np.pi / 3)) for k in range(6)]
    lay(0, .1, star, .56)
    for a, size in ((-.62, .3), (-1.1, .22), (-1.5, .15)):
        lay(0, a, star, size)
    for s in (-1, 1):
        for x, a, size in ((.52, -.42, .15), (.66, .72, .15), (.62, -.98, .11), (1.32, -.15, .12)):
            lay(x * s, a, dot, size)
        for k in range(3):
            lay((.95 + k * .05) * s, .5 - k * .3, [(-.3 * s, .07), (0, -.02), (.3 * s, .1), (.3 * s, .0), (0, -.13), (-.3 * s, -.04)][::s], .95)

    # WINGS: each a great cape; dark hem below, violet above, a pale lining that glows.
    pivot = at(1.2, .2, 0)
    wing, hem, bone, lining, light = (Mesh("WingR" + n, c, m, pivot=pivot) for n, c, m in (("", INDIGO, "Stud"), ("Low", DEEP, "Stud"), ("Mid", VIOLET, "Stud"), ("Belly", LILAC, "Stud"), ("Glow", GLOW, "Neon")))
    n = 13
    spans = np.linspace(0, 1, n)
    def sheet(mesh, first, last, cuts, high, deep, thick):
        """cuts: how far back each station reaches; alternate ones give the pointed hem."""
        rings = []
        for k, s in enumerate(spans[first:last + 1]):
            t = thick * (1 - .72 * s)
            e = cuts[k % len(cuts)]
            wave = .07 if k % 2 else -.05
            rings.append([wing_point(s, 0, high), wing_point(s, e * .3, high + t + wave), wing_point(s, e * .72, high + t * .6 - wave), wing_point(s, e, high),
                          wing_point(s, e * .72, high - deep * t), wing_point(s, e * .3, high - deep * t * 1.2)])
        mesh.skin(rings)
    sheet(hem, 0, n - 1, (1.2, .92, 1.26, .95), -.04, .5, .3)
    sheet(wing, 0, n - 1, (.76, .98, .72, .94), .06, .5, .42)
    sheet(lining, 0, n - 3, (.84, .62, .88, .66), -.2, .7, .22)
    # Overlapping plates along the front edge
    for k, s in enumerate(np.linspace(.04, .9, 10)):
        p, q = wing_point(s, .02), wing_point(s + .1, .02)
        big = 1.25 - .8 * s
        scale(bone, p, AHEAD + v(0, .2, 0), q - p, .95 * big + .2, .75 * big, .3 * big, .16)
        scale(hem, wing_point(s, .22, .28), BACK, -AHEAD + SIDE * .5, 1.35 * big, .85 * big, .2 * big, .16)
    # The tip curls up like a wave.
    e = wing_point(1, .5); f = wing_point(.9, .5)
    d = unit(e - f)
    bone.horn([f, e + d * .15, e + d * .4 + v(-.1, .3, .1), e + d * .4 + v(-.4, .65, .2)], [.5, .5, .34, 0], .24, unit(v(0, .2, -1)))
    # Glowing ribs and eyespots on the lining
    lined = [Mesh("", 0)]
    lined[0].tris = list(lining.tris) + list(hem.tris) + list(wing.tris)
    for s0, c0, s1, c1, wide in ((.14, .2, .82, .2, .17), (.12, .42, .66, .42, .15), (.12, .64, .5, .62, .13)):
        pts = []
        for k in range(7):
            s, c = s0 + (s1 - s0) * k / 6, c0 + (c1 - c0) * k / 6 + (.035 if k % 2 else -.035)
            o = hit(lined, wing_point(s, c, -4), BACK)
            pts.append((o if o is not None else wing_point(s, c, -.25)) + face * .03)
        light.horn(pts, [wide * .5, wide, wide, wide * .95, wide * .8, wide * .6, 0], .09, face)
    for s, c, size in ((.32, .31, .2), (.52, .31, .17), (.7, .31, .12), (.3, .54, .15), (.46, .53, .12)):
        o = hit(lined, wing_point(s, c, -4), BACK)
        if o is not None:
            light.plate((o, -SIDE, AHEAD, face), [(p * size, q * size) for p, q in dot], -.12, .07, .85)
    for m in (wing, hem, bone, lining, light):
        parts.pair(m)

    # TAIL: a long whip with a glowing leaf at its end.
    pivot = at(0, -1.9, 0)
    path = [at(0, -1.6, 0), at(0, -2.5, 0), v(.1, .8, 3.0), v(.5, .75, 3.9), v(1.0, 1.4, 4.7), v(1.3, 2.4, 4.8), v(1.3, 3.3, 4.5)]
    tail, ridge, leaf = parts("Tail", INDIGO, pivot=pivot), parts("TailMid", VIOLET, pivot=pivot), parts("TailGlow", GLOW, "Neon", pivot=pivot)
    steps = np.linspace(0, 6, 17)
    tube(tail, [curve(path, t) for t in steps], [(.62 * (1 - t / 7.6) * (1.12 if k % 2 else .9), .5 * (1 - t / 7.6) * (1.12 if k % 2 else .9)) for k, t in enumerate(steps)], BARREL, up=v(0, 1, .2))
    for t in np.arange(.5, 5.2, .5):
        way = unit(curve(path, t + .05) - curve(path, t - .05))
        out = unit(np.cross(way, SIDE))
        out = out if out[1] > 0 or out[2] < 0 else -out
        r = .5 * (1 - t / 7.6)
        scale(ridge, curve(path, t) + out * r * .7, out, way, r * 2.2, r * 1.7, r * .5, .5)
    e = path[-1]
    for lean, l in ((0, 1.35), (.55, .95), (-.55, .95)):
        d = unit(v(lean, 1, -.12))
        leaf.horn([e - v(0, .3, 0), e + d * l * .5, e + d * l], [.2, .5, 0], .2, v(0, .1, -1))
    # Two small rudders beside its root
    fins = parts("Fins", VIOLET)
    for s in (-1, 1):
        for k, (x, l) in enumerate(((.45, 1.2), (.85, 1.0))):
            o = at(.42 * s, -1.6, .05)
            d = unit(-AHEAD + SIDE * s * x)
            fins.horn([o - d * .3, o + d * l * .6, o + d * l], [.6, .7, 0], .22, BACK)

    # HEAD: broad and flat, with the two scoops every manta has.
    first = len(parts)
    head, crown = parts("Head", VIOLET, on_head=True), parts("HeadLow", INDIGO, on_head=True)
    head.loft([ring(3.95, .9, .7, .8, -1.6), ring(4.3, 1.75, 1.2, 1.1, -1.6, lift=[.05, -.06, .08, -.06, .05]), ring(4.95, 2.06, 1.35, 1.25, -1.6, lift=[-.06, .08, -.08, .1, -.06]),
               ring(5.6, 1.7, 1.1, 1.2, -1.5, lift=[.06, -.06, .08, -.06, .05]), ring(6.0, .85, .6, .8, -1.4)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    jaw = parts("Jaw", LAVENDER, on_head=True)
    for x in (-1.05, 1.05, -.38, .38):
        out = v(x * .5, -.35, -1)
        scale(jaw, surface(skull, v(x * .7, 4.55, -1.6), out), out, v(0, -1, .25), .85, .95, .26, .2, blunt=.95, point=.75)
    eyes(parts, head, (1.12, 5.02, -2.75), 26, 1.12, rim=PEARL, iris=(20, 132, 170), light=(72, 255, 214))
    # A wide smile
    smile = parts("Mouth", DEEP, on_head=True)
    face_front = skull + [Mesh("", 0)]
    face_front[-1].tris = list(jaw.tris)
    pts = []
    for x in np.linspace(-.72, .72, 9):
        o = hit(face_front, v(x, 4.52 + .16 * (abs(x) / .72) ** 2, -6), v(0, 0, 1))
        pts.append(o + v(0, 0, -.02))
    smile.horn(pts, [.06, .11, .13, .14, .15, .14, .13, .11, 0], .12, v(0, 0, -1))
    # Scoops: two curled lobes that reach forward and in
    scoop = parts("Scoops", INDIGO, on_head=True)
    for s in (-1, 1):
        lobe = [v(1.7 * s, 4.75, -1.8), v(2.3 * s, 4.45, -2.4), v(2.35 * s, 4.1, -3.05), v(1.95 * s, 3.9, -3.55), v(1.45 * s, 4.0, -3.75)]
        tube(scoop, lobe, [(.42, .46), (.34, .54), (.28, .5), (.22, .38), (.1, .2)], BARREL)
        tube(jaw, [p + v(-.12 * s, .16, .12) for p in lobe[1:]], [(.2, .5), (.24, .5), (.18, .36), (.08, .16)], BARREL)
        # Swept-back crest plates over the eyes and cheeks
        for x, y, z, dx, l, w in ((1.2, 5.75, -2.1, .5, 1.3, .8), (.5, 6.0, -1.9, .15, 1.2, .8), (1.75, 5.35, -1.7, .9, 1.3, .8), (1.85, 4.75, -1.4, 1., 1.1, .75)):
            out = v(x * .6 * s, y - 4.9, z + 1.6)
            p = surface(skull, v(0, 4.9, -1.6), out)
            scale(crown, p, out, v(dx * s, .12, 1), l, w, .26, .34)
    spot = parts("HeadGlow", GLOW, "Neon", on_head=True)
    for x, y, size in ((0, 5.62, .24), (.36, 5.78, .12), (-.36, 5.78, .12)):
        out = unit(v(x * .4, .45, -1))
        o = hit(skull, v(x, y, -1.6) + out * 5, -out)
        up = unit(v(0, 1, 0) - out * out[1])
        spot.plate((o, np.cross(up, out), up, out), [(p * size, q * size) for p, q in (star if size > .2 else dot)], -.1, .08, .85)

    # THE REEF on its back.
    moss, pink, pinks, gold, golds = parts("Moss", MOSS), parts("Coral", PINK), parts("CoralTip", PINK_TIP), parts("Sponge", ORANGE), parts("SpongeTip", ORANGE_TIP)
    up = unit(BACK * .55 + v(0, 1, 0))
    for x, a, size in ((0, .4, 1.15), (.95, .1, .95), (-.95, .2, .95), (.3, -.8, .9), (-.45, -.7, .85)):
        o = surface(trunk, at(x, a, 0), BACK) + BACK * .05
        loop = lambda h, r, turn: [o + BACK * h + (SIDE * np.cos(k + turn) * r + AHEAD * np.sin(k + turn) * r * .85) * size * (1.1 if i % 2 else .9) for i, k in enumerate(np.arange(8) * np.pi / 4)]
        moss.skin([loop(-.2, .8, 0), loop(.16, .86, .1), loop(.4, .56, .2)])
    bush(pink, pinks, at(.3, .5, .9), up + SIDE * .12, SIDE, 3.0, .32)
    bush(pink, pinks, at(-1.0, .3, .85), up - SIDE * .6, SIDE + v(0, .5, 0), 2.6, .28)
    bush(pink, pinks, at(.35, -.95, .85), up + BACK * .7, SIDE, 1.5, .2)
    # Sponge pipes with open tops
    for x, a, l, r in ((1.05, .35, 2.4, .42), (1.6, .1, 1.7, .35), (.85, -.3, 1.15, .28), (-.55, -.75, 1.2, .3), (-.95, -.5, .85, .24)):
        o, d = at(x, a, .85), unit(up + SIDE * x * .22)
        tube(gold, [o - d * .2, o + d * l * .5, o + d * l], [r * .85, r * .95, r * 1.08], BARREL, up=SIDE)
        tube(golds, [o + d * (l - .12), o + d * (l + .08), o + d * (l + .12)], [r * 1.22, r * 1.25, r * .9], BARREL, up=SIDE)
    # Built small, then grown to a giant.
    for m in parts:
        m.tris = [t * GROW for t in m.tris]
        m.pivot = None if m.pivot is None else m.pivot * GROW
    return drop(parts)
