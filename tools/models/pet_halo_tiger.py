"""Halo Tiger: a white temple tiger that walks on clouds.   python tools/models/pet_kit.py halo_tiger"""
import numpy as np

from pet_breeze_finch import whorl
from pet_cloud_lamb import puff
from pet_clover_fox import curve, unit
from pet_cosmic_stag import fit, lock
from pet_kit import Parts, eyes, feather, radial, ring
from pet_magma_dragon import BARREL, surface, tube
from sculpt import Mesh, v

NAME = "Halo Tiger"
GIANT = True
FUR, SHADE, CLOUD = (255, 250, 242), (190, 196, 236), (150, 214, 255)
GOLD, AMBER, LIGHT, ROSE = (255, 184, 30), (206, 104, 16), (255, 232, 120), (255, 128, 136)
X, Y, Z = v(1, 0, 0), v(0, 1, 0), v(0, 0, 1)
# The head is sculpted round the origin at the chick's size, then grown and moved.
NECK, HEAD_AT, HEAD_SIZE = v(0, 2.3, 0), v(0, 3.75, -2.1), 1.5


def stripe(mesh, spots, width, thick=.1):
    """A raised band draped over fur; spots are (point, way out). Pointed at both ends, thick in the middle."""
    rings, n = [], len(spots) - 1
    for k, (p, out) in enumerate(spots):
        along = spots[min(k + 1, n)][0] - spots[max(k - 1, 0)][0]
        side = unit(np.cross(along, out))
        w = width * (.12 + .88 * np.sin(np.pi * (k + .35) / (n + .7)) ** .8)
        rings.append([p - side * w * .5 - out * .12, p - side * w * .34 + out * thick, p + side * w * .34 + out * thick, p + side * w * .5 - out * .12])
    mesh.skin(rings)


