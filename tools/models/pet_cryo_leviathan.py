"""Cryo Leviathan: a sea serpent rearing out of the ice, with frozen antlers, sail fins and a whale's fluke.

python tools/models/pet_kit.py cryo_leviathan
"""
import numpy as np

from pet_clover_fox import curve
from pet_kit import Parts, drop, eyes, hit, radial, ring, v
from pet_magma_dragon import BARREL, STONE, scale, surface, tube, unit
from pet_omega_yolk_dragon import curtain
from pet_stormfeather_phoenix import crystal
from sculpt import Mesh

NAME = "Cryo Leviathan"
GIANT = True
NECK, HEAD, SIZE, SHIFT = v(0, 4.9, -1.4), 1.2, .74, -1.2

NAVY, BLUE, SKY = (30, 62, 158), (40, 122, 226), (92, 190, 248)
FROST, ICE, GLOW = (136, 214, 255), (216, 243, 255), (90, 244, 255)

SPINE = [(0, 5.3, -1.35), (0, 4.2, -1.3), (0, 2.95, -1.35), (0, 1.75, -.75), (.15, 1.2, .5), (.6, 1.7, 1.6), (1.0, 3.2, 2.75), (.75, 2.0, 4.1), (.1, .85, 5.0)]
GIRTH = [(.72, .7), (.92, .88), (1.32, 1.2), (1.36, 1.2), (1.18, 1.05), (1.02, .95), (.94, .9), (.84, .8), (.7, .66)]
SHARD = [(0, 1.), (.72, .3), (.8, -.5), (0, -.9), (-.95, -.1)]
BRUSH = [(.45, 1.15, 4.6), (.1, .85, 5.0), (-.6, .75, 5.7), (-1.2, 1.3, 6.4), (-1.35, 2.5, 6.6), (-1.1, 3.6, 6.2)]
BRUSH_GIRTH = [(.66, .62), (.68, .64), (.6, .55), (.48, .45), (.38, .36), (.3, .3)]


def frame(path, t):
    """Middle, direction to the tail, right side and back of a snake body that never rolls over."""
    a, b = curve(path, max(t - .05, 0)), curve(path, min(t + .05, len(path) - 1))
    way = unit(b - a)
    side = unit(v(1, 0, 0) - way * way[0])
    return curve(path, t), way, side, np.cross(way, side)


def snake(mesh, path, girth, steps):
    """The body itself, its rings swelling and shrinking so no stretch is a pipe."""
    rings = []
    for k, t in enumerate(np.linspace(0, len(path) - 1, steps)):
        p, _, side, back = frame(path, t)
        w, h = curve(girth, t) * (1.04 if k % 2 else .95)
        rings.append([p + side * x * w + back * y * h for x, y in BARREL])
    mesh.skin(rings)


def sail(bones, inner, outer, tipped, root, tips, face, thick=.2, pull=.74, sag=.12, split=.5, reach=1.12, width=1.9):
    """A webbed fin: bony rays from a root, scalloped skin in two tones, a crystal on every ray."""
    root, tips = np.asarray(root, float), [np.asarray(p, float) for p in tips]
    lines = []
    for k, p in enumerate(tips):
        lines.append((p - root, 0.))
        if k + 1 < len(tips):
            lines.append((((p + tips[k + 1]) / 2 - root) * pull, sag))
    at = lambda line, k: root + line[0] * k - face * line[1] * np.sin(np.pi * k)
    curtain(inner, [at(l, .06) for l in lines], [at(l, split + (.12 if i % 2 else 0)) for i, l in enumerate(lines)], face, thick * .55)
    curtain(outer, [at(l, split - .08) for l in lines], [at(l, .93 if i % 2 == 0 else 1.) for i, l in enumerate(lines)], face, thick * .4)
    for p in tips:
        d = p - root
        tube(bones, [root + d * .02, root + d * .4, root + d * .72, root + d * .97], [thick * 1.1, thick * .95, thick * .66, thick * .3], up=face)
        crystal(tipped, root + d * .86, root + d * reach, thick * width)


