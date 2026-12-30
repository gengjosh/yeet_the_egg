"""Stainglass Swan: an ice swan whose raised wings are church windows.   python tools/models/pet_kit.py stainglass_swan"""
import numpy as np

from pet_clover_fox import curve
from pet_elderleaf_beetle import DOWN, UP, bent, fit, panel, rim, vein
from pet_kit import Parts, drop, eyes, hit, radial, ring
from pet_magma_dragon import scale, tube, unit
from pet_stormfeather_phoenix import crystal
from sculpt import Mesh, v

NAME = "Stainglass Swan"
GIANT = True
SNOW, ICE, BLUE, DEEP = (242, 250, 255), (172, 216, 252), (78, 150, 240), (34, 74, 190)
LEAD, GLOW, BEAK = (24, 24, 64), (182, 92, 255), (255, 168, 60)


def window(tone, lead, at, P, count, cuts, cover=.72, thick=.09, wide=.17, high=.15):
    """`count` feathers of glass framed in lead. P(k, t) is the point a share t along the
    line between feather k-1 and k; `tone(i, j)` picks the mesh of a pane."""
    for i in range(count):
        a, b, m = i, i + 1, i + .5
        near = lambda k: m + (k - m) * cover
        for j, (t0, t1) in enumerate(zip(cuts, cuts[1:] + (1.,))):
            if j == len(cuts) - 1:  # the free end: narrower, then a point
                shape = [P(a, t0), P(b, t0), P(near(b), .86), P(m, 1.), P(near(a), .86)]
            else:
                shape = [P(a, t0), P(b, t0), P(b, t1), P(m, t1 + .02), P(a, t1)]
            panel(tone(i, j), at, shape, -thick, thick, (1., .45), bump=.13)
            if j:
                vein(lead, at, [P(a, t0), P(m, t0 + .02), P(b, t0)], [wide * .8] * 3, high * .9 + .02 * (i % 2))
        rim(lead, at, [P(a, cuts[0]), P(b, cuts[0]), P(b, cuts[-1]), P(near(b), .86), P(m, 1.), P(near(a), .86), P(a, cuts[-1])],
            wide * (1.15 if i % 2 else 1.), high + .03 * (i % 2))


def fan_of(turn, reach):
    """Lines that all start in one point: the plan of a fan."""
    n = len(turn) - 1
    def P(k, t):
        a = np.radians(np.interp(k, range(n + 1), turn))
        r = np.interp(k, np.arange(n) + .5, reach) * t
        return v(np.cos(a) * r, np.sin(a) * r)
    return P


def wing_of(bone, turn, reach):
    """Lines that start along an arm: the plan of a bird's wing."""
    n = len(turn) - 1
    def P(k, t):
        a, r = np.radians(np.interp(k, range(n + 1), turn)), np.interp(k, range(n + 1), reach)
        return curve(bone, k / n * (len(bone) - 1)) + v(np.cos(a), np.sin(a)) * r * t
    return P


