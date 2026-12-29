"""Bubble Puffer: a fish that took a deep breath and is holding it, under a crown of bubbles.

python tools/models/pet_kit.py bubble_puffer
"""
import numpy as np

from pet_clover_fox import bib
from pet_kit import Parts, drop, eyes, radial, ring
from pet_magma_dragon import BARREL, scale, surface, tube, unit
from sculpt import Mesh, v

NAME = "Bubble Puffer"
MINT, AQUA, TEAL = (112, 240, 206), (38, 206, 190), (12, 146, 160)
CREAM, SAND = (255, 246, 214), (246, 214, 160)
ORANGE, TIP = (255, 122, 48), (255, 206, 84)
LIP, BUBBLE, SHINE = (255, 112, 122), (132, 208, 255), (255, 255, 255)
MIDDLE = v(0, 3.0, 0)


def spike(root, point, at, out, size, wide, bend=(0, 0, 0)):
    """A fat thorn in two colours, a little bent."""
    out = unit(out); a = unit(np.cross(out, v(.3, .2, 1))); b = np.cross(out, a)
    loop = lambda c, r: [c + (a * np.cos(k) * (1.12 if i % 2 else .92) + b * np.sin(k)) * r for i, k in enumerate(np.arange(5) * 2 * np.pi / 5)]
    bend = v(*bend)
    root.skin([loop(at - out * .2, wide), loop(at + out * size * .5 + bend * .3, wide * .56)])
    point.skin([loop(at + out * size * .4 + bend * .2, wide * .5), loop(at + out * size * .52 + bend * .35, wide * .62), [at + out * size + bend] * 5])


def bubble(mesh, shine, c, r, look=(-.45, .55, -.7)):
    """A faceted ball with a bright window on the side that faces the viewer."""
    c = np.asarray(c, float)
    loop = lambda y, q, turn: [c + v(np.cos(-k * np.pi / 4 + turn) * q, y, np.sin(-k * np.pi / 4 + turn) * q) * r for k in range(8)]
    mesh.loft([loop(-.92, .38, 0), loop(-.4, .92, 0), loop(.36, .94, 0), loop(.92, .38, 0)])
    n = unit(look); x = unit(np.cross(v(0, 1, 0), n)); y = np.cross(n, x)
    shine.plate((c + n * r * .84, x, y, n), [(np.sin(-a) * r * .36, np.cos(a) * r * .26) for a in np.arange(6) * np.pi / 3], -.1 * r, .16 * r, .8)


