"""Cosmic Stag: a night-sky deer whose antlers hold up the stars.   python tools/models/pet_kit.py cosmic_stag"""
import numpy as np

from pet_clover_fox import flare
from pet_kit import Parts, drop, eyes, feather, radial, ring
from pet_magma_dragon import BARREL, surface, tube
from sculpt import Mesh, v

NAME = "Cosmic Stag"
GIANT = True
NIGHT, INDIGO, VIOLET, LILAC = (46, 36, 134), (74, 62, 204), (156, 92, 246), (202, 156, 255)
PALE, CYAN, STAR = (228, 218, 255), (84, 226, 255), (255, 216, 90)
ICE, GOLD = (112, 206, 255), (255, 186, 44)
X, Y, Z = v(1, 0, 0), v(0, 1, 0), v(0, 0, 1)
# The head is sculpted round the origin at the chick's size, then grown and moved.
NECK, HEAD_AT, HEAD_SIZE = v(0, 2.3, 0), v(0, 4.2, -1.95), 1.42


def unit(a):
    a = np.asarray(a, float)
    return a / np.linalg.norm(a)


def lock(mesh, under, middle, out, flow, length, width, thick=.2, lift=.3, blunt=.7, sink=.1):
    """A pointed tuft rooted in the surface straight out from `middle`."""
    out, flow = unit(out), unit(flow)
    root = surface(under, middle, out) - out * sink
    mesh.horn([root, root + flow * length * .42 + out * (lift * .6 + .1), root + flow * length + out * lift], [width * blunt, width, 0], thick, out)


def star(mesh, at, face, size, points=4, waist=.36, thick=.3, turn=0., up=Y):
    """A faceted star with a peak on both sides."""
    face = unit(face); side = unit(np.cross(up, face)); top = np.cross(face, side)
    rim = []
    for i in range(points * 2):
        a, r = turn + np.pi * i / points, size * (waist if i % 2 else (1. if i % 4 == 0 else .8))
        rim.append(at + side * np.sin(a) * r + top * np.cos(a) * r)
    front, back = at + face * size * thick, at - face * size * thick
    mesh.solid([[a, b, p] for a, b in zip(rim, rim[1:] + rim[:1]) for p in (front, back)])


def shard(mesh, root, tip, width, turn=0.):
    """A six-sided crystal, thickest low down, running to a long slanted point."""
    root, tip = np.asarray(root, float), np.asarray(tip, float)
    along = tip - root
    a = unit(np.cross(along, v(.3, .2, 1))); b = np.cross(unit(along), a)
    loop = lambda k, r: [root + along * (k + (.06 if i % 2 else -.03)) + (a * np.cos(q) * (1.15 if i % 2 else .85) + b * np.sin(q)) * r * width for i, q in enumerate(turn + np.arange(6) * np.pi / 3)]
    mesh.skin([loop(0, .3), loop(.34, .5), loop(.62, .36), [tip] * 6])


def fit(parts, neck, at, size, high=7.7, wide=7.7):
    """Moves the head onto the body, then shrinks everything into the box."""
    for m in parts:
        if m.on_head:
            m.tris = [(t - neck) * size + at for t in m.tris]
            if m.pivot is not None:
                m.pivot = (m.pivot - neck) * size + at
    p = np.concatenate([np.array(m.tris).reshape(-1, 3) for m in parts])
    k = min(high / (p[:, 1].max() - p[:, 1].min()), wide / np.abs(p[:, [0, 2]]).max())
    for m in parts:
        m.tris = [t * k for t in m.tris]
        if m.pivot is not None:
            m.pivot = m.pivot * k
    return drop(parts)