def build():
    parts = Parts()

    # BODY: a boat of a breast, rising to the tail.
    body = parts("Body", SNOW)
    hull = Mesh("", 0)
    hull.skin([[v(x * w, y + (o * (up if o > 0 else dn)), z) for x, o in ((.36, 1.), (.84, .6), (1., 0), (.84, -.6), (.4, -1.), (-.4, -1.), (-.84, -.6), (-1., 0), (-.84, .6), (-.36, 1.))]
               for z, y, w, up, dn in ((-2.0, 2.5, .6, .6, .7), (-1.55, 2.35, 1.12, .95, 1.1), (-.6, 2.2, 1.45, 1.05, 1.2), (.5, 2.2, 1.4, .95, 1.1), (1.4, 2.4, 1.05, .75, .85), (2.1, 2.7, .55, .45, .45))])
    path = [v(0, 2.5, -1.2), v(0, 3.55, -2.25), v(0, 4.75, -2.0), v(0, 5.8, -1.1), v(0, 6.8, -1.15)]
    ts = np.linspace(0, 4, 9)
    tube(hull, [curve(path, t) for t in ts], [(.95, .9), (.9, .85), (.78, .74), (.64, .6), (.56, .54), (.5, .5), (.48, .48), (.48, .48), (.52, .52)], up=v(0, 0, 1))
    body.tris += hull.tris
    hull = [hull]
    pale, blue = parts("BodyTop", ICE), parts("BodyLow", BLUE)

    def plates(mesh, z, degrees, y, *a, flow=(0, -.45, 1), **k):
        for s in ((-1, 1) if degrees % 180 else (1,)):
            t = np.radians(degrees); out = v(np.sin(t) * s, np.cos(t), 0); c = v(0, y, z)
            scale(mesh, hit(hull, c + out * 6, -out), out, v(*flow), *a, **k)
    for z in (-.9, -.2, .5, 1.1):
        plates(blue, z, 128, 2.3, 1.0, .8, .18, .24)
    for z in (-.9, -.3, .3, .9, 1.45):
        plates(pale, z, 98, 2.3, 1.0, .82, .18, .28)
        plates(body, z + .1, 66, 2.3, 1.0, .84, .18, .3)
    for z in (-.3, .3, .9, 1.4):
        plates(body, z, 28, 2.3, 1.0, .8, .18, .3)
    for a, y in ((180, 2.0), (148, 2.1), (212, 2.1), (164, 2.45), (196, 2.45)):
        d = radial(a); q = hit(hull, v(0, y, .9) + d * 5, -d)
        scale(blue if y < 2.05 else pale, q, d, v(0, -1, .2), .95, .8, .18, .24)
    # BREAST and NECK: tiers of long feathers, blue at the bottom, snow at the top.
    belly = parts("Belly", ICE)
    belly.tris, pale.name = pale.tris, "Belly"
    parts.remove(pale); pale = belly
    for y, angles, mesh, l in ((1.75, (-60, -30, 0, 30, 60), blue, .9), (2.25, (-72, -45, -15, 15, 45, 72), pale, 1.0), (2.75, (-80, -56, -28, 0, 28, 56, 80), body, 1.0)):
        for a in angles:
            d = radial(a); q = hit(hull, v(0, y, -.9) + d * 6, -d)
            scale(mesh, q, d, DOWN, l, .74, .18, .26, blunt=.8)
    for k, t in enumerate(np.linspace(.75, 3.6, 9)):
        c, way = curve(path, t), unit(curve(path, t - .15) - curve(path, t + .15))
        for a in np.arange(0, 360, 51.4) + 25.7 * (k % 2):
            side = v(1, 0, 0); front = unit(np.cross(side, way)); out = side * np.sin(np.radians(a)) + front * np.cos(np.radians(a))
            q = hit(hull, c + out * 1.6, -out)
            if q is not None:
                scale(pale if k == 1 else body, q, out, way, .8 - .035 * k, .64 - .03 * k, .14, .3, blunt=.8)

    # HEAD
    hz = -1.35
    head = parts("Head", SNOW, on_head=True)
    head.loft([ring(5.2, .5, .5, .5, hz), ring(5.45, .92, .86, .8, hz, lift=[-.05, -.08, .08, -.04, -.08]),
               ring(5.95, 1.16, .98, .94, hz, lift=[.02, -.12, .08, -.1, .08]), ring(6.5, 1.04, .94, .94, hz, lift=[.05, .08, -.08, .1, -.08]),
               ring(6.9, .7, .62, .7, hz), ring(7.05, .34, .3, .36, hz)])
    skull = Mesh("", 0); skull.tris = list(head.tris); skull = [skull]
    eyes(parts, skull, (.58, 6.08, -2.1), 28, .9, rim=ICE, iris=(120, 40, 214), light=(224, 150, 255))
    lead, beak = parts("HeadTrim", LEAD, on_head=True), parts("Beak", BEAK, on_head=True)
    cheek = parts("Cheeks", ICE, on_head=True)
    nib = lambda z, w, up, mid, low: [v(-w, mid, z), v(-w * .5, up, z), v(w * .5, up, z), v(w, mid, z), v(0, low, z)]
    lead.skin([nib(-2.0, .42, 6.3, 5.86, 5.56), nib(-2.38, .36, 6.12, 5.8, 5.58), nib(-2.56, .3, 5.98, 5.76, 5.6)])
    beak.skin([nib(-2.45, .27, 5.98, 5.76, 5.64), nib(-2.9, .3, 5.84, 5.66, 5.56), nib(-3.2, .24, 5.74, 5.6, 5.52), nib(-3.36, .1, 5.64, 5.56, 5.5)])
    lead.skin([nib(-2.3, .2, 5.66, 5.6, 5.44), nib(-3.12, .16, 5.6, 5.54, 5.42)])
    for s in (-1, 1):
        # Lead lids sweep back from the beak like a mask.
        lead.horn([v(.24 * s, 6.22, -2.3), v(.62 * s, 6.62, -2.26), v(1.02 * s, 6.62, -1.9), v(1.4 * s, 6.6, -1.35)], [.16, .22, .2, 0], .16, v(.5 * s, .4, -1))
        for y, l, dy in ((5.75, 1.0, .25), (5.5, .85, -.15), (6.1, .9, .6)):
            d = radial(82 * s); q = hit(skull, v(0, y, hz) + d * 6, -d)
            scale(cheek, q, d, v(.3 * s, dy, 1), l, .5, .15, .4, blunt=.7, point=.6)
    for a in (120, 150, 180, 210, 240):
        d = radial(a)
        for y, l in ((5.75, .85), (6.3, .95)):
            q = hit(skull, v(0, y, hz) + d * 6, -d)
            scale(head if y > 6 else cheek, q, d, DOWN, l, .62, .15, .4, blunt=.8)
    # CROWN: a lead band with tall ice shards, glowing at the front and the tips.
    ice, fire = parts("Crown", BLUE, on_head=True), parts("HeadGlow", GLOW, "Neon", on_head=True)
    for a, l, lean in ((0, 1.75, .12), (42, 1.4, .34), (-42, 1.4, .34), (84, 1.1, .6), (-84, 1.1, .6), (180, 1.5, .3), (134, 1.2, .45), (-134, 1.2, .45)):
        d = radial(a); root = v(0, 6.72, hz) + d * v(.62, 1, .55)
        crystal(fire if a == 0 else ice, root, root + unit(UP + d * lean) * l, .56 if a == 0 else .5)
        if a:
            crystal(fire, root, root + unit(UP + d * lean) * (l + .16) - unit(np.cross(UP, d)) * .02, .2)
        lead.horn([root + d * .1 - UP * .14 + radial(a - 90) * .32, root + d * .2 + UP * .06, root + d * .1 - UP * .14 + radial(a + 90) * .32], [.12, .3, .12], .16, d)

    # WINGS: windows held high, an arm of snowy feathers along their root.
    pivot = v(1.05, 2.7, .1)
    arm, leading, light, mid, dark, glow = (Mesh("WingR" + n, c, m, pivot=pivot) for n, c, m in (
        ("", SNOW, "Stud"), ("Claw", LEAD, "Stud"), ("Tip", ICE, "Stud"), ("Mid", BLUE, "Stud"), ("Low", DEEP, "Stud"), ("Glow", GLOW, "Neon")))
    at = bent((.85, 2.5, .3), (.0, 1, .0), (-.55, 0, 1), lambda x, y: .3 * np.sin(np.clip(x / 4, 0, 1) * np.pi) - .03 * y)
    bone = [v(0, 0), v(.62, .95), v(1.2, 1.9), v(1.5, 2.75)]
    plan = wing_of(bone, [-34, -24, -13, -2, 10, 22, 34, 46, 58, 71], [2.4, 2.9, 3.35, 3.75, 4.15, 4.5, 4.7, 4.65, 4.25, 3.5])
    tones = [light, mid, dark]
    window(lambda i, j: glow if (i + j * 2) % 7 == 4 else tones[(j + i) % 3], leading, at, plan, 9, (.06, .3, .5, .7))
    # The arm: three rows of snowy coverts over the roots of the glass, on both faces.
    tube(arm, [v(.4, 2.2, .1)] + [at(*p) for p in bone] + [at(*(bone[3] + v(.3, .55)))], [.6, .56, .46, .38, .3, .12], up=v(0, 0, -1))
    for face in (-1, 1):
        f = unit(at(1, 1, face) - at(1, 1))
        for row, (l, w, off, mesh) in enumerate(((1.45, .74, .1, light), (1.05, .68, .24, arm), (.7, .56, .4, arm))):
            for k in np.arange(.3 + .25 * (row % 2), 9, 1.15 - .1 * row):
                r, e = plan(k, .0), plan(k, 1.)
                d = unit(at(*e) - at(*r)); q = at(*r) + f * (off + .1)
                mesh.horn([q - d * .2, q + d * l * .45 + f * .1, q + d * l - f * .06], [w * .65, w, 0], .16, f)
    arm.horn([at(*bone[3]), at(*(bone[3] + v(.2, .55))), at(*(bone[3] + v(.25, 1.35)))], [.5, .5, 0], .3, v(0, 0, -1))
    # Opened a little, so they never meet when they flap upward.
    c, k = np.cos(.14), np.sin(.14)
    turn = np.array([[c, k, 0], [-k, c, 0], [0, 0, 1]])
    for m in (arm, leading, light, mid, dark, glow):
        m.tris = [(t - pivot) @ turn.T + pivot for t in m.tris]
        parts.pair(m)

    # The head was drawn lower: up it goes, onto the long neck.
    for m in parts:
        if m.on_head:
            m.tris = [(t - v(0, 5.4, hz)) * 1.12 + v(0, 6.5, hz) for t in m.tris]

    # BACK: a rose window between the wings.
    trim, shine, deep = parts("Trim", LEAD), parts("BodyGlow", GLOW, "Neon"), pale
    q = hit(hull, v(0, 8, .45), DOWN)
    rose = bent(q - UP * .05, (0, .12, 1), (0, 1, -.12), lambda x, y: .32 - .2 * (x * x + y * y))
    circle = lambda r, n=8, o=.5: [(r * np.cos(a), r * np.sin(a)) for a in (np.arange(n) + o) * 2 * np.pi / n]
    for i in range(8):
        a0, a1 = i * np.pi / 4 + np.pi / 8, (i + 1) * np.pi / 4 + np.pi / 8
        w = lambda a, r: v(np.cos(a) * r, np.sin(a) * r)
        panel(deep if i % 2 else blue, rose, [w(a0, .34), w(a0, .98), w((a0 + a1) / 2, 1.12), w(a1, .98), w(a1, .34)], -.3, .1, (1., .4), bump=.1)
        vein(trim, rose, [w(a0, .3), w(a0, 1.0)], [.13, .13], .22)
    rim(trim, rose, circle(1.02, 8, .5), .24, .26); rim(trim, rose, circle(.36, 8, .5), .15, .24)
    panel(shine, rose, circle(.3), -.2, .2, (1., .4), bump=.1)

    # TAIL: a small window of its own, fanned up behind.
    pivot = v(0, 2.7, 1.6)
    tail, tlead, t1, t2, tglow = (parts("Tail" + n, c, m, pivot=pivot) for n, c, m in (("", SNOW, "Stud"), ("Claw", LEAD, "Stud"), ("Mid", BLUE, "Stud"), ("Low", ICE, "Stud"), ("Glow", GLOW, "Neon")))
    fan = bent((0, 2.45, 1.4), (0, .75, 1), (0, 1, -.75), lambda x, y: -.12 * x * x + .05 * y * y)
    window(lambda i, j: tglow if i == 3 and j else (t1, t2)[(i + j) % 2], tlead, fan, fan_of([146, 130, 114, 98, 82, 66, 50, 34], [2.5, 3.0, 3.45, 3.8, 3.45, 3.0, 2.5]), 7, (.27, .56))
    for a, l in ((-50, 1.2), (-18, 1.45), (18, 1.45), (50, 1.2)):
        t = np.radians(a)
        for f in (-1, 1):
            r = fan(0, .1, .16 * f); d = fan(np.sin(t) * l, np.cos(t) * l, .22 * f) - r
            tail.horn([r, r + d * .5, r + d], [.45, .62, 0], .18, unit(fan(0, .5, f) - fan(0, .5)))

    # FEET: short lead legs and webbed ice feet.
    foot, shin = (Mesh("FootR" + n, c, pivot=v(.62, 1.35, .1)) for n, c in (("", BLUE), ("Claw", LEAD)))
    tube(shin, [v(.55, 1.6, .1), v(.68, .9, .2), v(.7, .22, .0)], [.4, .24, .24], up=v(0, 0, -1))
    foot.skin([[v(.7 + x * k, y, -.1 + z * k) for x, z in ((-.18, .4), (.18, .4), (.62, -.7), (.3, -.62), (.0, -.98), (-.3, -.62), (-.62, -.7))] for k, y in ((1.05, 0), (.95, .16), (.3, .42))])
    for a in (-31, 0, 31):
        d = radial(a); p = v(.7, .16, -.05)
        shin.horn([p, p + d * .5 + UP * .1, p + d * (1.2 if a else 1.3) - UP * .12], [.2, .2, 0], .14, UP)
    parts.pair(foot); parts.pair(shin)
    # The eye sockets share the cheeks' colour: one draw call less.
    socket = next(m for m in parts if m.name == "EyeRim")
    cheek.tris += socket.tris
    parts.remove(socket)
    fit(parts, 7.75 / max(t[:, 1].max() for m in parts for t in m.tris))
    return drop(parts)
