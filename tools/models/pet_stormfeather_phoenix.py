"""Stormfeather Phoenix: a storm eagle with a lightning crown.   python tools/models/pet_kit.py stormfeather_phoenix"""
import numpy as np

from pet_kit import Parts, drop, eyes, feather, radial, ring
from sculpt import Mesh, v

NAME = "Stormfeather Phoenix"
GIANT = True
LIFT, HEAD, SCALE = .42, 1.12, .84
NAVY, ROYAL, SKY, ICE = (30, 42, 124), (34, 88, 214), (104, 184, 255), (232, 246, 255)
GOLD, GOLD_LOW, GLOW, CLAW = (255, 176, 40), (222, 116, 20), (255, 226, 50), (28, 28, 74)


def unit(a):
    a = np.asarray(a, float)
    return a / np.linalg.norm(a)


def plume(mesh, root, tip, width, thick, face, bow=(0, 0, 0), belly=.62):
    """A long curved blade, widest past its middle. `bow` pushes the middle sideways."""
    root, tip, bow = v(*root), v(*tip), v(*bow)
    at = lambda k: root + (tip - root) * k + bow * 4 * k * (1 - k)
    mesh.horn([at(0), at(.34), at(belly), at(1)], [width * .5, width * .86, width, 0], thick, v(*face))
    return at


def bolt(mesh, at, start, end, width, thick, face, side, swing, steps=5):
    """Lightning along a blade: a thin zigzag that pokes out on both faces."""
    pts = [at(start + (end - start) * k / steps) + side * swing * (0 if k in (0, steps) else (-1) ** k) * (1 - .5 * k / steps) for k in range(steps + 1)]
    mesh.horn(pts, [width * (1 - k / steps) ** .7 if k else width * .6 for k in range(steps + 1)], thick, face)


def crystal(mesh, root, tip, width, turn=0.):
    """A five-sided shard with a waist, a shoulder and a slanted point."""
    root, tip = v(*root), v(*tip)
    along = tip - root
    a = unit(np.cross(along, v(.3, .2, 1))); b = np.cross(unit(along), a)
    spin = [turn + k * 2 * np.pi / 5 for k in range(5)]
    loop = lambda k, r: [root + along * k + (a * np.cos(s) * (1.15 if i % 2 else .9) + b * np.sin(s)) * r * width for i, s in enumerate(spin)]
    mesh.skin([loop(0, .34), loop(.55, .5), loop(.72, .42), [tip] * 5])


