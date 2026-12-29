"""Neon Panda: sits with its glowing paw pads up, guarding a stalk of neon bamboo.   python tools/models/pet_kit.py neon_panda"""
import numpy as np

from pet_clover_fox import bib, flare, unit
from pet_kit import Parts, crack, drop, eyes, feather, hit, radial, ring
from pet_magma_dragon import tube
from sculpt import Mesh, v

NAME = "Neon Panda"
WHITE, PALE, SHADE = (250, 250, 255), (222, 226, 250), (176, 182, 230)
INK, INK_TOP = (44, 36, 74), (78, 64, 122)
CYAN, PINK = (0, 226, 255), (255, 84, 178)
CANE, CANE_LOW, LEAF = (120, 224, 96), (46, 164, 96), (74, 200, 84)
X, UP, Z = v(1, 0, 0), v(0, 1, 0), v(0, 0, 1)
HEXA = [(.45, .95), (1., .1), (.55, -.9), (-.45, -1.), (-1., -.1), (-.55, .9)]


def coat(mesh, rows, teeth, cut, turn=0., at=.2, uneven=(1., .75, 1.1, .85)):
    """A tier of locks hanging round the body; rows are (y, half width, half depth), top first."""
    flare(mesh, [(v(0, y, at), X, Z, w, d) for y, w, d in rows], teeth, cut, turn, uneven)


def pads(mesh, o, right, high, out, size):
    """One big heart-shaped pad and four toe beans."""
    big = [(-.5, .1), (-.2, .38), (.2, .38), (.5, .1), (.38, -.32), (0, -.5), (-.38, -.32)]
    mesh.plate((o, right, high, out), [(x * size, (y - .12) * size) for x, y in big], -.12, .09, .82)
    bean = [(-.15, -.08), (-.1, .13), (.1, .15), (.16, -.04), (.02, -.17)]
    for x, y in ((-.6, .34), (-.24, .62), (.24, .62), (.6, .34)):
        mesh.plate((o, right, high, out), [((x + a) * size, (y + b) * size) for a, b in bean], -.12, .08, .8)


