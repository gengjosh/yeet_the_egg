"""Cinderplate Scorpion: cracked shell plates afloat on lava.   python tools/models/pet_kit.py cinderplate_scorpion"""
import numpy as np

from pet_clover_fox import curve
from pet_elderleaf_beetle import DOWN, UP, bent, fit, panel, rim, vein
from pet_kit import Parts, drop, eyes, hit, radial, ring
from pet_magma_dragon import scale, tube, unit
from pet_stormfeather_phoenix import crystal
from sculpt import Mesh, v

NAME = "Cinderplate Scorpion"
GIANT = True
WINE, RED, SCARLET, CORAL = (98, 20, 42), (168, 30, 44), (222, 58, 44), (255, 118, 66)
COAL, SAND = (38, 20, 32), (255, 206, 130)
LAVA = (255, 162, 24)
SHELL = [(.34, 1.), (.84, .6), (1., -.02), (.8, -.66), (.34, -1.), (-.34, -1.), (-.8, -.66), (-1., -.02), (-.84, .6), (-.34, 1.)]


def cracks(mesh, at, start, lines, width=.13, high=.17):
    """Lava lines that fork out of one point of a plate."""
    for line in lines:
        pts = [start] + line
        vein(mesh, at, pts, [width * (1 - .8 * k / (len(pts) - 1)) for k in range(len(pts))], high)


