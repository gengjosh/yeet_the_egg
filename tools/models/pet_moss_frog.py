"""Moss Frog: squats under a coat of moss leaves with a toadstool on its head.   python tools/models/pet_kit.py moss_frog"""
import numpy as np

from pet_clover_fox import bib, unit
from pet_kit import Parts, drop, eyes, feather, hit, radial, ring
from pet_magma_dragon import tube
from sculpt import Mesh, v

NAME = "Moss Frog"
SKIN, LIGHT, SHADE = (116, 214, 58), (160, 236, 88), (56, 158, 62)
MOSS_LOW, MOSS, MOSS_TOP = (22, 88, 62), (38, 134, 70), (120, 186, 44)
CREAM, MOUTH, BLUSH = (242, 246, 178), (92, 36, 58), (255, 142, 120)
CAP, CAP_LOW, STEM, GILL = (255, 72, 62), (206, 34, 60), (255, 240, 208), (232, 190, 150)
UP = v(0, 1, 0)


def toadstool(parts, foot, top, size, on_head, turn=0.):
    """A leaning stem, a frilled gill skirt and a chopped, spotted cap."""
    foot, top = v(*foot), v(*top)
    def mesh(name, color):
        name += "Head" if on_head else ""
        return next((m for m in parts if m.name == name), None) or parts(name, color, on_head=on_head)
    axis = unit(top - foot); X = unit(np.cross(axis, v(0, .2, -1))); Z = np.cross(X, axis)
    def loop(c, h, r, n, wave=0., drop=0.):
        return [c + axis * (h * size + (drop if i % 2 else -drop) * size)
                + (X * np.cos(a) - Z * np.sin(a)) * r * size * (1 + (wave if i % 2 else -wave)) for i, a in enumerate(turn + np.arange(n) * 2 * np.pi / n)]
    stem = mesh("Stem", STEM)
    stem.loft([loop(foot, 0, .34, 6, .1), loop((foot + top) / 2, 0, .24, 6, -.08), loop(top, .1, .3, 6, .08)])
    stem.loft([loop(top, -.34, .5, 10, .16, .09), loop(top, -.16, .27, 10)])
    gills, cap = mesh("Gills", GILL) if on_head else stem, mesh("Cap", CAP)
    low = mesh("CapLow", CAP_LOW) if on_head else cap
    gills.loft([loop(top, -.02, .3, 10), loop(top, -.06, .9, 10, .04), loop(top, .14, .8, 10)])
    low.loft([loop(top, -.12, .92, 10, .05, .07), loop(top, .06, 1.1, 10, .05, .07), loop(top, .3, .98, 10, .03, .06)])
    cap.loft([loop(top, .16, 1.0, 10, .04, .06), loop(top, .46, .94, 10, -.03, .05), loop(top, .84, .56, 10, .06, .03), loop(top, .98, .2, 10)])
    for k, (a, h, r) in enumerate(((.5, .52, .3), (1.75, .44, .24), (2.9, .54, .3), (4.05, .42, .25), (5.2, .52, .28), (1.1, 1.3, .24))):
        out = unit((X * np.cos(a + turn) + Z * np.sin(a + turn)) + axis * h * 1.3)
        o = top + axis * .25 * size
        at = hit([cap], o + out * 5, -out)
        side = unit(np.cross(out, axis + X * .1)); high = np.cross(side, out)
        stem.plate((at, side, high, out), [(x * r * size, y * r * size) for x, y in ((-1, -.2), (-.4, -.9), (.6, -.8), (1, .1), (.4, .9), (-.6, .8))], -.1 * size, .06 * size, .74)


