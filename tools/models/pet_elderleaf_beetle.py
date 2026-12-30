"""Elderleaf Beetle: an ancient stag beetle standing up, its wing cases carved leaves.

python tools/models/pet_kit.py elderleaf_beetle
The bordered-panel helpers here (bent, panel, rim, vein) also serve the other showpieces.
"""
import numpy as np

from pet_clover_fox import curve
from pet_kit import Parts, drop, eyes, feather, hit, radial, ring
from pet_magma_dragon import scale, tube, unit
from sculpt import Mesh, v

NAME = "Elderleaf Beetle"
GIANT = True
DEEP, GREEN, LEAF, LIME = (16, 82, 54), (30, 134, 66), (92, 190, 60), (178, 232, 92)
BARK, WOOD, CREAM = (52, 34, 36), (122, 80, 48), (242, 226, 168)
GLOW = (70, 236, 170)
UP, DOWN = v(0, 1, 0), v(0, -1, 0)


# HELPERS ----------------------------------------------------------------------
def bent(origin, along, normal, rise=lambda x, y: 0.):
    """A curved sheet: (x across, y along, lifted) -> point. `rise` is its height at x, y."""
    o, Y = v(*origin), unit(along)
    X = unit(np.cross(Y, v(*normal))); N = np.cross(X, Y)

    def at(x, y, lift=0.):
        e = .02
        n = N - X * (rise(x + e, y) - rise(x - e, y)) / (2 * e) - Y * (rise(x, y + e) - rise(x, y - e)) / (2 * e)
        return o + X * x + Y * y + N * rise(x, y) + unit(n) * lift
    return at


def closed(mesh, rings):
    """A tube that bites its own tail."""
    n, m, tris = len(rings[0]), len(rings), []
    for k in range(m):
        a, b = rings[k], rings[(k + 1) % m]
        for i in range(n):
            j = (i + 1) % n
            tris += [(a[i], a[j], b[j]), (a[i], b[j], b[i])]
    c = np.mean([p for r in rings for p in r], axis=0)
    out = sum(np.dot(a - c, np.cross(b - c, d - c)) for a, b, d in tris) > 0
    for a, b, d in tris:
        mesh.tri(a, b, d) if out else mesh.tri(a, d, b)


def panel(mesh, at, outline, low, high, rings=(1., .5), centre=None, bump=0.):
    """Fills an outline on a bent sheet, from `low` to `high` above it."""
    c = np.mean(outline, axis=0) if centre is None else np.asarray(centre, float)
    loop = lambda k, lift: [at(*(c + (np.asarray(p) - c) * k), lift) for p in outline]
    front = [loop(k, high + bump * (1 - k)) for k in rings]
    back = [loop(k, low) for k in rings[::-1]]
    mesh.skin(back + front)


def rim(mesh, at, outline, width, high, low=None):
    """A raised border round an outline."""
    pts = [np.asarray(p, float) for p in outline]
    n, rings = len(pts), []
    for k in range(n):
        a, b = unit(pts[k] - pts[k - 1]), unit(pts[(k + 1) % n] - pts[k])
        t = a + b if np.linalg.norm(a + b) > .2 else b
        s = unit(v(t[1], -t[0])) * width / 2
        s = s * min(1.5, 1 / max(.5, abs(np.dot(unit(s), v(a[1], -a[0])))))
        rings.append([at(*(pts[k] - s)), at(*pts[k], high), at(*(pts[k] + s)), at(*pts[k], -(high if low is None else low))])
    closed(mesh, rings)


def vein(mesh, at, points, widths, high, low=None):
    """A raised line on a sheet, showing on both faces."""
    pts, rings = [np.asarray(p, float) for p in points], []
    for k, (p, w) in enumerate(zip(pts, widths)):
        t = unit(pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)])
        s, f = v(t[1], -t[0]) * w / 2, min(1., .25 + w / max(widths))
        f = f if w else 0
        rings.append([at(*(p - s)), at(*p, high * f), at(*(p + s)), at(*p, -(high if low is None else low) * f)])
    mesh.skin(rings)


