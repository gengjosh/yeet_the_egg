"""Prism Peacock: its tail is a full rainbow of bordered plumes with crystal eyes.

python tools/models/pet_kit.py prism_peacock
The fan moves in three parts (WingR red and orange, Tail in the middle, WingL blue and
violet), so it opens and closes a little like a real one.
"""
import numpy as np

from pet_clover_fox import curve
from pet_elderleaf_beetle import DOWN, UP, bent, fit, panel, rim, vein
from pet_kit import Parts, drop, eyes, hit, radial, ring
from pet_magma_dragon import scale, tube, unit
from pet_stormfeather_phoenix import crystal
from sculpt import Mesh, v

NAME = "Prism Peacock"
GIANT = True
INK, DEEP, VIOLET, LILAC, PEARL = (36, 20, 76), (74, 40, 164), (118, 74, 232), (178, 146, 255), (240, 232, 255)
GLOW, BEAK = (232, 250, 255), (255, 186, 48)
HUES = ((250, 46, 66), (255, 132, 26), (255, 216, 36), (62, 208, 74), (32, 206, 220), (44, 112, 250), (206, 66, 240))


def gem(mesh, at, x, y, size, depth):
    """A cut crystal that sticks out of both faces of a bent sheet."""
    loop = lambda k, z: [at(x + np.cos(a) * size * k * .72, y + np.sin(a) * size * k, z) for a in np.arange(6) * np.pi / 3 + np.pi / 6]
    mesh.skin([loop(.35, -depth), loop(1., -depth * .35), loop(1., depth * .35), loop(.35, depth)])