def build():
    parts = Parts()

    # BODY: heavy shoulders, a long back, a low swinging belly.
    body, low, belly = parts("Body", FUR), parts("BodyLow", SHADE), parts("Belly", FUR)
    spine = [(-2.0, 3.0, .6, .6, .7), (-1.5, 3.0, 1.3, 1.15, 1.2), (-.7, 2.95, 1.52, 1.12, 1.15), (.3, 2.8, 1.36, .95, .95), (1.25, 2.85, 1.52, 1.1, 1.0), (1.95, 2.85, 1.2, .95, .9), (2.4, 2.9, .5, .5, .5)]
    body.skin([[v(x * w, y + (up if o > 0 else dn) * o, z) for x, o in BARREL] for z, y, w, up, dn in spine])
    body.skin([[v(np.cos(a) * w, y, z - np.sin(a) * d) for a in np.arange(8) * np.pi / 4 + .39] for y, z, w, d in ((2.7, -1.35, 1.1, .95), (3.5, -1.7, 1.12, 1.05), (4.3, -2.0, .95, .9))])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    middle = lambda z: v(0, float(np.interp(z, [r[0] for r in spine], [r[1] for r in spine])), z)
    turn = lambda a, s: v(np.sin(np.radians(a)) * s, np.cos(np.radians(a)), 0)
    for s in (-1, 1):
        for z, a, l in ((-1.0, 126, 1.0), (-.3, 132, 1.05), (.4, 130, 1.05), (1.1, 124, 1.0), (1.6, 112, .9)):
            lock(low, trunk, middle(z), turn(a, s), v(0, -.3, 1), l, .84, .2, .24)
        for a, y, l in ((30, 3.1, 1.0), (60, 2.9, 1.0), (14, 2.5, .95)):
            d = v(np.sin(np.radians(a)) * s, 0, np.cos(np.radians(a)))
            lock(low, trunk, v(0, y, 1.6), d, v(.1 * s, -1, .1), l, .8, .22, .28)
    # RUFF: three rows of heavy chest fur.
    for mesh, y, z, angles, l in ((low, 2.75, -1.4, (-62, -20, 20, 62), 1.05), (belly, 3.2, -1.55, (-84, -42, 0, 42, 84), 1.1), (belly, 3.75, -1.8, (-104, -62, -21, 21, 62, 104), 1.1)):
        for a in angles:
            lock(mesh, trunk, v(0, y, z), radial(a), v(.16 * np.sign(a), -1, .2), l, .96, .24, .3, .9)
    # STRIPES: gold over amber, in pairs across the back.
    gold, amber = parts("Stripes", GOLD), parts("StripesLow", AMBER)
    fur = [Mesh("", 0)]
    fur[0].tris = body.tris + low.tris
    for i, (z, a0, a1, w, slant) in enumerate(((-.95, 14, 92, .42, .2), (-.35, 6, 116, .46, .25), (.25, 16, 100, .4, .22), (.8, 6, 122, .46, .1), (1.38, 14, 112, .46, .1), (1.95, 8, 104, .42, .1))):
        for s in (-1, 1):
            def spots(shift, off, b0, b1):
                found = []
                for k in np.linspace(0, 1, 7):
                    out = turn(b0 + (b1 - b0) * k, s)
                    found.append((surface(trunk, middle(z + shift) + Z * (slant * k + .12 * np.sin(k * 7 + i)), out) + out * off, out))
                return found
            stripe(gold, spots(0, .06, a0, a1), w, .12)
            stripe(amber, spots(.05, 0, a0 - 6, a1 + 9), w * 1.45, .1)
    # A heraldic cloud curls on each shoulder and haunch.
    cloud = parts("Clouds", CLOUD)
    for s in (-1, 1):
        for z, y, size, way in ((-1.0, 2.85, .56, 1), (1.45, 2.65, .6, 1)):
            at = surface(fur, v(0, y, z), v(s, 0, 0)) + X * .1 * s
            whorl(cloud, at + v(0, -size, -.1), Z * way, Y, size, -1.75, 1.7, .24, .2, steps=13, start=1.)
            whorl(cloud, at + v(0, -size, -.1), Z * way, Y, size * .55, -1.75, 1.4, .2, .16, steps=9, lead=v(.06 * s, -.05, .75), start=1.)

    # LEGS: pillars, golden bands, and paws that stand in little clouds.
    def leg(name, path, sizes, z, bands):
        at = path[0] - Y * .25
        limb, mist, mark = Mesh(name, FUR, pivot=at), Mesh(name + "Mid", CLOUD, pivot=at), Mesh(name + "Low", GOLD, pivot=at)
        tube(limb, path, sizes, up=v(0, 0, -1))
        shank = [Mesh("", 0)]
        shank[0].tris = list(limb.tris)
        x = path[-1][0]
        limb.skin([[v(x + a * w, y, z - .12 + b * d) for a, b in ((-.6, -1), (.6, -1), (1, -.3), (.85, .8), (-.85, .8), (-1, -.3))] for y, w, d in ((.14, .6, .66), (.42, .7, .78), (.86, .5, .56))])
        for t in (-.38, 0, .38):  # toes, each with a golden claw
            limb.skin([[v(x + t + a * w, .34 + b * h, f) for a, b in ((-1, -.7), (-.8, .6), (0, 1), (.8, .6), (1, -.7))] for f, w, h in ((z - .5, .22, .3), (z - .88 - (.1 if t == 0 else 0), .24, .3), (z - 1.06 - (.1 if t == 0 else 0), .14, .18))])
            mark.horn([v(x + t, .36, z - .98), v(x + t, .36, z - 1.22), v(x + t, .16, z - 1.4)], [.14, .15, 0], .14, v(0, 1, -.3))
        for i in range(7):
            a = i * 2 * np.pi / 7 + .45
            k = .42 if i % 2 else .5
            puff(mist, v(x + np.sin(a) * .62, .2 + .06 * (i % 2), z - .02 - np.cos(a) * .6), (k, k * .62, k), i, sides=5)
        puff(mist, v(x + .1, .5, z + .95), (.4, .34, .5), .4, sides=5)
        puff(mist, v(x + .12, .84, z + 1.32), (.24, .2, .28), 1., sides=5)
        for y0 in bands:
            c = v(x, y0, float(np.interp(-y0, [-p[1] for p in path], [p[2] for p in path])))
            stripe(mark, [(surface(shank, c + Y * .06 * abs(q), radial(28 + q * 74)) + radial(28 + q * 74) * .02, radial(28 + q * 74)) for q in np.linspace(-1, 1, 6)], .3, .1)
        for m in (limb, mist, mark):
            parts.pair(m)
    leg("LegFR", [v(.7, 3.2, -1.35), v(.98, 2.5, -1.4), v(1.02, 1.75, -1.35), v(1.02, .6, -1.4)], [(.62, .74), (.7, .82), (.56, .6), (.48, .5)], -1.4, (1.85, 1.35))
    leg("LegBR", [v(.7, 3.1, 1.5), v(1.04, 2.4, 1.45), v(1.08, 1.6, 1.75), v(1.06, .6, 1.85)], [(.6, .8), (.8, 1.05), (.56, .64), (.48, .5)], 1.8, (1.95, 1.4))

    # TAIL: thick, ringed, held high in an S, a small cloud at the tip.
    pivot = v(0, 3.0, 2.15)
    tail, rings, tip = parts("Tail", FUR, pivot=pivot), parts("TailMid", GOLD, pivot=pivot), parts("TailTip", CLOUD, pivot=pivot)
    line = [v(0, 3.0, 2.0), v(.1, 2.75, 3.1), v(.35, 3.3, 4.1), (v(.5, 4.4, 4.3)), v(.3, 5.3, 3.9), v(0, 6.0, 4.2)]
    at = lambda t: curve(line, t * 5)
    for i in range(9):
        a, b = i / 9, (i + 1.12) / 9
        r = .46 - .02 * i + (.07 if i % 2 else 0)
        tube(rings if i % 2 else tail, [at(a + (b - a) * k) for k in (0, .5, 1)], [(r * .84, r * .84), (r, r), (r * .84, r * .84)], up=X, twist=.12)
    for x, y, z, k in ((0, 5.95, 4.2, .56), (.34, 6.25, 4.42, .44), (-.36, 6.2, 4.12, .42), (0, 6.6, 4.3, .46), (.06, 7.0, 4.12, .28)):
        puff(tip, v(x, y, z), (k, k * .84, k), x * 4)

    # HEAD: broad, low in the brow.
    head = parts("Head", FUR, on_head=True)
    head.loft([ring(2.05, .8, .8, .7), ring(2.4, 1.36, 1.16, 1.05, lift=[-.05, -.08, .1, -.04, -.1]), ring(3.0, 1.64, 1.24, 1.2, lift=[.02, -.12, .1, -.1, .1]),
               ring(3.6, 1.5, 1.16, 1.2, lift=[.05, .1, -.1, .1, -.1]), ring(4.05, 1.0, .8, .9), ring(4.22, .5, .4, .5)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    eyes(parts, skull, (.76, 3.1, -1.1), 25, 1.0, rim=(48, 34, 70), iris=(0, 128, 140), light=(96, 246, 214), tilt=.05)
    dark = next(m for m in parts if m.name == "EyeRim")
    muzzle, nose, under = Mesh("Muzzle", (255, 236, 214), on_head=True), parts("Nose", ROSE, on_head=True), parts("HeadLow", SHADE, on_head=True)
    parts.append(muzzle)
    snout = lambda c, z, w, t, m, b: [v(c - w * .55, t, z), v(c - w, m, z), v(c - w * .6, b, z), v(c + w * .6, b, z), v(c + w, m, z), v(c + w * .55, t, z)]
    for s in (-1, 1):  # two full cheeks of a muzzle, freckled
        muzzle.skin([snout(.3 * s, -.9, .5, 2.86, 2.5, 2.18), snout(.32 * s, -1.4, .46, 2.82, 2.5, 2.2), snout(.3 * s, -1.68, .3, 2.72, 2.48, 2.28)])
        for x, y in ((.34, 2.62), (.52, 2.48), (.36, 2.4)):
            z = surface([muzzle], v(x * s, y, -.9), -Z)[2]
            dark.plate((v(x * s, y, z), X, Y, -Z), [(-.05, -.05), (.05, -.05), (.05, .05), (-.05, .05)], -.06, .03, .8)
    muzzle.skin([snout(0, -.9, .46, 2.4, 2.2, 1.95), snout(0, -1.38, .36, 2.36, 2.18, 1.98), snout(0, -1.5, .22, 2.3, 2.16, 2.04)])
    head.horn([v(0, 3.7, -1.02), v(0, 3.1, -1.36), v(0, 2.82, -1.66)], [.5, .56, .5], .22, v(0, .8, -1))
    nose.skin([[v(x * k, 2.8 + y * k, z) for x, y in ((-.28, .12), (-.2, -.06), (0, -.22), (.2, -.06), (.28, .12), (0, .1))] for z, k in ((-1.5, .8), (-1.76, 1.), (-1.86, .7))])
    for s in (-1, 1):  # fangs
        head.horn([v(.26 * s, 2.36, -1.44), v(.27 * s, 2.14, -1.52), v(.25 * s, 1.92, -1.46)], [.15, .13, 0], .12, v(0, 0, -1))
    # Face stripes: brows, cheeks, and three bars over a drop on the forehead.
    marks = parts("HeadStripes", GOLD, on_head=True)
    core = v(0, 3.1, 0)
    def face(line, width, thick=.1, mesh=marks):
        spots = []
        for k in np.linspace(0, len(line) - 1, 6):
            i = min(int(k), len(line) - 2)
            a, y = np.array(line[i]) + (np.array(line[i + 1]) - line[i]) * (k - i)
            out = unit(radial(a) + v(0, y, 0))
            spots.append((surface(skull, core, out) + out * .02, out))
        stripe(mesh, spots, width, thick)
    for s in (-1, 1):
        face([(12 * s, .52), (30 * s, .8), (62 * s, .62)], .3, .13)
        face([(58 * s, .78), (84 * s, .52), (104 * s, .6)], .3)
        face([(70 * s, -.02), (96 * s, .12), (120 * s, .3)], .3)
        face([(66 * s, -.36), (92 * s, -.3), (116 * s, -.12)], .28)
        face([(134 * s, .7), (150 * s, .3), (160 * s, -.2)], .32)
    for y, half in ((1.75, 34), (1.2, 26)):
        face([(-half, y), (0, y * .92), (half, y)], .24)
    face([(0, 2.4), (0, .56)], .3, .16)
    # CHEEKS: wide swept tufts in three rows.
    for s in (-1, 1):
        for m, a, y, dy, l, w, lift in ((under, 74, 2.2, -.55, 1.25, .8, .3), (head, 72, 2.5, -.3, 1.35, .8, .4), (head, 84, 2.85, -.08, 1.25, .74, .4), (under, 112, 2.5, -.5, 1.4, .9, .3), (head, 118, 3.0, -.3, 1.2, .8, .3), (under, 148, 2.6, -1.3, 1.3, .95, .3)):
            feather(m, skull, a * s, y, radial((a + 50) * s) + v(0, dy, 0), l, w, .24, lift, blunt=.8)
    feather(head, skull, 180, 3.1, v(0, -1, 0), 1.4, 1., .26, .4)
    # EARS: round, gold outside.
    base = v(1.12, 3.84, .05)
    ear, inner = Mesh("EarR", GOLD, on_head=True, pivot=base), Mesh("EarRBelly", FUR, on_head=True, pivot=base)
    U, W = unit(v(.8, -.42, .1)), unit(v(.42, .9, .05))
    N = np.cross(U, W); N = N if N[2] < 0 else -N
    dish = lambda r, d: [base + W * .3 + U * np.cos(a) * r + W * np.sin(a) * r * 1.05 + N * d for a in np.arange(8) * np.pi / 4 + .39]
    ear.skin([dish(.4, -.24), dish(.6, -.06), dish(.57, .1), dish(.42, .12)])
    inner.skin([dish(.36, .02), dish(.39, .16), dish(.25, .2)])
    parts.pair(ear); parts.pair(inner)

    # HALO: a ring of light with a golden crown of rays. It floats, on purpose.
    glow, rays = parts("Halo", LIGHT, "Neon", on_head=True), marks
    middle_h, tip_h = v(0, 5.2, .15), unit(v(0, 1, .34))
    side = X; front = np.cross(side, tip_h)
    circle = lambda r, h, n=14, o=0.: [middle_h + (side * np.cos(a) + front * np.sin(a)) * r + tip_h * h for a in np.arange(n) * 2 * np.pi / n + o]
    def hoop(mesh, r, wide, high):
        loops = [circle(r - wide, 0), circle(r, high), circle(r + wide, 0), circle(r, -high)]
        mesh.solid([[loops[a][i], loops[a][(i + 1) % 14], loops[(a + 1) % 4][(i + 1) % 14], loops[(a + 1) % 4][i]] for a in range(4) for i in range(14)])
    hoop(glow, 1.12, .17, .17)
    hoop(rays, 1.36, .12, .13)
    for i in range(12):
        a = i * 2 * np.pi / 12 + np.pi / 2
        d = side * np.cos(a) + front * np.sin(a)
        long = .86 if i % 3 == 0 else .46
        rays.horn([middle_h + d * 1.34, middle_h + d * (1.42 + long * .3), middle_h + d * (1.38 + long)], [.24, .42 if i % 3 == 0 else .32, 0], .2, tip_h)
    return fit(parts, NECK, HEAD_AT, HEAD_SIZE)
