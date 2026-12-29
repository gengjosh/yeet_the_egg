"""Turbo Turtle: a hot-rod shell with twin jet engines, a spoiler and racing goggles.   python tools/models/pet_kit.py turbo_turtle"""
import numpy as np

from pet_clover_fox import unit
from pet_kit import Parts, drop, eyes, hit, radial, ring
from pet_magma_dragon import scale, tube
from sculpt import Mesh, v

NAME = "Turbo Turtle"
SKIN, LIGHT, SHADE = (94, 216, 160), (164, 244, 190), (40, 156, 128)
NAVY, BLUE, SKY = (26, 44, 128), (40, 96, 214), (92, 172, 255)
GOLD, GOLD_LOW, CREAM = (255, 214, 70), (244, 158, 34), (240, 250, 206)
STEEL, STEEL_LOW, RACE = (142, 152, 184), (62, 66, 98), (255, 112, 28)
FLAME, CORE, DARK = (255, 122, 20), (255, 236, 96), (30, 28, 58)
UP, X, Z = v(0, 1, 0), v(1, 0, 0), v(0, 0, 1)
C = v(0, 2.15, .6)  # the middle of the shell


def octo(c, right, high, w, h=None, wave=.05, turn=np.pi / 8):
    """An uneven eight-sided loop."""
    h = w if h is None else h
    return [c + (right * np.cos(a) * w + high * np.sin(a) * h) * (1 + (wave if i % 2 else -wave)) for i, a in enumerate(turn + np.arange(8) * np.pi / 4)]