def leaf(length, wide, teeth=0., full=.42, count=4):
    """A leaf outline from its stalk (0, 0) to its tip (0, length), with saw teeth."""
    side = []
    for k in range(1, count * 2):
        t = k / (count * 2)
        w = np.sin(np.pi * t ** (np.log(.5) / np.log(full))) ** .8 * wide
        side.append((w * (1 + (teeth if k % 2 == 0 else -teeth * .6)), length * (t + (.035 if k % 2 == 0 else -.02) * bool(teeth))))
    return [(0, 0)] + side + [(0, length)] + [(-x, y) for x, y in side[::-1]]


def mushroom(cap, shine, at, way, size):
    """A squat toadstool growing out of `at`, lit from under its cap, with glowing spots."""
    at, way = v(*at), unit(way)
    a = unit(np.cross(way, v(.3, .1, 1))); b = np.cross(way, a)
    loop = lambda h, r, n=7, wob=.0: [at + way * h * size + (a * np.cos(i * 2 * np.pi / n + .3) + b * np.sin(i * 2 * np.pi / n + .3)) * r * size * (1 + wob * (-1) ** i) for i in range(n)]
    cap.skin([loop(-.35, .24), loop(.1, .17), loop(.5, .24)])
    shine.skin([loop(.2, .2), loop(.3, .56), loop(.5, .5)])
    cap.skin([loop(.42, .3), loop(.36, .74, wob=.05), loop(.56, .76, wob=.05), loop(.88, .5), loop(1.04, .14)])
    for k, (h, r) in enumerate(((1.0, .1), (.76, .62), (.74, .64), (.78, .6))):
        a0 = k * 2.1 + .5
        o = at + (way * h + (a * np.cos(a0) + b * np.sin(a0)) * r) * size
        n = unit(way * (.4 if k else 1) + (a * np.cos(a0) + b * np.sin(a0)) * (.6 if k else 0))
        x = unit(np.cross(n, v(.2, 1, .1))); y = np.cross(n, x)
        shine.plate((o, x, y, n), [(.17 * size * np.cos(t), .17 * size * np.sin(t)) for t in np.arange(5) * 2 * np.pi / 5], -.1 * size, .07 * size, .7)


