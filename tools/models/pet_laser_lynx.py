"""Laser Lynx: a prowling cat with glowing stripes, laser goggles and blades of light.   python tools/models/pet_kit.py laser_lynx"""
import numpy as np

from pet_circuit_owl import pad, strip
from pet_clover_fox import bib, curve, flare, unit
from pet_kit import Parts, drop, eyes, feather, hit, radial, ring
from pet_magma_dragon import surface
from sculpt import Mesh, v

NAME = "Laser Lynx"
GIANT = True
DARK, PURPLE, VIOLET, LILAC = (58, 34, 112), (138, 76, 230), (184, 126, 255), (244, 232, 255)
GLOW = (255, 52, 92)
X, Y, Z = np.eye(3)
# The head is sculpted round the origin at the chick's size, then grown and moved.
NECK, HEAD_AT, HEAD_SIZE = v(0, 2.3, 0), v(0, .62, -2.15), 1.22


def lock(mesh, at, out, flow, length, width, thick, lift, blunt=.8, sink=.12):
    """A pointed tuft of fur that leaves the skin at `at` and follows `flow`."""
    out = unit(out); flow = unit(flow - out * np.dot(flow, out))
    root = at - out * sink
    mesh.horn([root, root + flow * length * .42 + out * (lift * .6 + .1), root + flow * length + out * lift], [width * blunt, width, 0], thick, out)


