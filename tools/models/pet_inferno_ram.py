"""Inferno Ram: burning wool and huge horns with magma in every groove.   python tools/models/pet_kit.py inferno_ram"""
import numpy as np

from pet_clover_fox import flare
from pet_kit import Parts, drop, eyes, hit, ring
from pet_magma_dragon import BARREL, scale, surface, tube, unit
from sculpt import Mesh, v

NAME = "Inferno Ram"
GIANT = True
COAL, MAROON, CRIMSON, FLAME, GOLD = (58, 32, 42), (112, 46, 54), (190, 42, 34), (255, 112, 26), (255, 184, 50)
BONE, BONE_LOW, TAN, CREAM = (255, 226, 176), (226, 164, 106), (250, 158, 84), (255, 214, 140)
MAGMA = (255, 96, 20)
UP = v(0, 1, 0)


def lock(mesh, at, out, flow, length, width, thick=.24, lift=.3, curl=.35):
    """A tongue of burning wool: it leaves the body, bellies out and curls up at the end."""
    out = unit(out); flow = unit(flow)
    root = at - out * .14
    mesh.horn([root, root + flow * length * .34 + out * lift, root + flow * length * .7 + out * lift * 1.15 + UP * curl * .15,
               root + flow * length + out * lift * .7 + UP * curl], [width * .7, width, width * .62, 0], thick, out)


