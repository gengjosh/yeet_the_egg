"""Abyss Shark: an armoured hunter from the deepest trench, lit by its own stripes.

python tools/models/pet_kit.py abyss_shark
"""
import numpy as np

from pet_clover_fox import curve
from pet_kit import Parts, drop, eyes, hit, radial
from pet_magma_dragon import BARREL, scale, surface, tube, unit
from sculpt import Mesh, v

NAME = "Abyss Shark"
GIANT = True
FIT = .99
INK, NAVY, SLATE, STEEL = (22, 26, 48), (38, 50, 92), (62, 84, 142), (126, 152, 204)
PALE, ASH = (222, 234, 244), (164, 184, 212)
LIME, IVORY, GUM, THROAT = (176, 255, 48), (255, 250, 232), (214, 52, 92), (58, 12, 40)
X, Y, Z = v(1, 0, 0), v(0, 1, 0), v(0, 0, 1)


def section(spine, z):
    spine = sorted(spine)
    return [float(np.interp(z, [s[0] for s in spine], [s[k] for s in spine])) for k in range(1, 5)]


def hull(mesh, spine):
    """Rings along z: (z, middle, half width, up, down)."""
    mesh.skin([[v(x * w * (1.03 if k % 2 else .98), y + (up if o > 0 else dn) * o, z) for x, o in BARREL] for k, (z, y, w, up, dn) in enumerate(spine)])


def clock(degrees, s=1):
    """Out from the spine: 0 is up, 90 the side."""
    a = np.radians(degrees)
    return v(np.sin(a) * s, np.cos(a), 0)


def blade(plate, saw, armour, glow, front, back, face, thick, teeth, bite, stripes=2, plates=5):
    """A fin: front and back edges run from the root to one tip. Armour in front, a saw behind."""
    front, back, face = [np.asarray(p, float) for p in front], [np.asarray(p, float) for p in back], unit(face)
    n, last = 8, len(front) - 1
    F, B = (lambda t: curve(front, t * last)), (lambda t: curve(back, t * last))
    rings = []
    for k in range(n):
        t = k / (n - 1)
        a, b = F(t), B(t)
        w = thick * (1 - .78 * t) * (1.1 if k % 2 else .92) if k < n - 1 else 0
        rings.append([a, a + (b - a) * .3 + face * w, a + (b - a) * .7 + face * w * .7, b, a + (b - a) * .7 - face * w * .7, a + (b - a) * .3 - face * w])
    plate.skin(rings)
    # The saw: hooked teeth, big ones and small ones in turn
    for k in range(teeth):
        t = (k + .35) / teeth * .93
        b, tip = B(t), unit(front[-1] - front[0])
        out = unit(B(t) - F(t))
        size = bite * (1 - .5 * t) * (1 if k % 2 == 0 else .68)
        saw.horn([b - out * size * .45, b + out * size * .35 + tip * size * .06, b + out * size + tip * size * .55], [size * .8, size * .62, 0], thick * .62 * (1 - .5 * t), face)
    # Overlapping plates along the front edge
    for k in range(plates):
        t = k / plates * .8
        a, b = F(t), F(min(t + .28, 1))
        big = np.linalg.norm(B(t) - F(t)) * .34 + .22
        way = b - a
        for s in (-1, 1):
            out = unit(face * s + unit(F(t) - B(t)) * .5)
            scale(armour, a + face * s * thick * .25, out, way, np.linalg.norm(way) * .98, big * (1 - .3 * t), thick * .6 * (1 - .6 * t), .06, sink=.05)
    # Light runs up the middle on both faces
    for k in range(stripes):
        for side in (-1, 1):
            pts = []
            for j in range(6):
                t = .1 + (.74 - k * .2) * j / 5
                c = .45 + k * .22 + (.035 if j % 2 else -.035)
                pts.append(F(t) + (B(t) - F(t)) * c + face * side * thick * (1 - .78 * t) * .86)
            glow.horn(pts, [.08, .2, .22, .2, .14, 0], .12, face)


