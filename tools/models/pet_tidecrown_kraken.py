"""Tidecrown Kraken: the king under the sea, eight great arms and a crown of coral and pearls.

python tools/models/pet_kit.py tidecrown_kraken
"""
import numpy as np

from pet_clover_fox import bib, curve
from pet_coral_seahorse import coral
from pet_kit import Parts, drop, eyes, hit, jag, radial, ring
from pet_magma_dragon import BARREL, scale, surface, tube, unit
from sculpt import Mesh, v

NAME = "Tidecrown Kraken"
GIANT = True
FIT = .83
WINE, CRIMSON, SCARLET, CORAL = (104, 14, 50), (176, 24, 58), (228, 52, 62), (255, 118, 92)
CREAM, BLUSH, GLOW = (255, 226, 196), (246, 172, 150), (64, 240, 255)
GOLD, GOLD_LOW, PEARL, REEF, REEF_TIP = (255, 200, 52), (206, 128, 24), (248, 244, 255), (28, 190, 190), (150, 255, 226)


def arm(skin, pale, glow, plates, path, wide, under, suckers=11, steps=20, ridge=8, end=.2):
    """A chunky arm: pale underside, one zigzag row of glowing cups, plates down its back.
    under(t) is the way the cups look, t from 0 to 1."""
    last, rings, strip, spots = len(path) - 1, [], [], []
    steps -= 1
    for k, t in enumerate(np.linspace(0, last, steps)):
        p = curve(path, t)
        way = unit(curve(path, min(t + .05, last)) - curve(path, max(t - .05, 0)))
        ref = np.asarray(under(t / last), float)
        low = unit(ref - way * np.dot(ref, way)); side = np.cross(way, low)
        r = wide * (1 - (1 - end) * (t / last) ** 1.05) * (1.07 if k % 2 else .94)
        rings.append([p + (side * np.sin(a) + low * np.cos(a) * (.7 if np.cos(a) > 0 else 1.)) * r for a in (np.arange(7) + .5) * 2 * np.pi / 7])
        strip.append([p + (side * x + low * y) * r for x, y in ((-.72, .3), (-.5, .8), (.5, .8), (.72, .3), (0, .1))])
        spots.append((p, way, low, side, r))
    skin.skin(rings)
    pale.skin(strip)
    def spot(t):
        i = min(int(t), steps - 2); f = t - i
        p, way, low, side, r = [a * (1 - f) + b * f for a, b in zip(spots[i], spots[i + 1])]
        return p, unit(way), unit(low), unit(side), r
    # Cups: big near the body, closer together towards the tip
    for k in range(suckers):
        p, way, low, side, r = spot(2.2 + (steps - 4.2) * (k / suckers) ** .9)
        c = p + low * r * .78 + side * (.24 if k % 2 else -.24) * r
        loop = lambda h, q: [c + low * h * r + (way * np.cos(a) + side * np.sin(a)) * q * r for a in np.arange(6) * np.pi / 3]
        pale.skin([loop(-.1, .5), loop(.2, .44)])
        glow.skin([loop(.05, .31), loop(.3, .25)])
    for k in range(ridge):
        p, way, low, side, r = spot(1.0 + (steps - 4) * k / ridge)
        scale(plates, p - low * r * .8, -low, way, r * 1.75, r * 1.5, r * .32, .3)
    return spots


def ball(mesh, c, r, n=6):
    c = np.asarray(c, float)
    loop = lambda y, q: [c + v(np.cos(-k * 2 * np.pi / n) * q, y, np.sin(-k * 2 * np.pi / n) * q) * r for k in range(n)]
    mesh.loft([loop(-.92, .38), loop(-.38, .93), loop(.38, .93), loop(.92, .38)])


