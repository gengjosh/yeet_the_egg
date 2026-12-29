"""Egg Bunny: dipped its ears in the paint and hugs its cracked masterpiece.   python tools/models/pet_kit.py egg_bunny"""
import numpy as np

from pet_clover_fox import bib, curve, flare, unit
from pet_kit import Parts, crack, drop, eyes, feather, radial, ring
from sculpt import Mesh, hit, v

NAME = "Egg Bunny"
WHITE, PEARL, LILAC, DUSK = (255, 248, 252), (238, 212, 250), (208, 170, 242), (164, 122, 216)
PINK, ROSE, CREAM = (255, 160, 200), (238, 92, 150), (255, 236, 226)
BLUE, BLUE_LOW, SUN, INK = (92, 204, 255), (44, 146, 232), (255, 214, 62), (120, 44, 92)
NECK = v(0, 2.45, 0)
X, Y, Z = v(1, 0, 0), v(0, 1, 0), v(0, 0, 1)


def coat(mesh, top, mid, hem, at, wide, deep, teeth, cut, turn=0., root=.6):
    """A skirt of fur round the upright body."""
    flare(mesh, [(v(0, top, at), X, Z, wide * root, deep * root), (v(0, mid, at), X, Z, wide, deep),
                 (v(0, hem, at), X, Z, wide * 1.08, deep * 1.08)], teeth, cut, turn)


def egg(parts, at, lean):
    """Painted in zigzag bands, round the origin first so the cracks can be draped over it."""
    n = 14
    def loop(y, r, zig=0.):
        return [v(np.sin(a) * r * (1.04 if i % 2 else .97), y + zig * (1 if i % 2 else -1), np.cos(a) * r * (1.04 if i % 2 else .97)) for i, a in enumerate(np.arange(n) * 2 * np.pi / n)]
    a, b, c, d = loop(-.42, .84, .12), loop(-.08, .9, .12), loop(.24, .84, .12), loop(.56, .68, .12)
    bands = [("Egg", PINK, [loop(-1.0, .34), loop(-.8, .62), a]), ("EggSun", SUN, [a, b]), ("Arms", WHITE, [b, c]),
             ("Egg", PINK, [c, d]), ("EggSun", SUN, [d, loop(.88, .42), loop(1.08, .14)])]
    whole, pieces = Mesh("", 0), {}
    for name, color, rings in bands:
        mesh = pieces.setdefault(name, Mesh(name, color))
        mesh.loft(rings)
        whole.loft(rings, cap=(False, False))
    split = pieces.setdefault("EggCrack", Mesh("EggCrack", INK))
    crack(split, [whole], [(-34, .98), (-10, .74), (-30, .52), (4, .3), (-14, .1), (12, -.14), (2, -.36)], .17)
    crack(split, [whole], [(4, .3), (26, .36), (36, .2), (54, .26)], .12)
    crack(split, [whole], [(-30, .52), (-52, .44), (-58, .26)], .12)
    dots = pieces.setdefault("Arms", Mesh("Arms", WHITE))
    for a in (-62, 40, 92, -115):
        o = hit([whole], radial(a) * 5 + v(0, -.62, 0), -radial(a))
        N = unit(radial(a) + v(0, -.55, 0)); R = unit(np.cross(N, Y)); U = np.cross(R, N)
        dots.plate((o, R, U, N), [(-.13, -.05), (-.06, .13), (.09, .12), (.14, -.03), (.03, -.14)], -.2, .035, .8)
    c, s = np.cos(np.radians(lean)), np.sin(np.radians(lean))
    turn = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
    for m in pieces.values():
        m.tris = [t @ turn.T * 1.06 + at for t in m.tris]
        parts.append(m)


