"""Magma Dragon: a chunky four-legged baby dragon in cracked rock armour.

python tools/models/pet_kit.py magma_dragon
"""
import numpy as np

from pet_kit import Parts, drop, eyes, hit, ring, v
from sculpt import Mesh

NAME = "Magma Dragon"
GIANT = True
NECK = v(0, 3.3, -1.1)

DEEP, RED, BRIGHT, HOT = (158, 28, 38), (206, 44, 32), (240, 76, 36), (255, 128, 36)
GOLD, AMBER, ROCK = (255, 222, 132), (240, 164, 66), (70, 38, 52)
MAGMA, BONE = (255, 138, 20), (255, 236, 196)

# Cross-sections, seen along the tube: x to the side, y away from its middle. All uneven.
BARREL = [(.3, 1.), (.8, .62), (1., -.04), (.82, -.62), (.36, -.96), (-.36, -.96), (-.82, -.62), (-1., -.04), (-.8, .62), (-.3, 1.)]
STONE = [(.22, 1.), (.95, .42), (.8, -.62), (0, -.95), (-.88, -.5), (-.9, .5)]


def unit(a):
    a = np.asarray(a, float)
    return a / np.linalg.norm(a)


def tube(mesh, path, sizes, shape=STONE, up=v(0, 1, 0), twist=0.):
    """A faceted tube; sizes are (half width, half height) or one number, 0 ends in a point."""
    path, rings = [np.asarray(p, float) for p in path], []
    for k, (p, size) in enumerate(zip(path, sizes)):
        w, h = size if isinstance(size, tuple) else (size, size)
        along = path[min(k + 1, len(path) - 1)] - path[max(k - 1, 0)]
        side = unit(np.cross(up, along)); top = unit(np.cross(along, side))
        a = twist * k
        rings.append([p + side * (x * np.cos(a) - y * np.sin(a)) * w + top * (x * np.sin(a) + y * np.cos(a)) * h for x, y in shape])
    mesh.skin(rings)


def surface(under, middle, out):
    """The outside of `under`, straight out from `middle`."""
    out = unit(out)
    return hit(under, np.asarray(middle, float) + out * 9, -out)


def scale(mesh, at, out, flow, length, width, thick, lift=.25, sink=.08, glow=None, blunt=.62, point=.74):
    """A chiselled armour plate: flat-topped, widest a third down, rooted at `at`.
    With `glow` a slightly larger molten one lies under it, so its edge shines."""
    out = unit(out)
    flow = unit(flow - out * np.dot(flow, out))
    way = unit(flow + out * lift)
    side = unit(np.cross(way, out)); top = unit(np.cross(side, way))
    top = top if np.dot(top, out) > 0 else -top
    def lay(m, w, l, t, down):
        root = at - out * (sink + down)
        rings = []
        for k, wide, high in ((-.06, blunt, .7), (.36, 1., 1.), (.72, point, .8), (1., .0, .0)):
            p = root + way * l * k
            rings.append([p + side * x * w * wide + top * y * t * high for x, y in ((-.5, 0), (-.27, .9), (.2, 1.), (.5, .1), (.05, -.6))])
        m.skin(rings)
    lay(mesh, width, length, thick, 0)
    if glow is not None:
        lay(glow, width * 1.16, length * 1.1, thick * .55, thick * .42)


