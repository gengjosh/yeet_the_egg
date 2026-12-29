"""Lantern Angler: nine tenths grin, one tenth fish, and a lamp to find its supper by.

python tools/models/pet_kit.py lantern_angler
"""
import numpy as np

from pet_clover_fox import bib, curve
from pet_cryo_leviathan import sail
from pet_kit import Parts, drop, eyes, hit, radial, ring
from pet_magma_dragon import BARREL, STONE, scale, surface, tube, unit
from sculpt import Mesh, v

NAME = "Lantern Angler"
GIANT = True
FIT = .95
ABYSS, DEEP, TEAL, FOAM = (12, 48, 66), (18, 98, 112), (32, 152, 148), (82, 188, 164)
PEACH, CLAY = (255, 206, 160), (222, 146, 118)
IVORY, LAMP, GUM, THROAT = (255, 246, 218), (255, 214, 64), (226, 62, 110), (74, 16, 52)
CORNER, N = 104, 24
ANGLES = [k * 360 / N for k in range(N)]


def turn(a):
    """-180..180, 0 is the front."""
    return (a + 180) % 360 - 180


def rim(a, side):
    """Height of the lips: a grin that climbs to its corners. side 1 is the upper lip."""
    t = min(abs(turn(a)) / CORNER, 1)
    return 2.72 + 1.35 * t ** 2.2 + side * (.72 if side > 0 else .5) * max(np.cos(t * np.pi / 2), 0) ** .55


def reach(a, wide, front, back):
    """The head's outline from above, straight ahead at 0."""
    d = radial(a)
    return d * np.array([wide, 0, front if d[2] < 0 else back])