def build():
    parts = Parts()

    # BODY: a proud chest, a tucked waist, strong haunches.
    body = parts("Body", INDIGO)
    spine = [(-1.75, 3.2, .5, .5, .6), (-1.3, 3.05, 1.1, .95, 1.1), (-.5, 2.95, 1.34, 1.0, 1.15), (.4, 2.95, 1.2, .95, .9), (1.2, 3.0, 1.42, 1.1, 1.0), (1.85, 3.05, 1.12, .9, .85), (2.25, 3.1, .5, .4, .45)]
    body.skin([[v(x * w, y + (up if o > 0 else dn) * o, z) for x, o in BARREL] for z, y, w, up, dn in spine])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    body.skin([[v(np.cos(a) * r, y, z - np.sin(a) * r * 1.05) for a in np.arange(8) * np.pi / 4 + .39] for y, z, r in ((2.8, -1.1, .8), (3.6, -1.35, .95), (4.3, -1.7, .85), (4.9, -1.9, .7))])

    # FLANKS: dark swept fur below, a lighter saddle down the back.
    low, mane, light, stars = parts("BodyLow", NIGHT), parts("Mane", VIOLET), parts("ManeTop", LILAC), parts("Stars", STAR, "Neon")
    for s in (-1, 1):
        for z, a in ((-.6, 118), (.1, 122), (.8, 118), (1.4, 112)):
            r = np.radians(a)
            lock(low, trunk, v(0, 2.95, z - .3), v(np.sin(r) * s, np.cos(r), 0), v(0, -.35, 1), 1.05, .72, .18, .22)
        for z, a, l in ((1.25, 72, 1.0), (.75, 50, 1.0), (.1, 58, .95)):
            r = np.radians(a)
            lock(body, trunk, v(0, 2.95, z), v(np.sin(r) * s, np.cos(r), 0), v(0, -.2, 1), l, .8, .2, .24)
    for z, l, w in ((1.45, .95, .8), (.85, 1.1, .95), (.25, 1.15, 1.0), (-.35, 1.2, 1.05)):
        for s in (-1, 1):
            lock(mane, trunk, v(0, 2.95, z), v(.7 * s, 1, 0), v(.26 * s, .05, 1), l, w * .84, .22, .34)
        lock(light, trunk, v(0, 2.95, z + .15), Y, v(0, .25, 1), l, w * .72, .26, .5)
    for s in (-1, 1):
        for a, y, mesh, l in ((34, 3.5, mane, 1.15), (16, 2.95, low, 1.1), (48, 2.85, low, 1.2)):
            d = v(np.sin(np.radians(a)) * s, 0, np.cos(np.radians(a)))
            lock(mesh, trunk, v(0, y, 1.3), d, v(.1 * s, -1, .1), l, .8, .22, .34)
    # A constellation on each flank.
    for s in (-1, 1):
        fur = [Mesh("", 0)]
        fur[0].tris = body.tris + low.tris + mane.tris
        def spot(z, a, off):
            out = v(np.sin(np.radians(a)) * s, np.cos(np.radians(a)), 0)
            return surface(fur, v(0, 2.95, z), out) + out * off, out
        points = ((.75, 74, .36), (1.12, 96, .32), (1.5, 70, .56), (1.95, 92, .36))
        for z, a, size in points:
            star(stars, *spot(z, a, .06), size, thick=.4)
        for (z, a, _), (y, b, _) in zip(points, points[1:]):
            line = [spot(z + (y - z) * k, a + (b - a) * k, .07) for k in (0, .25, .5, .75, 1)]
            stars.horn([p for p, _ in line], [.12, .13, .14, .13, .12], .13, line[2][1])

    # MANE: three great tiers of night-to-lilac fur down the neck, streaming back in the wind.
    lean = lambda y: v(0, y, -1.2 - (y - 3.) * .42)
    def tier(mesh, a, b, c, w, teeth, cut, turn):
        flare(mesh, [(lean(a), X, Z, w * .6, w * .6), (lean(b), X, Z, w, w * .98), (lean(c), X, Z, w * 1.14, w * 1.1)], teeth, cut, turn)
    tier(low, 3.9, 3.1, 2.6, 1.6, 9, .85, .2)
    tier(mane, 4.4, 3.7, 3.25, 1.52, 8, .8, .55)
    tier(light, 4.9, 4.25, 3.9, 1.4, 7, .7, .1)
    chest = [Mesh("", 0)]
    chest[0].tris = low.tris + mane.tris + light.tris
    belly = parts("Belly", PALE)
    for y, angles, length in ((2.85, (-26, 0, 26), 1.0), (3.35, (-44, -15, 15, 44), 1.05), (3.85, (-56, -28, 0, 28, 56), 1.)):
        for a in angles:
            lock(belly, chest, lean(y), radial(a), v(0, -1, 0), length - abs(a) * .004, .8, .18, .24, .9)
    # Long locks over the shoulders and withers, their ends lifting.
    for mesh, y, l, w, angles in ((low, 3.05, 1.9, .85, (112, 140)), (mane, 3.55, 2.1, .9, (100, 128, 158)), (light, 4.1, 2.1, .85, (112, 142))):
        for a in angles:
            for s in (-1, 1):
                d = radial(a * s)
                root = surface(chest, lean(y), d) - d * .15
                way = unit(v(.42 * s * np.sin(np.radians(a)), -.3, 1))
                mesh.horn([root, root + way * l * .35 + d * .2, root + way * l * .7 + d * .22, root + way * l + v(.1 * s, .4, 0)], [w * .7, w, w * .7, 0], .24, d + Y * .3)
    mane.horn([lean(4.0) + v(0, 0, .9), v(0, 4.2, .1), v(0, 3.95, 1.0), v(0, 4.35, 1.7)], [.7, .95, .7, 0], .28, Y)
    for x, y, z, size in ((1.62, 3.1, -1.3, .34), (1.45, 3.95, -1.0, .26), (1.5, 3.25, -.35, .24)):
        for s in (-1, 1):
            out = unit(v(s, .1, 0))
            star(stars, surface([low, mane, light], v(0, y, z), out) + out * .05, out, size, thick=.4)
    at = surface([belly], lean(3.55), v(0, 0, -1))
    star(stars, at + v(0, 0, -.06), v(0, .1, -1), .6, thick=.3)

    # LEGS: strong shoulders, slim shanks, a feathered cuff over split crystal hooves.
    def leg(name, x, path, sizes, z):
        at = v(x - .1, path[0][1] - .2, path[0][2])
        limb, cuff, hoof = Mesh(name, INDIGO, pivot=at), Mesh(name + "Low", VIOLET, pivot=at), Mesh(name + "Glow", CYAN, "Neon", pivot=at)
        tube(limb, path, sizes, up=v(0, 0, -1))
        foot = v(path[-1][0], 0, z)
        flare(cuff, [(foot + Y * 1.3, X, Z, .3, .32), (foot + Y * .82, X, Z, .52, .56), (foot + Y * .55, X, Z, .62, .7)], 6, .28, np.pi / 2)
        for s in (-1, 1):  # two toes
            f = foot + X * .25 * s
            loop = lambda y, k, front: [f + v(a * k, y, b * k - (front if b < 0 else 0)) for a, b in ((-.22, -.2), (0, -.42), (.22, -.2), (.25, .25), (0, .4), (-.25, .25))][::-1]
            hoof.loft([loop(0, 1.08, .12), loop(.24, 1., .06), loop(.72, .7, 0)])
        parts.pair(limb); parts.pair(cuff); parts.pair(hoof)
    leg("LegFR", .72, [v(.55, 3.1, -1.0), v(.78, 2.5, -1.05), v(.8, 1.75, -1.0), v(.8, 1.2, -1.05), v(.8, .5, -1.0)], [(.5, .6), (.56, .66), (.4, .44), (.32, .36), (.3, .3)], -1.05)
    leg("LegBR", .8, [v(.55, 3.2, 1.35), v(.88, 2.6, 1.3), v(.92, 1.85, 1.5), v(.9, 1.35, 1.85), v(.9, .5, 1.7)], [(.55, .7), (.66, .92), (.46, .56), (.33, .38), (.3, .3)], 1.65)

    # TAIL: a comet: streaming locks round a glowing core, a star at its head.
    pivot = v(0, 3.3, 1.85)
    tail, tip, core = parts("Tail", VIOLET, pivot=pivot), parts("TailLow", NIGHT, pivot=pivot), parts("TailGlow", CYAN, "Neon", pivot=pivot)
    for x, up, back, mesh, w in ((-1.9, .9, 1.9, tip, .95), (1.9, .9, 1.9, tip, .95), (-.8, .3, 2.7, tip, .9), (.8, .3, 2.7, tip, .9), (-1.5, 2.2, 1.9, tail, 1.), (1.5, 2.2, 1.9, tail, 1.), (-.6, 3.2, 1.7, tail, .95), (.6, 3.2, 1.7, tail, .95), (0, 1.7, 2.8, tail, 1.1)):
        root = v(x * .15, 3.2, 1.7)
        mesh.horn([root, root + v(x * .6, up * .05 + .15, back * .5), root + v(x * 1.1, up * .5, back * .95), root + v(x * .95, up, back)], [w * .6, w, w * .9, 0], .3, v(x, .8, -.3))
    for x, up, back, w in ((0, 3.6, 1.4, .62), (-1.05, 2.7, 1.55, .46), (1.05, 2.7, 1.55, .46)):
        core.horn([pivot + v(x * .1, .1, 0), pivot + v(x * .6, .5, back * .65), pivot + v(x * 1.1, up * .52, back), pivot + v(x, up, back - .05)], [.3, w, w * .85, 0], .36, v(x * .3, .6, -1))
    # The comet's trail glows on its underside too, so it shows from behind.
    for x, up in ((0, 1.35), (-1.2, 1.5), (1.2, 1.5)):
        core.horn([pivot + v(x * .4, .2, 1.0), pivot + v(x * .85, .42, 2.0), pivot + v(x * 1.15, up, 2.45 - abs(x) * .3)], [.2, .4, 0], .3, v(x * .4, -.2, 1))

    # HEAD
    head = parts("Head", INDIGO, on_head=True)
    head.loft([ring(2.15, .62, .7, .6), ring(2.5, 1.16, 1.12, .95, lift=[-.05, -.1, .12, -.04, -.1]), ring(3.0, 1.5, 1.24, 1.15, lift=[.02, -.14, .1, -.12, .1]),
               ring(3.6, 1.34, 1.2, 1.15, lift=[.06, .1, -.1, .12, -.1]), ring(4.02, .92, .8, .85), ring(4.2, .5, .4, .5)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    eyes(parts, skull, (.8, 3.08, -1.08), 30, 1.08, rim=LILAC, iris=(196, 40, 190), light=(255, 140, 240))
    # MUZZLE: long and slim, pale underneath, a dark blunt nose.
    muzzle, nose = parts("Antler", PALE, on_head=True), parts("HeadLow", NIGHT, on_head=True)
    def snout(z, wide, top, mid, bottom):
        return [v(-wide * .5, top, z), v(-wide, mid, z), v(-wide * .55, bottom, z), v(wide * .55, bottom, z), v(wide, mid, z), v(wide * .5, top, z)]
    muzzle.skin([snout(-.9, .66, 2.95, 2.55, 2.2), snout(-1.6, .5, 2.8, 2.5, 2.2), snout(-2.05, .44, 2.72, 2.48, 2.22), snout(-2.25, .3, 2.64, 2.46, 2.3)])
    head.horn([v(0, 3.5, -1.02), v(0, 3.02, -1.5), v(0, 2.78, -2.1)], [.56, .56, .36], .16, v(0, 1, -.5))
    nose.skin([[v(x * k, 2.62 + y * k, z) for x, y in ((-.27, .14), (-.22, -.05), (0, -.2), (.22, -.05), (.27, .14), (0, .2))] for z, k in ((-2.1, .85), (-2.32, 1.05), (-2.44, .7))])
    # Slanted lids, and a blaze running up into the crown star.
    for s in (-1, 1):
        nose.horn([v(.16 * s, 3.5, -1.16), v(.72 * s, 3.76, -1.26), v(1.26 * s, 3.74, -.84), v(1.75 * s, 3.98, -.3)], [.2, .28, .24, 0], .18, v(.45 * s, .2, -1))
    # CHEEKS and nape, night below and lilac on top.
    ruff, under = parts("Ruff", VIOLET, on_head=True), nose
    for s in (-1, 1):
        for a, y, dy, length, width, lift in ((76, 2.85, -.15, 1.25, .66, .45), (70, 2.5, -.45, 1.15, .66, .4)):
            feather(ruff, skull, a * s, y, radial((a + 62) * s) + v(0, dy, 0), length, width, .22, lift, blunt=.8)
        for a, y, dy, length, width in ((112, 2.8, -.7, 1.3, .8), (142, 2.75, -1.6, 1.3, .85)):
            feather(under, skull, a * s, y, radial((a + 30) * s) + v(0, dy, 0), length, width, .22, .42)
        feather(ruff, skull, 152 * s, 3.5, v(.1 * s, -1, 0), 1.2, .85, .24, .4)
    feather(ruff, skull, 180, 3.15, v(0, -1, 0), 1.3, .9, .24, .5)
    for z, l, w in ((-.55, .8, .5), (-.1, 1.1, .66), (.4, 1.1, .7)):
        ruff.horn([v(0, 3.95, z), v(0, 4.36, z + l * .5), v(0, 4.5 - z * .6, z + l)], [w * .8, w, 0], .24, v(0, 1, -.3))

    # EARS: leaf-shaped, held out sideways under the antlers.
    base, end = v(1.1, 3.5, .15), v(2.75, 3.72, .55)
    ear, inner = Mesh("EarR", INDIGO, on_head=True, pivot=base), Mesh("EarRBelly", LILAC, on_head=True, pivot=base)
    way = end - base
    ear.horn([base - way * .1, base + way * .35 + Y * .1, base + way * .7 + Y * .08, end], [.42, .86, .66, 0], .24, v(.2, .25, -1))
    inner.horn([base + way * .08 + v(0, 0, -.12), base + way * .38 + v(0, .08, -.2), base + way * .84 + v(0, .04, -.08)], [.26, .54, 0], .14, v(.2, .25, -1))
    parts.pair(ear); parts.pair(inner)

    # ANTLERS: heavy stepped beams that bow out and close in again; every tine sheds its bark for crystal.
    antler, ice, spark, held = muzzle, parts("Crystals", ICE, on_head=True), parts("HeadGlow", CYAN, "Neon", on_head=True), parts("HeadStars", GOLD, on_head=True)
    section = [(-1., .1), (-.35, .9), (.45, .8), (1., -.1), (.3, -.85), (-.5, -.7)]
    def bark(points, widths, twist):
        """Every stretch flares over the next one, like growth rings."""
        line, sizes = [], []
        for k, (a, b) in enumerate(zip(points, points[1:])):
            line += [a, a + (b - a) * .6]
            sizes += [(widths[k] * 1.12, widths[k] * .95), (widths[k + 1] * .92, widths[k + 1] * .8)]
        tube(antler, line + [points[-1]], sizes + [widths[-1]], section, up=v(0, .3, -1), twist=twist)
    def gem(a, way, size):
        """A blue shard with a glowing one bursting out beside it."""
        side = unit(np.cross(way, v(0, .2, 1)))
        shard(spark, a - way * .3, a + way * size * 1.05, size * .6)
        shard(ice, a - way * .3 + side * .08, a + unit(way + side * .55) * size * .7, size * .46)
        shard(ice, a - way * .3 - side * .08, a + unit(way - side * .65) * size * .55, size * .42)
    for s in (-1, 1):
        m = v(s, 1, 1)
        beam = [v(.5, 3.6, .05), v(1.0, 4.4, .3), v(1.95, 4.8, .5), v(2.8, 5.35, .4), v(3.05, 6.1, .1), v(2.65, 6.75, -.2)]
        bark([p * m for p in beam], [.46, .42, .38, .33, .25, .14], .12)
        for a, b, c, w, size in (((.85, 4.15, .2), (.98, 4.45, -.85), (1.3, 5.05, -1.35), .27, .8), ((1.5, 4.6, .4), (1.28, 5.25, .3), (1.45, 5.8, .1), .28, .85),
                                 ((2.4, 5.05, .45), (2.05, 5.6, .35), (2.1, 6.1, .2), .27, .8), ((2.7, 5.25, .4), (3.5, 5.3, .45), (3.95, 5.75, .3), .27, .85),
                                 ((3.05, 6.0, .15), (3.5, 6.2, .1), (3.75, 6.6, -.05), .23, .75), ((2.0, 4.8, .5), (2.4, 5.0, 1.3), (2.75, 5.6, 1.7), .28, .85)):
            a, b, c = v(*a) * m, v(*b) * m, v(*c) * m
            bark([a, b, c], [w * 1.2, w, w * .7], .15)
            gem(c, unit(c - b), size)
        gem(beam[-1] * m, unit(v(-.35 * s, 1, -.15)), 1.)
        for x, y, z, size, turn in ((1.75, 4.72, .12, .42, .2), (2.85, 5.45, .1, .5, -.2)):
            for side in (-1, 1):
                p, face = v(x, y, z + (.75 if side > 0 else 0)) * m, v(.1 * s, .1, side)
                star(held, p, face, size, thick=.45, turn=turn)
                star(spark, p, face, size * .5, thick=1.15, turn=turn)
    # The crown: a great star between the beams, on a spire flanked by shards.
    antler.horn([v(0, 3.6, -1.14), v(0, 4.15, -1.0), v(0, 4.7, -.75)], [.4, .5, .3], .24, v(0, .3, -1))
    for s in (-1, 1):
        shard(spark, v(.24 * s, 3.8, -.85), v(.85 * s, 4.8, -1.0), .42)
    crown = v(0, 5.1, -.68)
    star(held, crown, v(0, .12, -1), 1.15, 8, .56, .24)
    star(spark, crown, v(0, .12, -1), .62, 4, .4, .62)
    # Same colour, same draw call.
    rim = next(m for m in parts if m.name == "EyeRim")
    inside = next(m for m in parts if m.name == "Ruff")
    inside.tris += rim.tris
    parts.remove(rim)
    return fit(parts, NECK, HEAD_AT, HEAD_SIZE)
