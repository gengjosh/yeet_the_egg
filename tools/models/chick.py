"""Yolk Chick: faceted, studded, still cute.   python tools/models/chick.py"""
import pathlib

import numpy as np

from sculpt import Mesh, hit, png, render, stud_maps, v

OUT = pathlib.Path(__file__).resolve().parents[2] / "assets" / "chick"
LIGHT, YELLOW, AMBER, ORANGE = (255, 206, 40), (255, 174, 20), (252, 134, 14), (236, 90, 16)
CREAM, SHELL, SHELL_IN = (255, 240, 176), (250, 244, 228), (208, 180, 146)
BEAK, BEAK_LOW, CLAW = (255, 122, 16), (214, 78, 16), (226, 88, 16)
INK, IRIS, GLOW, WHITE = (24, 16, 44), (104, 44, 200), (186, 112, 255), (255, 255, 255)

# A boxy ten-sided outline: flat face, angled cheeks, keeled back.
OUTLINE = [(.40, -1.), (.86, -.66), (1., -.05), (.80, .62), (.34, .96),
           (-.34, .96), (-.80, .62), (-1., -.05), (-.86, -.66), (-.40, -1.)]


def ring(y, wide, front, back, at=0., tilt=0., lift=None):
    """lift: up/down shift for the face, cheek, side, rear side and back corners."""
    pts = []
    order = [4, 3, 2, 1, 0, 0, 1, 2, 3, 4]
    for (x, z), corner in zip(reversed(OUTLINE), order):
        depth = z * (front if z < 0 else back)
        pts.append(v(x * wide, y + tilt * z + (lift[4 - corner] if lift else 0), at + depth))
    return pts


def finer(base, push=1.03, at=(.5,)):
    """Twice the corners, so an edge can carry twice the teeth. `at` makes them uneven."""
    out, middle = [], np.mean(base, axis=0)
    for i, (a, b) in enumerate(zip(base, base[1:] + base[:1])):
        m = a + (b - a) * at[i % len(at)]
        out += [a, v(middle[0] + (m[0] - middle[0]) * push, m[1], middle[2] + (m[2] - middle[2]) * push)]
    return out


def jag(base, ups, scale=1.):
    return [p + v(0, u * scale, 0) for p, u in zip(base, ups)]


def radial(degrees):
    """Level direction: 0 is the face, 90 the +X side, 180 the back."""
    a = np.radians(degrees)
    return v(np.sin(a), 0, -np.cos(a))


def feather(mesh, under, degrees, y, flow, length, width, thick, lift=.2, bend=.08, blunt=.45):
    """A blade rooted in whatever is under it, so it can never float."""
    d = radial(degrees)
    skin = hit(under, d * 6 + v(0, y, 0), -d)
    flow = np.asarray(flow, float) / np.linalg.norm(flow)
    root = skin - d * .06
    path = [root, root + flow * length * .42 + d * (lift * .6 + bend), root + flow * length + d * lift]
    mesh.horn(path, [width * blunt, width, 0], thick, d + v(0, .15, 0))


def crack(mesh, under, points, width=.12):
    """A thin dark split draped over a shell; points are (degrees, height)."""
    spots = []
    for (a, y), (b, w) in zip(points, points[1:]):
        steps = max(2, int(np.hypot((b - a) * .025, w - y) / .07))
        spots += [(a + (b - a) * k / steps, y + (w - y) * k / steps) for k in range(steps)]
    spots.append(points[-1])
    rings = []
    for k, (a, y) in enumerate(spots):
        d, p = radial(a), None
        p = hit(under, d * 6 + v(0, y, 0), -d)
        a2, y2 = spots[min(k + 1, len(spots) - 1)]; a1, y1 = spots[max(k - 1, 0)]
        along = radial(a2) * 1.4 - radial(a1) * 1.4 + v(0, y2 - y1, 0)
        side = np.cross(along, d); side /= np.linalg.norm(side)
        w = width * (1 - k / (len(spots) - 1)) ** .6
        rings.append([p - side * w / 2 - d * .03, p + d * .018 - side * w * .3, p + d * .018 + side * w * .3, p + side * w / 2 - d * .03])
    mesh.skin(rings)


