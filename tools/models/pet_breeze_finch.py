"""Breeze Finch: a round little bird the wind never stops combing.   python tools/models/pet_kit.py breeze_finch"""
import numpy as np

from pet_clover_fox import bib, unit
from pet_kit import Parts, drop, eyes, feather, radial, ring
from pet_magma_dragon import surface, tube
from sculpt import Mesh, v

NAME = "Breeze Finch"
DEEP, TEAL, MINT, WHITE = (20, 118, 176), (28, 190, 196), (132, 244, 214), (246, 255, 252)
BEAK, BEAK_LOW = (255, 186, 44), (240, 118, 36)
Y = v(0, 1, 0)


def whorl(mesh, root, x, y, size, begin, turns, width, thick, close=.16, steps=12, lean=0., start=.7, lead=None):
    """A curl of wind: leaves `root`, sweeps round and winds up to a point.
    x and y span its plane, `begin` is the angle it starts from, `lean` pushes the middle sideways."""
    x, y = unit(x), unit(y)
    face = unit(np.cross(x, y))
    at = lambda a, r: (x * np.cos(a) + y * np.sin(a)) * r * size
    root = np.asarray(root, float)
    path, sizes = ([], []) if lead is None else ([root], [(thick, width * start)])
    middle = root + (0 if lead is None else np.asarray(lead, float)) - at(begin, 1)
    for k in range(steps + 1):
        t = k / steps
        path.append(middle + at(begin + turns * 2 * np.pi * t, 1 - (1 - close) * t ** .8) + face * lean * t)
        w = width * min(start + t * 2.2, 1) * (1 - t ** 2.2 * .72)
        sizes.append((thick * (1 - .6 * t), w) if k < steps else (.02, .02))
    tube(mesh, path, sizes, [(-1, -.55), (-.7, .7), (0, 1), (.7, .7), (1, -.55), (0, -1)], up=face)