def build():
    parts = Parts()
    # BODY: one great ball, wider than tall.
    body, low = parts("Body", AQUA), parts("BodyLow", TEAL)
    body.loft([ring(.75, .8, .8, .8, .1), ring(1.25, 1.62, 1.56, 1.6, .1, lift=[.05, -.06, .06, -.05, .05]), ring(2.1, 2.3, 2.12, 2.2, .1, lift=[-.08, .08, -.08, .08, -.06]),
               ring(3.1, 2.5, 2.22, 2.4, .1, lift=[.08, -.08, .1, -.08, .08]), ring(4.1, 2.2, 1.98, 2.1, .1, lift=[-.08, .08, -.08, .1, -.06]),
               ring(4.85, 1.5, 1.4, 1.5, .1, lift=[.05, -.05, .06, -.05, .05]), ring(5.25, .7, .7, .7, .1)])
    ball = [Mesh("", 0)]
    ball[0].tris = list(body.tris)
    # BELLY: overlapping hems, brightest on top.
    belly, under = parts("Belly", CREAM), parts("BellyLow", SAND)
    for mesh, top, hem, span, n, cut, out in ((under, 1.5, .9, 46, 3, .22, .14), (belly, 1.85, 1.12, 62, 5, .26, .22), (under, 2.2, 1.5, 70, 6, .26, .26), (belly, 2.6, 1.9, 74, 6, .28, .34)):
        bib(mesh, ball, v(0, 0, 0), top, hem, span, n, cut, out)
    # Dark saddle spots on the back
    for a, y, l in ((150, 4.5, 1.1), (180, 4.7, 1.3), (210, 4.5, 1.1), (128, 3.7, 1.1), (165, 3.75, 1.2), (195, 3.75, 1.2), (232, 3.7, 1.1), (145, 2.9, 1.05), (180, 2.9, 1.1), (215, 2.9, 1.05), (108, 2.7, 1.), (252, 2.7, 1.)):
        out = radial(a)
        scale(low, surface(ball, v(0, y, .1), out + v(0, (y - 3) * .3, 0)), out + v(0, (y - 3) * .45, 0), v(0, -1, 0) + radial(a) * .1, l, 1.0, .2, .3)
    # SPIKES, all round and out of step from row to row.
    root, point = parts("Spikes", ORANGE), parts("SpikeTip", TIP)
    rows = ((62, (105, 145, 180, 215, 255), .8, .3), (38, (72, 98, 124, 150, 210, 236, 262, 288), .95, .32), (14, (84, 112, 138, 164, 196, 222, 248, 276), 1.05, .33),
            (-14, (98, 126, 153, 180, 207, 234, 262), 1., .32), (-38, (78, 112, 146, 180, 214, 248, 282), .85, .3), (-62, (40, 130, 230, 320), .65, .27))
    for high, angles, size, wide in rows:
        for a in angles:
            d = radial(a) * np.cos(np.radians(high)) + v(0, np.sin(np.radians(high)), 0)
            spike(root, point, surface(ball, MIDDLE, d), d, size, wide, v(0, .05, .22))

    # HEAD: the front of the ball, with two cheeks full of air.
    head = parts("Head", MINT, on_head=True)
    head.loft([ring(2.35, .9, .9, .4, -1.3), ring(2.75, 1.7, 1.18, .5, -1.3, lift=[.04, -.06, .08, -.06, .04]), ring(3.5, 1.96, 1.32, .6, -1.15, lift=[-.06, .08, -.08, .1, -.06]),
               ring(4.3, 1.62, 1.12, .7, -.95, lift=[.06, -.06, .08, -.06, .05]), ring(4.95, .8, .6, .6, -.75)])
    cheek, blush = parts("Cheeks", AQUA, on_head=True), parts("Blush", LIP, on_head=True)
    for s in (-1, 1):
        out = unit(v(.62 * s, -.05, -.8))
        c = v(1.42 * s, 2.78, -1.62)
        a = unit(np.cross(out, v(0, 1, 0))); b = np.cross(out, a)
        loop = lambda h, r: [c + out * h + (a * np.cos(k) + b * np.sin(k)) * r * (1.05 if i % 2 else .96) for i, k in enumerate(np.arange(9) * 2 * np.pi / 9)]
        cheek.skin([loop(-.5, .8), loop(.1, .86), loop(.5, .66), loop(.72, .3)])
        x = unit(np.cross(v(0, 1, 0), out)); y = np.cross(out, x)
        blush.plate((c + out * .66, x, y, out), [(np.sin(-k) * .4, np.cos(k) * .27) for k in np.arange(7) * 2 * np.pi / 7], -.15, .14, .8)
    eyes(parts, head, (1.0, 3.7, -2.0), 22, 1.16, rim=CREAM, iris=(226, 92, 32), light=(255, 206, 84))
    # MOUTH: puckered, holding the breath in.
    lip, hole = parts("Mouth", LIP, on_head=True), parts("MouthLow", (124, 34, 66), on_head=True)
    c = v(0, 2.78, -2.42)
    loop = lambda z, w, h: [c + v(np.cos(k) * w, np.sin(k) * h, z) for k in np.arange(8) * np.pi / 4 + .39]
    lip.skin([loop(.35, .5, .4), loop(-.1, .52, .42), loop(-.26, .4, .32), loop(-.24, .2, .15), loop(.2, .2, .15)])
    hole.skin([loop(.1, .24, .2), loop(-.17, .23, .18)])
    # Surprised little brows
    brow = parts("HeadLow", TEAL, on_head=True)
    for s in (-1, 1):
        brow.horn([v(.5 * s, 4.52, -1.7), v(1.0 * s, 4.68, -1.5), v(1.6 * s, 4.42, -1.2)], [.16, .36, 0], .34, v(.3 * s, .5, -1))

    # CROWN: a wreath of bubbles, the biggest in front.
    air, shine = parts("Bubbles", BUBBLE, on_head=True), parts("BubbleShine", SHINE, on_head=True)
    for x, y, z, r in ((0, 5.66, -.85, .66), (.92, 5.45, -.62, .46), (-.94, 5.5, -.6, .52), (1.12, 5.4, .1, .46), (-1.12, 5.36, .14, .4), (.72, 5.5, .8, .42), (-.7, 5.5, .8, .48), (0, 5.5, 1.05, .4), (.42, 6.24, -.62, .28), (-.34, 6.2, -.6, .24)):
        bubble(air, shine, (x, y, z), r)

    # SIDE FINS: far too small to steer with.
    pivot = v(2.35, 2.9, -.2)
    wing, web = Mesh("WingR", ORANGE, pivot=pivot), Mesh("WingRLow", TIP, pivot=pivot)
    face = unit(v(.3, .1, -1))
    for k, (a, l) in enumerate(((46, 1.15), (18, 1.4), (-10, 1.35), (-38, 1.05))):
        d = v(np.cos(np.radians(a)), np.sin(np.radians(a)), .3)
        o = pivot - v(.15, k * .05, 0)
        wing.horn([o, o + d * l * .55, o + d * l], [.36, .62, 0], .2, face)
        if k < 3:
            e = v(np.cos(np.radians(a - 14)), np.sin(np.radians(a - 14)), .3)
            web.horn([o, o + e * l * .5, o + e * l * .82], [.3, .5, 0], .26, face)
    parts.pair(wing); parts.pair(web)

    # TAIL: a stub and a fan.
    pivot = v(0, 3.0, 2.2)
    tail, fan, rays = parts("Tail", AQUA, pivot=pivot), parts("TailMid", ORANGE, pivot=pivot), parts("TailTip", TIP, pivot=pivot)
    tube(tail, [(0, 3.0, 1.9), (0, 3.02, 2.55), (0, 3.08, 3.0)], [(.72, .85), (.46, .56), (.3, .42)], BARREL)
    X = v(1, 0, 0)
    for k, a in enumerate((-52, -26, 0, 26, 52)):
        d = v(0, np.sin(np.radians(a)), np.cos(np.radians(a)))
        l = 1.35 + abs(a) * .006
        o = v(0, 3.06, 2.75)
        fan.horn([o, o + d * l * .6, o + d * l], [.4, .74, 0], .22, X)
        if k < 4:
            e = v(0, np.sin(np.radians(a + 13)), np.cos(np.radians(a + 13)))
            rays.horn([o, o + e * l * .55, o + e * l * .85], [.34, .56, 0], .3, X)
    return drop(parts)