def build():
    parts = Parts()

    # BODY: deep chest, high back, narrowing fast.
    spine = [(-1.0, 3.7, 1.35, 1.2, 1.2), (-.3, 3.6, 1.95, 1.6, 1.6), (.6, 3.5, 2.1, 1.75, 1.65), (1.6, 3.45, 1.9, 1.6, 1.45), (2.6, 3.4, 1.5, 1.3, 1.1), (3.6, 3.4, 1.05, .98, .8), (4.2, 3.45, .7, .7, .6)]
    body = parts("Body", NAVY)
    hull(body, spine)
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    middle = lambda z: v(0, section(spine, z)[0], z)
    glow, low, armour = parts("BodyGlow", LIME, "Neon"), parts("BodyLow", INK), parts("BodyTop", SLATE)
    steel = parts("Armour", STEEL)
    def lay(mesh, z, degrees, l, w, thick, lift, rim=None, way=Z, **k):
        for s in ((-1, 1) if degrees % 180 else (1,)):
            out = clock(degrees, s)
            scale(mesh, surface(trunk, middle(z), out), out, way, l, w, thick, lift, glow=rim, **k)
    for z, r in ((-.3, 1.), (.5, 1.05), (1.35, 1.), (2.2, .85), (3.0, .66)):
        lay(low, z + .1, 112, 1.35 * r, 1.25 * r, .26, .2)
        lay(armour, z, 76, 1.4 * r, 1.3 * r, .3, .22, glow)
        lay(steel, z - .1, 38, 1.35 * r, 1.2 * r, .32, .28)
    # BELLY: pale shields from the throat to the tail.
    belly, under = parts("Belly", PALE), parts("BellyLow", ASH)
    for k, (z, r) in enumerate(((3.2, .6), (2.5, .78), (1.8, .95), (1.1, 1.05), (.4, 1.1), (-.3, 1.05), (-.8, .9))):
        for d in (142, 180):
            lay(belly if (k + d // 180) % 2 else under, z, d, 1.25 * r, 1.2 * r, .26, .2, blunt=.85, point=.75)
    skin = [Mesh("", 0)]
    skin[0].tris = [t for m in (body, low, armour, steel, belly, under) for t in m.tris]
    # Stripes: jagged light down both flanks, between the plates.
    def stripe(z, a0, a1, wide, lean):
        for s in (-1, 1):
            pts = []
            for k in range(6):
                t = k / 5
                q = z + lean * t + (.09 if k % 2 else -.09)
                out = clock(a0 + (a1 - a0) * t, s)
                pts.append(surface(skin, middle(q), out) + out * .03)
            glow.horn(pts, [wide * .4, wide, wide * .9, wide, wide * .7, 0], .13, clock((a0 + a1) / 2, s))
    for z, w in ((.35, .24), (1.2, .24), (2.05, .2), (2.85, .16)):
        stripe(z, 56, 128, w, .55)

    # DORSAL FIN and two small ones behind it.
    fin, saw = parts("Fin", NAVY), parts("Saw", STEEL)
    blade(fin, saw, armour, glow, [(0, 4.7, -.2), (0, 6.2, .5), (0, 7.3, 1.5), (0, 7.8, 2.5)], [(0, 4.7, 2.5), (0, 5.6, 2.35), (0, 6.6, 2.3), (0, 7.8, 2.5)], X, .32, 6, .62, 2, 5)
    blade(fin, saw, armour, glow, [(0, 4.3, 2.9), (0, 4.95, 3.35), (0, 5.4, 4.0)], [(0, 4.1, 3.9), (0, 4.6, 3.8), (0, 5.4, 4.0)], X, .18, 3, .34, 0, 2)
    for s in (-1, 1):
        blade(fin, saw, armour, glow, [(.7 * s, 2.7, 2.2), (1.2 * s, 2.1, 2.7), (1.55 * s, 1.6, 3.4)], [(.5 * s, 2.75, 3.2), (1.0 * s, 2.3, 3.3), (1.55 * s, 1.6, 3.4)], v(.75 * s, 1, 0), .17, 3, .32, 0, 2)

    # SIDE FINS: broad scythes, swept down and back.
    pivot = v(1.7, 3.0, .1)
    wing = [Mesh("WingR" + n, c, m, pivot=pivot) for n, c, m in (("", NAVY, "Stud"), ("Claw", STEEL, "Stud"), ("Mid", SLATE, "Stud"), ("Glow", LIME, "Neon"))]
    blade(*wing, [(1.5, 3.1, -.75), (3.0, 2.6, -.5), (4.5, 1.9, .4), (5.6, .95, 1.9)], [(1.5, 1.9, .9), (2.8, 1.35, 1.0), (4.1, .95, 1.35), (5.6, .95, 1.9)], v(.4, .85, .5), .32, 6, .62, 2, 6)
    for m in wing:
        parts.pair(m)

    # TAIL: bends to one side and ends in a crescent of saws.
    pivot = v(0, 3.45, 3.9)
    path = [(0, 3.45, 3.6), (.15, 3.5, 4.3), (.45, 3.7, 4.9), (.8, 4.0, 5.4)]
    tail = [parts("Tail" + n, c, m, pivot=pivot) for n, c, m in (("", NAVY, "Stud"), ("Claw", STEEL, "Stud"), ("Mid", SLATE, "Stud"), ("Glow", LIME, "Neon"))]
    tube(tail[0], [curve(path, t) for t in np.linspace(0, 3, 9)], [(r * .92, r) for r in (.95, .86, .84, .7, .68, .54, .52, .42, .4)], BARREL)
    root = [Mesh("", 0)]
    root[0].tris = list(tail[0].tris)
    for t, r in ((.4, .9), (1.1, .75), (1.8, .62)):
        way = curve(path, t + .1) - curve(path, t)
        for a in (0, 58, -58, 112, -112):
            out = clock(a)
            scale(tail[1] if a == 0 else tail[2], surface(root, curve(path, t), out), out, way, 1.05 * r, .85 * r, .22 * r, .3, glow=tail[3] if abs(a) == 58 else None)
    e, side = v(.8, 4.0, 5.2), unit(v(.9, 0, -.42))
    def lobe(front, back, teeth, bite, plates):
        blade(tail[0], tail[1], tail[2], tail[3], [e + v(z * .42, y, z) for y, z in front], [e + v(z * .42, y, z) for y, z in back], side, .24, teeth, bite, 1, plates)
    lobe([(-.3, -.35), (1.1, .1), (2.4, .7), (3.6, 1.5)], [(-.2, .65), (.9, .75), (2.1, 1.05), (3.6, 1.5)], 5, .46, 4)
    lobe([(.3, -.3), (-.8, .05), (-1.7, .5), (-2.5, 1.1)], [(.2, .65), (-.6, .7), (-1.4, .85), (-2.5, 1.1)], 4, .4, 3)

    # HEAD: a heavy wedge over an open jaw.
    first = len(parts)
    head, jaw = parts("Head", NAVY, on_head=True), parts("Jaw", INK, on_head=True)
    top = [(.4, 4.0, 1.55, 1.3, .9), (-.5, 4.15, 2.12, 1.6, 1.0), (-1.5, 4.15, 2.16, 1.55, .9), (-2.3, 4.05, 2.14, 1.36, .72), (-3.0, 3.95, 1.82, 1.0, .56), (-3.55, 3.9, 1.22, .54, .42), (-3.85, 3.9, .66, .28, .24)]
    hull(head, top)
    bottom = [(.2, 2.9, 1.3, .7, .9), (-.7, 2.6, 1.78, .5, .8), (-1.6, 2.2, 1.78, .3, .62), (-2.35, 1.96, 1.52, .24, .5), (-2.9, 1.9, 1.08, .2, .36), (-3.15, 1.92, .6, .12, .2)]
    hull(jaw, bottom)
    skull, chin = [Mesh("", 0)], [Mesh("", 0)]
    skull[0].tris, chin[0].tris = list(head.tris), list(jaw.tris)
    throat, tongue = parts("Mouth", THROAT, on_head=True), parts("Gums", GUM, on_head=True)
    hull(throat, [(.2, 3.3, 1.2, .8, .9), (-.7, 3.2, 1.5, .7, .8), (-1.45, 3.1, 1.3, .6, .9)])
    # Gums follow both jaws, and the teeth stand in them.
    teeth = parts("Teeth", IVORY, on_head=True)
    def lip(spine, down, inset, z0, z1):
        """Points along a jaw's edge from the right corner round the nose to the left one."""
        right = []
        for z in np.linspace(z0, z1, 7):
            y, w, up, dn = section(spine, z)
            right.append(v(w * inset, y - dn * .8 if down else y + up * .85, z))
        reach = .36 if down else .24
        right.append(right[-1] * v(.52, 1, 1) - v(0, 0, reach * .8))
        nose = v(0, right[-1][1], z1 - reach)
        return right + [nose] + [p * v(-1, 1, 1) for p in right[::-1]]
    upper, lower = lip(top, True, .82, -.7, -3.4), lip(bottom, False, .88, -.75, -2.85)
    tube(tongue, upper, [(.17, .12)] * 17, up=Y); tube(tongue, lower, [(.17, .12)] * 17, up=Y)
    tube(tongue, [(0, 2.5, -.8), (0, 2.32, -1.6), (0, 2.2, -2.2), (0, 2.12, -2.5)], [(.8, .3), (.82, .26), (.6, .24), (.2, .1)], BARREL)
    def row(path, sign, count, big, lean):
        for k in range(count):
            t = (k + .5) / count * 16
            p = curve(path, t)
            out = unit(p * v(1, 0, 0) + v(0, 0, -.5 if abs(p[0]) > .5 else -1))
            size = big * (.72 + .5 * np.sin(np.pi * (k + .5) / count)) * (1 if k % 2 else .72)
            teeth.horn([p - v(0, sign * .06, 0), p + v(0, sign * size * .5, 0) + out * lean, p + v(0, sign * size, 0) + out * lean * .4], [size * .62, size * .5, 0], .17, out)
    row(upper, -1, 17, .8, .1)
    row(lower, 1, 14, .72, .1)

    # Pale chin
    chin_plate = parts("Chin", PALE, on_head=True)
    for z, xs in ((-.9, (-.85, .85, 0)), (-1.6, (-.6, .6)), (-2.2, (-.36, .36))):
        for x in xs:
            out = unit(v(x * .6, -1, -.35))
            y = section(bottom, z)[0]
            scale(chin_plate, surface(chin, v(x * .5, y, z), out), out, v(0, -.1, 1), 1.0, 1.0, .22, .12, blunt=.85, point=.7)

    # Eyes that burn, under steel brows.
    eyes(parts, head, (1.3, 4.74, -2.5), 30, 1.26, rim=SLATE, iris=(64, 150, 24), light=(206, 255, 72))
    brow, mask, spark = parts("HeadTop", STEEL, on_head=True), parts("HeadLow", SLATE, on_head=True), parts("HeadGlow", LIME, "Neon", on_head=True)
    for s in (-1, 1):
        brow.horn([v(.3 * s, 4.95, -3.1), v(1.0 * s, 5.5, -2.8), v(1.8 * s, 5.62, -2.1), v(2.5 * s, 6.1, -1.0)], [.34, .56, .54, 0], .34, v(.3 * s, .8, -1))
        # A burning tear under each eye
        pts = []
        for x, y, z in ((1.0, 4.2, -6), (1.35, 3.98, -6), (1.68, 4.02, -6), (1.94, 4.3, -6)):
            o = hit(skull, v(x * s, y, z), Z)
            if o is not None:
                pts.append(o + v(0, 0, -.03))
        if len(pts) > 2:
            spark.horn(pts, [.07] + [.17] * (len(pts) - 2) + [0], .12, v(.5 * s, 0, -1))
        # Gills: three slashes of light behind the jaw
        for k in range(3):
            pts = []
            for j in range(4):
                z = -1.0 + k * .4 + .14 * j
                out = unit(v(s, .5 - j * .36, 0))
                pts.append(surface(skull + chin + trunk, v(0, 4.0, z), out) + out * .02)
            spark.horn(pts, [.09, .19, .17, 0], .16, v(s, 0, 0))
        # Cheek armour, swept back into spikes
        for z, a, l, w in ((-1.6, 66, 1.6, 1.0), (-1.0, 40, 1.5, 1.0), (-1.9, 92, 1.2, .72)):
            out = clock(a, s)
            scale(mask, surface(skull, v(0, 4.1, z), out), out, v(.25 * s, .1, 1), l, w, .28, .24)
    # Forehead: a stack of shields with a small saw standing on it
    for z, l, w in ((-1.0, 1.4, 1.3), (-1.75, 1.35, 1.2), (-2.5, 1.25, 1.05), (-3.2, 1.1, .9)):
        out = unit(v(0, 1, -.3))
        scale(mask if z in (-1.0, -2.5) else brow, surface(skull, v(0, 4.0, z), out), out, Z, l, w, .26, .16)
    for z, h in ((-3.05, .5), (-2.45, .72), (-1.8, .95), (-1.1, 1.15)):
        o = surface(skull, v(0, 4.0, z), Y)
        brow.horn([o - v(0, .2, .25), o + v(0, h * .45, .02), o + v(0, h, h * .75)], [.55, .5, 0], .2, X)
    # The head is grown for a pup's proportions, then everything is fitted.
    neck = v(0, 3.5, .4)
    for m in parts:
        if m in parts[first:]:
            m.tris = [(t - neck) * 1.24 + neck for t in m.tris]
        m.tris = [t * FIT for t in m.tris]
        m.pivot = None if m.pivot is None else m.pivot * FIT
    return drop(parts)
