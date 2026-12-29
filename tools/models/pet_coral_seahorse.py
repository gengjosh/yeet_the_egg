"""Coral Seahorse: a proud little seahorse with a living coral crest and a tail curled like a spring.

python tools/models/pet_kit.py coral_seahorse
"""
import numpy as np

from pet_clover_fox import bib, curve
from pet_kit import Parts, drop, eyes, feather, hit, radial, ring
from pet_magma_dragon import BARREL, STONE, scale, surface, tube, unit
from sculpt import Mesh, v

NAME = "Coral Seahorse"
ROSE, BLUSH, WINE = (255, 98, 116), (255, 150, 136), (204, 46, 92)
CREAM = (255, 242, 204)
CORAL, POLYP = (255, 176, 36), (255, 238, 140)
NECK, SIZE = v(0, 3.15, 0), .92
AQUA, AQUA_LOW = (60, 220, 206), (22, 150, 178)


def coral(stem, tips, path, width, end=1.25):
    """One arm of coral: a knobbly tapering stalk with a blunt, bright tip."""
    path = [np.asarray(p, float) for p in path]
    n = len(path)
    up = v(.15, .1, 1) if abs(unit(path[-1] - path[0])[2]) < .8 else v(0, 1, .1)
    tube(stem, path, [width * (1 - .38 * k / (n - 1)) * (1.08 if k % 2 else 1) for k in range(n)], STONE, up=up, twist=.3)
    d, w = unit(path[-1] - path[-2]), width * .62 * end
    tube(tips, [path[-1] - d * w * .8, path[-1] + d * w * .6, path[-1] + d * w * 1.8], [w * .95, w * 1.18, w * .5], STONE, up=up, twist=.25)


def antler(stem, tips, root, way, side, size, width):
    """A forked branch: one main arm that bends, and two that leave it."""
    root, way, side = np.asarray(root, float), unit(way), np.asarray(side, float)
    a = root + way * size * .42 + side * size * .1
    b = a + unit(way + side * .7) * size * .5
    coral(stem, tips, [root - way * width, a, b], width)
    coral(stem, tips, [root + way * size * .3, a + unit(way - side * .9) * size * .22, a + unit(way * 1.2 - side * .8) * size * .42], width * .78)
    coral(stem, tips, [a, a + unit(way * .4 + side * 1.3) * size * .2, a + unit(way * .7 + side * 1.2) * size * .36], width * .66)


