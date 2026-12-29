"""Magma Toad: a crust of cracked rock over a belly full of lava, and a mouth that never shuts.   python tools/models/pet_kit.py magma_toad"""
import numpy as np

from pet_clover_fox import bib
from pet_ember_gecko import HEX, copy, spot
from pet_kit import Parts, drop, eyes, hit, radial, ring
from pet_magma_dragon import scale, tube, unit
from sculpt import Mesh, v

NAME = "Magma Toad"
GIANT = True
DARK, ROCK, PALE = (74, 46, 78), (118, 78, 112), (166, 122, 146)
LAVA, HOT, MOLTEN = (255, 106, 20), (255, 214, 66), (222, 62, 22)
CREAM, MOUTH, TONGUE = (255, 206, 128), (110, 22, 34), (255, 94, 96)
UP = v(0, 1, 0)


def crust(meshes, under, middle, rows, high=.2, gap=.86, wobble=.16, skip=None, seed=1, sink=.12, dome=.5):
    """Covers `under` in thick rock plates with gaps between them, seen from `middle`.
    rows: (lowest degrees up, highest, plates around). Odd rows are shifted half a plate."""
    middle, under = np.asarray(middle, float), under if isinstance(under, list) else [under]
    def way(a, e):
        # The same corner always moves the same way, so neighbours still fit together.
        h = np.sin(np.array([a, e]) @ np.array([[12.9898, 39.346], [78.233, 11.135]]) + seed) * 43758.5453
        h = (h - np.floor(h) - .5) * wobble
        a, e = a + h[0] * 60, np.radians(min(e + h[1] * 40, 90))
        return radial(a) * np.cos(e) + UP * np.sin(e)
    for r, (lo, hi, n) in enumerate(rows):
        step, bite = 360 / n, (hi - lo) * .16
        for i in range(n):
            a, e = (i + r % 2 * .5) * step, (lo + hi) / 2
            if skip and skip((a + 180) % 360 - 180, e):
                continue
            spots = [(a - step / 2, lo + bite), (a, lo - bite), (a + step / 2, lo + bite), (a + step / 2, hi - bite), (a, hi + bite), (a - step / 2, hi - bite)]
            pts = [hit(under, middle + way(round(p, 3) % 360, round(q, 3)) * 9, -way(round(p, 3) % 360, round(q, 3))) for p, q in spots]
            if any(p is None for p in pts):
                continue
            mid = np.mean(pts, axis=0); out = unit(np.cross(pts[2] - pts[0], pts[4] - pts[0]))
            out = out if np.dot(out, mid - middle) > 0 else -out
            thick = high * (.8 + .5 * abs(np.sin(i * 2.4 + r * 1.7 + seed)))
            loop = lambda k, h: [mid + (p - mid) * k + out * h for p in pts]
            rings = [loop(gap * .96, -sink), loop(gap, thick * .55), loop(gap * .74, thick)]
            if sum(np.dot(np.cross(a - mid, b - mid), out) for a, b in zip(pts, pts[1:] + pts[:1])) < 0:
                rings = [l[::-1] for l in rings]
            meshes[(i * 7 + r * 3 + i // 2) % len(meshes)].loft(rings)


def bubble(shell, core, at, out, r):
    """A lava blister in a cracked collar, about to pop."""
    out = unit(out); side = unit(np.cross(out, v(.2, .1, 1))); up = np.cross(out, side)
    loop = lambda k, h, t=0.: [at + out * h * r + (side * np.cos(a + t) + up * np.sin(a + t)) * r * k for a in np.arange(7) * 2 * np.pi / 7]
    shell.loft([loop(1.5, -.5), loop(1.42, .12, .1), loop(1.12, .42, .2), loop(.8, .3, .2)])
    core.loft([loop(.86, .1), loop(1.0, .62, .2), loop(.86, 1.06, .3), loop(.42, 1.36, .4)])


def build():
    parts = Parts()

    # BODY: a molten lump, all but hidden by its crust.
    body = parts("Body", MOLTEN)
    bz = .75
    body.loft([ring(.35, 1.7, 1.4, 1.5, bz), ring(.9, 2.5, 2.1, 2.2, bz), ring(1.9, 2.72, 2.2, 2.5, bz), ring(2.9, 2.4, 1.9, 2.3, bz), ring(3.7, 1.7, 1.4, 1.7, bz), ring(4.1, .8, .7, .8, bz)])
    trunk = copy(body)
    low, rock, pale = parts("CrustLow", DARK), parts("Crust", ROCK), parts("CrustTop", PALE)
    heart = v(0, 1.7, bz)
    front = lambda a, e: abs(a) < 48
    crust([low, rock], trunk, heart, [(-28, 4, 13), (4, 34, 12)], .26, .88, skip=front)
    crust([rock, rock, pale], trunk, heart, [(4, 34, 12), (34, 64, 9)][1:], .3, .88, skip=lambda a, e: abs(a) < 30, seed=4)
    crust([pale], trunk, heart, [(62, 86, 5)], .3, .86, seed=2)
    glow = parts("Blisters", HOT, "Neon")
    solid = copy(body, low, rock, pale)
    for x, y, z, r in ((0, 1.0, .7, .52), (.95, .9, .25, .4), (-1.0, .85, .3, .44), (1.0, .55, .95, .42), (-.95, .5, 1.0, .36), (0, .45, 1.1, .46), (1.2, .15, .55, .32), (-1.2, .2, .5, .34)):
        out = unit(v(x, y, z)); bubble(low, glow, hit(solid, heart + out * 9, -out) - out * .12, out, r)

    # BELLY: a swollen, glowing throat sac above cream plates.
    belly = parts("Belly", CREAM)
    for top, hem, span, points, out in ((1.1, .42, 40, 4, .12), (1.65, .95, 46, 5, .2), (2.1, 1.45, 48, 5, .28)):
        bib(belly, trunk, v(0, 0, bz), top, hem, span, points, .3, out)

    # HEAD: most of it is mouth.
    hz = -1.2
    jaw_open = lambda y, k, f=1.: ring(y, 2.62 * k, 2.0 * k * f, 1.5 * k, hz, lift=[-.62, -.5, .05, .4, .5])
    lid_open = lambda y, k, f=1.: ring(y, 2.62 * k, 2.05 * k * f, 1.5 * k, hz, lift=[.5, .42, -.06, -.3, -.36])
    head, jaw = parts("Head", MOLTEN, on_head=True), parts("Jaw", MOLTEN, on_head=True)
    jaw.loft([ring(1.05, 1.0, .8, .7, hz), ring(1.42, 2.0, 1.5, 1.2, hz, lift=[-.2, -.15, 0, .1, .1]), jaw_open(2.42, 1.), jaw_open(2.62, .93), jaw_open(2.5, .8)])
    head.loft([lid_open(3.0, .8), lid_open(2.92, .97), ring(3.75, 2.4, 1.75, 1.45, hz, lift=[.12, .1, 0, 0, 0]), ring(4.35, 1.7, 1.15, 1.1, hz), ring(4.62, .8, .5, .6, hz)])
    skull = copy(head)
    # Inside: a dark throat, a pool of lava, a thick tongue, drips over the lip.
    throat = parts("Mouth", MOUTH, on_head=True)
    throat.loft([ring(2.0, 1.9, .7, 1.0, hz), ring(3.5, 1.9, .8, 1.0, hz)])
    pool = parts("Pool", LAVA, "Neon", on_head=True)
    pool.loft([jaw_open(2.2, .72), jaw_open(2.46, .86)])
    tongue = parts("Tongue", TONGUE, on_head=True)
    tongue.horn([v(0, 2.35, -1.6), v(.05, 2.5, -2.4), v(.12, 2.3, -3.05), v(.2, 1.92, -3.5), v(.22, 1.5, -3.5)], [1.0, 1.3, 1.24, 1.0, .5], .34, UP + v(0, 0, -.35))
    chin = copy(jaw)
    for a, y, l, w in ((-31, 1.95, .62, .6), (34, 1.97, .85, .66), (52, 2.1, .42, .44)):
        # Each one starts in the pool, folds over the lip and clings to the chin
        d = radial(a)
        cling = lambda h: hit(chin, v(0, h, hz) + d * 6, -d) + d * .1
        lip = cling(y - .1)
        pool.horn([lip + UP * .3 - d * .7, lip + UP * .3 - d * .1, lip + d * .08, cling(y - l * .55) + d * .06, cling(y - l) + d * .04], [w, w * 1.05, w * .8, w * .62, w * .85], .3, d + UP * .6)
    # Lower tusks of stone, a chunky lip of slabs above
    horn = parts("Tusks", CREAM, on_head=True)
    for s in (-1, 1):
        for a, h, w in ((66, .8, .56),):
            d = radial(a * s); p = v(0, 2.15 + (a - 52) * .012, hz) + v(d[0] * 2.4, 0, d[2] * 1.85)
            horn.horn([p - UP * .3, p + UP * h * .4 + d * .1, p + UP * h - d * .05], [w, w, 0], w * .8, d)
    hlow, hrock, hpale = (parts(n, c, on_head=True) for n, c in (("HeadLow", DARK), ("HeadCrust", ROCK), ("HeadTop", PALE)))
    middle = v(0, 3.0, hz)
    crust([hrock, hpale, hrock], skull, middle, [(3, 30, 14)], .22, .9, .06, seed=6, skip=lambda a, e: abs(a) < 60)
    crust([hrock, hpale], skull, middle, [(17, 33, 16)], .22, .9, .05, seed=6, skip=lambda a, e: abs(a) > 60)
    crust([hpale, hrock], skull, middle, [(5, 31, 14), (31, 58, 11), (58, 84, 6)][1:], .24, .88, .1, seed=8)
    # The chin glows between cream slabs; behind the corners of the mouth they turn to rock
    crust([horn], chin, v(0, 2.35, hz), [(-58, -39, 12), (-39, -21, 14)], .18, .92, .04, skip=lambda a, e: abs(a) > 72, seed=3)
    crust([hlow, hrock], chin, v(0, 2.35, hz), [(-46, -10, 11)], .18, .9, .06, skip=lambda a, e: not 72 < abs(a) < 125, seed=3)

    # EYES: on two boulders, lids half down. It has seen worse.
    for s in (-1, 1):
        d = radial(20 * s); c = v(1.42 * s, 4.75, -1.75)
        tube(head, [c - d * 1.1 - UP * .15, c - d * .6, c, c + d * .4, c + d * .6], [.5, .86, .98, .9, .7], shape=[(.42, .96), (.96, .4), (1., -.42), (.4, -1.), (-.4, -1.), (-1., -.42), (-.96, .4), (-.42, .96)])
        side = radial(20 * s + 90) * s
        crust([hlow, hrock], [(lambda m: (tube(m, [c - d * 1.1 - UP * .15, c - d * .6, c, c + d * .4], [.5, .86, .98, .9]), m)[1])(Mesh('', 0))], c - d * .2, [(-22, 28, 7)], .16, .88, .06, skip=lambda a, e: abs(a - 20 * s) < 50, seed=5)
        hlow.horn([c + d * .56 - side * 1.12 + UP * .42, c + d * .74 - side * .4 + UP * .66, c + d * .7 + side * .4 + UP * .74, c + d * .25 + side * 1.3 + UP * .72], [.42, .66, .66, .3], .46, d + UP * .5)
        for x, l, w in ((-.55, 1.0, .8), (.1, 1.25, .95), (.72, .95, .75)):
            root = c + side * x + UP * .82 + d * .25
            hpale.horn([root + d * .3 - UP * .12, root - d * l * .4 + UP * .22, root - d * l * 1.2 - UP * .1], [w * .8, w, w * .4], .34, UP + side * x * .6)
        hrock.horn([c + d * .5 - side * .9 - UP * .62, c + d * .66 - UP * .92, c + d * .5 + side * .95 - UP * .6], [.24, .4, .24], .3, d - UP * .4)
        # Nostrils that smoke
        n = unit(v(.22 * s, .5, -1)); p = hit(copy(head, hrock, hpale), v(.42 * s, 3.72, -2.6) + n * 4, -n)
        bubble(hlow, hlow, p - n * .1, n, .15)
    sockets = copy(head)
    eyes(parts, sockets, (1.42, 4.72, -1.75), 20, 1.24, rim=HOT, iris=(28, 132, 70), light=(176, 240, 84))
    hglow = parts("HeadBlisters", HOT, "Neon", on_head=True)
    cap = copy(head, hrock, hpale)
    for x, y, z, r in ((0, 1.25, .1, .36), (.62, 1.0, .75, .26), (-.6, 1.0, .7, .3), (1.9, .55, .1, .27), (-1.95, .6, -.05, .25)):
        out = unit(v(x, y, z)); bubble(hlow, hglow, hit(cap, middle + out * 9, -out) - out * .08, out, r)

    # LEGS: molten limbs in stone sleeves, on broad stone hands.
    def foot(mesh, knobs, at, turn, k, spread=(-62, -21, 21, 62)):
        at = v(*at)
        mesh.loft([[at + UP * y + radial(a) * r * k for a in (150, 90, 30, -30, -90, -150)] for y, r in ((0, .72), (.3 * k, .8), (.62 * k, .5))])
        for a in spread:
            d = radial(turn + a)
            mesh.horn([at + UP * .24 * k + d * .3 * k, at + d * .95 * k + UP * .26 * k, at + d * 1.42 * k + UP * .2 * k], [.5 * k, .56 * k, .46 * k], .36 * k, UP)
            tip = at + d * 1.42 * k + UP * .22 * k
            knobs.horn([tip - d * .22 * k, tip + d * .06 * k + UP * .06, tip + d * .36 * k, tip + d * .52 * k - UP * .1 * k], [.5 * k, .76 * k, .66 * k, .3 * k], .44 * k, UP)
    def limb(name, path, sizes, at, turn, k):
        pivot = v(*path[0])
        flesh, stone, mitt = (Mesh(name + n, c, pivot=pivot) for n, c in (("", MOLTEN), ("Mid", ROCK), ("Low", DARK)))
        path = [v(*p) for p in path]
        inward = path[0] + (path[0] - path[1]) * .3
        tube(flesh, [inward] + path[1:], [s * .9 for s in sizes], up=v(0, 0, -1))
        for i, (a, b) in enumerate(zip(path, path[1:])): # a ring of slabs round every bone
            along = unit(b - a); X = unit(np.cross(along, v(.1, .2, 1))); Y = np.cross(X, along)
            hold = copy(flesh)
            for q in np.arange(5) * 2 * np.pi / 5 + i * .6:
                out = X * np.cos(q) + Y * np.sin(q)
                mid = a * .62 + b * .38
                p = hit(hold, mid + out * 5, -out)
                if p is not None:
                    scale(stone, p - along * .5, out, along, np.linalg.norm(b - a) * .95, sizes[i] * 1.25, .34, .1, .14, blunt=.8, point=.8)
        foot(mitt, stone, at, turn, k)
        for m in (flesh, stone, mitt):
            parts.pair(m)
    limb("LegFR", [(1.75, 2.0, -.5), (2.75, 1.5, -1.2), (2.85, .35, -1.75)], [.72, .7, .56], (2.85, 0, -1.8), 22, .92)
    limb("LegBR", [(1.9, 1.5, 1.3), (3.3, 2.0, .75), (3.5, .95, 1.75), (3.3, .3, 1.3)], [.95, 1.05, .8, .55], (3.35, 0, 1.0), 48, 1.05)
    return drop(parts)
