"""Golden Gryphon: a crowned eagle in front, a lion behind.   python tools/models/pet_kit.py golden_gryphon"""
import numpy as np

from pet_clover_fox import flare
from pet_kit import Parts, drop, eyes, hit, radial, ring
from chick import feather as feather_round
from pet_magma_dragon import BARREL, scale, surface, tube, unit
from pet_stormfeather_phoenix import crystal, plume
from sculpt import Mesh, v

NAME = "Golden Gryphon"
GIANT = True
BRONZE, GOLD, YELLOW, PALE = (176, 88, 22), (222, 128, 26), (255, 192, 52), (255, 222, 118)
WHITE = (255, 250, 234)
BEAK, BEAK_LOW, CLAW = (255, 154, 20), (214, 98, 18), (72, 40, 44)
CROWN, GEM, GLOW = (255, 216, 20), (40, 150, 255), (255, 236, 110)
UP, DOWN = v(0, 1, 0), v(0, -1, 0)


def feather(mesh, under, z, *a, **k):
    """The chick's feather, on something that stands at `z` instead of the middle."""
    here, blade = Mesh("", 0), Mesh("", 0)
    here.tris = [t - v(0, 0, z) for m in under for t in m.tris]
    feather_round(blade, [here], *a, **k)
    mesh.tris += [t + v(0, 0, z) for t in blade.tris]


