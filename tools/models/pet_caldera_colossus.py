"""Caldera Colossus: a volcano that got up and walked.   python tools/models/pet_kit.py caldera_colossus"""
import numpy as np

from pet_basalt_crab import pillar
from pet_clover_fox import bib
from pet_ember_gecko import copy, spot
from pet_kit import Parts, drop, eyes, hit, radial, ring
from pet_magma_dragon import BARREL, scale, tube, unit
from pet_magma_toad import crust
from sculpt import Mesh, v

NAME = "Caldera Colossus"
GIANT = True
DARK, ROCK, PALE = (62, 58, 78), (104, 98, 116), (158, 150, 158)
SAND, SAND_LOW = (255, 214, 156), (226, 158, 104)
CORE, LAVA, HOT = (196, 44, 24), (255, 104, 18), (255, 216, 74)
UP = v(0, 1, 0)


def build():
    parts = Parts()

    # BODY: a boulder of a chest, glowing between its plates.
    body = parts("Body", CORE)
    body.loft([ring(1.5, 1.3, 1.1, 1.3, .5), ring(2.1, 2.05, 1.8, 2.0, .4), ring(3.2, 2.5, 2.2, 2.2, .3), ring(4.2, 2.6, 2.0, 2.2, .4), ring(4.9, 2.0, 1.4, 1.9, .6)])
    trunk = copy(body)
    low, rock, pale = parts("RockLow", DARK), parts("Rock", ROCK), parts("RockTop", PALE)
    heart = v(0, 3.0, .4)
    crust([low, rock], trunk, heart, [(-46, -18, 11), (-18, 10, 12), (10, 36, 12)], .3, .88, .12, skip=lambda a, e: abs(a) < 42)
    belly = parts("Belly", SAND)
    for t, hem, span, n, out in ((2.5, 1.65, 44, 3, .16), (3.2, 2.25, 52, 4, .24), (3.9, 2.95, 56, 4, .32)):
        bib(belly, trunk, v(0, 0, .3), t, hem, span, n, .36, out)
    core = parts("Core", HOT, "Neon") # the heart shows through the chest
    n = v(0, 0, -1); p = hit(copy(body, belly), v(0, 2.55, -9), -n)
    spot(low, p, n, .56, .1, .3, stretch=1.1); spot(core, p, n, .36, .22, .2, stretch=1.15, dome=.08)

    # THE VOLCANO: grows out of the shoulders, open at the top.
    cz = 1.15
    cone, lava, glow = parts("Cone", CORE), parts("Lava", LAVA, "Neon"), core
    cone.loft([ring(3.3, 2.6, 2.0, 2.3, cz - .3), ring(4.4, 2.35, 2.0, 2.1, cz - .1), ring(5.6, 1.62, 1.55, 1.6, cz), ring(6.5, 1.16, 1.12, 1.16, cz), ring(6.72, 1.0, .96, 1.0, cz)])
    hill = copy(cone)
    slope = lambda a, y: hit(hill, v(0, y, cz) + radial(a) * 8, -radial(a))
    for y, count, mesh, l, w, t, off in ((4.2, 13, low, 1.5, 1.35, .42, 0), (5.0, 12, rock, 1.45, 1.25, .4, 14), (5.75, 10, low, 1.25, 1.12, .36, 4), (6.35, 9, pale, 1.05, 1.0, .34, 20)):
        for i in range(count):
            a = off + i * 360 / count
            if abs((a + 180) % 360 - 180) < 34 and y < 5:
                continue
            d = radial(a); at = slope(a, y)
            scale(mesh, at, d + UP * .55, -UP + d * .5, l * (1 + .12 * (-1) ** i), w, t, .12, .16, blunt=.72, point=.86)
    # Rim: broken teeth of rock round a boiling lake
    for i in range(9):
        a = i * 40 + 10; d = radial(a); r0 = v(0, 6.35, cz) + d * 1.04; h = (.95, .6, .8, .5, 1.02, .66, .86, .55, .75)[i]
        (pale if i % 2 else rock).horn([r0 - d * .1, r0 + UP * h * .55 + d * .12, r0 + UP * h + d * .2], [.8, .84, .4], .44, d)
    lava.loft([[v(0, y, cz) + radial(a) * r for a in range(330, -30, -45)] for y, r in ((6.5, .9), (6.92, .96))])
    for x, z, h, w in ((0, 0, .86, .7), (.46, .3, .62, .5), (-.42, .34, .74, .52), (-.2, -.5, .56, .46), (.4, -.36, .5, .4)):
        b = v(x, 6.8, cz + z)
        glow.horn([b, b + UP * h * .35, b + UP * h * .7 + v(x * .3, 0, z * .3), b + UP * h + v(x * .5, 0, z * .5)], [w, w * 1.1, w * .8, w * .2], w * .8, v(.4, .1, -1))
    # Streams: from the lip to the hem, thinning, pooling, forking
    armour = copy(cone, low, rock, pale)
    def stream(a0, turn, bottom, w, fork=0):
        pts, wide, cool = [v(0, 6.86, cz) + radial(a0) * .7], [w], []
        ys = np.linspace(6.75, bottom, 7)
        for k, y in enumerate(ys):
            a = a0 + turn * k / 6 + (3.5 if k % 2 else -3.5) * (k > 0)
            d = radial(a); q = hit(armour, v(0, y, cz) + d * 8, -d)
            pts.append(q + d * .07 + UP * .03)
            wide.append(w * (1.1, .92, 1.08, .86, 1.0, .84, 1.2)[k])
        out = radial(a0 + turn * .5) + UP * .5
        lava.horn(pts, wide, .34, out)
        glow.horn([p + unit(out) * .13 for p in pts[1:6]], [w * .3, w * .42, w * .32, w * .3, 0], .22, out)
        if fork:
            q, d = pts[3], radial(a0 + fork)
            ends = [hit(armour, v(0, y, cz) + radial(a0 + fork * f) * 8, -radial(a0 + fork * f)) + radial(a0 + fork * f) * .07 for y, f in ((5.35, .75), (4.7, 1.05), (4.1, 1.1))]
            lava.horn([q] + ends, [w * .5, w * .55, w * .5, w * .66], .3, d + UP * .5)
    stream(-52, -16, 4.2, .86); stream(48, 22, 3.8, .95, 34); stream(116, 12, 3.5, .85); stream(176, -10, 2.9, 1.15, 34); stream(-112, -18, 3.4, .95, 26)

    # HEAD: a carved mask thrust out in front, jaw like a doorstep.
    hz = -2.35
    head = parts("Head", ROCK, on_head=True)
    head.loft([ring(2.75, 1.1, .8, 1.1, hz), ring(3.05, 1.5, 1.1, 1.4, hz, lift=[-.05, 0, .1, .1, .1]), ring(3.75, 1.72, 1.3, 1.6, hz, lift=[.06, -.06, .06, 0, 0]), ring(4.6, 1.5, 1.05, 1.4, hz, lift=[-.05, .08, 0, 0, 0]), ring(5.0, .95, .6, .9, hz)])
    skull = copy(head)
    eyes(parts, skull, (.84, 3.98, -3.4), 22, 1.24, rim=HOT, iris=(16, 116, 178), light=(104, 236, 255), tilt=-.02)
    mask, shade, stone = parts("Mask", SAND, on_head=True), parts("MaskLow", SAND_LOW, on_head=True), parts("HeadLow", DARK, on_head=True)
    fire = parts("HeadLava", LAVA, "Neon", on_head=True)
    # Jaw and its tusks, a slit of fire between the lips
    lip = lambda y, k, l=(.0, .0, .12, .2, .2): ring(y, 1.62 * k, 1.72 * k, 1.0 * k, hz + .1, lift=list(l))
    mask.loft([ring(2.05, .9, 1.15, .6, hz + .1), lip(2.4, .95), lip(2.86, 1.), lip(2.96, .86)])
    fire.loft([lip(2.8, .84), lip(3.16, .84)])
    chin = copy(mask)
    for s in (-1, 1):
        for x, h, w in ((.98, .95, .5), (.42, .4, .34)):
            q = v(x * s, 2.78, hz - 1.5 + x * .36)
            shade.horn([q - UP * .2, q + UP * h * .45 + v(.06 * s, 0, -.12), q + UP * h + v(-.04 * s, 0, -.06)], [w, w, w * .3], w * .8, v(.4 * s, 0, -1))
        d = radial(20 * s)
        # Upper lip, nose, cheekbones
        mask.horn([v(1.62 * s, 3.36, -2.5), v(1.12 * s, 3.3, -3.38), v(.5 * s, 3.36, -3.72), v(-.08 * s, 3.42, -3.8)], [.3, .42, .44, .4], .36, v(.4 * s, .1, -1))
        spot(stone, v(.22 * s, 3.66, -3.86), unit(v(.2 * s, .2, -1)), .1, .08, .3)
        for a, y, l, w in ((80, 3.5, 1.25, .8), (74, 4.1, 1.15, .7), (112, 3.2, 1.2, .8), (112, 3.95, 1.2, .8)):
            out = radial(a * s); at = hit(skull, v(0, y, hz) + out * 6, -out)
            scale(mask if a < 90 else stone, at, out, v(.1 * s, -.1, 1), l, w, .3, .24, blunt=.75, point=.8)
        # Brow: one long ledge of basalt, cracked with fire
        stone.horn([v(.0, 4.36, -3.66), v(.5 * s, 4.62, -3.72), v(1.15 * s, 4.88, -3.46), v(1.8 * s, 4.98, -2.7), v(2.15 * s, 5.2, -1.9)], [.5, .6, .62, .54, 0], .56, v(.35 * s, .5, -1))
    mask.horn([v(0, 4.2, -3.6), v(0, 3.86, -3.84), v(0, 3.56, -3.98), v(0, 3.44, -3.8)], [.36, .5, .74, .6], .5, v(0, .2, -1))

    # CROWN: basalt columns, tallest in the middle, their heads still molten.
    top = parts("Crown", PALE, on_head=True)
    for x, z, h, r, lean in ((0, -2.85, 1.8, .44, 0), (.7, -2.75, 1.55, .4, .2), (-.7, -2.75, 1.7, .4, -.2), (1.3, -2.4, 1.15, .36, .42), (-1.3, -2.4, 1.0, .36, -.42), (1.68, -1.85, .7, .32, .62), (-1.68, -1.85, .85, .32, -.62),
                             (.36, -2.15, 1.45, .4, .1), (-.38, -2.15, 1.25, .4, -.1), (1.0, -1.85, .95, .36, .34), (-1.0, -1.85, 1.1, .36, -.34)):
        at = v(x, 4.75, z); tilt = v(lean, 0, .06)
        pillar(stone if abs(x) in (.7, 1.68, .36) else head, top, at, h, r, tilt, .3 + x)
        axis = unit(UP + tilt); X = unit(np.cross(axis, v(0, .1, 1))); Z = np.cross(X, axis)
        if h > 1.05: # a coal set into the head of the taller ones
            loop = lambda k, y: [at + axis * (h + y) + (X * np.cos(q) - Z * np.sin(q)) * r * k for q in np.arange(6) * np.pi / 3]
            fire.loft([loop(.62, .2), loop(.58, .42), loop(.2, .66)])

    # SHOULDERS: slabs like cliff ledges.
    for s in (-1, 1):
        for x, y, z, l, w, o in ((1.7, 4.9, -.9, 1.9, 1.7, (.55, 1, -.4)), (2.1, 4.55, .1, 1.8, 1.7, (.8, 1, .1)), (1.2, 5.0, -1.3, 1.5, 1.4, (.3, 1, -.6))):
            scale(rock if x > 2 else pale, v(x * s, y - .5, z), v(o[0] * s, *o[1:]), v(s, -.35, 0), l, w, .6, .16, .2, blunt=.8, point=.84)

    # ARMS: longer than its legs, walking on its knuckles.
    F = v(0, 0, -1)
    pivot = v(2.2, 4.2, -.4)
    arm, slab, fist, vein = (Mesh("LegFR" + n, c, m, pivot=pivot) for n, c, m in (("", CORE, "Stud"), ("Mid", ROCK, "Stud"), ("Low", DARK, "Stud"), ("Glow", LAVA, "Neon")))
    joints = [v(1.5, 4.2, -.2), v(2.6, 4.15, -.5), v(3.7, 3.2, -.75), v(3.95, 2.3, -1.2), v(3.85, 1.4, -1.6)]
    tube(arm, joints, [.95, 1.1, .92, .8, .8], BARREL, up=F)
    solid = copy(arm)
    for a, b, w, l, t, m in ((joints[1], joints[2], 1.3, 1.45, .4, slab), (joints[2], joints[4], 1.2, 1.9, .42, slab)):
        along = unit(b - a); X = unit(np.cross(along, v(.1, .2, 1))); Y = np.cross(X, along)
        for i in range(6):
            q = i * np.pi / 3 + .3; out = X * np.cos(q) + Y * np.sin(q); mid = a * .55 + b * .45
            at = hit(solid, mid + out * 5, -out)
            if at is not None:
                scale(fist if i % 3 == 1 else m, at - along * l * .42, out, along, l, w, t, .1, .14, blunt=.8, point=.84)
    for a, l, w in ((-20, 1.7, 1.5), (45, 1.6, 1.4), (110, 1.5, 1.3), (165, 1.5, 1.4), (230, 1.3, 1.2)):
        out = unit(UP * 1.1 + radial(a) * .9); at = hit(solid, v(1.95, 4.1, -.35) + out * 5, -out)
        scale(slab if a in (-20, 110) else fist, at - v(.5, 0, 0), out, v(1, -.3, 0), l, w, .42, .1, .16, blunt=.8, point=.84)
    # Fist: a block of stone, four square knuckles, a thumb
    c = v(3.8, .0, -1.75)
    lump = Mesh("", 0)
    lump.loft([ring(.0, .95, 1.05, .95), ring(.35, 1.15, 1.2, 1.1), ring(1.05, 1.16, 1.15, 1.1, lift=[.05, -.05, .05, -.05, .05]), ring(1.6, .8, .8, .8)])
    fist.tris += [t + c for t in lump.tris]
    for k, x in enumerate((-.84, -.28, .28, .84)):
        for y0, y1, z0, w in ((.95, 1.45, -.95, .54), (.1, .82, -1.02, .5)):
            p0 = c + v(x, 0, z0 + abs(x) * .22)
            box = lambda y, r: [p0 + v(i * r * w * .5, y, j * r * .3) for i, j in ((-1, 1), (1, 1), (1, -1), (-1, -1))]
            (slab if y0 > .5 else fist).loft([box(y0, .9), box(y0 + .1, 1.06), box(y1 - .1, 1.0), box(y1, .72)])
    slab.horn([c + v(-.95, 1.1, -.1), c + v(-1.3, .72, -.55), c + v(-1.0, .45, -1.0)], [.6, .66, .5], .5, v(-1, 0, -.4))
    vein.loft([[c + v(0, y, .02) + radial(a) * r for a in (150, 90, 30, -30, -90, -150)] for y, r in ((1.5, .84), (1.72, 1.02), (1.92, .8))])
    for m in (arm, slab, fist, vein):
        parts.pair(m)

    # HIND LEGS: short pillars.
    pivot = v(1.35, 2.5, 1.5)
    leg, knee, foot = (Mesh("LegBR" + n, c, pivot=pivot) for n, c in (("", CORE), ("Mid", ROCK), ("Low", DARK)))
    tube(leg, [v(1.0, 3.0, 1.4), v(1.45, 2.2, 1.6), v(1.6, 1.2, 1.7), v(1.65, .4, 1.6)], [1.1, 1.05, .86, .9], BARREL, up=F)
    hold = copy(leg)
    for y, off in ((2.15, 0), (1.3, 30)):
        for i in range(6):
            d = radial(i * 60 + off); at = hit(hold, v(1.55, y, 1.65) + d * 5, -d)
            scale(knee if (i + off // 30) % 2 else foot, at, d, -UP, 1.15, 1.1, .34, .16, .14, blunt=.8, point=.84)
    foot.loft([[v(1.68, y, 1.45) + radial(a) * r for a in (150, 90, 30, -30, -90, -150)] for y, r in ((0, 1.12), (.32, 1.16), (.66, .86))])
    for a in (-44, 0, 44):
        d = radial(a + 10); q = v(1.68, 0, 1.45) + d * .95
        knee.horn([q + UP * .5 - d * .2, q + UP * .36 + d * .2, q + UP * .08 + d * .42], [.58, .66, .6], .44, d + UP * .4)
    for m in (leg, knee, foot):
        parts.pair(m)

    # TAIL: a slump of boulders.
    pivot = v(0, 2.6, 2.2)
    tail, seam = parts("Tail", ROCK, pivot=pivot), parts("TailGlow", LAVA, "Neon", pivot=pivot)
    tube(seam, [v(0, 2.7, 1.9), v(0, 2.2, 2.9), v(.1, 1.5, 3.7), v(.25, 1.2, 4.5)], [.6, .5, .4, .26], up=UP)
    for q, r in (((0, 2.5, 2.5), .92), ((.03, 1.95, 3.25), .76), ((.12, 1.45, 3.95), .62), ((.26, 1.2, 4.6), .5)):
        tail.loft([[v(*q) + UP * y * r + radial(a + q[2] * 40) * r * k for a in (150, 90, 30, -30, -90, -150)] for y, k in ((-.8, .5), (-.35, 1.), (.4, .92), (.85, .42))])
    return drop(parts)