def build():
    parts = []

    def part(*a, **k):
        m = Mesh(*a, **k); parts.append(m); return m

    # BODY: a pear with hard planes; the darker lower half meets it in a zigzag.
    zig = [.16, -.14] * 5
    waist = jag(ring(1.32, 1.24, 1.12, 1.14), zig)
    low = part("BodyLow", ORANGE)
    low.loft([ring(.42, .62, .55, .6), ring(.78, 1.1, .98, 1.02), waist])
    body = part("Body", AMBER)
    body.loft([waist, ring(1.86, 1.08, .94, 1.0), ring(2.3, .78, .7, .74)])
    trunk = [Mesh("", 0), Mesh("", 0)]
    trunk[0].tris, trunk[1].tris = list(low.tris), list(body.tris)
    # Long plates down the back and flanks, darker below.
    for a in (118, 152, 208, 242):
        feather(low, trunk, a, 1.62, v(0, -1, 0), .86, .74, .2)
    for a in (100, 135, 180, 225, 260):
        feather(body, trunk, a, 2.12, v(0, -1, 0), .84, .72, .2, lift=.26)

    # BELLY: three overlapping tiers with a deep zigzag hem, lowest first.
    belly = part("Belly", CREAM)
    def skirt(top, hem, span, points, cut, out):
        def at(degrees, y, off):
            d = radial(degrees)
            return hit(trunk, d * 6 + v(0, y, 0), -d) + d * off
        columns = []
        for i in range(points * 2 + 1):
            a, tip = span * (i / points - 1), i % 2
            y = hem if tip else hem + cut
            columns.append([at(a * .86, top, -.05), at(a * .95, (top + y) / 2, .13 if tip else .06), at(a, y, out if tip else .07), at(a, y + .05, -.06)])
        for one, two in zip(columns, columns[1:]):
            middle = np.mean(one + two, axis=0) - radial(0) * .02
            for k in range(3):
                a, b, c, d = one[k], two[k], two[k + 1], one[k + 1]
                for t in ((a, b, c), (a, c, d)):
                    n, way = np.cross(t[1] - t[0], t[2] - t[0]), np.mean(t, axis=0) * v(1, 0, 1)
                    good = n[1] < 0 if k == 2 else np.dot(n, way) > 0
                    belly.tri(*t) if good else belly.tri(t[0], t[2], t[1])
        for column, x in ((columns[0], 1), (columns[-1], -1)):
            # radial(-span) is -X, so each end closes towards its own side.
            for t in ((column[0], column[1], column[3]), (column[1], column[2], column[3])):
                n = np.cross(t[1] - t[0], t[2] - t[0])
                belly.tri(*t) if n[0] * x < 0 else belly.tri(t[0], t[2], t[1])
    skirt(1.84, .92, 46, 3, .26, .2)
    skirt(2.14, 1.34, 50, 4, .26, .25)
    skirt(2.29, 1.74, 42, 3, .26, .3)

    # HEAD: wide low cheeks, flat angled face planes, a chopped crown.
    head = part("Head", YELLOW)
    # Uneven corner heights stop the rings reading as a turned barrel.
    head.loft([ring(2.12, .66, .6, .6), ring(2.42, 1.22, 1.1, 1.0, lift=[-.05, -.12, .14, -.04, -.12]),
               ring(2.88, 1.6, 1.24, 1.2, lift=[.02, -.16, .1, -.14, .12]),
               ring(3.46, 1.3, 1.24, 1.2, lift=[.06, .1, -.12, .14, -.1]), ring(3.95, .9, .8, .86), ring(4.12, .5, .42, .5)])

    # RUFF: big swept plates from the cheek to the nape, like a windblown mane.
    ruff, under = part("Ruff", LIGHT, on_head=True), part("RuffLow", AMBER, on_head=True)
    for s in (-1, 1):
        for a, y, dy, length, width, lift in ((74, 3.2, .12, 1.1, .56, .42), (72, 2.84, -.2, 1.24, .66, .5),
                                              (116, 3.3, -.9, 1.0, .74, .3), (122, 2.86, -1.3, .95, .74, .34)):
            feather(ruff, [head], a * s, y, radial((a + (72 if a < 90 else 30)) * s) + v(0, dy, 0), length, width, .24, lift, blunt=.8)
        for a, y, dy, length, width, lift in ((128, 2.5, -1.4, .85, .66, .34),):
            feather(under, [head], a * s, y, radial((a + (72 if a < 90 else 30)) * s) + v(0, dy, 0), length, width, .2, lift)
    for a in (156, 204):
        feather(under, [head], a, 2.5, v(0, -1, 0), .8, .8, .2, .36)
        feather(under, [head], a, 3.36, v(0, -1, 0), 1.05, .8, .24, .32)
    feather(under, [head], 180, 2.98, v(0, -1, 0), .86, .8, .24, .3)

    # EYES: stacked bevelled plates in one tilted plane, so layers never cross.
    socket = part("EyeRim", LIGHT, on_head=True)
    ink, iris = part("Eyes", INK, "Gloss", on_head=True), part("Iris", IRIS, "Gloss", on_head=True)
    glow, glint = part("IrisGlow", GLOW, "Gloss", on_head=True), part("Glint", WHITE, "Gloss", on_head=True)
    shape = [(-.43, -.14), (-.38, .28), (-.14, .53), (.2, .53), (.46, .27), (.48, -.14), (.26, -.47), (-.18, -.49)]
    size = lambda k, dx=0, dy=0: [(x * k + dx, y * k + dy) for x, y in shape]
    for s in (-1, 1):
        N = radial(24 * s) + v(0, .02, 0); N /= np.linalg.norm(N)
        X = np.cross(N, v(0, 1, 0)); X /= np.linalg.norm(X); X = X if X[0] * s > 0 else -X
        Y = np.cross(X, N) * s; Y = Y if Y[1] > 0 else -Y
        o = v(.68 * s, 2.96, -1.1)
        far = [np.dot(hit([head], o + X * x * k + Y * y * k + N * 3, -N) - o, N) for x, y in shape for k in (0, .5, .9)]
        f = (o + N * (max(far) - .02), X, Y, N)
        socket.plate(f, size(1.2), -.45, .07, .93)
        ink.plate(f, size(1.05), 0, .12, .93)
        iris.plate(f, size(.8), .1, .14, .95)
        glow.plate(f, [(-.31, -.12), (.355, -.12), (.2, -.345), (-.13, -.36)], .12, .155, .95)
        ink.plate(f, size(.56, 0, .06), .12, .17, .95)
        glint.plate(f, [(-.29, .12), (-.26, .3), (-.1, .4), (.05, .31), (.04, .14), (-.13, .05)], .12, .2, .85)
        glint.plate(f, [(.16, -.1), (.17, .02), (.27, .04), (.3, -.07), (.23, -.15)], .12, .19, .85)

    # BEAK: a hooked upper wedge over a shorter jaw.
    beak = part("Beak", BEAK, on_head=True)
    def snout(z, wide, top, mid, bottom):
        return [v(-wide, mid, z), v(-wide * .45, top, z), v(wide * .45, top, z), v(wide, mid, z), v(0, bottom, z)]
    beak.skin([snout(-1.0, .46, 3.04, 2.74, 2.68), snout(-1.46, .34, 2.95, 2.7, 2.66), [v(0, 2.52, -1.98)] * 5])
    jaw = part("BeakLow", BEAK_LOW, on_head=True)
    jaw.skin([snout(-1.0, .34, 2.72, 2.6, 2.32), snout(-1.36, .24, 2.66, 2.54, 2.34), [v(0, 2.4, -1.72)] * 5])

    # WINGS: three tiers of stacked blades, darkest and longest underneath, under a shoulder shield.
    pivot = v(1.02, 2.0, -.2)
    wing, mids, tips = (Mesh(n, c, pivot=pivot) for n, c in (("WingR", LIGHT), ("WingMidR", AMBER), ("WingTipR", ORANGE)))
    def tier(mesh, x, y, z, blades, width, drop, flare):
        for i, (angle, length) in enumerate(blades):
            a = np.radians(angle)
            d = v(flare, np.sin(a), np.cos(a))
            root = v(x - i * .035, y - i * drop, z - i * .04)
            mesh.horn([root, root + d * length * .5 + v(.1, 0, 0), root + d * length], [width * .8, width, 0], .17, v(1, .2, -.4))
    tier(tips, 1.14, 2.1, .05, ((22, 1.75), (4, 1.75), (-15, 1.5), (-36, 1.2)), .56, .2, .9)
    tier(mids, 1.3, 2.14, -.1, ((12, 1.25), (-8, 1.22), (-30, .98)), .6, .24, .66)
    shield = [v(1.36, 2.42, -.22), v(1.66, 2.3, .4), v(1.74, 1.96, .62), v(1.66, 1.66, .3), v(1.5, 1.3, .06), v(1.4, 1.5, -.5), v(1.32, 2.06, -.66)]
    peak, heart = v(1.86, 2.02, -.12), v(.9, 1.95, -.1)
    wing.solid([[a, b, peak] for a, b in zip(shield, shield[1:] + shield[:1])] + [[a, b, heart] for a, b in zip(shield, shield[1:] + shield[:1])])
    parts += [wing, wing.mirrored("WingL"), mids, mids.mirrored("WingMidL"), tips, tips.mirrored("WingTipL")]

    # TAIL: a raised fan, long light blades with dark ones showing between them.
    pivot = v(0, 1.45, 1.0)
    tail, taillow = part("Tail", LIGHT, pivot=pivot), part("TailLow", ORANGE, pivot=pivot)
    def plume(mesh, angle, length, width, out):
        # Out over the shell first, then curling up like a raised hand.
        a = np.radians(angle)
        root = v(np.sin(a) * .2, 1.5, .8 + out)
        mid = root + v(np.sin(a) * .5, .1 + np.cos(a) * .24, .74)
        tip = mid + v(np.sin(a), np.cos(a), .32) * length
        mesh.horn([root, mid, mid * .55 + tip * .45 + v(0, 0, .06), tip], [width * .5, width * .8, width, 0], .17, v(0, -.45, 1))
    for angle, length in ((-76, 1.0), (-38, 1.35), (0, 1.6), (38, 1.35), (76, 1.0)):
        plume(tail, angle, length, .74, .08)
    for angle, length in ((-57, 1.2), (-19, 1.5), (19, 1.5), (57, 1.2)):
        plume(taillow, angle, length, .6, -.1)

    # SHELL CUP: thick, chipped into uneven teeth, sitting proud of the body.
    teeth = [.34, -.2, .1, -.12, .52, -.16, .2, -.26, .3, -.06, .12, -.24, .56, -.1, .16, -.22, .42, .04, .24, -.28]
    cuts = (.36, .6, .5, .68, .4, .55, .34, .62, .45, .58)
    grow = lambda *a, **k: finer(ring(*a, **k), at=cuts)
    out = [grow(.3, .66, .62, .66), grow(.62, 1.28, 1.18, 1.2, lift=[.04, -.06, .06, -.04, .05]), jag(grow(1.06, 1.56, 1.46, 1.46), teeth)]
    ins = jag(grow(1.02, 1.22, 1.12, 1.14), teeth, .8)
    cup = part("Shell", SHELL); cup.loft(out, cap=(True, False))
    lip = part("ShellRim", SHELL_IN)
    lip.loft([out[-1], ins, grow(.7, 1.0, .9, .95)], cap=(False, False))
    crack(lip, [cup], [(-34, .9), (-28, .78), (-33, .68), (-22, .56), (-25, .46)])
    crack(lip, [cup], [(-28, .78), (-20, .82), (-15, .74)], .08)
    crack(lip, [cup], [(-128, .86), (-120, .72), (-127, .6), (-116, .48)])
    crack(lip, [cup], [(150, .9), (158, .76), (151, .64), (163, .5)])

    # SHELL CAP: a tilted, chipped helmet with thick broken edges.
    down = [.06, -.34, .16, -.5, .02, -.16, .12, -.42, .1, -.2, .14, -.46, .0, -.26, .12, -.38, .08, -.14, .18, -.42]
    edge = grow(3.94, 1.54, 1.46, 1.4, tilt=.1)
    rim_out = jag(edge, down)
    rim_in = jag(grow(3.94, 1.26, 1.18, 1.14, tilt=.1), down, .8)
    cap = part("ShellCap", SHELL, on_head=True)
    cap.loft([rim_out, grow(4.24, 1.26, 1.12, 1.16, tilt=.1, lift=[.08, -.1, .1, -.08, .1]),
              grow(4.62, .56, .46, .56, at=.06, lift=[.06, .2, -.02, .2, .04])], cap=(False, True))
    caplip = part("ShellCapRim", SHELL_IN, on_head=True)
    caplip.loft([grow(3.8, .86, .8, .8), rim_in, rim_out], cap=(False, False))
    crack(caplip, [cap], [(28, 4.0), (22, 4.12), (31, 4.22), (24, 4.36), (30, 4.46)])
    crack(caplip, [cap], [(31, 4.22), (42, 4.26), (47, 4.34)], .08)
    crack(caplip, [cap], [(-104, 4.0), (-96, 4.12), (-106, 4.24), (-98, 4.38)])
    crack(caplip, [cap], [(166, 4.1), (174, 4.22), (164, 4.34), (172, 4.46)])

    # CREST: hooked blades bursting out of the top.
    crest, crestlow = part("Crest", LIGHT, on_head=True), part("CrestLow", ORANGE, on_head=True)
    for x, z, mx, my, mz, tx, ty, tz, w in ((0, -.1, .02, 5.0, -.1, .12, 5.62, .42, .52), (-.2, 0, -.44, 4.86, .02, -.92, 5.22, .42, .46), (.2, 0, .46, 4.84, .06, .98, 5.12, .5, .46)):
        crest.horn([v(x, 4.4, z), v(mx, my, mz), v(tx, ty, tz)], [w * .75, w, 0], .22, v(0, .3, -1))
    for mx, my, mz, tx, ty, tz in ((-.2, 4.86, .36, -.34, 5.2, .98), (.24, 4.84, .38, .4, 5.12, 1.02)):
        crestlow.horn([v(mx * .5, 4.4, .2), v(mx, my, mz), v(tx, ty, tz)], [.34, .44, 0], .2, v(0, 0, 1))

    # FEET: a chunky ankle, three knuckled toes and a spur, flat underneath.
    foot = Mesh("FootR", CLAW, pivot=v(.56, .56, -.1))
    def slab(p, wide, high, way):
        r = v(-way[2], 0, way[0]) * wide / 2
        return [p - r, p + r, p + r * .9 + v(0, high * .6, 0), p + r * .35 + v(0, high, 0), p - r * .35 + v(0, high, 0), p - r * .9 + v(0, high * .6, 0)]
    def toe(angle, length, wide, start):
        d = radial(angle); p = v(.58, -.08, -.1) + d * start
        foot.skin([slab(p, wide * .8, .34, d), slab(p + d * length * .5, wide, .4, d), slab(p + d * length * .74, wide * .7, .26, d), [p + d * length + v(0, .02, 0)] * 6])
    foot.skin([slab(v(.58, -.08, .16), .5, .44, v(0, 0, -1)), slab(v(.58, -.08, -.16), .62, .5, v(0, 0, -1)), slab(v(.58, -.08, -.4), .46, .4, v(0, 0, -1))])
    foot.skin([[v(.58 + x * k, y, -.08 + z * k) for x, z in ((-.2, -.2), (.2, -.2), (.2, .2), (-.2, .2))] for y, k in ((.2, 1.15), (.72, .9))])
    toe(-34, .98, .38, .1); toe(2, 1.12, .42, .16); toe(38, .98, .38, .1); toe(180, .66, .34, .12)
    parts += [foot, foot.mirrored("FootL")]
    lowest = min(t[:, 1].min() for m in parts for t in m.tris)
    for m in parts:
        m.tris = [t - v(0, lowest, 0) for t in m.tris]
        if m.pivot is not None:
            m.pivot = m.pivot - v(0, lowest, 0)
    return parts


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    parts = build()
    stud_maps(OUT)
    at = v(0, 2.7, 0)
    shots = {"front": v(0, 3.3, -14), "side": v(-14, 3.3, 0), "three_quarter": v(-9, 5, -10.4), "back": v(5.4, 5.2, 12.4)}
    behind = v(.5, .78, .45)  # the sun moves behind the camera for the back view
    images = [render(parts, OUT / f"{n}.png", eye, at, size=900, focal=4.2, **({"sun": behind} if n == "back" else {})) for n, eye in shots.items()]
    png(OUT / "sheet.png", np.concatenate([np.concatenate(images[:2], 1), np.concatenate(images[2:], 1)], 0))
    print("triangles", sum(len(m.tris) for m in parts), {m.name: len(m.tris) for m in parts})
