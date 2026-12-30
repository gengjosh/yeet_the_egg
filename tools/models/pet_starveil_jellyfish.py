"""Starveil Jellyfish: a night sky for a bell, carved with stars, and a veil of long arms.

python tools/models/pet_kit.py starveil_jellyfish
"""
import numpy as np

from pet_clover_fox import curve
from pet_elderleaf_beetle import DOWN, UP, fit, panel, rim, vein
from pet_kit import Parts, drop, eyes, hit, radial, ring
from pet_magma_dragon import scale, tube, unit
from pet_stormfeather_phoenix import crystal
from sculpt import Mesh, v

NAME = "Starveil Jellyfish"
GIANT = True
INK, NIGHT, INDIGO, SKY, PALE = (20, 16, 58), (46, 40, 150), (78, 82, 232), (132, 176, 255), (222, 238, 255)
STAR, GOLD = (255, 222, 96), (255, 178, 40)
BELL, TILT = v(0, 5.15, .25), np.radians(7)
PROFILE = [(0, 2.75), (.75, 2.66), (1.6, 2.3), (2.35, 1.65), (2.85, .8), (3.0, .05), (2.92, -.55), (2.7, -1.15), (2.5, -1.8), (2.42, -2.4)]


def dome(shrink=1., down=0., flare=0.):
    """The bell as a sheet: x along a level circle (18 units round, 0 in front), y down from the top."""
    pts = [v(r * shrink * 1.24, y * shrink - down) for r, y in PROFILE]
    steps = [0] + list(np.cumsum([np.linalg.norm(b - a) for a, b in zip(pts, pts[1:])]))
    spin = np.array([[1, 0, 0], [0, np.cos(TILT), -np.sin(TILT)], [0, np.sin(TILT), np.cos(TILT)]])

    def spot(y):
        y = y * 1.13
        k = np.interp(y, steps, range(len(pts)))
        p = curve(pts, min(k, len(pts) - 1.001)) if k > 0 else pts[0]
        return p + v(flare * max(0, y - 3.4) ** 2, 0)

    def at(x, y, lift=0.):
        p, q = spot(y - .04), spot(y + .04)
        n = unit(v(p[1] - q[1], q[0] - p[0]))
        n = n if y > .1 else v(0, 1)
        m = spot(y) + n * lift
        d = radial(x * 20)
        return BELL + spin @ (d * m[0] + v(0, m[1], 0))
    return at


def star(cx, cy, r, turn=0., n=5, inner=.45):
    a = np.arange(n * 2) * np.pi / n + turn
    return [(cx + np.sin(t) * r * (inner if i % 2 else 1), cy - np.cos(t) * r * (inner if i % 2 else 1)) for i, t in enumerate(a)]


def ribbon(fill, edge, glow, path, widths, face, waves=.16, count=14):
    """A flowing arm: a frilled band with dark hems and a bright line down its middle."""
    ts = np.linspace(0, len(path) - 1, count + 1)
    pts = [curve(path, t) for t in ts]
    wide = np.interp(np.linspace(0, 1, count + 1), np.linspace(0, 1, len(widths)), widths)
    rings, left, right, mid = [], [], [], []
    for k, p in enumerate(pts):
        way = unit(pts[min(k + 1, count)] - pts[max(k - 1, 0)])
        s = unit(np.cross(way, face)); n = np.cross(s, way)
        w = wide[k] / 2 * (1.12 if k % 2 else .9)
        a, b = (n * waves * 1.5 * np.sin(k * 1.25 + turn) * min(1, wide[k]) for turn in (0, 2.2))
        rings.append([p - s * w + a, p + n * .1, p + s * w + b, p - n * .1])
        for line, q, r in ((left, p - s * w + a, .1), (right, p + s * w + b, .1), (mid, p, .3)):
            line.append((q, s, n, r))
    fill.skin(rings)
    for mesh, line, size in ((edge, left, 1), (edge, right, 1), (glow, mid, .75)):
        loops = []
        for k, (q, s, n, r) in enumerate(line):
            f = size * (1 - .55 * k / count)
            loops.append([q - s * .11 * f, q + n * r * f, q + s * .11 * f, q - n * r * f])
        mesh.skin(loops)
    end = pts[-1]; way = unit(pts[-1] - pts[-2])
    crystal(glow, end - way * .25, end + way * .75, .42)


