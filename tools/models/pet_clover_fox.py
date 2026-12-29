"""Clover Fox: a brush tail bigger than its owner and a lucky clover behind the ear."""
import numpy as np

from pet_kit import Parts, crack, drop, eyes, feather, hit, radial, ring
from sculpt import Mesh, v

NAME = "Clover Fox"
EMBER, ORANGE, AMBER, RUST = (255, 158, 58), (255, 122, 36), (240, 94, 24), (198, 62, 22)
CREAM, SOCK = (255, 243, 220), (86, 48, 52)
LEAF, LEAF_LOW = (104, 226, 74), (30, 154, 62)

# The head is sculpted round the origin at the chick's size, then grown and moved.
HEAD_AT, HEAD_SIZE, NECK = v(0, .06, -.95), 1.17, v(0, 2.3, 0)


def unit(a):
    a = np.asarray(a, float)
    return a / np.linalg.norm(a)


def flare(mesh, frames, teeth, cut, turn=0., uneven=(1., .8, 1.08, .88), hollow=.55):
    """One tier of fur round an axis: narrow root, full belly, a hem of pointed locks.
    frames: three (middle, side, up, half width, half height); the last is the hem."""
    n, rings = teeth * 2, []
    along = unit(frames[2][0] - frames[1][0])
    for k, (c, s, u, w, h) in enumerate(frames):
        pts = []
        for i in range(n):
            a, lock = turn + 2 * np.pi * i / n, i % 2 == 0
            swell = (1.05 if lock else .92) if k else 1.
            p = c + (s * np.cos(a) * w + u * np.sin(a) * h) * swell
            if k == 2:
                p = p + along * (cut * uneven[(i // 2) % len(uneven)] if lock else -cut * .25)
            pts.append(p)
        rings.append(pts)
    c, s, u, w, h = frames[1]
    rings.append([c + (s * np.cos(turn + 2 * np.pi * i / n) * w + u * np.sin(turn + 2 * np.pi * i / n) * h) * hollow for i in range(n)])
    mesh.skin(rings)


def curve(points, t):
    """A smooth line through the points; t runs from 0 to len(points) - 1."""
    i = min(int(t), len(points) - 2)
    p = [np.asarray(points[int(np.clip(k, 0, len(points) - 1))], float) for k in (i - 1, i, i + 1, i + 2)]
    f = t - i
    return .5 * (2 * p[1] + (p[2] - p[0]) * f + (2 * p[0] - 5 * p[1] + 4 * p[2] - p[3]) * f ** 2 + (3 * p[1] - p[0] - 3 * p[2] + p[3]) * f ** 3)


def bib(mesh, under, middle, top, hem, span, points, cut, out):
    """The chick's belly tier: a sheet with a zigzag hem laid over what is under it."""
    def at(degrees, y, off):
        d = radial(degrees)
        return hit(under, middle + d * 6 + v(0, y, 0), -d) + d * off
    front, back = [], []
    for i in range(points * 2 + 1):
        a, tip = span * (i / points - 1), i % 2
        y = hem if tip else hem + cut
        front.append([at(a * .8, top, .02), at(a * .95, (top + y) / 2, out * .75 if tip else .1), at(a, y, out if tip else .1)])
        back.append([at(a * .8, top, -.12), at(a * .95, (top + y) / 2, -.12), at(a, y + .06, -.1)])
    # One closed tube from side to side.
    mesh.skin([f + b[::-1] for f, b in zip(front, back)])


def build():
    parts = Parts()

    # BODY: a deep chest and a round rump, wrapped in three tiers of swept-back fur.
    X, Y = v(1, 0, 0), v(0, 1, 0)
    spine = [(0, 2.06, -1.0), (0, 1.98, -.35), (0, 1.88, .35), (0, 1.86, .95), (0, 1.9, 1.5)]
    low = parts("BodyLow", RUST)
    core = [(0, .5, .55), (.7, .92, .9), (1.6, .94, .84), (2.6, .92, .8), (3.5, .74, .68), (4, .34, .36)]
    low.skin([[curve(spine, t) + X * np.cos(a) * w * (1 + .05 * (i % 2)) + Y * np.sin(a) * h for i, a in enumerate(np.arange(8) * np.pi / 4 + .39)] for t, w, h in core])
    body, mantle = parts("Body", ORANGE), parts("BodyTop", EMBER)
    def coat(mesh, a, b, c, w, h, teeth, cut, turn):
        flare(mesh, [(curve(spine, a), X, Y, w * .62, h * .62), (curve(spine, b), X, Y, w, h), (curve(spine, c), X, Y, w * 1.1, h * 1.1)], teeth, cut, turn)
    coat(body, 1.7, 2.55, 3.15, 1.18, .94, 7, .5, np.pi / 2)
    coat(mantle, .4, 1.2, 1.75, 1.24, 1.12, 7, .42, np.pi / 2 + np.pi / 7)

    # BIB: three cream tiers down the chest.
    belly = parts("Belly", CREAM)
    chest = [low, mantle]
    for top, hem, span, points, cut, out in ((1.75, .92, 40, 2, .3, .26), (2.15, 1.3, 56, 3, .34, .44), (2.5, 1.78, 64, 3, .32, .62)):
        bib(belly, chest, v(0, 0, -.3), top, hem, span, points, cut, out)

    # LEGS: a furry thigh whose hem hangs over a dark sock with three chunky toes.
    def leg(name, x, z, top, wide, thigh):
        at = v(x, top, z)
        upper, sock = Mesh(name, ORANGE if z < 0 else AMBER, pivot=at), Mesh(name + "Low", SOCK, pivot=at)
        Z = v(0, 0, 1)
        flare(upper, [(at + Y * .25, X, Z, wide * .6, wide * .6), (at - Y * .12, X, Z, wide * thigh, wide * thigh * 1.2),
                      (v(x, .98, z - .03), X, Z, wide * .98, wide * 1.05)], 5, .3, np.pi / 2)
        def foot(y, w, front, back):
            return [v(x + a * w, y, z + (b * front if b < 0 else b * back)) for a, b in ((-.45, -1), (.45, -1), (1, -.4), (1, .45), (.5, 1), (-.5, 1), (-1, .45), (-1, -.4))]
        sock.skin([foot(0, wide * 1.05, .62, .5), foot(.3, wide * 1.1, .66, .54), foot(.55, wide * .82, .46, .46), foot(1.3, wide * .74, .4, .42)])
        for dx, turn, reach in ((-.62, -16, .4), (0, 0, .5), (.62, 16, .4)):
            d = radial(turn); r = v(-d[2], 0, d[0]) * wide * .36
            p = v(x + dx * wide, 0, z - .42)
            def knuckle(q, k, high):
                return [q - r * k, q + r * k, q + r * k * .9 + Y * high * .6, q + Y * high, q - r * k * .9 + Y * high * .6]
            sock.skin([knuckle(p, .9, .4), knuckle(p + d * reach * .6, 1.05, .42), knuckle(p + d * reach, .55, .2)])
        parts.pair(upper); parts.pair(sock)
    leg("LegFR", .66, -.62, 1.5, .5, 1.12)
    leg("LegBR", .76, 1.0, 1.6, .54, 1.4)

    # TAIL: five overlapping tiers, dark at the root, cream at the tip, swept up and to one side.
    pivot = v(0, 1.95, 1.25)
    line = [(0, 1.9, .95), (-.1, 1.95, 1.85), (-.5, 2.5, 2.65), (-1.05, 3.55, 3.0), (-1.45, 4.7, 2.95), (-1.35, 6.3, 2.35)]
    def frame(t, r):
        a = unit(curve(line, min(t + .05, 5)) - curve(line, max(t - .05, 0)))
        s = unit(np.cross(a, v(0, .4, -1))); s = s if s[0] > 0 else -s
        return curve(line, t), s, np.cross(s, a), r * 1.06, r
    tiers = [("TailLow", RUST, .2, .9, 1.45, .4, .74, .82, 6, .5), ("Tail", AMBER, 1.0, 1.75, 2.3, .6, 1.08, 1.14, 7, .62),
             ("TailMid", ORANGE, 1.8, 2.55, 3.1, .85, 1.32, 1.34, 8, .7), ("TailBelly", EMBER, 2.6, 3.3, 3.7, 1.0, 1.32, 1.22, 7, .62)]
    for i, (name, color, a, b, c, ra, rb, rc, teeth, cut) in enumerate(tiers):
        flare(parts(name, color, pivot=pivot), [frame(a, ra), frame(b, rb), frame(c, rc)], teeth, cut, i * .4)
    tip = parts("TailTip", CREAM, pivot=pivot)
    rings = []
    for t, r in ((3.2, .8), (3.75, 1.08), (4.2, .84), (4.62, .46), (5, 0)):
        c, s, u, w, h = frame(t, r)
        rings.append([c + (s * np.cos(a) * w + u * np.sin(a) * h) * (1.1 if i % 2 else .92) for i, a in enumerate(np.arange(10) * np.pi / 5)])
    tip.skin(rings)
    for a in (.4, 1.9, 3.5, 5.0):
        c, s, u, w, h = frame(3.7, 1)
        d, high = s * np.cos(a) + u * np.sin(a), curve(line, 4.62)
        tip.horn([c + d * .6, c + d * .98 + (high - c) * .4, high + d * .4], [.7, .8, 0], .24, d)

    # HEAD, round the origin for now.
    first = len(parts)
    head = parts("Head", ORANGE, on_head=True)
    head.loft([ring(2.2, .7, .66, .6), ring(2.5, 1.3, 1.1, 1.0, lift=[-.05, -.1, .12, -.04, -.1]),
               ring(3.0, 1.72, 1.26, 1.2, lift=[.02, -.14, .1, -.12, .1]),
               ring(3.62, 1.5, 1.22, 1.2, lift=[.06, .1, -.1, .12, -.1]), ring(4.1, 1.04, .84, .9), ring(4.28, .55, .45, .5)])

    # MUZZLE: a cream wedge under an orange bridge, with a chunky dark nose.
    mask = parts("Mask", CREAM, on_head=True)
    def snout(z, wide, top, mid, low):
        return [v(-wide * .5, top, z), v(-wide, mid, z), v(-wide * .55, low, z), v(wide * .55, low, z), v(wide, mid, z), v(wide * .5, top, z)]
    mask.skin([snout(-.9, .74, 3.0, 2.6, 2.26), snout(-1.5, .56, 2.9, 2.58, 2.32), snout(-1.92, .32, 2.78, 2.6, 2.42)])
    head.horn([v(0, 3.5, -1.0), v(0, 3.08, -1.45), v(0, 2.84, -1.9)], [.5, .52, .3], .16, v(0, 1, -.5))
    dark = parts("Nose", SOCK, on_head=True)
    dark.skin([[v(x * k, 2.76 + y * k, z) for x, y in ((-.24, .12), (-.2, -.04), (0, -.2), (.2, -.04), (.24, .12), (0, .2))] for z, k in ((-1.8, .8), (-1.98, 1.05), (-2.12, .7))])

    # A lopsided little smile.
    for s in (-1, 1):
        crack(dark, [mask], [(0, 2.52), (5 * s, 2.45), (11 * s, 2.44), (18 * s, 2.52)], .1)

    # CHEEKS: cream blades from the muzzle out, then an orange ruff behind them.
    ruff, under = parts("Ruff", EMBER, on_head=True), parts("RuffLow", RUST, on_head=True)
    for s in (-1, 1):
        for a, y, way, dy, length, width, lift in ((36, 2.6, 114, -.14, 1.45, .84, .3), (56, 2.5, 136, -.34, 1.55, .96, .46), (70, 2.88, 130, -.06, 1.5, .9, .5)):
            feather(mask, [head], a * s, y, radial(way * s) + v(0, dy, 0), length, width, .22, lift, blunt=.8)
        for a, y, dy, length, width, lift in ((82, 3.28, .1, 1.3, .74, .44), (106, 2.9, -.25, 1.3, .86, .42), (124, 3.4, -.7, 1.1, .84, .3)):
            feather(ruff, [head], a * s, y, radial((a + 46) * s) + v(0, dy, 0), length, width, .24, lift, blunt=.8)
        feather(under, [head], 112 * s, 2.55, radial(150 * s) + v(0, -.7, 0), 1.0, .7, .2, .36)
        feather(under, [head], 138 * s, 2.86, v(.2 * s, -1, 0), 1.05, .95, .24, .4)
        feather(ruff, [head], 157 * s, 3.62, v(.12 * s, -1, 0), 1.15, .95, .26, .34, blunt=.7)
        # brow spots
        feather(mask, [head], 17 * s, 3.74, radial(70 * s) + v(0, .42, 0), .5, .3, .14, .06, bend=.02, blunt=.8)
    feather(under, [head], 180, 3.0, v(0, -1, 0), 1.15, 1.05, .26, .42)

    eyes(parts, head, (.77, 3.14, -1.12), 25, 1.04, rim=EMBER, iris=(20, 128, 66), light=(122, 232, 92))

    # EARS: tall cupped blades, cream fluff inside, dark tips with a zigzag hem.
    base, top = v(.86, 3.86, .1), v(1.62, 6.0, .2)
    ear, inner, tips = Mesh("EarR", ORANGE, on_head=True, pivot=base), Mesh("EarRBelly", CREAM, on_head=True, pivot=base), Mesh("EarRTip", SOCK, on_head=True, pivot=base)
    A = unit(top - base); F = unit(v(.18, .1, -1) - A * np.dot(v(.18, .1, -1), A)); S = np.cross(A, F); S = S if S[0] > 0 else -S
    L = np.linalg.norm(top - base)
    def ear_ring(t, w, d):
        c = base + A * L * t
        return [c + S * x * w + F * z * d for x, z in ((-1, .5), (-.4, .16), (.4, .16), (1, .5), (.5, -.6), (0, -1), (-.5, -.6))]
    ear.skin([ear_ring(-.1, .6, .34), ear_ring(.3, .74, .36), ear_ring(.68, .46, .25), [top] * 7])
    for x, t1, w, out in ((.5, .5, .5, .34), (.1, .34, .6, .2)):  # locks on the back of the ear
        c = base + S * x - F * .2
        ear.horn([c, c + A * L * t1 * .5 - F * .3 + S * out * .6, c + A * L * t1 - F * .36 + S * out], [w * .8, w, 0], .2, S * x - F)
    for x, t0, t1, w in ((0, .1, .76, .5), (-.3, .0, .5, .4), (.3, .0, .56, .4)):
        c = base + S * x + F * .1
        inner.horn([c + A * L * t0, c + A * L * (t0 + t1) / 2 + F * .12, c - S * x * .3 + A * L * t1 + F * .1], [w * .8, w, 0], .16, F)
    rings = [[top + A * .16] * 10]
    for k, (t, r) in enumerate(((.8, .36), (.63, .57), (.72, .2))):
        rings.append([base + A * L * (t - (.14 if i % 2 == 0 and k == 1 else 0)) + (S * np.cos(a) * 1.0 + F * np.sin(a) * .62) * r for i, a in enumerate(np.arange(10) * np.pi / 5)])
    tips.skin(rings)
    for m in (ear, inner, tips):
        parts.pair(m)

    # CREST: three locks swept back over the crown, between the ears.
    for z, y, length, w in ((-.5, 4.12, .75, .5), (-.05, 4.16, 1.0, .66), (.45, 4.0, .95, .7)):
        ruff.horn([v(0, y - .2, z), v(0, y + .22, z + length * .45), v(0, y + .24 - z * .5, z + length)], [w * .8, w, 0], .24, v(0, 1, -.3))
    # CLOVER, tucked in front of one ear.
    leaf, leaf_low = parts("Clover", LEAF, on_head=True), parts("CloverLow", LEAF_LOW, on_head=True)
    N = unit(v(-.42, .5, -.76)); R = unit(np.cross(N, Y)); U = np.cross(R, N); U = U if U[1] > 0 else -U
    o = v(-.26, 4.78, -.44)
    leaf_low.horn([v(-.1, 4.0, .05), v(-.16, 4.4, .1), o - N * .04], [.26, .24, .2], .14, v(0, .1, -1))
    heart = [(0, .02), (.3, .3), (.52, .68), (.42, 1.0), (.18, 1.06), (0, .8), (-.18, 1.06), (-.42, 1.0), (-.52, .68), (-.3, .3)]
    for k in range(4):
        a = np.radians(45 + 90 * k + 8)
        D, E = R * np.cos(a) + U * np.sin(a), -R * np.sin(a) + U * np.cos(a)
        tilt = unit(N - D * .35)
        out = unit(D - tilt * np.dot(D, tilt))
        f = (o, E, out, tilt)
        leaf_low.plate(f, heart, -.1, .07, .94)
        # A light heart on both sides, each with a dark vein.
        for way in (1, -1):
            g = (o + tilt * (.0 if way > 0 else -.03), E, out, tilt * way)
            leaf.plate(g, [(x * .74, y * .74 + .17) for x, y in heart], .02, .14, .86, dome=-.05)

    for m in parts[first:]:
        m.tris = [(t - NECK) * HEAD_SIZE + NECK + HEAD_AT for t in m.tris]
        if m.pivot is not None:
            m.pivot = (m.pivot - NECK) * HEAD_SIZE + NECK + HEAD_AT
    return drop(parts)
