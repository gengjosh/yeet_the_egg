"""Solar Roc: an eagle the size of a temple that carries the sun behind its head.   python tools/models/pet_kit.py solar_roc"""
import numpy as np

from pet_clover_fox import flare, unit
from pet_cosmic_stag import fit, lock, star
from pet_kit import Parts, eyes, feather, radial, ring
from pet_magma_dragon import surface, tube
from pet_stormfeather_phoenix import plume
from sculpt import Mesh, v

NAME = "Solar Roc"
GIANT = True
CRIMSON, FLAME, GOLD, LIGHT = (150, 28, 30), (244, 96, 20), (255, 180, 28), (255, 232, 138)
CREAM, GLOW, TALON = (255, 250, 232), (255, 214, 64), (64, 26, 44)
X, Y, Z = v(1, 0, 0), v(0, 1, 0), v(0, 0, 1)
# The head is sculpted round the origin at the chick's size, then grown and moved.
NECK, HEAD_AT, HEAD_SIZE = v(0, 2.3, 0), v(0, 4.35, -.75), 1.2


def build():
    parts = Parts()

    # BODY: upright, the chest thrown out, tapering into the tail.
    body, low, belly, glow = parts("Body", FLAME), parts("BodyLow", CRIMSON), parts("Belly", LIGHT), parts("Sun", GLOW, "Neon")
    middle = lambda y: v(0, y, np.interp(y, [1.2, 2.2, 3.3, 4.2, 5.1], [.75, .3, -.15, -.35, -.6]))
    loop = lambda y, w, d, k=0: [middle(y) + v(np.cos(a) * w, .07 * (-1) ** i, -np.sin(a) * d) for i, a in enumerate(np.arange(10) * np.pi / 5 + np.pi / 10)]
    body.loft([loop(1.0, .7, .7), loop(1.5, 1.35, 1.3), loop(2.4, 1.72, 1.6), loop(3.4, 1.8, 1.6), loop(4.2, 1.4, 1.25), loop(5.0, .95, .9)])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    # Back and flanks: rows of broad feathers, dark below, flame above.
    for mesh, y, angles, l, w in ((low, 1.7, (84, 112, 140, 168), 1.35, .95), (low, 2.35, (74, 100, 128, 156), 1.4, 1.), (body, 3.0, (84, 112, 140, 168), 1.35, .95), (body, 3.7, (76, 104, 132, 160), 1.3, .9), (low, 4.3, (90, 122, 154), 1.2, .85)):
        for a in angles:
            for s in (-1, 1):
                lock(mesh, trunk, middle(y), radial(a * s), v(0, -1, .16), l, w, .22, .26, .9)
    # Chest: a cuirass of pale feathers, each row ending in a point, the sun set in the middle.
    for mesh, y, angles, l, w in ((belly, 1.75, (-40, -13, 13, 40), .95, .8), (belly, 2.3, (-54, -27, 0, 27, 54), 1.0, .84), (belly, 2.85, (-42, -14, 14, 42), 1.0, .86), (belly, 3.4, (-58, -29, 0, 29, 58), 1.0, .88), (belly, 4.0, (-46, -15, 15, 46), 1., .86)):
        for a in angles:
            lock(mesh, trunk, middle(y), radial(a), v(0, -1, -.05), l, w, .2, .2, .95)
    gold = parts("Gold", GOLD)
    chest = [Mesh("", 0)]
    chest[0].tris = belly.tris + body.tris
    at = surface(chest, middle(3.1), -Z)
    star(gold, at - Z * .02, v(0, .1, -1), .86, 8, .62, .26)
    star(glow, at - Z * .1, v(0, .1, -1), .46, 6, .7, .5)
    for s in (-1, 1):  # a collar of gold that holds it
        for a0, a1, y0, y1 in ((16, 44, 3.35, 3.7), (40, 74, 3.62, 4.15)):
            spots = [surface(chest, middle(y0 + (y1 - y0) * k), radial((a0 + (a1 - a0) * k) * s)) for k in (0, .5, 1)]
            gold.horn(spots, [.24, .34, .16], .26, radial((a0 + a1) / 2 * s))

    # WINGS: the sun coming up. Wide open, drawn in their own plane: u outward, w up, d towards the front.
    pivot = v(1.15, 3.9, .1)
    yaw = np.radians(27)
    U, N = v(np.cos(yaw), 0, np.sin(yaw)), v(np.sin(yaw), 0, -np.cos(yaw))
    P = lambda u, w, d=0.: pivot + U * u + Y * w + N * (d + .045 * max(u, 0) ** 2)
    wing, mid, tip, lit = (Mesh("WingR" + n, c, m, pivot=pivot) for n, c, m in (("", LIGHT, "Stud"), ("Mid", GOLD, "Stud"), ("Tip", FLAME, "Stud"), ("Glow", GLOW, "Neon")))
    deep = Mesh("WingRLow", CRIMSON, pivot=pivot)
    bone = [(-.5, -.5), (.5, .25), (1.4, 1.15), (2.2, 1.75), (3.0, 1.95)]
    def spine(k):
        k = np.clip(k, 0, 1) * (len(bone) - 1); i = min(int(k), len(bone) - 2)
        return np.array(bone[i]) + (np.array(bone[i + 1]) - bone[i]) * (k - i)
    tube(mid, [P(*b) for b in bone], [(.5, .56), (.54, .64), (.52, .6), (.46, .5), (.2, .2)], up=N)
    ends = [(3.7, 5.0), (4.9, 4.6), (5.8, 3.7), (6.2, 2.45), (6.1, 1.1), (5.6, -.2), (4.7, -1.25), (3.5, -1.95), (2.2, -2.3)]
    def fan(mesh, reach, d, width, count, shift=0., vein=()):
        for i in range(count):
            j = shift + i * (len(ends) - 1 - shift) / (count - 1); a = min(int(j), len(ends) - 2)
            end = np.array(ends[a]) + (np.array(ends[a + 1]) - ends[a]) * (j - a)
            start = spine(1 - .85 * j / (len(ends) - 1))
            end = start + (end - start) * reach
            flat = unit((-(end - start)[1], (end - start)[0])); long = np.hypot(*(end - start))
            up, off = U * flat[0] + Y * flat[1], d + (.05 if i % 2 else -.05)
            line = plume(mesh, P(*start, off * .5), P(*end, off), width * (1 if i % 2 else .9), .18, N, -up * long * .09)
            if i in vein:
                for q in (1, -1):
                    lit.horn([line(k) + N * .1 * q for k in (.62, .76, .9)], [.1, .3, 0], .14, N * q)
    fan(deep, 1., -.02, .78, 9, .45)
    fan(tip, 1., .05, 1.12, 9, vein=range(9))
    for s in (1, -1):
        fan(mid, .7, .24 * s, .98, 8, .4)
        fan(wing, .43, .46 * s, .84, 8, .3)
    # A small sun at the wrist, both faces.
    for s in (1, -1):
        star(lit, P(2.1, 1.65, .5 * s), N * s, .5, 8, .6, .4, up=Y)
    for m in (wing, mid, tip, lit, deep):
        parts.pair(m)

    # TAIL: a broad half wheel, three deep.
    pivot = v(0, 1.7, 1.1)
    tail, tailmid, taillow, taillit = parts("Tail", GOLD, pivot=pivot), parts("TailMid", LIGHT, pivot=pivot), parts("TailLow", FLAME, pivot=pivot), parts("TailGlow", GLOW, "Neon", pivot=pivot)
    for i, a in enumerate(np.linspace(-66, 66, 7)):
        r = np.radians(a)
        way = unit(v(np.sin(r) * 1.05, -.1 + .85 * np.cos(r), np.cos(r) * .8))
        face = unit(v(np.sin(r) * .2, 1, -.8))
        root = v(0, 1.75, .8)
        up = np.cross(way, np.cross(face, way))
        for mesh, l, w, off in ((taillow, 4.2, 1.3, 0), (tail, 3.1, 1.05, .18), (tail, 3.1, 1.05, -.18), (tailmid, 2.0, .8, .34)):
            l *= 1 - .1 * abs(a) / 66
            plume(mesh, root + up * off * .4, root + way * l + up * (off + .3), w, .2, up, -up * .28, .72)
        for q in (1, -1):
            o = root + way * 3.45 * (1 - .1 * abs(a) / 66) + up * (.14 * q + .06)
            taillit.horn([o - way * .3, o, o + way * .5], [.12, .36, 0], .16, up * q)

    # FEET: feathered trousers, gilded shanks, talons that could lift a bridge.
    pivot = v(.85, 1.7, .2)
    thigh, foot, claw = Mesh("FootR", CRIMSON, pivot=pivot), Mesh("FootRLow", GOLD, pivot=pivot), Mesh("FootRClaw", TALON, pivot=pivot)
    at = lambda y: v(.92, y, .12)
    flare(thigh, [(at(2.1), X, -Z, .5, .5), (at(1.5), X, -Z, .74, .8), (at(1.15), X, -Z, .66, .72)], 7, .34, .3)
    tube(foot, [at(1.5), at(.95), at(.3)], [(.36, .36), (.3, .32), (.36, .38)], up=-Z)
    for angle, l in ((-34, 1.05), (4, 1.2), (42, 1.05), (182, .75)):
        d, p = radial(angle), at(0)
        r = v(-d[2], 0, d[0])
        slab = lambda k, w, h, y=0.: [p + d * k - r * w + Y * y, p + d * k + r * w + Y * y, p + d * k + r * w * .8 + Y * (y + h * .7), p + d * k + Y * (y + h), p + d * k - r * w * .8 + Y * (y + h * .7)]
        foot.skin([slab(0, .3, .5), slab(l * .5, .24, .4), slab(l * .72, .28, .46), slab(l, .16, .26)])
        claw.horn([p + d * l * .84 + Y * .24, p + d * (l + .3) + Y * .28, p + d * (l + .62) + Y * .0], [.24, .24, 0], .24, v(0, 1, 0) + d * .3)
    for m in (thigh, foot, claw):
        parts.pair(m)

    # HEAD: white-crowned, flat-browed, hook-beaked.
    head = parts("Head", CREAM, on_head=True)
    head.loft([ring(1.95, .95, .85, .95), ring(2.4, 1.38, 1.24, 1.3, lift=[-.05, -.08, .1, -.06, -.08]), ring(3.0, 1.52, 1.3, 1.38, lift=[.02, -.12, .1, -.1, .1]),
               ring(3.6, 1.4, 1.2, 1.4, lift=[.05, .08, -.1, .1, -.1]), ring(4.05, .95, .8, 1.05), ring(4.2, .5, .4, .6)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    eyes(parts, skull, (.78, 3.02, -1.1), 30, 1.0, rim=TALON, iris=(0, 96, 190), light=(70, 214, 255), tilt=.0)
    dark = next(m for m in parts if m.name == "EyeRim")
    beak, hook = parts("Beak", GOLD, on_head=True), parts("BeakLow", FLAME, on_head=True)
    beak.skin([[v(x * w, y0 + y * h, z) for x, y in ((-1, -.5), (-.62, .5), (0, 1.), (.62, .5), (1, -.5), (0, -.7))] for z, y0, w, h in ((-.95, 2.72, .52, .5), (-1.45, 2.7, .46, .48), (-1.9, 2.56, .34, .4), (-2.2, 2.28, .2, .28), (-2.24, 1.92, .03, .05))])
    hook.skin([[v(x * w, y0 + y * h, z) for x, y in ((-1, .5), (1, .5), (.6, -.6), (-.6, -.6))] for z, y0, w, h in ((-.95, 2.3, .4, .22), (-1.5, 2.28, .32, .18), (-1.86, 2.26, .12, .08))])
    for s in (-1, 1):
        dark.horn([v(.2 * s, 2.94, -1.6), v(.27 * s, 2.86, -1.74), v(.25 * s, 2.72, -1.86)], [.05, .12, .03], .1, v(.7 * s, .6, -.4))
        # Brows like drawn blades, gold, running out past the head.
        beak.horn([v(.1 * s, 3.3, -1.36), v(.62 * s, 3.66, -1.34), v(1.22 * s, 3.8, -.95), v(1.72 * s, 4.05, -.2), v(1.95 * s, 4.4, .4)], [.2, .36, .36, .26, 0], .26, v(.5 * s, .45, -1))
    # Nape and cheeks: long white hackles over flame.
    under = parts("HeadLow", FLAME, on_head=True)
    for s in (-1, 1):
        for m, a, y, dy, l, w, lift in ((head, 72, 2.45, -.75, 1.2, .74, .34), (head, 82, 2.85, -.4, 1.2, .74, .36), (head, 116, 2.7, -1.2, 1.5, .85, .4), (head, 150, 2.9, -1.4, 1.6, .9, .4), (head, 106, 3.4, -.35, 1.2, .7, .3),
                                        (under, 58, 2.15, -1.4, 1.25, .8, .36), (under, 96, 2.25, -1.3, 1.6, .95, .5), (under, 134, 2.2, -1.5, 1.7, 1., .5)):
            feather(m, skull, a * s, y, radial((a + 45) * s) + v(0, dy, 0), l, w, .24, lift, blunt=.85)
    feather(head, skull, 180, 3.0, v(0, -1, .2), 1.5, .9, .26, .4)
    for x, z, tx, ty, tz, w in ((0, -.5, 0, 5.3, .15, .6), (.42, -.3, .75, 5.0, .4, .5), (-.42, -.3, -.75, 5.0, .4, .5)):
        head.horn([v(x, 3.9, z), v(x * 1.2, 4.4, z - .05), v(tx, ty, tz)], [w * .8, w, 0], .26, v(x, .3, -1))

    # SUN DISC: a gilded wheel behind the head, a ring of fire in it, long and short rays.
    disc, fire, dawn = beak, parts("SunDisc", GLOW, "Neon", on_head=True), under
    hub, face = v(0, 3.75, 1.25), unit(v(0, .1, -1))
    side = X; top = np.cross(face, side); top = top if top[1] > 0 else -top
    n = 24
    edge = lambda r, d: [hub + (side * np.cos(a) + top * np.sin(a)) * r + face * d for a in np.arange(n) * 2 * np.pi / n]
    def hoop(mesh, r0, r1, d):
        loops = [edge(r0, -d), edge(r0, d * .8), edge((r0 + r1) / 2, d * 1.2), edge(r1, d * .8), edge(r1, -d), edge((r0 + r1) / 2, -d * 1.2)]
        mesh.solid([[loops[a][i], loops[a][(i + 1) % n], loops[(a + 1) % 6][(i + 1) % n], loops[(a + 1) % 6][i]] for a in range(6) for i in range(n)])
    hoop(disc, 1.72, 2.12, .16)
    hoop(fire, 1.4, 1.76, .1)
    dawn.skin([edge(.5, -.14)[::2], edge(1.45, -.1)[::2], edge(1.45, .06)[::2], edge(.5, .1)[::2]])
    disc.horn([v(0, 3.4, .7), hub + v(0, -.1, -.1), hub + v(0, 0, .3)], [.9, .8, .5], .8, Y)
    for i in range(16):
        a = i * np.pi / 8 + np.pi / 2
        d = side * np.cos(a) + top * np.sin(a)
        long = (1.25 if i % 4 == 0 else .95) if i % 2 == 0 else .6
        o = hub + d * 2.02
        (disc if i % 2 == 0 else dawn).horn([o, o + d * long * .34, o + d * long], [.44, .56 if i % 2 == 0 else .5, 0], .26, face)
        if i % 2 == 0:
            for q in (1, -1):
                fire.horn([o + d * .02 + face * .12 * q, o + d * long * .34 + face * .13 * q, o + d * long * .7 + face * .06 * q], [.12, .24, 0], .12, face * q)
    star(fire, hub - face * .3, -face, .8, 8, .6, .3)
    return fit(parts, NECK, HEAD_AT, HEAD_SIZE)
