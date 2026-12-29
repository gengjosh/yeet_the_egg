"""Frostquake Mammoth: a walking glacier in a floor-length coat.   python tools/models/pet_kit.py frostquake_mammoth"""
import numpy as np

from pet_clover_fox import curve, flare
from pet_cosmic_stag import fit, lock, shard, unit
from pet_kit import Parts, eyes, feather, radial, ring
from pet_magma_dragon import scale, surface, tube
from sculpt import Mesh, v

NAME = "Frostquake Mammoth"
GIANT = True
DEEP, BLUE, STEEL, SKY, SNOW = (36, 56, 128), (52, 92, 190), (100, 154, 244), (164, 210, 255), (238, 247, 255)
ICE, TUSK, GLOW = (146, 226, 255), (216, 244, 255), (88, 236, 255)
X, Y, Z = v(1, 0, 0), v(0, 1, 0), v(0, 0, 1)
# The head is sculpted round the origin at the chick's size, then grown and moved.
NECK, HEAD_AT, HEAD_SIZE = v(0, 2.9, .3), v(0, 4.55, -1.5), 1.36


def build():
    parts = Parts()

    # BODY: a high shoulder hump falling to the rump, under four tiers of long coat.
    body, low, mid, top = parts("Body", BLUE), parts("BodyLow", DEEP), parts("BodyMid", STEEL), parts("BodyTop", SKY)
    slope = unit(v(0, -.2, 1))
    def loop(y, z, w, front, back, n=9):
        return [v(0, y, z) + X * np.cos(a) * w * (1.06 if i % 2 else .95) - slope * np.sin(a) * (front if np.sin(a) > 0 else back) for i, a in enumerate(np.arange(n) * 2 * np.pi / n + .3)]
    core = Mesh("", 0)
    core.loft([loop(1.3, .5, 1.3, 1.6, 1.7), loop(2.4, .5, 1.75, 2.1, 2.1), loop(3.6, .4, 1.75, 2.0, 1.95), loop(4.6, .1, 1.35, 1.6, 1.6), loop(5.25, -.25, .7, .9, .9)])
    body.tris += core.tris
    def coat(mesh, ys, zs, w, d, teeth, cut, turn):
        flare(mesh, [(v(0, y, z), X, slope, w * k, d * k) for y, z, k in zip(ys, zs, (.7, 1., 1.1))], teeth, cut, turn, uneven=(1., .62, 1.15, .8, .95, .7))
    coat(low, (3.0, 2.2, 1.5), (.5, .5, .5), 2.2, 2.35, 13, .75, .1)
    coat(body, (3.8, 3.0, 2.4), (.45, .45, .5), 2.2, 2.3, 12, .8, .35)
    coat(mid, (4.6, 3.9, 3.35), (.25, .3, .4), 2.05, 2.15, 11, .8, .15)
    coat(top, (5.3, 4.75, 4.3), (-.1, -.02, .1), 1.6, 1.75, 9, .75, .4)
    hide = [Mesh("", 0)]
    hide[0].tris = body.tris + low.tris + mid.tris + top.tris
    # Loose locks break the tiers' edges.
    for a, y, mesh, l in ((62, 3.35, mid, 1.3), (98, 3.45, mid, 1.3), (128, 3.3, mid, 1.25), (156, 3.25, mid, 1.2), (80, 2.35, body, 1.2), (114, 2.3, body, 1.2), (145, 2.2, body, 1.2), (172, 2.3, body, 1.2), (105, 4.35, top, 1.15), (145, 4.2, top, 1.1), (178, 4.1, top, 1.1)):
        for s in (-1, 1):
            lock(mesh, hide, v(0, y, .4), radial(a * s), v(0, -1, 0), l, .82, .22, .22, .8)

    # BACK: a glacier breaking through the coat, tallest over the shoulders.
    ice, glow = parts("Ice", ICE), parts("IceGlow", GLOW, "Neon")
    snow = parts("Snow", SNOW)
    for x, z, dx, dy, dz, w, mesh in ((0, -.3, 0, 3.6, .35, 1.35, ice), (.75, .1, .85, 2.5, .3, 1.0, ice), (-.75, .1, -.85, 2.5, .3, 1.0, ice), (.1, .95, .15, 2.8, 1.15, 1.15, ice),
                                      (.8, 1.35, .95, 1.6, .95, .85, ice), (-.7, 1.35, -.95, 1.8, .85, .85, ice), (0, 1.95, -.05, 1.8, 1.5, .95, ice),
                                      (.42, .25, .4, 3.1, .75, .62, glow), (-.42, .3, -.45, 2.9, .8, .6, glow), (1.05, .6, 1.25, 1.7, .55, .55, glow), (-1.05, .6, -1.25, 1.7, .55, .55, glow), (.35, 1.6, .5, 1.9, 1.4, .5, glow), (-.4, 1.7, -.6, 1.7, 1.4, .5, glow)):
        root = v(x, 4.5 - max(z, 0) * .3, z)
        shard(mesh, root, root + v(dx, dy, dz) * 1.38, w * 1.25, turn=x + z)
    # Drifted snow round the foot of every crystal.
    for a, r, l in ((30, .5, .9), (75, .6, 1.), (115, .8, 1.05), (150, 1.2, 1.1), (180, 1.4, 1.15)):
        for s in ((-1, 1) if a < 180 else (1,)):
            out = v(np.sin(np.radians(a)) * s, .75, -np.cos(np.radians(a)))
            scale(snow, surface(hide, v(0, 4.1, .35), out), out, radial(a * s) - Y * .5, l, .95, .26, .12, sink=.05, blunt=.8, point=.6)

    # CHEST: a pale beard hanging between the front legs.
    belly = parts("Belly", SNOW)
    for y, angles, length in ((2.35, (-24, 0, 24), 1.2), (2.95, (-36, -12, 12, 36), 1.25), (3.5, (-46, -23, 0, 23, 46), 1.2)):
        for a in angles:
            lock(belly, hide, v(0, y, -.2), radial(a), v(0, -1, 0), length - abs(a) * .006, .86, .2, .22, .9)

    # LEGS: pillars with a shaggy cuff and a ring of ice toes.
    def leg(name, x, z):
        at = v(x, 2.3, z)
        limb, cuff, toes = Mesh(name, DEEP, pivot=at), Mesh(name + "Low", BLUE, pivot=at), Mesh(name + "Glow", GLOW, "Neon", pivot=at)
        disc = lambda y, r: [v(x, y, z) + (X * np.cos(a) - Z * np.sin(a)) * r * (1.06 if i % 2 else .96) for i, a in enumerate(np.arange(8) * np.pi / 4 + .39)]
        limb.loft([disc(0, .86), disc(.3, .9), disc(.62, .74), disc(1.4, .74), disc(2.7, .8)])
        flare(cuff, [(v(x, 1.75, z), X, Z, .7, .7), (v(x, 1.2, z), X, Z, .98, .98), (v(x, .82, z), X, Z, 1.02, 1.02)], 8, .4, .2)
        for a in (-52, -18, 18, 52):
            d = radial(a); p = v(x, .02, z) + d * .72
            side = v(-d[2], 0, d[0]) * .23
            toes.skin([[p - side, p + side, p + side * .8 + Y * .36, p + Y * .5, p - side * .8 + Y * .36], [p + d * .3 - side * .7, p + d * .3 + side * .7, p + d * .2 + side * .5 + Y * .2, p + d * .18 + Y * .28, p + d * .2 - side * .5 + Y * .2]])
        parts.pair(limb); parts.pair(cuff); parts.pair(toes)
    leg("LegFR", 1.0, -.75)
    leg("LegBR", 1.05, 1.75)

    # TAIL: a rope of fur with an ice-tipped tassel.
    pivot = v(0, 3.3, 2.35)
    tail, tuft, tip = parts("Tail", STEEL, pivot=pivot), parts("TailLow", DEEP, pivot=pivot), parts("TailGlow", GLOW, "Neon", pivot=pivot)
    tube(tail, [v(0, 3.4, 1.9), v(0, 3.45, 2.8), v(0, 3.0, 3.35), v(0, 2.3, 3.55)], [.42, .36, .3, .26])
    for a in range(0, 360, 60):
        d = radial(a + 15)
        tuft.horn([v(0, 2.7, 3.45) + d * .1, v(0, 2.05, 3.6) + d * .42, v(0, 1.2, 3.65) + d * .3], [.4, .56, 0], .2, d)
    shard(tip, v(0, 2.3, 3.55), v(0, .85, 3.75), .6)

    # HEAD: a high domed skull, broad cheeks.
    head = parts("Head", BLUE, on_head=True)
    head.loft([ring(2.05, .8, .8, .7), ring(2.45, 1.4, 1.2, 1.05, lift=[-.05, -.1, .12, -.04, -.1]), ring(3.0, 1.66, 1.28, 1.2, lift=[.02, -.14, .1, -.12, .1]),
               ring(3.7, 1.42, 1.22, 1.2, lift=[.06, .1, -.1, .12, -.1]), ring(4.35, 1.08, .92, 1.0, lift=[.04, -.06, .1, -.06, .06]), ring(4.8, .6, .5, .6)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    eyes(parts, skull, (.92, 3.14, -1.08), 25, 1.12, rim=SKY, iris=(24, 132, 240), light=(104, 240, 255))
    # TRUNK: stacked rings that thin out and curl up, a pale lip at the end.
    line = [(0, 3.05, -.8), (0, 2.75, -1.55), (0, 2.0, -1.95), (0, 1.15, -1.95), (0, .8, -2.25), (0, .95, -2.85), (0, 1.55, -3.0)]
    path, sizes = [], []
    for k in range(9):
        t, w = k * 6 / 9, .62 - .04 * k
        path += [curve(line, t), curve(line, t + .5)]
        sizes += [(w * 1.08, w * .98), (w * .86, w * .8)]
    dark = parts("HeadLow", DEEP, on_head=True)
    front = [(-.45, 1.), (-1., .2), (-.7, -.7), (0, -1.), (.7, -.7), (1., .2), (.45, 1.)]
    tube(head, path + [curve(line, 6)], sizes + [(.3, .28)], front, up=v(0, .4, 1))
    dark.horn([curve(line, 5.7), curve(line, 5.95) + v(.0, .1, 0), curve(line, 6) + v(0, .34, .12)], [.36, .5, .14], .3, Z)
    # Frozen plates down the front of it.
    ridge = [Mesh("", 0)]
    ridge[0].tris = list(head.tris)
    frozen = [(.95, .62, .6), (1.55, .75, .56), (2.35, .66, .5), (3.15, .55, .42)]
    # TUSKS: ice, sweeping down and out, then up in front.
    tusk, spark, hair, frost = parts("Tusks", TUSK, on_head=True), parts("HeadGlow", GLOW, "Neon", on_head=True), parts("HeadTop", STEEL, on_head=True), parts("HeadSnow", SNOW, on_head=True)
    for t, l, w in frozen:
        p, way = curve(line, t), unit(curve(line, t + .1) - curve(line, t))
        out = unit(np.cross(way, X)); out = out if out[2] < 0 else -out
        scale(tusk, surface(ridge, p, out), out, way, l, w, .16, .02, sink=.1, blunt=.7)
    facet = [(0, 1.05), (.9, .35), (.6, -.8), (-.6, -.8), (-.9, .35)]
    for s in (-1, 1):
        arc = [v(.8 * s, 2.4, -.8), v(1.3 * s, 1.75, -1.45), v(1.95 * s, 1.1, -2.1), v(2.55 * s, 1.15, -2.75), v(2.7 * s, 2.0, -3.15), v(2.3 * s, 3.05, -3.1)]
        pts = [curve(arc, t) for t in np.linspace(0, 4.2, 10)]
        tube(tusk, pts + [curve(arc, 4.45)], [(.5 - .024 * k) * (1.08 if k % 2 else .94) for k in range(10)] + [.2], facet, twist=.12)
        tube(spark, [curve(arc, 3.9), curve(arc, 4.3), curve(arc, 5)], [.2, .32, 0], facet)
        # A furry collar where the tusk leaves the cheek, and shards growing on its curve.
        for a in range(0, 360, 60):
            d = X * np.cos(np.radians(a)) + Y * np.sin(np.radians(a))
            way = unit(arc[1] - arc[0])
            hair.horn([arc[0] + d * .3 - way * .1, arc[0] + d * .55 + way * .25, arc[0] + d * .5 + way * .75], [.36, .48, 0], .16, d)
        for t, l, w in ((1.7, .75, .36), (2.4, .95, .42), (3.0, .7, .34)):
            p = curve(arc, t)
            shard(spark if t == 2.4 else tusk, p, p + v(.55 * s, .75, -.1) * l, w)
        for a, y, l in ((30, 2.3, 1.5), (52, 2.3, 1.3)):  # the beard, either side of the trunk
            feather(frost, skull, a * s, y, v(.12 * s, -1, .15), l, .7, .22, .2, blunt=.9)
        # BROWS, heavy and kind; cheeks and jowls in long tufts.
        dark.horn([v(.2 * s, 3.62, -1.14), v(.8 * s, 3.98, -1.26), v(1.4 * s, 3.94, -.8), v(1.85 * s, 3.8, -.2)], [.26, .36, .3, 0], .24, v(.45 * s, .2, -1))
        for a, y, dy, length, width, mesh in ((62, 2.35, -1.3, 1.2, .8, hair), (92, 2.4, -1.6, 1.35, .86, head), (124, 2.5, -1.8, 1.3, .9, dark), (80, 2.75, -.7, 1.3, .8, hair)):
            feather(mesh, skull, a * s, y, radial((a + 40) * s) + v(0, dy, 0), length, width, .24, .4, blunt=.8)
        for a, y, mesh in ((150, 3.9, hair), (150, 3.1, head)):
            feather(mesh, skull, a * s, y, v(.1 * s, -1, .2), 1.3, .95, .26, .42, blunt=.8)
    feather(hair, skull, 180, 3.5, v(0, -1, .2), 1.4, 1.0, .26, .5, blunt=.8)
    # FRINGE: a snowy cap whose locks part over the brow, under a crown of ice.
    for a, y, l, w in ((0, 4.62, 1.15, .7), (-26, 4.55, 1.1, .7), (26, 4.55, 1.1, .7), (-60, 4.45, 1.2, .8), (60, 4.45, 1.2, .8), (-100, 4.4, 1.25, .85), (100, 4.4, 1.25, .85), (-142, 4.4, 1.2, .85), (142, 4.4, 1.2, .85), (180, 4.45, 1.2, .85)):
        feather(frost, skull, a, y, radial(a) * .35 + v(np.sin(np.radians(a)) * .3, -1, 0), l, w, .24, .34, blunt=.85)
    frost.loft([ring(4.45, 1.12, .96, 1.04), ring(4.72, .98, .84, .9, lift=[.06, -.04, .08, -.05, .05]), ring(4.98, .5, .42, .5)])
    for a, l, w, lean, mesh in ((0, 1.55, .6, .1, spark), (30, 1.25, .5, .3, tusk), (-30, 1.25, .5, .3, tusk), (62, 1.15, .46, .55, spark), (-62, 1.15, .46, .55, spark), (98, 1.05, .46, .7, tusk), (-98, 1.05, .46, .7, tusk)):
        d = radial(a)
        shard(mesh, v(0, 4.55, 0) + d * .62, v(0, 4.6 + l, 0) + d * (.62 + lean), w)

    # EARS: small, thick, shaggy flaps.
    base = v(1.3, 3.55, .15)
    ear = Mesh("EarR", STEEL, on_head=True, pivot=base)
    ear.horn([base - v(.25, 0, 0), base + v(.55, .1, .15), base + v(1.15, -.35, .35), base + v(1.4, -1.25, .45)], [.7, 1.15, 1.0, 0], .26, v(.2, .3, -1))
    for x, y, l in ((.35, -.3, 1.1), (.75, -.4, 1.2)):
        ear.horn([base + v(x - .1, 0, .16), base + v(x, y - .25, .24), base + v(x + .15, y - l, .28)], [.5, .62, 0], .2, v(.2, .3, -1))
    parts.pair(ear)
    # Same colour, same draw call.
    for name, into in (("EyeRim", "HeadTop"),):
        a = next(m for m in parts if m.name == name)
        next(m for m in parts if m.name == into).tris += a.tris
        parts.remove(a)
    return fit(parts, NECK, HEAD_AT, HEAD_SIZE)
