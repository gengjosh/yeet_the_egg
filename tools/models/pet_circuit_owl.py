"""Circuit Owl: a round horned owl whose feathers carry glowing circuit traces.   python tools/models/pet_kit.py circuit_owl"""
import numpy as np

from pet_clover_fox import bib, unit
from pet_kit import Parts, drop, eyes, feather, radial, ring
from sculpt import Mesh, hit, v

NAME = "Circuit Owl"
NAVY, INDIGO, VIOLET, PERI = (42, 40, 134), (66, 78, 214), (96, 122, 255), (146, 178, 255)
ICE, MIST = (238, 243, 255), (156, 184, 252)
GLOW, AMBER, AMBER_LOW = (60, 236, 255), (255, 170, 40), (222, 110, 20)
NECK, TILT = v(0, 2.7, 0), 9  # the curious tilt of an owl's head, in degrees


def strip(mesh, pts, normals, width, high=.07, deep=.08):
    """A circuit trace: a flat raised line through the points, with mitred bends."""
    pts, rings = [np.asarray(p, float) for p in pts], []
    normals = normals if isinstance(normals, list) else [normals] * len(pts)
    for k, (p, n) in enumerate(zip(pts, normals)):
        ways = [unit(pts[j + 1] - pts[j]) for j in (k - 1, k) if 0 <= j < len(pts) - 1]
        along = unit(sum(ways))
        side = unit(np.cross(along, n)) * width / 2 / max(.6, np.dot(along, ways[0]))
        rings.append([p - side - n * deep, p - side * .8 + n * high, p + side * .8 + n * high, p + side - n * deep])
    mesh.skin(rings)


def pad(mesh, at, normal, size, high=.1, deep=.08):
    """The solder point at the end of a trace."""
    X = unit(np.cross(normal, v(.13, 1, .07))); Y = np.cross(normal, X)
    mesh.plate((at, X, Y, normal), [(np.cos(a) * size, np.sin(a) * size) for a in np.arange(6) * np.pi / 3 + .26], -deep, high, .8)