def build():
    parts = Parts()

    # BODY: a squat bean, wide at the hips.
    low, body = parts("BodyLow", SHADE), parts("Body", SKIN)
    waist = ring(1.3, 1.5, 1.2, 1.4, .3, lift=[.1, -.08, .1, -.08, .08])
    low.loft([ring(.3, .9, .7, 1.0, .35), ring(.72, 1.36, 1.05, 1.4, .35), waist])
    body.loft([waist, ring(1.85, 1.34, 1.1, 1.24, .15, lift=[-.05, .08, -.08, .08, -.05]), ring(2.35, .95, .8, .9, -.05), ring(2.6, .6, .5, .5, -.1)])
    trunk = [Mesh("", 0)]
    trunk[0].tris = low.tris + body.tris

    # BELLY: three pale tiers.
    belly = parts("Belly", CREAM)
    for top, hem, span, points, cut, out in ((1.25, .4, 44, 2, .24, .14), (1.7, .86, 56, 3, .24, .2), (2.2, 1.34, 60, 4, .22, .26)):
        bib(belly, trunk, v(0, 0, 0), top, hem, span, points, cut, out)

    # ARMS: straight and turned in, like a proud little sumo.
    arms, hands = parts("Arms", SKIN), parts("Hands", LIGHT)
    def toe(mesh, start, turn, length, wide):
        d, r = radial(turn), radial(turn + 90) * wide / 2
        p = v(*start)
        def slab(q, k, high):
            return [q - r * k, q + r * k, q + r * k * .8 + UP * high * .7, q + UP * high, q - r * k * .8 + UP * high * .7]
        mesh.skin([slab(p - d * .1, .8, .3), slab(p + d * length * .45, .55, .2), slab(p + d * length * .72, 1.05, .28), slab(p + d * length, .6, .16)])
    for s in (-1, 1):
        tube(arms, [(.95 * s, 1.95, -.55), (1.36 * s, 1.35, -.95), (1.2 * s, .7, -1.2), (1.05 * s, .2, -1.3)], [.5, .56, .42, .4])
        for turn, length in ((-38, .6), (2, .72), (42, .62)):
            toe(hands, (1.08 * s, 0, -1.36), turn * s, length, .42)

    # LEGS: thigh folded up beside the body, shin back down, a long foot forward.
    pivot = v(1.15, 1.0, .75)
    thigh, shin, foot = Mesh("FootR", SKIN, pivot=pivot), Mesh("FootRLow", SHADE, pivot=pivot), Mesh("FootRTip", LIGHT, pivot=pivot)
    tube(thigh, [(.9, .9, 1.25), (1.45, 1.2, .95), (1.85, 1.55, .3), (2.05, 1.6, -.3), (2.1, 1.35, -.62)], [.5, .86, .84, .6, .26], twist=.15)
    tube(shin, [(2.1, 1.3, -.42), (2.2, .85, .3), (2.1, .4, .95), (1.95, .24, 1.3)], [.36, .42, .38, .2])
    tube(shin, [(2.05, .26, 1.2), (2.16, .24, .4), (2.26, .22, -.3)], [(.26, .26), (.34, .24), (.44, .2)])
    for turn, length in ((-20, .92), (10, 1.1), (40, .95)):
        toe(foot, (2.26, 0, -.25), turn, length, .5)
    for m in (thigh, shin, foot):
        parts.pair(m)
    spots = Mesh("FootRMid", MOSS, pivot=pivot)
    def leaf(mesh, at, out, flow, length, width, thick=.16, lift=.25):
        at, out, flow = v(*at), unit(out), unit(flow)
        root = at - out * .1
        mesh.horn([root, root + flow * length * .45 + out * (lift * .6 + .1), root + flow * length + out * lift], [width * .7, width, 0], thick, out)
    for z, y, l, w in ((.95, 1.5, .95, .74), (.35, 1.9, .95, .8)):
        for dx, out, flow in ((.0, (.5, 1, 0), (.25, -.1, 1)), (.35, (1, .5, 0), (.2, -.55, 1))):
            p = hit([thigh], v(1.45, 1.2, z) + unit(out) * 4, -unit(out))
            leaf(spots, p, out, flow, l, w)
    parts.pair(spots)

    # COAT: tiers of moss leaves down the back, dark below, bright on top.
    m1, m2, m3 = parts("MossLow", MOSS_LOW), parts("Moss", MOSS), parts("MossTop", MOSS_TOP)
    for y, angles, mesh, length, width, lift in ((1.1, (112, 140, 166, 194, 220, 248), m1, 1.0, .84, .46), (1.6, (100, 127, 153, 180, 207, 233, 260), m2, .95, .84, .46),
                                                  (2.02, (112, 142, 167, 193, 218, 248), m3, .85, .76, .42), (2.36, (90, 126, 160, 200, 234, 270), m2, .8, .72, .4)):
        for a in angles:
            feather(mesh, trunk, a, y, v(0, -1, 0) + radial(a) * .35, length, width, .18, lift, blunt=.7)

    # HEAD: very wide and flat, cream jaw, a grin from cheek to cheek.
    head, jaw, mouth = parts("Head", SKIN, on_head=True), parts("Jaw", CREAM, on_head=True), parts("Mouth", MOUTH, on_head=True)
    grin = [-.16, .06, .5, .2, .0]
    lip = lambda y, k: ring(y, 2.06 * k, 1.46 * k, 1.2 * k, -.35, lift=grin)
    jaw.loft([ring(1.98, .9, .8, .7, -.3), ring(2.2, 1.6, 1.22, 1.0, -.35, lift=[-.05, -.02, .1, .04, 0]), lip(2.46, .97), lip(2.52, .8)])
    mouth.loft([lip(2.47, .93), lip(2.7, .93)])
    head.loft([lip(2.68, .85), lip(2.6, 1.03), ring(3.0, 2.14, 1.5, 1.3, -.35, lift=[-.06, .06, .24, .1, -.04]),
               ring(3.34, 1.84, 1.24, 1.22, -.3, lift=[.06, -.06, .08, -.08, .06]), ring(3.66, 1.2, .8, .9, -.2), ring(3.78, .6, .4, .5, -.2)])
    blush = parts("Blush", BLUSH, on_head=True)
    for s in (-1, 1):
        n = unit(v(.18 * s, .5, -1)); p = hit([head], v(.22 * s, 3.04, -.6) + n * 4, -n)
        X = unit(np.cross(n, UP)); mouth.plate((p, X, np.cross(X, n), n), [(-.08, -.05), (0, -.08), (.08, -.02), (.06, .07), (-.05, .07)], -.05, .025, .8)
        n = unit(v(.75 * s, -.1, -.8)); p = hit([head], v(1.3 * s, 2.98, -.7) + n * 4, -n)
        X = unit(np.cross(n, UP)); blush.plate((p, X, np.cross(X, n), n), [(-.26, -.04), (-.12, -.15), (.14, -.14), (.26, .02), (.12, .15), (-.14, .14)], -.1, .07, .8)

    # EYES: two turrets on the crown with heavy lids.
    lids = parts("Lids", SHADE, on_head=True)
    for s in (-1, 1):
        d = radial(12 * s); c = v(1.06 * s, 3.86, -.72)
        tube(head, [c - d * 1.0 - UP * .3, c - d * .6, c, c + d * .5, c + d * .68], [.3, .74, .92, .8, .62],
             shape=[(.42, .96), (.96, .4), (1., -.42), (.4, -1.), (-.4, -1.), (-1., -.42), (-.96, .4), (-.42, .96)])
        X = radial(12 * s + 90)
        lids.horn([c + d * .5 - X * s * .9 + UP * .3, c + d * .6 - X * s * .5 + UP * .74, c + d * .62 + UP * .84, c + d * .6 + X * s * .54 + UP * .66, c + d * .45 + X * s * 1.0 + UP * .16],
                  [.26, .44, .5, .42, .2], .24, d + UP * .5)

    eyes(parts, head, (1.06, 3.88, -.72), 12, 1.06, rim=LIGHT, iris=(214, 92, 14), light=(255, 206, 60))
    # Moss hood behind the eyes, hanging over the nape.
    h1, h2 = parts("HoodLow", MOSS, on_head=True), parts("Hood", MOSS_TOP, on_head=True)
    for a, y in ((104, 2.95), (132, 3.0), (163, 3.0), (197, 3.0), (228, 3.0), (256, 2.95)):
        feather(h1, [head], a, y, v(0, -1, 0) + radial(a) * .3, 1.0, .9, .2, .4, blunt=.75)
    for a, y in ((118, 3.4), (148, 3.42), (180, 3.45), (212, 3.42), (242, 3.4)):
        feather(h2, [head], a, y, v(0, -1, 0) + radial(a) * .4, .9, .84, .2, .4, blunt=.75)
    # A fringe falls between the eyes; dark freckles run round the cheeks.
    for x, mesh, z, length, w in ((-.24, h1, -.72, .74, .5), (.26, h1, -.72, .66, .5), (0, h2, -.66, 1.05, .56)):
        q = hit([head], v(x, 9, z), v(0, -1, 0))
        mesh.horn([q - UP * .12, q + v(x * .1, .06, -length * .5), q + v(x * .3, -.34 * length, -length)], [w * .8, w, 0], .2, v(0, 1, -.5))
    for a, y, r in ((64, 3.12, .2), (80, 3.3, .26), (97, 3.08, .2), (52, 3.32, .13)):
        for s in (-1, 1):
            n = radial(a * s); q = hit([head], n * 6 + UP * y, -n); X = np.cross(n, UP)
            lids.plate((q, X, UP, n), [(x * r, z * r) for x, z in ((-1, -.1), (-.5, -.8), (.5, -.7), (1, .1), (.4, .8), (-.5, .7))], -.16, .06, .75)
    for s in (-1, 1):
        d, c = radial(12 * s), v(1.06 * s, 3.86, -.72)
        for out, mesh, start, length in ((v(.1 * s, 1, 0), h2, .15, 1.0), (v(s, .55, 0), h1, .3, 1.05), (v(-.8 * s, .8, 0), h1, .1, .9), (v(.6 * s, .9, 0), h2, -.25, 1.0)):
            out = unit(out)
            p = hit([head], c - d * start + out * 4, -out)
            flow = unit(-d + v(.25 * s, -.35, 0))
            mesh.horn([p - out * .12 + d * .15, p + out * .22 + flow * length * .4, p + out * .24 + flow * length], [.6, .82, 0], .2, out)
    toadstool(parts, (0, 3.5, -.1), (.12, 4.75, .1), 1.05, True)
    toadstool(parts, (.55, 1.9, 1.0), (.75, 2.6, 1.65), .5, False, .4)
    toadstool(parts, (-.62, 1.5, 1.2), (-.9, 2.05, 1.95), .4, False, .9)
    return drop(parts)