def strand(mesh, glow, path, thick, count=11):
    """A thin tentacle in stepped segments, with a bright drop at its end."""
    pts = [curve(path, t) for t in np.linspace(0, len(path) - 1, count)]
    sizes = [thick * (1 - .72 * k / (count - 1)) * (1.15 if k % 2 else .85) for k in range(count)]
    tube(mesh, pts, sizes, [(0, 1.), (.95, .3), (.6, -.8), (-.6, -.8), (-.95, .3)], up=v(.3, 0, -1), twist=.2)
    way = unit(pts[-1] - pts[-2])
    crystal(glow, pts[-1] - way * .15, pts[-1] + way * .55, .34)


def build():
    parts = Parts()

    # BELL: a thick hollow shell, so there is a dark inside to look into.
    body, inside = parts("Body", NIGHT), parts("BodyLow", INK)
    at = dome()
    loop = lambda f, y, lift, n=18: [f(k * 18 / n, y, lift) for k in range(n)]
    body.skin([loop(at, y, -.08) for y in (.12, .9, 1.8, 2.7, 3.5, 4.2)] + [loop(at, y, -.45) for y in (4.15, 3.2)])
    inside.skin([loop(at, 4.0, -.3), loop(at, 3.4, -.5), loop(at, 2.6, -.7), loop(at, 1.6, -.8)])

    # NINE CARVED PLATES with raised borders; each ends in a lobe of the scalloped rim.
    plate, trim, glow = parts("Plates", INDIGO), parts("Trim", INK), parts("BodyGlow", STAR, "Neon")
    lobe = [(-.55, .92), (.55, .92), (.88, 1.9), (.95, 3.3), (.66, 4.05), (0, 4.5), (-.66, 4.05), (-.95, 3.3), (-.88, 1.9)]
    pale, gold = parts("BellTop", SKY), parts("Stars", GOLD)
    for i in range(9):
        c = i * 2.
        shape = [(c + x, y) for x, y in lobe]
        panel(plate, at, shape, -.3, .1, (1., .66, .3), centre=(c, 2.6), bump=.05)
        rim(trim, at, shape, .2, .24)
        big = star(c, 2.75, .74)
        panel(trim, at, star(c, 2.75, .93), -.1, .17, (1., .5))
        panel(gold, at, big, 0, .2, (1., .3), bump=.26)
        panel(glow, at, star(c, 2.75, .27, n=5, inner=.5), .2, .47, (1., .3))
        # A constellation: small stars tied together with thin lines.
        dots = [(c - .42, 1.5), (c + .3, 1.32)] if i % 2 else [(c + .42, 1.55), (c - .25, 1.28)]
        for (x, y), r in zip(dots, (.17, .13)):
            panel(glow, at, star(x, y, r * 1.35, n=4, inner=.42), 0, .2, (1., .3))
        vein(pale, at, [dots[0], dots[1]], [.07, .07], .16)
        vein(pale, at, [dots[0], (c, 1.95)], [.07, .07], .16)
        # Rays under the star, down to the lobe.
        # A crescent moon cradles it, with a small diamond below.
        bow = np.radians(np.linspace(-62, 62, 6))
        moon = [(c + np.sin(t) * .84, 2.86 + np.cos(t) * .94) for t in bow] + [(c + np.sin(t) * .8, 2.86 + np.cos(t) * .62) for t in bow[-2:0:-1]]
        panel(pale, at, moon, -.05, .2, (1., .5), centre=(c, 3.66))
        panel(gold, at, [(c, 3.92), (c - .13, 4.1), (c, 4.3), (c + .13, 4.1)], -.05, .18, (1., .3), bump=.06)
        # A drop of light on every lobe.
        q, d = at(c, 4.42), unit(at(c, 4.5) - at(c, 4.2))
        crystal(glow, q - d * .1, q + d * .62, .34)

    # CROWN: a cap of points around one tall star shard.
    cap = [(k * 18 / 9, 1.02 + (.16 if k % 2 else 0)) for k in range(9)]
    trim.skin([[at(x, 1.05, -.2) for x, _ in cap], [at(x, 1.0, .22) for x, _ in cap], [at(x, .55, .34) for x, _ in cap], [at(x, .2, .1) for x, _ in cap]])
    top, axis = at(0, 0), unit(at(0, 0, 1) - at(0, 0))
    for i in range(10):
        d = radial(i * 36); d = unit(d - axis * np.dot(d, axis))
        tall, r = i % 2 == 0, top - axis * .15 + d * (.95 if i % 2 == 0 else .72)
        l = 1.75 if tall else 1.1
        (gold if tall else pale).horn([r - axis * .15, r + axis * l * .45 + d * .42, r + axis * l + d * (.62 if tall else .3)], [.56, .54, 0], .26, d)
        if tall:
            e = r + axis * l + d * .62
            crystal(glow, e - axis * .25, e + axis * .42, .34)
    crystal(glow, top - axis * .1, top + axis * 2.5, 1.0)

    # INNER VEIL: a second, longer row of lobes under the first.
    veil, veiltrim = parts("Veil", SKY), trim
    low = dome(.86, .25, .1)
    for i in range(9):
        c = i * 2. + 1
        if i in (0, 8):
            continue  # open in front, so the face shows
        shape = [(c + x, y) for x, y in ((-.9, 2.6), (.9, 2.6), (.95, 3.9), (.55, 4.6), (0, 5.1), (-.55, 4.6), (-.95, 3.9))]
        panel(veil, low, shape, -.08, .08, (1., .5), bump=.08)
        rim(veiltrim, low, shape, .15, .16)
        vein(glow, low, [(c, 3.4), (c, 4.2), (c, 4.85)], [.12, .16, 0], .17)

    # FACE: a small round body under the bell.
    hz = -1.0
    head = parts("Head", SKY, on_head=True)
    head.loft([ring(2.75, .55, .5, .5, hz), ring(3.05, 1.15, 1.0, .95, hz, lift=[-.05, -.1, .1, -.04, -.1]),
               ring(3.65, 1.5, 1.2, 1.15, hz, lift=[.02, -.14, .08, -.12, .1]), ring(4.3, 1.36, 1.14, 1.15, hz, lift=[.06, .1, -.1, .12, -.1]),
               ring(4.85, 1.0, .9, 1.0, hz), ring(5.4, .7, .6, .7, hz)])
    skull = Mesh("", 0); skull.tris = list(head.tris); skull = [skull]
    eyes(parts, skull, (.72, 3.82, -2.1), 24, 1.2, rim=PALE, iris=(222, 130, 14), light=(255, 226, 110))
    ink, cheek = parts("HeadTrim", INK, on_head=True), parts("Cheeks", PALE, on_head=True)
    ink.horn([hit(skull, v(x, y, -9), v(0, 0, 1)) for x, y in ((-.36, 3.3), (-.18, 3.16), (0, 3.12), (.18, 3.16), (.36, 3.3))], [.05, .13, .15, .13, .05], .12, v(0, 0, -1))
    for s in (-1, 1):
        tube(ink, [v(.2 * s, 4.42, -2.12), v(.7 * s, 4.6, -2.14), v(1.25 * s, 4.52, -1.8), v(1.6 * s, 4.3, -1.35)], [(.1, .1), (.18, .14), (.16, .13), 0])
        for y, l, dy in ((3.7, .95, .2), (3.35, .9, -.2), (4.05, .85, .6)):
            d = radial(80 * s); q = hit(skull, v(0, y, hz) + d * 6, -d)
            scale(cheek, q, d, v(.6 * s, dy, 1), l, .5, .16, .4, blunt=.7, point=.6)
    # BELLY: a frilly collar of tiers under the chin.
    belly = parts("Belly", PALE)
    core = Mesh("", 0)
    core.loft([ring(1.3, .3, .3, .3, -.3), ring(2.0, .75, .7, .7, -.4), ring(2.9, 1.0, .9, 1.0, -.6), ring(4.2, .9, .8, 1.1, -.4), ring(5.6, .8, .7, .9, 0)])
    inside.tris += core.tris
    core = [core]
    for y, n, mesh, l, lift in ((1.95, 9, veil, 1.0, .35), (2.4, 10, belly, 1.0, .5), (2.85, 9, veil, .95, .65)):
        for k in range(n):
            d = radial(k * 360 / n + 9 * (n % 2)); q = hit(core, v(0, y, -.5) + d * 5, -d)
            scale(mesh, q, d, DOWN, l * (1.12 if k % 2 else .92), .66, .16, lift, blunt=.8)

    # ARMS --------------------------------------------------------------------------
    def limb(name, pivot):
        return [Mesh(name + e, c, m, pivot=pivot) for e, c, m in (("", SKY, "Stud"), ("Claw", INK, "Stud"), ("Glow", STAR, "Neon"), ("Low", INDIGO, "Stud"))]
    # Two broad ribbon arms sweep out to the sides, with a thin strand beside each.
    pivot = v(1.9, 4.9, .2)
    pale_, dark, light, thin = limb("WingR", pivot)
    ribbon(pale_, dark, light, [v(1.7, 5.4, -.2), v(2.5, 3.9, -.7), v(3.7, 3.0, -.6), v(3.6, 1.8, -.2), v(4.5, .9, -.5), v(5.0, 1.5, -.9)], [.9, 1.3, 1.15, .95, .7, .35], unit(v(.3, .2, -1)), count=16)
    ribbon(thin, dark, light, [v(1.9, 5.3, .7), v(2.9, 4.0, 1.0), v(3.1, 2.7, 1.5), v(4.1, 2.2, 1.6), v(4.5, 3.0, 1.6)], [.8, 1.05, .9, .7, .3], unit(v(.4, .1, -1)), count=13)
    strand(thin, light, [v(2.2, 5.2, .2), v(3.4, 4.3, .2), v(4.1, 3.7, .1), v(5.0, 4.1, -.1), v(5.2, 4.9, -.2)], .28)
    for m in (pale_, dark, light, thin):
        parts.pair(m)
    # Front and side strands that rock back and forth.
    pivot = v(1.4, 4.9, -.4)
    _, dark, light, thin = limb("EarR", pivot)
    thin.name, dark.name = "EarR", "EarRClaw"
    ribbon(thin, dark, light, [v(1.0, 5.0, .1), v(2.0, 3.8, -.3), v(1.75, 2.4, -.5), v(2.5, 1.2, -.7), v(2.1, .2, -1.4), v(2.7, .1, -2.2)], [.7, .95, .85, .7, .5, .3], unit(v(.2, .2, -1)), count=17)
    ribbon(thin, dark, light, [v(.4, 3.0, 0), v(.7, 1.8, -.2), v(.45, .7, 0), v(.95, -.3, -.2), v(.7, -.9, -.7)], [.6, .75, .65, .5, .3], unit(v(-.2, .2, -1)), count=13)
    for m in (thin, light, dark):
        parts.pair(m)
    # The train: three long ribbons flowing out behind.
    pivot = v(0, 4.8, 1.2)
    a, b, c, d = limb("Tail", pivot)
    parts.extend((a, b, c, d))
    ribbon(a, b, c, [v(0, 5.2, .5), v(.15, 3.9, 1.8), v(-.35, 2.6, 2.3), v(.3, 1.4, 2.9), v(-.1, .7, 3.9), v(.2, 1.1, 4.6)], [1.1, 1.5, 1.35, 1.1, .8, .4], unit(v(0, .3, 1)), count=17)
    for s in (-1, 1):
        ribbon(d, b, c, [v(.6 * s, 5.0, .3), v(1.3 * s, 3.8, 1.8), v(1.9 * s, 2.5, 2.2), v(1.5 * s, 1.3, 2.9), v(2.2 * s, .6, 3.6)], [.8, 1.05, .95, .75, .35], unit(v(.2 * s, .25, 1)), count=13)
    # Long arms are what makes it: everything that hangs is stretched downward.
    for m in parts:
        if m.name.startswith("Wing"):
            m.tris = [t * v(1.22, 1, 1) for t in m.tris]
            m.pivot = m.pivot * v(1.22, 1, 1)
        if m.name[:4] in ("Wing", "EarR", "EarL", "Tail"):
            m.tris = [np.where([[False, True, False]] * 3, np.where(t < 4.6, 4.6 - (4.6 - t) * 1.32, t), t) for t in m.tris]
    fit(parts, 7.75 / (max(t[:, 1].max() for m in parts for t in m.tris) - min(t[:, 1].min() for m in parts for t in m.tris)))
    return drop(parts)