def build():
    parts = Parts()
    down = v(0, -1, 0)

    # BODY: a heavy pear, wrapped in tiers of broad feathers.
    low = parts("BodyLow", NAVY)
    low.loft([ring(.5, .72, .66, .7), ring(.95, 1.22, 1.06, 1.12, lift=[.04, -.06, .05, -.05, .06]), ring(1.65, 1.42, 1.18, 1.24, lift=[-.05, .08, -.06, .08, -.05]),
              ring(2.35, 1.24, 1.04, 1.1), ring(3.0, .95, .8, .86)])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(low.tris)
    body, top = parts("Body", INDIGO), parts("BodyTop", VIOLET)
    for a in (100, 128, 154, 180, 206, 232, 260):
        feather(low, trunk, a, 1.35, down, .9, .84, .22, .62, blunt=.7)
    for a in (88, 116, 144, 168, 192, 216, 244, 272):
        feather(body, trunk, a, 1.85, down, .98, .8, .22, .66, blunt=.7)
    for a in (104, 130, 155, 180, 205, 230, 256):
        feather(top, trunk, a, 2.5, down, 1.0, .8, .22, .8, blunt=.8)

    # BREAST: four zigzag tiers, pale over paler.
    belly, mist = parts("Belly", ICE), parts("BellyLow", MIST)
    for mesh, y, hem, span, points, out in ((belly, 1.5, .62, 44, 3, .16), (mist, 1.95, .98, 54, 4, .2), (belly, 2.35, 1.42, 58, 3, .26), (mist, 2.75, 1.84, 62, 4, .32)):
        bib(mesh, trunk, v(0, 0, 0), y, hem, span, points, .3, out)

    # HEAD: wider than the body and flat on top.
    head = parts("Head", INDIGO, on_head=True)
    head.loft([ring(2.5, .95, .8, .85), ring(2.85, 1.6, 1.15, 1.25, lift=[-.05, -.1, .1, -.04, -.1]), ring(3.5, 1.96, 1.3, 1.42, lift=[.02, -.14, .1, -.12, .1]),
               ring(4.2, 1.8, 1.26, 1.38, lift=[.05, .1, -.1, .12, -.1]), ring(4.72, 1.24, .95, 1.05, lift=[-.08, .12, .04, .1, -.04]), ring(4.86, .6, .5, .6)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)

    # FACE: a heart of two angled plates, ringed by two tiers of small feathers.
    disc, fringe, hood = parts("Disc", ICE, on_head=True), parts("DiscRim", PERI, on_head=True), parts("Hood", NAVY, on_head=True)
    heart = [(-.1, .8), (.42, 1.22), (1.02, 1.2), (1.5, .76), (1.62, .1), (1.3, -.56), (.72, -1.02), (-.1, -1.42)]
    for s in (-1, 1):
        N, X, Y = radial(17 * s), radial(107 * s), v(0, 1, 0)
        o = v(0, 3.62, -1.46)
        disc.plate((o, X, Y, N), heart, -.5, .08, .93)
        for mesh, count, length, width, sink, lean in ((fringe, 9, .46, .46, -.06, .12), (hood, 8, .86, .62, -.24, .34)):
            for i in range(count):
                t = .55 + i * 5.9 / (count - 1); k = min(int(t), 6); f = t - k
                x, y = np.array(heart[k]) * (1 - f) + np.array(heart[k + 1]) * f
                way = unit(X * x + Y * (y + .1)) - N * lean
                root = o + X * x * .86 + Y * y * .86 + N * sink
                mesh.horn([root, root + way * (.25 + length * .4), root + way * (.25 + length)], [width * .7, width, 0], .14, N)
    eyes(parts, skull + [disc], (.82, 3.74, -1.42), 17, 1.2, rim=VIOLET, iris=(16, 112, 214), light=(86, 232, 255))

    # BROW: a white V from the beak up into the ears.
    for s in (-1, 1):
        disc.horn([v(-.04 * s, 3.92, -1.72), v(.42 * s, 4.52, -1.74), v(1.05 * s, 4.92, -1.34), v(1.86 * s, 5.16, -.62)], [.3, .42, .44, 0], .2, v(.25 * s, .35, -1))
        disc.horn([v(.1 * s, 4.2, -1.66), v(.36 * s, 4.78, -1.52), v(.72 * s, 5.3, -1.12)], [.3, .36, 0], .16, v(.2 * s, .3, -1))
    # BEAK: short, narrow and hooked.
    beak = parts("Beak", AMBER, on_head=True)
    snout = lambda z, wide, up, mid, bottom: [v(-wide, mid, z), v(-wide * .5, up, z), v(wide * .5, up, z), v(wide, mid, z), v(0, bottom, z)]
    beak.skin([snout(-1.4, .3, 3.86, 3.3, 3.0), snout(-1.86, .27, 3.66, 3.26, 3.04), snout(-2.08, .17, 3.36, 3.1, 2.94), [v(0, 2.7, -2.1)] * 5])

    # CROWN AND NAPE: broad plates, the middle ones carrying traces. The eye sockets share their colour.
    crown, lines = parts("Crown", VIOLET, on_head=True), parts("HeadCircuit", GLOW, "Neon", on_head=True)
    rim = next(m for m in parts if m.name == "EyeRim")
    crown.tris += rim.tris
    parts.remove(rim)
    for a in (112, 140, 166, 194, 220, 248):
        feather(hood, skull, a, 3.2, down, .8, .92, .26, .95, blunt=.7)
    for a in (100, 126, 153, 180, 207, 234, 260):
        feather(head, skull, a, 3.85, down, .98, .88, .26, .78, blunt=.8)
    for a in (120, 150, 180, 210, 240):
        feather(crown, skull, a, 4.55, down, 1.05, .82, .24, .56, blunt=.8)
    def over(x, z, out=.0):
        """On top of the skull."""
        return hit(skull, v(x, 9, z), down) + v(0, out, 0)
    strip(lines, [v(0, 4.5, -1.3), over(0, -.75, .06), over(0, -.3, .06)], unit(v(0, 1, -.35)), .17)
    pad(lines, over(0, -.1, .04), v(0, 1, 0), .24)
    # traces down the back of the head: a trunk and two branches
    def nape(a, y, out):
        d = radial(a)
        p = hit(skull + [crown, head], d * 6 + v(0, y, 0), -d)
        return p + d * out
    for pts in (((180, 4.66), (180, 4.3), (180, 3.9), (180, 3.5)), ((171, 4.6), (171, 4.4), (155, 4.12), (155, 3.75)), ((189, 4.6), (189, 4.4), (205, 4.12), (205, 3.75)),
                ((158, 4.6), (146, 4.45), (132, 4.2)), ((202, 4.6), (214, 4.45), (228, 4.2))):
        strip(lines, [nape(a, y, .05) for a, y in pts], [radial(a) for a, _ in pts], .11)
        pad(lines, nape(*pts[-1], .05), radial(pts[-1][0]), .16)

    # EARS: tall horned tufts of four blades, a trace up the front.
    base = v(1.12, 4.4, -.1)
    ear, ear_low, ear_glow = (Mesh("EarR" + n, c, m, on_head=True, pivot=base) for n, c, m in (("", VIOLET, "Stud"), ("Low", NAVY, "Stud"), ("Glow", GLOW, "Neon")))
    face = unit(v(.25, .1, -1))
    ear_low.horn([base + v(.0, -.3, .15), base + v(.5, .9, .2), base + v(.95, 2.35, .3)], [.8, 1.0, 0], .3, face)
    ear_low.horn([base + v(.2, -.3, .2), base + v(.85, .5, .35), base + v(1.55, 1.3, .6)], [.6, .74, 0], .24, face)
    ear.horn([base + v(-.1, -.3, -.12), base + v(.22, .72, -.12), base + v(.66, 1.75, .05)], [.66, .78, 0], .26, face)
    ear.horn([base + v(.05, -.3, .5), base + v(.4, .55, .55), base + v(.8, 1.5, .75)], [.7, .8, 0], .24, -face)
    strip(ear_glow, [base + v(-.04, -.02, -.36), base + v(.22, .66, -.42), base + v(.3, 1.02, -.32), base + v(.56, 1.42, -.16)], face, .13)

    # WINGS: folded like a cloak; long primaries under a flat cover that is the circuit board.
    pivot = v(1.12, 2.55, .05)
    N = unit(v(1, .46, -.16)); W = unit(v(0, 1, 0) - N * N[1]); U = np.cross(N, W); U = U if U[2] > 0 else -U
    P = lambda u, w, d=0.: pivot + v(.34, -.25, 0) + U * u + W * w + N * d
    wing, mid, tip, board = (Mesh("WingR" + n, c, m, pivot=pivot) for n, c, m in (("", PERI, "Stud"), ("Mid", INDIGO, "Stud"), ("Tip", NAVY, "Stud"), ("Glow", GLOW, "Neon")))
    def fan(mesh, d, blades, width):
        for i, (a, length) in enumerate(blades):
            r = np.radians(a); du, dw = np.sin(r), -np.cos(r)
            at = lambda k, e=0.: P(.1 + du * length * k, .1 + dw * length * k, d + e + (.05 if i % 2 else 0))
            mesh.horn([at(.05), at(.6), at(1, .12)], [width * .8, width, 0], .16, N)
    fan(tip, -.12, ((-10, 1.85), (10, 2.3), (30, 2.7), (50, 2.7), (70, 2.35)), .82)
    fan(mid, .06, ((-18, 1.4), (3, 1.75), (25, 2.0), (47, 2.05), (70, 1.75)), .78)
    cover = [(-.72, .2), (-.42, .62), (.2, .66), (.78, .28), (1.0, -.3), (.82, -.72), (.62, -.55), (.42, -1.0), (.18, -.7), (-.1, -1.05), (-.28, -.6), (-.58, -.66)]
    wing.plate((P(0, 0), U, W, N), cover, -.35, .28, .9)
    for pts in (((-.42, .12), (-.1, .4), (.3, .4), (.62, .08), (.62, -.2)), ((-.38, -.3), (-.12, -.05), (.2, -.05), (.36, -.22), (.36, -.55))):
        strip(board, [P(u, w, .28) for u, w in pts], N, .12, .05)
        for q in (pts[0], pts[-1]):
            pad(board, P(*q, .28), N, .15, .09)

    # TAIL: a short stepped fan.
    root = v(0, 1.35, .75)
    tail, tail_glow = parts("Tail", PERI, pivot=root), parts("TailGlow", GLOW, "Neon", pivot=root)
    for a, length, near in ((-64, 1.6, 0), (64, 1.6, 0), (-33, 2.05, .12), (33, 2.05, .12), (0, 2.35, .24)):
        # Out over the ground first, then up like an open hand, the traces on the outside.
        r = np.radians(a); out = v(np.sin(r) * .7, 0, 1); way = unit(v(np.sin(r), np.cos(r), .5)); face = unit(np.cross(np.cross(way, v(0, -.4, 1)), way))
        o = root + v(0, -.1 + near, -.2)
        low_bend = o + out * 1.15 + v(np.sin(r) * .2, -.05, near)
        at = lambda k: low_bend + way * length * k
        tail.horn([o, low_bend, at(.45) + face * .06, at(1)], [.6, .86, .96, 0], .2, face)
        strip(tail_glow, [at(-.05) + face * .19, at(.45) + face * .25, at(.8) + face * .1], face, .12)
        pad(tail_glow, at(.4) + face * .23, face, .19)

    # FEET: fluffy trousers, three stubby toes and a spur.
    hip = v(.62, 1.05, -.05)
    foot, fluff = Mesh("FootR", AMBER, pivot=hip), Mesh("FootRLow", INDIGO, pivot=hip)
    for a in range(0, 360, 60):
        d = radial(a + 25)
        fluff.horn([hip + v(0, .25, 0) + d * .1, hip + v(0, -.3, 0) + d * .42, hip + v(0, -.86, 0) + d * .42], [.4, .52, 0], .22, d)
    def slab(p, wide, high, way):
        r = v(-way[2], 0, way[0]) * wide / 2
        return [p - r, p + r, p + r * .9 + v(0, high * .6, 0), p + v(0, high, 0), p - r * .9 + v(0, high * .6, 0)]
    for a, length, wide in ((-32, .92, .4), (2, 1.04, .44), (36, .92, .4), (180, .62, .4)):
        d = radial(a); p = v(.66, -.12, -.12)
        foot.skin([slab(p, wide, .5, d), slab(p + d * length * .55, wide, .42, d), slab(p + d * length * .78, wide * .7, .3, d), [p + d * length + v(0, .03, 0)] * 5])
    foot.loft([[v(.64 + x * k, y, -.08 + z * k) for x, z in ((-.2, .2), (.2, .2), (.24, -.2), (-.18, -.24))] for y, k in ((.1, 1.2), (.7, 1.))])

    for m in (ear, ear_low, ear_glow, wing, mid, tip, board, foot, fluff):
        parts.pair(m)
    c, s = np.cos(np.radians(TILT)), np.sin(np.radians(TILT))
    turn = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
    for m in parts:
        if m.on_head:
            m.tris = [(t - NECK) @ turn.T + NECK for t in m.tris]
            if m.pivot is not None:
                m.pivot = turn @ (m.pivot - NECK) + NECK
    return drop(parts)