def build():
    parts = Parts()

    # BODY: a heavy sitting pear in three coats; the dark shoulder coat glows along its hem.
    low, body, yoke = parts("BodyLow", SHADE), parts("Body", WHITE), parts("Yoke", INK)
    hem = parts("BodyGlow", CYAN, "Neon")
    low.loft([ring(.0, 1.1, .9, 1.0, .2), ring(.5, 1.5, 1.24, 1.4, .2), ring(1.2, 1.5, 1.2, 1.36, .2, lift=[.05, -.08, .08, -.08, .06]),
              ring(1.9, 1.2, .98, 1.1, .15), ring(2.5, .84, .72, .8, .1), ring(2.8, .6, .5, .6, .1)])
    core = [Mesh("", 0)]
    core[0].tris = list(low.tris)
    coat(low, [(1.4, 1.1, 1.0), (.95, 1.62, 1.48), (.5, 1.74, 1.6)], 10, .36, np.pi / 2)
    coat(body, [(2.0, .9, .8), (1.62, 1.48, 1.32), (1.2, 1.64, 1.48)], 9, .4, .2)
    coat(yoke, [(2.9, .6, .55), (2.36, 1.2, 1.06), (1.86, 1.46, 1.28)], 8, .4, np.pi / 2)
    coat(hem, [(2.7, .6, .55), (2.2, 1.2, 1.06), (1.7, 1.5, 1.32)], 8, .45, np.pi / 2)

    belly = parts("Belly", PALE)
    for top, y, span, points, cut, out in ((1.1, .3, 40, 2, .26, .5), (1.5, .72, 48, 3, .24, .56)):
        bib(belly, core, v(0, 0, 0), top, y, span, points, cut, out)

    # HIND LEGS: stuck out in front, soles up. They kick and hop.
    pivot = v(.95, .62, -.3)
    leg, tuft, sole = Mesh("FootR", INK, pivot=pivot), Mesh("FootRMid", INK_TOP, pivot=pivot), Mesh("FootRGlow", PINK, "Neon", pivot=pivot)
    d = unit(v(.3, .1, -1)); r = unit(np.cross(d, UP)); r = r if r[0] > 0 else -r; h = np.cross(r, d); h = h if h[1] > 0 else -h
    o = v(.92, .58, -.1)
    tube(leg, [o, o + d * .5, o + d * 1.05, o + d * 1.4], [.5, .62, .56, .5], shape=HEXA)
    tube(leg, [o + d * 1.3, o + d * 1.5 + h * .12, o + d * 1.82 + h * .16, o + d * 1.94 + h * .16], [.5, (.7, .74), (.72, .78), (.56, .62)],
         shape=[(.4, 1.), (.92, .5), (1., -.3), (.5, -.95), (-.45, -1.), (-1., -.35), (-.95, .5), (-.4, .96)])
    pads(sole, o + d * 1.94 + h * .12, r, h, d, .72)
    for k, s in ((.95, .3), (.62, -.1), (.8, .7)):
        q = o + d * k + r * s * .5 + h * .52
        tuft.horn([q, q - d * .3 + h * .16, q - d * .75 + h * .2 + r * s * .2], [.46, .6, 0], .18, h + r * s)
    for m in (leg, tuft, sole):
        parts.pair(m)

    # ARMS: one round the bamboo, one with a shoot to nibble.
    arms, fur = yoke, parts("ArmsTop", INK_TOP)
    cane, node, leaves = parts("Cane", CANE), parts("CaneGlow", CYAN, "Neon"), parts("Leaves", LEAF)
    root, top = v(1.62, .1, -1.5), v(2.55, 5.1, -1.1)
    hold = root + (top - root) * .33
    def arm(points, sizes, out):
        tube(arms, points, sizes, shape=HEXA)
        for k, side in ((.55, 0), (1.0, .2)):
            q = np.asarray(points[1]) * (1 - k * .5) + np.asarray(points[0]) * k * .5 + UP * .1 + unit(out) * .42
            flow = unit(np.asarray(points[2]) - points[0]) * .7 - UP * .6
            fur.horn([q - flow * .3, q + flow * .3 + unit(out) * .16, q + flow * .9 + unit(out) * .2], [.5, .62, 0], .2, out)
    arm([(.75, 2.35, -.05), (1.5, 1.95, -.45), (1.85, 1.65, -1.05), tuple(hold + v(-.12, 0, -.1))], [.46, .56, .46, .36], v(1, .4, .1))
    arm([(-.75, 2.35, -.05), (-1.5, 1.85, -.45), (-1.35, 1.45, -1.25), (-.62, 1.62, -1.72)], [.46, .56, .48, .34], v(-1, .4, .1))
    along = unit(top - root)
    for k in range(3):  # fingers in front of the stalk
        q = hold + along * (k - 1) * .26
        arms.horn([q + v(-.34, 0, -.06), q + v(-.02, .02, -.4), q + v(.38, .04, -.12)], [.24, .28, .16], .14, v(0, 0, -1))
        q = v(-.62, 1.4 + .2 * k, -1.72)
        arms.horn([q + v(-.3, 0, .1), q + v(.0, .02, -.26), q + v(.34, .0, .02)], [.2, .24, .12], .12, v(0, 0, -1))

    # BAMBOO: stepped joints with a glowing ring in every step.
    def stalk(a, b, width, joints):
        a, b = v(*a), v(*b); w = unit(b - a); s = unit(np.cross(w, Z)); f = np.cross(s, w)
        loop = lambda t, k: [a + (b - a) * t + (s * np.cos(i * np.pi / 3) + f * np.sin(i * np.pi / 3)) * width * k * (1.08 if i % 2 else .94) for i in range(6)]
        for j in range(joints):
            t0, t1 = j / joints, (j + 1) / joints
            cane.skin([loop(t0, 1.16), loop(t0 + .22 / joints, .9), loop(t1 - .2 / joints, .92), loop(t1 - .02 / joints, 1.2)])
            if j:
                node.skin([loop(t0 - .07 / joints, 1.0), loop(t0 - .02 / joints, 1.34), loop(t0 + .05 / joints, 1.32), loop(t0 + .1 / joints, 1.0)])
        return w, s
    stalk(root, top, .25, 5)
    stalk((-.78, 1.1, -1.76), (-.42, 2.3, -1.86), .15, 1)
    def leaf(p, way, length, width, out=(0, .3, -1)):
        p, way = v(*p), unit(way)
        leaves.horn([p, p + way * length * .45 + UP * .08, p + way * length - UP * length * .12], [width * .4, width, 0], .12, v(*out))
    for k, way, length in ((.985, (.7, .6, -.2), 1.25), (.985, (-.5, .9, .1), 1.05), (.98, (.2, .5, 1), 1.2), (.97, (.95, -.15, .2), 1.15), (.8, (1, .5, -.2), 1.0), (.8, (.75, -.1, .6), .9), (.6, (1, .25, .1), .9)):
        leaf(root + (top - root) * k, way, length, .5)
    for way, length in (((-.7, .9, -.2), .6), ((.7, .9, -.3), .5)):
        leaf((-.43, 2.26, -1.86), way, length, .3)

    # TAIL: a dark puff with a glowing hem.
    pivot = v(0, .95, 1.35)
    for name, color, kind, k, start in (("Tail", INK, "Stud", 1., .0), ("TailGlow", CYAN, "Neon", .99, .1), ("Tail", INK, "Stud", .72, .42)):
        m = next((m for m in parts if m.name == name), None) or parts(name, color, kind, pivot=pivot)
        w = unit(v(0, .35, 1)); u = np.cross(w, X)
        flare(m, [(v(0, .92, 1.25) + w * (start + t), X, u, a * k, a * k) for t, a in ((0, .3), (.36, .56), (.62, .54))], 6, .3, start)

    # HEAD: broad and heavy.
    head = parts("Head", WHITE, on_head=True)
    c = -.25
    head.loft([ring(2.4, .9, .8, .7, c), ring(2.72, 1.6, 1.24, 1.1, c, lift=[-.05, -.1, .12, -.04, -.1]),
               ring(3.3, 2.0, 1.46, 1.4, c, lift=[.02, -.14, .1, -.12, .1]), ring(4.0, 1.74, 1.4, 1.36, c, lift=[.06, .1, -.1, .12, -.1]),
               ring(4.56, 1.16, .94, 1.0, c), ring(4.76, .6, .46, .5, c)])
    ruff, under = parts("Ruff", PALE, on_head=True), parts("RuffLow", SHADE, on_head=True)
    for s in (-1, 1):
        for a, y, way, dy, length, width, lift, mesh in ((58, 2.9, 128, -.5, 1.2, .9, .4, ruff), (74, 3.3, 134, -.25, 1.2, .9, .44, head), (70, 2.66, 140, -.8, 1.0, .8, .4, under),
                                                         (100, 3.0, 150, -.7, 1.15, .95, .42, ruff), (118, 3.6, 150, -1.0, 1.15, .95, .34, ruff), (128, 2.76, 160, -1.2, 1.0, .9, .4, under), (150, 3.2, 175, -1.5, 1.1, 1.0, .4, ruff)):
            feather(mesh, [head], a * s, y, radial(way * s) + UP * dy, length, width, .24, lift, blunt=.8)
        feather(under, [head], 162 * s, 2.7, v(0, -1, 0), .9, .9, .2, .4)
        feather(ruff, [head], 160 * s, 4.1, v(0, -1, 0), 1.2, 1.0, .24, .34, blunt=.8)
    feather(under, [head], 180, 3.5, v(0, -1, 0), 1.2, 1.0, .24, .4)

    # EYE PATCHES: drooping, dark, with a glowing edge.
    patch, edge = parts("Patch", INK, on_head=True), parts("PatchGlow", CYAN, "Neon", on_head=True)
    drip = [(-.7, .16), (-.46, .66), (.04, .84), (.56, .62), (.86, .06), (1.12, -.66), (.86, -1.06), (.28, -.98), (-.48, -.56)]
    for s in (-1, 1):
        n = unit(radial(27 * s) + UP * .02); r = unit(np.cross(n, UP)); r = r if r[0] * s > 0 else -r; h = np.cross(r, n) * s; h = h if h[1] > 0 else -h
        o = v(.86 * s, 3.52, -1.5)
        far = max(np.dot(q - o, n) for x, y in drip for k in (0, .5, .9) for q in [hit([head], o + r * x * k + h * y * k + n * 4, -n)] if q is not None)
        f = (o + n * (far - .05), r, h, n)
        patch.plate(f, [(x * 1.2, y * 1.2) for x, y in drip], -.62, -.07, .86)
        edge.plate(f, [(x * 1.1, y * 1.1) for x, y in drip], -.12, .04, .95)
        patch.plate(f, drip, -.05, .1, .94)
    eyes(parts, [head, patch], (.86, 3.52, -1.5), 27, 1.12, rim=(236, 238, 255), iris=(16, 96, 214), light=(70, 236, 255))

    # MUZZLE, nose, smile.
    face, nose = ruff, patch
    def snout(z, w, a, m, b):
        return [v(-w * .55, a, z), v(-w, m, z), v(-w * .55, b, z), v(w * .55, b, z), v(w, m, z), v(w * .55, a, z)]
    face.skin([snout(-1.3, .72, 3.3, 2.94, 2.54), snout(-1.86, .6, 3.2, 2.94, 2.62), snout(-2.08, .4, 3.08, 2.92, 2.72)])
    nose.skin([[v(x * k, 3.12 + y * k, z) for x, y in ((-.3, .1), (-.2, -.1), (0, -.2), (.2, -.1), (.3, .1), (0, .16))] for z, k in ((-1.95, .8), (-2.14, 1.0), (-2.24, .7))])
    for s in (-1, 1):
        crack(nose, [face], [(0, 2.88), (4 * s, 2.8), (9 * s, 2.79), (14 * s, 2.87)], .1)

    # EARS: chopped discs, pink inside, a tuft behind.
    base = v(1.3, 4.35, -.05)
    ear, inner, back = Mesh("EarR", INK, on_head=True, pivot=base), Mesh("EarRGlow", PINK, "Neon", on_head=True, pivot=base), Mesh("EarRMid", INK_TOP, on_head=True, pivot=base)
    n = unit(v(.3, .1, -1)); a = unit(v(.62, .8, .1)); a = unit(a - n * np.dot(a, n)); r = np.cross(a, n)
    disc = [(-.62, -.35), (-.78, .3), (-.5, .86), (.02, 1.08), (.54, .84), (.76, .26), (.6, -.35)]
    ear.plate((base, r, a, n), disc, -.3, .2, .8)
    inner.plate((base, r, a, n), [(x * .56, y * .6 + .1) for x, y in disc], .1, .24, .85)
    for x, y, tip in ((-.36, .3, -.8), (.36, .3, .8), (0, .1, 0)):
        q = base + r * x + a * y - n * .22
        back.horn([q, q + a * .4 - n * .24, q + a * .95 + r * tip * .3 - n * .2], [.5, .62, 0], .18, -n)
    for m in (ear, inner, back):
        parts.pair(m)

    # CREST: a swept tuft with one glowing lock.
    glow = parts("CrestGlow", PINK, "Neon", on_head=True)
    for x, z, dx, tall, mesh, w in ((-.32, -.5, -.3, .62, ruff, .5), (.0, -.75, .3, .85, head, .62), (.4, -.4, .62, .62, glow, .42), (.05, .0, .15, .7, ruff, .6)):
        q = v(x, 4.55, z)
        mesh.horn([q, q + v(dx * .3, .4, .05), q + v(dx, .3 + tall, .42)], [w * .8, w, 0], .24, v(0, .2, -1))
    return drop(parts)