def build():
    parts = Parts()

    # BODY: a deep barrel, all of it hidden in wool.
    body = parts("Body", CRIMSON)
    spine = [(-1.5, 2.75, .7, .6, .7), (-1.0, 2.6, 1.25, 1.05, 1.1), (0, 2.45, 1.5, 1.2, 1.1), (1.0, 2.45, 1.45, 1.15, 1.05), (1.65, 2.45, 1.05, .85, .8), (2.0, 2.45, .5, .45, .45)]
    body.skin([[v(x * w, y + (up if o > 0 else dn) * o, z) for x, o in BARREL] for z, y, w, up, dn in spine])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    height = lambda z: float(np.interp(z, [s[0] for s in spine], [s[1] for s in spine]))
    low, wool, top, fire = parts("BodyLow", MAROON), parts("Wool", FLAME), parts("BodyTop", GOLD), parts("BodyGlow", MAGMA, "Neon")
    def row(mesh, stops, degrees, length, width, lift, curl, flow):
        for k, z in enumerate(stops):
            for s in ((-1, 1) if degrees else (1,)):
                a = np.radians(degrees + (4 if k % 2 else -4) * bool(degrees))
                out = v(np.sin(a) * s, np.cos(a), 0)
                lock(mesh, surface(trunk, v(0, height(z), z), out), out, v(flow[0] * s, *flow[1:]), length * (1.08 if k % 2 else .94), width, lift=lift, curl=curl)
    # Dark and hanging at the bottom, bright and rising at the top.
    row(low, (-.9, -.35, .2, .75, 1.3), 118, 1.15, .78, .3, .1, (.1, -1, .5))
    row(body, (-1.1, -.5, .1, .7, 1.3), 92, 1.25, .84, .36, .3, (.1, -.45, 1))
    row(wool, (-.9, -.3, .3, .9, 1.45), 64, 1.35, .84, .42, .5, (.25, .1, 1))
    row(top, (-1.0, -.4, .2, .8, 1.35), 36, 1.35, .8, .44, .7, (.2, .5, 1))
    row(fire, (-.5, .15, .8), 50, 1.5, .5, .5, .8, (.4, .7, 1))
    for z, tall in ((-.7, 1.0), (-.15, 1.35), (.4, 1.6), (.95, 1.5), (1.45, 1.2)):
        at = surface(trunk, v(0, height(z), z), UP)
        wool.horn([at - UP * .3, at + v(0, tall * .4, .18), at + v(0, tall * .75, .3 + tall * .15), at + v(0, tall, tall * .55 + .2)], [.6, .8, .5, 0], .3, v(1, 0, 0))
        fire.horn([at + v(0, -.3, -.28), at + v(0, tall * .25, -.1), at + v(0, tall * .62, .22)], [.44, .5, 0], .34, v(1, 0, 0))
    # RUMP: the coat closes behind.
    for s in (-1, 1):
        for x, y, mesh, l, flow in ((.75, 1.7, low, 1.0, (.1, -1, .4)), (1.0, 2.2, body, 1.1, (.4, -.5, 1)), (.95, 2.75, wool, 1.1, (.5, .1, 1))):
            out = v(x * s, (y - 2.45) * .8, 1)
            lock(mesh, surface(trunk, v(0, 2.45, 1.0), out), out, v(flow[0] * s, *flow[1:]), l, .85, lift=.3, curl=.3)

    # CHEST: pale curls, tier over tier.
    belly = parts("Belly", CREAM)
    for row_, (y, xs, lift) in enumerate(((1.75, (-.35, .35), .14), (2.15, (-.7, 0, .7), .2), (2.6, (-.95, -.33, .33, .95), .26), (3.05, (-.75, 0, .75), .32))):
        for x in sorted(xs, key=lambda x: -abs(x)):
            at = hit(trunk, v(x * .9, y, -6), v(0, 0, 1))
            if at is not None:
                scale(top if row_ % 2 == 0 else belly, at, v(x * .5, -.05, -1), v(x * .12, -1, 0), 1.0, .86, .26, lift, sink=.12, blunt=.8, point=.6)

    # HEAD: a wedge with a heavy brow and a long blunt nose.
    hz = -1.75
    head = parts("Head", MAROON, on_head=True)
    head.loft([ring(3.5, .7, .7, .75, hz), ring(3.8, 1.2, 1.1, 1.1, hz, lift=[-.05, -.1, .1, -.04, -.1]),
               ring(4.4, 1.58, 1.28, 1.3, hz, lift=[.02, -.14, .1, -.14, .12]), ring(5.08, 1.46, 1.26, 1.3, hz, lift=[.05, .1, -.1, .12, -.1]),
               ring(5.6, 1.04, .92, 1.0, hz, lift=[.04, -.06, .06, -.06, .04]), ring(5.78, .5, .45, .55, hz)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    eyes(parts, skull, (.88, 4.62, hz - .98), 30, 1.14, rim=TAN, iris=(178, 16, 44), light=(255, 116, 62))
    face, dark, glow = parts("Muzzle", TAN, on_head=True), parts("HeadPlates", COAL, on_head=True), parts("HeadGlow", MAGMA, "Neon", on_head=True)
    def box(z, y, wide, high, slope=.6):
        return [v(-wide * .8, y - high, z), v(-wide, y, z), v(-wide * slope, y + high, z), v(0, y + high + .08, z - .08), v(wide * slope, y + high, z), v(wide, y, z), v(wide * .8, y - high, z), v(0, y - high - .08, z - .06)]
    face.skin([box(hz - .7, 4.5, .5, .62, .7), box(hz - 1.25, 4.3, .6, .6, .62), box(hz - 1.75, 4.02, .68, .5, .6), box(hz - 2.1, 3.9, .56, .4), box(hz - 2.26, 3.88, .34, .26)])
    face.skin([box(hz - .7, 3.7, .56, .22), box(hz - 1.5, 3.56, .5, .2), box(hz - 1.95, 3.54, .3, .13)])
    # Nose leather with glowing nostrils, and a small beard of fire.
    dark.skin([[v(x * k, 4.08 + y * k, z) for x, y in ((-.34, .16), (-.26, -.08), (0, -.26), (.26, -.08), (.34, .16), (0, .24))] for z, k in ((hz - 2.0, .9), (hz - 2.3, 1.05), (hz - 2.4, .7))])
    for s in (-1, 1):
        glow.horn([v(.34 * s, 4.06, hz - 2.16), v(.42 * s, 4.18, hz - 2.12), v(.6 * s, 4.32, hz - 1.86)], [.12, .2, 0], .12, v(.5 * s, .1, -1))
        # Heavy lids.
        tube(dark, [v(.16 * s, 5.0, hz - 1.22), v(.75 * s, 5.2, hz - 1.4), v(1.4 * s, 5.26, hz - 1.0), v(2.0 * s, 5.5, hz - .35)], [(.16, .12), (.26, .17), (.25, .17), 0])
        # Cheek wool.
        for y, dy, l, mesh in ((4.2, -.35, 1.15, head), (3.8, -.8, 1.0, head)):
            out = v(s, 0, -.1)
            lock(mesh, surface(skull, v(0, y, hz), out), out, v(.5 * s, dy, .8), l, .75, lift=.3, curl=.1)
    mop, mop_top = parts("Forelock", FLAME, on_head=True), parts("ForelockTop", GOLD, on_head=True)
    for x, l in ((0, .9), (-.24, .65), (.24, .65)):
        mop.horn([v(x, 3.6, hz - 1.5), v(x * 1.3, 3.2, hz - 1.62), v(x * 1.5, 3.4 - l, hz - 1.3)], [.36, .4, 0], .2, v(x, 0, -1))
    # FORELOCK: burning curls between the horns.
    for x, z, dx, dy, dz, l, w, mesh in ((-.5, -.7, -.5, .4, -.7, .95, .62, mop), (.5, -.7, .5, .4, -.7, .95, .62, mop), (0, -.8, .12, .6, -.7, 1.05, .74, mop_top),
                                         (-.42, -.25, -.4, 1, .3, 1.15, .74, mop), (.42, -.25, .4, 1, .3, 1.15, .74, mop), (0, 0, .1, 1, .5, 1.5, .84, mop_top),
                                         (-.4, .4, -.35, .7, 1, 1.35, .8, mop), (.4, .4, .35, .7, 1, 1.35, .8, mop), (0, .75, -.1, .5, 1, 1.4, .84, mop_top)):
        at = hit(skull, v(x, 9, hz + z), v(0, -1, 0))
        lock(mesh, at, v(x * .4, .6, z), v(dx, dy, dz), l, w, .28, .1, .25)
    for a, y, l, mesh in ((125, 4.1, 1.2, head), (155, 4.1, 1.2, head), (205, 4.1, 1.2, head), (235, 4.1, 1.2, head), (180, 4.4, 1.3, head), (138, 4.7, 1.35, mop), (222, 4.7, 1.35, mop), (164, 4.95, 1.3, mop), (196, 4.95, 1.3, mop), (180, 5.3, 1.2, mop_top)):
        r = np.radians(a); out = v(np.sin(r), 0, -np.cos(r))
        lock(mesh, surface(skull, v(0, y, hz), out), out, out * .35 - UP, l, .95, .26, .36, .3)

    # HORNS: a full curl each, facing forward and out. Stepped rings over a molten core.
    horn, hornlow = parts("Horns", BONE, on_head=True), parts("HornsLow", BONE_LOW, on_head=True)
    for s in (-1, 1):
        A, B = unit(v(.72 * s, .1, -.7)), unit(v(.7 * s, 0, .72))
        B = unit(B - A * np.dot(A, B)); Y = np.cross(A, B); Y = Y if Y[1] > 0 else -Y
        middle = v(2.12 * s, 4.5, hz + .75)
        def at(k):
            k = max(k, 0)
            turn, r = np.radians(-48 + 425 * k), 1.72 - 1.12 * k ** 1.1
            return middle + (B * np.sin(turn) + Y * np.cos(turn)) * r + A * (-.35 + 1.15 * k ** 1.3)
        def section(k, grow):
            c = at(k); along = unit(at(k + .01) - at(k - .01))
            inward = unit(middle + A * np.dot(c - middle, A) - c)
            inward = unit(inward - along * np.dot(inward, along)); side = np.cross(along, inward)
            size = (.78 - .6 * k ** .9) * grow
            return [c + (inward * x + side * y) * size for x, y in ((-1.02, 0.12), (-.7, .72), (.1, .95), (.86, .5), (.8, -.45), (.05, -.98), (-.72, -.66))]
        count = 13
        # The root goes down into the skull, in a collar of burning wool.
        first = section(0, .96)
        shift = v(.62 * s, 4.7, hz - .05) - np.mean(first, axis=0)
        hornlow.skin([[q + shift * .9 for q in first], [q + shift * .4 for q in section(0, 1.02)], section(.012, 1.0)])
        for turn in (-70, -10, 50, 110, 170, 230):
            r = np.radians(turn); d = v(np.sin(r), 0, -np.cos(r))
            p = v(.95 * s, 5.2, hz - .15) + d * .55
            (mop_top if turn == -10 else mop).horn([p - UP * .25, p + UP * .25 + d * .3, p + UP * .75 + d * .38], [.5, .56, 0], .2, d)
        stops = np.linspace(0, .955, count + 1) ** .9
        glow.skin([section(k, .84) for k in np.linspace(0, .95, 26)])
        for i in range(count):
            a, b = stops[i], stops[i + 1]
            (hornlow if i % 2 else horn).skin([section(a, .74), section(a + (b - a) * .02, .98), section(a + (b - a) * .5, 1.12), section(a + (b - a) * .8, .98), section(a + (b - a) * .84, .72)])
        horn.skin([section(.945, .8), section(.965, 1.1), [at(1.06)] * 7])

    # LEGS: wool cuffs, coal shanks, split hooves with fire round the ankle.
    def leg(name, pivot, knee, foot, wide):
        shank, cuff, ember = Mesh(name, COAL, pivot=pivot), Mesh(name + "Mid", CRIMSON, pivot=pivot), Mesh(name + "Glow", MAGMA, "Neon", pivot=pivot)
        x, z = foot
        X, Z = v(1, 0, 0), v(0, 0, 1)
        flare(cuff, [(pivot + UP * .35, X, Z, wide * .8, wide * .85), (pivot * .6 + knee * .4, X, Z, wide * 1.45, wide * 1.6), (knee, X, Z, wide * 1.4, wide * 1.5)], 6, .42, np.pi / 2)
        tube(shank, [pivot, knee, v(x, .75, z + .05), v(x, .5, z)], [wide * .9, wide * .84, wide * .76, wide * .95], up=v(0, 0, -1))
        for s in (-1, 1):
            half = lambda y, k: [v(x + s * (.05 + a * k), y, z + b * k) for a, b in ((0, -.78), (.3, -.74), (.56, -.2), (.54, .36), (.26, .56), (0, .5))]
            shank.skin([half(0, 1.05 * wide / .55), half(.34, .98 * wide / .55), half(.68, .74 * wide / .55)])
        for k in range(6):
            a = np.radians(60 * k + 30); d = v(np.sin(a), 0, -np.cos(a))
            p = v(x, .72, z) + d * wide * .78
            ember.horn([p - UP * .08 - d * .12, p + UP * .24 + d * .16, p + UP * (.78 if k % 2 else .58) + d * .1], [.34, .42, 0], .16, d)
        for m in (shank, cuff, ember):
            parts.pair(m)
    leg("LegFR", v(.95, 2.2, -.8), v(1.1, 1.4, -.9), (1.12, -.95), .56)
    leg("LegBR", v(.98, 2.2, 1.1), v(1.18, 1.4, 1.2), (1.2, 1.3), .58)

    # TAIL: a torch of wool.
    pivot = v(0, 2.75, 1.7)
    tail, taillow, tailglow = parts("Tail", FLAME, pivot=pivot), parts("TailLow", CRIMSON, pivot=pivot), parts("TailGlow", GOLD, "Neon", pivot=pivot)
    def tier(mesh, y, z, k, turn, cut):
        way = unit(v(0, .8, .75)); s = v(1, 0, 0); f = np.cross(s, way); o = v(0, y, z)
        flare(mesh, [(o, s, f, .34 * k, .34 * k), (o + way * .55 * k, s, f, .84 * k, .8 * k), (o + way * 1.15 * k, s, f, .74 * k, .7 * k)], 6, cut, turn)
    tier(taillow, 2.55, 1.6, 1., 0, .55)
    tier(tail, 3.05, 2.05, .95, .5, .65)
    for x, y, z, mesh in ((-.8, 4.75, 2.9, taillow), (.8, 4.75, 2.9, taillow), (-.45, 5.15, 3.5, tail), (.45, 5.15, 3.5, tail), (0, 5.7, 3.15, tail), (0, 4.6, 3.95, taillow), (0, 5.2, 2.6, tail)):
        root = v(x * .4, 3.3, 2.35)
        mesh.horn([root, root + v(x * .7, (y - 3.3) * .33, (z - 2.35) * .7), root + v(x * .75, (y - 3.3) * .68, (z - 2.35) * .95), v(x, y, z)], [.5, .8, .5, 0], .26, v(x, .2, .6 if x else 1 if z > 3 else -1))
    for x, y in ((-.3, 4.75), (.3, 4.75)):
        tailglow.horn([v(x * .3, 3.4, 2.5), v(x * .9, 4.0, 3.32), v(x * 1.5, y + .4, 3.65)], [.3, .42, 0], .2, v(x, .1, 1))
    # The eye sockets go with the muzzle: one draw call less.
    rim = next(m for m in parts if m.name == "EyeRim")
    face.tris += rim.tris
    parts.remove(rim)
    neck = v(0, 3.4, -1.2)
    for m in parts:
        if m.on_head:
            m.tris = [(t - neck) * 1.1 + neck for t in m.tris]
    return drop(parts)