def build():
    parts = Parts()

    # BODY: a proud chest, a lean waist and round lion hips.
    body = parts("Body", YELLOW)
    spine = [(-1.45, 3.0, .6, .6, .7), (-1.0, 2.85, 1.12, .95, 1.15), (-.3, 2.55, 1.26, 1.0, 1.08), (.5, 2.32, 1.08, .9, .84), (1.2, 2.3, 1.18, .94, .9), (1.8, 2.25, .86, .74, .72), (2.1, 2.2, .4, .36, .36)]
    body.skin([[v(x * w, y + (up if o > 0 else dn) * o, z) for x, o in BARREL] for z, y, w, up, dn in spine])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    height = lambda z: float(np.interp(z, [s[0] for s in spine], [s[1] for s in spine]))
    low, light = parts("BodyLow", GOLD), parts("BodyTop", PALE)
    def coat(mesh, z, degrees, length, width, lift, flow=(0, -.35, 1)):
        for s in ((-1, 1) if degrees else (1,)):
            a = np.radians(degrees)
            out = v(np.sin(a) * s, np.cos(a), 0)
            scale(mesh, surface(trunk, v(0, height(z), z), out), out, v(*flow), length, width, .2, lift, blunt=.6, point=.66)
    # Feathers over the shoulders thin out into fur on the hips.
    for z in (-.2, .4, 1.0):
        coat(low, z, 112, 1.0, .8, .3)
    for z in (-.7, -.1, .5, 1.1):
        coat(low, z, 78, 1.0, .84, .32)
    for z in (-.75, -.1, .55, 1.15):
        coat(light, z, 40, 1.1, .86, .34)
    for z in (-.4, .2, .8, 1.35):
        coat(low if z in (.2, 1.35) else light, z, 0, 1.15, .9, .36)

    # CHEST: white feathers, tier over tier.
    belly, under = parts("Belly", WHITE), light
    chest = [Mesh("", 0)]
    chest[0].loft([ring(1.7, .5, .5, .5, -.75), ring(2.3, .98, .95, .6, -.75), ring(3.1, 1.12, 1.05, .8, -.8), ring(3.8, .9, .85, .8, -.95), ring(4.5, .78, .7, .7, -1.2)])
    belly.tris += chest[0].tris
    front = lambda mesh, a, y, l, w, lift: feather(mesh, chest, -.8, a, y, DOWN, l, w, .15, lift=lift, blunt=.95)
    for y, angles, lift, mesh in ((2.2, (-42, -14, 14, 42), .16, under), (2.65, (-56, -28, 0, 28, 56), .22, belly), (3.1, (-70, -42, -14, 14, 42, 70), .26, under),
                                  (3.55, (-84, -56, -28, 0, 28, 56, 84), .3, belly), (3.95, (-70, -42, -14, 14, 42, 70), .32, belly)):
        for a in angles:
            front(mesh, a, y, 1.05 - abs(a) * .003, .8, lift)

    # NAPE: the same coat in gold, so no gap shows under the mane.
    for y, angles, lift, mesh in ((3.3, (104, 130, 156, 204, 230, 256), .34, low), (3.95, (100, 126, 152, 180, 208, 234, 260), .36, light)):
        for a in angles:
            feather(mesh, chest, -.8, a, y, v(0, -1, .1), 1.2, .85, .18, lift=lift, blunt=.9)

    # HEAD: broad brow, square cheeks.
    hz = -1.45
    head = parts("Head", WHITE, on_head=True)
    head.loft([ring(4.05, .75, .7, .75, hz), ring(4.38, 1.34, 1.16, 1.1, hz, lift=[-.05, -.1, .12, -.04, -.1]),
               ring(4.95, 1.72, 1.32, 1.34, hz, lift=[.02, -.14, .1, -.14, .12]), ring(5.6, 1.5, 1.32, 1.34, hz, lift=[.05, .1, -.12, .14, -.1]),
               ring(6.1, 1.04, .92, 1.0, hz, lift=[.04, -.06, .06, -.06, .04]), ring(6.28, .5, .45, .55, hz)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    eyes(parts, skull, (.88, 5.1, hz - 1.0), 26, 1.2, rim=PALE, iris=(24, 74, 214), light=(96, 190, 255))
    beak, jaw = parts("Beak", BEAK, on_head=True), parts("BeakLow", BEAK_LOW, on_head=True)
    snout = lambda z, wide, up, mid, bottom: [v(-wide, mid, z), v(-wide * .55, up, z), v(wide * .55, up, z), v(wide, mid, z), v(0, bottom, z)]
    beak.skin([snout(hz - 1.0, .5, 5.56, 4.86, 4.74), snout(hz - 1.6, .52, 5.42, 4.78, 4.62), snout(hz - 2.1, .38, 5.14, 4.62, 4.46), snout(hz - 2.42, .2, 4.72, 4.3, 4.2), [v(0, 3.95, hz - 2.4)] * 5])
    jaw.skin([snout(hz - 1.0, .42, 4.8, 4.6, 4.3), snout(hz - 1.6, .34, 4.68, 4.52, 4.26), [v(0, 4.3, hz - 2.05)] * 5])
    # MANE: a windblown ruff, white in front, golden behind.
    mane = parts("Mane", YELLOW, on_head=True)
    for s in (-1, 1):
        for a, y, dy, l, w, lift in ((74, 5.2, .1, 1.5, .74, .5), (72, 4.72, -.3, 1.6, .8, .6), (70, 4.36, -.8, 1.3, .74, .5)):
            feather(head, skull, hz, a * s, y, radial((a + 56) * s) + v(0, dy, 0), l, w, .24, lift, blunt=.8)
        for a, y, dy, l, w, lift in ((104, 5.45, .35, 1.6, .76, .5), (102, 4.95, -.05, 1.75, .84, .62), (100, 4.5, -.6, 1.6, .84, .6)):
            feather(mane, skull, hz, a * s, y, radial((a + 50) * s) + v(0, dy, 0), l, w, .24, lift, blunt=.8)
    for a in (124, 152, 180, 208, 236):
        feather(mane, skull, hz, a, 4.5, DOWN, 1.6, .95, .24, .7, blunt=.8)
    for a in (112, 139, 166, 194, 221, 248):
        feather(head, skull, hz, a, 5.05, DOWN, 1.5, 1.0, .24, .6, blunt=.8)
    for a in (124, 152, 180, 208, 236):
        feather(mane, skull, hz, a, 5.6, DOWN, 1.35, .95, .24, .55, blunt=.8)
    # CROWN: a heavy circlet, dipping to a point between the eyes, with lit stones.
    crown, gems = parts("Crown", CROWN, on_head=True), parts("CrownGlow", GEM, "Neon", on_head=True)
    n = 12
    def band(y, r, tall):
        # The front dips, the back rides up.
        return [v(np.sin(a) * r * 1.04, y + tall * (1 if i % 2 == 0 else -.0) + (.0 if i else -.22), hz + .05 - np.cos(a) * r * .94) for i, a in enumerate(np.arange(n) * 2 * np.pi / n)][::-1]
    crown.skin([band(5.82, 1.4, 0), band(5.96, 1.6, 0), band(6.22, 1.56, 0), band(6.34, 1.38, 0), band(6.05, 1.0, 0)])
    for i in range(0, n, 2):
        a = i * 2 * np.pi / n
        d = v(np.sin(a), 0, -np.cos(a))
        o = v(0, 6.2, hz + .05) + d * v(1.5, 0, 1.38)
        tall = 1.1 if i == 0 else .95
        crown.horn([o - UP * .15, o + UP * tall * .42 + d * .18, o + UP * tall + d * .3], [.62, .5, 0], .22, d)
        crystal(gems, tuple(o + UP * (-.3 if i else -.42) + d * .14), tuple(o + UP * (.24 if i else .5) + d * .26), .32 if i else .46)
    # Dark lids, so it looks noble instead of surprised.
    for s in (-1, 1):
        tube(mane, [v(.2 * s, 5.56, hz - 1.38), v(.8 * s, 5.8, hz - 1.45), v(1.5 * s, 5.9, hz - 1.0), v(2.35 * s, 6.3, hz - .1)], [(.18, .11), (.28, .14), (.28, .16), 0])
    # EARS: feathered, laid back.
    base = v(1.3, 5.75, hz + .35)
    ear = Mesh("", 0)
    way, face = unit(v(.95, .9, .75)), v(.5, .2, -1)
    ear.horn([base - way * .35, base + way * .55, base + way * 1.9], [.6, .8, 0], .26, face)
    ear.horn([base - way * .3 + v(.05, -.2, .05), base + way * .4 + v(.2, -.32, .1), base + way * 1.15 + v(.35, -.4, .15)], [.5, .62, 0], .22, face)
    mane.tris += ear.tris + ear.mirrored("").tris

    # WINGS: a high arched arm; long feathers fall from it. u is outward, w up, d to the front.
    pivot = v(.95, 3.25, -.1)
    yaw = np.radians(32)
    U, N = v(np.cos(yaw), 0, np.sin(yaw)), v(np.sin(yaw), 0, -np.cos(yaw))
    P = lambda u, w, d=0.: pivot + U * u + UP * w + N * (d + .035 * max(u, 0) ** 2)
    wing, mid, tip, glow = (Mesh("WingR" + k, c, m, pivot=pivot) for k, c, m in (("", PALE, "Stud"), ("Mid", YELLOW, "Stud"), ("Tip", BRONZE, "Stud"), ("Glow", GLOW, "Neon")))
    bone = [(-.4, -.25), (.55, .9), (1.4, 2.35), (2.5, 3.3), (3.6, 3.45)]
    def spot(k):
        k = np.clip(k, 0, 1) * 4; i = min(int(k), 3)
        return np.array(bone[i]) * (1 - k + i) + np.array(bone[i + 1]) * (k - i)
    tube(wing, [P(*q) for q in bone] + [P(4.2, 3.25)], [(.4, .5), (.42, .54), (.4, .5), (.36, .46), (.26, .34), 0], up=N)
    ends = [(5.7, 4.75), (6.6, 3.7), (6.7, 2.2), (6.1, .85), (5.0, -.2), (3.7, -.95), (2.7, -1.2), (1.8, -1.15)]
    def fan(mesh, reach, d, width, thick, count, shift=0., lit=False):
        for i in range(count):
            j = shift + i * (7 - 2 * shift) / (count - 1)
            a = min(int(j), 6)
            e = np.array(ends[a]) * (1 - j + a) + np.array(ends[a + 1]) * (j - a)
            r = spot(1 - .82 * j / 7)
            e = r + (e - r) * reach
            flat, long = unit((-(e - r)[1], (e - r)[0])), np.linalg.norm(e - r)
            up, deep = U * flat[0] + UP * flat[1], d + (.05 if i % 2 else -.05)
            at = plume(mesh, P(*r, deep * .6), P(*e, deep), width, thick, N, up * long * .07, .7)
            if lit and i % 2 == 0:
                for s in (1, -1):
                    glow.horn([at(k) + N * s * thick * .8 for k in (.66, .8, .97)], [.12, .24, 0], .16, N * s)
    fan(tip, 1., 0., 1.12, .18, 8, lit=True)
    for s in (1, -1):
        fan(mid, .72, .24 * s, .98, .18, 7, .3)
        fan(wing, .44, .44 * s, .86, .18, 7, .2)
    for k in (.3, .52, .74, .93):  # shields along the arm
        c, q = spot(k), spot(min(k + .1, 1)) - spot(k - .1)
        for s in (1, -1):
            scale(mid, P(*c, .4 * s), N * s, -(U * q[0] + UP * q[1]), .9, .72, .22, .24)
    for m in (wing, mid, tip, glow):
        m.tris = [(t - pivot) * .9 + pivot for t in m.tris]
        parts.pair(m)

    # FRONT LEGS: feathered thighs, scaled shanks, big talons.
    pivot = v(.85, 2.5, -.95)
    leg, thigh, claw = Mesh("LegFR", BEAK, pivot=pivot), Mesh("LegFRLow", GOLD, pivot=pivot), Mesh("LegFRClaw", CLAW, pivot=pivot)
    X, Z, x, z = v(1, 0, 0), v(0, 0, 1), 1.12, -1.15
    flare(thigh, [(v(.95, 2.75, -1.0), X, Z, .5, .55), (v(1.08, 2.2, -1.05), X, Z, .74, .82), (v(x, 1.4, z), X, Z, .74, .8)], 6, .4, np.pi / 2)
    flare(thigh, [(v(1.05, 2.0, -1.05), X, Z, .4, .44), (v(x, 1.55, z), X, Z, .56, .62), (v(x, 1.0, z), X, Z, .56, .62)], 6, .34, np.pi / 2 + .5)
    loop = lambda y, r, t: [v(x + np.cos(t + k * np.pi / 3) * r * (1.12 if k % 2 else .95), y, z - np.sin(t + k * np.pi / 3) * r * 1.1) for k in range(6)]
    leg.loft([loop(.14, .4, .3), loop(.46, .31, .3), loop(.74, .38, .5), loop(1.0, .31, .3), loop(1.7, .34, .3)])
    def slab(p, wide, high, d):
        r = v(-d[2], 0, d[0]) * wide / 2
        return [p - r, p + r, p + r * .85 + UP * high * .7, p + UP * high, p - r * .85 + UP * high * .7]
    for a, length, wide in ((-34, 1.0, .42), (2, 1.16, .46), (38, 1.0, .42), (180, .72, .4)):
        d = radial(a); p = v(x, 0, z)
        leg.skin([slab(p + d * .02, wide * .9, .5, d), slab(p + d * length * .5, wide * 1.05, .48, d), slab(p + d * length * .82, wide * .75, .34, d), slab(p + d * length, wide * .45, .18, d)])
        claw.horn([p + d * length * .72 + UP * .18, p + d * (length + .14) + UP * .3, p + d * (length + .5) + UP * .02], [.24, .3, 0], .15, UP)
    for m in (leg, thigh, claw):
        parts.pair(m)

    # BACK LEGS: heavy haunches on round lion paws.
    pivot = v(.85, 2.3, 1.25)
    leg = Mesh("LegBR", YELLOW, pivot=pivot)
    tuft = Mesh("LegBRLow", GOLD, pivot=pivot)
    tube(leg, [v(.75, 2.7, 1.15), v(1.15, 2.1, 1.15), v(1.24, 1.35, 1.45), v(1.22, .5, 1.5)], [(.6, .62), (.76, .98), (.58, .66), (.5, .5)], BARREL, up=v(0, 0, -1))
    x, z = 1.24, 1.32
    paw = lambda y, k, f=1.: [v(x + a * k, y, z + b * k * (f if b < 0 else 1)) for a, b in ((-.36, -.72), (.36, -.72), (.64, -.25), (.6, .42), (.3, .66), (-.3, .66), (-.6, .42), (-.64, -.25))][::-1]
    leg.loft([paw(0, 1.02), paw(.34, 1.08), paw(.62, .88), paw(.9, .7)])
    for dx, turn, reach in ((-.42, -14, .4), (0, 0, .5), (.42, 14, .4)):
        d = radial(turn); r = v(-d[2], 0, d[0]) * .24
        p = v(x + dx, 0, z - .5)
        knuckle = lambda q, k, h: [q - r * k, q + r * k, q + r * k * .9 + UP * h * .6, q + UP * h, q - r * k * .9 + UP * h * .6]
        leg.skin([knuckle(p, .9, .5), knuckle(p + d * reach * .6, 1.1, .52), knuckle(p + d * reach, .6, .26)])
    for y, dz, l, w in ((1.55, .25, .85, .7), (2.0, -.25, 1.0, .84), (2.05, .4, 1.0, .84), (2.55, .05, 1.0, .9)):
        out = v(1, .15, .1)
        at = hit([leg], v(6, y, 1.2 + dz), v(-1, 0, 0))
        if at is not None:
            scale(tuft, at, out, v(0, -1, .35), l, w, .2, .28, sink=.12, blunt=.6)
    tuft.horn([v(1.2, 1.35, 1.7), v(1.22, 1.15, 2.2), v(1.24, .72, 2.5)], [.5, .5, 0], .24, v(0, .4, 1))
    parts.pair(leg); parts.pair(tuft)

    # TAIL: a strong lion's whip with a big flame-shaped tuft.
    pivot = v(0, 2.35, 1.75)
    tail, taillow, tailglow = parts("Tail", YELLOW, pivot=pivot), parts("TailLow", BRONZE, pivot=pivot), parts("TailGlow", GLOW, "Neon", pivot=pivot)
    path = [v(0, 2.4, 1.5), v(0, 2.3, 2.4), v(0, 1.95, 3.2), v(0, 2.0, 4.0), v(0, 2.7, 4.6), v(0, 3.6, 4.6), v(0, 4.3, 4.25)]
    tube(tail, path, [.52, .44, .38, .34, .32, .3, .28])
    def tier(mesh, y0, z0, k, teeth, cut, turn, way=v(0, 1, .12)):
        way = unit(way); s = X; f = np.cross(s, way); o = v(0, y0, z0)
        flare(mesh, [(o, s, f, .3 * k, .3 * k), (o + way * .45 * k, s, f, .86 * k, .8 * k), (o + way * 1.1 * k, s, f, .62 * k, .58 * k)], teeth, cut, turn)
    tier(taillow, 3.6, 4.6, 1., 6, .6, 0, v(0, 1, -.1))
    tier(tail, 4.2, 4.42, .92, 6, .7, .5, v(0, 1, .1))
    tier(taillow, 4.9, 4.5, .66, 5, .6, 0, v(0, 1, .25))
    tailglow.horn([v(0, 4.9, 4.5), v(0, 5.8, 4.72), v(0, 6.8, 5.2)], [.4, .56, 0], .28, v(1, 0, 0))
    # The eye sockets go with the mane: one draw call less.
    rim = next(m for m in parts if m.name == "EyeRim")
    mane.tris += rim.tris
    parts.remove(rim)
    # A baby's head: everything on it grows around the neck.
    neck = v(0, 4.0, -1.1)
    for m in parts:
        if m.on_head:
            m.tris = [(t - neck) * 1.14 + neck for t in m.tris]
    return drop(parts)
