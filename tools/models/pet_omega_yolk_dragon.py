"""Omega Yolk Dragon: an upright hatchling king in eggshell armour, horns bent into an omega, wings of dripping yolk.

python tools/models/pet_kit.py omega_yolk_dragon
"""
import numpy as np

from pet_clover_fox import curve
from pet_kit import Parts, crack, drop, eyes, finer, hit, jag, radial, ring, v
from pet_magma_dragon import BARREL, STONE, scale, surface, tube, unit
from sculpt import Mesh

NAME = "Omega Yolk Dragon"
GIANT = True
NECK, HEAD = v(0, 4.0, -.3), 1.3
SIZE = .775

SUN, YOLK, AMBER, DEEP = (255, 210, 40), (255, 170, 14), (240, 104, 14), (168, 44, 30)
CREAM, CUSTARD, SHELL, SHELL_LOW = (255, 244, 200), (255, 220, 120), (255, 250, 234), (214, 186, 156)
MOLTEN = (255, 196, 10)


def curtain(mesh, top, low, face, thick, belly=.5, sag=.0):
    """A hanging sheet: one column per point of its upper edge, any lower edge, thicker in the middle."""
    rings = []
    for k, (a, b) in enumerate(zip(top, low)):
        t = thick * (1.25 if k % 2 else .8)
        m = a + (b - a) * belly + face * sag
        rings.append([a + face * thick * .5, m + face * t, b + face * thick * .35, b - face * thick * .35, m - face * t, a - face * thick * .5])
    mesh.skin(rings)


