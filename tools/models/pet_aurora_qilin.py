"""Aurora Qilin: half deer, half dragon, with the northern lights for a mane.   python tools/models/pet_kit.py aurora_qilin"""
import numpy as np

from pet_cloud_lamb import puff
from pet_clover_fox import unit
from pet_cosmic_stag import fit, lock
from pet_gale_pegasus import stream
from pet_kit import Parts, eyes, feather, radial, ring
from pet_magma_dragon import BARREL, scale, surface, tube
from sculpt import Mesh, v

NAME = "Aurora Qilin"
GIANT = True
JADE, DEEP, PEARL, CLOUD = (34, 192, 172), (14, 104, 150), (255, 244, 220), (214, 236, 255)
GREEN, CYAN, VIOLET, GOLD = (92, 255, 150), (40, 206, 255), (150, 70, 250), (255, 190, 48)
X, Y, Z = v(1, 0, 0), v(0, 1, 0), v(0, 0, 1)
# The head is sculpted round the origin at the chick's size, then grown and moved.
NECK, HEAD_AT, HEAD_SIZE = v(0, 2.3, 0), v(0, 5.35, -2.2), 1.36


def build():
    parts = Parts()

    # BODY: a deer's frame, deep in front, high on the leg.
    body, low, belly = parts("Body", JADE), parts("BodyLow", DEEP), parts("Belly", PEARL)
    spine = [(-1.8, 3.7, .5, .5, .6), (-1.35, 3.6, 1.12, 1.0, 1.1), (-.5, 3.5, 1.32, 1.0, 1.1), (.4, 3.5, 1.14, .92, .85), (1.2, 3.6, 1.36, 1.05, .95), (1.85, 3.65, 1.1, .9, .85), (2.25, 3.7, .5, .45, .5)]
    body.skin([[v(x * w, y + (up if o > 0 else dn) * o, z) for x, o in BARREL] for z, y, w, up, dn in spine])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    arch = [(3.2, -1.0, 1.0, 1.15), (4.0, -1.5, .92, 1.0), (4.8, -1.85, .8, .86), (5.6, -2.05, .72, .78), (6.1, -2.1, .6, .66)]
    neck = Mesh("", 0)
    neck.skin([[v(np.cos(a) * w, y, z - np.sin(a) * d) for a in np.arange(8) * np.pi / 4 + .39] for y, z, w, d in arch])
    body.tris += neck.tris
    along = lambda y: v(0, y, np.interp(y, [a[0] for a in arch], [a[1] for a in arch]))
    hide = [Mesh("", 0)]
    hide[0].tris = list(body.tris)
    middle = lambda z: v(0, float(np.interp(z, [r[0] for r in spine], [r[1] for r in spine])), z)
    turn = lambda a, s: v(np.sin(np.radians(a)) * s, np.cos(np.radians(a)), 0)

    # SCALES: overlapping rows, deep blue low down, jade over them, a gilded one here and there.
    gold = parts("Gold", GOLD)
    for s in (-1, 1):
        for row, (a, mesh, w) in enumerate(((118, low, .74), (92, low, .74), (66, body, .72), (42, body, .66))):
            for i in range(6):
                z = 1.75 - i * .56 + (row % 2) * .28
                out = turn(a, s)
                scale(gold if (i + row * 2) % 5 == 0 and row in (1, 2) else mesh, surface(trunk, middle(z), out), out, v(0, -.12, 1), .92, w, .2, .2, blunt=.7)
        for y, angles in ((3.6, (74, 112)), (4.15, (64, 98, 132)), (4.7, (74, 112)), (5.2, (64, 100))):
            for a in angles:
                d = radial(a * s)
                scale(low if a > 90 else body, surface(hide, along(y), d), d, v(0, -1, .5), .82, .64, .18, .22, blunt=.7)
    # Breastplate: broad pearl bars, dragon fashion, each with a point.
    for y in (3.05, 3.5, 3.95, 4.4, 4.85, 5.3, 5.7):
        rows = []
        for a in (-62, -34, 0, 34, 62):
            d, k = radial(a), 1 - abs(a) / 62
            p = surface(hide, along(y), d)
            q = surface(hide, along(max(y - .5, 2.95)), d)
            rows.append([p - d * .2 + v(0, .2, 0), p + d * .06 + v(0, .2, 0), p * .45 + q * .55 + d * (.16 + .1 * k), q + d * (.2 + .16 * k) + v(0, .2 - .3 * k, 0), q - d * .2 + v(0, .2 - .2 * k, 0)])
        belly.skin(rows)
    for z in (-.7, -.1, .5, 1.1):
        for s in (-1, 1):
            lock(belly, trunk, middle(z), turn(152, s), v(0, .05, 1), .95, .9, .2, .16)

    # MANE: the aurora. Violet curtains underneath, cyan over them, green light along the crest.
    mane, mid, dusk = parts("Mane", GREEN, "Neon"), parts("ManeMid", CYAN), parts("ManeLow", VIOLET)
    for y, l, w in ((3.8, 1.9, .8), (4.5, 2.4, .85), (5.2, 2.8, .85), (5.8, 2.8, .8)):
        for s in (-1, 1):
            stream(dusk, along(y) + v(.34 * s, 0, .5), v(.3 * s, .02, 1), v(.8 * s, .5, .1), l, w, .26, .24, .16)
    for y, l, w in ((4.2, 2.3, .85), (4.9, 2.9, .9), (5.6, 3.2, .92)):
        for s in (-1, 1):
            stream(mid, along(y) + v(.3 * s, .1, .5), v(.3 * s, .34, 1), v(.6 * s, .8, .1), l, w, .3, .24, .18)
    for y, l, w in ((4.0, 2.2, .5), (4.75, 2.9, .56), (5.5, 3.4, .6), (6.0, 3.3, .56)):
        stream(mane, along(y) + v(0, 0, .56), v(0, .36, 1), Y, l, w, .32, .3, .18, face=v(1, .4, 0))
    # It runs on down the spine, thinning to the tail.
    for z, l, w in ((-.5, 1.5, .9), (.15, 1.4, .8), (.8, 1.35, .75), (1.4, 1.2, .7)):
        for s in (-1, 1):
            lock(dusk, trunk, middle(z), v(.42 * s, 1, 0), v(.3 * s, .22, 1), l, w, .22, .4)
        lock(mid, trunk, middle(z + .1), Y, v(0, .45, 1), l, w * .8, .24, .5)
        lock(mane, trunk, middle(z + .16), Y, v(0, .7, 1), l * .9, w * .42, .26, .56)

    # LEGS: a deer's, armoured at the knee, golden cloven hooves in rings of cloud.
    def leg(name, path, sizes, z):
        at = path[0] - Y * .2
        limb, mist, hoof = Mesh(name, JADE, pivot=at), Mesh(name + "Mid", CLOUD, pivot=at), Mesh(name + "Low", GOLD, pivot=at)
        tube(limb, path, sizes, up=-Z)
        shank = [Mesh("", 0)]
        shank[0].tris = list(limb.tris)
        x = path[-1][0]
        foot = v(x, 0, z)
        for y, a, l in ((2.5, 0, .85), (2.05, 0, .8), (2.9, 50, .9), (2.4, 62, .85)):  # greaves
            d = radial(a)
            c = v(x, y, float(np.interp(-y, [-p[1] for p in path], [p[2] for p in path])))
            scale(hoof if a == 0 else limb, surface(shank, c, d), d, v(0, -1, 0), l, .62, .18, .16, blunt=.7)
        for s in (-1, 1):
            f = foot + X * .25 * s
            loop = lambda y, k, front: [f + v(a * k, y, b * k - (front if b < 0 else 0)) for a, b in ((-.23, -.2), (0, -.44), (.23, -.2), (.25, .25), (0, .42), (-.25, .25))][::-1]
            hoof.loft([loop(0, 1.1, .14), loop(.26, 1.02, .06), loop(.8, .7, 0)])
        for i in range(6):
            a = i * np.pi / 3 + .3
            k = .4 if i % 2 else .48
            puff(mist, foot + v(np.sin(a) * .5, .92 + .1 * (i % 2), .04 - np.cos(a) * .52), (k, k * .72, k), i, sides=5)
        for y, back, k in ((1.12, .78, .42), (1.42, 1.18, .32), (1.78, 1.36, .2)):  # and a wisp that trails off
            puff(mist, foot + v(.06, y, back), (k, k * .8, k * 1.15), y * 3, sides=5)
        for m in (limb, mist, hoof):
            parts.pair(m)
    leg("LegFR", [v(.55, 3.7, -1.1), v(.78, 3.0, -1.15), v(.82, 2.15, -1.12), v(.82, 1.5, -1.15), v(.82, .55, -1.1)], [(.5, .6), (.56, .66), (.4, .46), (.34, .38), (.3, .3)], -1.15)
    leg("LegBR", [v(.55, 3.8, 1.35), v(.88, 3.1, 1.3), v(.92, 2.3, 1.55), v(.9, 1.6, 1.95), v(.9, .55, 1.75)], [(.55, .7), (.68, .94), (.48, .58), (.35, .4), (.3, .3)], 1.7)

    # TAIL: a curtain of the same light, swept up.
    pivot = v(0, 3.9, 1.9)
    tail, tailmid, taillow = parts("Tail", GREEN, "Neon", pivot=pivot), parts("TailMid", CYAN, pivot=pivot), parts("TailLow", VIOLET, pivot=pivot)
    root = v(0, 3.8, 1.75)
    for x, up, l, w, mesh in ((-.62, -.1, 3.2, 1.05, taillow), (.62, -.1, 3.2, 1.05, taillow), (-.28, -.42, 3.0, 1.05, taillow), (.28, -.42, 3.0, 1.05, taillow), (-.9, .45, 2.8, .9, taillow), (.9, .45, 2.8, .9, taillow),
                              (-.45, .42, 3.5, .92, tailmid), (.45, .42, 3.5, .92, tailmid), (0, .05, 3.6, 1., tailmid), (0, .85, 3.9, .95, tailmid)):
        way = unit(v(x, up, 1))
        stream(mesh, root + way * .1, way, v(x * .6, 1, -.3), l, w, .34, .3, .26, face=v(x * 1.8 + .01, .9, -.3))
    for x, up, l in ((-.24, .72, 3.7), (.24, .72, 3.7), (0, .4, 3.5), (-.62, .22, 3.0), (.62, .22, 3.0)):
        way = unit(v(x, up, 1))
        stream(tail, root + way * .3 + Y * .1, way, v(x * .6, 1, -.3), l, .46, .34, .42, .26, face=v(x * 1.8 + .01, .9, -.3))

    # HEAD: a dragon's muzzle on a deer's skull.
    head = parts("Head", JADE, on_head=True)
    head.loft([ring(2.1, .66, .74, .6), ring(2.48, 1.2, 1.12, .98, lift=[-.05, -.1, .12, -.04, -.1]), ring(3.0, 1.5, 1.24, 1.2, lift=[.02, -.14, .1, -.12, .1]),
               ring(3.6, 1.34, 1.18, 1.2, lift=[.06, .1, -.1, .12, -.1]), ring(4.05, .9, .78, .88), ring(4.24, .48, .38, .5)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    eyes(parts, skull, (.84, 3.1, -1.06), 32, 1.08, rim=GOLD, iris=(112, 34, 214), light=(130, 255, 200), tilt=.02)
    horn = next(m for m in parts if m.name == "EyeRim")
    horn.name = "Antlers"
    jaw, dark = parts("Muzzle", PEARL, on_head=True), parts("HeadLow", DEEP, on_head=True)
    snout = lambda z, w, t, m, b: [v(-w * .55, t, z), v(-w, m, z), v(-w * .62, b, z), v(w * .62, b, z), v(w, m, z), v(w * .55, t, z)]
    head.skin([snout(-.8, .74, 3.1, 2.72, 2.4), snout(-1.5, .6, 2.88, 2.66, 2.38), snout(-2.0, .62, 2.84, 2.62, 2.36), snout(-2.3, .5, 2.72, 2.56, 2.38)])
    jaw.skin([snout(-.8, .66, 2.5, 2.3, 2.0), snout(-1.5, .54, 2.48, 2.26, 2.0), snout(-2.05, .46, 2.46, 2.28, 2.08), snout(-2.2, .3, 2.44, 2.3, 2.16)])
    for k, (y, z) in enumerate(((3.5, -1.12), (3.16, -1.42), (2.96, -1.8))):  # plates down the nose
        scale(horn if k == 2 else dark, v(0, y, z + .12), unit(v(0, .8, -.7)), v(0, -.5, -1), .72, .62 - k * .06, .2, .12, blunt=.75)
    for s in (-1, 1):
        dark.horn([v(.2 * s, 2.86, -2.12), v(.38 * s, 2.86, -2.2), v(.5 * s, 2.7, -2.14)], [.1, .24, .06], .22, v(.3 * s, .5, -1))
        jaw.horn([v(.4 * s, 2.52, -2.06), v(.42 * s, 2.28, -2.16), v(.38 * s, 2.02, -2.1)], [.16, .14, 0], .13, v(.3 * s, 0, -1))
        # Brows, and long whiskers that ride the wind.
        horn.horn([v(.14 * s, 3.46, -1.2), v(.7 * s, 3.8, -1.24), v(1.28 * s, 3.82, -.84), v(1.85 * s, 4.15, -.2)], [.18, .3, .26, 0], .22, v(.45 * s, .3, -1))
        tube(horn, [v(.4 * s, 2.6, -1.95), v(1.0 * s, 2.32, -2.15), v(1.6 * s, 2.3, -1.75), v(2.15 * s, 2.7, -1.3), v(2.6 * s, 2.72, -.8), v(2.95 * s, 3.05, -.45)], [.13, .13, .12, .1, .08, 0], up=v(0, 1, .1))
    # Cheeks and beard take up the lights.
    glow, cyan, violet = parts("Aurora", GREEN, "Neon", on_head=True), parts("AuroraMid", CYAN, on_head=True), parts("AuroraLow", VIOLET, on_head=True)
    for s in (-1, 1):
        for m, a, y, dy, l, w, lift in ((violet, 78, 2.5, -.4, 1.5, .8, .4), (cyan, 74, 2.85, -.08, 1.4, .66, .5), (violet, 112, 2.9, -.3, 1.6, .85, .4), (cyan, 122, 3.4, .1, 1.6, .75, .4), (violet, 150, 3.2, -.5, 1.6, .9, .4)):
            feather(m, skull, a * s, y, radial((a + 52) * s) + v(0, dy, 0), l, w, .24, lift, blunt=.8)
        glow.horn([surface(skull, v(0, 2.72, 0), radial(72 * s)), v(1.72 * s, 2.72, .2), v(2.05 * s, 2.95, .95)], [.26, .36, 0], .2, v(s, .1, -.5))
    for x, l, m, w in ((-.24, 1.1, violet, .44), (.24, 1.1, violet, .44), (0, 1.5, cyan, .5)):
        m.horn([v(x, 2.2, -1.4), v(x * 1.5, 2.2 - l * .5, -1.5), v(x * 1.2, 2.2 - l, -1.15)], [w * .8, w, 0], .26, v(x, 0, -1))
    # CREST: the mane begins between the antlers.
    for x, z, up, l, m, w in ((-.3, .2, .5, 2.4, violet, .85), (.3, .2, .5, 2.4, violet, .85), (-.16, .05, .8, 2.5, cyan, .7), (.16, .05, .8, 2.5, cyan, .7), (0, -.1, 1.15, 2.7, glow, .52)):
        way = unit(v(x * .9, up, 1))
        stream(m, v(x, 3.95, z), way, v(x, 1, -.4), l, w, .2, .28, .14, face=v(x * 3 + .01, .9, -.6))
    # EARS
    base, end = v(1.16, 3.45, .2), v(2.6, 3.42, .8)
    way = end - base
    ear = Mesh("EarR", JADE, on_head=True, pivot=base)
    ear.horn([base - way * .1, base + way * .35 + Y * .12, base + way * .7 + Y * .1, end], [.4, .74, .56, 0], .26, v(.3, .2, -1))
    parts.pair(ear)

    # ANTLERS: tall and forked like old trees, gilded, every branch ending in a flame of the aurora.
    section = [(-1., .1), (-.35, .9), (.45, .8), (1., -.1), (.3, -.85), (-.5, -.7)]
    def bark(points, widths, twist):
        line, sizes = [], []
        for k, (a, b) in enumerate(zip(points, points[1:])):
            line += [a, a + (b - a) * .6]
            sizes += [(widths[k] * 1.1, widths[k] * .95), (widths[k + 1] * .94, widths[k + 1] * .82)]
        tube(horn, line + [points[-1]], sizes + [widths[-1]], section, up=v(0, .3, -1), twist=twist)
    def flame(at, way, size, s):
        side = unit(np.cross(way, v(0, .2, 1)))
        at = at - way * .25
        for m, lean, l, w in ((glow, .1, 1.15, .36), (cyan, .75, .85, .36), (violet, -.7, .8, .36)):
            d = unit(way + side * lean)
            m.horn([at, at + d * size * l * .45 + side * lean * .1, at + d * size * l * .75, at + (d * l + Y * .25) * size], [w * .6 * size, w * 1.1 * size, w * .8 * size, 0], .26 * size, v(0, .1, -1))
    for s in (-1, 1):
        m = v(s, 1, 1)
        beam = [v(.48, 3.7, .1), v(.95, 4.5, .55), v(1.75, 5.05, .85), v(2.05, 5.85, .8), v(1.8, 6.7, .5), v(2.05, 7.3, .2)]
        bark([p * m for p in beam], [.46, .42, .38, .34, .26, .16], .14)
        for a, b, c, w, size in (((.8, 4.25, .4), (1.0, 4.7, -.45), (1.35, 5.35, -.8), .27, .95), ((1.55, 4.95, .75), (2.45, 5.0, .7), (3.0, 5.5, .4), .28, 1.0),
                                 ((2.0, 5.7, .8), (2.75, 6.1, .75), (3.05, 6.7, .5), .25, 1.0), ((1.95, 6.2, .7), (1.35, 6.5, .75), (1.05, 7.05, .55), .23, .9), ((1.4, 4.85, .75), (1.5, 5.3, 1.6), (1.75, 5.9, 2.0), .26, .95)):
            a, b, c = v(*a) * m, v(*b) * m, v(*c) * m
            bark([a, b, c], [w * 1.2, w, w * .7], .15)
            flame(c, unit(c - b), size, s)
        flame(beam[-1] * m, unit((beam[-1] - beam[-2]) * m), 1.1, s)
    # The dragon's pearl, held on the brow by golden claws.
    at = v(0, 4.55, -.85)
    ball = lambda y, r: [at + v(np.cos(a) * r, y, np.sin(a) * r) for a in np.arange(8) * np.pi / 4]
    jaw.skin([ball(.5, .16), ball(.32, .42), ball(0, .54), ball(-.32, .42), ball(-.5, .16)])
    for a in (0, 90, 180, 270):
        d = radial(a + 45)
        horn.horn([v(0, 3.82, -.72) + d * .1, at + d * .5 - Y * .42, at + d * .66 + Y * .02, at + d * .42 + Y * .46], [.3, .3, .24, 0], .2, d)
    return fit(parts, NECK, HEAD_AT, HEAD_SIZE)
