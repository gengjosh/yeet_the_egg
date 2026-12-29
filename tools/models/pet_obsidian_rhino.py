"""Obsidian Rhino: volcanic glass for armour and a horn fresh from the forge.   python tools/models/pet_kit.py obsidian_rhino"""
import numpy as np

from pet_clover_fox import bib
from pet_ember_gecko import copy, spot
from pet_kit import Parts, drop, eyes, hit, radial, ring
from pet_magma_dragon import BARREL, scale, tube, unit
from pet_stormfeather_phoenix import crystal
from sculpt import Mesh, v

NAME = "Obsidian Rhino"
GIANT = True
HIDE, HIDE_LOW, HIDE_TOP = (142, 92, 176), (98, 60, 138), (184, 134, 212)
GLASS, GLASS_MID, SHEEN = (38, 30, 58), (66, 56, 98), (128, 122, 180)
CREAM, NAIL = (240, 214, 232), (255, 226, 178)
RED, ORANGE, GOLD = (255, 62, 44), (255, 134, 30), (255, 224, 92)
UP = v(0, 1, 0)


def shard(glass, sheen, root, tip, width, turn=0.):
    """A splinter of black glass with one pale, freshly broken face."""
    root, tip = v(*root), v(*tip)
    crystal(glass, root, tip, width, turn)
    along = unit(tip - root); side = unit(np.cross(along, v(.2, .1, 1)))
    off = side * width * .27 + UP * width * .1
    crystal(sheen, root + (tip - root) * .2 + off, root + (tip - root) * .82 + off * .8, width * .74, turn + .5)