def build():
    parts = Parts()
    # BODY: a puffed chest that narrows to the hips; every ring of armour stands proud.
    low, body = parts("BodyLow", WINE), parts("Body", ROSE)
    body.loft([ring(1.05, .52, .5, .5, .3), ring(1.5, .92, .92, .84, .12, lift=[.04, -.06, .06, -.04, .05]), ring(2.05, 1.22, 1.28, 1.0, 0, lift=[-.05, .08, -.08, .08, -.05]),
               ring(2.6, 1.1, 1.08, .9, 0, lift=[.05, -.05, .08, -.06, .05]), ring(3.05, .74, .7, .72, .05), ring(3.4, .66, .62, .66, .05)])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    down = v(0, -1, 0)
    top = parts("BodyTop", BLUSH)
    for y, angles, mesh, l, w, lift in ((1.4, (92, 124, 236, 268), low, .8, .74, .34), (1.95, (80, 110, 142, 218, 250, 280), body, .85, .78, .38), (2.45, (94, 126, 234, 266), top, .82, .74, .4), (2.9, (78, 112, 146, 214, 248, 282), body, .74, .66, .34)):
        for a in angles:
            out = radial(a)
            scale(mesh, surface(trunk, v(0, y, 0), out), out, down, l, w, .22, lift)
    # BELLY: four hems of cream plates.
    belly = parts("Belly", CREAM)
    for t, hem, span, n, cut, out in ((1.6, 1.16, 40, 2, .2, .14), (2.02, 1.36, 50, 3, .24, .22), (2.45, 1.78, 52, 3, .24, .28), (2.9, 2.2, 46, 3, .24, .36)):
        bib(belly, trunk, v(0, 0, 0), t, hem, span, n, cut, out)

    # TAIL: ringed, longer than the body, wound up under it.
    pivot = v(0, 1.35, .35)
    path = [(0, 1.8, .15), (0, 1.25, .62), (0, .5, .98), (0, -.3, .78), (0, -.66, .05), (0, -.42, -.75), (0, .22, -.98), (0, .64, -.5), (0, .42, -.02), (0, .06, -.12)]
    tail, rings_, spikes = parts("Tail", ROSE, pivot=pivot), parts("TailLow", WINE, pivot=pivot), parts("TailTip", CORAL, pivot=pivot)
    last = len(path) - 1
    X = v(1, 0, 0)
    size = lambda t: .86 * (1 - .8 * (t / last) ** .85) + .03
    loops = []
    for k, t in enumerate(np.linspace(0, last, 23)):
        way = unit(curve(path, min(t + .05, last)) - curve(path, max(t - .05, 0)))
        r = size(t) * (1.1 if k % 2 else .86)
        loops.append([curve(path, t) + X * x * r + np.cross(way, X) * y * r for x, y in BARREL])
    tail.skin(loops)
    for t in np.arange(.7, 5.2, .8):
        # Dark saddles on the outside of the bend, with a coral thorn on every other one
        way = unit(curve(path, t + .05) - curve(path, t - .05))
        out = -np.cross(way, X)
        out = out if np.dot(out, curve(path, t) - v(0, .1, 0)) > 0 else -out
        at = curve(path, t) + out * size(t) * .8
        scale(rings_, at, out, way, size(t) * 1.5, size(t) * 1.7, .16, .4)
        for s in (-1, 1):
            side = unit(X * s + out * .35)
            scale(rings_, curve(path, t + .3) + side * size(t) * .78, side, way, size(t) * 1.2, size(t) * 1.1, .14, .4)
    for t in (1.1, 1.9):
        way = unit(curve(path, t + .05) - curve(path, t - .05))
        out = -np.cross(way, X)
        out = out if np.dot(out, curve(path, t) - v(0, .1, 0)) > 0 else -out
        p = curve(path, t) + out * size(t) * .7
        spikes.horn([p, p + out * .3 + way * .1, p + out * .62 + way * .36], [.34, .3, 0], .15, X)

    # HEAD: wide cheeks and a long trumpet of a nose.
    first = len(parts)
    head = parts("Head", ROSE, on_head=True)
    head.loft([ring(3.1, .66, .6, .6), ring(3.4, 1.22, 1.06, .98, lift=[-.05, -.12, .12, -.04, -.1]), ring(3.9, 1.56, 1.2, 1.14, lift=[.02, -.14, .1, -.12, .1]),
               ring(4.48, 1.34, 1.16, 1.12, lift=[.06, .1, -.1, .12, -.1]), ring(4.95, .86, .74, .8), ring(5.1, .45, .4, .45)])
    snout, tip = parts("Muzzle", BLUSH, on_head=True), parts("MuzzleTip", CREAM, on_head=True)
    tube(snout, [(0, 3.7, -.8), (0, 3.62, -1.3), (0, 3.56, -1.72), (0, 3.55, -2.1), (0, 3.58, -2.36)], [(.56, .46), (.42, .36), (.3, .28), (.31, .29), (.46, .4)], BARREL)
    tube(tip, [(0, 3.57, -2.2), (0, 3.58, -2.42), (0, 3.59, -2.56)], [(.44, .38), (.5, .44), (.38, .32)], BARREL)
    hole = parts("Mouth", WINE, on_head=True)
    tube(hole, [(0, 3.58, -2.4), (0, 3.59, -2.6)], [(.24, .19), (.2, .16)], BARREL)
    snout.horn([v(0, 4.5, -1.0), v(0, 4.16, -1.24), v(0, 3.86, -1.5)], [.42, .4, .2], .16, v(0, .6, -1))
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    eyes(parts, head, (.72, 3.98, -1.05), 30, 1.0, rim=CREAM, iris=(18, 128, 150), light=(96, 240, 214))
    # Heavy, dreamy lids
    lids = parts("HeadLow", WINE, on_head=True)
    for s in (-1, 1):
        lids.horn([v(.3 * s, 4.62, -1.2), v(.72 * s, 4.72, -1.2), v(1.2 * s, 4.48, -.92), v(1.66 * s, 4.3, -.42)], [.14, .26, .28, 0], .18, v(.3 * s, .4, -1))
        # Cheek frills
        for a, y, dy, l in ((82, 3.62, -.25, .9), (100, 3.95, .15, .95), (116, 3.5, -.6, .85)):
            feather(lids if a == 100 else head, skull, a * s, y, radial((a + 50) * s) + v(0, dy, 0), l, .62, .2, .36, blunt=.8)
    for a in (150, 180, 210):
        feather(lids, skull, a, 3.6, down, .8, .72, .2, .32)
        feather(head, skull, a, 4.3, down + radial(a) * .2, .85, .76, .2, .34)

    # CREST: a whole little reef instead of hair.
    stem, tips = parts("Crest", CORAL, on_head=True), parts("CrestTip", POLYP, on_head=True)
    antler(stem, tips, (0, 4.9, -.35), v(0, 1, -.1), v(.7, 0, .1), 1.3, .36)
    for s in (-1, 1):
        antler(stem, tips, (.62 * s, 4.75, -.1), v(1.05 * s, 1, 0), v(-.35 * s, .55, .25), 1.3, .32)
    antler(stem, tips, (0, 4.7, .55), v(0, .8, 1), v(-.7, .1, 0), 1.25, .32)
    for m in parts[first:]:
        m.tris = [(t - NECK) * v(1.3, 1.22, 1.22) + NECK + v(0, -.3, 0) for t in m.tris]

    # Coral grows down the back too, round the fin.
    back, buds = parts("Coral", CORAL), parts("CoralTip", POLYP)
    for y, x, l, w in ((1.75, .45, 1.0, .22), (1.75, -.45, 1.1, .22)):
        out = unit(v(x, 0, 1))
        at = surface(trunk, v(0, y, 0), out)
        antler(back, buds, at, out + v(x * .8, .5, 0), v(np.sign(x) * .5, .5, 0), l, w)
    # The fin: rays and skin like a fan, on the back.
    fin, ray = parts("Fin", AQUA), parts("FinLow", AQUA_LOW)
    root = v(0, 2.4, .7)
    for k, a in enumerate((-46, -23, 0, 23, 46)):
        d = v(0, np.sin(np.radians(a + 14)), np.cos(np.radians(a + 14)))
        l = 1.9 - abs(a) * .01
        fin.horn([root + d * .05, root + d * l * .6, root + d * l], [.3, .66, 0], .13, X)
        if k < 4:
            e = v(0, np.sin(np.radians(a + 25)), np.cos(np.radians(a + 25)))
            ray.horn([root + e * .05, root + e * l * .55, root + e * l * .78], [.3, .56, 0], .19, X)

    # SIDE FINS that flutter like a hummingbird's wings.
    pivot = v(1.0, 2.55, -.1)
    wing, web = Mesh("WingR", AQUA, pivot=pivot), Mesh("WingRLow", AQUA_LOW, pivot=pivot)
    face = unit(v(.35, .1, -1))
    for k, (a, l) in enumerate(((40, 1.45), (14, 1.75), (-14, 1.65), (-42, 1.3))):
        d = v(np.cos(np.radians(a)), np.sin(np.radians(a)), .42)
        o = v(.92, 2.55 - k * .04, .0)
        wing.horn([o, o + d * l * .55, o + d * l], [.3, .56, 0], .15, face)
        if k < 3:
            e = v(np.cos(np.radians(a - 14)), np.sin(np.radians(a - 14)), .42)
            web.horn([o, o + e * l * .5, o + e * l * .8], [.3, .5, 0], .2, face)
    parts.pair(wing); parts.pair(web)
    # Built large, then shrunk to fit.
    for m in parts:
        m.tris = [t * SIZE for t in m.tris]
        m.pivot = None if m.pivot is None else m.pivot * SIZE
    return drop(parts)
