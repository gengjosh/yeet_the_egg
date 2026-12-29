"""Puddle Pup: soaked to the skin, wearing the splash as a collar.   python tools/models/pet_kit.py puddle_pup"""
import numpy as np

from pet_clover_fox import bib, curve, flare, unit
from pet_kit import Parts, crack, drop, eyes, feather, hit, radial, ring
from pet_magma_dragon import surface
from sculpt import Mesh, v

NAME = "Puddle Pup"
FOAM, SKY, BLUE, DEEP, NAVY = (232, 249, 255), (158, 222, 255), (74, 164, 250), (36, 108, 222), (32, 66, 160)
AQUA, NOSE, TONGUE = (104, 244, 242), (30, 34, 84), (255, 122, 150)
X, Y, Z = v(1, 0, 0), v(0, 1, 0), v(0, 0, 1)
# The head is sculpted round the origin like the chick's, then grown, cocked to one side and moved.
NECK, HEAD_AT, HEAD_SIZE, COCK = v(0, 2.3, 0), v(0, .52, -1.0), 1.12, 7


def bead(mesh, top, down, wide, n=5, turn=0.):
    """A drop of water: a point at `top`, fat towards the other end."""
    top, down = np.asarray(top, float), np.asarray(down, float)
    a = unit(np.cross(down, v(.31, .2, 1))); b = unit(np.cross(down, a))
    loop = lambda k, r: [top + down * k + (a * np.cos(t) * (1.1 if i % 2 else .92) + b * np.sin(t)) * r * wide for i, t in enumerate(turn + np.arange(n) * 2 * np.pi / n)]
    mesh.skin([[top] * n, loop(.42, .3), loop(.74, .5), loop(.94, .34), loop(1., .12)])


