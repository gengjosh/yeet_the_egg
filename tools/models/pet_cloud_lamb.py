"""Cloud Lamb: a small lamb inside a very big cloud.   python tools/models/pet_kit.py cloud_lamb"""
import numpy as np

from pet_clover_fox import unit
from pet_kit import Parts, drop, eyes, feather, radial, ring
from pet_magma_dragon import surface, tube
from sculpt import Mesh, v

NAME = "Cloud Lamb"
WHITE, PALE, SKY, DUSK = (255, 255, 255), (200, 227, 255), (140, 196, 255), (92, 150, 240)
SKIN, BLUSH = (255, 214, 186), (255, 146, 160)
GOLD, GOLD_LOW = (255, 194, 40), (222, 126, 24)
X, Y, Z = v(1, 0, 0), v(0, 1, 0), v(0, 0, 1)
NECK, HEAD_AT, HEAD_SIZE = v(0, 2.3, 0), v(0, .55, -1.5), 1.0


def puff(mesh, at, size, turn=0., sides=6, up=Y):
    """A chiselled ball of cloud: flat underneath, high-shouldered, uneven all round."""
    wide, high, deep = size if isinstance(size, tuple) else (size, size * .86, size)
    at = np.asarray(at, float)
    side = unit(np.cross(up, v(.13, .2, 1))); front = np.cross(side, up)
    rings = []
    for y, r in ((-.72, .62), (-.12, 1.02), (.5, .84), (.95, .34)):
        rings.append([at + up * (y + (.09 if i % 2 else -.05)) * high + (side * np.cos(a) * wide + front * np.sin(a) * deep) * r * (1.07 if i % 2 else .93)
                      for i, a in enumerate(turn + y * .5 + np.arange(sides) * 2 * np.pi / sides)])
    mesh.skin(rings)


def curl(mesh, at, x, y, r, width, thick, turns=1.4, start=0., grow=.24, steps=9):
    """A flat spiral ribbon that winds into `at`; x and y are the plane it lies in."""
    at, x, y = np.asarray(at, float), unit(x), unit(y)
    face = np.cross(x, y)
    path = []
    for k in range(steps + 1):
        t = k / steps
        a = start + t * turns * 2 * np.pi
        path.append(at + (x * np.cos(a) + y * np.sin(a)) * r * (1 - t * (1 - grow)))
    tube(mesh, path, [(thick * (.75 + .25 * np.sin(np.pi * k / steps)), width * (.55 + .45 * np.sin(np.pi * min(k / steps * 1.6, 1)))) if k < steps else (thick * .4, width * .4) for k in range(steps + 1)],
         [(-1, -.4), (-.5, .9), (.5, .9), (1, -.4), (0, -1)], up=face + x * .01)