def build():
    parts = Parts()

    # BODY: a pear in three skirts of fur, dusk at the hem, white at the shoulders.
    low = parts("BodyLow", DUSK)
    low.loft([ring(.62, .62, .55, .62), ring(.95, 1.08, .92, 1.08, lift=[0, -.05, .05, 0, -.05]), ring(1.5, 1.16, .96, 1.16),
              ring(2.1, .96, .82, .92), ring(2.75, .62, .55, .6)])
    body, top = parts("Body", LILAC), parts("BodyMid", PEARL)
    coat(low, 1.5, 1.12, .82, .06, 1.24, 1.16, 9, .26, .2)
    coat(body, 2.1, 1.62, 1.24, .06, 1.27, 1.17, 9, .4, .55)
    coat(top, 2.6, 2.2, 1.84, .04, 1.16, 1.06, 9, .42, .2)
    belly = parts("Belly", WHITE)
    bib(belly, [low, body, top], v(0, 0, 0), 1.9, 1.1, 50, 3, .3, .2)
    bib(belly, [low, body, top], v(0, 0, 0), 2.5, 1.72, 62, 4, .3, .3)

    egg(parts, v(.05, 1.32, -1.92), -13)
    # ARMS hug it from both sides; the paws were in the paint too.
    arms, paws = next(m for m in parts if m.name == "Arms"), parts("Paws", BLUE)
    for s in (-1, 1):
        def slab(c, w, h):
            return [v(c[0] * s + a * w, c[1] + b * h, c[2]) for a, b in ((-1, -.3), (-.4, -1), (.5, -.9), (1, .1), (.5, .9), (-.5, 1))]
        arms.skin([slab((.92, 2.12, -.35), .3, .36), slab((1.2, 1.86, -.8), .34, .42), slab((1.3, 1.5, -1.3), .3, .34), slab((1.22, 1.42, -1.6), .22, .26)])
        arms.horn([v(1.1 * s, 2.24, -.3), v(1.5 * s, 1.94, -.5), v(1.6 * s, 1.3, -.42)], [.5, .62, 0], .2, v(s, .2, -.2))
        paws.skin([slab((1.28, 1.48, -1.36), .32, .37), slab((1.24, 1.42, -1.72), .35, .42), slab((1.14, 1.36, -2.06), .28, .34), slab((1.02, 1.34, -2.26), .16, .2)])
        for dy in (.24, -.02, -.27):
            paws.horn([v(1.12 * s, 1.36 + dy, -1.98), v(1.0 * s, 1.36 + dy, -2.38), v(.74 * s, 1.36 + dy * .9, -2.66)], [.22, .27, .14], .16, v(.5 * s, 0, -1))

    # TAIL: a cotton puff of radiating locks.
    pivot = v(0, 1.25, .95)
    tail, tail_low = parts("Tail", WHITE, pivot=pivot), parts("TailLow", PINK, pivot=pivot)
    o, axis = v(0, 1.5, 1.6), unit(v(0, .3, 1))
    U = unit(np.cross(axis, X)); U = U if U[1] > 0 else -U
    tail_low.skin([[pivot + (o - pivot) * k + (X * np.cos(a) + U * np.sin(a)) * r for a in np.arange(8) * np.pi / 4 + .3] for k, r in ((-.4, .3), (.3, .55), (1, .74), (1.6, .5))])
    for mesh, count, tilt, length, width, off in ((tail_low, 8, -.28, 1.16, .74, 0), (tail, 7, .3, 1.12, .9, .39), (tail, 5, 1.05, 1.02, .86, .1)):
        for i in range(count):
            a = off + 2 * np.pi * i / count
            d = unit((X * np.cos(a) + U * np.sin(a)) + axis * tilt)
            mesh.horn([o + d * .2, o + d * length * .74 - axis * .02, o + d * length + axis * .3], [width * .7, width, .08], .34, axis + d * .2)
    tail.horn([o, o + axis * .75, o + axis * 1.2 + U * .15], [.6, .62, 0], .3, U)

    # FEET: long hopper's feet under a furry haunch.
    pivot = v(.8, 1.0, .1)
    foot, sole = Mesh("FootR", PEARL, pivot=pivot), Mesh("FootRClaw", BLUE, pivot=pivot)
    haunch = Mesh("FootRMid", WHITE, pivot=pivot)
    way = radial(13); side = v(-way[2], 0, way[0])
    def tread(k, wide, high, base=0.):
        c = v(.86, base, .55) + way * k
        return [c + side * wide * a + Y * high * b for a, b in ((-1, 0), (1, 0), (1.05, .45), (.5, 1), (-.5, 1), (-1.05, .45))]
    foot.skin([tread(-.12, .26, .34), tread(.15, .4, .56), tread(.9, .42, .6), tread(1.42, .46, .5)])
    foot.skin([[pivot + v(a * w, y, b * w) for a, b in ((-1, -.5), (-.4, -1), (.5, -.9), (1, -.2), (.7, .8), (-.4, 1))] for y, w in ((-.72, .3), (-.3, .5), (.25, .42))])
    sole.skin([tread(1.3, .5, .55, -.01), tread(1.62, .52, .5, -.01), tread(1.8, .42, .36, -.01)])
    for x, turn, reach in ((-.32, -10, .32), (0, 0, .42), (.32, 10, .32)):
        d = radial(13 + turn); r = v(-d[2], 0, d[0]) * .19
        p = v(.86, 0, .55) + way * 1.6 + side * x
        sole.skin([[q - r * k, q + r * k, q + r * k * .8 + Y * h * .7, q + Y * h, q - r * k * .8 + Y * h * .7] for q, k, h in ((p, .9, .4), (p + d * reach * .7, 1.05, .42), (p + d * (reach + .12), .5, .18))])
    for a, y, length, w in ((58, 1.3, 1.0, .62), (92, 1.42, 1.12, .8), (128, 1.3, 1.0, .62)):
        d = radial(a); c = v(.72, y, .1) + d * .34
        haunch.horn([c, c + d * .32 - Y * length * .45, c + d * .22 - Y * length], [w * .8, w, 0], .24, d)
    for m in (foot, sole, haunch):
        parts.pair(m)

    first = len(parts)
    # HEAD: low heavy cheeks under a small flat crown.
    head = parts("Head", PEARL, on_head=True)
    head.loft([ring(2.42, .74, .66, .6), ring(2.72, 1.42, 1.12, 1.0, lift=[-.05, -.12, .1, -.04, -.1]),
               ring(3.2, 1.7, 1.28, 1.2, lift=[.02, -.12, .1, -.14, .1]), ring(3.85, 1.42, 1.22, 1.2, lift=[.06, .1, -.12, .12, -.1]),
               ring(4.36, .96, .84, .9, lift=[.05, -.05, .05, -.05, .05]), ring(4.56, .5, .42, .5)])
    eyes(parts, head, (.84, 3.42, -1.1), 29, 1.08, rim=PINK, iris=(24, 112, 220), light=(110, 222, 255))

    # MUZZLE: two puffs, a pink wedge of a nose and buck teeth.
    fluff = teeth = parts("Ruff", WHITE, on_head=True)
    for s in (-1, 1):
        def puff(z, k):
            return [v((.27 + a * k) * s, 2.86 + b * k, z) for a, b in ((-1.05, .15), (-.75, .7), (.2, .85), (1.05, .3), (1.0, -.4), (.2, -.85), (-.8, -.6))]
        fluff.skin([puff(-.9, .4), puff(-1.38, .42), puff(-1.66, .33), puff(-1.78, .16)])
        teeth.skin([[v((.12 + a * k) * s, y, z) for a, z in ((-.105, -1.74), (.13, -1.7), (.13, -1.5), (-.105, -1.5))] for y, k in ((2.7, 1), (2.3, 1), (2.23, .7))])
    nose = parts("Nose", ROSE, on_head=True)
    nose.skin([[v(x * k, 3.14 + y * k, z) for x, y in ((-.26, .1), (-.16, -.08), (0, -.24), (.16, -.08), (.26, .1), (0, .18))] for z, k in ((-1.4, .85), (-1.78, 1.0), (-1.92, .62))])
    fluff.horn([v(0, 4.3, -.75), v(0, 3.8, -1.32), v(0, 3.24, -1.55)], [.5, .5, .26], .14, v(0, .3, -1))

    # CHEEKS and nape: fluffy blades pointing down and out, never up like the fox's.
    mane, dusk = parts("RuffMid", LILAC, on_head=True), parts("RuffLow", DUSK, on_head=True)
    for s in (-1, 1):
        for a, y, dy, length, width, lift in ((52, 2.74, -.55, .95, .8, .42), (74, 3.0, -.42, 1.1, .92, .5), (84, 3.42, -.3, .85, .66, .4)):
            feather(fluff, [head], a * s, y, radial((a + 42) * s) + v(0, dy, 0), length, width, .24, lift, blunt=.85)
        for a, y, length in ((104, 3.0, 1.15), (110, 3.6, 1.1)):
            feather(mane, [head], a * s, y, radial((a + 40) * s) + v(0, -.8, 0), length, .9, .24, .42, blunt=.8)
        feather(dusk, [head], 150 * s, 2.86, v(.1 * s, -1, 0), 1.0, .95, .24, .42)
        feather(mane, [head], 158 * s, 3.5, v(.1 * s, -1, 0), 1.1, .95, .24, .36, blunt=.7)
        feather(fluff, [head], 22 * s, 4.12, radial(76 * s) + v(0, .3, 0), .6, .34, .16, .08, bend=.02, blunt=.8)
    feather(fluff, [head], 180, 4.06, v(0, -1, 0), 1.15, 1.0, .24, .32, blunt=.7)
    feather(dusk, [head], 180, 3.1, v(0, -1, 0), 1.05, .95, .24, .42)

    # EARS: long cupped spoons with dyed tips; the left one has flopped over.
    def ear(name, s, line, fold):
        base = v(*line[0]) * v(s, 1, 1)
        shell, inner, tip = (parts(n, c, on_head=True, pivot=base) for n, c in ((name, PEARL), (name + "Belly", PINK), (name + "Tip", BLUE)))
        locks = parts(name + "Low", LILAC, on_head=True, pivot=base)
        line = [v(*p) * v(s, 1, 1) for p in line]
        end = len(line) - 1
        def frame(t):
            t = t * end
            A = unit(curve(line, min(t + .06, end)) - curve(line, max(t - .06, 0)))
            F = v(.22 * s, 0, -1); F = unit(F - A * np.dot(F, A))
            return curve(line, t), np.cross(A, F), F, A
        def cup(t, w, d):
            c, S, F, _ = frame(t)
            return [c + S * a * w + F * b * d for a, b in ((-1, .55), (-.45, .1), (.45, .1), (1, .55), (.6, -.6), (0, -1), (-.6, -.6))]
        shell.skin([cup(0, .36, .3), cup(.2, .56, .36), cup(.42, .7, .4), cup(.6, .69, .36), cup(.67, .56, .28), cup(.71, .3, .12)])
        # The dye ran down in drips.
        rings = [[line[-1]] * 12]
        for k, (t, w, d) in enumerate(((.93, .3, .24), (.82, .58, .4), (.73, .74, .46), (.64, .8, .5), (.7, .4, .2))):
            loop = []
            for i in range(12):
                c, S, F, A = frame(t - (.11 * (1, .4, .8)[i // 2 % 3] if k == 3 and i % 2 == 0 else 0))
                a = np.pi * i / 6
                loop.append(c + S * np.cos(a) * w + F * np.sin(a) * d)
            rings.append(loop)
        tip.skin(rings)
        for x, t0, t1, w in ((-.24, .04, .5, .42), (.24, .04, .5, .42), (0, .1, .7, .56)):
            pts = []
            for t, k in ((t0, 1), ((t0 + t1) / 2, 1), (t1, .4)):
                c, S, F, _ = frame(t); pts.append(c + S * x * k + F * .13)
            inner.horn(pts, [w * .7, w, 0], .15, F)
        for x, t0, t1, w in ((-.4, .06, .5, .5), (.4, .1, .56, .5), (0, .02, .42, .62), (0, .3, .74, .6)):
            pts = []
            for t, k, off in ((t0, .8, .18), ((t0 + t1) / 2, 1.2, .5), (t1, 1.5, .56)):
                c, S, F, _ = frame(t); pts.append(c + S * x * k - F * off)
            locks.horn(pts, [w * .8, w, 0], .2, -frame((t0 + t1) / 2)[2] + frame(t0)[1] * x)
    ear("EarR", 1, [(.56, 4.2, .1), (.8, 5.1, .22), (1.0, 6.05, .3), (.96, 7.15, .0)], 0)
    ear("EarL", -1, [(.56, 4.2, .1), (.86, 5.25, .2), (1.4, 5.95, .1), (2.3, 5.8, -.15), (2.75, 4.75, -.35)], 1)
    # FORELOCK between the ears.
    for x, y, z, tx, ty, tz, w in ((0, 4.4, -.45, .2, 5.0, -1.15, .5), (-.1, 4.45, -.2, -.35, 5.15, -.7, .5), (.05, 4.4, .1, .25, 5.2, -.2, .5)):
        fluff.horn([v(x, y, z), v((x + tx) / 2, ty - .12, (z + tz) / 2 + .1), v(tx, ty, tz)], [w * .8, w, 0], .22, v(0, 1, -.4))
    for m in parts[first:]:  # sculpted at the chick's size, then grown from the neck
        m.tris = [(t - NECK) * 1.12 + NECK for t in m.tris]
        m.pivot = None if m.pivot is None else (m.pivot - NECK) * 1.12 + NECK
    return drop(parts)