def build():
    parts = Parts()
    # BODY: what little there is behind the mouth.
    body, low, top = parts("Body", DEEP), parts("BodyLow", ABYSS), parts("BodyTop", TEAL)
    body.loft([ring(.95, .8, .8, .9, .5), ring(1.4, 1.62, 1.4, 1.6, .5, lift=[.05, -.06, .06, -.05, .05]), ring(2.4, 2.16, 1.7, 2.1, .5, lift=[-.08, .08, -.08, .08, -.06]),
               ring(3.5, 2.24, 1.7, 2.2, .5, lift=[.08, -.08, .1, -.08, .08]), ring(4.6, 1.9, 1.5, 1.9, .5, lift=[-.08, .08, -.08, .1, -.06]), ring(5.4, 1.1, 1.0, 1.2, .5)])
    ball = [Mesh("", 0)]
    ball[0].tris = list(body.tris)
    # Ragged tiers of scales sweep to the tail
    for y, angles, mesh, l, w in ((1.7, (84, 112, 140, 166, 194, 220, 248, 276), low, 1.15, 1.0), (2.6, (92, 118, 144, 216, 242, 268), body, 1.25, 1.05), (3.4, (86, 110, 134, 158, 202, 226, 250, 274), top, 1.2, 1.0),
                                  (4.2, (98, 124, 150, 210, 236, 262), body, 1.2, 1.0), (4.9, (84, 112, 140, 220, 248, 276), top, 1.05, .9)):
        for a in angles:
            out = radial(a)
            scale(mesh, surface(ball, v(0, y, .5), out), out, v(0, -.45, 1) + out * .15, l, w, .26, .32)
    belly = parts("Belly", PEACH)
    bib(belly, ball, v(0, 0, .5), 1.9, 1.2, 80, 6, .24, .3)

    # A row of portholes that shine along each flank
    spots = parts("BodyGlow", LAMP, "Neon")
    for s in (-1, 1):
        for a, y, r in ((96, 3.05, .17), (112, 2.98, .2), (128, 3.0, .17), (143, 3.1, .13)):
            out = unit(radial(a * s))
            o = surface(ball, v(0, y, .5), out) + out * .3
            x = np.cross(v(0, 1, 0), out)
            low.plate((o, x, v(0, 1, 0), out), [(np.sin(-k * np.pi / 3) * r * 1.6, np.cos(k * np.pi / 3) * r * 1.6) for k in range(6)], -.5, .05, .85)
            spots.plate((o, x, v(0, 1, 0), out), [(np.sin(-k * np.pi / 3) * r, np.cos(k * np.pi / 3) * r) for k in range(6)], -.1, .12, .8)

    # HEAD: an upper half and a jaw that sticks out further, both cut along the grin.
    first = len(parts)
    head, jaw = parts("Head", TEAL, on_head=True), parts("Jaw", DEEP, on_head=True)
    C = v(0, 0, -.55)
    def loop(size, height, wide=2.42, front=2.2, back=1.6, wobble=.03):
        return [C + reach(-a, wide, front, back) * size * (1 + (wobble if i % 2 else -wobble)) + v(0, height(-a), 0) for i, a in enumerate(ANGLES)]
    up = lambda a: rim(a, 1)
    head.loft([loop(.84, lambda a: up(a) + .1), loop(1.0, up), loop(1.05, lambda a: up(a) + .34), loop(1.0, lambda a: 4.55 + .1 * (up(a) - 3)), loop(.84, lambda a: 5.3), loop(.55, lambda a: 5.85), loop(.24, lambda a: 6.05)])
    down = lambda a: rim(a, -1)
    F = 2.75
    jaw.loft([loop(.34, lambda a: 1.0, front=F), loop(.74, lambda a: 1.24, front=F), loop(1.0, lambda a: 1.72 + .3 * (down(a) - 2.2), front=F), loop(1.08, lambda a: down(a) - .3, front=F), loop(1.03, down, front=F),
              loop(.86, lambda a: down(a) - .06, front=F), loop(.7, lambda a: 1.75, front=F)])
    skull, chin = [Mesh("", 0)], [Mesh("", 0)]
    skull[0].tris, chin[0].tris = list(head.tris), list(jaw.tris)
    # Lips
    lips = parts("Lips", FOAM, on_head=True)
    for f, h, w in ((2.2, up, .15), (F, down, .17)):
        path = [C + reach(a, 2.42, f, 1.6) * 1.03 + v(0, h(a), 0) for a in np.linspace(-CORNER, CORNER, 21)]
        tube(lips, path, [(w * (1.15 if k % 2 else .95), w * (1.1 if k % 2 else .9)) for k in range(21)], STONE)
    # Inside: a dark throat, gums and a tongue
    throat, gum = parts("Mouth", THROAT, on_head=True), parts("Gums", GUM, on_head=True)
    throat.loft([loop(.5, lambda a: 1.6), loop(.78, lambda a: 2.1), loop(.8, lambda a: 3.4), loop(.7, lambda a: 4.4)])
    tube(gum, [(0, 1.9, -1.6), (0, 2.12, -2.2), (0, 2.18, -2.75), (0, 2.05, -3.05)], [(.8, .3), (.86, .34), (.7, .3), (.3, .14)], BARREL)
    # TEETH: long, uneven and proud of it. Lower ones stand outside the upper lip.
    teeth = parts("Teeth", IVORY, on_head=True)
    def tooth(a, h, f, size, wide, sign, lean, inset):
        d = radial(a)
        root = C + reach(a, 2.42, f, 1.6) * inset + v(0, h(a) - sign * .12, 0)
        way = unit(v(0, sign, 0) + d * lean)
        side = unit(np.cross(d, v(0, 1, 0)))
        teeth.horn([root, root + way * size * .55 + d * .04, root + way * size - d * .05], [wide, wide * .8, 0], wide * .42, d)
        return side
    for a, size, w in ((-82, .5, .3), (-66, .7, .34), (-50, 1.0, .4), (-34, .75, .36), (-18, 1.2, .44), (0, .8, .36), (18, 1.05, .42), (34, .8, .36), (50, 1.1, .42), (66, .65, .34), (82, .5, .3)):
        tooth(a, up, 2.2, size, w, -1, .06, .95)
    for a, size, w in ((-90, .5, .3), (-74, .72, .36), (-58, .95, .4), (-42, 1.35, .48), (-26, .8, .38), (-9, 1.0, .4), (9, .75, .36), (26, 1.05, .42), (42, 1.5, .5), (58, .85, .4), (74, .8, .36), (90, .5, .3)):
        tooth(a, down, F, size, w, 1, .08, .97)
    # A pale chin in three hems
    plates, plates2 = parts("Chin", PEACH, on_head=True), parts("ChinLow", CLAY, on_head=True)
    for mesh, t, hem, span, n, cut, out in ((plates2, 1.5, 1.08, 44, 4, .18, .12), (plates, 1.72, 1.24, 54, 5, .2, .2), (plates2, 1.98, 1.46, 60, 6, .2, .22), (plates, 2.06, 1.66, 50, 5, .18, .28)):
        bib(mesh, chin, v(0, 0, -.9), t, hem, span, n, cut, out)

    # Eyes set wide under a scowling brow.
    eyes(parts, head, (1.04, 4.74, -2.3), 22, 1.2, rim=FOAM, iris=(206, 92, 20), light=(255, 216, 76))
    brow = parts("HeadLow", DEEP, on_head=True)
    for s in (-1, 1):
        brow.horn([v(.2 * s, 5.05, -2.62), v(.85 * s, 5.5, -2.42), v(1.55 * s, 5.55, -1.9), v(2.3 * s, 5.95, -1.1)], [.24, .42, .4, 0], .26, v(.25 * s, .6, -1))
        for a, y, l, w in ((72, 5.05, 1.05, .8), (92, 4.6, 1.15, .85), (110, 5.1, 1.1, .8), (82, 4.1, .95, .75)):
            out = radial(a * s)
            scale(brow, surface(skull, v(0, y, -.55), out), out, v(0, .25, 1) + out * .4, l, w, .24, .36)
    # Warts on the snout
    for x, y, r in ((0, 4.35, .17), (.38, 4.1, .12), (-.34, 4.16, .13), (.26, 5.45, .15), (-.4, 5.5, .12), (1.75, 4.05, .13), (-1.8, 4.1, .15), (0, 5.05, .12)):
        o = hit(skull, v(x, y, -7), v(0, 0, 1))
        if o is not None:
            d = unit(v(x * .3, (y - 4.5) * .3, -1)); p = unit(np.cross(v(0, 1, 0), d)); q = np.cross(d, p)
            lo = lambda h, k: [o + d * h + (p * np.cos(t) + q * np.sin(t)) * k for t in np.arange(6) * np.pi / 3]
            lips.skin([lo(-.12, r * 1.2), lo(.05, r * 1.1), lo(.14, r * .5)])

    # LANTERN: a bent rod with a lamp in a claw.
    rod, lamp, claw = parts("Lure", DEEP, on_head=True), parts("LureGlow", LAMP, "Neon", on_head=True), parts("LureTip", FOAM, on_head=True)
    line = [(0, 5.8, -.5), (0, 6.9, -.35), (0, 7.85, -.95), (0, 8.2, -2.0), (0, 7.9, -3.0), (0, 7.35, -3.35)]
    steps = np.linspace(0, 5, 15)
    tube(rod, [curve(line, t) for t in steps], [(.36 - .045 * t) * (1.18 if k % 2 else .88) for k, t in enumerate(steps)], STONE, up=v(1, 0, 0))
    for t in (.5, 1.2, 1.9, 2.6, 3.3):
        way = unit(curve(line, t + .05) - curve(line, t - .05)); out = unit(np.cross(v(1, 0, 0), way))
        out = out if np.dot(out, curve(line, t) - v(0, 6.4, -2.2)) > 0 else -out
        scale(claw, curve(line, t) + out * .2, out, way, .62, .4, .16, .75)
    o = v(0, 6.62, -3.4)
    ball_ = lambda y, r: [o + v(np.cos(-k * np.pi / 4) * r, y, np.sin(-k * np.pi / 4) * r) for k in range(8)]
    lamp.loft([ball_(-.72, .16), ball_(-.42, .5), ball_(.02, .64), ball_(.42, .5), ball_(.66, .2)])
    claw.loft([ball_(.36, .56), ball_(.52, .62), ball_(.78, .3), ball_(.9, .16)])
    for k in range(5):
        d = v(np.sin(k * 2 * np.pi / 5), 0, np.cos(k * 2 * np.pi / 5))
        claw.horn([o + d * .5 + v(0, .5, 0), o + d * .84 + v(0, .05, 0), o + d * .74 + v(0, -.42, 0), o + d * .4 + v(0, -.85, 0)], [.24, .24, .18, 0], .13, d)

    # BACK SAIL: spines with torn skin between them.
    bones, skin, tips = parts("Spines", FOAM), parts("Sail", DEEP), parts("SailGlow", LAMP, "Neon")
    X = v(1, 0, 0)
    sail(bones, skin, low, tips, v(0, 4.7, .9), [(0, 7.4, .7), (0, 7.75, 1.7), (0, 7.4, 2.7), (0, 6.5, 3.4), (0, 5.4, 3.7)], X, .24, .72, .0, width=1.3, reach=1.09)

    # SIDE FINS, each finger a spine.
    pivot = v(1.9, 2.7, .5)
    fin = [Mesh("WingR" + n, c, m, pivot=pivot) for n, c, m in (("Mid", FOAM, "Stud"), ("", DEEP, "Stud"), ("Glow", LAMP, "Neon"))]
    sail(fin[0], fin[1], fin[1], fin[2], v(1.7, 2.75, .45), [(3.9, 4.75, 1.1), (4.75, 3.75, 1.2), (4.9, 2.7, 1.2), (4.4, 1.75, 1.2), (3.6, 1.1, 1.2)], unit(v(.35, .05, -1)), .22, .72, -.1, width=1.3, reach=1.09)
    for m in fin:
        parts.pair(m)

    # TAIL: a thick root and a jagged fan.
    pivot = v(0, 2.9, 2.3)
    tail, plate = parts("Tail", DEEP, pivot=pivot), parts("TailBelly", TEAL, pivot=pivot)
    tube(tail, [(0, 2.9, 1.8), (0, 2.85, 2.7), (0, 2.95, 3.5), (0, 3.15, 4.2)], [(1.2, 1.35), (.8, .95), (.5, .64), (.34, .5)], BARREL)
    root = [Mesh("", 0)]
    root[0].tris = list(tail.tris)
    for z, r in ((2.5, 1.0), (3.1, .8), (3.6, .62)):
        for a in (0, 62, 118, -62, -118):
            out = v(np.sin(np.radians(a)), np.cos(np.radians(a)), 0)
            scale(plate, surface(root, v(0, 2.92, z), out), out, v(0, 0, 1), r * 1.05, r * .85, .2 * r + .05, .3)
    fan = [parts("Tail" + n, c, m, pivot=pivot) for n, c, m in (("Mid", FOAM, "Stud"), ("Low", ABYSS, "Stud"), ("Glow", LAMP, "Neon"))]
    sail(fan[0], fan[1], fan[1], fan[2], v(0, 3.1, 3.9), [(0, 5.5, 5.0), (0, 4.8, 5.9), (0, 3.5, 6.0), (0, 2.2, 5.9), (0, 1.2, 5.1)], X, .24, .72, .0, width=1.3, reach=1.09)
    for m in parts:
        m.tris = [t * FIT for t in m.tris]
        m.pivot = None if m.pivot is None else m.pivot * FIT
    return drop(parts)
