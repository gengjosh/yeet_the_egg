"""Sunblade Lion: its mane is a sunburst of golden swords.   python tools/models/pet_kit.py sunblade_lion"""
import numpy as np

from pet_clover_fox import curve
from pet_elderleaf_beetle import DOWN, UP, bent, fit, panel, rim, vein
from pet_kit import Parts, drop, eyes, hit, radial, ring
from pet_magma_dragon import BARREL, scale, tube, unit
from sculpt import Mesh, v

NAME = "Sunblade Lion"
GIANT = True
PALE, GOLD, AMBER, BRONZE = (255, 238, 164), (255, 198, 40), (236, 142, 32), (176, 88, 30)
DARK, FIRE = (76, 30, 34), (255, 96, 20)
MID = v(0, 4.55, -1.15)  # the middle of the sun


def sword(edge, gold, core, root, tip, width, face, bow=0.):
    """A broad sword blade: dark edge, thick golden middle on both faces, a glowing groove."""
    root, tip, face = v(*root), v(*tip), unit(face)
    at = lambda k, w=0.: root + (tip - root) * k + face * (bow * 4 * k * (1 - k) + w)
    edge.horn([at(0), at(.3), at(.72), at(1)], [width * .62, width * .8, width * 1.12, 0], width * .09, face)
    gold.horn([at(0, .03), at(.3, .03), at(.7, .03), at(.92, .02)], [width * .44, width * .56, width * .8, 0], width * .34, face)
    if core is not None:
        core.horn([at(.2, width * .1), at(.45, width * .16), at(.68, width * .2), at(.84, width * .1)], [width * .1, width * .17, width * .24, 0], width * .3, face)


