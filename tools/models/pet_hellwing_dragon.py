"""Hellwing Dragon: a two-legged night wyrm in a bone mask, fire burning behind its ribs.   python tools/models/pet_kit.py hellwing_dragon"""
import numpy as np

from pet_clover_fox import curve
from pet_cosmic_stag import fit, unit
from pet_kit import Parts, eyes, radial, ring
from pet_magma_dragon import STONE, scale, surface, tube
from sculpt import Mesh, v

NAME = "Hellwing Dragon"
GIANT = True
NIGHT, WINE, CRIMSON, EMBER = (56, 28, 54), (112, 26, 54), (182, 26, 44), (240, 78, 32)
BONE, GLOW = (252, 222, 178), (255, 132, 20)
X, Y, Z = v(1, 0, 0), v(0, 1, 0), v(0, 0, 1)
# The head is sculpted round the origin at the chick's size, then grown and moved.
NECK, HEAD_AT, HEAD_SIZE = v(0, 2.3, 0), v(0, 5.0, -1.0), 1.55


def build():
    parts = Parts()

    # BODY: hunched and upright: narrow hips, a huge chest, a thick neck bent forward.
    body = parts("Body", NIGHT)
    body.loft([ring(1.5, .6, .5, .6, .8), ring(2.1, 1.15, .95, .9, .65, lift=[.05, -.08, .06, -.04, .08]), ring(2.9, 1.16, 1.0, .95, .35, lift=[-.06, .1, -.08, .1, -.06]),
               ring(3.8, 1.62, 1.32, 1.2, .05, lift=[.08, -.06, .1, -.08, .06]), ring(4.5, 1.4, 1.1, 1.15, -.1, lift=[-.05, .08, -.1, .1, 0]), ring(5.1, .95, .85, .95, -.4), ring(5.6, .8, .75, .8, -.7)])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    middle = lambda y: v(0, y, float(np.interp(y, (1.5, 2.1, 2.9, 3.8, 4.5, 5.1), (.8, .65, .35, .05, -.1, -.4))))
    def skin(y, a, off=0.):
        return surface(trunk, middle(y), radial(a)) + radial(a) * off
    # RIBS: bone hooks closing over a burning heart.
    heart, belly = parts("BodyGlow", GLOW, "Neon"), parts("Belly", BONE)
    for y, wide in ((4.05, 34), (3.55, 36), (3.05, 32), (2.55, 24)):
        for a in (-wide * .5, wide * .5):
            scale(heart, skin(y, a), radial(a), -Y, .85, .92, .1, .04, sink=.06, blunt=.9, point=.8)
    for y, span, w in ((4.3, 78, .44), (3.75, 74, .42), (3.2, 66, .38), (2.65, 56, .34)):
        for s in (-1, 1):
            line = [skin(y - .34 * (1 - k) + .14 * k, (7 + (span - 7) * k) * s, .13 - .05 * k) for k in (0, .3, .65, 1)]
            belly.horn([line[0] - Y * .22 + v(0, 0, .02)] + line[1:] + [skin(y + .32, (span + 18) * s, -.05)], [.16, w, w * .92, w * .7, 0], .2, radial(34 * s))
    for y, l in ((4.35, .75), (3.85, .75), (3.3, .72), (2.75, .8)):
        scale(belly, skin(y, 0, .1), radial(0), -Y, l, .46, .2, .06, sink=.12, blunt=.9, point=.7)
    # BACK: wine and crimson plates between a row of bone spines.
    wine, red = parts("BodyLow", WINE), parts("Scales", CRIMSON)
    for y, angles, mesh, l in ((2.35, (96, 130, 164), wine, 1.1), (2.95, (112, 146, 178), red, 1.1), (3.6, (92, 126, 160), wine, 1.2), (4.2, (108, 142, 176), red, 1.25), (4.75, (86, 122, 158), wine, 1.15), (5.2, (70, 106, 142, 178), red, 1.05)):
        for a in angles:
            for s in (-1, 1):
                scale(mesh, skin(y, a * s), radial(a * s), -Y, l, .95, .22, .3)
    for y, l in ((5.15, 1.1), (4.55, 1.5), (3.85, 1.6), (3.1, 1.35), (2.4, 1.1)):
        p = skin(y, 180)
        belly.horn([p - Z * .25 - Y * .1, p + v(0, .12, l * .42), p + v(0, l * .55, l * .9)], [.66, .6, 0], .24, X)
    # ARMS: short and strong, claws held ready in front of the ribs.
    for s in (-1, 1):
        m = v(s, 1, 1)
        tube(body, [v(1.1, 4.1, -.2) * m, v(1.75, 3.75, -.35) * m, v(2.05, 3.0, -.45) * m, v(1.85, 2.72, -1.15) * m, v(1.5, 2.85, -1.7) * m], [.5, .56, .4, .36, .3], up=v(.1, .2, -1))
        for at, l, w, mesh in ((v(1.75, 4.2, -.3), 1.15, 1.15, red), (v(1.95, 3.6, -.4), .95, .9, wine)):
            scale(mesh, at * m, v(1, .45, -.2) * m, v(.25, -1, 0) * m, l, w, .26, .2, point=.6)
        for dx, dy in ((-.24, .1), (.0, .22), (.24, .1)):
            p = v(1.5 + dx, 2.85 + dy * .6, -1.75)
            belly.horn([(p + Z * .15) * m, (p + v(-.02, .1 + dy * .3, -.42)) * m, (p + v(-.12, -.32, -.75)) * m], [.24, .28, 0], .16, v(0, .6, -1))
        belly.horn([v(2.0, 3.0, -.2) * m, v(2.2, 2.95, .25) * m, v(2.3, 3.3, .75) * m], [.4, .36, 0], .2, v(1, 0, 0) * m)

    # WINGS: a cathedral of five bones. u runs from finger to finger, w outward from the wrist.
    pivot = v(.85, 4.3, .75)
    bones, sail, hem, claw, vein = (Mesh("WingR" + n, c, m, pivot=pivot) for n, c, m in (("", NIGHT, "Stud"), ("Low", CRIMSON, "Stud"), ("Mid", EMBER, "Stud"), ("Claw", BONE, "Stud"), ("Glow", GLOW, "Neon")))
    elbow, wrist = v(2.35, 5.0, 1.75), v(3.15, 7.7, 1.5)
    tips = [v(4.3, 12.9, 1.0), v(6.7, 11.3, 1.5), v(7.7, 8.5, 2.1), v(7.0, 5.4, 2.5), v(4.8, 2.9, 2.5)]
    face = unit(np.cross(tips[1] - wrist, tips[4] - wrist)); face = face if face[2] < 0 else -face
    tube(bones, [v(.4, 4.0, .5), v(1.35, 4.35, 1.2), elbow, elbow * .5 + wrist * .5 + v(.12, 0, .05), wrist, wrist + v(.05, .4, -.05)], [.5, .5, .5, .36, .42, .2], up=v(0, 0, -1))
    def finger(tip):
        """A bone that bows forward on its way out."""
        way = tip - wrist
        return [wrist, wrist + way * .35 + face * .22, wrist + way * .7 + face * .2, tip]
    lines = [finger(t) for t in tips]
    for line, tip in zip(lines, tips):
        way = unit(tip - line[2])
        tube(bones, line[:3] + [tip], [.34, .27, .19, .08], up=-face)
        p = curve(line, 1.0)
        for q, w in ((p, .4), (line[2], .3)):  # knuckles
            tube(bones, [q - way * .22, q, q + way * .22], [w * .6, w, w * .5], up=-face, twist=.3)
        claw.horn([tip - way * .5, tip - way * .15, tip + way * .75 - face * .1], [.24, .34, 0], .24, face)
    # The last panel runs down to the hip.
    hip = v(.75, 2.6, 1.15)
    edges = lines + [[elbow, elbow * .7 + hip * .3, elbow * .35 + hip * .65, hip]]
    def panel(a, b, sag, torn):
        def at(u, w):
            p = curve(a, w * 3) * (1 - u) + curve(b, w * 3) * u
            return p - face * .5 * np.sin(np.pi * u) * w * (1.25 - w * .5)
        us = np.linspace(0, 1, 9)
        reach = [.96 - sag * np.sin(np.pi * u) ** .8 + torn.get(i, 0) for i, u in enumerate(us)]
        def sheet(mesh, levels, thick):
            """levels: functions of (i, u) that say how far out each row lies."""
            rings = []
            for i, u in enumerate(us):
                row = [at(u, level(i)) for level in levels]
                rings.append([p + face * thick for p in row] + [p - face * thick for p in row[::-1]])
            mesh.skin(rings)
        inner = lambda i: reach[i] * (.74 if i % 2 else .8)
        sheet(sail, [lambda i: .03, lambda i: inner(i) * .5, inner], .05)
        sheet(hem, [lambda i: inner(i) - .015, lambda i: reach[i]], .065)
        # A burning vein forks through the skin and shows on both sides.
        for u0, u1, w0, w1, width in ((.5, .5, .12, .72, .2), (.5, .22, .34, .66, .14), (.5, .8, .42, .7, .14)):
            pts = [at(u0 + (u1 - u0) * k / 4 + (.045 * (-1) ** k if 0 < k < 4 else 0), w0 + (w1 - w0) * k / 4) for k in range(5)]
            vein.horn(pts, [width * .7, width, width * .9, width * .7, 0], .13, face)
    for k, (a, b) in enumerate(zip(edges, edges[1:])):
        panel(a, b, (.3, .3, .3, .3, .3)[k], ({3: -.1}, {}, {5: -.12}, {2: -.08}, {})[k])
    for a, b, w in ((wrist + v(-.05, 0, 0), v(-.75, 1.5, -.75), .6), (wrist + v(-.25, -.45, 0), v(-1.0, .35, -.6), .44)):
        claw.horn([a, a + b * .45 + v(.1, 0, -.12), a + b], [w * .9, w, 0], .3, v(-.3, 0, -1))
    claw.horn([elbow - v(.1, .1, 0), elbow + v(.25, -.25, .45), elbow + v(.1, -.1, 1.2)], [.56, .5, 0], .28, X)
    for m in (bones, sail, hem, claw, vein):
        parts.pair(m)

    # LEGS: heavy thighs, bent back at the hock, three great talons.
    pivot = v(.95, 2.35, .6)
    foot, plate, talon = Mesh("FootR", NIGHT, pivot=pivot), Mesh("FootRLow", CRIMSON, pivot=pivot), Mesh("FootRClaw", BONE, pivot=pivot)
    tube(foot, [v(.7, 2.6, .7), v(1.25, 2.1, .3), v(1.5, 1.4, -.1), v(1.5, .95, .5), v(1.5, .3, .4)], [(.7, .85), (.8, 1.0), (.55, .6), (.38, .42), (.42, .45)], up=v(0, 0, -1))
    for at, out, l, w in ((v(1.95, 2.45, .35), v(1, .15, -.2), 1.35, 1.3), (v(1.7, 1.75, -.45), v(.55, .2, -1), .9, .9), (v(1.75, 1.3, .55), v(1, 0, .3), .85, .66)):
        scale(plate, at, out, -Y, l, w, .26, .22, point=.6)
    def slab(p, wide, high, d):
        r = v(-d[2], 0, d[0]) * wide / 2
        return [p - r, p + r, p + r * .8 + Y * high * .7, p + Y * high, p - r * .8 + Y * high * .7]
    for a, l, w in ((-34, .95, .46), (4, 1.15, .52), (40, .95, .46), (184, .6, .42)):
        d = radial(a); p = v(1.5, 0, .3)
        foot.skin([slab(p, w * .9, .55, d), slab(p + d * l * .55, w * 1.05, .5, d), slab(p + d * l, w * .7, .34, d)])
        talon.horn([p + d * l * .72 + Y * .22, p + d * (l + .2) + Y * .32, p + d * (l + .72) + Y * .03], [.32, .36, 0], .22, Y)
    for m in (foot, plate, talon):
        parts.pair(m)

    # TAIL: a long whip curling up to one side, ending in a burning scythe.
    pivot = v(0, 2.1, 1.1)
    tail, spikes, fire = parts("Tail", NIGHT, pivot=pivot), parts("TailClaw", BONE, pivot=pivot), parts("TailGlow", GLOW, "Neon", pivot=pivot)
    line = [v(0, 2.1, .7), v(0, 1.45, 2.0), v(-.35, .95, 3.2), v(-1.1, 1.0, 4.2), v(-1.9, 1.75, 4.8), v(-2.2, 2.9, 4.8)]
    pts, sizes = [], []
    for k in range(9):
        w = .82 - .072 * k
        pts += [curve(line, k * 5 / 9), curve(line, k * 5 / 9 + .32)]
        sizes += [(w * 1.08, w), (w * .86, w * .82)]
    tube(tail, pts + [line[5]], sizes + [.16], STONE)
    for t, l in ((.9, 1.0), (1.6, .95), (2.3, .85), (3.0, .75), (3.7, .6)):
        p, way = curve(line, t), unit(curve(line, t + .1) - curve(line, t))
        up = unit(Y - way * way[1])
        spikes.horn([p - way * .2, p + up * (.5 - t * .04) + way * .15, p + up * (.35 + l * .8) + way * l * .7], [.5, .56, 0], .2, np.cross(way, up))
    end = line[5]
    for side, mesh, k in ((1, spikes, 1.), (-1, spikes, .8)):
        mesh.horn([end - Y * .3, end + v(.55 * side, .5, .0) * k, end + v(1.15 * side, 1.3, 0) * k, end + v(.75 * side, 2.4, 0) * k], [.4, .62, .56, 0], .24, Z)
    fire.horn([end - Y * .2, end + v(.08, .8, 0), end + v(-.06, 1.5, 0), end + v(.1, 2.5, 0)], [.34, .72, .5, 0], .34, Z)

    # HEAD: a wedge, broad at the brow and narrow at the jaw.
    head = parts("Head", NIGHT, on_head=True)
    head.loft([ring(2.1, .66, .8, .7), ring(2.45, 1.2, 1.12, 1.0, lift=[-.05, -.1, .12, -.04, -.1]), ring(3.0, 1.52, 1.26, 1.2, lift=[.02, -.14, .1, -.12, .1]),
               ring(3.65, 1.46, 1.24, 1.25, lift=[.06, .14, -.1, .12, -.1]), ring(4.1, .96, .86, .95), ring(4.28, .5, .4, .5)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    eyes(parts, skull, (.82, 3.06, -1.1), 27, 1.08, rim=BONE, iris=(206, 16, 44), light=(255, 150, 40))
    # MASK: bone brows, a hooked nasal plate and cheek blades, as if it wore an older dragon's skull.
    bone, mail, flame = parts("Horns", BONE, on_head=True), parts("HeadLow", CRIMSON, on_head=True), parts("HeadGlow", GLOW, "Neon", on_head=True)
    def box(z, wide, top, bottom):
        return [v(-wide, bottom, z), v(-wide, (top + bottom) / 2, z), v(-wide * .55, top, z), v(0, top + .08, z - .05), v(wide * .55, top, z), v(wide, (top + bottom) / 2, z), v(wide, bottom, z), v(0, bottom - .06, z - .05)]
    mail.skin([box(-.9, .62, 2.95, 2.3), box(-1.5, .56, 2.82, 2.34), box(-1.95, .4, 2.7, 2.36)])
    head.skin([box(-.8, .56, 2.3, 1.96), box(-1.45, .46, 2.3, 2.02), box(-1.8, .28, 2.28, 2.1)])
    flame.skin([box(-.9, .5, 2.42, 2.2), box(-1.45, .44, 2.42, 2.22), box(-1.75, .26, 2.42, 2.24)])
    bone.horn([v(0, 3.72, -1.08), v(0, 3.1, -1.42), v(0, 2.92, -1.85), v(0, 2.66, -2.2), v(0, 2.26, -2.28)], [.42, .56, .62, .44, 0], .2, v(0, .7, -1))
    for s in (-1, 1):
        m = v(s, 1, 1)
        flame.horn([v(.2, 2.6, -1.9) * m, v(.32, 2.72, -1.86) * m, v(.44, 2.86, -1.68) * m], [.1, .16, 0], .1, v(.5 * s, .2, -1))
        for x, z, l in ((.46, -1.5, .5), (.34, -1.85, .42)):
            bone.horn([v(x, 2.5, z) * m, v(x + .03, 2.32, z - .04) * m, v(x, 2.42 - l, z - .02) * m], [.2, .2, 0], .1, v(.5 * s, 0, -1))
        bone.horn([v(.12, 3.44, -1.2) * m, v(.7, 3.68, -1.36) * m, v(1.3, 3.86, -.95) * m, v(1.75, 4.2, -.4) * m, v(2.05, 4.75, .0) * m], [.24, .36, .4, .34, 0], .26, v(.45 * s, .1, -1))
        for y, dy, l, w in ((2.62, .06, 1.6, .56), (2.3, -.3, 1.25, .5)):
            p = surface(skull, v(0, y, 0), radial(58 * s))
            bone.horn([p - radial(58 * s) * .1, p + v(.6 * s, dy * .5, .2) * l * .7, p + v(.72 * s, dy + .28, .62) * l], [w * .8, w, 0], .2, radial(80 * s))
        # CROWN: great horns that spread, rise and close like a gate, stepped like old bone.
        arc = [v(.7, 3.85, -.05), v(1.45, 4.5, .15), v(2.05, 5.2, .1), v(1.95, 6.0, -.2), v(1.15, 6.75, -.65)]
        pts, sizes = [], []
        for k in range(8):
            w = .54 - .06 * k
            pts += [curve(arc, k * .5) * m, curve(arc, k * .5 + .28) * m]
            sizes += [w * 1.12, w * .88]
        tube(bone, pts + [arc[4] * m], sizes + [0], up=v(0, .2, -1), twist=.05)
        for a, b, c, w in (((.42, 4.0, -.45), (.62, 4.6, -.6), (.6, 5.3, -.5), .42), ((1.0, 3.9, .5), (1.6, 4.35, .95), (2.1, 5.1, 1.2), .5), ((1.25, 3.3, .55), (1.95, 3.45, 1.0), (2.6, 4.0, 1.15), .5)):
            bone.horn([v(*a) * m, v(*b) * m, v(*c) * m], [w, w * .95, 0], .26, v(0, .3, -1))
        for a, y, mesh in ((122, 3.7, mail), (150, 3.0, mail), (108, 2.85, mail)):
            scale(mesh, surface(skull, v(0, y, 0), radial(a * s)), radial(a * s), -Y, 1.05, .85, .22, .3)
    bone.horn([v(0, 3.95, -.7), v(0, 4.6, -.85), v(0, 5.6, -.7)], [.46, .5, 0], .26, v(0, .3, -1))
    for y in (3.9, 3.3, 2.75):
        scale(mail, surface(skull, v(0, y, 0), Z), Z, -Y, 1.05, .95, .24, .34)
    # Hellfire burning inside the crown.
    for x, z, h, lean, w in ((0, .1, 2.1, 0, .85), (.42, .2, 1.6, .25, .62), (-.42, .2, 1.6, -.25, .62), (.12, .6, 1.5, .1, .6)):
        flame.horn([v(x, 3.9, z), v(x + lean * .8, 4.1 + h * .3, z + .1), v(x + lean * .3, 4.1 + h * .62, z + .05), v(x + lean * 1.3, 4.1 + h, z + .25)], [w * .6, w, w * .6, 0], w * .42, v(0, .2, -1))
    rim = next(m for m in parts if m.name == "EyeRim")
    bone.tris += rim.tris
    parts.remove(rim)
    return fit(parts, NECK, HEAD_AT, HEAD_SIZE)
