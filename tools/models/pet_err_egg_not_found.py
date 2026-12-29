"""ERR_EGG_NOT_FOUND: a corrupted egg. Its shell, wings and crown are cut into
level bands that slipped sideways, with magenta and cyan light in every cut.

python tools/models/pet_kit.py err_egg_not_found
"""
import numpy as np

from chick import OUTLINE
from pet_clover_fox import bib
from pet_kit import Parts, drop, eyes, feather, hit, radial, ring
from sculpt import Mesh, v

NAME = "ERR_EGG_NOT_FOUND"
GIANT = True
SCALE = .9
VOID, DUSK, INDIGO, HAZE = (36, 30, 66), (60, 50, 112), (92, 76, 172), (176, 160, 255)
SHELL, SHADE = (240, 243, 255), (176, 184, 232)
MAGENTA, CYAN = (255, 0, 200), (0, 255, 220)

# The egg: height and half width. Everything above NECK belongs to the head.
EGG = ((.8, .9), (1.2, 1.55), (1.9, 2.1), (2.7, 2.4), (3.5, 2.42), (4.3, 2.28), (5.0, 2.04), (5.6, 1.68), (6.2, 1.2), (6.8, .5))
NECK = 2.72
# Level cuts: lower edge and how far the band above it slipped (x, z).
BANDS = ((.8, 0, 0), (1.45, .34, .06), (2.05, -.42, 0), (NECK, 0, 0), (4.72, .5, .06), (5.45, -.46, .1), (6.12, .34, .04))


def unit(a):
    a = np.asarray(a, float)
    return a / np.linalg.norm(a)


def wide(y):
    return float(np.interp(y, [e[0] for e in EGG], [e[1] for e in EGG]))


def reach(degrees, y, off=0.):
    """A point of the egg's outside: `degrees` round it, at height y, `off` further out."""
    d, r = radial(degrees), wide(y)
    pts = [v(x * r, 0, z * r * (.92 if z < 0 else .98)) for x, z in OUTLINE]
    for a, b in zip(pts, pts[1:] + pts[:1]):
        e = b - a
        det = d[0] * e[2] - d[2] * e[0]
        if abs(det) < 1e-9:
            continue
        far, k = (a[0] * e[2] - a[2] * e[0]) / det, (a[0] * d[2] - a[2] * d[0]) / det
        if far > 0 and -1e-6 <= k <= 1 + 1e-6:
            return d * (far + off) + v(0, y, 0)


def shell(mesh, spans, slip, thick=.3, sink=.3):
    """A thick piece of egg shell. spans: (from, to, low, high) in degrees and heights;
    neighbours meet in a square step, like missing pixels."""
    rings = []
    for a0, a1, low, high in spans:
        steps = max(1, round((a1 - a0) / 22))
        for k in range(steps + 1):
            a = a0 + .4 + (a1 - a0 - .8) * k / steps
            m = (low + high) / 2
            rings.append([reach(a, low, thick * .72), reach(a, m, thick), reach(a, high, thick * .72), reach(a, high, -sink), reach(a, low, -sink)])
    mesh.skin([[p + v(slip[0], 0, slip[1]) for p in r] for r in rings])


def clip(poly, low, high):
    """The part of a convex outline between two heights."""
    for sign, edge in ((1, low), (-1, -high)):
        out = []
        for a, b in zip(poly, poly[1:] + poly[:1]):
            da, db = a[1] * sign - edge, b[1] * sign - edge
            if da >= 0:
                out.append(a)
            if (da > 0) != (db > 0) and abs(da - db) > 1e-9:
                k = da / (da - db)
                out.append((a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k))
        poly = out
        if len(poly) < 3:
            return []
    clean = [p for p, q in zip(poly, poly[1:] + poly[:1]) if np.hypot(p[0] - q[0], p[1] - q[1]) > .02]
    area = sum(p[0] * q[1] - q[0] * p[1] for p, q in zip(clean, clean[1:] + clean[:1])) / 2
    return clean if len(clean) > 2 and abs(area) > .012 else []


def slab(mesh, place, poly, d, thick, inset=.8):
    """A flat piece with a ridge round its rim. place(u, w, d) puts it in the world."""
    cx, cy = np.mean(poly, axis=0)
    loop = lambda k, z: [place(cx + (x - cx) * k, cy + (y - cy) * k, z) for x, y in poly]
    mesh.skin([loop(inset, d - thick), loop(1, d - thick * .3), loop(1, d + thick * .3), loop(inset, d + thick)])