def build():
    parts = Parts()

    # BODY: an upright barrel of an abdomen under a broad chest.
    body, low = parts("Body", GREEN), parts("BodyLow", DEEP)
    core = Mesh("", 0)
    core.loft([ring(.75, .62, .55, .6, .25), ring(1.25, 1.12, .92, 1.0, .2, lift=[.04, -.06, .05, -.04, .05]),
               ring(2.05, 1.34, 1.1, 1.12, .12, lift=[-.05, .07, -.05, .06, -.05]), ring(2.95, 1.2, 1.02, 1.05, .05, lift=[.05, -.05, .07, -.05, .05]),
               ring(3.6, 1.28, 1.0, 1.08, 0), ring(4.2, .95, .8, .9, 0)])
    low.tris += core.tris
    core = [core]
    # Armour rings down the back, light over dark.
    for y, length in ((1.75, 1.0), (2.4, 1.0), (3.05, 1.05)):
        for a in (180, 146, 214, 112, 248, 82, 278):
            d = radial(a)
            q = hit(core, d * 6 + v(0, y, 0), -d)
            if q is not None:
                scale(body, q, d + UP * .1, DOWN, length, .92, .2, .24, blunt=.85, point=.7)

    # BELLY: broad plates, hem over hem.
    belly = parts("Belly", CREAM)
    for row, (y, wide, length) in enumerate(((1.55, .42, .72), (2.02, .56, .8), (2.5, .62, .84), (2.98, .6, .86), (3.42, .5, .84))):
        for x in (-wide, wide, 0):
            q = hit(core, v(x, y, -6), v(0, 0, 1))
            scale(belly, q, v(x * .55, .05, -1), v(-x * .25, -1, 0), length * (.9 if x else 1.08), .82, .2, .16 + (0 if x else .1), blunt=.9, point=.62)

    # HEAD
    hz = -.35
    head = parts("Head", LEAF, on_head=True)
    head.loft([ring(3.55, .7, .7, .6, hz), ring(3.85, 1.24, 1.1, .95, hz, lift=[-.05, -.1, .1, -.04, -.1]),
               ring(4.35, 1.62, 1.26, 1.1, hz, lift=[.02, -.14, .08, -.12, .1]), ring(4.95, 1.42, 1.24, 1.1, hz, lift=[.06, .1, -.1, .12, -.1]),
               ring(5.4, .95, .86, .85, hz), ring(5.58, .5, .4, .5, hz)])
    skull = Mesh("", 0); skull.tris = list(head.tris); skull = [skull]
    eyes(parts, skull, (.74, 4.42, -1.4), 24, 1.1, rim=LIME, iris=(196, 112, 12), light=(255, 214, 74))
    bark, wood = parts("HeadBark", BARK, on_head=True), parts("HeadWood", WOOD, on_head=True)
    shine = parts("HeadGlow", GLOW, "Neon", on_head=True)
    # The skull is roofed with small plates, so its back is as carved as its face.
    for y, angles, l in ((4.35, (100, 130, 160, 200, 230, 260), .9), (4.85, (90, 118, 146, 180, 214, 242, 270), .95), (5.3, (70, 110, 160, 200, 250, 290), .9)):
        for a in angles:
            d = radial(a); q = hit(skull, v(0, y, hz) + d * 6, -d)
            if q is not None:
                scale(head, q, d + UP * .35, DOWN, l, .74, .2, .36, blunt=.8, point=.66)
    # A broad nose plate over a small smile.
    wood.skin([[v(x * k, y, z) for x, y in ((-.5, 4.0), (-.3, 4.4), (.3, 4.4), (.5, 4.0), (.3, 3.72), (-.3, 3.72))] for k, z in ((1.05, -1.3), (.95, -1.66), (.55, -1.86))])
    bark.horn([v(-.62, 3.86, -1.5), v(-.3, 3.68, -1.72), v(0, 3.62, -1.8), v(.3, 3.68, -1.72), v(.62, 3.86, -1.5)], [.05, .15, .17, .15, .05], .1, v(0, 0, -1))
    # BROW: a carved leaf shield over the forehead, heavy lids beside it.
    for s in (-1, 1):
        tube(bark, [v(.1 * s, 4.9, -1.72), v(.62 * s, 5.0, -1.82), v(1.2 * s, 5.16, -1.42), v(1.85 * s, 5.5, -.85)], [(.16, .14), (.24, .18), (.22, .18), 0])
    crest = bent((0, 4.72, -1.72), (0, 1, .5), (0, .5, -1), lambda x, y: -.35 * x * x - .1 * (y - .7) ** 2)
    shape = leaf(1.85, .58, .12, .4, 3)
    panel(head, crest, shape, -.3, .1, (1., .45), bump=.08)
    rim(bark, crest, shape, .16, .17)
    vein(shine, crest, [(0, .15), (0, .8), (0, 1.55)], [.12, .16, 0], .2)
    for s in (-1, 1):
        vein(shine, crest, [(0, .5), (.3 * s, .85)], [.1, 0], .18)

    # JAWS: antlers as big as the beetle, bark with a lighter ridge.
    for s in (-1, 1):
        path = [v(.62 * s, 4.95, -.9), v(1.3 * s, 5.6, -1.25), v(2.15 * s, 6.1, -1.5), v(2.7 * s, 6.85, -1.55), v(2.5 * s, 7.65, -1.5), v(1.75 * s, 8.25, -1.4)]
        ts = np.linspace(0, 5, 11)
        pts = [curve(path, t) for t in ts]
        wide = [.5, .56, .44, .5, .38, .44, .34, .36, .26, .2, 0]
        tube(bark, pts, [(w * .92, w) if w else 0 for w in wide], up=v(0, 0, -1), twist=.12)
        for t, way, l, w in ((1.7, v(-.35, .95, -.1), 1.25, .5), (2.7, v(-1, .35, -.1), 1.1, .5), (3.7, v(-.95, -.1, -.15), .8, .4), (2.3, v(1, -.05, 0), .95, .46), (3.4, v(1, .45, 0), .85, .4)):
            a = curve(path, t); d = unit(way * v(s, 1, 1))
            bark.horn([a - d * .1, a + d * l * .5 + UP * .02, a + d * l + UP * .16], [w, w * .92, 0], w * .5, v(0, 0, -1))
        for t in (.9, 1.8, 2.7, 3.6):
            a, b = curve(path, t), curve(path, t + 1)
            scale(wood, a + v(0, 0, -.32), v(.2 * s, .1, -1), b - a, .95, .44, .16, .02, blunt=.7, point=.6)
            scale(wood, a + v(0, 0, .32), v(.2 * s, .1, 1), b - a, .95, .44, .16, .02, blunt=.7, point=.6)
        mushroom(wood, shine, curve(path, 1.25 if s > 0 else 2.05) + UP * .3, v(-.25 * s, 1, .1), .62 if s > 0 else .44)
        # Feelers with glowing clubs.
        tube(bark, [v(1.25 * s, 4.7, -1.1), v(2.0 * s, 4.95, -1.75), v(2.5 * s, 4.7, -2.15)], [.12, .1, .09])
        for k in (-1, 0, 1):
            shine.horn([v(2.42 * s, 4.74, -2.1), v((2.7 + .05 * k) * s, 4.72 + .2 * k, -2.3), v((3.05 - .1 * abs(k)) * s, 4.7 + .42 * k, -2.45)], [.12, .2, 0], .09, v(0, .2, -1))

    # MOSS: a shaggy collar in three tiers between head and chest.
    moss, mosslow = parts("Ruff", LIME), parts("RuffLow", GREEN)
    for y, step, off, length, width, lift, mesh in ((3.45, 24, 0, 1.0, .66, .55, mosslow), (3.72, 24, 12, 1.0, .62, .7, moss), (4.0, 24, 0, .9, .58, .85, mosslow), (4.12, 30, 12, .8, .54, .95, moss)):
        for a in np.arange(off, 360, step):
            feather(mesh, core, a, y, radial(a) * .5 + DOWN, length * (1 + .16 * np.sin(a * 5.1)), width, .16, lift, blunt=.8)

    # SHIELD on the nape: a carved leaf, the crown of the back view.
    back = bent((0, 5.0, .62), (0, -1, .42), (0, .4, 1), lambda x, y: -.3 * x * x)
    plate = leaf(2.1, 1.1, .1, .42, 4)
    shell, trim, light = mosslow, parts("Trim", BARK), parts("BodyGlow", GLOW, "Neon")
    panel(shell, back, plate, -.35, .1, (1., .55, .2), bump=.12)
    rim(trim, back, plate, .24, .24)
    vein(light, back, [(0, .2), (0, 1.0), (0, 1.8)], [.14, .2, 0], .3)
    for s in (-1, 1):
        for y, x in ((.45, .55), (.85, .66), (1.25, .42)):
            vein(light, back, [(0, y), (x * s, y + .3)], [.13, 0], .26)

    # WING CASES: domed leaves held open like a cloak; soft leaf wings fan out under them.
    pivot = v(.75, 4.0, .75)
    case, inside, edge, soft, caps, stems = (Mesh("WingR" + n, c, m, pivot=pivot) for n, c, m in (
        ("", LEAF, "Stud"), ("Low", DEEP, "Stud"), ("Claw", BARK, "Stud"), ("Mid", LIME, "Stud"), ("Glow", GLOW, "Neon"), ("Tip", CREAM, "Stud")))
    way = v(3.9, -2.45, .55)
    sheet = bent((.6, 4.2, 1.15), way, (.35, .35, 1), lambda x, y: .75 * np.sin(np.clip(y / 4.7, 0, 1) * np.pi) ** .8 - .26 * x * x)
    shape = leaf(4.75, 1.62, .1, .45, 6)
    panel(case, sheet, shape, .0, .13, (1., .62, .25), centre=(0, 2.2), bump=.1)
    panel(inside, sheet, shape, -.14, .03, (.99, .6, .25), centre=(0, 2.2))
    rim(edge, sheet, shape, .34, .3, .26)
    vein(edge, sheet, [(0, .05), (0, 1.6), (0, 3.2), (0, 4.6)], [.42, .36, .26, .08], .42, .3)
    for y, x, up in ((.55, 1.0, .75), (1.3, 1.36, .9), (2.1, 1.3, .95), (2.95, .92, .85)):
        for s in (-1, 1):
            vein(edge, sheet, [(0, y), (x * .55 * s, y + up * .42), (x * s, y + up)], [.24, .2, .1], .32, .24)
            vein(inside, sheet, [(x * .3 * s, y + up * .24 + .38), (x * .86 * s, y + up + .26)], [.2, .05], .26, .2)
    for x, y, r in ((.62, 1.55, .2), (-.66, 2.4, .22), (.6, 3.1, .17), (-.5, .95, .16)):
        spot = [(x + r * np.cos(a) * 1.0, y + r * np.sin(a) * 1.25) for a in np.arange(6) * np.pi / 3 + .3]
        panel(caps, sheet, spot, -.2, .3, (1., .5), bump=.05)
    for k, (tip, wide) in enumerate(((v(4.15, 6.0, .35), .5), (v(4.95, 4.45, .15), .56), (v(4.75, 2.85, -.05), .5))):
        root = v(.7, 3.95 - .1 * k, .5 - .1 * k)
        long = np.linalg.norm(tip - root)
        s2 = bent(root, tip - root, (0, .1, -1), lambda x, y, l=long: .3 * np.sin(np.pi * y / l) - .35 * abs(x))
        o = leaf(long, wide, .14, .56, 5)
        panel(soft, s2, o, -.07, .07, (1., .5), centre=(0, long * .55), bump=.05)
        rim(inside, s2, o, .17, .14)
        vein(caps, s2, [(0, .6), (0, long * .55), (0, long * .93)], [.12, .16, 0], .19)
        for s in (-1, 1):
            for y in (.34, .54, .72):
                vein(inside, s2, [(0, long * y), (wide * .8 * s * (1 - abs(y - .5)), long * (y + .13))], [.12, .03], .14)
    for x, y, size in ((-.5, 1.25, .78), (.62, .95, .56), (-.75, 2.0, .46)):
        mushroom(stems, caps, sheet(x, y, .05), sheet(x, y, 1) - sheet(x, y) + UP * .7, size)
    for m in (case, inside, edge, soft, caps, stems):
        parts.pair(m)

    # LEGS: two to stand on, two pairs of hooked arms.
    foot, claw = (Mesh("FootR" + n, c, pivot=v(.72, 1.35, .1)) for n, c in (("", GREEN), ("Claw", BARK)))
    tube(foot, [v(.5, 1.5, .15), v(1.05, 1.35, .0), v(1.3, .85, -.1), v(1.2, .35, -.05)], [(.5, .55), (.6, .66), (.46, .5), (.42, .4)], up=v(0, 0, -1))
    scale(claw, v(1.55, 1.62, -.05), v(1, .5, -.3), v(.1, -1, 0), .95, .85, .24, .3)
    foot.loft([[v(1.22 + x * k, y, -.2 + z * k) for x, z in ((-.35, -.55), (.35, -.55), (.6, -.1), (.42, .5), (-.42, .5), (-.6, -.1))][::-1] for y, k in ((0, 1.), (.28, 1.02), (.56, .7))])
    for a in (-30, 4, 38):
        d = radial(a); p = v(1.22, .2, -.2) + d * .4
        claw.horn([p, p + d * .4 + UP * .06, p + d * .85 - UP * .17], [.36, .4, 0], .24, UP)
    parts.pair(foot); parts.pair(claw)
    pivot = v(.95, 3.0, -.5)
    arm, hook = (Mesh("EarR" + n, c, pivot=pivot) for n, c in (("", BARK), ("Claw", WOOD)))
    for (a, b, c), k in (((v(1.0, 3.1, -.45), v(2.2, 2.75, -.9), v(2.5, 3.5, -1.85)), 1.05), ((v(1.0, 2.2, -.4), v(1.95, 1.75, -.85), v(1.85, 1.75, -1.75)), .85)):
        tube(arm, [a, a * .5 + b * .5 + UP * .12, b], [.3 * k, .42 * k, .3 * k])
        tube(arm, [b - (c - b) * .1, b * .55 + c * .45 + UP * .08, c], [.3 * k, .36 * k, .24 * k])
        scale(hook, b + v(.18, .22, .1), v(.8, .7, .3), c - b, .85 * k, .6 * k, .2, .25)
        for s, w in ((-1, .5), (1, .5)):
            hook.horn([c - unit(c - b) * .15, c + unit(c - b) * .3 + v(.22 * s, .02, 0), c + unit(c - b) * .72 + v(.08 * s, .22, 0)], [.24 * k, .28 * k, 0], .2 * k, UP)
    parts.pair(arm); parts.pair(hook)

    top = max(t[:, 1].max() for m in parts for t in m.tris)
    fit(parts, 7.75 / top)
    return drop(parts)


def fit(parts, k):
    """Everything k times as big, so a tall idea still fits the box."""
    for m in parts:
        m.tris = [t * k for t in m.tris]
        if m.pivot is not None:
            m.pivot = m.pivot * k