def build():
    parts = Parts()

    # BODY
    body, mid, low = parts("Body", BLUE), parts("BodyMid", SKY), parts("BodyLow", NAVY)
    snake(body, SPINE, GIRTH, 17)
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    def lay(mesh, under, path, t, degrees, length, width, thick, lift, sides=(-1, 1), glow=None, **k):
        p, way, side, back = frame(path, t)
        a = np.radians(degrees)
        for s in (sides if 0 < degrees < 180 else (1,)):
            out = side * np.sin(a) * s + back * np.cos(a)
            at = surface(under, p, out)
            if at is not None:
                scale(mesh, at, out, way, length, width, thick, lift, glow=glow, **k)
    big = lambda t: float(np.interp(t, (0, 1, 2.5, 4, 6, 8), (.7, .8, 1.1, 1., .85, .7)))
    # Scales in staggered rows, dark along the back and pale towards the belly.
    for k, t in enumerate(np.arange(.9, 7.8, .62)):
        g = big(t)
        lay(low, trunk, SPINE, t, 32, 1.05 * g, .95 * g, .2, .3)
        lay(body, trunk, SPINE, t + .3, 66, 1.1 * g, .95 * g, .2, .32)
        if t < 5.4 or t > 6:
            lay(mid, trunk, SPINE, t, 100, 1.05 * g, .9 * g, .2, .32)
    # BELLY: broad ice shields, hem over hem, seen on the raised chest and under the arch.
    belly = parts("Belly", ICE)
    for t in np.arange(3.05, .5, -.42):
        g = big(t)
        for d in (148, 180):
            lay(belly, trunk, SPINE, t + (.12 if d == 148 else 0), d, 1.0 * g, 1.12 * g, .24, .3, blunt=.85, point=.62)
    for t in np.arange(5.0, 7.4, .45):
        lay(belly, trunk, SPINE, t, 180, .8, 1.2, .2, .22, blunt=.85, point=.62)

    # RIDGE: a range of ice peaks down the whole back.
    peaks, spark = parts("Crystals", FROST), parts("BodyGlow", GLOW, "Neon")
    for k, (t, tall) in enumerate(((1.1, 1.1), (1.75, 1.6), (2.5, 2.1), (3.3, 1.8), (4.2, 1.3), (5.05, 1.2), (5.75, 1.6), (6.45, 1.5), (7.2, 1.0))):
        p, way, side, back = frame(SPINE, t)
        at = surface(trunk, p, back) - back * .3
        lean = unit(back + way * .45)
        crystal(peaks, at, at + lean * (tall + .3), .34 + tall * .2, k)
        for s in (-1, 1):
            o = at + side * .3 * s + way * (.12 * s)
            tip = o + unit(back + side * .55 * s + way * (.2 + .2 * s)) * (tall * (.62 if s * (-1) ** k > 0 else .45) + .3)
            crystal(spark if s * (-1) ** k > 0 else peaks, o, tip, .3 + tall * .09, k + s)
    # COLLAR: a wreath of icicles where the neck leaves the chest.
    for a in (-78, -52, 52, 78):
        d = radial(a)
        at = surface(trunk, v(0, 3.7, -1.3), d)
        crystal(peaks, at - d * .15, at + d * .55 + v(0, -.75, 0), .42, a)

    # HEAD: broad cheeks, a flat brow, a long orca snout.
    hz = -1.95
    head = parts("Head", BLUE, on_head=True)
    head.loft([ring(4.65, .74, .7, .8, hz), ring(4.98, 1.34, 1.16, 1.2, hz, lift=[-.05, -.1, .1, -.04, -.1]),
               ring(5.5, 1.7, 1.34, 1.36, hz, lift=[.02, -.14, .1, -.12, .1]), ring(6.1, 1.44, 1.3, 1.38, hz, lift=[.04, .1, -.1, .12, -.1]),
               ring(6.56, .96, .86, 1.0, hz), ring(6.72, .5, .4, .56, hz)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    eyes(parts, skull, (.88, 5.62, -3.0), 27, 1.2, rim=SKY, iris=(20, 142, 136), light=(140, 255, 196))
    dark, snout, frost, fire = parts("HeadLow", NAVY, on_head=True), parts("Muzzle", SKY, on_head=True), parts("Antlers", FROST, on_head=True), parts("HeadGlow", GLOW, "Neon", on_head=True)
    def box(z, wide, up, down, slope=.55):
        m = up * .4 + down * .6
        return [v(-wide * .9, down, z), v(-wide, m, z), v(-wide * slope, up, z), v(0, up + .1, z), v(wide * slope, up, z), v(wide, m, z), v(wide * .9, down, z), v(0, down - .1, z)]
    snout.skin([box(-2.9, .62, 5.62, 4.86), box(-3.45, .8, 5.34, 4.8), box(-4.0, .74, 5.16, 4.76), box(-4.34, .42, 4.98, 4.8)])
    frost.skin([box(-2.8, .62, 4.86, 4.3), box(-3.5, .66, 4.8, 4.34), box(-3.95, .5, 4.78, 4.44), box(-4.2, .26, 4.74, 4.54)])
    for s in (-1, 1):
        fire.horn([v(.14 * s, 5.06, -4.22), v(.28 * s, 5.14, -4.2), v(.44 * s, 5.2, -4.0)], [.08, .15, 0], .1, v(0, .5, -1))
        frost.horn([v(.52 * s, 4.86, -4.0), v(.53 * s, 4.66, -4.1), v(.52 * s, 4.34, -4.08)], [.24, .22, 0], .11, v(0, 0, -1))
        # Heavy dark lids that sweep into the cheeks.
        dark.horn([v(.2 * s, 6.02, -3.3), v(.78 * s, 6.24, -3.36), v(1.4 * s, 6.26, -2.86), v(1.98 * s, 6.5, -2.1)], [.26, .4, .36, 0], .24, v(.4 * s, .3, -1))
        # Whiskers like frozen currents.
        tube(frost, [v(.62 * s, 4.98, -3.8), v(1.15 * s, 4.84, -4.0), v(1.7 * s, 4.98, -3.7), v(2.15 * s, 5.0, -3.1), v(2.7 * s, 5.36, -2.8)], [.15, .15, .13, .1, 0])
        for y, a, dy, l in ((4.95, 96, -.5, 1.0), (4.85, 126, -1., 1.0)):
            out = radial(a * s)
            scale(snout, surface(skull, v(0, y, hz), out), out, v(.3 * s, dy, 1), l, .7, .2, .5)
    # BEARD of icicles.
    for x, z, l in ((0, -3.75, .95), (.3, -3.4, .8), (-.3, -3.4, .8), (.36, -2.95, .6), (-.36, -2.95, .6)):
        crystal(frost, (x, 4.6, z), (x * 1.3, 4.38 - l, z + .12), .3, x)
    # CROWN PLATES over the skull and down the neck.
    for x, y, z in ((0, 9, -2.9), (-.5, 9, -2.4), (.5, 9, -2.4), (0, 9, -2.0)):
        at = hit(skull, v(x, y, z), v(0, -1, 0))
        scale(dark, at, v(x * .5, 1, 0), v(x * .2, 0, 1), 1.05, .85, .22, .22, sink=.12)
    for y, angles, m in ((5.2, (150, 180, 210), dark), (5.95, (128, 162, 198, 232), head), (6.4, (145, 180, 215), dark)):
        for a in angles:
            out = radial(a)
            scale(m, surface(skull, v(0, min(y, 6.3), hz), out), out, v(0, -1, .1), 1.05, .9, .2, .36)
    # HORN: a twisted narwhal lance on the brow.
    a, b = v(0, 6.3, -2.85), v(0, 8.35, -4.1)
    ks = np.linspace(0, .84, 8)
    tube(frost, [a + (b - a) * k for k in ks], [(.34 if i % 2 == 0 else .26) * (1 - k * .75) for i, k in enumerate(ks)], STONE, up=v(0, 0, -1), twist=.45)
    crystal(fire, a + (b - a) * .76, b, .3)
    # ANTLERS: shards growing out of shards, every end alight.
    def branch(s, points, widths):
        pts = [v(x * s, y, z) for x, y, z in points]
        tube(frost, pts, [(w * 1.12, w * .95) for w in widths], SHARD, up=v(0, 0, -1), twist=.12)
        crystal(fire, pts[-2] * .35 + pts[-1] * .65, pts[-1] + unit(pts[-1] - pts[-2]) * .5, widths[-1] * 2.6 + .06)
    for s in (-1, 1):
        branch(s, [(.62, 6.3, -1.9), (1.05, 6.95, -1.7), (1.85, 7.45, -1.45), (2.2, 8.15, -1.2), (2.05, 8.8, -1.0)], [.42, .38, .32, .24, .12])
        branch(s, [(1.6, 7.25, -1.55), (2.35, 7.35, -1.7), (2.95, 7.75, -1.75)], [.27, .22, .11])
        branch(s, [(1.1, 6.95, -1.7), (1.2, 7.6, -2.0), (1.0, 8.2, -2.3)], [.27, .22, .1])
        branch(s, [(2.05, 7.8, -1.32), (2.7, 8.3, -1.0), (3.05, 8.95, -.8)], [.22, .17, .09])
        dark.horn([v(.55 * s, 6.2, -1.95), v(.75 * s, 6.62, -2.2), v(.85 * s, 7.05, -2.3)], [.7, .6, 0], .3, v(.1 * s, .3, -1))

    # EARS: small fins that fold with every mood.
    pivot = v(1.45, 5.55, -1.75)
    ear, web = (Mesh("EarR" + n, c, on_head=True, pivot=pivot) for n, c in (("", NAVY), ("Mid", FROST)))
    sail(ear, web, web, web, v(1.2, 5.5, -1.75), [v(2.6, 6.75, -.7), v(3.15, 6.05, -.5), v(3.05, 5.2, -.5), v(2.45, 4.5, -.6)], unit(v(.55, 0, -1)), .15)
    for m in (ear, web):
        parts.pair(m)

    # SAILS
    pivot = v(1.0, 3.1, -.85)
    bones, inner, outer, spike = (Mesh("WingR" + n, c, m, pivot=pivot) for n, c, m in (("", NAVY, "Stud"), ("Low", ICE, "Stud"), ("Mid", SKY, "Stud"), ("Glow", GLOW, "Neon")))
    root, face = v(1.35, 3.2, -.55), unit(v(.42, .05, -1))
    sail(bones, inner, outer, spike, root, [v(2.3, 7.7, .5), v(4.0, 7.8, 1.0), v(5.5, 6.7, 1.5), v(6.2, 4.9, 1.9), v(5.7, 3.0, 2.0), v(4.2, 1.6, 1.8)], face, .24, split=.46)
    tube(bones, [v(.6, 2.9, -.8), v(1.15, 3.1, -.7), v(1.75, 3.5, -.45), v(2.1, 3.9, -.3)], [.5, .56, .42, .2])
    for d, x in ((-1, 0), (1, 0)):
        for k, tip in enumerate((v(2.6, 6.6, .3), v(4.6, 5.8, 1.1), v(4.3, 3.4, 1.4))):
            scale(inner, root + face * .22 * d + unit(tip - root) * .15, face * d, tip - root, 1.7, .8, .22, .1, blunt=.6, point=.6)
    for m in (bones, inner, outer, spike):
        parts.pair(m)

    # FLIPPERS: broad paddles that carry the chest, ice claws along the rim.
    pivot = v(.95, 1.75, -1.1)
    foot, claw = Mesh("FootR", BLUE, pivot=pivot), Mesh("FootRClaw", ICE, pivot=pivot)
    way = unit(v(.55, 0, -1)); cross = v(way[2] * -1, 0, way[0])
    tube(foot, [v(.75, 1.95, -1.0), v(1.45, 1.5, -1.15), v(1.8, .85, -1.45), v(2.1, .34, -2.0), v(2.4, .26, -2.6)], [(.6, .6), (.68, .6), (.62, .5), (.95, .34), (.72, .2)], up=v(0, 1, .2))
    root = v(1.95, .5, -1.7)
    tips = [root * v(1, 0, 1) + (way * f + cross * x) * 1. + v(0, .12, 0) for x, f in ((-1.35, .75), (-.55, 1.55), (.4, 1.65), (1.3, 1.0))]
    sail(foot, foot, foot, claw, root, tips, v(0, 1, 0), .3, pull=.82, sag=-.1, reach=1.42, width=1.25)
    for k, (p, l) in enumerate(((v(1.75, 1.75, -1.35), 1.0), (v(1.95, 1.15, -1.75), .95))):
        scale(foot if k else claw, p, v(.6, .55, -.6), v(.25, -1, -.3), l, .95, .22, .28)
    crystal(claw, (1.75, 1.2, -1.0), (2.75, 1.75, -.55), .42)
    for m in (foot, claw):
        parts.pair(m)

    # TAIL: rises from the last coil and opens into a frozen fluke.
    pivot = v(.1, .85, 5.0)
    tail, tailmid, taillow, tailice, tailglow = (parts("Tail" + n, c, m, pivot=pivot) for n, c, m in (("", BLUE, "Stud"), ("Mid", SKY, "Stud"), ("Low", NAVY, "Stud"), ("Claw", FROST, "Stud"), ("Glow", GLOW, "Neon")))
    snake(tail, BRUSH, BRUSH_GIRTH, 10)
    stem = [Mesh("", 0)]
    stem[0].tris = list(tail.tris)
    for k, t in enumerate(np.arange(1.0, 4.6, .55)):
        g = .72 - k * .05
        lay(taillow, stem, BRUSH, t, 34, 1.1 * g, 1.0 * g, .18, .3)
        lay(tailmid, stem, BRUSH, t + .25, 88, 1.1 * g, 1.0 * g, .18, .3)
        p, way, side, back = frame(BRUSH, t)
        at = surface(stem, p, back) - back * .2
        crystal(tailice if k % 2 == 0 else tailglow, at, at + unit(back + way * .4) * (1.15 - k * .09), .4 - k * .02, k)
    end = v(*BRUSH[-1])
    for s in (-1, 1):
        o = end + v(.05 * s, -.15, 0)
        sail(taillow, tailice, tailmid, tailglow, o, [o + v(.4 * s, 2.2, -.35), o + v(1.7 * s, 3.0, -.45), o + v(2.9 * s, 2.5, -.1), o + v(3.1 * s, 1.1, .2)], unit(v(-.12 * s, .2, 1)), .2, pull=.8, sag=.08)
    for d in (-1, 1):
        crystal(tailice, end + v(0, -.3, 0), end + v(0, .95, .32 * d), .55, d)

    # The eye sockets share the muzzle's colour: one draw call less.
    rims = next(m for m in parts if m.name == "EyeRim")
    snout.tris += rims.tris
    parts.remove(rims)
    for m in parts:
        shift = v(0, 0, SHIFT)
        m.tris = [(((t - NECK) * HEAD + NECK if m.on_head else t) + shift) * SIZE for t in m.tris]
        if m.pivot is not None:
            m.pivot = (((m.pivot - NECK) * HEAD + NECK if m.on_head else m.pivot) + shift) * SIZE
    return drop(parts)
