"""Basalt Crab: carries a causeway of stone columns and one claw far too big for it.   python tools/models/pet_kit.py basalt_crab"""
import numpy as np

from pet_clover_fox import bib
from pet_ember_gecko import HEX, copy, spot
from pet_kit import Parts, drop, eyes, hit, radial, ring
from pet_magma_dragon import scale, tube, unit
from sculpt import Mesh, v

NAME = "Basalt Crab"
SKIN, LIGHT, DEEP = (255, 128, 26), (255, 178, 58), (214, 74, 26)
CREAM, MOUTH, TIP = (255, 238, 190), (112, 34, 40), (92, 44, 66)
STONE_LOW, STONE, STONE_TOP = (64, 52, 92), (102, 86, 138), (166, 148, 200)
LAVA = (255, 196, 50)
UP = v(0, 1, 0)


def pillar(side, top, at, high, r, lean=(0, 0, 0), turn=0.):
    """A six-sided basalt column with a worn, lighter head."""
    at, axis = v(*at), unit(UP + v(*lean))
    x = unit(np.cross(axis, v(0, .1, 1))); z = np.cross(x, axis)
    loop = lambda h, k: [at + axis * h + (x * np.cos(a) - z * np.sin(a)) * r * k for a in turn + np.arange(6) * np.pi / 3]
    side.loft([loop(-.7, 1.), loop(high - .1, 1.)], cap=(True, True))
    # The head sits a little askew, chipped lower on one side
    cut = lambda h, k, chip: [p + axis * (-chip if i in (1, 2) else chip * .4) for i, p in enumerate(loop(h, k))]
    top.loft([loop(high - .16, 1.02), cut(high + .14, 1.1, .03), cut(high + .3, .84, .05)])