def build():
    parts = Parts()

    # BODY: all shoulder. The back falls away from a high hump.
    body = parts("Body", HIDE)
    path = [(0, 3.35, -1.7), (0, 3.4, -1.0), (0, 3.35, -.1), (0, 3.05, .9), (0, 2.95, 1.8), (0, 2.85, 2.5)]
    tube(body, path, [(1.1, 1.05), (1.75, 1.6), (1.95, 1.72), (1.8, 1.5), (1.6, 1.36), (.95, .85)], BARREL)
    trunk = copy(body)
    glass, slate, sheen = parts("Armour", GLASS), parts("ArmourMid", GLASS_MID), parts("Sheen", SHEEN)
    lava = parts("Seams", ORANGE, "Neon")
    middle = lambda z: v(0, np.interp(z, [p[2] for p in path], [p[1] for p in path]), z)
    def on(z, degrees, s=1):
        a = np.radians(degrees); out = v(np.sin(a) * s, np.cos(a), 0)
        return hit(trunk, middle(z) + out * 6, -out), out
    # Three bands of overlapping glass: neck, saddle, rump. Lava shows under each edge.
    for z, n, l, w, t in ((1.45, (0, 40, 80), 1.55, 1.5, .36), (.35, (0, 38, 74, 108), 1.7, 1.6, .4), (-.75, (0, 36, 70, 104), 1.75, 1.6, .44)):
        for k, deg in enumerate(n):
            for s in ((-1, 1) if deg else (1,)):
                at, out = on(z, deg, s)
                scale(glass if k % 2 == 0 else slate, at, out, v(0, -.12, 1), l * (1 - .08 * k), w, t, .2, .14, lava, .7, .86)
                # The pale chip along the broken edge
                p = at + out * (t * .5 + l * .06)
                sheen.horn([p + v(0, 0, l * .12) + UP * .02, p + v(0, 0, l * .46) + out * .05, p + v(0, 0, l * .8)], [w * .2, w * .34, 0], .14, out)
    # Rump: two last slabs hang over the tail
    for y, x, l in ((3.7, .62, 1.7), (2.9, 1.05, 1.5)):
        for s in (-1, 1):
            at = hit(trunk, v(x * s, y, 8), v(0, 0, -1))
            scale(glass if y > 3 else slate, at, v(.4 * s, .3, 1), v(.15 * s, -1, .1), l, 1.3, .36, .16, .2, lava, .7, .8)
    # CREST: splinters stand along the spine, tallest over the shoulders.
    for z, x, h, lean, w in ((-1.15, 0, 1.75, .3, .95), (-.35, 0, 2.55, .75, 1.15), (.5, 0, 2.15, .95, 1.05), (1.25, 0, 1.6, 1.0, .85), (1.95, 0, 1.1, .9, .66),
                             (-.75, .85, 1.6, .45, .8), (.1, 1.0, 1.75, .75, .85), (.95, .9, 1.3, .8, .7), (-.75, -.85, 1.75, .5, .84), (.1, -1.0, 1.5, .7, .8), (.95, -.9, 1.45, .85, .72)):
        at, out = on(z, np.degrees(np.arctan2(x, 1.55)))
        tip = at + v(x * .75, h, lean)
        shard(glass if abs(x) < .1 else slate, sheen, at - out * .4, tip, w, z * 2 + x)
        lava.loft([[at + out * k + radial(a) * w * r for a in (150, 90, 30, -30, -90, -150)] for k, r in ((-.3, .5), (.2, .52), (.42, .36))])

    # BELLY
    belly = parts("Belly", CREAM)
    for z, w, l in ((1.7, 1.5, 1.3), (.8, 1.9, 1.4), (-.1, 2.0, 1.4), (-.95, 1.8, 1.4)):
        at, out = on(z, 180)
        for s in (-1, 1):
            scale(belly, *on(z, 146, s), v(-.2 * s, 0, 1), l * .9, 1.0, .2, .12, blunt=.8, point=.8)
        scale(belly, at, out, v(0, 0, 1), l, w * .8, .24, .12, blunt=.8, point=.8)

    # HEAD: low, long and square-lipped, ready to charge.
    head = parts("Head", HIDE, on_head=True)
    snout = [v(0, 3.4, -1.3), v(0, 3.3, -2.1), v(0, 3.05, -2.9), v(0, 2.55, -3.6), v(0, 2.2, -4.15), v(0, 2.05, -4.5)]
    box = [(.5, 1.), (1., .5), (1.02, -.35), (.7, -1.), (-.7, -1.), (-1.02, -.35), (-1., .5), (-.5, 1.)]
    tube(head, snout, [(1.0, 1.0), (1.42, 1.22), (1.34, 1.12), (.98, .82), (.98, .72), (.7, .5)], box)
    skull = copy(head)
    eyes(parts, skull, (1.0, 3.42, -3.0), 36, 1.24, rim=HIDE_TOP, iris=(214, 40, 34), light=(255, 176, 60), tilt=.06)
    muzzle, dark = parts("Muzzle", CREAM, on_head=True), parts("Marks", HIDE_LOW, on_head=True)
    muzzle.loft([ring(1.12, .62, .8, .6, -3.7), ring(1.45, .98, 1.05, .8, -3.7, lift=[.0, 0, .05, .1, .1]), ring(1.86, 1.06, 1.1, .8, -3.7, lift=[.04, .0, .1, .2, .2]), ring(2.02, .8, .8, .6, -3.7)])
    jaw = copy(muzzle, head)
    dark.horn([v(-1.1, 2.12, -3.9), v(-.72, 1.9, -4.62), v(0, 1.84, -4.86), v(.72, 1.9, -4.62), v(1.1, 2.12, -3.9)], [.1, .15, .17, .15, .1], .14, v(0, 0, -1))
    hg, hl = parts("HeadGlass", GLASS, on_head=True), parts("HeadSeams", ORANGE, "Neon", on_head=True)
    hs = next(m for m in parts if m.name == "EyeRim")
    for s in (-1, 1):
        n = unit(v(.55 * s, .35, -1)); p = hit(skull, v(.52 * s, 2.35, -4.2) + n * 3, -n)
        spot(dark, p, n, .2, .05, stretch=.8)
        # Brow: two slabs of glass, jutting past the eye like a helmet
        hg.horn([v(.3 * s, 3.62, -3.75), v(.85 * s, 4.18, -3.72), v(1.5 * s, 4.36, -3.2), v(2.05 * s, 4.5, -2.3), v(2.3 * s, 4.95, -1.3)], [.4, .66, .72, .6, 0], .5, v(.4 * s, 1, -.7))
        hs.horn([v(.62 * s, 4.2, -3.72), v(1.3 * s, 4.52, -3.35), v(1.95 * s, 4.68, -2.35)], [.12, .24, 0], .2, v(.4 * s, 1, -.7))
        for a, y, z0, l, w in ((92, 2.75, -2.3, 1.5, .95), (92, 3.45, -2.0, 1.4, .9), (92, 2.1, -2.5, 1.2, .8)): # cheek guards
            out = radial(a * s); at = hit(skull, v(0, y, z0) + out * 6, -out)
            if at is None:
                continue
            scale(hg, at, out, v(.2 * s, .0, 1), l, w, .3, .28, .14, hl, .7, .82)
    for z, x, l, w in ((-2.95, 0, 1.4, 1.0), (-2.1, -.6, 1.4, 1.0), (-2.1, .6, 1.4, 1.0), (-1.75, 0, 1.6, 1.1)):
        at = hit(skull, v(x, 9, z), -UP)
        scale(hg, at, v(x * .4, 1, -.2), v(x * .2, .1, 1), l, w, .36, .3, .14, hl, .7, .8)

    # HORNS: red at the root, gold at the point. The whole beast is built around them.
    stages = [parts("HornLow", RED, "Neon", on_head=True), hl, parts("HornTop", GOLD, "Neon", on_head=True)]
    six = [(np.cos(a), np.sin(a)) for a in -np.arange(7) * 2 * np.pi / 7 + .3]
    def horn(points, sizes, collar):
        points = [v(*p) for p in points]
        cuts = [(0, 3), (2, 5), (4, len(points))]
        for mesh, (a, b) in zip(stages, cuts):
            run, w = points[a:b], list(sizes[a:b])
            if a: # each hotter length grows out of a chipped socket in the one below
                w[0] *= .8
            tube(mesh, run, w, six, up=v(0, .5, 1), twist=.0)
        # Glass still clings to it in broken bands
        for k, size in collar:
            q = points[k]; along = unit(points[k + 1] - points[k - 1] if k else points[1] - points[0])
            X = unit(np.cross(along, v(.1, 0, 1))); Y = np.cross(X, along)
            for a in np.arange(6) * np.pi / 3 + k:
                out = X * np.cos(a) + Y * np.sin(a); r = sizes[k]
                long = size * (1.25 if round(a / (np.pi / 3) - k) % 2 else .8)
                hg.horn([q + out * r * .8 - along * .3, q + out * r * 1.16 + along * long * .35, q + out * r * .95 + along * long], [r * 1.05, r * 1.05, 0], .24, out)
    horn([(0, 2.5, -3.9), (0, 3.2, -4.75), (0, 4.0, -5.3), (0, 4.9, -5.55), (0, 5.75, -5.45), (0, 6.5, -5.1), (0, 7.15, -4.5)], [.74, .72, .62, .52, .42, .28, 0], ((1, .95),))
    horn([(0, 3.5, -3.1), (0, 4.0, -3.4), (0, 4.45, -3.55), (0, 4.9, -3.55), (0, 5.3, -3.45), (0, 5.65, -3.25)], [.5, .46, .38, .3, .2, 0], ((1, .6),))

    # EARS
    for s in (-1, 1):
        head.horn([v(.8 * s, 3.8, -1.7), v(1.45 * s, 4.75, -1.75), v(1.85 * s, 5.35, -1.6), v(2.0 * s, 6.0, -1.35)], [.5, .86, .72, 0], .34, v(.35 * s, 0, -1))
        muzzle.horn([v(1.2 * s, 4.35, -1.93), v(1.5 * s, 4.85, -1.95), v(1.8 * s, 5.35, -1.82), v(1.94 * s, 5.72, -1.6)], [.26, .5, .42, 0], .2, v(.35 * s, 0, -1))

    # LEGS: pillars with glass knee guards.
    def leg(name, x, z, back):
        pivot = v(x, 2.7, z)
        limb, plate, nail, seam = (Mesh(name + n, c, m, pivot=pivot) for n, c, m in (("", HIDE, "Stud"), ("Mid", GLASS, "Stud"), ("Claw", NAIL, "Stud"), ("Glow", ORANGE, "Neon")))
        bow = .16 if back else -.06
        tube(limb, [v(x - .35, 3.0, z), v(x, 2.3, z + bow), v(x + .1, 1.3, z + bow * 1.6), v(x + .1, .62, z), v(x + .1, 0, z - .06)], [(.9, .95), (.92, 1.02), (.7, .74), (.72, .78), (.88, .94)], BARREL, up=v(0, 0, -1))
        solid = copy(limb)
        for y, l, w, spread in ((2.6, 1.25, 1.15, (40, 100, 160)), (1.55, 1.0, .95, (0, 62, 124, 180))):
            for a in spread:
                d = radial(a); at = hit(solid, v(x + .05, y, z) + d * 5, -d)
                scale(plate, at, d, -UP, l, w, .3, .26, .12, seam, .7, .8)
        for a in (-52, 0, 52):
            d = radial(a); at = v(x + .1, 0, z - .06) + d * .72
            nail.horn([at + UP * .52 - d * .1, at + UP * .3 + d * .2, at + d * .3], [.44, .56, .56], .34, d)
        for m in (limb, plate, nail, seam):
            parts.pair(m)
    leg("LegFR", 1.35, -.95, False)
    leg("LegBR", 1.25, 1.6, True)

    # TAIL: a whip with a glass mace.
    pivot = v(0, 3.0, 2.4)
    tail, spark = parts("Tail", GLASS_MID, pivot=pivot), parts("TailGlow", ORANGE, "Neon", pivot=pivot)
    tube(tail, [v(0, 3.1, 2.1), v(0, 3.15, 2.9), v(.15, 2.75, 3.6), v(.3, 2.7, 4.2), v(.4, 3.1, 4.7)], [.44, .36, .28, .24, .2], up=UP)
    end = v(.4, 3.2, 4.8)
    for d, l in (((0, 1, .7), 1.5), ((.9, .5, .4), 1.05), ((-.9, .4, .5), 1.1), ((0, -.2, 1), 1.1), ((.1, -.9, .3), .85), ((0, .6, -1), .8)):
        crystal(tail, end - unit(d) * .2, end + unit(d) * l, .56, l)
    spark.loft([[end + UP * y + radial(a) * r for a in (150, 90, 30, -30, -90, -150)] for y, r in ((-.36, .2), (-.1, .44), (.16, .44), (.4, .2))])
    return drop(parts)