def build():
    parts = Parts()

    # BODY: a deep chest carried high, sloping to the hips.
    body = parts("Body", RED)
    spine = [(-1.3, 2.9, .62, .6, .7), (-.85, 2.6, 1.2, 1.0, 1.2), (.0, 2.28, 1.42, 1.12, 1.12), (.75, 2.14, 1.36, 1.06, 1.0), (1.35, 2.0, 1.06, .84, .8), (1.8, 1.95, .5, .45, .45)]
    body.skin([[v(x * w, y + (up if o > 0 else dn) * o, z) for x, o in BARREL] for z, y, w, up, dn in spine])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    height = lambda z: float(np.interp(z, [s[0] for s in spine], [s[1] for s in spine]))
    def clock(degrees, s=1):
        """Out from the spine: 0 is up, 90 the side."""
        a = np.radians(degrees)
        return v(np.sin(a) * s, np.cos(a), 0)

    # FLANKS: three tiers of scales, brightest on top.
    lowscale, flank = parts("BodyLow", DEEP), parts("Scales", BRIGHT)
    magma, plates = parts("Magma", MAGMA, "Neon"), parts("Plates", ROCK)
    def armour(mesh, z, degrees, length, width, thick, lift, glow=None, flow=v(0, -.25, 1)):
        for s in ((-1, 1) if degrees else (1,)):
            out = clock(degrees, s)
            at = surface(trunk, v(0, height(z), z), out)
            scale(mesh, at, out, flow, length, width, thick, lift, glow=glow)
    for z in (-.5, .0, .5, 1.0):
        armour(lowscale, z, 116, .95, .74, .2, .26)
    for z in (-.75, -.25, .25, .75, 1.2):
        armour(flank, z, 84, 1.0, .8, .22, .3)
    # BACK: rock plates with molten rims, then a ridge of tall blades.
    for z in (-.7, -.1, .5, 1.1):
        armour(plates, z, 44, 1.05, .98, .26, .34, magma)
    for z, tall in ((-.3, 1.), (.35, 1.4), (.95, 1.2), (1.45, .9)):
        at = surface(trunk, v(0, height(z), z), v(0, 1, 0))
        plates.horn([at - v(0, .3, .2), at + v(0, tall * .4, .12), at + v(0, tall, tall * .62)], [.62, .8, 0], .2, v(1, 0, 0))
        magma.horn([at - v(0, .3, .32), at + v(0, tall * .2, .3), at + v(0, tall * .55, tall * .72 + .1)], [.6, .66, 0], .12, v(1, 0, 0))

    # BELLY: broad overlapping chest shields, hem over hem, lowest first.
    belly, under = parts("Belly", GOLD), parts("BellyLow", AMBER)
    for row, (y, wide, length, count) in enumerate(((1.22, .5, .8, 2), (1.6, .8, .95, 3), (2.08, .46, .95, 2), (2.46, .84, .95, 3), (2.86, .42, .9, 2))):
        for x in sorted(np.linspace(-wide, wide, count), key=lambda x: -abs(x)):
            at = hit(trunk, v(x, y + .2, -5), v(0, 0, 1))
            if at is not None:
                scale(belly if row % 2 else under, at, v(x * .5, -.1, -1), v(x * .1, -1, 0), length - abs(x) * .15, 1.0 if row % 2 else .92,
                      .26, .3 + .14 * (row % 2) + row * .03, sink=.08, glow=magma if count == 3 and x else None, blunt=.85, point=.5)

    # HEAD
    hz = -1.55
    head = parts("Head", RED, on_head=True)
    head.loft([ring(3.2, .72, .7, .7, hz), ring(3.5, 1.36, 1.2, 1.1, hz, lift=[-.05, -.1, .1, -.04, -.1]),
               ring(4.02, 1.74, 1.36, 1.32, hz, lift=[.02, -.16, .1, -.14, .12]),
               ring(4.72, 1.46, 1.34, 1.34, hz, lift=[.06, .1, -.12, .14, -.1]),
               ring(5.26, 1.02, .9, 1.0, hz, lift=[.04, -.06, .08, -.06, .06]), ring(5.46, .52, .44, .6, hz)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    eyes(parts, skull, (.86, 4.3, -2.6), 25, 1.16, rim=HOT, iris=(232, 84, 10), light=(255, 214, 50))
    # MUZZLE: a blunt stepped snout with a nose plate, glowing nostrils and two fangs.
    snout, jaw = parts("Muzzle", BRIGHT, on_head=True), head
    def box(z, wide, top, bottom, slope=.62):
        return [v(-wide, bottom, z), v(-wide, (top + bottom) / 2, z), v(-wide * slope, top, z), v(0, top + .1, z - .1), v(wide * slope, top, z), v(wide, (top + bottom) / 2, z), v(wide, bottom, z), v(0, bottom - .06, z - .12)]
    snout.skin([box(-2.5, .62, 4.3, 3.4, .5), box(-2.95, .78, 4.02, 3.34, .55), box(-3.32, .7, 3.94, 3.28), box(-3.58, .4, 3.76, 3.36, .5)])
    jaw.skin([box(-2.4, .66, 3.42, 2.98), box(-3.0, .6, 3.4, 3.0), box(-3.38, .38, 3.38, 3.14)])
    rock, fire = parts("HeadPlates", ROCK, on_head=True), parts("HeadGlow", MAGMA, "Neon", on_head=True)
    for s in (-1, 1):
        fire.horn([v(.16 * s, 3.66, -3.42), v(.3 * s, 3.76, -3.47), v(.5 * s, 3.88, -3.34)], [.1, .17, 0], .12, v(0, .2, -1))
    rock.horn([v(0, 3.8, -3.1), v(0, 4.12, -3.4), v(0, 4.6, -3.55)], [.4, .36, 0], .22, v(0, 0, -1))
    fangs = parts("Fangs", BONE, on_head=True)
    for s in (-1, 1):
        fangs.horn([v(.46 * s, 3.45, -3.28), v(.46 * s, 3.24, -3.36), v(.44 * s, 2.96, -3.36)], [.26, .22, 0], .12, v(0, 0, -1))
    # BROWS: heavy slanted rock ledges.
    for s in (-1, 1):
        tube(rock, [v(.18 * s, 4.86, -2.86), v(.72 * s, 5.0, -2.92), v(1.3 * s, 5.16, -2.5), v(1.95 * s, 5.5, -1.95)], [(.2, .16), (.26, .2), (.24, .2), 0])
    # HORNS: thick, stepped, sweeping out and back, then up to molten tips.
    for s in (-1, 1):
        path = [v(.66 * s, 4.95, -1.35), v(1.0 * s, 5.65, -1.05), v(1.42 * s, 6.1, -.5), v(1.78 * s, 6.5, .1), v(1.84 * s, 7.0, .55)]
        bands, widths = [], []
        for k, (a, b) in enumerate(zip(path, path[1:])):
            bands += [a, a + (b - a) * .55]
            widths += [.62 - k * .115, .45 - k * .095]
        tube(rock, bands + [path[4]], widths + [.13], twist=.1)
        tube(fire, [path[3] * .4 + path[4] * .6, path[4] + v(0, .05, .02), v(1.66 * s, 7.4, .72)], [.17, .2, 0])
        # A second, shorter pair behind the brows.
        tube(rock, [v(1.2 * s, 4.75, -1.2), v(1.75 * s, 5.02, -.7), v(2.15 * s, 5.3, -.1), v(2.3 * s, 5.8, .3)], [.36, .33, .22, 0], twist=.2)
    # CROWN of plates over the skull and a jagged frill round the cheeks.
    for x, y, z, l, w in ((0, 5.36, -2.2, 1.0, .8), (-.5, 5.2, -1.6, .95, .74), (.5, 5.2, -1.6, .95, .74), (0, 5.4, -1.4, 1.1, .84)):
        at = hit(skull, v(x, 9, z), v(0, -1, 0))
        scale(rock, at, v(x * .5, 1, 0), v(x * .2, 0, 1), l, w, .24, .22, sink=.12, glow=fire)
    # A molten crest in the brow, set in rock.
    out = v(0, .3, -1)
    at = hit(skull, v(0, 4.72, -9), v(0, 0, 1))
    scale(rock, at, out, v(0, 1, 0), .95, .66, .2, .2, point=.8)
    scale(fire, at + v(0, .1, -.24), out, v(0, 1, 0), .68, .4, .2, .2, point=.8)
    frill = parts("Frill", HOT, on_head=True)
    for s in (-1, 1):
        for a, y, dy, length, width in ((90, 4.2, .28, 1.6, .7), (92, 3.72, -.25, 1.5, .66), (112, 3.95, -.05, 1.3, .7)):
            out = v(np.sin(np.radians(a)) * s, 0, -np.cos(np.radians(a)))
            at = surface(skull, v(0, y, hz), out)
            scale(frill, at, out, v(.5 * s, dy, 1), length, width, .24, .75, blunt=.55, point=.5)
        for a, y in ((130, 4.6), (128, 3.9), (164, 4.3), (162, 3.6)):
            out = v(np.sin(np.radians(a)) * s, 0, -np.cos(np.radians(a)))
            scale(rock, surface(skull, v(0, y, hz), out), out, v(0, -1, .1), .95, .85, .2, .34, glow=fire)

    # WINGS: arm, three fingers, sagging membranes between them.
    pivot = v(.95, 3.0, .1)
    arm, skin, inner, claw = (Mesh(n, c, m, pivot=pivot) for n, c, m in (("WingR", RED, "Stud"), ("WingRLow", DEEP, "Stud"), ("WingRMid", HOT, "Stud"), ("WingRClaw", ROCK, "Stud")))
    wrist = v(3.25, 5.65, .95)
    elbow = v(2.1, 3.85, 1.2)
    tips = [v(5.7, 7.2, 2.0), v(6.2, 4.7, 2.7), v(4.8, 2.6, 3.1), v(1.0, 2.0, 1.4)]
    face = unit(np.cross(tips[0] - wrist, tips[2] - wrist)); face = face if face[2] < 0 else -face
    tube(arm, [v(.6, 2.8, .0), v(1.3, 3.4, .6), elbow, elbow * .5 + wrist * .5 + v(-.05, 0, .02), wrist, wrist + v(.2, .35, -.05)], [.42, .44, .38, .28, .34, .12], up=v(0, 0, -1))
    for tip, bow in zip(tips[:3], (.12, .1, .08)):
        way = tip - wrist
        tube(arm, [wrist, wrist + way * .4 - face * -bow, wrist + way * .75 + face * bow * .8, tip], [.28, .23, .16, 0], up=-face)
        claw.horn([tip - way * .16, tip - way * .06, tip + unit(way) * .42 + v(0, -.05, 0)], [.26, .3, 0], .2, face)
    claw.horn([wrist + v(-.1, 0, 0), wrist + v(.0, .4, -.25), wrist + v(.4, .95, -.6)], [.44, .42, 0], .26, v(0, 0, -1))
    # Rock plates climbing the arm, seen from both sides.
    for k, (a, b) in enumerate(((v(1.3, 3.4, .6), elbow), (elbow, wrist), (elbow * .45 + wrist * .55, wrist + v(.1, .3, 0)))):
        for d in (-1, 1):
            scale(claw, a + v(-.1, .1, (.3 if k else .5) * d), v(-.35, .2, d), b - a, .95, .62, .2, .16)
    roots = [wrist, wrist, wrist, elbow]
    for (a0, a1), (b0, b1), pull in zip(zip(roots, tips), zip(roots[1:], tips[1:]), (.7, .68, .66)):
        m0, m1 = (a0 + b0) / 2, None
        m1 = m0 + ((a1 + b1) / 2 - m0) * pull * 1.12
        def lay(mesh, starts, ends):
            loops = [[], []]
            for p, q, sag, k0, k1 in zip((a0, m0, b0), (a1, m1, b1), (0, .42, 0), starts, ends):
                for loop, k in zip(loops, (k0, k1)):
                    loop.append(p + (q - p) * k - face * sag * np.sin(np.pi * min(k, .8)))
            loop = loops[0] + loops[1][::-1]
            mesh.skin([[p + face * .06 for p in loop], [p - face * .06 for p in loop]])
        # The glowing part licks outward like a flame.
        lay(inner, (0, 0, 0), (.36, .74, .36)); lay(skin, (.36, .74, .36), (.97, 1., .97))
    for m in (arm, skin, inner, claw):
        parts.pair(m)

    # LEGS
    def leg(name, pivot, path, sizes, foot, plate):
        limb, dark = Mesh(name, RED, pivot=pivot), Mesh(name + "Claw", ROCK, pivot=pivot)
        tube(limb, path, sizes, up=v(0, 0, -1))
        fx, fz = foot
        limb.loft([[v(fx + x * k, y + .5, fz + z * k) for x, z in ((-.35, -.6), (.35, -.6), (.68, -.12), (.46, .52), (-.44, .52), (-.64, -.1))][::-1] for y, k in ((0, 1.05), (.3, 1.08), (.66, .72))])
        for a in (-32, 0, 32):
            d = v(np.sin(np.radians(a)), 0, -np.cos(np.radians(a)))
            p = v(fx, .5, fz) + d * .42
            dark.horn([p + v(0, .24, 0), p + d * .34 + v(0, .24, 0), p + d * .72 + v(0, .03, 0)], [.38, .42, 0], .26, v(0, 1, 0))
        dark.horn([v(fx, .95, fz + .3), v(fx + .05, 1.0, fz + .72), v(fx + .1, 1.32, fz + 1.02)], [.36, .32, 0], .2, v(0, 1, 0))
        at, out, length, width = plate
        for z in (-.5, .5):
            scale(limb, at + v(-.12, -.3, z), out, v(0, -1, 0), length * .85, width * .8, .24, .32)
        # Two overlapping pauldrons, the bigger on top.
        for k in (1, 0):
            scale(dark, at + v(-.02 * k, .32 - .62 * k, 0), out, v(0, -1, .12), length * (1. - .12 * k), width * (1.3 - .35 * k), .28, .42 - .1 * k, point=.6)
        parts.pair(limb); parts.pair(dark)
    leg("LegFR", v(1.0, 2.1, -.7), [v(.8, 2.6, -.6), v(1.2, 1.9, -.7), v(1.34, 1.3, -.8), v(1.32, .8, -.88)], [(.55, .55), (.7, .7), (.6, .6), (.54, .54)], (1.3, -.98), (v(1.62, 1.95, -.95), v(.8, .1, -.6), 1., .84))
    leg("LegBR", v(1.0, 2.0, .95), [v(.75, 2.5, .9), v(1.3, 1.9, .9), v(1.44, 1.3, 1.1), v(1.42, .8, 1.12)], [(.62, .62), (.78, .98), (.6, .68), (.5, .5)], (1.44, .98), (v(1.86, 2.05, .8), v(1, .1, -.2), 1.05, .95))

    # TAIL: heavy, armoured, curling up into a molten mace of blades.
    pivot = v(0, 1.95, 1.3)
    tail, armor, ember = parts("Tail", RED, pivot=pivot), parts("TailClaw", ROCK, pivot=pivot), parts("TailGlow", MAGMA, "Neon", pivot=pivot)
    path = [v(0, 2.0, 1.0), v(0, 1.8, 1.9), v(0, 1.5, 2.75), v(0, 1.7, 3.55), v(0, 2.4, 4.1), v(0, 3.2, 4.2)]
    tube(tail, path, [(.8, .72), (.76, .68), (.58, .52), (.44, .42), (.34, .34), (.25, .25)], BARREL)
    stem = [Mesh("", 0)]; stem[0].tris = list(tail.tris)
    for k, (z, l) in enumerate(((1.7, 1.), (2.3, .95), (2.9, .8))):
        at = hit(stem, v(0, 6, z), v(0, -1, 0))
        armor.horn([at - v(0, .25, .15), at + v(0, .25, .1), at + v(0, l * .9, l * .75)], [.56, .6, 0], .2, v(1, 0, 0))
        for s in (-1, 1):
            out = v(s, .7, 0)
            scale(armor, hit(stem, v(0, path[1][1] - k * .15, z - .1) + unit(out) * 5, -unit(out)), out, v(0, 0, 1), .95 - k * .12, .8 - k * .12, .2, .32, glow=ember)
    end = path[-1]
    ember.horn([end - v(0, .3, .05), end + v(0, .45, .1), end + v(0, 1.35, .2)], [.4, .66, 0], .3, v(0, 0, 1))
    for s in (-1, 1):
        armor.horn([end - v(0, .3, 0), end + v(.5 * s, .1, .05), end + v(.85 * s, .95, .1)], [.4, .5, 0], .24, v(0, 0, 1))
    armor.horn([end - v(0, .3, 0), end + v(0, .1, .45), end + v(0, .8, .8)], [.4, .46, 0], .22, v(1, 0, 0))
    armor.horn([end - v(0, .3, 0), end + v(0, .15, -.4), end + v(0, .85, -.65)], [.4, .44, 0], .22, v(1, 0, 0))
    # The eye sockets share the frill's colour: one draw call less.
    rim = next(m for m in parts if m.name == "EyeRim")
    frill.tris += rim.tris
    parts.remove(rim)
    # A baby's head: everything on it grows around the neck.
    for m in parts:
        if m.on_head:
            m.tris = [(t - NECK) * 1.18 + NECK for t in m.tris]
    return drop(parts)