def build():
    parts = Parts()

    # BODY: a play bow, chest low and rump high.
    spine = [(0, 1.78, -1.25), (0, 1.86, -.55), (0, 2.02, .2), (0, 2.2, .9), (0, 2.2, 1.5)]
    under = parts("BodyLow", DEEP)
    under.skin([[curve(spine, t) + X * np.cos(a) * w * (1 + .05 * (i % 2)) + Y * np.sin(a) * h for i, a in enumerate(np.arange(8) * np.pi / 4 + .39)]
                for t, w, h in ((0, .5, .5), (.6, .96, .86), (1.5, 1.02, .88), (2.5, 1.0, .84), (3.4, .84, .74), (4, .4, .4))])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(under.tris)
    low, body, top = under, parts("Body", BLUE), parts("BodyTop", SKY)

    def lock(mesh, t, degrees, length, width, thick, lift, sway=.35):
        """Wet fur hangs: every lock runs down the flank and ends in a drip."""
        for s in ((-1, 1) if degrees else (1,)):
            a, o = np.radians(degrees), curve(spine, t)
            out = v(np.sin(a) * s, np.cos(a), 0)
            at = surface(trunk, o, out)
            flow = v(np.cos(a) * s, -np.sin(a), sway) if degrees else v(0, 0, 1)
            flow = unit(flow)
            root = at - out * .1
            mesh.horn([root, root + flow * length * .3 + out * lift * .8, root + flow * length * .7 + out * lift - Y * .1, root + flow * length + out * lift * .4 - Y * .25], [width * .7, width, width * .62, 0], thick, out)
    for t in (.6, 1.5, 2.3, 3.1):
        lock(low, t, 98, .9, .8, .2, .22)
    for t in (1.5, 2.1, 2.7, 3.3):
        lock(body, t, 62, 1.1, .82, .26, .38)
    for t in (1.5, 2.2, 2.9):
        lock(top, t, 20, 1.0, .78, .24, .42)
    for t in (1.6, 2.6):
        lock(body, t, 0, 1.05, .6, .34, .4)

    # BIB
    belly = parts("Belly", FOAM)
    for y1, hem, span, points, cut, out in ((1.75, 1.14, 44, 2, .26, .26), (2.1, 1.4, 56, 3, .28, .42)):
        bib(belly, [under], v(0, 0, -.35), y1, hem, span, points, cut, out)

    # COLLAR: the crown a stone makes in water, frozen round its neck.
    splash, crest = parts("Splash", AQUA), parts("SplashTop", FOAM)
    o, N = v(0, 1.62, -.78), unit(v(0, 1, .1))  # a little higher in front
    F = unit(np.cross(X, N))
    def crown(mesh, up, wide, teeth, cut, turn, uneven):
        flare(mesh, [(o + N * up, X, F, wide * .45, wide * .45), (o + N * (up + .1), X, F, wide * .84, wide * .84), (o + N * (up + .42), X, F, wide, wide)], teeth, cut, turn, uneven, .62)
    tall = (1.25, .5, .9, .4)
    crown(splash, 0, 2.2, 12, .74, .26, tall)
    crown(crest, .2, 1.72, 12, .46, 0, (.6, 1.1))
    for i in range(12):
        if tall[i % 4] > .8:
            a = .26 + np.pi * i / 6
            d = X * np.cos(a) + F * np.sin(a)
            if -.6 < d[2] < .8:  # not in front of the face, nor where the back is
                bead(crest, o + N * (.9 + .74 * tall[i % 4]) + d * 2.52, -N * .6 - d * .1, .5)

    under.loft([ring(1.9, .7, .6, .6, -.85), ring(2.5, .78, .66, .66, -.9), ring(3.1, .6, .5, .5, -1.0)])  # neck

    # LEGS: short and thick, with paws two sizes too big, still dripping.
    def leg(name, x, z, top_y, wide, thigh, ahead):
        at = v(x, top_y, z)
        upper, paw = Mesh(name, BLUE if z < 0 else DEEP, pivot=at), Mesh(name + "Low", NAVY, pivot=at)
        flare(upper, [(at + Y * .25, X, Z, wide * .6, wide * .6), (at - Y * .15, X, Z, wide * thigh, wide * thigh * 1.2), (v(x, .84, z + ahead * .7), X, Z, wide * .84, wide * .9)], 6, .24, np.pi / 2)
        def loop(y, w, front, back, dz):
            return [v(x + a * w, y, z + dz + (b * front if b < 0 else b * back)) for a, b in ((-.5, -1), (.5, -1), (1, -.35), (.95, .5), (.5, 1), (-.5, 1), (-.95, .5), (-1, -.35))]
        paw.skin([loop(0, wide * 1.2, .66, .54, ahead), loop(.28, wide * 1.24, .72, .56, ahead), loop(.52, wide * .95, .5, .48, ahead), loop(1.3, wide * .7, .4, .4, 0)])
        for dx, turn, reach in ((-.74, -18, .44), (0, 0, .56), (.74, 18, .44)):
            d = radial(turn); r = v(-d[2], 0, d[0]) * wide * .42
            p = v(x + dx * wide, 0, z + ahead - .42)
            paw.skin([[q - r * k, q + r * k, q + r * k * .9 + Y * h * .6, q + Y * h, q - r * k * .9 + Y * h * .6] for q, k, h in ((p, .9, .46), (p + d * reach * .65, 1.05, .46), (p + d * reach, .6, .22))])
        for m in (upper, paw):
            parts.pair(m)
    leg("LegFR", .74, -.72, 1.5, .52, 1.1, -.24)
    leg("LegBR", .8, 1.0, 1.85, .56, 1.42, 0.)

    # TAIL: a breaking wave, held high, foam on its crest.
    pivot = v(0, 2.3, 1.25)
    tail, tail_low, foam = parts("Tail", BLUE, pivot=pivot), parts("TailLow", DEEP, pivot=pivot), parts("TailTip", FOAM, pivot=pivot)
    line = [(0, 2.25, .9), (.05, 2.6, 1.9), (.1, 3.5, 2.5), (.05, 4.5, 2.35), (-.05, 4.95, 1.65), (-.1, 4.5, 1.2)]
    def frame(t):
        A = unit(curve(line, min(t + .06, 5)) - curve(line, max(t - .06, 0)))
        out = unit(np.cross(A, X)); out = out if np.dot(out, curve(line, t) - v(0, 3.6, 1.3)) > 0 else -out
        return curve(line, t), out, A
    rings = []
    for t, w, h in ((0, .34, .3), (1, .5, .4), (2, .62, .42), (3, .6, .36), (4, .44, .26), (4.6, .24, .16), (5, 0, 0)):
        c, out, _ = frame(t)
        rings.append([c + X * a * w + out * b * h for a, b in ((-1, .1), (-.5, .75), (0, 1.1), (.5, .75), (1, .1), (.55, -.6), (-.55, -.6))])
    tail.skin(rings)
    # Ripples of fur up its back, darkest at the root.
    for mesh, t0, t1, x, w in ((tail_low, .3, 1.7, -.34, .56), (tail_low, .3, 1.7, .34, .56), (tail_low, .4, 2.0, 0, .6), (tail, 1.3, 2.7, -.42, .56), (tail, 1.3, 2.7, .42, .56), (tail, 1.4, 3.0, 0, .62)):
        pts = []
        for t, k, off in ((t0, .8, .16), ((t0 + t1) / 2, 1.2, .52), (t1, 1.75, .74)):
            c, out, _ = frame(t); pts.append(c + X * x * k + out * off)
        mesh.horn(pts, [w * .75, w, 0], .22, frame((t0 + t1) / 2)[1] + X * x)
    for t0, t1, x, w in ((2.3, 3.9, -.44, .54), (2.3, 3.9, .44, .54), (2.6, 4.2, 0, .66), (3.4, 4.95, -.3, .5), (3.4, 4.95, .3, .5)):
        pts = []
        for t, k, off in ((t0, .8, .14), ((t0 + t1) / 2, 1.2, .5), (t1, 1.5, .62)):
            c, out, _ = frame(t); pts.append(c + X * x * k + out * off)
        foam.horn(pts, [w * .75, w, 0], .22, frame((t0 + t1) / 2)[1] + X * x)
    c = frame(4.9)[0]
    bead(foam, c + v(0, .22, 0), v(0, -.62, -.08), .46)

    # HEAD, round the origin for now.
    first = len(parts)
    head = parts("Head", BLUE, on_head=True)
    head.loft([ring(2.2, .74, .66, .6), ring(2.5, 1.32, 1.08, 1.0, lift=[-.05, -.1, .12, -.04, -.1]),
               ring(2.98, 1.6, 1.22, 1.2, lift=[.02, -.12, .1, -.12, .1]), ring(3.6, 1.5, 1.2, 1.2, lift=[.06, .1, -.08, .12, -.1]),
               ring(4.08, 1.12, .86, .92, lift=[.05, -.05, .06, -.06, .05]), ring(4.28, .6, .46, .5)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    # One eye sits in a dark patch.
    navy = dusk = parts("RuffLow", DEEP, on_head=True)
    patch_n = unit(radial(-25) + v(0, .02, 0)); R = unit(np.cross(patch_n, Y)); up = np.cross(R, patch_n); up = up if up[1] > 0 else -up
    navy.plate((v(-.8, 3.2, -1.1) + patch_n * .1, R, up, patch_n), [(-.62, -.3), (-.66, .3), (-.3, .84), (.2, .9), (.66, .5), (.7, -.2), (.36, -.66), (-.26, -.68)], -.7, .02, .9)
    eyes(parts, skull, (.76, 3.12, -1.12), 25, 1.08, rim=SKY, iris=(150, 66, 20), light=(255, 172, 84))
    # MUZZLE: broad, with hanging jowls, a big wet nose and the tongue out.
    foam_h = parts("Muzzle", FOAM, on_head=True)
    def slab(z, wide, y1, mid, y0):
        return [v(-wide * .5, y1, z), v(-wide, mid, z), v(-wide * .9, y0 + .1, z), v(-wide * .4, y0, z), v(wide * .4, y0, z), v(wide * .9, y0 + .1, z), v(wide, mid, z), v(wide * .5, y1, z)]
    foam_h.skin([slab(-.9, .7, 3.08, 2.76, 2.46), slab(-1.45, .66, 3.0, 2.76, 2.42), slab(-1.82, .52, 2.94, 2.76, 2.46), slab(-1.98, .3, 2.86, 2.74, 2.56)])
    for s in (-1, 1):  # jowls
        foam_h.skin([[v((.36 + a * k) * s, 2.5 + b * k, z) for a, b in ((-.9, .5), (.1, .95), (1.05, .5), (1, -.4), (.2, -.95), (-.8, -.55))] for z, k in ((-1.0, .3), (-1.4, .36), (-1.76, .3), (-1.92, .14))])
    foam_h.horn([v(0, 4.12, -.62), v(0, 3.62, -1.26), v(0, 2.9, -1.62)], [.34, .5, .4], .13, v(0, .3, -1))
    ink = parts("Nose", NOSE, on_head=True)
    ink.skin([[v(x * k, 2.98 + y * k, z) for x, y in ((-.34, .1), (-.24, -.12), (0, -.24), (.24, -.12), (.34, .1), (.16, .22), (-.16, .22))] for z, k in ((-1.7, .8), (-1.98, 1.05), (-2.14, .72))])
    foam_h.skin([[v(-.16 + x * k, 3.08 + y * k, z) for x, y in ((-.1, -.03), (-.02, .07), (.1, .04), (.06, -.05))] for z, k in ((-2.0, 1), (-2.15, .8))])
    ink.skin([[v(x * k, 2.3 + y * k, z) for x, y in ((-.34, .16), (-.2, -.16), (.2, -.16), (.34, .16))] for z, k in ((-1.0, 1), (-1.62, 1), (-1.72, .7))])
    foam_h.skin([[v(x * k, 2.18 + y * k, z) for x, y in ((-.36, .1), (-.2, -.16), (.2, -.16), (.36, .1), (0, .02))] for z, k in ((-.9, 1), (-1.5, 1), (-1.76, .55))])
    tongue = parts("Tongue", TONGUE, on_head=True)
    tongue.horn([v(.05, 2.34, -1.3), v(.09, 2.3, -1.8), v(.12, 2.02, -1.98), v(.13, 1.74, -1.94)], [.34, .4, .42, .2], .1, v(0, .5, -1))

    # CHEEKS and nape: soggy locks, all hanging.
    ruff = parts("Ruff", SKY, on_head=True)
    for s in (-1, 1):
        for a, y, length, w, lift in ((52, 2.8, .62, .66, .3), (76, 2.8, .72, .74, .34)):
            feather(ruff, skull, a * s, y, radial((a + 50) * s) * .55 + v(0, -.8, 0), length, w, .22, lift, blunt=.85)
        for a, y in ((112, 2.8), (150, 2.76)):
            feather(dusk, skull, a * s, y, v(.15 * s, -1, .1), 1.0, .9, .24, .4)
        feather(head, skull, 128 * s, 3.4, v(.1 * s, -1, 0), 1.05, .92, .24, .36, blunt=.75)
        feather(dusk, skull, 160 * s, 3.36, v(.05 * s, -1, 0), 1.1, .95, .24, .46, blunt=.75)
        feather(ruff, skull, 150 * s, 3.92, v(.1 * s, -1, 0), 1.05, .95, .26, .42, blunt=.75)
        # worried puppy brows
        feather(ruff if s > 0 else foam_h, skull, 13 * s, 3.88, radial(70 * s) + v(0, -.12, 0), .4, .3, .16, .1, bend=.03, blunt=.8)
    feather(dusk, skull, 180, 2.8, v(0, -1, 0), 1.05, .9, .24, .4)
    feather(ruff, skull, 180, 3.62, v(0, -1, 0), 1.15, .9, .26, .5, blunt=.75)

    # EARS: long flops that lift off the head, then hang and drip.
    base = v(1.02, 3.86, .1)
    line_e = [(.8, 3.72, .1), (1.6, 4.2, .02), (2.12, 3.72, -.12), (2.34, 3.08, -.22), (2.5, 2.42, -.34)]
    ear, ear_low, tip = (Mesh("EarR" + e, c, on_head=True, pivot=base) for e, c in (("", DEEP), ("Low", NAVY), ("Tip", SKY)))
    face = unit(v(.7, .35, -.62))
    def flap(t):
        A = unit(curve(line_e, min(t + .06, 4)) - curve(line_e, max(t - .06, 0)))
        F = unit(np.cross(A, unit(np.cross(face, A)))); F = F if np.dot(F, v(.75, .8, -.5)) > 0 else -F
        return curve(line_e, t), np.cross(A, F), F
    def cut(t, w, d):
        c, S, F = flap(t)
        return [c + S * a * w + F * b * d for a, b in ((-1, -.1), (-.5, .7), (.1, 1), (.6, .6), (1, -.15), (.5, -.7), (-.5, -.7))]
    ear.skin([cut(0, .34, .24), cut(.9, .5, .26), cut(1.8, .66, .26), cut(2.7, .74, .24), cut(3.3, .6, .2), cut(3.7, .24, .1)])
    def strand(mesh, t0, t1, x, w, off):
        pts = []
        for t, k, o_ in ((t0, .8, off * .3), ((t0 + t1) / 2, 1.1, off), (t1, 1.2, off * .9)):
            c, S, F = flap(t); pts.append(c + S * x * k + F * o_)
        mesh.horn(pts, [w * .8, w, 0], .16, flap((t0 + t1) / 2)[2])
    for t0, t1, x, w in ((2.2, 3.7, -.5, .5), (2.2, 3.7, .5, .5), (2.2, 4.0, 0, .62)):
        strand(ear_low, t0, t1, x, w, -.2)
        strand(ear, t0 - .2, t1 - .1, x, w, .3)
    for t0, t1, x, w in ((.9, 2.3, -.3, .5), (.9, 2.3, .34, .5), (1.1, 2.7, 0, .56)):
        strand(ear_low, t0, t1, x, w, .36)
    end = curve(line_e, 3.6)
    bead(tip, end + v(.02, .16, -.04), v(.08, -.72, -.06), .5)
    for m in (ear, ear_low, tip):
        parts.pair(m)

    # TUFT: a fat drop of water about to roll off, in a crown of wet curls.
    water, shine = parts("Drop", AQUA, on_head=True), foam_h
    for a, r, h in ((0, .95, .34), (72, .8, .5), (-72, .8, .5), (140, .95, .4), (-140, .95, .4)):
        d = radial(a)
        ruff.horn([v(0, 4.05, 0) + d * .2, v(0, 4.42, 0) + d * r * .62, v(0, 4.34 + h, 0) + d * r], [.5, .56, 0], .2, Y + d * .4)
    def globe(y, r, dz, turn=0.):
        return [v(np.sin(a) * r * (1.06 if i % 2 else .94), y, dz - np.cos(a) * r) for i, a in enumerate(np.arange(7) * 2 * np.pi / 7 + turn)]
    water.skin([globe(4.2, .3, 0), globe(4.42, .56, 0), globe(4.8, .66, .02), globe(5.2, .5, .1), globe(5.58, .26, .26), globe(5.84, .12, .5), [v(0, 5.92, .78)] * 7])
    for a, y, k in ((-32, 5.0, 1.), (-14, 4.66, .55), (150, 4.94, .8)):
        d = radial(a); p = hit([water], d * 4 + v(0, y, 0), -d); R = unit(np.cross(d, Y))
        shine.plate((p, R, Y, d), [(x * k, y_ * k) for x, y_ in ((-.13, -.14), (-.12, .16), (.02, .26), (.14, .08), (.1, -.16))], -.16, .06, .8)

    c, s = np.cos(np.radians(COCK)), np.sin(np.radians(COCK))
    turn = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]]) * HEAD_SIZE
    for m in parts[first:]:
        m.tris = [(t - NECK) @ turn.T + NECK + HEAD_AT for t in m.tris]
        if m.pivot is not None:
            m.pivot = turn @ (m.pivot - NECK) + NECK + HEAD_AT
    return drop(parts)