def blade(mesh, glow, place, root, tip, width, d, thick, cuts, blunt=.5, belly=.6, tint=None):
    """A long kite cut at the heights `cuts` = (height, slip); each band slips by itself
    and a neon line shines in the cut. `tint` = {band: mesh} recolours whole bands."""
    root, tip = np.array(root, float), np.array(tip, float)
    long = tip - root
    side = np.array([-long[1], long[0]]) / np.hypot(*long)
    at = lambda k, s: tuple(root + long * k + side * s * width / 2)
    poly = [at(0, -blunt), at(belly, -1), at(1, -.2), at(1, .2), at(belly, 1), at(0, blunt)]
    edges = [(-99, 0)] + list(cuts) + [(99, 0)]
    before = None
    for i in range(len(edges) - 1):
        low, slip = edges[i]
        piece = clip(poly, low, edges[i + 1][0])
        if not piece:
            before = None
            continue
        piece = [(x + slip, y) for x, y in piece]
        slab((tint or {}).get(i, mesh), place, piece, d, thick)
        foot = [x for x, y in piece if y < low + .03]
        if before and len(foot) > 1:
            a, b = min(foot + before), max(foot + before)
            slab(glow, place, [(a - .03, low - .055), (b + .03, low - .055), (b + .03, low + .055), (a - .03, low + .055)], d, thick * 1.12, .97)
        before = [x for x, y in piece if y > edges[i + 1][0] - .03]


def cube(mesh, p, size, turn=0.):
    """A pixel: a block with cut corners, slightly turned."""
    size = np.ones(3) * size
    c, s = np.cos(turn), np.sin(turn)
    X, Z = v(c, 0, s), v(-s, 0, c)
    loop = lambda k, y: [v(*p) + X * x * size[0] * k / 2 + Z * z * size[2] * k / 2 + v(0, y * size[1] / 2, 0)
                         for x, z in ((-1, -.7), (-.7, -1), (.7, -1), (1, -.7), (1, .7), (.7, 1), (-.7, 1), (-1, .7))]
    mesh.skin([loop(.8, -1), loop(1, -.7), loop(1, .7), loop(.8, 1)])