def build():
    parts = Parts()

    # SHELL: a dark dome under raised, stepped scutes.
    body, plates, tops = parts("Body", NAVY), parts("Scutes", BLUE), parts("ScutesTop", SKY)
    body.loft([ring(1.5, 1.5, 1.4, 1.5, .6), ring(1.95, 2.1, 1.85, 2.0, .6), ring(2.6, 2.05, 1.8, 1.95, .6, lift=[.05, -.05, .08, -.06, .05]),
               ring(3.6, 1.8, 1.55, 1.72, .65, lift=[-.05, .08, -.08, .08, -.05]), ring(4.35, 1.2, 1.0, 1.15, .7), ring(4.66, .55, .45, .55, .72)])
    dome = [Mesh("", 0)]
    dome[0].tris = list(body.tris)
    glow = parts("Flame", FLAME, "Neon")
    def frame(turn, rise):
        e = np.radians(rise)
        out = radial(turn) * np.cos(e) + UP * np.sin(e)
        p = hit(dome, C + out * 6, -out)
        n = unit((p - C) / v(2.05, 2.5, 1.9) ** 2)
        right = unit(np.cross(n, UP + Z * .01)); return p, right, unit(np.cross(right, n)), n
    hexa = [(-.95, .08), (-.5, .9), (.46, .94), (1., -.04), (.52, -.92), (-.44, -.88)]
    def scute(turn, rise, w, h, high):
        f = frame(turn, rise)
        plates.plate(f, [(x * w, y * h) for x, y in hexa], -.4, high, .8)
        tops.plate(f, [(x * w * .6, y * h * .6) for x, y in hexa], high - .1, high + .1, .8)
        return f
    for turn in (22, 67, 112, 248, 293, 338):
        scute(turn, 15, .86, .64, .08)
    for turn in (30, 90, 150, 210, 270, 330):
        scute(turn, 50, .9, .86, .16)
    scute(0, 88, .84, .8, .14)

    # RIM: gold blades all round, darker ones between them.
    rim, rimlow = parts("Rim", GOLD), parts("RimLow", GOLD_LOW)
    for k in range(11):
        a = 360 / 11 * (k + .5); d = radial(a)
        p = hit(dome, C + d * 6 - UP * .1, -d)
        scale(rim, p + UP * .06, d * .55 + UP, d - UP * .22, 1.0, 1.24, .28, .1, sink=.0, blunt=.96, point=.96)
        if k == 0:
            continue  # hidden under the chin
        d = radial(360 / 11 * k); p = hit(dome, C + d * 6 - UP * .2, -d)
        scale(rimlow, p, d * .5 + UP, d - UP * .5, .95, 1.0, .22, .1, sink=.05, blunt=.9)

    # PLASTRON and the chest shields under the neck.
    belly = parts("Belly", CREAM)
    belly.loft([ring(.95, 1.0, 1.0, 1.2, .5), ring(1.2, 1.5, 1.45, 1.6, .5, lift=[.04, -.04, .04, -.04, .04]), ring(1.72, 1.6, 1.55, 1.6, .5)])
    for x, y, w in ((-.5, 1.35, .95), (.5, 1.35, .95), (0, 1.62, 1.15)):
        scale(belly, v(x, y + .3, -.72 - (.12 if x == 0 else 0)), v(x * .5, .1, -1), v(0, -1, -.1), .85, w, .24, .22, blunt=.9, point=.6)

    # TURBINES: ribbed steel, gold lips, real flames.
    steel, dark, lip = parts("Engine", STEEL), parts("EngineLow", STEEL_LOW), rim
    core = parts("FlameCore", CORE, "Neon")
    for s in (-1, 1):
        a = v(1.12 * s, 2.72, 1.5); d = unit(v(.16 * s, .12, 1)); r = unit(np.cross(UP, d)); h = np.cross(d, r)
        at = lambda t, w, wave=.04: octo(a + d * t * .8, r, h, w * 1.08, None, wave)
        steel.skin([at(0, .5), at(.3, .78), at(1.1, .84), at(1.45, .7)])
        dark.skin([at(1.3, .6), at(1.46, .92), at(1.72, .7)])
        steel.skin([at(1.6, .68), at(2.2, .86), at(2.24, .68), at(1.9, .5)])
        lip.skin([at(2.05, .78), at(2.1, 1.0, .06), at(2.3, .98, .06), at(2.32, .7), at(2.1, .62)])
        for k in range(4):  # cooling fins
            g = np.pi / 4 + k * np.pi / 2; o = r * np.cos(g) + h * np.sin(g)
            dark.horn([a + d * .2 + o * .7, a + d * .62 + o * 1.08, a + d * 1.05 + o * .86], [.2, .3, .16], .2, np.cross(o, d))
        glow.skin([at(1.92, .48), at(2.35, .62, .1), [p + d * (.0 if i % 2 else .5) for i, p in enumerate(at(2.7, .5, .12))], at(2.75, .3), at(2.5, .24)])
        tip = a + d * 3.05 + UP * .06
        core.skin([at(1.96, .34), at(2.6, .4, .12), [tip] * 8])
        for k in range(2):
            g = .9 + k * 3; o = r * np.cos(g) + h * np.sin(g)
            glow.horn([a + d * 1.8 + o * .42, a + d * 2.1 + o * .6, a + d * (2.5 + .12 * k) + o * .5], [.4, .46, 0], .18, o)

    # SPOILER on two swept struts.
    race = parts("Spoiler", RACE)
    for s in (-1, 1):
        dark.horn([v(.72 * s, 3.4, 1.35), v(.9 * s, 4.3, 1.75), v(1.06 * s, 5.2, 2.05)], [.7, .54, .56], .24, v(1, 0, 0))
        def fin(x, k):
            return [v(x, 5.14 + y * k, 2.1 + z * k) for z, y in ((-.62, -.2), (-.3, .34), (.5, .62), (.72, .2), (.35, -.36))]
        rim.skin([fin(2.3 * s, 1.0), fin(2.46 * s, 1.24), fin(2.62 * s, .92)])
    def wing(x, k, up=0.):
        return [v(x, 5.14 + up + y * k, 2.1 + z * k) for z, y in ((-.66, -.14), (-.2, .24), (.5, .5), (.7, .3), (.1, -.16))]
    race.skin([wing(-2.4, .9, .14), wing(-1.1, .96, .04), wing(0, 1.08), wing(1.1, .96, .04), wing(2.4, .9, .14)])

    # Everything on the shell is raked nose down, like a dragster.
    c, s = np.cos(.11), np.sin(.11)
    rake = np.array([[1, 0, 0], [0, c, s], [0, -s, c]])
    for m in parts:
        m.tris = [(t - C) @ rake.T + C for t in m.tris]

    # LEGS: thick columns with a scale on the shin and three blunt claws.
    def leg(name, top, knee, foot, wide):
        top, knee, foot = v(*top), v(*knee), v(*foot)
        skin, low, claw = Mesh(name, SKIN, pivot=top), Mesh(name + "Low", SHADE, pivot=top), Mesh(name + "Claw", CREAM, pivot=top)
        tube(skin, [top + UP * .15 - X * .3, top * .5 + knee * .5, knee, knee * .3 + foot * .7 + UP * .1], [wide * .85, wide * 1.05, wide * 1.1, wide * .86], up=v(0, 0, -1), shape=[(.4, 1.), (.95, .5), (1., -.4), (.42, -.95), (-.4, -1.), (-.95, -.5), (-1., .42), (-.42, .95)])
        low.loft([octo(v(foot[0], 0, foot[2]), X, -Z, wide * 1.12, wide * 1.2), octo(v(foot[0], .3, foot[2]), X, -Z, wide * 1.16, wide * 1.24), octo(v(foot[0], .56, foot[2] + .04), X, -Z, wide * .92, wide * .94)])
        out = unit(v(.55, .25, -1))
        for y, w in ((.9, 1.3),):
            q = hit([skin], foot * v(1, 0, 1) + UP * (y + .12) + out * 4, -out)
            if q is not None:
                scale(low, q, out, v(0, -1, 0), .72, wide * w, .2, .26, blunt=.8, point=.7)
        for turn in (-30, 8, 46):
            d = radial(turn); r = v(-d[2], 0, d[0]); q = v(foot[0], 0, foot[2]) + d * wide * .95
            slab = lambda p, k, high: [p - r * k, p + r * k, p + r * k * .7 + UP * high, p - r * k * .7 + UP * high]
            claw.skin([slab(q - d * .12, .17, .3), slab(q + d * .2, .16, .26), slab(q + d * .42, .07, .08)])
        for m in (skin, low, claw):
            parts.pair(m)
    leg("LegFR", (1.3, 1.6, -.55), (1.72, 1.15, -.95), (1.75, .2, -1.1), .56)
    leg("LegBR", (1.3, 1.65, 1.6), (1.75, 1.2, 1.85), (1.8, .2, 1.8), .58)

    # TAIL: a scaly point between the engines.
    pivot = v(0, 1.75, 2.1)
    tail = tl = parts("Tail", SKIN, pivot=pivot)
    tube(tail, [(0, 1.8, 1.7), (0, 1.65, 2.5), (0, 1.5, 3.1), (.1, 1.85, 3.75)], [.5, .44, .28, 0])
    for z, y, l in ((2.35, 1.98, .7), (2.8, 1.8, .6)):
        scale(tl, v(0, y, z), v(0, 1, .2), v(0, -.1, 1), l, .56, .18, .34)

    # NECK and HEAD.
    neck = parts("Neck", SHADE)
    tube(neck, [(0, 2.0, -.4), (0, 2.1, -1.2), (0, 2.45, -2.0)], [(1.0, .8), (.92, .76), (.8, .7)])
    first = len(parts)
    head = parts("Head", SKIN, on_head=True)
    c = -2.35
    head.loft([ring(2.02, .8, .7, .7, c), ring(2.34, 1.4, 1.14, 1.0, c, lift=[-.04, -.1, .12, -.04, -.1]),
               ring(2.95, 1.72, 1.28, 1.2, c, lift=[.02, -.12, .1, -.12, .1]), ring(3.6, 1.52, 1.24, 1.2, c, lift=[.05, .1, -.1, .12, -.1]),
               ring(4.1, 1.02, .84, .95, c), ring(4.28, .5, .42, .5, c)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    # Beak: a hooked upper wedge over a short jaw.
    beak = parts("Beak", LIGHT, on_head=True)
    jaw = lids = parts("Lids", SHADE, on_head=True)
    def snout(z, w, a, m, b):
        return [v(-w, m, z), v(-w * .5, a, z), v(w * .5, a, z), v(w, m, z), v(w * .45, b, z), v(-w * .45, b, z)]
    beak.skin([snout(c - .95, 1.0, 3.08, 2.78, 2.4), snout(c - 1.45, .76, 2.98, 2.66, 2.38), snout(c - 1.75, .36, 2.8, 2.52, 2.34), [v(0, 2.32, c - 1.86)] * 6])
    jaw.skin([snout(c - .9, .86, 2.7, 2.58, 2.1), snout(c - 1.35, .66, 2.6, 2.48, 2.16), snout(c - 1.56, .28, 2.44, 2.36, 2.24)])
    for s in (-1, 1):
        lids.plate((v(.2 * s, 2.86, c - 1.6), X, unit(v(0, 1, .5)), unit(v(.2 * s, .5, -1))), [(-.07, -.04), (.06, -.05), (.08, .04), (-.05, .06)], -.1, .04, .8)
        # Cheek and nape scales, dark over light.
        for a, y, l, w, m in ((86, 3.1, .9, .74, lids), (92, 2.62, .85, .74, beak), (116, 3.45, 1.0, .84, lids), (124, 2.8, .95, .86, beak), (156, 3.2, 1.05, .9, lids)):
            d = radial(a * s); p = hit(skull, v(0, y, c) + d * 5, -d)
            scale(m, p, d, radial((a + 80) * s) - UP * .5, l, w, .24, .3)
    p = hit(skull, v(0, 2.7, 5), -Z); scale(beak, p, Z, -UP, .8, .9, .22, .3)

    eyes(parts, skull, (.8, 3.08, c - 1.12), 24, 1.06, rim=LIGHT, iris=(222, 74, 16), light=(255, 196, 40))
    for s in (-1, 1):  # determined brows
        n = radial(24 * s); r = radial(24 * s + 90) * s; o = v(.8 * s, 3.08, c - 1.12)
        q = [o + r * x + UP * y + n * z for x, y, z in ((-.6, .56, .12), (-.1, .74, .3), (.68, .66, .1))]
        lids.horn([q[0] - n * .2, q[0] + n * .12, q[1], q[2], q[2] + r * .3 - n * .3 + UP * .1], [.2, .3, .34, .3, .12], .2, n + UP * .4)

    # GOGGLES pushed up on the forehead.
    strap, frame_m, lens = parts("Strap", RACE, on_head=True), parts("Goggles", STEEL_LOW, on_head=True), parts("Lens", CORE, "Neon", on_head=True)
    band = lambda k, y: ring(y, 1.34 * k, 1.1 * k, 1.14 * k, c, tilt=-.14, lift=[.05, .03, -.02, .03, -.05])
    strap.loft([band(1.0, 3.7), band(1.12, 3.82), band(1.0, 4.14)])
    for s in (-1, 1):
        n = unit(v(.3 * s, .62, -1)); r = unit(np.cross(n, UP)); r = r if r[0] > 0 else -r; h = np.cross(r, n); h = h if h[1] > 0 else -h
        f = (v(.52 * s, 4.1, c - .92), r, h, n)
        o8 = [(-.5, -.22), (-.5, .2), (-.24, .42), (.22, .42), (.5, .22), (.5, -.2), (.26, -.4), (-.22, -.4)]
        frame_m.plate(f, o8, -.4, .2, .84)
        lens.plate(f, [(x * .7, y * .7) for x, y in o8], .1, .27, .84)
    frame_m.horn([v(-.3, 4.14, c - 1.06), v(0, 4.18, c - 1.12), v(.3, 4.14, c - 1.06)], [.24, .24, .24], .12, v(0, .5, -1))
    for m in parts[first:]:  # a big head on a short neck
        m.tris = [(t - v(0, 2.3, -1.5)) * 1.17 + v(0, 2.58, -.8) for t in m.tris]
    return drop(parts)