def build():
    parts = Parts()

    # BODY: a deep eagle chest carried forward, narrowing to the hips.
    body = parts("Body", ROYAL)
    body.loft([ring(1.3, .42, .4, .6, .2), ring(1.8, .8, .7, 1.05, .15, lift=[.05, -.08, .06, -.04, .08]),
               ring(2.5, 1.08, 1.06, 1.1, 0, lift=[-.06, .1, -.08, .1, -.06]), ring(3.2, 1.22, 1.26, 1.0, -.1, lift=[.08, -.06, .1, -.08, .06]),
               ring(3.8, .82, .8, .8, -.08), ring(4.3, .66, .64, .68, -.1), ring(4.8, .7, .66, .7, -.12)])
    core = [Mesh("", 0)]
    core[0].tris = list(body.tris)
    low, top, belly = parts("BodyLow", NAVY), parts("BodyTop", SKY), parts("Belly", ICE)
    down = v(0, -1, 0)
    # Back and flanks: dark long plates below, brighter short ones above.
    for a in (84, 112, 140, 166, 194, 220, 248, 276):
        feather(low, core, a, 2.05, down, 1.0, .8, .18, lift=.42)
    for a in (97, 126, 153, 207, 234, 263):
        feather(body, core, a, 2.75, down, 1.05, .8, .18, lift=.4)
    for a in (112, 140, 165, 195, 220, 248):
        feather(top, core, a, 3.45, down, 1.0, .74, .18, lift=.42)

    # BREAST: overlapping tiers of broad pale feathers, longest in the middle, over blue ones.
    for a in (-60, -34, -11, 11, 34, 60):
        feather(top, core, a, 2.05, down, .95 - abs(a) * .004, .66, .13, lift=.12, blunt=.7)
    for y, angles, lift in ((2.42, (-46, -23, 0, 23, 46), .16), (2.86, (-60, -35, -12, 12, 35, 60), .2), (3.3, (-48, -24, 0, 24, 48), .24), (3.7, (-62, -36, -12, 12, 36, 62), .26)):
        for i, a in enumerate(angles):
            feather(belly, core, a, y - (.03 if i % 2 else 0), down, 1.02 - abs(a) * .005, .78, .12, lift=lift, blunt=1.)
    # NECK: hackles that the head sits in.
    for y, angles in ((4.05, (-150, -110, -72, -36, 0, 36, 72, 110, 150, 180)), (4.5, (-128, -90, -54, -18, 18, 54, 90, 128, 165, -165))):
        for a in angles:
            feather(top if y > 4.2 else belly if abs(a) < 80 else body, core, a, y, down, .95, .6, .13, lift=.26, blunt=.95)
    # COLLAR: gold blades that carry the storm crystal.
    collar, heart = parts("Collar", GOLD), parts("BodyGlow", GLOW, "Neon")
    for s in (-1, 1):
        plume(collar, (.05 * s, 3.1, -1.62), (1.5 * s, 4.02, -.8), .4, .16, (.4 * s, .1, -1), (0, -.1, -.12), .45)
        plume(collar, (.05 * s, 3.4, -1.6), (.95 * s, 4.1, -1.0), .3, .14, (.4 * s, .1, -1), (0, -.06, -.1), .45)
    low.plate((v(0, 3.25, -1.62), v(1, 0, 0), v(0, 1, .05), v(0, .05, -1)), [(-.3, .05), (-.2, .34), (.2, .34), (.3, .05), (.16, -.42), (0, -.66), (-.16, -.42)], -.3, .1, .85)
    heart.plate((v(0, 3.25, -1.68), v(1, 0, 0), v(0, 1, .05), v(0, .05, -1)), [(-.19, .06), (-.1, .24), (.12, .22), (.19, .02), (.02, -.48)], -.1, .1, .75, .06)

    # HEAD: broad flat brow, angled cheeks, narrowing into the neck.
    head = parts("Head", ROYAL, on_head=True)
    head.loft([ring(3.8, .72, .62, .68, -.1), ring(4.15, 1.14, 1.0, 1.0, -.12, lift=[-.06, -.1, .12, -.04, -.1]),
               ring(4.65, 1.42, 1.16, 1.2, -.12, lift=[.02, -.12, .1, -.12, .1]), ring(5.2, 1.3, 1.16, 1.2, -.1, lift=[-.06, .12, -.08, .12, -.1]),
               ring(5.62, .86, .78, .95, 0), ring(5.8, .42, .4, .5, .1)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    eyes(parts, skull, (.7, 4.64, -1.0), 25, size=1.14, rim=SKY, iris=(255, 140, 10), light=(255, 226, 90))

    # MANE: cheeks swept back and up, then long tiers down the nape.
    light, dark = parts("Mane", SKY, on_head=True), parts("ManeLow", NAVY, on_head=True)
    for s in (-1, 1):
        for a, y, dy, length, width, lift in ((82, 4.86, .75, 1.35, .56, .45), (80, 4.4, .25, 1.4, .64, .55), (84, 4.05, -.35, 1.1, .6, .45)):
            feather(light, skull, a * s, y, radial((a + 62) * s) + v(0, dy, 0), length, width, .2, lift, blunt=.8)
        for a, y, dy, length, width, lift in ((106, 5.1, .9, 1.5, .62, .4), (104, 4.62, .45, 1.7, .66, .5), (108, 4.15, -.1, 1.5, .7, .55)):
            feather(dark, skull, a * s, y, radial((a + 46) * s) + v(0, dy, 0), length, width, .2, lift, blunt=.7)
    for a in (138, 166, 194, 222):
        feather(dark, skull, a, 4.4, down, 1.35, .78, .2, .6)
    for a in (125, 152, 180, 208, 235):
        feather(head, skull, a, 4.9, down, 1.25, .76, .2, .55)
    for a in (138, 166, 194, 222):
        feather(light, skull, a, 5.4, down, 1.15, .66, .2, .55)

    # BEAK: a long heavy hook over a shorter jaw.
    gold, jaw = parts("Beak", GOLD, on_head=True), parts("BeakLow", GOLD_LOW, on_head=True)
    snout = lambda z, wide, up, mid, bottom: [v(-wide, mid, z), v(-wide * .5, up, z), v(wide * .5, up, z), v(wide, mid, z), v(0, bottom, z)]
    gold.skin([snout(-1.0, .4, 5.0, 4.46, 4.38), snout(-1.55, .38, 4.84, 4.42, 4.34), snout(-2.05, .26, 4.64, 4.3, 4.2), [v(0, 3.95, -2.34)] * 5])
    jaw.skin([snout(-1.0, .32, 4.42, 4.28, 4.02), snout(-1.55, .24, 4.36, 4.24, 3.98), [v(0, 4.02, -1.95)] * 5])
    # A diadem over the forehead, its ends swept back like horns, and dark lids under it.
    for s in (-1, 1):
        gold.horn([v(-.06 * s, 5.4, -1.2), v(.72 * s, 5.6, -1.06), v(1.24 * s, 5.68, -.5), v(1.62 * s, 5.9, .3), v(1.8 * s, 6.5, 1.0)], [.3, .32, .36, .34, 0], .24, v(.5 * s, .3, -1))
        gold.horn([v(.52 * s, 5.5, -1.08), v(.62 * s, 5.95, -1.06), v(.78 * s, 6.5, -.8)], [.3, .36, 0], .15, v(.3 * s, .3, -1))
        gold.horn([v(1.05 * s, 5.6, -.72), v(1.24 * s, 5.98, -.68), v(1.5 * s, 6.4, -.38)], [.28, .32, 0], .15, v(.7 * s, .3, -1))
        dark.horn([v(.16 * s, 5.08, -1.3), v(.66 * s, 5.36, -1.42), v(1.2 * s, 5.34, -.98), v(1.62 * s, 5.5, -.3)], [.22, .34, .3, 0], .2, v(.45 * s, .2, -1))
    # CROWN: tall flame blades that sweep back and curl, lightning between them.
    spark = parts("HeadGlow", GLOW, "Neon", on_head=True)
    def flame(mesh, a, z, rise, back, width):
        r = np.radians(a); way, side = v(np.sin(r), np.cos(r), 0), v(np.cos(r), -np.sin(r), 0)
        pts = [v(0, 5.3, z) + way * .15, v(0, 5.3, z + back * .3) + way * rise * .45, v(0, 5.3, z + back * .75) + way * rise * .78, v(0, 5.3, z + back) + way * rise]
        mesh.horn(pts, [width * .6, width, width * .75, 0], .2, v(0, .4, -1))
        return pts, side
    for a, rise in ((0, 3.0), (22, 2.85), (-22, 2.85), (48, 2.6), (-48, 2.6)):
        pts, side = flame(dark, a, .4, rise, 1.7, .8)
        path = lambda k: pts[1] * max(0, 1 - 2 * k) + pts[2] * (1 - abs(1 - 2 * k)) + pts[3] * max(0, 2 * k - 1)
        bolt(spark, path, .1, 1.02, .3, .32, v(0, .4, -1), side, .1, 4)
    for a, rise in ((11, 2.35), (-11, 2.35), (35, 2.15), (-35, 2.15)):
        flame(head, a, .1, rise, 1.15, .64)
        flame(head, a, .75, rise * .85, 1.9, .64)
    for a, rise in ((0, 1.95), (25, 1.7), (-25, 1.7)):
        flame(light, a, -.3, rise, .75, .56)
        flame(light, a, 1.0, rise * .7, 1.5, .56)
    gold.horn([v(0, 5.25, -1.22), v(0, 5.6, -1.2), v(0, 6.15, -1.1), v(0, 6.95, -.75)], [.3, .56, .5, 0], .16, v(0, .4, -1))
    crystal(spark, (0, 5.42, -1.32), (0, 6.3, -1.2), .34)

    # WINGS: raised high, drawn in their own plane: u outward, w up, d towards the front.
    pivot = v(.95, 3.3, .3)
    yaw = np.radians(34)
    U, N = v(np.cos(yaw), 0, np.sin(yaw)), v(np.sin(yaw), 0, -np.cos(yaw))
    P = lambda u, w, d=0.: pivot + U * u + v(0, w, 0) + N * (d + .04 * max(u, 0) ** 2)
    wing, mid, tip, glow = (Mesh("WingR" + n, c, m, pivot=pivot) for n, c, m in (("", SKY, "Stud"), ("Mid", ROYAL, "Stud"), ("Tip", NAVY, "Stud"), ("Glow", GLOW, "Neon")))
    bone = [(-.35, -.2), (.5, .2), (1.35, .6), (1.9, 1.5), (2.05, 2.4)]
    def spine(k):
        k = np.clip(k, 0, 1) * (len(bone) - 1); i = min(int(k), len(bone) - 2)
        (a, b), (c, d) = bone[i], bone[i + 1]
        return a + (c - a) * (k - i), b + (d - b) * (k - i)
    arm = []
    for (u, w), size, (nu, nw) in zip(bone, (.5, .56, .52, .48, .26), ((-.3, 1), (-.4, 1), (-.7, .7), (-.95, .3), (-.98, .2))):
        arm.append([P(u + nu * size * x, w + nw * size * x, size * y) for x, y in ((1, .1), (.35, .8), (-.6, .55), (-.9, -.1), (-.5, -.7), (.4, -.75))])
    wing.skin(arm)
    ends = [(1.9, 5.95), (3.4, 5.6), (4.75, 4.65), (5.5, 3.25), (5.55, 1.7), (4.85, .25), (3.8, -.65), (2.5, -1.15)]
    def fan(mesh, reach, d, width, thick, count, shift=0., lit=()):
        for i in range(count):
            j = min(i * (len(ends) - 1 - shift) / (count - 1) + shift, len(ends) - 1); a = int(j); b = min(a + 1, len(ends) - 1)
            eu, ew = np.array(ends[a]) * (1 - j + a) + np.array(ends[b]) * (j - a)
            su, sw = spine(1 - .8 * j / (len(ends) - 1))
            eu, ew = su + (eu - su) * reach, sw + (ew - sw) * reach
            flat = unit((-(ew - sw), eu - su))
            long = np.hypot(eu - su, ew - sw)
            deep = d + (.04 if i % 2 else -.04)
            up = U * flat[0] + v(0, flat[1], 0)
            at = plume(mesh, P(su, sw, deep * .5), P(eu, ew, deep), width, thick, N, -up * long * .1)  # sagging, so the tip curls up like a flame
            if i in lit:
                bolt(glow, at, .4, .97, .34, thick * 1.5, N, up, .13, 4)
    fan(tip, 1., 0., 1.08, .17, 8, lit=(1, 3, 5))
    for s in (1, -1):
        fan(mid, .7, .22 * s, .92, .17, 7, .4)
        fan(wing, .43, .42 * s, .74, .17, 7)
    glow.horn([P(1.75, 1.9, .3), P(1.45, 2.75, .3), P(1.8, 2.85, .3), P(1.35, 4.1, .2)], [.3, .44, .4, 0], .22, N)
    for m in (wing, mid, tip, glow):
        parts.pair(m)

    # TAIL: long stems that sweep out low, curl up and open into flame-shaped fans with a storm eye.
    pivot = v(0, 2.1, .95)
    tail, tailmid, tailtip, tailglow = (parts("Tail" + n, c, m, pivot=pivot) for n, c, m in (("", SKY, "Stud"), ("Mid", ROYAL, "Stud"), ("Tip", NAVY, "Stud"), ("Glow", GLOW, "Neon")))
    gem = parts("TailBelly", GOLD, pivot=pivot)
    def train(a, length, rise, lean, size):
        r = np.radians(a); out = v(np.sin(r), 0, np.cos(r))
        root = v(0, 2.0, .5) + out * .1
        neck = root + out * length + v(0, .25, 0)
        way = unit(v(np.sin(np.radians(lean)), np.cos(np.radians(lean)), .28))
        tailtip.horn([root, root + out * length * .5 + v(0, -.25, 0), neck, neck + way * .7], [.8, .66, .6, .5], .26, unit(v(0, 1, 0) - out * .4))
        face = unit(np.cross(np.cross(way, v(0, 0, 1)), way))
        for mesh, k, d, w in ((tailtip, 1., 0., 1.3), (tailmid, .84, .13, 1.), (tail, .6, .25, .7)):
            for sign in ((1, -1) if d else (1,)):
                o = neck + face * d * sign * size + way * .1
                mesh.horn([o, o + way * .3 * rise * k - face * .1, o + way * .58 * rise * k - face * .08, o + way * rise * k + face * .25], [.35 * size, w * size, w * .85 * size, 0], .2 * size, face)
        x = np.cross(face, way)
        for sign in (1, -1):
            o = neck + face * .4 * sign * size + way * (.1 + .1 * rise)
            tailglow.horn([o, o + way * .13 * rise, o + way * .34 * rise], [.12, .4 * size, 0], .16, face * sign)
            gem.horn([neck - way * .1, neck + way * .16 + x * .3 * size * sign, neck + way * .55 + x * .52 * size * sign], [.32, .28, 0], .34 * size, face)
    for a, length, rise, lean, size in ((0, 3.7, 3.9, 0, 1.15), (30, 3.7, 3.5, 24, 1.08), (-30, 3.7, 3.5, -24, 1.08), (62, 3.6, 2.9, 48, 1.), (-62, 3.6, 2.9, -48, 1.)):
        train(a, length, rise, lean, size)
    for a in (-48, -16, 16, 48):
        r = np.radians(a); out = v(np.sin(r), 0, np.cos(r))
        tailmid.horn([v(0, 2.35, .5) + out * .1, v(0, 2.3, .5) + out * 1.4, v(0, 2.7, .5) + out * 2.3, v(0, 3.7, .5) + out * 2.8], [.5, .85, .8, 0], .2, unit(v(0, 1, 0) - out * .5))

    # LEGS: feathered thighs, scaled gold shanks and big hooked talons.
    pivot = v(.72, 1.85, .1)
    foot, thigh, claw = Mesh("FootR", GOLD, pivot=pivot), Mesh("FootRLow", NAVY, pivot=pivot), Mesh("FootRClaw", CLAW, pivot=pivot)
    loop = lambda x, y, z, r, turn=.3: [v(x + np.cos(turn + k * np.pi / 3) * r * (1.1 if k % 2 else .95), y, z - np.sin(turn + k * np.pi / 3) * r * 1.1) for k in range(6)]
    thigh.loft([loop(.84, 1.0, 0, .34), loop(.84, 1.45, .02, .56), loop(.7, 2.1, .1, .46)])
    for a in range(0, 360, 60):
        d = radial(a + 20)
        thigh.horn([v(.8, 1.75, .05) + d * .4, v(.84, 1.35, .02) + d * .62, v(.86, .72, .02) + d * .5], [.4, .5, 0], .14, d)
    foot.loft([loop(.86, .12, .02, .32), loop(.86, .4, .02, .24), loop(.86, 1.15, 0, .27)])
    def slab(p, wide, high, way):
        r = v(-way[2], 0, way[0]) * wide / 2
        return [p - r, p + r, p + r * .8 + v(0, high * .7, 0), p + v(0, high, 0), p - r * .8 + v(0, high * .7, 0)]
    for a, length, wide in ((-30, .95, .36), (4, 1.1, .4), (38, .95, .36), (180, .7, .34)):
        d = radial(a); p = v(.86, 0, 0)
        foot.skin([slab(p + d * .02, wide * .9, .4, d), slab(p + d * length * .55, wide, .42, d), slab(p + d * length * .85, wide * .7, .3, d), slab(p + d * length, wide * .4, .16, d)])
        claw.horn([p + d * length * .74 + v(0, .16, 0), p + d * (length + .14) + v(0, .26, 0), p + d * (length + .46) + v(0, .02, 0)], [.2, .24, 0], .13, v(0, 1, 0))
    for m in (foot, thigh, claw):
        parts.pair(m)
    # The head rides on the neck; then all of it shrinks into the box every creature must fit.
    neck = v(0, 3.9, -.1)
    for m in parts:
        m.tris = [((t - neck) * HEAD + neck + v(0, LIFT, -.05) if m.on_head else t) * SCALE for t in m.tris]
        if m.pivot is not None:
            m.pivot = m.pivot * SCALE
    return drop(parts)
