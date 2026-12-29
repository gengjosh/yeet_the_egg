"""Scramble Cat: arched, bristling, and somebody dropped breakfast on it.   python tools/models/pet_kit.py scramble_cat"""
import numpy as np

from pet_clover_fox import bib, curve, flare, unit
from pet_kit import Parts, crack, drop, eyes, feather, hit, radial, ring
from pet_magma_dragon import STONE, surface, tube
from sculpt import Mesh, v

NAME = "Scramble Cat"
APRICOT, AMBER, RUST, TOAST = (255, 208, 122), (250, 166, 62), (224, 104, 38), (206, 128, 58)
CREAM, BUTTER, WHITE, YOLK = (255, 244, 218), (255, 226, 74), (255, 252, 244), (255, 186, 16)
PINK, INK = (255, 138, 140), (92, 38, 40)
X, Y, Z = v(1, 0, 0), v(0, 1, 0), v(0, 0, 1)
# The head is sculpted round the origin like the chick's, then grown and moved.
NECK, HEAD_AT, HEAD_SIZE = v(0, 2.3, 0), v(0, .36, -1.0), 1.12


def curd(mesh, at, out, size, k):
    """A lump of scrambled egg: six uneven sides, a fat waist and a slanted top."""
    out = unit(out); a = unit(np.cross(out, v(.3, .1, 1))); b = np.cross(out, a)
    uneven = (1.1, .86, 1.18, .92, 1.05, .8)
    loop = lambda h, r, turn: [at + out * size * h + (a * np.cos(t) + b * np.sin(t)) * size * r * uneven[(i + k) % 6] for i, t in enumerate(turn + k + np.arange(6) * np.pi / 3)]
    lean = (a * np.cos(k * 2.1) + b * np.sin(k * 2.1)) * size * .16
    mesh.skin([loop(-.3, .5, 0), loop(.12, .74, 0), loop(.42, .66, .2), [p + lean for p in loop(.68, .34, .3)]])