def build():
    parts = Parts()

    # BODY: a stout pear that stands upright, chest pushed out.
    body, low, top = parts("Body", YOLK), parts("BodyLow", DEEP), parts("BodyTop", SUN)
    body.loft([ring(1.15, .7, .7, .8, .1), ring(1.6, 1.36, 1.16, 1.3, .1, lift=[.04, -.06, .06, -.04, .06]),
               ring(2.3, 1.5, 1.3, 1.3, 0, lift=[-.05, .08, -.08, .08, -.05]), ring(3.05, 1.3, 1.16, 1.08, -.1, lift=[.06, -.06, .08, -.06, .05]),
               ring(3.7, .98, .86, .9, -.2), ring(4.3, .84, .74, .8, -.25)])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    shell, shade, yolk = parts("Shell", SHELL), parts("ShellLow", SHELL_LOW), parts("Yolk", MOLTEN, "Neon")
    def lay(mesh, a, y, length, width, thick, lift, glow=None, way=v(0, -1, 0), **k):
        out = radial(a)
        scale(mesh, surface(trunk, v(0, y, 0), out), out, way, length, width, thick, lift, glow=glow, **k)
    # FLANKS: two tiers of golden scales.
    for a in (72, 108, 252, 288):
        lay(low, a, 2.5, .95, .85, .2, .3)
    for a in (62, 92, 122, 238, 268, 298):
        lay(top, a, 3.1, .95, .78, .2, .32)
    # BELLY: broad shields, hem over hem.
    belly, under = parts("Belly", CREAM), parts("BellyLow", CUSTARD)
    for row, (y, angles, length, width) in enumerate(((1.6, (-24, 24), .7, .9), (2.05, (-40, 40, 0), .85, .9), (2.5, (-22, 22), .85, .95), (2.95, (-38, 38, 0), .9, .9))):
        for a in angles:
            lay(belly if row % 2 else under, a, y, length, width, .2, .26 + row * .03, blunt=.85, point=.55)
    # BACK: a cloak of eggshell shards, molten yolk burning between them.
    for y, angles, length, width in ((2.0, (142, 180, 218), 1.15, 1.0), (2.7, (128, 162, 198, 232), 1.2, 1.0), (3.4, (145, 180, 215), 1.25, 1.0)):
        for a in angles:
            lay(shell, a, y, length, width, .22, .36, yolk, point=.86)
    # WAIST: shell shards hang from a molten belt like a warrior's skirt.
    for a in (60, 88, 116, -60, -88, -116):
        lay(shell, a, 1.95, 1.1 + .15 * (abs(a) == 88), .92, .24, .42, yolk, point=.8)

    # BREASTPLATE with the glowing omega.
    chest = surface(trunk, v(0, 2.86, 0), v(0, .05, -1))
    N = unit(v(0, .16, -1)); Y = unit(v(0, 1, 0) - N * N[1]); X = v(1, 0, 0)
    frame = (chest + N * .36, X, Y, N)
    outline = [(-.5, .52), (0, .4), (.5, .52), (.92, .3), (.74, -.3), (.36, -.62), (0, -.9), (-.36, -.62), (-.74, -.3), (-.92, .3)]
    shade.plate(frame, [(x * 1.12, y * 1.12) for x, y in outline], -.45, .0, .95)
    shell.plate(frame, outline, -.2, .1, .92)
    low.plate(frame, [(x * .76, y * .8 - .02) for x, y in outline], -.1, .17, .92)
    arc = [(-.44, -.4), (-.17, -.4), (-.2, -.24), (-.38, .0), (-.3, .26), (0, .37), (.3, .26), (.38, .0), (.2, -.24), (.17, -.4), (.44, -.4)]
    at = lambda x, y, z: frame[0] + X * x + Y * y + N * z
    tube(yolk, [at(x * .95, y * .95 + .02, .2) for x, y in arc], [.095] * len(arc), [(.7, .7), (.7, -.7), (-.7, -.7), (-.7, .7)], up=N)

    # PAULDRONS: stacked shell domes with a spike.
    for s in (-1, 1):
        o = v(1.12 * s, 3.4, -.25)
        for mesh, k, dy in ((shade, 1.12, -.34), (shell, 1., 0)):
            for a, l in ((40, 1.), (90, 1.15), (140, 1.)):
                out = unit(radial(a * s) + v(0, .75, 0))
                scale(mesh, o + v(0, dy, 0) + out * .3, out, radial(a * s) + v(0, -.55, 0), l * k, .92 * k, .26, .3, point=.84)
        shell.horn([o + v(.1 * s, .1, 0), o + v(.45 * s, .72, .0), o + v(.95 * s, 1.3, .1)], [.5, .46, 0], .26, v(0, .2, -1))

    # ARMS: short and strong, shell gauntlets, claws ready.
    for s in (-1, 1):
        hand = v(1.62 * s, 2.5, -1.75)
        tube(body, [v(1.0 * s, 3.2, -.3), v(1.62 * s, 2.72, -.6), v(1.72 * s, 2.42, -1.2), hand], [.42, .42, .36, .34])
        scale(shell, v(1.8 * s, 2.66, -.85), v(s, .7, 0), v(-.1 * s, -.1, -1), .95, .6, .2, .16, point=.8)
        for x, y in ((-.24, .02), (.02, .1), (.27, .02)):
            shade.horn([hand + v(x * .8, y, .15), hand + v(x * 1.1, y + .12, -.35), hand + v(x * 1.2, y - .16, -.72)], [.22, .24, 0], .15, v(0, 1, 0))

    # HEAD
    hz = -.6
    head = parts("Head", YOLK, on_head=True)
    head.loft([ring(3.9, .72, .7, .7, hz), ring(4.2, 1.32, 1.14, 1.06, hz, lift=[-.05, -.1, .1, -.04, -.1]),
               ring(4.72, 1.66, 1.3, 1.26, hz, lift=[.02, -.14, .1, -.14, .1]), ring(5.36, 1.42, 1.28, 1.28, hz, lift=[.06, .1, -.1, .12, -.1]),
               ring(5.86, .98, .86, .94, hz), ring(6.04, .5, .42, .5, hz)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    eyes(parts, skull, (.8, 4.92, -1.7), 25, 1.18, rim=SUN, iris=(206, 22, 92), light=(255, 116, 150))
    # MUZZLE: short and square with a shell nose horn; the jaw hangs a little open in a grin.
    snout = parts("Muzzle", SUN, on_head=True)
    def box(z, wide, up, down, slope=.6):
        mid = (up + down) / 2
        return [v(-wide, down, z), v(-wide * 1.04, mid, z), v(-wide * slope, up, z), v(0, up + .08, z - .08), v(wide * slope, up, z), v(wide * 1.04, mid, z), v(wide, down, z), v(0, down - .14, z - .1)]
    snout.skin([box(-1.6, .58, 4.86, 4.14), box(-2.1, .7, 4.62, 4.08), box(-2.5, .62, 4.5, 4.04), box(-2.78, .36, 4.36, 4.1)])
    head.skin([box(-1.5, .56, 4.12, 3.68), box(-2.1, .5, 4.0, 3.66), box(-2.5, .32, 3.94, 3.72)])
    helm, helmlow, fire = parts("Helm", SHELL, on_head=True), parts("HelmLow", SHELL_LOW, on_head=True), parts("HeadGlow", MOLTEN, "Neon", on_head=True)
    for s in (-1, 1):
        helm.horn([v(.42 * s, 4.18, -2.46), v(.43 * s, 3.98, -2.56), v(.42 * s, 3.68, -2.56)], [.24, .22, 0], .11, v(0, 0, -1))
        fire.horn([v(.13 * s, 4.3, -2.68), v(.25 * s, 4.38, -2.72), v(.42 * s, 4.46, -2.58)], [.08, .14, 0], .1, v(0, .2, -1))
    helm.horn([v(0, 4.4, -2.3), v(0, 4.74, -2.62), v(0, 5.2, -2.66)], [.42, .36, 0], .24, v(0, 0, -1))
    # HELMET: a broken eggshell, its teeth running down between and beside the eyes.
    cuts = (.36, .6, .5, .66, .42, .55, .36, .6, .45, .58)
    grow = lambda *a, **k: finer(ring(*a, **k), at=cuts)
    down = [.0, -.5, .02, -.2, .1, -.46, .08, -.3, .14, -.5, .1, -.46, .14, -.3, .08, -.5, .06, -.28, .1, -.42]
    # Corner 0 of the ring is at the back; the points next to the eyes stay high.
    edge = grow(5.6, 1.62, 1.5, 1.5, hz, tilt=-.12)
    def teeth(p):
        a = abs(np.degrees(np.arctan2(p[0], -(p[2] - hz))))
        return a
    ups = [(.12 if i % 2 == 0 else -.3) - (.45 if teeth(p) > 70 else 0) * (1 if i % 2 else .5) + (-.12 if teeth(p) < 8 else 0) for i, p in enumerate(edge)]
    outer = jag(edge, ups)
    inner = jag(grow(5.6, 1.34, 1.22, 1.24, hz, tilt=-.12), ups, .85)
    helm.loft([grow(5.5, .9, .82, .84, hz), inner, outer, grow(5.86, 1.36, 1.22, 1.26, hz, tilt=-.1, lift=[.08, -.1, .1, -.08, .1]), grow(6.24, .62, .54, .6, hz, lift=[.06, .14, -.02, .14, .04])])
    shifted = Mesh("", 0); shifted.tris = [t - v(0, 0, hz) for t in helm.tris[-120:]]
    def split(points, width=.13):
        m = Mesh("", 0); crack(m, [shifted], points, width)
        fire.tris += [t + v(0, 0, hz) for t in m.tris]
    split([(32, 5.72), (26, 5.84), (36, 5.94), (28, 6.04), (34, 6.14)])
    split([(-112, 5.6), (-104, 5.78), (-114, 5.9), (-106, 6.06)])
    split([(168, 5.62), (177, 5.8), (167, 5.92), (176, 6.08)], .16)

    # HORNS: they bend round and almost close: the omega, with spurs for its feet.
    c, r = v(0, 6.72, -.2), 1.5
    ground = lambda a, k=1.: c + v(np.sin(np.radians(a)) * r * k, np.cos(np.radians(a)) * r * k * 1.02, np.cos(np.radians(a)) * .35)
    for s in (-1, 1):
        steps = [142, 118, 94, 70, 46, 28]
        path, sizes = [v(.9 * s, 5.3, -.5)], [.36]
        for k, a in enumerate(steps):
            path += [ground(a * s), ground((a - 13) * s)]
            sizes += [.5 - k * .045, .4 - k * .04]
        path.append(ground(8 * s)); sizes.append(0)
        tube(helm, path, sizes, STONE, up=v(0, 0, -1), twist=.05)
        # Shade bands and the outward spur.
        for a, w in ((112, .52), (82, .46), (54, .39)):
            tube(helmlow, [ground((a + 4) * s), ground((a - 5) * s)], [w, w - .04], STONE, up=v(0, 0, -1), twist=.05)
        tube(helmlow, [v(1.05 * s, 5.5, -.45), v(1.75 * s, 5.42, -.3), v(2.35 * s, 5.4, -.1), v(2.95 * s, 5.66, .1)], [.34, .34, .24, 0])
        # Cheek shards, swept back.
        for a, y, dy, l in ((78, 4.8, .3, 1.35), (80, 4.4, -.2, 1.15)):
            out = radial(a * s)
            at_ = surface(skull, v(0, y, hz), out)
            scale(helm, at_, out, v(.4 * s, dy, 1), l, .6, .22, .7, glow=fire, blunt=.6, point=.6)
    # The yolk that never cools floats inside the ring, held by the crown's points.
    core = c + v(0, .02, .05)
    blob = [(-.7, .24), (-.46, .6), (0, .78), (.44, .6), (.72, .2)]
    fire.loft([[core + v(np.cos(-k * np.pi / 3.5 + y) * q * (1.08 if k % 2 else .95), y, np.sin(-k * np.pi / 3.5 + y) * q) for k in range(7)] for y, q in blob])
    for x, z, tall, lean in ((0, -1.0, .95, 0), (.5, -.8, .72, .24), (-.5, -.8, .72, -.24), (.5, .1, .8, .24), (-.5, .1, .8, -.24), (0, .4, 1.1, 0)):
        root = v(x, 5.95, z)
        helm.horn([root, root + v(lean, tall * .5, -.05), root + v(lean * .6, tall * 1.15, .16)], [.4, .42, 0], .2, unit(v(x, .1, z - hz + (-.2 if z < hz else .3))))
    # NAPE: shards from the helmet to the shoulders.
    for y, angles in ((4.35, (140, 180, 220)), (4.95, (118, 158, 202, 242))):
        for a in angles:
            out = radial(a)
            scale(head if y < 4.5 else snout, surface(skull, v(0, y, hz), out), out, v(0, -1, 0), 1.0, .85, .2, .36)

    # WINGS: a shell-plated arm from which three curtains of yolk drip.
    pivot = v(.8, 3.45, .65)
    names = (("", SUN, "Stud"), ("Mid", YOLK, "Stud"), ("Tip", AMBER, "Stud"), ("Claw", SHELL, "Stud"), ("Glow", MOLTEN, "Neon"))
    gold, mid, tip, armor, glow = (Mesh("WingR" + n, col, m, pivot=pivot) for n, col, m in names)
    bone = [v(.45, 3.2, .45), v(1.6, 4.3, 1.1), v(2.5, 6.1, 1.3), v(3.4, 7.8, 1.2), v(4.8, 8.2, 1.6), v(6.2, 7.2, 2.1)]
    face = unit(v(.38, .1, -1))
    def drips(mesh, start, stop, count, depth, d, thick, lit=False):
        """Rounded drops of uneven length along the arm."""
        hems, tops = [], []
        shape = ((0, .42), (.22, .86), (.5, 1.), (.78, .84))
        long = (1., .72, .92, .62, 1.02, .78)
        for i in range(count):
            for f, k in shape:
                t = start + (stop - start) * (i + f) / count
                p = curve(bone, t)
                way = v(.16 * (t - 2.5), -1, .1)
                size = depth(t) * (long[i % 6] * k if k > .5 else .5)
                tops.append(p + face * d); hems.append(p + way * size + face * d * .8)
                if lit and f == .5:
                    q = hems[-1]
                    w = .24 + .05 * (i % 2)
                    glow.skin([[q + v(0, y, 0) + v(1, 0, .3) * x * w * m + face * z * w * m for x, z in ((-1, 0), (0, .8), (1, 0), (0, -.8))] for y, m in ((.5, .35), (.06, 1.), (-.2, .8), (-.42, .2))])
        p = curve(bone, stop)
        tops.append(p + face * d); hems.append(p + v(0, -.3, 0) + face * d * .8)
        curtain(mesh, tops, hems, face, thick)
    reach = lambda t: float(np.interp(t, (0, 1, 2, 3, 4, 5), (1.0, 2.1, 3.8, 5.2, 4.8, 2.8)))
    drips(tip, .1, 4.97, 7, reach, 0, .15, True)
    for s in (1, -1):
        drips(mid, .15, 4.8, 8, lambda t: reach(t) * .7, .16 * s, .11)
        drips(gold, .2, 4.6, 9, lambda t: reach(t) * .42, .28 * s, .1)
    ts = (0, .6, 1.2, 1.9, 2.5, 3.1, 3.8, 4.4, 5.)
    tube(gold, [curve(bone, t) for t in ts], [.4, .44, .42, .4, .42, .36, .3, .22, 0], up=v(0, 0, -1))
    for k, t in enumerate((.7, 1.25, 1.8, 2.35, 2.9, 3.45, 4.0)):
        p, q = curve(bone, t), curve(bone, t + .5)
        for d in (-1, 1):
            scale(armor, p + face * .22 * d + v(0, .05, 0), face * d + v(-.25, .35, 0), q - p, 1.15 - k * .05, .78 - k * .04, .22, .16, point=.85)
    wrist = curve(bone, 3)
    armor.horn([wrist + v(0, -.1, 0), wrist + v(-.12, .5, -.15), wrist + v(-.6, 1.05, -.3)], [.5, .46, 0], .28, v(0, 0, -1))
    armor.horn([curve(bone, 4.5), curve(bone, 4.9), curve(bone, 5) + v(.42, -.65, .1)], [.34, .4, 0], .24, face)
    # Raised a little at rest, so they frame the horns.
    c_, s_ = np.cos(np.radians(5)), np.sin(np.radians(5))
    turn = np.array([[c_, -s_, 0], [s_, c_, 0], [0, 0, 1]])
    for m in (gold, mid, tip, armor, glow):
        m.tris = [(t - pivot) @ turn.T + pivot for t in m.tris]
        parts.pair(m)

    # LEGS: heavy thighs, shell shin guards, three big claws.
    pivot = v(.85, 1.65, .1)
    foot, claw, ankle = Mesh("FootR", AMBER, pivot=pivot), Mesh("FootRClaw", SHELL, pivot=pivot), Mesh("FootRLow", DEEP, pivot=pivot)
    tube(foot, [v(.7, 2.0, .15), v(1.05, 1.45, .0), v(1.15, .85, .15), v(1.15, .4, .1)], [(.5, .6), (.72, .8), (.56, .6), (.5, .52)], up=v(0, 0, -1))
    ankle.loft([[v(1.18 + x * k, y, -.15 + z * k) for x, z in ((-.36, -.72), (.36, -.72), (.66, -.12), (.48, .62), (-.44, .62), (-.6, -.1))][::-1] for y, k in ((0, 1.05), (.28, 1.1), (.6, .74))])
    for a in (-30, 2, 34):
        d = radial(a); p = v(1.18, 0, -.15) + d * .5
        claw.horn([p + v(0, .24, 0), p + d * .42 + v(0, .3, 0), p + d * .86 + v(0, .03, 0)], [.4, .44, 0], .28, v(0, 1, 0))
    claw.horn([v(1.18, .3, .3), v(1.18, .34, .7), v(1.18, .1, 1.05)], [.36, .34, 0], .22, v(0, 1, 0))
    for y, l, w, li in ((.95, .75, .8, .28), (1.55, .95, 1., .4)):
        out = unit(v(.75, .15, -1))
        scale(claw, surface([foot], v(1.1, y, .05), out), out, v(0, -1, 0), l, w, .24, li, point=.82)
    for m in (foot, ankle, claw):
        parts.pair(m)

    # TAIL: plated, swinging up to a cracked egg that burns inside.
    pivot = v(0, 1.75, .9)
    tail, plates, ember = parts("Tail", YOLK, pivot=pivot), parts("TailClaw", SHELL, pivot=pivot), parts("TailGlow", MOLTEN, "Neon", pivot=pivot)
    path = [v(0, 1.9, .5), v(0, 1.5, 1.6), v(0, .95, 2.4), v(.1, .75, 3.2), v(.3, 1.25, 4.0), v(.4, 2.1, 4.4)]
    tube(tail, path, [(.95, .85), (.88, .78), (.66, .6), (.5, .46), (.4, .4), (.36, .36)], BARREL)
    stem = [Mesh("", 0)]; stem[0].tris = list(tail.tris)
    for k, t in enumerate((.75, 1.35, 1.95, 2.55, 3.15, 3.7)):
        p, q = curve(path, t), curve(path, t + .3)
        up = unit(np.cross(q - p, v(1, 0, 0))); up = up if up[1] > 0 or t > 3 else -up
        scale(plates, surface(stem, p, up), up, q - p, 1.05 - k * .06, 1.1 - k * .1, .22, .32, glow=ember, point=.8)
    base = path[-1]
    loop = lambda y, q, dx=0: [base + v(np.cos(-k * np.pi / 5) * q + dx, y, np.sin(-k * np.pi / 5) * q) for k in range(10)]
    cut = [.3, -.22, .16, -.3, .4, -.16, .22, -.3, .34, -.2]
    rim = [p + v(0, u, 0) for p, u in zip(loop(1.12, .98), cut)]
    plates.loft([loop(-.25, .34), loop(.12, .8), loop(.6, 1.02), rim, [p + v(0, u * .85, 0) for p, u in zip(loop(1.1, .74), cut)], loop(.6, .6)])
    ember.loft([loop(.5, .72), loop(1.0, .74), loop(1.4, .56), loop(1.62, .24)])
    for a, l in ((90, 1.0), (-90, 1.0), (180, 1.05), (0, .9)):
        d = radial(a)
        plates.horn([base + v(0, .45, 0) + d * .8, base + v(0, .6, 0) + d * 1.25, base + v(0, 1.15, 0) + d * (1.0 + l * .75)], [.5, .44, 0], .24, v(0, 1, 0) - d * .2)

    # The eye sockets share the muzzle's colour: one draw call less.
    rims = next(m for m in parts if m.name == "EyeRim")
    snout.tris += rims.tris
    parts.remove(rims)
    for m in parts:
        m.tris = [((t - NECK) * HEAD + NECK + v(0, .25, -.05) if m.on_head else t) * SIZE for t in m.tris]
        if m.pivot is not None:
            m.pivot = m.pivot * SIZE
    return drop(parts)