def build():
    parts = Parts()

    # CORE: the dark thing inside the egg, one lump per band, each slipped like its shell.
    low, body, head = parts("BodyLow", VOID), parts("Body", DUSK), parts("Head", DUSK, on_head=True)
    def lump(mesh, y0, y1, slip, out=0.):
        mid = [y for y, _ in EGG if y0 + .1 < y < y1 - .1]
        mesh.loft([[p + v(slip[0], 0, slip[1]) for p in ring(y, wide(y) + out, wide(y) * .92 + out, wide(y) * .98 + out)] for y in [y0] + mid + [y1]])
    lump(low, .8, 1.5, (0, 0)); lump(body, 1.45, 2.1, BANDS[1][1:]); lump(body, 2.05, NECK + .05, (-.1, 0))
    lump(head, NECK, 4.76, (0, 0))
    dark = parts("Crown", INDIGO, on_head=True)
    lump(dark, 4.7, 5.5, BANDS[4][1:]); lump(dark, 5.42, 6.15, BANDS[5][1:])
    trunk, skull = [Mesh("", 0)], [Mesh("", 0)]
    trunk[0].tris, skull[0].tris = low.tris + body.tris, list(head.tris)

    # SHELL: what is left of it. Square bites are missing, and round the face it is open.
    egg, shade = parts("Shell", SHELL), parts("ShellLow", SHADE)
    cap = parts("ShellCap", SHELL, on_head=True)
    shell(shade, [(-180, -120, .86, 1.45), (-120, -60, .86, 1.45), (-60, -34, .86, 1.45), (-34, 8, .86, 1.12), (8, 40, .86, 1.3), (40, 180, .86, 1.45)], (0, 0))
    shell(egg, [(52, 84, 1.45, 1.98), (84, 150, 1.45, 2.05), (150, 178, 1.45, 1.8), (178, 250, 1.45, 2.05), (250, 308, 1.45, 1.86)], BANDS[1][1:], .32)
    shell(egg, [(66, 112, 2.05, 2.62), (112, 134, 2.05, 2.3)], (-.1, 0), .24)
    shell(egg, [(196, 262, 2.05, NECK), (262, 292, 2.05, 2.5)], BANDS[2][1:], .3)
    # Head: two cheeks and a back with holes, then the bands of the crown.
    shell(cap, [(66, 84, 2.95, 4.3), (84, 118, 2.78, 4.72), (118, 140, 3.3, 4.72), (140, 160, 3.9, 4.72)], (.12, 0), .3)
    shell(cap, [(188, 214, 3.4, 4.72), (214, 248, 2.78, 4.72), (248, 280, 2.78, 4.4), (280, 298, 3.4, 4.72)], (-.2, 0), .3)
    shell(cap, [(150, 206, 2.8, 3.3)], (.2, .1), .26)
    shell(cap, [(-74, -36, 4.72, 5.45), (-36, -10, 4.5, 5.45), (-10, 24, 4.72, 5.45), (24, 112, 4.72, 5.45), (112, 160, 5.0, 5.45), (160, 236, 4.72, 5.45)], BANDS[4][1:], .3)
    shell(cap, [(-150, 26, 5.45, 6.12), (26, 52, 5.45, 5.75), (84, 122, 5.45, 5.8), (122, 206, 5.45, 6.12)], BANDS[5][1:], .3)
    lump(cap, 6.12, 6.8, BANDS[6][1:], .26)

    # CUTS: a sheet of light between the bands, magenta and cyan in turn.
    glow, headglow = parts("BodyGlow", CYAN, "Neon"), parts("HeadGlow", MAGENTA, "Neon", on_head=True)
    headcyan = parts("HeadCyan", CYAN, "Neon", on_head=True)
    def sheet(mesh, y, x, z, out=.34, high=.055):
        r = wide(y) + out
        loop = lambda h: [p + v(x, h, z) for p in ring(y, r, r * .92, r * .98)]
        mesh.loft([loop(-high), loop(high)])
    shell(glow, [(50, 310, 1.39, 1.52)], (.17, .03), .42); shell(glow, [(56, 304, 1.99, 2.13)], (-.04, 0), .4)
    sheet(headglow, NECK + .02, -.02, 0, .16); sheet(headcyan, 4.72, .25, .03, .24); sheet(headglow, 5.45, .02, .08, .24); sheet(headcyan, 6.13, -.06, .07, .22)

    # BELLY: three tiers of pale scales in the hole of the shell.
    belly = parts("Belly", HAZE)
    for t, h, span, n, out in ((1.75, .98, 38, 3, .16), (2.2, 1.42, 46, 4, .26), (2.64, 1.88, 40, 3, .36)):
        bib(belly, trunk, v(.08, 0, 0), t, h, span, n, .24, out)

    # FACE: one good eye; the other one failed to load and shows as slipped pixels.
    both = Parts()
    eyes(both, skull, (.9, 3.84, -1.4), 21, size=1.45, rim=HAZE, iris=(0, 150, 170), light=(60, 255, 226))
    for m in both:
        mine = parts(m.name, m.color, m.material, on_head=True)
        mine.tris = [t for t in m.tris if t[:, 0].mean() < 0]
    find = lambda name: next(m for m in parts if m.name == name)
    N = unit(radial(21) + v(0, .02, 0)); X = unit(np.cross(v(0, 1, 0), N)); X = X if X[0] > 0 else -X
    Y = unit(np.cross(X, N)); Y = Y if Y[1] > 0 else -Y
    o = v(.92, 3.84, -1.4)
    far = max(np.dot(p - o, N) for x in (-.6, 0, .6) for y in (-.6, 0, .6) if (p := hit(skull, o + X * x + Y * y + N * 4, -N)) is not None)
    o = o + N * (far - .02)
    def pixels(mesh, x0, x1, y0, y1, low, high, slip=0.):
        mesh.plate((o, X, Y, N), [(x0 + slip, y0), (x1 + slip, y0), (x1 + slip, y1), (x0 + slip, y1)], low, high, .95)
    for x0, x1, y0, y1, s in ((-.5, .5, .5, .8, 0), (-.78, .78, .0, .52, 0), (-.78, .78, -.5, .02, .14), (-.5, .5, -.8, -.48, .14)):
        pixels(find("EyeRim"), x0, x1, y0, y1, -.6, .08, s)
        pixels(find("Eyes"), x0 + .12, x1 - .12, y0 + (.12 if y0 < -.7 else -.01), y1 - (.12 if y1 > .7 else -.01), 0, .15, s)
    for x0, x1, y0, y1, s in ((-.36, .36, .42, .6, 0), (-.58, -.36, .03, .44, 0), (.36, .58, .03, .44, 0), (-.58, -.36, -.42, -.01, .14), (.36, .58, -.42, -.01, .14), (-.36, .36, -.62, -.36, .14)):
        pixels(headglow, x0, x1, y0, y1, .1, .2, s)
    pixels(find("Glint"), -.28, .04, .02, .34, .12, .27); pixels(find("Glint"), .08, .24, -.26, -.1, .12, .24, .14)
    # A crooked pixel grin with one tooth, and brows that argue with each other.
    def front(mesh, x0, x1, y0, y1, out, back=.3):
        z = min(hit(skull, v(x, y, -6), v(0, 0, 1))[2] for x in (x0, x1) for y in (y0, y1))
        mesh.plate((v(0, 0, z), v(1, 0, 0), v(0, 1, 0), v(0, 0, -1)), [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], -back, out, .94)
    for x0, x1, y in ((-.62, -.38, 3.2), (-.42, -.14, 3.04), (-.18, .24, 2.92), (.2, .46, 3.04), (.42, .66, 3.22)):
        front(headcyan, x0, x1, y, y + .2, .1 + abs(x0) * .02)
    front(find("Glint"), .02, .28, 2.82, 3.1, .17)
    dark.horn([v(-.2, 4.44, -2.2), v(-.9, 4.74, -2.22), v(-1.6, 4.72, -1.75), v(-2.1, 4.9, -1.1)], [.2, .3, .28, 0], .22, v(-.3, .2, -1))
    dark.horn([v(.22, 4.62, -2.2), v(.95, 4.86, -2.22), v(1.7, 4.66, -1.75), v(2.3, 4.6, -1.0)], [.2, .3, .28, 0], .22, v(.3, .2, -1))

    # BACK: dark quills where the shell is gone.
    quill = parts("Quills", INDIGO)
    for a, y in ((140, 2.6), (165, 2.66), (190, 2.6), (152, 2.1), (178, 2.1)):
        feather(quill, trunk, a, y, v(0, -1, 0), 1.0, .66, .2, lift=.5)
    for a, y in ((164, 4.5), (184, 4.5), (150, 3.75), (174, 3.8), (196, 3.3)):
        feather(dark, skull, a, y, v(0, -1, 0), 1.0, .66, .2, lift=.55)

    # CROWN: tall shards behind the open top, cut by the same level lines.
    flat = lambda z, lean: (lambda u, w, d: v(u, w, z - d + (w - 5) * lean))
    tall = ((5.75, .3), (6.7, -.34), (7.6, .3))
    for x, tx, ty, w in ((-1.5, -3.3, 7.3, 1.05), (1.5, 3.3, 7.1, 1.05), (-1.15, -2.5, 8.35, 1.2), (1.15, 2.45, 8.5, 1.2)):
        blade(dark, headglow, flat(.75, .2), (x, 4.7), (tx, ty), w, 0, .2, tall)
    for x, tx, ty, w in ((-1.5, -2.55, 6.8, .95), (1.5, 2.6, 6.6, .95)):
        blade(cap, headcyan, flat(.35, .16), (x, 4.7), (tx, ty), w, 0, .2, tall)

    # "?": what should have been the file name, floating between the horns.
    sign = parts("Question", MAGENTA, "Neon", on_head=True)
    c = .27
    for x0, x1, y0, y1 in ((-1.5, 1.5, 5, 6), (-1.5, -.5, 4, 5.02), (.5, 1.5, 3, 5.02), (-.5, .52, 2, 3.02), (.48, .9, 2.4, 3.02), (-.5, .5, 0, 1)):
        slab(sign, lambda u, w, d: v(.2 + u * c, 7.0 + w * c, .2 - d), [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], 0, .2, .9)

    # WINGS: fans of dark and shell blades, every level band pushed out or in.
    pivot = v(1.75, 2.75, .75)
    yaw = np.radians(36)
    U, D = v(np.cos(yaw), 0, np.sin(yaw)), v(np.sin(yaw), 0, -np.cos(yaw))
    P = lambda u, w, d: pivot + U * u + v(0, w, 0) + D * (d + .025 * max(u, 0) ** 2)
    names = (("", SHELL, "Stud"), ("Mid", INDIGO, "Stud"), ("Tip", VOID, "Stud"), ("Glow", MAGENTA, "Neon"))
    wing, mid, tip, light = (Mesh("WingR" + n, c, m, pivot=pivot) for n, c, m in names)
    cuts = ((-.9, .3), (.1, -.3), (1.2, .42), (2.3, -.34), (3.4, .4), (4.4, -.16))
    wing.skin([[P(u + x * s, w + y * s, z * s) for x, y, z in ((1, 0, .1), (.3, .9, .5), (-.8, .5, .3), (-.8, -.6, -.2), (.3, -.9, -.4))] for u, w, s in ((-.5, -.15, .3), (.35, .2, .52), (1.1, .75, .5), (1.6, 1.5, .3))])
    long = (((1., .9), (2.9, 4.9)), ((1.1, .8), (4.5, 4.1)), ((1.1, .5), (5.4, 2.3)), ((.9, .3), (5.1, .4)), ((.6, .1), (3.8, -1.3)))
    for i, (a, b) in enumerate(long):
        blade(tip, light, P, a, b, 1.5, -.05 + .1 * (i % 2), .17, cuts, tint={(0, 5, 0, 3, 0)[i]: light} if i % 2 else None)
    for i in range(4):
        (a, b), (c0, e) = long[i], long[i + 1]
        a, b = (np.array(a) + c0) / 2, (np.array(b) + e) / 2
        for s in (1, -1):
            blade(mid, light, P, a, a + (b - a) * .74, 1.2, .3 * s, .15, cuts)
    for i, (a, b) in enumerate(long):
        a, b = np.array(a), np.array(b)
        for s in (1, -1):
            blade(wing, light, P, a * .8, a + (b - a) * .46, 1.1, .54 * s, .15, cuts)
    for m in (wing, mid, tip, light):
        parts.pair(m)
    parts[-1].color = CYAN  # the two colours of a broken screen, one for each side

    # TAIL: blocks that lost their line, ending in a lost mouse pointer.
    pivot = v(0, 1.7, 1.7)
    tail, joint, arrow, edge = (parts("Tail" + n, c, m, pivot=pivot) for n, c, m in (("", INDIGO, "Stud"), ("Glow", MAGENTA, "Neon"), ("Tip", SHELL, "Stud"), ("Low", VOID, "Stud")))
    path = [v(0, 1.6, 1.6), v(.12, 1.35, 2.5), v(-.14, 1.3, 3.35), v(.12, 1.55, 4.15), v(-.08, 2.15, 4.75), v(.06, 2.9, 5.0)]
    for k, p in enumerate(path):
        cube(tail if k % 2 == 0 else edge, p, 1.12 - .1 * k, .2 * (-1) ** k)
        if k:
            m = (p + path[k - 1]) / 2
            cube(joint, m, (.62 - .05 * k), .1)
    point = lambda u, w, d: v(u * .92, 3.05 + w * .92, 5.05 + d + w * .12)
    for mesh, grow, thick in ((edge, 1.28, .16), (arrow, 1., .26)):
        for poly in ([(0, 2.5), (-1.1, .55), (0, .95)], [(0, 2.5), (0, .95), (1.1, .55)], [(-.24, -.1), (.24, -.1), (.24, 1.3), (-.24, 1.3)]):
            slab(mesh, point, [(x * grow + (.0 if x else 0), 1.1 + (y - 1.1) * grow) for x, y in poly], 0, thick, .92)

    # LEGS: stepped blocks with three square toes.
    pivot = v(1.0, 1.35, 0)
    foot, claw = Mesh("FootR", INDIGO, pivot=pivot), Mesh("FootRClaw", MAGENTA, "Neon", pivot=pivot)
    cube(foot, (1.0, .95, 0), (.95, 1.0, .95), .1); cube(foot, (1.1, .32, .02), (1.12, .62, 1.15), -.1)
    for a, long_ in ((-30, 1.05), (4, 1.25), (38, 1.05)):
        d = radial(a)
        cube(foot, v(1.1, .24, 0) + d * long_ * .72, (.46, .48, .74), np.radians(a))
        cube(claw, v(1.1, .16, 0) + d * (long_ + .16), (.3, .3, .3), np.radians(a))
    cube(foot, (1.1, .22, .72), (.42, .4, .5), 0)
    for m in (foot, claw):
        parts.pair(m)

    # BITS: pixels of the missing shell, drifting off.
    bits, hot = parts("Bits", SHELL), parts("BitsHot", MAGENTA, "Neon")
    for x, y, z, s in ((-2.6, 5.9, .6, .4), (3.0, 5.5, .2, .34), (-2.3, 1.0, 2.6, .4), (2.4, 3.6, 2.6, .42), (2.9, .9, -1.2, .34)):
        cube(bits, (x, y, z), s, x)
    for x, y, z, s in ((-3.0, 5.2, .1, .26), (2.6, 6.2, .8, .28), (-1.7, 4.2, 3.3, .3), (-2.8, 1.5, -1.3, .26), (1.7, 5.0, 3.0, .24)):
        cube(hot, (x, y, z), s, y)

    for m in parts:
        m.tris = [t * SCALE for t in m.tris]
        if m.pivot is not None:
            m.pivot = m.pivot * SCALE
    return drop(parts)