def build():
    parts = Parts()

    # BODY: a ball. The plumage runs round it one way, as if he stood in a whirlwind.
    body = parts("Body", TEAL)
    body.loft([ring(.5, .7, .62, .7), ring(.95, 1.45, 1.34, 1.42, lift=[.04, -.06, .08, -.06, .08]), ring(1.7, 1.86, 1.72, 1.8, lift=[-.05, .08, -.1, .1, -.06]),
               ring(2.5, 1.74, 1.56, 1.66, lift=[.06, -.08, .08, -.08, .06]), ring(3.1, 1.2, 1.05, 1.2)])
    skin = [Mesh("", 0)]
    skin[0].tris = list(body.tris)
    low, belly, light = parts("BodyLow", DEEP), parts("Belly", WHITE), parts("BodyMid", MINT)
    for i in range(9):
        a = 62 + i * 29.5
        feather(low, skin, a, .98, np.cross(Y, radial(a)) * -1 + v(0, .2, 0), 1.35, .66, .24, lift=.22)
    for i in range(8):
        a = 66 + i * 30
        feather(body, skin, a, 1.62, np.cross(Y, radial(a)) * -1 + v(0, .28, 0), 1.35, .7, .24, lift=.22)
    for i in range(6):
        a = 82 + i * 34
        feather(light, skin, a, 2.25, np.cross(Y, radial(a)) * -1 + v(0, .36, 0), 1.3, .62, .22, lift=.2)
    for y, hem, span, points, out in ((1.3, .62, 44, 4, .16), (1.85, 1.1, 54, 5, .22), (2.5, 1.65, 50, 4, .28)):
        bib(belly, skin, v(0, 0, 0), y, hem, span, points, .26, out)

    # HEAD: no neck at all, a round cap sitting in the ball.
    head = parts("Head", TEAL, on_head=True)
    head.loft([ring(2.2, 1.1, 1.0, 1.0), ring(2.6, 1.62, 1.5, 1.5, lift=[0, .06, -.08, .08, -.06]), ring(3.3, 1.72, 1.56, 1.6, lift=[.04, -.08, .1, -.08, .1]),
               ring(4.0, 1.42, 1.28, 1.42, lift=[.05, .08, -.08, .08, -.08]), ring(4.5, .78, .66, .86)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    eyes(parts, skull, (.78, 3.36, -1.3), 28, 1.04, rim=WHITE, iris=(10, 112, 150), light=(70, 240, 196))
    # A pale mask: cheeks blown back into points.
    mask, deep = parts("Mask", WHITE, on_head=True), parts("HeadLow", DEEP, on_head=True)
    for s in (-1, 1):
        for a, y, up, length, wide in ((60, 2.62, -.02, 1.1, .56), (66, 3.0, .22, 1.2, .58), (46, 2.4, -.3, .8, .5)):
            feather(mask, skull, a * s, y, np.cross(Y, radial(a * s)) * -s + v(0, up, 0), length, wide, .22, lift=.26)
        for a, y, up, length, wide in ((74, 3.5, .4, 1.2, .5), (100, 3.0, .15, 1.2, .56), (126, 3.4, .35, 1.1, .56), (150, 2.85, .1, 1., .56)):
            feather(deep, skull, a * s, y, np.cross(Y, radial(a * s)) * -s + v(0, up, 0), length, wide, .24, lift=.3)
    # BEAK: short, thick, a seed-cracker.
    beak, jaw = parts("Beak", BEAK, on_head=True), parts("BeakLow", BEAK_LOW, on_head=True)
    front = surface(skull, v(0, 2.98, 0), v(0, 0, -1))[2]
    beak.skin([[v(x * k, 2.96 + y * k + dy, z) for x, y in ((-.4, -.06), (-.24, .26), (0, .38), (.24, .26), (.4, -.06), (0, -.14))] for z, k, dy in ((front + .2, 1., 0), (front - .22, .84, 0), (front - .56, .44, -.06), (front - .76, .06, -.14))])
    jaw.skin([[v(x * k, 2.8 + y * k, z) for x, y in ((-.28, .08), (.28, .08), (.16, -.16), (-.16, -.16))] for z, k in ((front + .2, 1.), (front - .2, .8), (front - .46, .2))])
    # CREST: three curls of wind, the middle one the biggest.
    crest, crest_low, crest_mid = parts("Crest", WHITE, on_head=True), parts("CrestLow", DEEP, on_head=True), parts("CrestMid", MINT, on_head=True)
    whorl(crest, v(.05, 4.15, -.1), v(.93, 0, .36), Y, .82, -.35, 1.5, .36, .3, lead=v(.62, .72, .25), close=.1, start=1.1, lean=-.16)
    whorl(crest_mid, v(-.15, 4.1, .5), v(-.75, 0, .66), Y, .62, -.4, 1.45, .3, .26, lead=v(-.62, .5, .45), close=.1, start=1.1)
    whorl(crest_low, v(.1, 3.8, 1.15), v(.4, -.3, 1), v(0, 1, .4), .5, -.6, 1.4, .27, .2, lead=v(.15, .2, .5), start=1.)
    for a, y, way, length, wide, mesh in ((-4, 3.86, (.35, 1, .3), 1.15, .56, crest_mid), (30, 3.95, (.1, 1, .5), 1.0, .5, crest), (-34, 3.92, (.1, 1, .5), 1.05, .5, crest), (62, 3.9, (0, 1, .9), 1.1, .5, crest_low), (-62, 3.9, (0, 1, .9), 1.1, .5, crest_low)):
        feather(mesh, skull, a, y, way, length, wide, .24, lift=-.12, bend=.16)

    # TAIL: one great spiral and two small ones that peel away from it.
    pivot = v(0, 1.5, 1.55)
    tail, tail_low, tail_mid = parts("Tail", MINT, pivot=pivot), parts("TailLow", DEEP, pivot=pivot), parts("TailMid", WHITE, pivot=pivot)
    whorl(tail, v(0, 1.35, 1.3), v(0, 0, 1), Y, 1.2, -1.75, 1.75, .52, .34, steps=16, lead=v(0, -.05, 1.2), close=.12)
    for s in (-1, 1):
        whorl(tail_low, v(.3 * s, 1.05, 1.2), v(.75 * s, 0, 1), v(.2 * s, 1, 0), .72, -1.75, 1.6, .36, .26, lead=v(.55 * s, -.1, .9))
        whorl(tail_mid, v(.25 * s, 1.9, 1.3), v(.6 * s, .2, 1), v(.2 * s, 1, .1), .5, -1.75, 1.5, .27, .2, lead=v(.35 * s, .1, .7))

    # WINGS: three layers swept back, every tip flicked up; a curl on the shoulder.
    pivot = v(1.62, 2.5, .1)
    wing, mid, under, swirl = (Mesh("WingR" + n, c, pivot=pivot) for n, c in (("", TEAL), ("Mid", MINT), ("Low", DEEP), ("Tip", WHITE)))
    out = unit(v(1, .1, -.2))
    wing.skin([[pivot + out * o + v(0, np.sin(a) * h, np.cos(a) * w + .25) for a in np.arange(8) * np.pi / 4] for o, h, w in ((-.3, .5, .6), (.12, .66, .82), (.4, .4, .5))])
    def blade(mesh, start, way, length, width, d, flick):
        a = pivot + v(d, 0, 0) + start
        way = unit(way)
        mesh.horn([a, a + way * length * .4 + v(.1, -.04, 0), a + way * length * .78 + v(.16, .05, 0), a + way * length + v(.2, flick, 0)], [width * .6, width, width * .7, 0], .2, v(1, .2, 0))
    for i in range(4):
        blade(under, v(0, .2 - i * .24, .3), v(.35, .1 - i * .3, 1), 2.0 - i * .22, .52, .02, .42)
    for i in range(4):
        blade(mid, v(0, .3 - i * .24, .1), v(.3, .16 - i * .3, 1), 1.5 - i * .16, .5, .2, .34)
    whorl(swirl, pivot + v(.46, -.5, -.3), v(0, 0, 1), Y, .56, -1.9, 1.5, .19, .16, steps=11)
    for m in (wing, mid, under, swirl):
        parts.pair(m)

    # FEET: little golden claws under feathered thighs.
    pivot = v(.66, .75, 0)
    thigh, foot = Mesh("FootR", DEEP, pivot=pivot), Mesh("FootRLow", BEAK, pivot=pivot)
    thigh.skin([[v(.66 + np.cos(a) * r, y, .02 + np.sin(a) * r) for a in np.arange(6) * np.pi / 3] for y, r in ((.95, .5), (.6, .46), (.36, .26))])
    tube(foot, [v(.66, .6, 0), v(.66, .12, 0)], [(.16, .16), (.2, .2)], up=v(0, 0, -1))
    for angle, length in ((-32, .74), (4, .88), (40, .74), (180, .5)):
        d, p = radial(angle), v(.66, 0, 0)
        r = v(-d[2], 0, d[0])
        slab = lambda k, w, h: [p + d * k - r * w, p + d * k + r * w, p + d * k + r * w * .7 + Y * h, p + d * k - r * w * .7 + Y * h]
        foot.skin([slab(0, .17, .24), slab(length * .6, .17, .24), slab(length, .05, .05)])
    parts.pair(thigh); parts.pair(foot)
    return drop(parts)