def build():
    parts = Parts()

    # BODY: a short thick stem with a skirt of web between the arms.
    body, web = parts("Body", CRIMSON), parts("BodyLow", WINE)
    body.loft([ring(.9, 1.0, 1.0, 1.0), ring(1.4, 1.9, 1.8, 1.9, lift=[.05, -.06, .06, -.05, .05]), ring(2.1, 1.95, 1.75, 1.9, lift=[-.06, .08, -.08, .08, -.06]), ring(2.8, 1.6, 1.4, 1.6), ring(3.3, 1.3, 1.1, 1.4)])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    # BELLY: cream hems between the front arms.
    belly, under = parts("Belly", CREAM), parts("BellyLow", BLUSH)
    for mesh, t, hem, span, n, cut, out in ((under, 1.5, 1.02, 44, 3, .2, .2), (belly, 1.9, 1.3, 52, 4, .24, .3), (under, 2.2, 1.68, 50, 3, .2, .34), (belly, 2.45, 1.98, 44, 3, .2, .36)):
        bib(mesh, trunk, v(0, 0, 0), t, hem, span, n, cut, out)
    for y, angles, mesh, l, w in ((2.0, (70, 100, 130, 160, 200, 230, 260, 290), web, 1.5, 1.25), (2.7, (84, 116, 148, 180, 212, 244, 276), body, 1.2, 1.1)):
        for a in angles:
            out = radial(a)
            scale(mesh, surface(trunk, v(0, y, 0), out), out, v(0, -1, 0) + out * .45, l, w, .28, .3)

    # ARMS. Two rise on each side, two lie on the sea floor.
    pivot = v(1.3, 2.4, .5)
    wing = [Mesh("WingR" + n, c, m, pivot=pivot) for n, c, m in (("", CRIMSON, "Stud"), ("Belly", CREAM, "Stud"), ("Glow", GLOW, "Neon"), ("Low", SCARLET, "Stud"))]
    high = [(.9, 2.3, .7), (2.5, 2.3, 1.5), (4.1, 3.2, 1.8), (5.2, 4.8, 1.4), (5.1, 6.6, .8), (4.0, 7.5, .3), (2.95, 6.9, .1), (3.05, 5.9, -.05), (3.75, 5.75, -.1)]
    middle = [(1.0, 2.0, .1), (2.7, 1.75, -.1), (4.5, 1.9, -.4), (6.1, 2.8, -.8), (6.9, 4.1, -1.1), (6.2, 5.1, -1.35), (5.2, 4.7, -1.5), (5.3, 3.9, -1.5), (5.8, 3.85, -1.5)]
    arm(*wing, high, 1.02, lambda t: v(-.55, -.1, -1) if t < .5 else v(-.2, -.3, -1), 12, 21, 6)
    arm(*wing, middle, .92, lambda t: v(-.1, .55, -1), 11, 19, 6)
    prize = Mesh("WingRClaw", PEARL, pivot=pivot)
    ball(prize, (3.95, 6.55, -.05), .66, 8)
    for m in wing + [prize]:
        parts.pair(m)
    pivot = v(1.1, 1.6, 0)
    foot = [Mesh("FootR" + n, c, m, pivot=pivot) for n, c, m in (("", CRIMSON, "Stud"), ("Belly", CREAM, "Stud"), ("Glow", GLOW, "Neon"), ("Low", SCARLET, "Stud"))]
    front = [(.7, 1.7, -.7), (1.25, 1.15, -2.2), (1.7, .72, -3.6), (2.7, .6, -4.8), (4.0, 1.0, -5.0), (4.5, 1.9, -4.5), (3.8, 2.5, -4.2), (3.1, 2.0, -4.2), (3.4, 1.55, -4.2)]
    rear = [(.9, 1.6, .8), (2.4, 1.0, 1.9), (4.0, .7, 3.1), (5.6, .65, 3.5), (6.7, 1.3, 2.9), (6.6, 2.3, 2.3), (5.7, 2.5, 2.0), (5.3, 1.9, 1.9)]
    curl = lambda t: v(0, -1, -.35) if t < .3 else v(-.2, .3, -1)
    arm(*foot, front, .95, curl, 10, 19, 6)
    arm(*foot, rear, .92, lambda t: v(0, -1, 0) if t < .35 else v(-.6, .4, -.6), 8, 18, 6)
    for m in foot:
        parts.pair(m)

    # HEAD: broad at the eyes, then a huge mantle that leans back.
    head = parts("Head", CRIMSON, on_head=True)
    head.loft([ring(2.35, 1.1, .95, 1.1, 0), ring(2.8, 1.75, 1.4, 1.5, 0, lift=[.05, -.06, .08, -.06, .05]), ring(3.6, 1.98, 1.55, 1.8, .1, lift=[-.06, .08, -.08, .1, -.06]),
               ring(4.5, 1.95, 1.45, 2.3, .2, lift=[.06, -.08, .1, -.08, .06]), ring(5.5, 2.32, 1.75, 2.7, .4, lift=[-.08, .08, -.08, .1, -.06]), ring(6.4, 2.2, 1.7, 2.5, .5, lift=[.06, -.06, .08, -.06, .05]),
               ring(7.1, 1.6, 1.2, 1.8, .6), ring(7.5, .8, .6, .9, .6)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    crest, dark, shine = parts("HeadTop", SCARLET, on_head=True), parts("HeadLow", WINE, on_head=True), parts("HeadGlow", GLOW, "Neon", on_head=True)
    for y, angles, mesh, l, w in ((3.3, (92, 122, 152, 180, 208, 238, 268), dark, 1.35, 1.15), (4.1, (80, 107, 136, 165, 195, 224, 253, 280), head, 1.35, 1.1), (4.9, (92, 121, 150, 180, 210, 239, 268), crest, 1.35, 1.15), (5.8, (80, 108, 136, 164, 196, 224, 252, 280), head, 1.35, 1.2), (6.6, (95, 125, 155, 180, 205, 235, 265), crest, 1.3, 1.15)):
        for a in angles:
            out = radial(a)
            scale(mesh, surface(skull, v(0, y, .4), out), out, v(0, -1, .1) + out * .15, l, w, .28, .3)
    # Rings of light down the back of the mantle
    for a, y, r in ((143, 5.2, .24), (180, 5.0, .3), (217, 5.2, .24), (162, 6.1, .22), (198, 6.1, .22), (112, 5.1, .2), (248, 5.1, .2), (30, 6.25, .2), (-30, 6.25, .2), (0, 5.95, .26)):
        out = radial(a)
        o = surface(skull, v(0, y, .4), out) + out * (.42 if 90 < a < 270 else .1)
        x = np.cross(v(0, 1, 0), out)
        hexagon = lambda q: [(np.sin(-k * np.pi / 3) * q, np.cos(k * np.pi / 3) * q) for k in range(6)]
        dark.plate((o, x, v(0, 1, 0), out), hexagon(r * 1.6), -.55, .04, .85)
        shine.plate((o, x, v(0, 1, 0), out), hexagon(r), -.1, .1, .8)

    # FACE
    eyes(parts, head, (1.08, 4.38, -1.5), 24, 1.62, rim=GOLD, iris=(20, 120, 190), light=(96, 246, 255))
    for s in (-1, 1):
        dark.horn([v(.14 * s, 4.72, -1.8), v(.85 * s, 5.22, -1.95), v(1.75 * s, 5.45, -1.55), v(2.75 * s, 6.05, -.7)], [.32, .56, .56, 0], .4, v(.3 * s, .6, -1))
        # Short feelers frame the jaw like a king's whiskers.
        for x, z, l, w in ((1.62, -.75, 1.0, .34), (1.98, -.05, 1.15, .36)):
            tube(crest, [v(x * s * .8, 3.2, z + .1), v(x * s, 2.75, z - .15), v((x + .28) * s, 2.3, z - .45), v((x + .72) * s, 2.3, z - .7), v((x + .8) * s, 2.68, z - .8)], [w, w * .9, w * .75, w * .55, w * .25], BARREL, up=v(0, .2, -1))
    # MOUTH: a royal scowl with two gold tusks.
    mouth, gold = parts("Mouth", WINE, on_head=True), parts("Crown", GOLD, on_head=True)
    pts = [hit(skull, v(x, 3.02 - .26 * (x / .8) ** 2, -6), v(0, 0, 1)) + v(0, 0, -.03) for x in np.linspace(-.8, .8, 9)]
    mouth.horn(pts, [.08, .16, .2, .22, .22, .22, .2, .16, 0], .16, v(0, 0, -1))
    for s in (-1, 1):
        o = hit(skull, v(.56 * s, 2.84, -6), v(0, 0, 1))
        gold.horn([o + v(0, -.05, .1), o + v(.06 * s, .2, -.2), o + v(.02 * s, .52, -.18)], [.32, .28, 0], .2, v(0, 0, -1))

    # CROWN: a gold band with tall points, coral between them, a pearl on every one.
    pearl, reef, tips_ = parts("Pearls", PEARL, on_head=True), parts("Coral", REEF, on_head=True), parts("CoralTip", REEF_TIP, on_head=True)
    C, UP = v(0, 7.05, .35), unit(v(0, 1, .12))
    FRONT = unit(np.cross(v(1, 0, 0), UP)); FRONT = FRONT if FRONT[2] < 0 else -FRONT
    def round_(deg, r, h):
        a = np.radians(deg)
        return C + (v(1, 0, 0) * np.sin(a) * 1.0 + FRONT * np.cos(a) * .98) * r + UP * h
    points, n = 9, 27
    def band(r, h, point=0.):
        out = []
        for k in range(n):
            q = k / n * points
            peak = 1 - abs((q + .5) % 1 - .5) * 2
            out.append(round_(-k * 360 / n, r, h + point * peak ** 1.4))
        return out
    gold.loft([band(1.4, -.32), band(1.72, -.3), band(1.68, -.05), band(1.78, .02), band(1.76, .2), band(1.9, .34, 1.05), band(1.76, .34, 1.02), band(1.42, .0)])
    for k in range(points):
        a = k * 360 / points
        big = k == 0
        ball(pearl, round_(a, 1.88, 1.5 if not big else 1.6), .24 if not big else .36, 8 if big else 5)
        ball(pearl, round_(a + 180 / points, 1.76, .1), .19, 5)
        # Coral rises behind the gaps
        d = unit(round_(a + 180 / points, 1, 0) - C)
        side = np.cross(UP, d)
        o = C + d * 1.12 + UP * .1
        tall = (1.7, 1.4, 1.55)[k % 3]
        coral(reef, tips_, [o, o + UP * tall * .5 + side * .06, o + UP * tall * .82 + d * .1 - side * .08], .24, 1.05)
        s = 1 if k % 2 else -1
        m = o + UP * tall * .36
        coral(reef, tips_, [m, m + unit(UP + side * s * .8 + d * .15) * tall * .42], .17, 1.05)
    # The great jewel in front
    j = round_(0, 1.8, .3)
    out = unit(FRONT)
    shine.plate((j + out * .04, -np.cross(UP, out) * -1, UP, out), [(0, .4), (-.27, .12), (-.2, -.24), (0, -.38), (.2, -.24), (.27, .12)], -.15, .16, .7)
    for m in parts:
        m.tris = [t * FIT for t in m.tris]
        m.pivot = None if m.pivot is None else m.pivot * FIT
    return drop(parts)