def build():
    parts = Parts()

    # BODY: a mighty chest, a tucked waist, strong hips.
    body = parts("Body", AMBER)
    spine = [(-1.5, 3.2, .6, .7, .9), (-1.05, 3.05, 1.15, 1.0, 1.3), (-.2, 2.85, 1.28, 1.02, 1.12), (.7, 2.72, 1.05, .9, .82), (1.5, 2.72, 1.14, .92, .86), (2.1, 2.62, .8, .7, .7), (2.35, 2.6, .4, .35, .35)]
    body.skin([[v(x * w, y + (up if o > 0 else dn) * o, z) for x, o in BARREL] for z, y, w, up, dn in spine])
    trunk = Mesh("", 0); trunk.tris = list(body.tris); trunk = [trunk]
    height = lambda z: float(np.interp(z, [s[0] for s in spine], [s[1] for s in spine]))
    low, armour, edge, glow = parts("BodyLow", BRONZE), parts("Armour", GOLD), parts("Trim", DARK), parts("BodyGlow", FIRE, "Neon")
    def lay(mesh, z, degrees, flow, *a, **k):
        for s in ((-1, 1) if degrees % 180 else (1,)):
            t = np.radians(degrees); out = v(np.sin(t) * s, np.cos(t), 0); c = v(0, height(z), z)
            scale(mesh, hit(trunk, c + out * 6, -out), out, v(*flow) * v(s, 1, 1), *a, **k)
    # Fur along the flanks in two tones.
    for z in (-.4, .15, .7, 1.25, 1.75):
        lay(low, z, 118, (0, -.5, 1), .95, .72, .18, .26)
        lay(body, z + .1, 82, (0, -.35, 1), .95, .74, .18, .3)
    for a, y in ((150, 2.5), (180, 2.3), (210, 2.5), (165, 2.95), (195, 2.95)):
        d = radial(a); q = hit(trunk, v(0, y, 1.6) + d * 5, -d)
        scale(low if y < 2.6 else body, q, d, v(0, -1, 0), 1.0, .8, .18, .24)
    # A back of golden plates with glowing seams, a row of short swords down the middle.
    for z in (-.35, .3, .95, 1.55):
        lay(armour, z, 40, (.12, 0, 1), 1.05, .95, .24, .24, glow=edge)
    for z, l in ((-.1, .95), (.5, 1.15), (1.1, 1.1), (1.65, .9)):
        q = hit(trunk, v(0, 8, z), DOWN)
        sword(edge, armour, glow, q - UP * .3 - v(0, 0, .15), q + v(0, l * .85, l * .8), .8, v(1, 0, 0))

    # CHEST: a pale shaggy bib.
    belly = parts("Belly", PALE)
    for y, xs, l in ((2.1, (-.55, .55, 0), 1.0), (2.55, (-.72, .72, -.26, .26), 1.05), (3.0, (-.8, .8, -.42, .42, 0), 1.1), (3.4, (-.6, .6, -.2, .2), 1.05)):
        for x in xs:
            q = hit(trunk, v(x, y, -6), v(0, 0, 1))
            if q is not None:
                scale(belly, q, v(x * .6, .1, -1), v(x * .12, -1, 0), l, .78, .2, .3, blunt=.8, point=.62)

    # HEAD: a broad flat face, square muzzle, stern brow.
    hz = -1.5
    head = parts("Head", AMBER, on_head=True)
    head.loft([ring(3.35, .72, .7, .7, hz), ring(3.7, 1.28, 1.1, 1.0, hz, lift=[-.05, -.1, .1, -.04, -.1]),
               ring(4.3, 1.55, 1.2, 1.1, hz, lift=[.02, -.14, .08, -.12, .1]), ring(4.95, 1.42, 1.2, 1.1, hz, lift=[.06, .1, -.1, .12, -.1]),
               ring(5.45, 1.0, .86, .9, hz), ring(5.65, .5, .42, .5, hz)])
    skull = Mesh("", 0); skull.tris = list(head.tris); skull = [skull]
    eyes(parts, skull, (.76, 4.5, -2.55), 24, 1.08, rim=PALE, iris=(206, 44, 20), light=(255, 150, 40))
    pale, ink, fire = parts("Muzzle", PALE, on_head=True), parts("HeadTrim", DARK, on_head=True), parts("HeadGlow", FIRE, "Neon", on_head=True)
    box = lambda z, w, top, low, k=.6: [v(-w, low + .1, z), v(-w, (top + low) / 2, z), v(-w * k, top, z), v(w * k, top, z), v(w, (top + low) / 2, z), v(w, low + .1, z), v(.12, low, z), v(-.12, low, z)]
    head.skin([box(-2.2, .4, 4.95, 4.2), box(-2.75, .4, 4.62, 4.0), box(-3.15, .3, 4.36, 4.0)])
    pale.skin([box(-2.3, .72, 4.15, 3.5), box(-2.85, .74, 4.1, 3.52), box(-3.2, .5, 4.0, 3.62)])
    pale.skin([box(-2.2, .46, 3.6, 3.12), box(-2.8, .42, 3.6, 3.16), box(-3.02, .26, 3.5, 3.26)])
    ink.skin([[v(x * k, y, z) for x, y in ((-.42, 4.42), (.42, 4.42), (.3, 4.16), (0, 3.98), (-.3, 4.16))] for k, z in ((.9, -3.0), (1., -3.26), (.7, -3.36))])
    ink.horn([v(0, 4.05, -3.18), v(0, 3.9, -3.27), v(0, 3.68, -3.22)], [.1, .1, .1], .06, v(0, 0, -1))
    for s in (-1, 1):
        ink.horn([v(0, 3.72, -3.2), v(.3 * s, 3.62, -3.16), v(.66 * s, 3.78, -2.86)], [.12, .13, 0], .07, v(0, 0, -1))
        pale.horn([v(.4 * s, 3.62, -3.02), v(.41 * s, 3.45, -3.1), v(.4 * s, 3.22, -3.08)], [.2, .17, 0], .1, v(0, 0, -1))
        for x, y in ((.42, 3.92), (.56, 3.78), (.6, 3.98)):
            ink.plate((v(x * s, y, -3.02 + (x - .42) * .8), v(1, 0, 0), UP, unit(v(.5 * s, 0, -1))), [(-.05, -.05), (.05, -.05), (.05, .05), (-.05, .05)], -.1, .12, .8)
        # Brows like drawn blades.
        tube(ink, [v(.2 * s, 4.98, -2.7), v(.7 * s, 5.14, -2.76), v(1.2 * s, 5.34, -2.42), v(1.8 * s, 5.75, -1.9)], [(.18, .14), (.24, .18), (.2, .16), 0])
        # Cheek tufts in front of the mane.
        for y, l, dy in ((4.2, 1.0, .1), (3.8, 1.05, -.3)):
            d = radial(72 * s); q = hit(skull, v(0, y, hz) + d * 6, -d)
            scale(pale, q, d - v(0, 0, .5), v(s, dy, .15), l, .6, .18, .3, blunt=.7, point=.6)
    # SUN on the forehead: a raised disc with a glowing heart.
    disc = bent((0, 5.5, -2.42), (0, 1, .55), (0, .55, -1))
    circle = lambda r, n=8: [(r * np.cos(a), r * np.sin(a)) for a in (np.arange(n) + .5) * 2 * np.pi / n]
    panel(ink, disc, circle(.46), -.4, .1, (1., .5))
    panel(fire, disc, circle(.3), -.1, .24, (1., .4), bump=.06)

    # MANE: four tiers of swords standing out like a sunburst.
    tiers = [parts("ManeLow", BRONZE, on_head=True), parts("Mane", GOLD, on_head=True), pale]
    def burst(gold, count, turn, start, reach, width, z, lean, core, dip=.2):
        for i in range(count):
            a = turn + i * 2 * np.pi / count
            d = v(np.sin(a), np.cos(a), 0)
            if d[1] < -.5 and reach[0] > 2.5:
                continue  # the shoulders are there
            r = reach[i % len(reach)] * (1 - dip * max(0, -np.cos(a)) ** 1.5)
            root = MID + d * start + v(0, 0, z)
            sword(ink, gold, core, root, MID + d * r + v(0, 0, z + lean * r), width, unit(v(0, 0, -1) + d * lean), bow=.12)
    n = 14
    burst(tiers[0], n, np.pi / n, .9, (3.75, 3.4), .95, .45, .2, None, .25)
    burst(tiers[1], n, 0, .9, (4.8, 4.05), 1.1, .12, .14, fire, .25)
    burst(tiers[1], n, np.pi / n, .9, (2.75, 2.5), .9, -.2, .12, None)
    burst(tiers[2], n, 0, .9, (1.95, 1.8), .66, -.52, .06, None, .1)
    # The back of the sun: a carved golden shield, so nobody sees the roots.
    back = bent(MID + v(0, 0, .55), (0, 1, .0), (0, 0, 1), lambda x, y: .75 - .22 * (x * x + y * y))
    panel(tiers[1], back, circle(1.5, 10), -.9, .06, (1., .6, .25))
    rim(ink, back, circle(1.5, 10), .28, .26)
    rim(ink, back, circle(.62, 10), .14, .22)
    panel(fire, back, circle(.4), -.2, .2, (1., .4), bump=.08)
    for i in range(10):
        a = i * np.pi / 5
        vein(ink, back, [(.68 * np.cos(a), .68 * np.sin(a)), (1.4 * np.cos(a), 1.4 * np.sin(a))], [.16, .08], .2)

    # EARS: small and round, in front of the swords.
    pivot = v(.95, 5.3, -1.5)
    ear, inner = Mesh("EarR", AMBER, pivot=pivot, on_head=True), Mesh("", 0)
    f = bent((.92, 5.2, -1.95), (.55, 1, .1), (.25, .1, -1), lambda x, y: .25 * x * x)
    round_ = [(-.36, 0), (-.5, .45), (-.3, .84), (.08, .96), (.42, .78), (.52, .4), (.36, 0)]
    panel(ear, f, round_, -.22, .1, (1., .5)); rim(ear, f, round_, .2, .22)
    panel(inner, f, [(x * .6, y * .62 + .1) for x, y in round_], 0, .15, (1., .4))
    parts.pair(ear); ink.tris += inner.tris + inner.mirrored('').tris

    # LEGS: pillars with armoured shoulders, cuffs and dark claws.
    def leg(name, pivot, path, sizes, fz, front):
        limb, plate, claw, hot = (Mesh(name + e, c, m, pivot=pivot) for e, c, m in (("", AMBER, "Stud"), ("Mid", GOLD, "Stud"), ("Claw", DARK, "Stud"), ("Glow", FIRE, "Neon")))
        tube(limb, path, sizes, up=v(0, 0, -1))
        x0 = path[-1][0]
        limb.loft([[v(x0 + x * k, y, fz + z * k) for x, z in ((-.4, -.7), (.4, -.7), (.66, -.15), (.5, .52), (-.5, .52), (-.66, -.15))][::-1] for y, k in ((0, 1.), (.32, 1.05), (.66, .74))])
        for a in (-28, 0, 28):
            d = radial(a); p = v(x0, .2, fz) + d * .5
            claw.horn([p + UP * .1, p + d * .32 + UP * .12, p + d * .66 - UP * .16], [.3, .34, 0], .22, UP)
        # Cuff: three pointed plates round the ankle.
        for a in (0, 62, 124, 186, -62):
            d = radial(a); q = hit([limb], v(x0, .8, fz + .2) + d * 4, -d)
            scale(plate, q, d, UP, .8, .62, .16, .22, blunt=.9, point=.7, glow=claw)
        # Shoulder: a bordered plate with a carved sun ray, a smaller one under it.
        big = 1. if front else .92
        c, out = v(path[1][0] + sizes[1] * .72, path[1][1] + .35, path[1][2]), v(1, .35, -.25 if front else .1)
        for k in (1, 0):
            sheet = bent(c + v(-.06 * k, .78 - .62 * k, 0), (0.0, -1, .12), out, lambda x, y: .3 - .32 * x * x - .1 * (y - .8) ** 2)
            o = [(p * (1 - .12 * k) * big, q * big) for p, q in ((-.45, 0), (-.82, .4), (-.72, 1.0), (0, 1.62), (.72, 1.0), (.82, .4), (.45, 0))]
            panel(plate, sheet, o, -.3, .1, (1., .5), centre=(0, .7)); rim(claw, sheet, o, .2, .2)
            if not k:
                panel(hot if front else limb, sheet, [(0, .32), (-.2, .66), (0, 1.12), (.2, .66)], -.1, .24, (1., .3))
                for s in (-1, 1):
                    vein(claw, sheet, [(.3 * s, .3), (.42 * s, .7), (.16 * s, 1.25)], [.1, .13, .04], .18)
        for m in (limb, plate, claw) + ((hot,) if front else ()):
            parts.pair(m)
    leg("LegFR", v(1.05, 2.9, -.85), [v(.85, 3.3, -.75), v(1.22, 2.6, -.85), v(1.3, 1.6, -.95), v(1.28, .62, -1.0)], [.62, .84, .58, .5], -1.12, True)
    leg("LegBR", v(1.0, 2.75, 1.5), [v(.75, 3.1, 1.4), v(1.18, 2.45, 1.45), v(1.24, 1.5, 1.8), v(1.22, .62, 1.7)], [.6, .88, .52, .44], 1.55, False)

    # TAIL: a rising curve that ends in a sun of blades.
    pivot = v(0, 2.8, 2.0)
    tail, dark, gold, hot = (parts("Tail" + e, c, m, pivot=pivot) for e, c, m in (("", AMBER, "Stud"), ("Claw", DARK, "Stud"), ("Mid", GOLD, "Stud"), ("Glow", FIRE, "Neon")))
    path = [v(0, 2.7, 1.7), v(0, 2.75, 2.6), v(0, 3.1, 3.35), v(0, 4.0, 3.75), v(0, 4.9, 3.6)]
    ts = np.linspace(0, 4, 9)
    tube(tail, [curve(path, t) for t in ts], [.46, .42, .38, .34, .32, .3, .28, .27, .26])
    for t in (1.2, 2.0, 2.8):
        a, b = curve(path, t), curve(path, t + .5)
        for d in (v(1, 0, 0), v(-1, 0, 0), unit(np.cross(b - a, v(1, 0, 0)))):
            scale(gold, a + d * .3, d, b - a, .7, .5, .14, .3, glow=dark)
    end = path[-1] - UP * .1
    for a, l, w in ((0, 2.7, 1.1), (46, 2.1, .9), (-46, 2.1, .9), (98, 1.45, .72), (-98, 1.45, .72)):
        t = np.radians(a); d = v(0, np.cos(t), np.sin(t))
        sword(dark, gold, hot if abs(a) < 90 else None, end - d * .1, end + d * l, w, v(1, 0, 0))
    # The eye sockets share the muzzle's colour: one draw call less.
    socket = next(m for m in parts if m.name == "EyeRim")
    pale.tris += socket.tris
    parts.remove(socket)
    fit(parts, 7.75 / max(t[:, 1].max() for m in parts for t in m.tris))
    return drop(parts)