def build():
    parts = Parts()

    # BODY: a molten core that shows between the plates.
    core = parts("Core", LAVA, "Neon")
    spine = [(-1.7, 2.3, .9, .8), (-1.1, 2.35, 1.45, 1.05), (-.1, 2.3, 1.75, 1.12), (.9, 2.25, 1.6, 1.05), (1.8, 2.3, 1.15, .85), (2.5, 2.45, .7, .6)]
    core.skin([[v(x * w, y + o * h, z) for x, o in SHELL] for z, y, w, h in spine])
    hull = Mesh("", 0); hull.tris = list(core.tris); hull = [hull]
    get = lambda z, i: float(np.interp(z, [s[0] for s in spine], [s[i] for s in spine]))
    plates, coal, fire = parts("Body", RED), parts("Trim", COAL), core
    bright, low = parts("Plates", SCARLET), parts("BodyLow", WINE)
    # Five bands over the back, hind edge raised over the next one, each split by lava.
    for k, (z, half, length) in enumerate(((1.62, 1.35, 1.05), (.95, 1.8, 1.15), (.2, 2.1, 1.25), (-.55, 2.05, 1.25), (-1.3, 1.7, 1.2))):
        def at(x, y, lift=0., z=z, k=k):
            a = x / 1.55
            deep, h, w = get(z + y, 1), get(z + y, 3), get(z + y, 2)
            n = unit(v(np.sin(a) / w, np.cos(a) / h, 0))
            return v(np.sin(a) * w, deep + np.cos(a) * h, z + y) + n * (.1 + .26 * y / length + lift)
        for s in (-1, 1):
            # A middle shield with a gap of light to the pair beside it.
            side = [(s * x, y) for x, y in ((.62, .02), (half, .1), (half + .18, length * .55), (half * .72, length * .86), (.62, length * .92))]
            panel(plates if k % 2 else low, at, side, -.12, .12, (1., .5), bump=.07); rim(coal, at, side, .17, .2)
            cracks(fire, at, (s * half * .95, length * .3), [[(s * half * .75, length * .42), (s * half * .7, length * .66)], [(s * half * .7, length * .2), (s * .8, length * .3)]])
        mid = [(-.5, 0), (.5, 0), (.56, length * .6), (0, length * 1.2), (-.56, length * .6)]
        panel(bright, at, mid, -.12, .16, (1., .5), bump=.09); rim(coal, at, mid, .17, .25)
        cracks(fire, at, (0, length * .95), [[(.12, length * .62), (-.1, length * .4), (.05, length * .12)], [(-.18, length * .7), (-.3, length * .5)]], .15, .24)
        # Spines along the edge of the shell.
        for s in (-1, 1):
            e, o = at(s * (half + .05), length * .5), unit(at(s * half, length * .5, 1) - at(s * half, length * .5) + v(0, .2, .5))
            coal.horn([e - o * .15, e + o * .4, e + o * .95 + UP * .2], [.42, .4, 0], .24, UP)
    # BELLY: pale plates under and in front.
    belly = parts("Belly", SAND)
    for z in (1.4, .6, -.2, -1.0):
        for x in (-.62, .62, 0):
            q = hit(hull, v(x, -4, z), UP)
            scale(belly, q, v(x * .4, -1, 0), v(0, 0, 1), 1.0, .9, .2, .1, blunt=.9, point=.7)

    # HEAD: a low wide wedge, crowned with coal horns.
    hz = -2.0
    head = parts("Head", SCARLET, on_head=True)
    head.loft([ring(1.35, .7, .65, .7, hz), ring(1.65, 1.3, 1.05, 1.0, hz, lift=[-.05, -.1, .1, -.04, -.1]),
               ring(2.3, 1.68, 1.22, 1.15, hz, lift=[.02, -.14, .08, -.12, .1]), ring(2.95, 1.5, 1.2, 1.15, hz, lift=[.06, .1, -.1, .12, -.1]),
               ring(3.42, 1.0, .86, .95, hz), ring(3.6, .5, .4, .5, hz)])
    skull = Mesh("", 0); skull.tris = list(head.tris); skull = [skull]
    eyes(parts, skull, (.8, 2.42, -3.05), 24, 1.14, rim=CORAL, iris=(255, 150, 10), light=(255, 236, 110))
    dark, glow, light = parts("HeadTrim", COAL, on_head=True), parts("HeadGlow", LAVA, "Neon", on_head=True), parts("Jaws", CORAL, on_head=True)
    for s in (-1, 1):
        tube(dark, [v(.14 * s, 2.95, -3.28), v(.7 * s, 3.1, -3.34), v(1.3 * s, 3.32, -2.95), v(2.1 * s, 3.75, -2.3)], [(.18, .15), (.26, .2), (.24, .19), 0])
        # Little pincers under the face, like a moustache.
        tube(light, [v(.3 * s, 1.75, -2.8), v(.42 * s, 1.6, -3.3), v(.36 * s, 1.42, -3.62)], [.26, .32, .22])
        for d in (-1, 1):
            dark.horn([v(.36 * s, 1.44, -3.55), v((.36 + .17 * d) * s, 1.26, -3.8), v((.36 + .05 * d) * s, .98, -3.86)], [.2, .2, 0], .13, v(0, .3, -1))
        # Two small extra eyes above the big ones: it is a scorpion after all.
        for x, y, r in ((.24, 3.22, .13), (.56, 3.4, .1)):
            q = hit(skull, v(x * s, y, -9), v(0, 0, 1)); o = unit(v(x * s * .5, .6, -1))
            X = unit(np.cross(o, UP)); Y = np.cross(X, o)
            dark.plate((q, X, Y, o), [(np.cos(t) * r * 1.6, np.sin(t) * r * 1.6) for t in np.arange(6) * np.pi / 3], -.1, .08, .85)
            glow.plate((q, X, Y, o), [(np.cos(t) * r, np.sin(t) * r) for t in np.arange(6) * np.pi / 3], -.05, .16, .7)
        # Cheek plates.
        for y, l, dy in ((2.15, 1.15, .15), (1.75, 1.0, -.2), (2.65, 1.0, .5)):
            d = radial(80 * s); q = hit(skull, v(0, y, hz) + d * 6, -d)
            scale(head, q, d, v(.5 * s, dy, 1), l, .62, .2, .4, glow=glow, blunt=.7, point=.6)
        # Crown horns.
        for (x, y, z), (ex, ey, ez), w in (((.42, 3.35, -2.2), (.7, 5.0, -1.7), .5), ((.95, 3.1, -2.0), (1.75, 4.45, -1.35), .46)):
            a, b = v(x * s, y, z), v(ex * s, ey, ez)
            m = a * .5 + b * .5 + v(.18 * s, .05, .12)
            tube(dark, [a - (b - a) * .12, m, b * .75 + m * .25, b], [w * .55, w * .46, w * .3, 0], twist=.2)
            crystal(glow, b * .85 + m * .15, b + (b - m) * .28, w * .62)
    dark.horn([v(-.5, 1.98, -3.08), v(0, 1.9, -3.32), v(.5, 1.98, -3.08)], [.06, .15, .06], .1, v(0, 0, -1))

    # The eye sockets share the jaws' colour: one draw call less.
    socket = next(m for m in parts if m.name == "EyeRim")
    light.tris += socket.tris
    parts.remove(socket)

    # CLAWS: raised sickles as big as the body (they lift with the ear joint).
    pivot = v(1.3, 2.2, -1.2)
    arm, edge, hot = (Mesh("EarR" + e, c, m, pivot=pivot) for e, c, m in (("", SCARLET, "Stud"), ("Claw", COAL, "Stud"), ("Glow", LAVA, "Neon")))
    shell = inner = arm
    elbow, wrist = v(3.1, 1.75, -1.5), v(3.45, 2.7, -2.5)
    tube(hot, [v(1.1, 2.2, -1.1), elbow, wrist], [.34, .36, .34])
    tube(inner, [v(1.2, 2.2, -1.1), v(1.75, 2.15, -1.2), v(2.7, 1.85, -1.42), v(2.95, 1.78, -1.48)], [.42, .62, .58, .4])
    tube(inner, [elbow - v(.02, .1, -.1), elbow * .7 + wrist * .3, elbow * .2 + wrist * .8, wrist], [.44, .62, .52, .36], up=v(1, 0, 0))
    for p, o, f in ((v(2.1, 2.55, -1.3), v(0, 1, -.3), v(1, -.1, 0)), (elbow + v(.35, .2, -.1), v(1, .3, -.2), v(.1, 1, -.6))):
        scale(arm, p, o, f, 1.15, .95, .24, .24, glow=hot)
    Y = unit(v(.16, 1, -.3)); N = unit(v(-.1, -.3, -1)); N = unit(N - Y * np.dot(N, Y)); X = np.cross(Y, N); X = X if X[0] > 0 else -X
    K = 1.12
    P = lambda x, y, z=0.: wrist + (X * x + Y * y + N * z) * K
    fist = [(.32, 1.), (.88, .5), (1., -.3), (.5, -1.), (-.5, -1.), (-1., -.3), (-.88, .5), (-.32, 1.)]
    tube(arm, [P(0, -.15), P(0, .15), P(.05, .75), P(.05, 1.45), P(0, 1.95)], [(.36, .34), (.85, .56), (1.3, .74), (1.22, .68), (.8, .5)], fist, up=N)
    hand = Mesh("", 0); hand.tris = list(arm.tris); hand = [hand]
    for d in (-1, 1):  # a bordered, cracked shield on each face of the hand
        f = lambda x, y, lift=0., d=d: P(x, y, d * (.62 - .28 * x * x - .1 * (y - 1.) ** 2)) + N * d * lift
        o = [(-.42, .2), (.42, .2), (.92, .8), (.95, 1.35), (.4, 1.85), (-.4, 1.85), (-.95, 1.35), (-.92, .8)]
        panel(shell, f, o, -.35, .1, (1., .5), bump=.08); rim(edge, f, o, .2, .22)
        cracks(hot, f, (.1, .95), [[(.3, 1.2), (.25, 1.45), (.45, 1.65)], [(-.2, 1.15), (-.5, 1.1), (-.7, 1.3)], [(-.05, .65), (.2, .45)], [(.45, .85), (.72, 1.0)]], .15, .22)
    # Fingers: a long outer hook, a shorter thumb, teeth of lava between them.
    long = [P(.6, 1.35), P(1.08, 2.15), P(1.1, 3.0), P(.62, 3.8), P(-.15, 4.3)]
    thumb = [P(-.62, 1.3), P(-1.0, 1.95), P(-.98, 2.65), P(-.62, 3.25)]
    for path, w, n in ((long, (1.0, .98, .86, .62, 0), 9), (thumb, (.8, .8, .62, 0), 7)):
        ts = np.linspace(0, len(path) - 1, n)
        size = np.interp(ts, range(len(w)), w)
        pts = [curve(path, t) for t in ts]
        cut = n // 2 + 1
        tube(arm, pts[:cut], [(x * .56, x * .5) for x in size[:cut]], fist, up=N)
        tube(edge, pts[cut - 2:], [(x * .6, x * .54) if x else 0 for x in size[cut - 2:]], fist, up=N)
        for k in range(1, n - 2):
            to = P(.05, 2.5) - pts[k]; way = unit(to - unit(pts[k + 1] - pts[k - 1]) * np.dot(to, unit(pts[k + 1] - pts[k - 1])))
            hot.horn([pts[k] + way * size[k] * .3, pts[k] + way * size[k] * .62, pts[k] + way * (size[k] * .62 + .34) + Y * .08], [.34, .32, 0], .2, N)
        for k in range(1, cut):  # keeled plates on the outside of the finger
            way = unit(pts[k] - P(.05, 2.4))
            scale(shell, pts[k] + way * size[k] * .42, way, pts[k + 1] - pts[k - 1], .9 * size[k] + .1, .66 * size[k] + .1, .2, .3)
    for m in (arm, edge, hot):
        parts.pair(m)

    # LEGS: two in each corner, stepping on coal points.
    for name, z0, legs in (("LegFR", -.4, ((-.55, 66), (.2, 84))), ("LegBR", 1.1, ((.95, 104), (1.6, 128)))):
        pivot = v(1.5, 2.0, z0)
        thigh, shin, joint = (Mesh(name + e, c, m, pivot=pivot) for e, c, m in (("", RED, "Stud"), ("Claw", COAL, "Stud"), ("Glow", LAVA, "Neon")))
        for z, a in legs:
            d = radial(a); hip = v(1.35, 2.0, z)
            knee, foot = hip + d * 1.75 + UP * .95, hip + d * 2.55 - UP * 1.55
            tube(thigh, [hip, hip + d * .75 + UP * .5, knee], [.42, .5, .34], up=radial(a + 90))
            tube(joint, [knee - d * .12 - UP * .05, knee + d * .12 + UP * .04, knee + d * .3 - UP * .12], [.3, .34, .26], up=radial(a + 90))
            tube(shin, [knee + d * .16, knee + d * .45 - UP * .55, foot + UP * .8, foot - UP * .45], [.32, .4, .26, 0], up=radial(a + 90))
            scale(thigh, hip + d * .8 + UP * .92, UP, d + UP * .5, 1.0, .66, .2, .25, glow=joint)
            shin.horn([knee, knee + d * .25 + UP * .3, knee + d * .6 + UP * .78], [.4, .4, 0], .24, UP)
        for m in (thigh, shin, joint):
            parts.pair(m)

    # TAIL: armoured beads on a rope of lava, arched right over the head.
    pivot = v(0, 2.4, 2.0)
    tail, shield, black, hot = (parts("Tail" + e, c, m, pivot=pivot) for e, c, m in (("", RED, "Stud"), ("Mid", SCARLET, "Stud"), ("Claw", COAL, "Stud"), ("Glow", LAVA, "Neon")))
    path = [v(0, 2.4, 1.9), v(0, 2.75, 3.1), v(0, 4.0, 4.0), v(0, 5.7, 4.05), v(0, 7.15, 3.1), v(0, 7.75, 1.55), v(0, 7.45, .1)]
    ts = np.linspace(0, 6, 14)
    tube(hot, [curve(path, t) for t in ts], [.5 - .018 * k for k in range(14)], SHELL)
    n = 7
    for k in range(n):
        t0, t1 = 6 * (k + .08) / n, 6 * (k + .94) / n
        a, b = curve(path, t0), curve(path, t1); m = curve(path, (t0 + t1) / 2)
        way = unit(b - a); out = unit(np.cross(way, v(1, 0, 0))); out = out if np.dot(out, m - v(0, 4.4, 1.2)) > 0 else -out
        w = 1.0 - .055 * k
        tube(tail, [a, a + way * .16, m, b - way * .16, b], [(w * .62, w * .58), (w * .86, w * .8), (w * .96, w * .88), (w * .84, w * .78), (w * .58, w * .54)], SHELL, up=out)
        # A bordered shield on the back of every bead, with a spine and a crack.
        f = lambda x, y, lift=0., m=m, way=way, out=out, w=w: m + v(1, 0, 0) * x + way * (y + .1 * lift) + out * (w * .95 - .42 * x * x / w + .1 * y + lift)
        l = np.linalg.norm(b - a)
        o = [(-.5 * w, -l * .46), (.5 * w, -l * .46), (.82 * w, -.05), (.46 * w, l * .4), (0, l * .6), (-.46 * w, l * .4), (-.82 * w, -.05)]
        panel(shield, f, o, -.3, .1, (1., .5), bump=.06); rim(black, f, o, .17, .2)
        for s in (-1, 1):
            cracks(hot, f, (.2 * s * w, -l * .3), [[(.34 * s * w, -.05), (.2 * s * w, .12), (.32 * s * w, l * .28)]], .12, .2)
            q = m + v(s, 0, 0) * w * .8
            black.horn([q, q + v(s * .35, 0, 0) + way * .1, q + v(s * .8, 0, 0) + way * .4 + out * .1], [.4 * w, .38 * w, 0], .24 * w, out)
        black.horn([f(0, -l * .25, -.1), f(0, .05, .35), f(0, l * .5, .85 - .04 * k)], [.4 * w, .42 * w, 0], .2, v(1, 0, 0))
    # THE STING: a caged bulb of light and a long hooked needle.
    end = curve(path, 6)
    bulb = end + v(0, -.35, -.75)
    crystal(hot, end + v(0, .1, .3), bulb + v(0, -.55, -.7), 2.0)
    for a in np.arange(5) * 72. + 36:
        d = v(np.sin(np.radians(a)), np.cos(np.radians(a)) * .82, np.cos(np.radians(a)) * -.35)
        tube(black, [end + d * .45 + v(0, .05, .1), bulb + d * 1.0 + v(0, .1, .15), bulb + v(0, -.55, -.5) + d * .55], [.3, .24, .14], up=d)
    needle = [bulb + v(0, -.35, -.4), bulb + v(0, -.95, -.85), bulb + v(0, -1.7, -.95), bulb + v(0, -2.45, -.5)]
    tube(hot, [curve(needle, t) for t in np.linspace(0, 3, 7)], [.62, .58, .5, .42, .32, .2, 0], up=v(1, 0, 0))
    for s in (-1, 1):
        black.horn([bulb + v(.35 * s, -.3, -.4), bulb + v(.75 * s, -.85, -.7), bulb + v(.62 * s, -1.65, -.75)], [.44, .42, 0], .26, v(0, 0, -1))
    fit(parts, 7.75 / (max(t[:, 1].max() for m in parts for t in m.tris) - min(t[:, 1].min() for m in parts for t in m.tris)))
    return drop(parts)