def build():
    parts = Parts()

    # BODY: low at the shoulders, high at the hips, ready to pounce.
    spine = [(0, 2.95, -1.75), (0, 2.5, -1.0), (0, 2.6, .2), (0, 3.0, 1.45), (0, 2.95, 2.25)]
    body, top, ridge = parts("Body", PURPLE), parts("BodyTop", VIOLET), parts("Ridge", DARK)
    core = [(0, .6, .6), (.6, 1.05, .98), (1.1, 1.22, 1.1), (2.0, 1.06, .92), (2.9, 1.16, 1.02), (3.5, .92, .84), (4, .4, .4)]
    body.skin([[curve(spine, t) + X * np.cos(a) * w * (1 + .06 * (i % 2)) + Y * np.sin(a) * h for i, a in enumerate(np.arange(8) * np.pi / 4 + .39)] for t, w, h in core])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    def clock(degrees, s=1):
        a = np.radians(degrees)
        return v(np.sin(a) * s, np.cos(a), 0)
    def on(t, degrees, s=1):
        out = clock(degrees, s)
        return surface(trunk, curve(spine, t), out), out
    def coat(mesh, a, b, c, w, h, teeth, cut, turn):
        flare(mesh, [(curve(spine, a), X, Y, w * .62, h * .62), (curve(spine, b), X, Y, w, h), (curve(spine, c), X, Y, w * 1.1, h * 1.1)], teeth, cut, turn)
    coat(body, .2, .95, 1.45, 1.4, 1.26, 9, .5, np.pi / 2)
    coat(top, -.0, .55, 1.0, 1.36, 1.28, 8, .46, np.pi / 2 + .3)
    # Rump and flanks: rows of tufts, then a dark mane down the spine.
    for t, angles, mesh in ((3.35, (28, 62, 96, 130), body), (2.95, (45, 80, 112), top)):
        for a in angles:
            for s in (-1, 1):
                lock(mesh, *on(t, a, s), v(0, -.1, 1), 1.05, .72, .2, .3)
    for k, t in enumerate((1.5, 1.95, 2.4, 2.85, 3.3)):
        at, out = on(t, 0)
        lock(ridge, at, out, v(0, .1, 1), 1.15, .72, .26, .5 + .08 * (k % 2))
        for s in (-1, 1):
            lock(ridge, *on(t + .1, 24, s), v(.1 * s, 0, 1), .95, .5, .2, .24)
    for t in (1.6, 2.1, 2.55):
        for a, mesh in ((102, body), (66, top)):
            for s in (-1, 1):
                lock(mesh, *on(t, a, s), v(0, -.25, 1), 1.0, .74, .2, .28)

    # BIB: pale tiers on the chest, tufts hanging from the belly.
    belly = parts("Belly", LILAC)
    for y, hem, span, points, cut, out in ((2.2, 1.35, 46, 3, .34, .3), (2.6, 1.75, 58, 4, .34, .46), (3.0, 2.2, 62, 4, .34, .62)):
        bib(belly, trunk + [top], v(0, 0, -1.0), y, hem, span, points, cut, out)
    for t in (1.5, 2.0, 2.5, 2.95):
        for a in (150, 210):
            lock(belly, *on(t, a), v(0, -.2, 1), .95, .7, .2, .42)

    # SHOULDER BLADES of light: dark crystal with a burning edge.
    pivot = v(.85, 3.1, -.35)
    wing, edge = Mesh("WingR", DARK, pivot=pivot), Mesh("WingRGlow", GLOW, "Neon", pivot=pivot)
    for a, splay, length, width, z in ((66, .62, 3.2, 1.0, -.05), (36, .95, 3.5, 1.05, .3), (8, 1.05, 3.0, .92, .6)):
        way = unit(v(splay, np.sin(np.radians(a)), np.cos(np.radians(a)))); o = pivot + v(.1, -.05, z)
        face = v(1, -.1, -1)
        path = lambda k0, k1: [o + way * length * k + v(0, .5, 0) * k * k for k in (k0, .3, .62, k1)]
        edge.horn(path(.06, 1.08), [width * .8, width * 1.2, width * 1.0, 0], .1, face)
        wing.horn(path(-.12, .88), [width * .8, width, width * .8, 0], .26, face)
    wing.horn([pivot + v(-.3, -.35, -.45), pivot + v(.25, .15, .1), pivot + v(.4, .1, 1.1)], [.8, 1.0, 0], .3, v(1, .6, -.2))

    # LEGS: furry thighs over pale snowshoe paws.
    def leg(name, x, z, high, wide, thigh, back):
        at = v(x, high, z)
        upper, paw = Mesh(name, PURPLE, pivot=at), Mesh(name + "Low", LILAC, pivot=at)
        flare(upper, [(at + Y * .4, X, Z, wide * .7, wide * .8), (at - Y * .2, X, Z, wide * thigh, wide * thigh * 1.25), (v(x + .04, 1.15, z + back * .6), X, Z, wide * .92, wide * 1.0)], 6, .38, np.pi / 2)
        for a, y in ((60, .1), (100, .1), (140, .1)):
            d = radial(a)
            lock(upper, at + d * wide * thigh * v(1, 0, 1.2) - Y * (.1 + y), d, -Y + Z * .35, 1.05, .62, .2, .26)
        def loop(y, w, front, rear, dz=0.):
            return [v(x + .04 + a * w, y, z + dz + (b * front if b < 0 else b * rear)) for a, b in ((-.45, -1), (.45, -1), (1, -.4), (1, .45), (.5, 1), (-.5, 1), (-1, .45), (-1, -.4))]
        paw.skin([loop(0, wide * 1.12, .7, .52), loop(.34, wide * 1.2, .74, .56), loop(.64, wide * .86, .5, .5), loop(1.0, wide * .72, .42, .44, back * .5), loop(1.6, wide * .74, .44, .46, back * .7)])
        claws = Mesh(name + ("Claw" if z < 0 else "Glow"), GLOW, "Neon", pivot=at)
        for dx, turn, reach in ((-.78, -20, .4), (-.27, -6, .54), (.27, 6, .54), (.78, 20, .4)):
            d = radial(turn); r = v(-d[2], 0, d[0]) * wide * .3
            p = v(x + .04 + dx * wide, 0, z - .46)
            def knuckle(q, k, high):
                return [q - r * k, q + r * k, q + r * k * .9 + Y * high * .6, q + Y * high, q - r * k * .9 + Y * high * .6]
            paw.skin([knuckle(p, .9, .46), knuckle(p + d * reach * .6, 1.08, .48), knuckle(p + d * reach, .6, .24)])
            if z < 0:
                claws.horn([p + d * reach * .7 + Y * .22, p + d * (reach + .16) + Y * .28, p + d * (reach + .52) + Y * .03], [.17, .22, 0], .14, Y)
        if z > 0:
            # Three slashes wrapped round the haunch.
            for y, long in ((.42, .8), (.05, .95), (-.32, .75)):
                spots = [surface([upper], at + Y * (y - .1), radial(a)) + radial(a) * .05 + Y * (.28 - .5 * k * (1 - k)) for k, a in ((k, 90 + 75 * long * (k * 2 - 1)) for k in np.linspace(0, 1, 5))]
                claws.horn(spots, [.08, .26, .32, .24, 0], .12, X)
        for m in (upper, paw, claws):
            parts.pair(m)
    leg("LegFR", .86, -1.05, 2.2, .56, 1.18, .05)
    leg("LegBR", .96, 1.55, 2.6, .58, 1.5, .28)

    # TAIL: a thick bob, dark at the end, with a laser tip.
    pivot = v(0, 3.15, 1.9)
    line = [(0, 3.05, 1.6), (0, 3.45, 2.6), (0, 4.4, 3.25), (0, 5.8, 3.3)]
    def frame(t, r):
        a = unit(curve(line, min(t + .05, 3)) - curve(line, max(t - .05, 0)))
        return curve(line, t), X, np.cross(a, X), r, r * .95
    tail, tail_low, tail_glow = parts("Tail", VIOLET, pivot=pivot), parts("TailLow", DARK, pivot=pivot), parts("TailGlow", GLOW, "Neon", pivot=pivot)
    flare(tail, [frame(.0, .42), frame(.55, .74), frame(.95, .8)], 7, .45, np.pi / 2)
    flare(tail, [frame(.6, .5), frame(1.2, .9), frame(1.7, .98)], 7, .5, np.pi / 2 + .4)
    flare(tail_low, [frame(1.3, .5), frame(1.95, .84), frame(2.25, .7)], 6, .6, np.pi / 2)
    tail_glow.horn([curve(line, 1.9), curve(line, 2.45), curve(line, 3) + Y * .1], [.5, .72, 0], .34, Z)

    # HEAD, round the origin for now.
    first = len(parts)
    head = parts("Head", PURPLE, on_head=True)
    head.loft([ring(2.2, .8, .72, .7), ring(2.5, 1.4, 1.12, 1.06, lift=[-.05, -.1, .12, -.04, -.1]), ring(3.0, 1.74, 1.24, 1.26, lift=[.02, -.14, .1, -.12, .1]),
               ring(3.65, 1.62, 1.22, 1.26, lift=[.06, .1, -.1, .12, -.1]), ring(4.2, 1.22, .98, 1.02, lift=[.0, .06, -.04, .08, 0]), ring(4.42, .62, .5, .56)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    mask, dark = parts("Mask", LILAC, on_head=True), parts("HeadDark", DARK, on_head=True)
    ruff, beam = parts("Ruff", VIOLET, on_head=True), parts("HeadGlow", GLOW, "Neon", on_head=True)
    # MUZZLE: two broad whisker pads, a chin and a short bridge.
    for s in (-1, 1):
        pads = lambda z, k, dy=0.: [v((.33 + x * k) * s, 2.62 + dy + y * k, z) for x, y in ((-.4, .3), (-.42, -.1), (-.1, -.38), (.32, -.3), (.52, .02), (.24, .4))]
        mask.skin([pads(-.95, 1.12), pads(-1.5, 1.08), pads(-1.76, .74, .02)])
        beam.horn([v(.55 * s, 2.68, -1.45), v(1.3 * s, 2.86, -1.62), v(2.5 * s, 3.2, -1.3)], [.12, .17, 0], .09, v(0, .3, -1))
        beam.horn([v(.55 * s, 2.52, -1.45), v(1.3 * s, 2.44, -1.6), v(2.35 * s, 2.42, -1.35)], [.12, .16, 0], .09, v(0, .3, -1))
    mask.skin([[v(x * k, 2.26 + y * k, z) for x, y in ((-.4, .1), (-.24, -.2), (.24, -.2), (.4, .1), (0, .24))] for z, k in ((-.95, 1.05), (-1.4, .9), (-1.6, .55))])
    head.horn([v(0, 3.6, -1.05), v(0, 3.1, -1.4), v(0, 2.86, -1.78)], [.5, .5, .32], .16, v(0, 1, -.5))
    dark.skin([[v(x * k, 2.84 + y * k, z) for x, y in ((-.27, .1), (-.18, -.06), (0, -.2), (.18, -.06), (.27, .1), (0, .18))] for z, k in ((-1.66, .8), (-1.84, 1.05), (-1.98, .7))])
    eyes(parts, skull, (.79, 3.22, -1.12), 25, 1.08, rim=LILAC, iris=(214, 20, 84), light=(255, 150, 96))
    rim = next(m for m in parts if m.name == "EyeRim")
    mask.tris += rim.tris
    parts.remove(rim)
    # Cat's eyeliner: a slanting lid that runs out into the fur.
    for s in (-1, 1):
        dark.horn([v(.12 * s, 3.42, -1.22), v(.62 * s, 3.88, -1.5), v(1.28 * s, 3.84, -1.0), v(2.1 * s, 4.16, -.45)], [.16, .26, .3, 0], .2, v(.45 * s, .3, -1))
        dark.horn([v(1.2 * s, 2.92, -1.0), v(1.55 * s, 2.98, -.85), v(2.1 * s, 3.16, -.35)], [.2, .3, 0], .14, v(.8 * s, 0, -1))

    # RUFF: long sideburns that hang past the chin, pale over dark, with banded tufts behind.
    for s in (-1, 1):
        for a, y, dx, dy, length, width, lift in ((52, 2.72, .5, -1., 1.35, .74, .34), (68, 2.9, .75, -1., 1.75, .86, .5), (86, 3.12, 1.0, -.8, 1.7, .84, .55)):
            feather(mask, skull, a * s, y, v(dx * s, dy, .1), length, width, .24, lift, blunt=.85)
        for a, y, dx, dy, length, width, lift in ((80, 2.7, .7, -1., 1.75, .8, .3), (100, 3.0, 1., -.7, 1.8, .8, .5), (102, 3.4, 1.1, -.25, 1.55, .72, .45)):
            feather(dark, skull, a * s, y, v(dx * s, dy, .5), length, width, .22, lift, blunt=.8)
        for a, y, dx, dy, length, width, lift in ((116, 3.0, .8, -.8, 1.6, .84, .5), (122, 3.6, .8, -.35, 1.5, .8, .42)):
            feather(ruff, skull, a * s, y, v(dx * s, dy, .9), length, width, .24, lift, blunt=.8)
        feather(head, skull, 146 * s, 3.3, v(.35 * s, -1, .2), 1.35, .95, .26, .5, blunt=.8)
        feather(ruff, skull, 160 * s, 2.8, v(.15 * s, -1, .2), 1.2, .95, .26, .5, blunt=.8)
    feather(ruff, skull, 180, 3.7, v(0, -1, .2), 1.3, 1.0, .26, .5, blunt=.8)

    # GOGGLES pushed up on the forehead, with their strap round the back.
    def band(degrees, y, off):
        d = radial(degrees)
        n = unit(d + v(0, .5, 0))
        return hit(skull, d * 6 + v(0, y, 0), -d) + n * off, n
    def wrap(mesh, spots, width, high, off=0.):
        got = [band(a, y, off) for a, y in spots]
        strip(mesh, [p for p, _ in got], [n for _, n in got], width, high, .2)
    shine = next(m for m in parts if m.name == "Glint")
    for s in (-1, 1):
        N = unit(radial(24 * s) + v(0, .34, 0)); R = unit(np.cross(N, Y)); R = R if R[0] * s > 0 else -R
        U = np.cross(R, N) * s; U = U if U[1] > 0 else -U
        f = (v(0, 4.16, -1.16), R, U, N)
        dark.plate(f, [(-.08, -.1), (-.08, .34), (.62, .46), (1.28, .42), (1.5, .08), (1.26, -.32), (.52, -.34)], -1.0, .16, .92)
        beam.plate(f, [(.1, -.02), (.1, .24), (.64, .34), (1.18, .3), (1.32, .07), (1.14, -.2), (.54, -.22)], 0, .24, .92)
        shine.plate(f, [(.72, .22), (.92, .22), (.74, -.1), (.54, -.1)], .1, .27, .9)
    wrap(dark, [(a, 3.96 + .1 * (1 - np.cos(np.radians(a - 74) * 360 / 212)) / 2) for a in np.linspace(66, 294, 9)], .3, .14)
    # EARS: broad cups with long dark tufts that end in light.
    base, tip = v(1.02, 3.9, .15), v(1.86, 5.65, .2)
    ear, tuft = Mesh("EarR", PURPLE, on_head=True, pivot=base), Mesh("EarRLow", DARK, on_head=True, pivot=base)
    A = unit(tip - base); F = unit(v(.3, .1, -1) - A * np.dot(v(.3, .1, -1), A)); S = np.cross(A, F); S = S if S[0] > 0 else -S
    L = np.linalg.norm(tip - base)
    def cup(t, w, d):
        c = base + A * L * t
        return [c + S * x * w + F * z * d for x, z in ((-1, .5), (-.4, .1), (.4, .1), (1, .5), (.5, -.6), (0, -1), (-.5, -.6))]
    ear.skin([cup(-.16, .74, .36), cup(.3, .92, .42), cup(.7, .54, .3), [tip] * 7])
    tuft.horn([base + F * .02, base + A * L * .42 + F * .14, base + A * L * .92 + F * .08], [.7, .84, 0], .12, F)
    for start, side, length, width in ((-.7, .0, 1.08, .52), (-.8, .34, .85, .46), (-.8, -.3, .75, .42)):
        c = tip + A * start + S * side * .6
        tuft.horn([c, c + A * (.45 + length * .3) + S * side * .4, c + A * (.4 + length) + S * (side + .16) * 1.1], [width * .9, width, 0], .26, F)
    ear.horn([base - F * .2 - S * .3, base + A * .7 - F * .55 - S * .3, base + A * 1.35 - F * .5 - S * .2], [.6, .7, 0], .24, -F)
    for m in (wing, edge, ear, tuft):
        parts.pair(m)

    for m in parts:
        if m.on_head:
            m.tris = [(t - NECK) * HEAD_SIZE + NECK + HEAD_AT for t in m.tris]
            if m.pivot is not None:
                m.pivot = (m.pivot - NECK) * HEAD_SIZE + NECK + HEAD_AT
    return drop(parts)
