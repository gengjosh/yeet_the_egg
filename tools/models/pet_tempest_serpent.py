"""Tempest Serpent: a storm snake rearing out of its coil on six wings, in carved golden armour.

python tools/models/pet_kit.py tempest_serpent
"""
import numpy as np

from pet_clover_fox import curve
from pet_elderleaf_beetle import DOWN, UP, bent, fit, panel, rim, vein
from pet_kit import Parts, drop, eyes, hit, radial, ring
from pet_magma_dragon import scale, tube, unit
from pet_stainglass_swan import wing_of
from pet_stormfeather_phoenix import crystal
from sculpt import Mesh, v

NAME = "Tempest Serpent"
GIANT = True
SLATE, STORM, CLOUD = (54, 66, 122), (88, 112, 184), (232, 240, 254)
NIGHT, GOLD = (24, 22, 48), (255, 186, 46)
GLOW = (196, 84, 255)
LIFT = 2.0  # how far the neck carries the head above its drawn height


def build():
    parts = Parts()
    body, pale, night, gold, spark = parts("Body", SLATE), parts("BodyTop", STORM), parts("Trim", NIGHT), parts("Armour", GOLD), parts("BodyGlow", GLOW, "Neon")
    belly = parts("Belly", CLOUD)

    # COIL and TRUNK: one line, twice round the ground and then straight up.
    wide = lambda k: 3.05 - .11 * k
    coil = [v(wide(k) * np.sin(np.radians(90 + 45 * k)), -.75 + .175 * k, .5 + wide(k) * np.cos(np.radians(90 + 45 * k))) for k in range(16)]
    trunk = [v(.35, 2.5, 1.75), v(0, 3.5, .95), v(0, 4.7, .15), v(0, 5.9, -.4), v(0, 7.1, -.65), v(0, 8.3, -1.3)]
    path = coil + trunk
    girth = lambda t: float(np.interp(t - 8, [-8, -3, 7, 9, 10.3, 11.3, 12.2, 13], [.82, .95, 1.0, 1.0, 1.12, .95, .72, .6]))
    ts = np.linspace(0, 21, 49)
    tube(body, [curve(path, t) for t in ts], [(girth(t) * 1.02, girth(t) * .95) for t in ts])

    def plate(c, way, out, half, long, crack=True, thick=.14):
        """A golden shield with a dark raised hem and a bolt carved into it."""
        side = np.cross(way, out)
        at = lambda x, y, lift=0.: c + side * x + way * y + out * (.1 - .34 * x * x / half + .1 * y / long + lift)
        shape = [(-half * .62, -long * .5), (half * .62, -long * .5), (half, -long * .12), (half * .62, long * .34), (0, long * .6), (-half * .62, long * .34), (-half, -long * .12)]
        panel(gold, at, shape, -.3, thick, (1., .5), bump=.07)
        rim(night, at, shape, .15, thick + .11)
        if crack:
            vein(spark, at, [(half * .22, -long * .34), (-half * .2, -long * .02), (half * .18, long * .04), (0, long * .42)], [.12, .2, .2, 0], thick + .13)

    # The coil: shields along the outside, scales above and below them.
    for k, t in enumerate(np.arange(.3, 15.6, .9)):
        c, way = curve(path, t), unit(curve(path, t - .1) - curve(path, t + .1))
        out = unit((c - v(0, c[1], .5)) + UP * 1.1); r = girth(t)
        plate(c + out * r * .9, way, out, .54, 1.7 - .04 * k)
        side = np.cross(way, out)
        for a, m, l in ((52, pale, 1.4), (-52, pale, 1.4), (90, pale, 1.3)):
            for d in (.1,):
                cc = curve(path, t + d); a2 = np.radians(a + (12 if d else 0) * np.sign(a))
                o = out * np.cos(a2) + side * np.sin(a2)
                scale(m, cc + o * r * .9, o, way, l, .85, .22, .16, blunt=.8)
    # The trunk: a stack of breastplates, scales on the flanks, fins down the back.
    for k, t in enumerate(np.linspace(16.5, 20.2, 7)):
        c, way = curve(path, t), unit(curve(path, t - .15) - curve(path, t + .15))
        front = unit(np.cross(v(1, 0, 0), way)); front = front if front[2] < 0 else -front
        r = girth(t); side = np.cross(way, front)
        if k < 6:
            plate(c + front * r * .95, way, front, .8 - .05 * abs(k - 3), 1.05, k % 2 == 1)
        for a, m in ((58, belly), (92, pale), (126, body), (160, pale)):
            for s in (-1, 1):
                a2 = np.radians(a + 9 * (k % 2)) * s; o = front * np.cos(a2) + side * np.sin(a2)
                scale(m, c + o * r * .92, o, way, 1.05, .8, .18, .26, blunt=.8)
        night.horn([c - front * r * .8 + way * .2, c - front * (r + .45) - way * .15, c - front * (r + .95) - way * .7], [.6, .5, 0], .2, v(1, 0, 0))

    # HEAD: a young dragon's face under a golden helmet.
    hz = -1.6
    head = parts("Head", STORM, on_head=True)
    head.loft([ring(5.35, .62, .6, .6, hz), ring(5.65, 1.15, 1.0, .95, hz, lift=[-.05, -.1, .1, -.04, -.1]),
               ring(6.2, 1.45, 1.14, 1.1, hz, lift=[.02, -.14, .08, -.12, .1]), ring(6.8, 1.26, 1.1, 1.1, hz, lift=[.06, .1, -.1, .12, -.1]),
               ring(7.2, .8, .7, .8, hz)])
    skull = Mesh("", 0); skull.tris = list(head.tris); skull = [skull]
    eyes(parts, skull, (.74, 6.3, -2.5), 27, 1.06, rim=GOLD, iris=(150, 50, 232), light=(236, 160, 255))
    dark, shine, helm, fluff = (parts(n, c, m, on_head=True) for n, c, m in (("HeadTrim", NIGHT, "Stud"), ("HeadGlow", GLOW, "Neon"), ("Helmet", GOLD, "Stud"), ("Mane", CLOUD, "Stud")))
    helm.loft([ring(6.84, 1.42, 1.24, 1.26, hz), ring(7.2, 1.2, 1.06, 1.12, hz), ring(7.52, .74, .66, .74, hz), ring(7.64, .3, .28, .32, hz)])
    dark.loft([ring(6.72, 1.5, 1.32, 1.34, hz), ring(6.94, 1.52, 1.34, 1.36, hz)])
    box = lambda z, w, up, lo, k=.6: [v(-w, lo + .08, z), v(-w, (up + lo) / 2, z), v(-w * k, up, z), v(w * k, up, z), v(w, (up + lo) / 2, z), v(w, lo + .08, z), v(.14, lo, z), v(-.14, lo, z)]
    fluff.skin([box(-2.3, .56, 6.36, 5.62), box(-2.85, .66, 6.06, 5.56), box(-3.3, .6, 5.94, 5.52), box(-3.58, .36, 5.82, 5.58)])
    head.skin([box(-2.2, .56, 5.62, 5.2), box(-2.9, .52, 5.62, 5.22), box(-3.34, .32, 5.58, 5.34)])
    # Nose guard: a blade of gold from the brow down to the nostrils.
    helm.skin([box(-2.5, .3, 7.2, 6.5), box(-2.86, .26, 6.86, 6.1), box(-3.05, .22, 6.3, 5.9), box(-3.44, .14, 6.08, 5.86)])
    crystal(shine, v(0, 6.72, -2.86), v(0, 7.5, -2.6), .5)
    for s in (-1, 1):
        dark.horn([v(.2 * s, 5.86, -3.44), v(.3 * s, 5.92, -3.5), v(.42 * s, 5.98, -3.36)], [.1, .16, 0], .1, v(0, .4, -1))
        dark.horn([v(0, 5.56, -3.58), v(.38 * s, 5.55, -3.42), v(.64 * s, 5.68, -3.0), v(.8 * s, 5.9, -2.6)], [.08, .1, .1, 0], .07, v(.4 * s, 0, -1))
        fang = v(.38 * s, 5.58, -3.32)
        next(m for m in parts if m.name == "Glint").horn([fang + UP * .06, fang - UP * .16, fang - UP * .46], [.2, .17, 0], .1, v(0, 0, -1))
        # Brow of the helmet, angled down to the nose.
        tube(helm, [v(.1 * s, 6.74, -2.72), v(.66 * s, 6.93, -2.72), v(1.2 * s, 7.06, -2.32), v(1.75 * s, 7.42, -1.6)], [(.17, .16), (.25, .22), (.23, .2), 0])
        # Great horns that close into a lyre, ringed with gold and lit at the tips.
        horn = [v(.75 * s, 7.15, -1.5), v(1.6 * s, 7.75, -1.3), v(2.0 * s, 8.75, -1.15), v(1.6 * s, 9.75, -1.2), v(.95 * s, 10.3, -1.35)]
        pts = [curve(horn, t) for t in np.linspace(0, 4, 9)]
        size = [.42, .42, .4, .37, .34, .3, .24, .16, 0]
        tube(dark, pts, size, twist=.12)
        for k in (1, 3, 5):
            d = unit(pts[k + 1] - pts[k - 1])
            tube(helm, [pts[k] - d * .13, pts[k] - d * .06, pts[k] + d * .06, pts[k] + d * .13], [size[k] * .9, size[k] * 1.28, size[k] * 1.28, size[k] * .9])
        crystal(shine, pts[7] - (pts[8] - pts[7]) * .5, pts[8] + unit(pts[8] - pts[7]) * .35, .5)
        # Cheek guard: a bordered plate with a carved bolt.
        at = bent((1.2 * s, 6.0, hz - .1), (.1 * s, -1, .12), (s, .0, -.25), lambda x, y: -.12 * x * x)
        shape = [(-.55, -.62), (.55, -.62), (.6, .1), (.1, .95), (-.5, .3)]
        shape = shape if s > 0 else [(-x, y) for x, y in shape[::-1]]
        panel(helm, at, shape, -.2, .16, (1., .5), bump=.05); rim(dark, at, shape, .13, .26, 0.)
        vein(shine, at, [(.18 * s, -.4), (-.14 * s, 0), (.16 * s, .04), (.05 * s, .6)], [.12, .18, .18, 0], .28)
        # Feathers fly back from under the helmet.
        for y, l, dy, w in ((6.55, 1.7, .75, .62), (6.1, 1.6, .3, .62), (5.7, 1.35, -.15, .56)):
            d = radial(112 * s); q = hit(skull, v(0, y, hz) + d * 6, -d)
            scale(fluff, q, unit(d + v(.4 * s, 0, 0)), v(.9 * s, dy, .8), l, w, .16, .3, blunt=.7, point=.6)
    for a in (128, 154, 180, 206, 232):
        d = radial(a)
        for y, l in ((5.7, 1.0), (6.25, 1.05)):
            scale(fluff, hit(skull, v(0, y, hz) + d * 6, -d), d, DOWN, l, .7, .16, .36, blunt=.8)
    # A crest of three storm feathers along the helmet.
    for z, h, m in ((-2.0, 1.1, fluff), (-1.5, 1.45, fluff), (-1.0, 1.2, fluff)):
        m.horn([v(0, 7.4, z), v(0, 7.75 + h * .3, z + .3), v(0, 7.5 + h, z + 1.0)], [.6, .62, 0], .2, v(1, 0, 0))
    # COLLAR: a thick ruff of feathers where neck and helmet meet.
    c = curve(path, 20.3)
    for y, r, l, n, off in ((-.15, .62, 1.25, 9, 0), (.35, .5, 1.05, 8, 20)):
        for a in np.arange(n) * 360 / n + off:
            d = radial(a)
            scale(belly, c + v(0, y, 0) + d * r, unit(d + UP * .5), d * .55 + DOWN, l, .74, .18, .36, blunt=.8)

    # WINGS: three pairs of storm feathers under golden arms.
    def wing(name, own, pivot, root, bone, turn, reach, normal, sweep=.0):
        tag = lambda e, col, mat="Stud": own.setdefault(e, Mesh(name + e, col, mat, pivot=pivot))
        arm, light, mid, edge = tag("", GOLD), tag("Tip", CLOUD), tag("Mid", STORM), tag("Claw", NIGHT)
        hot = tag("Glow", GLOW, "Neon") if name == "WingR" else None
        flat = bent(root, (0, 1, sweep), normal, lambda x, y: -.035 * x * x)
        at = lambda x, y, lift=0.: flat(-x, y, lift)  # x runs outward
        n = len(turn) - 1
        P = wing_of([v(*b) for b in bone], turn, reach)
        turned = lambda shape: shape[::-1]
        for i in range(n):
            a, m, b = i, i + .5, i + 1
            lift = .05 * (i % 2)
            f = lambda x, y, h=0., lift=lift: at(x, y, h + lift)
            near = lambda k, c: m + (k - m) * c
            whole = [P(a, .1), P(a, .46), P(near(a, .74), .8), P(m, 1.), P(near(b, .74), .8), P(b, .46), P(b, .1)]
            panel(light, f, turned([P(a, .1), P(a, .46), P(near(a, .84), .64), P(m, .7), P(near(b, .84), .64), P(b, .46), P(b, .1)]), -.07, .07, (1., .5), bump=.06)
            panel(mid, f, turned([P(near(a, .86), .62), P(near(a, .74), .8), P(m, 1.), P(near(b, .74), .8), P(near(b, .86), .62), P(m, .68)]), -.08, .08, (1., .5), centre=P(m, .84), bump=.07)
            rim(edge, f, turned(whole), .15, .14)
            if hot is not None:
                w = P(b, .75) - P(a, .75)
                vein(hot, f, [P(m, .52), P(m, .7) + w * .1, P(m, .7) - w * .1, P(m, .92)], [.08, .2, .2, 0], .19)
        # A shorter layer of coverts on the front.
        Q = wing_of([v(*b) for b in bone], turn, [r * .5 for r in reach])
        for i in range(n):
            a, m, b = i + .08, i + .5, i + .92
            f = lambda x, y, h=0.: at(x, y, h + .22)
            shape = turned([Q(a, .1), Q(a, .72), Q(m, 1.), Q(b, .72), Q(b, .1)])
            panel(mid if i % 2 else light, f, shape, -.06, .08, (1., .5), bump=.06)
            rim(edge, f, shape, .12, .14)
        # The arm: gold, with a plate over every joint and a claw at the wrist.
        line = [at(*curve([v(*b) for b in bone], t), .12) for t in np.linspace(0, len(bone) - 1, 6)]
        tube(arm, [line[0] - (line[1] - line[0]) * .5] + line, [.34, .4, .38, .34, .3, .24, .1])
        for k in (1, 2, 3, 4):
            d = unit(line[k + 1] - line[k - 1]) if k < 5 else unit(line[k] - line[k - 1])
            up = unit(np.cross(d, unit(v(*normal)))); up = up if up[1] > 0 else -up
            scale(arm, line[k] + up * .2 + unit(v(*normal)) * .1, up + unit(v(*normal)) * .7, d, .95, .62, .16, .3)
            if k % 2 == 0:
                edge.horn([line[k] + up * .2, line[k] + up * .55 + d * .12, line[k] + up * .9 + d * .45], [.32, .3, 0], .2, unit(v(*normal)))
    first, second = {}, {}
    pivot = v(.75, 6.1, -.1)
    wing("WingR", first, pivot, (.55, 6.1, -.05), [(0, 0), (1.1, 1.2), (2.4, 2.1), (3.6, 2.4)], [-50, -28, -6, 14, 32, 51, 72], [1.2, 1.9, 3.0, 4.4, 5.6, 6.1, 5.6], (.3, 0, -1), .12)
    wing("WingR", first, pivot, (.6, 3.75, .75), [(0, 0), (1.0, .1), (2.0, .0), (2.8, -.35)], [-96, -78, -61, -44, -26], [1.4, 2.0, 2.8, 3.5, 3.3], (.3, .0, -1), -.1)
    wing("EarR", second, v(.8, 4.95, .2), (.6, 4.95, .25), [(0, 0), (1.3, .45), (2.7, .5), (3.9, .2)], [-84, -66, -48, -30, -12, 8], [1.2, 1.8, 2.7, 3.8, 4.5, 4.2], (.3, 0, -1), .0)
    for m in list(first.values()) + list(second.values()):
        parts.pair(m)

    # TAIL: leaves the coil on one side and stands up behind, ending in a caged bolt.
    pivot = v(3.05, -.75, .5)
    tail, cuffs, bolt = (parts("Tail" + e, c, m, pivot=pivot) for e, c, m in (("", SLATE, "Stud"), ("Mid", GOLD, "Stud"), ("Glow", GLOW, "Neon")))
    tp = [v(3.03, -.74, .2), v(3.3, -.8, 1.9), v(3.9, -.6, 3.2), v(4.4, .6, 3.8), v(4.4, 2.1, 3.4)]
    pts = [curve(tp, t) for t in np.linspace(0, 4, 13)]
    tube(tail, pts, [.8 - .045 * k for k in range(13)])
    for k in (3, 6, 9):
        d = unit(pts[k + 1] - pts[k - 1]); r = .8 - .045 * k
        tube(cuffs, [pts[k] - d * .24, pts[k] - d * .15, pts[k] + d * .15, pts[k] + d * .24], [r * .95, r * 1.24, r * 1.24, r * .95])
        o = unit(np.cross(d, np.cross(v(0, .4, 1), d)))
        cuffs.horn([pts[k] + o * r, pts[k] + o * (r + .4) - d * .1, pts[k] + o * (r + .85) + d * .3], [.44, .4, 0], .22, np.cross(o, d))
    end, d = pts[-1], unit(pts[-1] - pts[-2])
    crystal(bolt, end - d * .2, end + UP * 1.7 + v(0, 0, -.1), 1.0)
    for a in (45, 135, 225, 315):
        o = radial(a)
        cuffs.horn([end + o * .16 - d * .25, end + o * .62 + UP * .4, end + o * .62 + UP * 1.0, end + o * .3 + UP * 1.5], [.36, .36, .28, 0], .16, o)

    # The eye sockets are gold like the helmet: one draw call less.
    socket = next(m for m in parts if m.name == "EyeRim")
    helm.tris += socket.tris
    parts.remove(socket)
    for m in parts:
        if m.on_head:
            m.tris = [t + v(0, LIFT, 0) for t in m.tris]
    fit(parts, 7.75 / (max(t[:, 1].max() for m in parts for t in m.tris) - min(t[:, 1].min() for m in parts for t in m.tris)))
    return drop(parts)