def build():
    parts = Parts()

    # BODY: a proud upright chest on a slim neck.
    core = Mesh("", 0)
    core.loft([ring(1.05, .55, .5, .7, .25), ring(1.55, 1.05, .95, 1.2, .1, lift=[.04, -.06, .05, -.04, .05]),
               ring(2.35, 1.3, 1.3, 1.2, -.05, lift=[-.05, .07, -.05, .06, -.05]), ring(3.05, 1.12, 1.15, .95, -.25, lift=[.05, -.05, .07, -.05, .05]),
               ring(3.65, .8, .78, .7, -.45), ring(4.2, .6, .58, .56, -.55), ring(4.75, .55, .52, .55, -.6)])
    body, low, light = parts("Body", VIOLET), parts("BodyLow", DEEP), parts("BodyTop", LILAC)
    body.tris += core.tris
    core = [core]
    def coat(mesh, y, angles, *a, z=-.1, flow=DOWN, **k):
        for t in angles:
            d = radial(t); q = hit(core, v(0, y, z) + d * 6, -d)
            if q is not None:
                scale(mesh, q, d, flow, *a, **k)
    coat(low, 1.85, range(20, 360, 40), 1.0, .84, .18, .26, blunt=.8)
    coat(body, 2.45, range(80, 290, 40), 1.05, .84, .18, .28, blunt=.8)
    coat(low, 2.95, range(100, 280, 32), 1.0, .72, .16, .3, blunt=.8, z=-.3)
    # BREAST: bright scales, lightest at the top, like a coat of light.
    belly = parts("Belly", PEARL)
    for y, angles, mesh, l in ((2.0, (-48, -16, 16, 48), body, 1.0), (2.4, (-64, -32, 0, 32, 64), light, 1.0), (2.85, (-48, -16, 16, 48), belly, .98), (3.25, (-62, -31, 0, 31, 62), belly, .92)):
        coat(mesh, y, angles, l, .8, .17, .24, blunt=.85, point=.66)
    for k, (y, mesh) in enumerate(((3.65, light), (3.95, body), (4.25, light), (4.52, body))):
        coat(mesh, y, np.arange(0, 360, 45) + 22.5 * (k % 2), .72, .56, .13, .3, blunt=.8, z=-.5)

    # HEAD
    hz = -.75
    head = parts("Head", VIOLET, on_head=True)
    head.loft([ring(4.35, .55, .5, .5, hz), ring(4.62, 1.02, .92, .88, hz, lift=[-.05, -.08, .08, -.04, -.08]),
               ring(5.12, 1.28, 1.06, 1.02, hz, lift=[.02, -.12, .08, -.1, .08]), ring(5.68, 1.12, 1.0, 1.0, hz, lift=[.05, .08, -.08, .1, -.08]),
               ring(6.08, .76, .66, .74, hz), ring(6.24, .36, .3, .38, hz)])
    skull = Mesh("", 0); skull.tris = list(head.tris); skull = [skull]
    eyes(parts, skull, (.62, 5.2, -1.6), 26, .98, rim=PEARL, iris=(226, 60, 150), light=(255, 170, 214))
    ink, beak, pale = parts("HeadTrim", INK, on_head=True), parts("Beak", BEAK, on_head=True), parts("Cheeks", PEARL, on_head=True)
    shine = parts("HeadGlow", GLOW, "Neon", on_head=True)
    nib = lambda z, w, up, mid, lo: [v(-w, mid, z), v(-w * .5, up, z), v(w * .5, up, z), v(w, mid, z), v(0, lo, z)]
    beak.skin([nib(-1.5, .34, 5.32, 4.92, 4.84), nib(-1.95, .3, 5.16, 4.88, 4.8), nib(-2.3, .16, 4.94, 4.76, 4.66), [v(0, 4.48, -2.48)] * 5])
    ink.skin([nib(-1.5, .28, 4.88, 4.76, 4.52), nib(-1.9, .22, 4.82, 4.72, 4.54), [v(0, 4.6, -2.22)] * 5])
    for s in (-1, 1):
        # Painted lids that end in an upward flick, with a pearl stripe under the eye.
        ink.horn([v(.2 * s, 5.5, -1.82), v(.62 * s, 5.8, -1.76), v(1.12 * s, 5.82, -1.32), v(1.62 * s, 6.2, -.7)], [.14, .24, .22, 0], .16, v(.5 * s, .4, -1))
        for y, l, dy, mesh in ((4.95, 1.1, .3, pale), (4.66, .95, -.15, head), (5.28, 1.0, .65, head)):
            d = radial(84 * s); q = hit(skull, v(0, y, hz) + d * 6, -d)
            scale(mesh, q, d, v(.35 * s, dy, 1), l, .52, .15, .4, blunt=.7, point=.6)
    for y, l, mesh in ((4.9, .85, pale), (5.45, 1.0, head)):
        for a in (120, 150, 180, 210, 240):
            d = radial(a); q = hit(skull, v(0, y, hz) + d * 6, -d)
            scale(mesh, q, d, DOWN, l, .64, .15, .4, blunt=.8)
    # CREST: five stalks, each with a small prism.
    for a, l in ((0, 1.5), (26, 1.3), (-26, 1.3), (52, 1.0), (-52, 1.0)):
        t = np.radians(a); d = unit(v(np.sin(t), np.cos(t), .12))
        root = v(np.sin(t) * .35, 6.0, hz + .05)
        ink.horn([root, root + d * l * .6, root + d * l], [.2, .13, .1], .09, v(0, 0, -1))
        tip = root + d * l
        crystal(shine, tip - d * .12, tip + d * .5, .27)
        for s in (-1, 1):
            w = unit(np.cross(d, v(0, 0, 1))) * s
            pale.horn([tip - d * .34, tip - d * .05 + w * .15, tip + d * .22 + w * .3], [.12, .16, 0], .1, v(0, 0, -1))
    # A gem on the brow in an ink setting.
    out = unit(v(0, .25, -1)); q = hit(skull, v(0, 5.72, -9), v(0, 0, 1))
    f = bent(q, unit(UP + v(0, 0, .25)), out)
    o = [(0, -.34), (.2, -.05), (.14, .22), (0, .34), (-.14, .22), (-.2, -.05)]
    panel(ink, f, [(x * 1.5, y * 1.4) for x, y in o], -.2, .1, (1., .5)); panel(shine, f, o, 0, .2, (1., .4))

    # THE FAN --------------------------------------------------------------------
    hub = v(0, 2.45, .95)
    sheet = lambda lift: bent(hub + v(0, 0, lift), (0, 1, .24), (0, -.24, 1), lambda x, y: -.03 * (x * x + y * y))
    groups = {}
    def part_of(hue):
        """Which moving part a hue belongs to, and its mesh there."""
        limb, ending = (("WingR", ""), ("WingR", "Mid"), ("Tail", ""), ("Tail", "Mid"), ("Tail", "Tip"), ("WingL", ""), ("WingL", "Mid"))[hue]
        for e, c, m in ((ending, HUES[hue], "Stud"), ("Claw", INK, "Stud"), ("Glow", GLOW, "Neon")):
            if limb + e not in groups:
                groups[limb + e] = parts(limb + e, c, m, pivot=hub)
        near = {0: 1, 1: 0, 2: 3, 3: 4, 4: 3, 5: 6, 6: 5}[hue]
        return groups[limb + ending], near, groups[limb + "Claw"], groups[limb + "Glow"]

    def plume(degrees, reach, hue, lift, k=1.):
        """Stalk, barbs, a bordered head and its crystal eye."""
        fill, near, edge, glow = part_of(hue)
        core_ = part_of(near)[0]
        a = np.radians(degrees); d = v(np.cos(a), np.sin(a)); w = v(d[1], -d[0]); at = sheet(lift)
        P = lambda x, r: d * r + w * x
        # The head: a drop with shoulders and a stepped point.
        h = reach - 1.0 * k
        drop_ = [(-.12, -1.35), (-.36, -.75), (-.6, -.1), (-.56, .42), (-.27, .7), (0, 1.0), (.27, .7), (.56, .42), (.6, -.1), (.36, -.75), (.12, -1.35)]
        shape = [P(x * k, h + y * k) for x, y in drop_]
        panel(fill, at, shape, -.1, .1, (1., .5), centre=P(0, h), bump=.06)
        rim(edge, at, shape, .17 * k, .2)
        ringed = [P(np.cos(t) * .42 * k, h + .02 + np.sin(t) * .53 * k) for t in np.arange(6) * np.pi / 3 + np.pi / 6]
        panel(edge, at, ringed, -.2, .2, (1., .8))
        spot = lambda x, y, z: at(*P(x, y), z)
        gem(core_, spot, 0, h + .02, .41 * k, .34)
        gem(glow, spot, 0, h + .02, .2 * k, .46)
        for s in (-1, 1):  # carved barbs beside the eye
            vein(edge, at, [P(.1 * s * k, h - .55 * k), P(.44 * s * k, h - .24 * k)], [.11 * k, .04], .19)
            vein(edge, at, [P(.08 * s * k, h + .52 * k), P(.3 * s * k, h + .6 * k)], [.1 * k, .03], .19)
        # The stalk, with pairs of barbs in the plume's colour.
        vein(edge, at, [P(0, .3), P(0, h * .6), P(0, h - .7 * k)], [.2, .17, .15], .15)
        for r in np.arange(1.7, h - 1.2 * k, .62):
            for s in (-1, 1):
                vein(fill, at, [P(.02 * s, r), P(.3 * s * k, r + .3), P(.42 * s * k, r + .72)], [.2, .26, 0], .1)

    n = 14
    for i in range(n):
        a = -6 + i * 192 / (n - 1)
        side = abs(np.cos(np.radians(a)))
        plume(a, 6.9 - .85 * side ** 2, min(6, int(i * 7 / n)), .12 + .2 * (i % 2), 1.27)
    for i in range(n - 1):
        a = -6 + (i + .5) * 192 / (n - 1)
        side = abs(np.cos(np.radians(a)))
        plume(a, 4.75 - .5 * side ** 2, min(6, int((i + .5) * 7 / n)), -.62 - .14 * (i % 2), 1.0)
    # A short stiff fan behind and a ruff in front stay with the body and hide the roots.
    fan, fanlow = light, low
    for face, z, reach, mesh in ((1, .6, 3.0, fanlow), (1, .9, 2.1, body), (1, 1.15, 1.25, fan), (-1, -.85, 2.3, fanlow)):
        at = sheet(z)
        for a in np.linspace(-8, 188, 11 if reach > 1.5 else 8):
            t = np.radians(a); d = v(np.cos(t), np.sin(t))
            r, m, e = at(*(d * .15)), at(*(d * reach * .6), .08 * face), at(*(d * reach), -.05 * face)
            mesh.horn([r, m, e], [.3 * reach ** .5, .5 * reach ** .5, 0], .16, unit(at(0, 0, face) - at(0, 0)))
    tube(low, [v(0, 2.3, .4), hub + v(0, 0, .3), hub + v(0, .05, 1.0), hub + v(0, .1, 1.45)], [.7, .75, .5, .15])

    # WINGS: folded shields of three tiers (they lift with the ear joint).
    pivot = v(1.05, 3.0, -.2)
    wing, dark, pearl = (Mesh("EarR" + e, c, pivot=pivot) for e, c in (("", VIOLET), ("Low", DEEP), ("Tip", PEARL)))
    out = unit(v(1, .1, -.12))
    for mesh, root, blades, w in ((dark, v(1.12, 2.75, .1), ((-34, 1.75), (-52, 1.75), (-70, 1.6), (-88, 1.4)), .62), (pearl, v(1.25, 2.85, -.05), ((-42, 1.3), (-62, 1.25), (-84, 1.05)), .62), (wing, v(1.36, 2.95, -.15), ((-50, .95), (-78, .9)), .72)):
        for i, (a, l) in enumerate(blades):
            t = np.radians(a); d = unit(v(.5, np.sin(t), np.cos(t)))
            r = root - UP * .16 * i
            mesh.horn([r - d * .2, r + d * l * .5 + out * .12, r + d * l], [w * .8, w, 0], .18, out)
    scale(wing, v(1.2, 3.35, -.35), out, v(0, -1, .35), 1.15, 1.0, .26, .2)
    for m in (wing, dark, pearl):
        parts.pair(m)

    # FEET
    foot, claw = (Mesh("FootR" + e, c, pivot=v(.55, 1.2, 0)) for e, c in (("", BEAK), ("Claw", INK)))
    tube(claw, [v(.5, 1.5, .1), v(.58, .85, .15), v(.6, .5, .1)], [.4, .3, .2], up=v(0, 0, -1))
    tube(foot, [v(.58, .9, .13), v(.62, .3, .0)], [.2, .22], up=v(0, 0, -1))
    for a in (-32, 2, 36, 180):
        d = radial(a); p = v(.62, .2, 0); l = .9 if a != 180 else .6
        foot.horn([p, p + d * l * .5 + UP * .04, p + d * l - UP * .06], [.3, .3, .2], .2, UP)
        claw.horn([p + d * l * .85, p + d * (l + .12), p + d * (l + .42) - UP * .16], [.22, .24, 0], .18, UP)
    parts.pair(foot); parts.pair(claw)
    socket = next(m for m in parts if m.name == "EyeRim")
    pale.tris += socket.tris
    parts.remove(socket)
    fit(parts, 7.75 / max(t[:, 1].max() for m in parts for t in m.tris))
    return drop(parts)