def build():
    parts = Parts()

    # BODY: a halloween arch, high in the middle.
    spine = [(0, 2.2, -1.2), (0, 2.42, -.55), (0, 2.72, .15), (0, 2.6, .85), (0, 2.12, 1.4)]
    body = parts("Body", APRICOT)
    body.skin([[curve(spine, t) + X * np.cos(a) * w * (1 + .05 * (i % 2)) + Y * np.sin(a) * h for i, a in enumerate(np.arange(8) * np.pi / 4 + .39)]
               for t, w, h in ((0, .5, .5), (.6, .94, .86), (1.5, .96, .84), (2.4, .96, .82), (3.3, .9, .8), (4, .44, .44))])
    # A proud chest that also fills the neck.
    body.loft([ring(1.3, .5, .5, .5, -.6), ring(1.6, .84, .72, .7, -.6), ring(2.3, .92, .82, .7, -.65), ring(3.0, .62, .5, .5, -.85)])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    low, stripe, curds, belly = parts("BodyLow", AMBER), parts("Stripes", RUST), parts("Curds", BUTTER), parts("Belly", CREAM)

    def lock(mesh, t, degrees, length, width, thick, lift, sway=.3):
        """Fur hanging down the flanks, tips flicked out."""
        for s in (-1, 1):
            a, o = np.radians(degrees), curve(spine, t)
            out = v(np.sin(a) * s, np.cos(a), 0)
            flow = unit(v(np.cos(a) * s, -np.sin(a), sway))
            root = surface(trunk, o, out) - out * .1
            mesh.horn([root, root + flow * length * .5 + out * lift * .7, root + flow * length + out * lift], [width * .8, width, 0], thick, out)
    for t in (.8, 1.5, 2.2, 2.9, 3.5):
        lock(low, t, 96, .86, .74, .22, .34)
    for t in (1.1, 1.95, 2.8):
        lock(stripe, t, 52, 1.3, .5, .28, .3, .12)
    for t in (2.9, 3.4):
        lock(body, t, 66, .95, .72, .22, .3)
    # A saddle of curds heaped along the arch.
    for k, (t, degrees, size) in enumerate(((.75, 0, .78), (1.4, 24, .8), (1.5, -26, .74), (2.05, 2, .9), (2.6, 30, .72), (2.65, -28, .8), (3.2, 4, .8), (3.7, -20, .56), (2.35, 64, .74), (2.35, -64, .74), (1.55, -70, .66), (1.55, 70, .66))):
        out = v(np.sin(np.radians(degrees)), np.cos(np.radians(degrees)), 0)
        curd(belly if k % 3 == 1 else curds, surface(trunk, curve(spine, t), out), out, size, k)
    for y1, hem, span, points, cut, out in ((1.95, 1.42, 42, 2, .28, .22), (2.3, 1.72, 56, 3, .3, .32), (2.65, 2.1, 60, 3, .28, .42)):
        bib(belly, [body], v(0, 0, -.6), y1, hem, span, points, cut, out)

    # LEGS: stiff tiptoe legs in cream socks.
    def leg(name, x, z, top, wide, thigh):
        at = v(x, top, z)
        upper, sock = Mesh(name, APRICOT if z < 0 else AMBER, pivot=at), Mesh(name + "Low", CREAM, pivot=at)
        flare(upper, [(at + Y * .25, X, Z, wide * .6, wide * .6), (at - Y * .15, X, Z, wide * thigh, wide * thigh * 1.25), (v(x, .98, z), X, Z, wide * .86, wide * .94)], 6, .3, np.pi / 2)
        def loop(y, w, front, back):
            return [v(x + a * w, y, z + (b * front if b < 0 else b * back)) for a, b in ((-.45, -1), (.45, -1), (1, -.4), (1, .45), (.5, 1), (-.5, 1), (-1, .45), (-1, -.4))]
        sock.skin([loop(0, wide * 1.02, .58, .46), loop(.3, wide * 1.08, .62, .5), loop(.56, wide * .76, .42, .4), loop(1.5, wide * .66, .36, .36)])
        for dx, turn, reach in ((-.64, -16, .36), (0, 0, .46), (.64, 16, .36)):
            d = radial(turn); r = v(-d[2], 0, d[0]) * wide * .36
            p = v(x + dx * wide, 0, z - .4)
            sock.skin([[q - r * k, q + r * k, q + r * k * .9 + Y * h * .6, q + Y * h, q - r * k * .9 + Y * h * .6] for q, k, h in ((p, .9, .38), (p + d * reach * .6, 1.05, .4), (p + d * reach, .55, .2))])
        parts.pair(upper); parts.pair(sock)
    leg("LegFR", .62, -.72, 1.75, .46, 1.1)
    leg("LegBR", .7, 1.02, 1.8, .5, 1.4)

    # TAIL: bolt upright, bent in zigzags by the fright, bristling at every corner.
    pivot = v(0, 2.2, 1.3)
    tail, bands, puff = parts("Tail", APRICOT, pivot=pivot), parts("TailLow", RUST, pivot=pivot), parts("TailTip", BUTTER, pivot=pivot)
    path = [v(0, 2.15, .85), v(-.15, 2.4, 1.8), v(.8, 3.15, 1.75), v(-.72, 3.95, 2.45), v(.82, 4.8, 2.0), v(-.35, 5.75, 2.45)]
    tube(tail, path, [.36, .46, .47, .45, .41, .32], STONE, up=v(0, .2, -1))
    for k in (1, 2, 3, 4):
        a, way = path[k], path[k + 1] - path[k]
        w = .56 - .03 * k
        tube(bands, [a + way * .24, a + way * .34, a + way * .6, a + way * .72], [w * .8, w, w * .96, w * .74], STONE, up=v(0, .2, -1))
        # Hackles on the outside of every bend.
        corner = unit(path[k] * 2 - path[k - 1] - path[k + 1])
        for lift, length in ((.04, .82),):
            tail.horn([a + Y * lift, a + corner * length * .55 + Y * (lift + .08), a + corner * length + Y * (lift + .34)], [.6, .54, 0], .34, Y)
    end = path[-1]
    for k, (d, size) in enumerate(((v(0, 1, 0), .84), (v(1, .3, .1), .62), (v(-1, .4, -.1), .66), (v(.1, .3, 1), .62), (v(-.1, .3, -1), .64))):
        curd(puff, end + unit(d) * .22 - Y * .02, d, size, k + 3)

    # HEAD, round the origin for now: wide and flat.
    first = len(parts)
    head = parts("Head", APRICOT, on_head=True)
    head.loft([ring(2.22, .74, .62, .6), ring(2.5, 1.42, 1.04, 1.0, lift=[-.05, -.1, .12, -.04, -.1]),
               ring(2.98, 1.78, 1.18, 1.16, lift=[.02, -.12, .1, -.12, .1]), ring(3.56, 1.6, 1.18, 1.18, lift=[.06, .1, -.08, .12, -.1]),
               ring(4.0, 1.16, .86, .92, lift=[.05, -.05, .06, -.06, .05]), ring(4.18, .6, .46, .5)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    eyes(parts, skull, (.82, 3.08, -1.08), 27, 1.06, rim=BUTTER, iris=(0, 134, 140), light=(96, 244, 214))
    tabby, amber = parts("HeadStripes", RUST, on_head=True), parts("RuffLow", AMBER, on_head=True)
    muzzle = parts("Muzzle", CREAM, on_head=True)
    for s in (-1, 1):
        # Sly lids, thick above the eye and flicked up at the outer end.
        n = radial(27 * s); side = v(-n[2] * s, 0, n[0] * s)
        c = v(.82 * s, 3.08, -1.08) + n * .16
        tabby.horn([c - side * .5 + Y * .5, c - side * .1 + Y * .62, c + side * .42 + Y * .5, c + side * .95 + Y * .72], [.16, .28, .26, 0], .18, n + Y * .4)
        # Cheek stripes and fluff.
        for a, y, dy, length in ((86, 3.12, .06, .8), (90, 2.72, -.1, .7)):
            feather(tabby, skull, a * s, y, radial((a + 50) * s) + v(0, dy, 0), length, .34, .2, .08, blunt=.8)
        for a, y, dy, length, w in ((54, 2.58, -.3, .8, .66), (72, 2.86, -.02, .86, .66)):
            feather(muzzle, skull, a * s, y, radial((a + 36) * s) + v(0, dy, 0), length, w, .22, .4, blunt=.85)
        for a, y in ((116, 2.7), (150, 2.7)):
            feather(amber, skull, a * s, y, v(.35 * s, -1, .1), .95, .86, .24, .42)
        for a, y in ((112, 3.3), (150, 3.4)):
            feather(head, skull, a * s, y, v(.25 * s, -1, 0), 1.0, .86, .24, .4, blunt=.75)
        feather(tabby, skull, 163 * s, 3.62, v(.1 * s, -1, 0), 1.3, .4, .26, .5, blunt=.8)
        # whisker pads and thick whiskers
        muzzle.skin([[v((.26 + a * k) * s, 2.6 + b * k, z) for a, b in ((-1, .3), (-.5, .8), (.4, .75), (1.05, .15), (.8, -.6), (-.1, -.9), (-.85, -.5))] for z, k in ((-.9, .34), (-1.3, .36), (-1.54, .27), (-1.64, .12))])
        for y, ty in ((2.68, 2.94), (2.54, 2.5)):
            muzzle.horn([v(.4 * s, y, -1.36), v(.95 * s, (y + ty) / 2 + .02, -1.62), v(1.72 * s, ty, -1.5)], [.16, .15, 0], .09, v(0, .2, -1))
    feather(amber, skull, 180, 2.74, v(0, -1, 0), 1.0, .9, .24, .4)
    feather(tabby, skull, 180, 3.4, v(0, -1, 0), 1.1, .42, .26, .5, blunt=.8)
    muzzle.skin([[v(x * k, 2.36 + y * k, z) for x, y in ((-.26, .12), (-.16, -.14), (.16, -.14), (.26, .12))] for z, k in ((-.9, 1), (-1.36, 1), (-1.5, .6))])
    dark = parts("Nose", PINK, on_head=True)
    dark.skin([[v(x * k, 2.84 + y * k, z) for x, y in ((-.2, .1), (0, -.16), (.2, .1), (0, .15))] for z, k in ((-1.3, .85), (-1.6, 1.05), (-1.72, .6))])
    dark.horn([v(.1, 2.36, -1.3), v(.12, 2.26, -1.6), v(.14, 2.08, -1.66)], [.24, .24, .12], .08, v(0, .4, -1))  # tip of the tongue

    # EARS: broad triangles set wide apart, leaving room for the egg.
    base, top = v(1.12, 3.7, .12), v(1.78, 5.05, .1)
    ear, inner, tip = (Mesh("EarR" + e, c, on_head=True, pivot=base) for e, c in (("", APRICOT), ("Belly", PINK), ("Tip", RUST)))
    A = unit(top - base); F = v(.3, .1, -1); F = unit(F - A * np.dot(F, A)); S = np.cross(A, F); S = S if S[0] > 0 else -S
    L = np.linalg.norm(top - base)
    def cup(t, w, d):
        return [base + A * L * t + S * x * w + F * z * d for x, z in ((-1, .5), (-.4, .1), (.4, .1), (1, .5), (.5, -.6), (0, -1), (-.5, -.6))]
    ear.skin([cup(-.2, .62, .34), cup(.2, .68, .36), cup(.6, .42, .26), cup(.86, .16, .1)])
    for x, t0, t1, w in ((0, .02, .74, .52), (-.28, -.05, .46, .4), (.28, -.05, .5, .4)):
        c = base + S * x + F * .08
        inner.horn([c + A * L * t0, c + A * L * (t0 + t1) / 2 + F * .1, c - S * x * .35 + A * L * t1 + F * .08], [w * .8, w, 0], .15, F)
    for x, t1, w in ((-.4, .5, .46), (.4, .56, .46), (0, .44, .56)):
        c = base + S * x * .8 - F * .16 - A * .1
        ear.horn([c, c + A * L * t1 * .5 - F * .32 + S * x * .4, c + A * L * t1 - F * .4 + S * x * .7], [w * .8, w, 0], .2, S * x - F)
    rings = [[top + A * .12] * 10]
    for k, (t, r) in enumerate(((.8, .27), (.56, .5), (.66, .2))):
        rings.append([base + A * L * (t - (.13 if i % 2 == 0 and k == 1 else 0)) + (S * np.cos(a) + F * np.sin(a) * .66) * r for i, a in enumerate(np.arange(10) * np.pi / 5)])
    tip.skin(rings)
    for m in (ear, inner, tip):
        parts.pair(m)

    # FRIED EGG, flopped over the crown: crisp edge, thick white, a proud yolk.
    egg, crisp, yolk = parts("EggWhite", WHITE, on_head=True), parts("EggCrisp", TOAST, on_head=True), parts("Yolk", YOLK, on_head=True)
    lobes = [.84, .94, 1.14, 1.02, .88, .94, .96, 1.2, 1.42, 1.3, 1.0, .86, .94, .92, 1.12, 1.1]
    n, mid = len(lobes), v(.06, 0, -.16)
    def lay(r, off, i):
        a = 2 * np.pi * i / n
        p = mid + v(np.sin(a) * 1.0, 0, -np.cos(a)) * r
        for k in range(12):  # past the rim of the head it hangs at the last height
            q = mid + (p - mid) * (1 - k * .03)
            y = hit(skull, v(q[0], 9, q[2]), -Y)
            if y is not None:
                break
        # Half draped, half stiff, so the edge stands out like a hat brim.
        return v(p[0], y[1] * .7 + 4.0 * .3 - max(0, p[2]) * .3 + off, p[2])
    def slab(mesh, grow, lift):
        loop = lambda r, off, even=0.: [lay(r * (1 if even else lobes[i]) * grow, off + lift, i) for i in range(n)]
        mesh.skin([loop(.6, -.3), loop(1.02, -.1), loop(1.16, .02), loop(1.04, .2), loop(.62, .28)])
    slab(crisp, 1.05, -.07)
    slab(egg, 1., .08)
    o = v(.04, 4.36, -.34)
    dome = lambda y, r, turn: [o + v(np.sin(a) * r * (1.05 if i % 2 else .95), y, -np.cos(a) * r) for i, a in enumerate(turn + np.arange(8) * np.pi / 4)]
    yolk.skin([dome(-.2, .56, 0), dome(.14, .68, .1), dome(.42, .54, .2), dome(.6, .24, .3)])
    N = unit(v(-.35, .75, -.55)); p = hit([yolk], o + v(0, .15, 0) + N * 3, -N); R = unit(np.cross(N, Y)); U = np.cross(R, N)
    egg.plate((p, R, U, N), [(-.16, -.05), (-.1, .1), (.06, .13), (.17, .03), (.04, -.1)], -.14, .03, .8)

    for m in parts[first:]:
        m.tris = [(t - NECK) * HEAD_SIZE + NECK + HEAD_AT for t in m.tris]
        if m.pivot is not None:
            m.pivot = (m.pivot - NECK) * HEAD_SIZE + NECK + HEAD_AT
    return drop(parts)