def build():
    parts = Parts()

    # BODY: a broad low hull; the shell sits on it like a lid.
    body, low = parts("Body", SKIN), parts("BodyLow", DEEP)
    waist = ring(1.35, 2.3, 1.5, 1.75, .3, lift=[.05, -.05, .08, -.05, .05])
    low.loft([ring(.62, 1.1, .8, 1.0, .3), ring(.88, 1.86, 1.25, 1.45, .3), waist])
    body.loft([waist, ring(1.85, 2.5, 1.62, 1.9, .3, lift=[-.05, .08, -.08, .08, -.05]), ring(2.4, 2.1, 1.3, 1.6, .3)])
    trunk = copy(body, low)
    belly = parts("Belly", CREAM)
    for top, hem, span, points, out in ((1.3, .72, 44, 3, .12), (1.75, 1.1, 54, 4, .18)):
        bib(belly, trunk, v(0, 0, .3), top, hem, span, points, .24, out)

    # SHELL: a skirt of broken slabs, then columns packed shoulder to shoulder.
    slab, stone, worn = parts("ShellLow", STONE_LOW), parts("Shell", STONE), parts("ShellTop", STONE_TOP)
    slab.loft([ring(2.05, 2.62, 1.5, 2.1, .4, lift=[.12, -.1, .1, -.12, .08]), ring(2.5, 2.74, 1.45, 2.2, .4, lift=[.0, .1, -.08, .1, -.06]), ring(2.95, 2.2, 1.0, 1.8, .5), ring(3.05, 1.2, .6, 1.0, .5)])
    lid = copy(slab)
    for a in (72, 98, 124, 152, 180, 208, 236, 262, 288):
        d = radial(a); at = hit(lid, v(0, 2.42, .4) + d * 6, -d)
        scale(stone, at, d + UP * .3, -UP + d * .4, .95, 1.02, .24, .3, blunt=.8, point=.8)
    r = .56
    for row, (z, xs) in enumerate(((-.62, (-1, 0, 1)), (.24, (-1.5, -.5, .5, 1.5)), (1.1, (-2, -1, 0, 1, 2)), (1.96, (-1.5, -.5, .5, 1.5)))):
        for k, x in enumerate(xs):
            wide = x * r * 1.76
            tall = 2.5 - .62 * abs(x) - .5 * abs(z - 1.1) + (.34 if (row + k) % 2 else -.1)
            pillar(slab if (row + k) % 3 == 0 else stone, worn, (wide, 2.7, z), max(tall, .5), r, (x * .1, 0, (z - .8) * .14), .52)
    # A little fire still burns between them.
    ember = parts("ShellGlow", LAVA, "Neon")
    for x, z, h in ((-.5, -.2, 4.7), (.98, .66, 4.9), (-.98, 1.5, 4.9), (.5, 1.5, 5.5), (0, .5, 5.7)):
        ember.horn([v(x, 2.8, z), v(x, h - .75, z), v(x + .09, h - .35, z), v(x - .05, h + .1, z)], [.5, .62, .4, 0], .42, v(.3, 0, -1))

    # HEAD: a short wide face tucked under the shell, eyes up on stalks.
    hz = -.9
    head = parts("Head", SKIN, on_head=True)
    head.loft([ring(1.5, .8, .8, .6, hz), ring(1.75, 1.42, 1.08, .8, hz, lift=[-.04, -.08, .1, 0, 0]), ring(2.3, 1.62, 1.2, .9, hz, lift=[.03, -.1, .08, 0, 0]),
               ring(2.85, 1.3, 1.0, .8, hz, lift=[.0, .1, -.08, .05, 0]), ring(3.1, .7, .6, .5, hz)])
    skull = copy(head)
    stalks, brow = parts("Stalks", DEEP, on_head=True), parts("Brows", LIGHT, on_head=True)
    for s in (-1, 1):
        d = radial(14 * s); c = v(1.02 * s, 3.72, -1.45)
        tube(stalks, [v(.72 * s, 2.7, -1.1), v(.9 * s, 3.15, -1.2), c - UP * .5 + v(0, 0, .2)], [.44, .32, .46], up=v(0, 0, -1))
        tube(head, [c - d * .8, c - d * .45, c, c + d * .42, c + d * .6], [.34, .74, .86, .78, .6], shape=[(.42, .96), (.96, .4), (1., -.42), (.4, -1.), (-.4, -1.), (-1., -.42), (-.96, .4), (-.42, .96)])
        side = radial(14 * s + 90) * s
        brow.horn([c + d * .44 - side * .92 + UP * .6, c + d * .54 - side * .3 + UP * .78, c + d * .46 + side * .5 + UP * .76, c + side * 1.25 + UP * 1.22], [.3, .44, .4, 0], .26, d + UP * .6)
        # Back of the eye: a pointed cap
        brow.horn([c - d * .3 + UP * .6, c - d * .85 + UP * .7, c - d * 1.5 + UP * 1.0], [.5, .62, 0], .3, UP)
    turrets = copy(head)
    eyes(parts, turrets, (1.02, 3.72, -1.45), 14, 1.06, rim=LIGHT, iris=(36, 94, 226), light=(110, 214, 255))
    # Mouth: a smile over cream mouth plates that fold to the middle
    mouth, plates = parts("Mouth", MOUTH, on_head=True), parts("Jaw", CREAM, on_head=True)
    mouth.horn([v(-1.0, 2.5, -1.62), v(-.5, 2.24, -2.02), v(0, 2.18, -2.12), v(.5, 2.24, -2.02), v(1.0, 2.5, -1.62)], [.06, .15, .17, .15, .06], .12, v(0, 0, -1))
    for s in (-1, 1):
        # One broad plate each side, folding inward like a moustache
        plates.horn([v(1.34 * s, 2.3, -1.3), v(.98 * s, 1.96, -1.74), v(.5 * s, 1.72, -2.06), v(.07 * s, 1.5, -2.1)], [.34, .56, .6, 0], .3, v(.3 * s, 0, -1))
        plates.horn([v(1.1 * s, 1.95, -1.3), v(.74 * s, 1.55, -1.66), v(.24 * s, 1.16, -1.8)], [.3, .5, 0], .28, v(.3 * s, 0, -1))
        # Freckles and feelers
        n = unit(v(1.1 * s, .1, -.9)); p = hit(skull, v(.4 * s, 2.55, hz) + n * 5, -n)
        spot(stalks, p, n, .17, .05); spot(stalks, p + v(.18 * s, -.3, .12), n, .11, .05)
        brow.horn([v(.2 * s, 2.6, -1.4), v(.3 * s, 3.2, -2.2), v(.42 * s, 3.5, -2.75), v(.5 * s, 3.42, -3.15)], [.2, .18, .13, 0], .08, v(0, .5, -1))

    # CLAWS. One mesh for flesh, one for the plates, one for the tips.
    arm, shield, point = parts("Arms", SKIN), parts("ArmPlates", LIGHT), parts("Pincers", TIP)
    def claw(s, at, k, lean):
        """Upright pincer: `at` is the wrist, k its size."""
        at = v(*at); a = np.radians(lean)
        X, Y, N = v(np.cos(a), np.sin(a), 0), v(-np.sin(a), np.cos(a), 0), v(0, 0, -1)
        P = lambda x, y, z=0.: at + (X * x * s + Y * y - N * z) * k
        fist = [(.3, 1.), (.88, .5), (1., -.3), (.5, -1.), (-.5, -1.), (-1., -.3), (-.88, .5), (-.3, 1.)]
        tube(arm, [P(0, -.2), P(0, .15), P(.06, .8), P(.05, 1.5), P(0, 1.9)], [(.3 * k, .3 * k), (.7 * k, .46 * k), (1.12 * k, .62 * k), (1.04 * k, .56 * k), (.62 * k, .4 * k)], fist, up=N)
        # Outer finger hooks over, the thumb meets it
        for mesh, path, w in ((arm, [P(.5, 1.45), P(.86, 2.1), P(.86, 2.75)], (.8, .84, .62)), (point, [P(.88, 2.55), P(.78, 3.0), P(.42, 3.5), P(-.05, 3.72)], (.66, .62, .44, 0)),
                              (arm, [P(-.55, 1.3), P(-.9, 1.85), P(-.88, 2.3)], (.62, .62, .5)), (point, [P(-.9, 2.15), P(-.8, 2.55), P(-.36, 3.05)], (.54, .5, 0))):
            tube(mesh, path, [(x * k * .5, x * k * .5) if x else 0 for x in w], up=N)
        for x, y, dx in ((.5, 2.15, -.42), (.52, 2.6, -.4), (-.6, 2.0, .36)):
            point.horn([P(x + .06, y), P(x + dx * .5, y + .08), P(x + dx, y + .18)], [.3 * k, .3 * k, 0], .16 * k, N)
        hand = copy(arm)
        for d in (-1, 1): # knuckle plates front and back
            for x, y, l, w in ((-.42, 1.0, .85, .72), (.46, 1.0, .9, .8), (.02, .62, .95, .86)):
                out = N * d; q = hit(hand, P(x, y) + out * 5, -out)
                scale(shield, q, out, Y, l * k, w * k, .2 * k, .2, blunt=.7)
        for y, l in ((.5, .6), (1.05, .62)): # spikes up the outside
            shield.horn([P(.85, y - .1), P(1.1, y + .08), P(1.52, y + l * .7)], [.4 * k, .42 * k, 0], .22 * k, N)
        return P(0, 0)
    big = claw(1, (3.05, 2.85, -1.9), 1.28, -4)
    tube(arm, [v(1.7, 1.9, -.6), v(2.7, 1.72, -1.35), v(3.2, 2.1, -1.75), big + UP * .2], [.5, .6, .5, .42], up=v(0, 0, -1))
    small = claw(-1, (-2.75, 1.75, -2.35), .66, 16)
    tube(arm, [v(-1.7, 1.75, -.7), v(-2.6, 1.6, -1.3), v(-2.85, 1.5, -1.9), small + UP * .12], [.42, .46, .38, .28], up=v(0, 0, -1))
    for s, p, o in ((1, v(2.7, 1.72, -1.35), v(.5, .7, -.6)), (-1, v(-2.6, 1.6, -1.3), v(-.5, .7, -.5))):
        scale(shield, p + unit(o) * .42, o, v(s, -.2, -.6), .95, .8, .22, .24)

    # LEGS: two in each corner, stepping on their points.
    for name, z0, legs in (("LegFR", -.2, ((-.3, 62), (.4, 84))), ("LegBR", 1.2, ((1.05, 106), (1.65, 134)))):
        pivot = v(1.9, 1.5, z0)
        limb, shin, nail = (Mesh(name + n, c, pivot=pivot) for n, c in (("", SKIN), ("Low", DEEP), ("Tip", TIP)))
        for z, a in legs:
            d = radial(a); hip = v(1.55, 1.45, z)
            knee, foot = hip + d * 1.75 + UP * .75, hip + d * 2.5 - UP * 1.05
            tube(limb, [hip, hip + d * .7 + UP * .32, knee + d * .1], [.4, .46, .34], up=radial(a + 90))
            tube(shin, [knee - d * .16 + UP * .1, knee + d * .3 - UP * .5, foot + UP * .3], [.36, .34, .24], up=radial(a + 90))
            nail.horn([foot + UP * .5, foot + UP * .25 + d * .02, foot + d * .14 - UP * .4], [.4, .42, 0], .24, d)
            limb.horn([knee - d * .45 + UP * .05, knee + UP * .3, knee + d * .5 + UP * .62], [.42, .46, 0], .22, UP)
        for m in (limb, shin, nail):
            parts.pair(m)
    return drop(parts)