def build():
    parts = Parts()

    # FLEECE: a cloud in four tiers, blue shade below, white crowns on top.
    low, body, belly, top = parts("BodyLow", DUSK), parts("Body", PALE), parts("Belly", SKY), parts("Fleece", WHITE)
    low.skin([[v(np.cos(a) * w, y, .35 + np.sin(a) * d) for a in np.arange(8) * np.pi / 4 + .39] for y, w, d in ((1.0, .7, 1.0), (1.4, 1.15, 1.55), (2.3, 1.2, 1.6), (3.1, .8, 1.1))])
    def tier(mesh, y, wide, deep, count, size, shift=0., z=.35):
        for i in range(count):
            a = (i + shift) * 2 * np.pi / count
            k = size * (1.1 if i % 3 == 0 else .92 if i % 3 == 1 else 1.)
            puff(mesh, v(np.sin(a) * wide, y + (.1 if i % 2 else -.06), z - np.cos(a) * deep), (k, k * .82, k), i * 1.3)
    tier(belly, 1.34, .92, 1.3, 8, .62, .5)
    tier(body, 1.98, 1.24, 1.62, 9, .74)
    tier(top, 2.72, 1.0, 1.3, 7, .78, .5)
    tier(top, 3.3, .42, .62, 3, .7, .15, .55)
    # Two loose curls of wind on each flank, so the side is not only bumps
    for s in (-1, 1):
        curl(low, v(1.8 * s, 2.14, .8), v(0, .2, 1), v(0, 1, -.1), .5, .17, .2, start=.4)
        curl(low, v(1.62 * s, 1.85, -.45), v(0, .1, -1), v(0, 1, 0), .34, .13, .18, start=.2)

    # LEGS: short and sturdy, a cuff of cloud over split golden hooves.
    def leg(name, x, z):
        at = v(x, 1.5, z)
        limb, cuff, hoof = Mesh(name, SKIN, pivot=at), Mesh(name + "Mid", WHITE, pivot=at), Mesh(name + "Low", GOLD, pivot=at)
        tube(limb, [at + Y * .25, v(x, 1.0, z), v(x, .3, z)], [(.34, .36), (.31, .33), (.27, .29)], up=v(0, 0, -1))
        for i in range(4):
            a = i * np.pi / 2 + .5
            puff(cuff, v(x + np.sin(a) * .23, .86 + .06 * (i % 2), z - np.cos(a) * .25), (.31, .27, .31), i)
        for s in (-1, 1):
            f = v(x + .18 * s, 0, z - .03)
            loop = lambda y, k, front: [f + v(a * k, y, b * k - (front if b < 0 else 0)) for a, b in ((-.17, -.2), (0, -.38), (.17, -.2), (.2, .2), (0, .32), (-.2, .2))][::-1]
            hoof.loft([loop(0, 1.1, .1), loop(.2, 1.05, .05), loop(.5, .74, 0)])
        parts.pair(limb); parts.pair(cuff); parts.pair(hoof)
    leg("LegFR", .68, -.62)
    leg("LegBR", .74, 1.3)

    # TAIL: a little cloud of its own that trails two more.
    pivot = v(0, 2.3, 1.85)
    tail, tip = parts("Tail", WHITE, pivot=pivot), parts("TailLow", SKY, pivot=pivot)
    puff(tip, v(0, 2.2, 2.2), .5, .3)
    puff(tail, v(0, 2.55, 2.55), .56, .9)
    puff(tail, v(.16, 3.05, 2.86), .38, .2)
    puff(tip, v(.02, 3.45, 3.0), .22, .2)

    # HEAD
    head = parts("Head", SKIN, on_head=True)
    head.loft([ring(2.1, .62, .62, .6), ring(2.42, 1.14, 1.06, .95, lift=[-.05, -.08, .1, -.04, -.1]), ring(2.95, 1.42, 1.2, 1.1, lift=[.02, -.12, .1, -.1, .1]),
               ring(3.6, 1.28, 1.14, 1.1, lift=[.05, .08, -.1, .1, -.1]), ring(4.0, .8, .7, .8)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    eyes(parts, skull, (.7, 3.06, -1.0), 27, 1.06, rim=WHITE, iris=(30, 104, 226), light=(120, 220, 255))
    # A short soft muzzle with a heart of a nose, and rosy cheeks.
    muzzle, rose = parts("Muzzle", (255, 240, 224), on_head=True), parts("Nose", BLUSH, on_head=True)
    snout = lambda z, w, t, m, b: [v(-w * .55, t, z), v(-w, m, z), v(-w * .6, b, z), v(w * .6, b, z), v(w, m, z), v(w * .55, t, z)]
    muzzle.skin([snout(-.8, .6, 2.86, 2.5, 2.16), snout(-1.3, .52, 2.8, 2.48, 2.18), snout(-1.56, .34, 2.68, 2.46, 2.26)])
    rose.skin([[v(x * k, 2.64 + y * k, z) for x, y in ((-.24, .12), (-.18, -.05), (0, -.2), (.18, -.05), (.24, .12), (0, .06))] for z, k in ((-1.42, .8), (-1.62, 1.), (-1.72, .66))])
    for s in (-1, 1):
        d = radial(56 * s)
        at = surface(skull, v(0, 2.6, 0), d)
        side = unit(np.cross(d, Y))
        rose.plate((at, side, Y, d), [(-.22, 0), (-.12, .14), (.12, .14), (.22, 0), (.12, -.13), (-.12, -.13)], -.1, .06, .8)
    # CAP: the fleece spills over the brow, in two tones, and rises to a whipped peak.
    cap, shade = parts("Cap", WHITE, on_head=True), parts("CapLow", PALE, on_head=True)
    for i, (a, y, r, k) in enumerate(((0, 4.02, .92, .52), (38, 3.96, 1.02, .5), (-38, 3.96, 1.02, .5), (80, 3.7, 1.22, .56), (-80, 3.7, 1.22, .56), (124, 3.5, 1.1, .64), (-124, 3.5, 1.1, .64), (180, 3.45, 1.02, .72),
                                      (150, 2.75, .95, .62), (-150, 2.75, .95, .62), (104, 2.75, 1.12, .5), (-104, 2.75, 1.12, .5))):
        d = radial(a)
        puff(shade if y < 3.8 else cap, d * r + v(0, y, 0), (k, k * .84, k), i * .8)
    for x, y, z, k in ((.34, 4.42, .1, .6), (-.36, 4.38, .3, .6), (0, 4.4, -.42, .5), (.08, 4.84, .12, .5), (.38, 5.2, .1, .36), (.74, 5.18, .02, .24)):
        puff(cap, v(x, y, z), (k, k * .86, k), x * 5)
    # HORNS: tiny golden snails.
    horn, band = parts("Horns", GOLD, on_head=True), parts("HornsLow", GOLD_LOW, on_head=True)
    for s in (-1, 1):
        at = v(1.5 * s, 4.0, -.42)
        curl(horn, at, v(.78 * s, .1, .62), v(0, 1, 0), .5, .2, .24, turns=1.35, start=2.5)
    # EARS: soft leaves that droop.
    base = v(1.18, 3.28, .1)
    ear, inner = Mesh("EarR", SKIN, on_head=True, pivot=base), Mesh("EarRBelly", BLUSH, on_head=True, pivot=base)
    way = v(1.2, -.5, .12)
    ear.horn([base - way * .2, base + way * .4 + Y * .14, base + way * .8 + Y * .08, base + way * 1.2 - Y * .1], [.4, .66, .5, 0], .2, v(.1, .5, -1))
    inner.horn([base + way * .16 + v(0, .04, -.1), base + way * .5 + v(0, .1, -.2), base + way * 1.0 + v(0, -.02, -.1)], [.2, .38, 0], .1, v(.1, .5, -1))
    parts.pair(ear); parts.pair(inner)

    # A golden bell under the chin.
    at = v(0, 2.0, -1.98)
    bell = lambda y, r: [at + v(np.cos(a) * r, y, np.sin(a) * r) for a in np.arange(6) * np.pi / 3]
    gold, dark = parts("Bell", GOLD), band
    gold.skin([bell(.34, .12), bell(.2, .27), bell(-.12, .33), bell(-.3, .44), bell(-.36, .3)])
    for m in parts:
        if m.on_head and m is not dark:
            m.tris = [(t - NECK) * HEAD_SIZE + NECK + HEAD_AT for t in m.tris]
            m.pivot = None if m.pivot is None else (m.pivot - NECK) * HEAD_SIZE + NECK + HEAD_AT
    if not dark.tris:
        parts.remove(dark)
    return drop(parts)
