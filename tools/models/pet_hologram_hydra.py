"""Hologram Hydra: three finned heads on striped necks, hexagon armour, a tail breaking up into pixels.

python tools/models/pet_kit.py hologram_hydra
"""
import numpy as np

from pet_clover_fox import curve, unit
from pet_kit import Parts, drop, eyes, ring
from pet_magma_dragon import BARREL, scale, surface, tube
from sculpt import Mesh, hit, v

NAME = "Hologram Hydra"
GIANT = True
SCALE = .825
DEEP, TEAL, AQUA, ICE = (28, 92, 212), (24, 178, 240), (112, 240, 255), (226, 252, 255)
VIOLET, GLOW = (126, 66, 236), (110, 255, 232)
X, Y, Z = np.eye(3)


def hexagon(o, out, up, mesh, size, low, high, inset=.8):
    """A six-sided armour tile lying on the skin at `o`."""
    out = unit(out); up = unit(up - out * np.dot(up, out)); side = np.cross(up, out)
    mesh.plate((o, side, up, out), [(np.sin(a) * size * .92, np.cos(a) * size * 1.08) for a in np.arange(6) * np.pi / 3], low, high, inset)


def fin(web, ribs, root, spokes, face, width=.3, thick=.05, notch=.72):
    """A fan: stiff ribs with a notched web between them."""
    root, face = np.asarray(root, float), unit(face)
    tips = [root + np.asarray(s, float) for s in spokes]
    edge = [tips[0]]
    for a, b in zip(tips, tips[1:]):
        edge += [root + ((a + b) / 2 - root) * notch, b]
    edge = [root + (p - root) * .93 for p in edge]
    for a, b in zip(edge, edge[1:]):
        # Each piece is a closed wedge of its own, sharing the root.
        web.skin([[p + face * thick for p in (root, a, b)], [p - face * thick for p in (root, a, b)]])
    for t in tips:
        way = t - root
        ribs.horn([root - way * .08, root + way * .4 + face * .02, t], [width * .8, width, 0], width * .5, face)


def skull(mouth, crown):
    """One head round the origin at the chick's size. mouth: how far it opens."""
    parts = Parts()
    head, light, deep = parts("Head", TEAL), parts("HeadTop", AQUA), parts("HeadLow", DEEP)
    violet, glow, pale = parts("HeadFins", VIOLET), parts("HeadGlow", GLOW, "Neon"), parts("HeadPale", ICE)
    head.loft([ring(2.2, .74, .7, .8), ring(2.5, 1.3, 1.12, 1.1, lift=[-.05, -.1, .1, -.04, -.1]), ring(3.0, 1.64, 1.26, 1.3, lift=[.02, -.14, .1, -.12, .1]),
               ring(3.62, 1.48, 1.24, 1.36, lift=[.06, .1, -.1, .12, -.1]), ring(4.12, 1.02, .9, 1.1, lift=[.04, -.05, .06, -.04, .1]), ring(4.32, .5, .42, .66)])
    core = [Mesh("", 0)]
    core[0].tris = list(head.tris)
    # SNOUT: a long wedge with a raised nose, over a jaw that can hang open.
    def box(z, wide, top, low, slope=.6):
        return [v(-wide, low, z), v(-wide * 1.04, (top + low) / 2, z), v(-wide * slope, top, z), v(0, top + .08, z - .06), v(wide * slope, top, z), v(wide * 1.04, (top + low) / 2, z), v(wide, low, z), v(0, low - .05, z - .08)]
    light.skin([box(-.95, .66, 3.2, 2.56, .5), box(-1.5, .7, 2.98, 2.52, .5), box(-2.0, .62, 2.92, 2.5), box(-2.32, .36, 2.84, 2.56, .5)])
    def drop_jaw(points):
        c, s = np.cos(mouth), np.sin(mouth)
        return [v(p[0], 2.5 + (p[1] - 2.5) * c + (p[2] + .9) * s, -.9 + (p[2] + .9) * c - (p[1] - 2.5) * s) for p in points]
    pale.skin([drop_jaw(box(z, w, t, b)) for z, w, t, b in ((-.8, .62, 2.56, 2.14), (-1.5, .58, 2.54, 2.16), (-1.96, .44, 2.52, 2.24), (-2.16, .24, 2.48, 2.32))])
    if mouth > .1:
        violet.skin([drop_jaw([v(-w, 2.5, z), v(w, 2.5, z), v(w * .7, 2.66, z), v(-w * .7, 2.66, z)]) for z, w in ((-.9, .36), (-1.5, .36), (-1.9, .2))])
    for s in (-1, 1):
        pale.horn([v(.46 * s, 2.62, -1.98), v(.47 * s, 2.44, -2.04), v(.44 * s, 2.18, -2.02)], [.22, .2, 0], .1, -Z)
        glow.horn([v(.14 * s, 2.78, -2.26), v(.27 * s, 2.86, -2.24), v(.42 * s, 2.96, -2.06)], [.09, .16, 0], .1, v(0, .4, -1))
    eyes(parts, core, (.78, 3.24, -1.14), 26, 1.08, rim=VIOLET, iris=(10, 126, 214), light=(110, 255, 232), on_head=False)
    rim = next(m for m in parts if m.name == "EyeRim")
    violet.tris += rim.tris
    parts.remove(rim)
    for s in (-1, 1):
        # brow: a bright ridge that turns into a swept-back horn
        light.horn([v(.1 * s, 3.5, -1.36), v(.6 * s, 3.92, -1.42), v(1.2 * s, 3.98, -.98), v(1.62 * s, 4.24, -.2), v(1.8 * s, 4.72, .7)], [.26, .34, .4, .36, 0], .22, v(.4 * s, .4, -1))
        # cheek fans
        fin(violet, light, v(1.28 * s, 3.0, -.2), [v(1.1 * s, .85, .75), v(1.5 * s, .22, .7), v(1.25 * s, -.5, .55)], v(-.35 * s, .1, -1), .36)
        glow.horn([v(1.2 * s, 3.05, -.42), v(1.5 * s, 3.08, -.4), v(2.05 * s, 3.1, -.1)], [.2, .3, 0], .14, v(.3 * s, 0, -1))
    for y, angles, mesh, long in ((2.85, (118, 150, 180), deep, 1.0), (3.4, (100, 134, 166), head, 1.05), (3.95, (116, 150, 180), light, .95)):
        for a in angles:
            for s in ((-1, 1) if a < 180 else (1,)):
                out = v(np.sin(np.radians(a)) * s, 0, -np.cos(np.radians(a)))
                scale(mesh, surface(core, v(0, y, 0), out), out, v(0, -1, .1), long, .92, .24, .36)
    # CREST: a sail of blades with light between them.
    blades = ((-.95, 4.05, 1.0, .5), (-.45, 4.25, 1.55, .95), (.15, 4.2, 1.7, 1.45), (.7, 3.9, 1.35, 1.6)) if crown else ((-.6, 4.1, .9, .65), (0, 4.15, 1.25, 1.1), (.6, 3.9, 1.05, 1.35))
    for z, y, up, back in blades:
        violet.horn([v(0, y - .3, z), v(0, y + up * .45, z + back * .25), v(0, y + up, z + back)], [.7, .8, 0], .16, X)
        glow.horn([v(0, y - .2, z + .3), v(0, y + up * .4, z + back * .35 + .32), v(0, y + up * .8, z + back * .95 + .2)], [.5, .5, 0], .08, X)
    if crown:
        for s in (-1, 1):
            for x, z, up, back, out in ((.42, -.7, 1.05, .45, .3), (.72, -.2, 1.3, .85, .55)):
                light.horn([v(x * s, 3.9, z), v((x + out * .3) * s, 4.1 + up * .5, z + back * .3), v((x + out) * s, 4.1 + up, z + back)], [.46, .52, 0], .2, v(.5 * s, .2, -1))
        hexagon(hit(core, v(0, 4.0, -9), Z), v(0, .35, -1), Y, violet, .42, -.3, .1)
        hexagon(hit(core, v(0, 4.0, -9), Z), v(0, .35, -1), Y, glow, .26, 0, .17)
    return parts


def build():
    parts = Parts()
    body, low, top = parts("Body", TEAL), parts("BodyLow", DEEP), parts("BodyTop", AQUA)
    fins, glow, belly = parts("Fins", VIOLET), parts("BodyGlow", GLOW, "Neon"), parts("Belly", ICE)

    # BODY: a broad chest that carries three necks, tapering to the tail.
    spine = [(-1.45, 2.5, .8, .6, .7), (-.95, 2.4, 1.5, 1.0, 1.15), (.0, 2.25, 1.72, 1.12, 1.2), (.95, 2.05, 1.5, 1.05, 1.0), (1.65, 1.9, 1.05, .82, .8), (2.1, 1.85, .5, .45, .45)]
    body.skin([[v(x * w, y + (up if o > 0 else dn) * o, z) for x, o in BARREL] for z, y, w, up, dn in spine])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    height = lambda z: float(np.interp(z, [s[0] for s in spine], [s[1] for s in spine]))
    def on(z, degrees, s=1):
        a = np.radians(degrees); out = v(np.sin(a) * s, np.cos(a), 0)
        return surface(trunk, v(0, height(z), z), out), out
    # Dark scales low on the flanks, hexagon tiles with glowing rims above them, a sail on the back.
    for z in (-.7, -.1, .5, 1.1):
        for s in (-1, 1):
            at, out = on(z, 112, s)
            scale(low, at, out, v(0, -.3, 1), 1.05, .8, .22, .3)
    for z, a, size in ((-.45, 74, .56), (.5, 78, .56), (.02, 44, .54), (.98, 48, .54), (1.4, 80, .42)):
        for s in (-1, 1):
            at, out = on(z, a, s)
            hexagon(at, out, Z, glow, size * 1.0, -.2, .1, .9)
            hexagon(at, out, Z, fins if a > 60 else top, size * .84, -.1, .22)
    for z, tall in ((.1, 1.15), (.65, 1.5), (1.2, 1.25), (1.65, .85)):
        at, _ = on(z, 0)
        fins.horn([at - v(0, .3, .2), at + v(0, tall * .4, .15), at + v(0, tall, tall * .7)], [.7, .85, 0], .2, X)
        glow.horn([at - v(0, .3, -.1), at + v(0, tall * .3, .5), at + v(0, tall * .72, tall * .8 + .15)], [.5, .5, 0], .1, X)
    # BELLY shields.
    for row, (y, wide, count) in enumerate(((1.35, .55, 2), (1.8, .9, 3), (2.25, .5, 2), (2.7, .9, 3))):
        for x in sorted(np.linspace(-wide, wide, count), key=lambda x: -abs(x)):
            at = hit(trunk, v(x, y + .15, -5), Z)
            if at is not None:
                scale(belly if row % 2 else top, at, v(x * .5, -.1, -1), v(x * .1, -1, 0), .95, 1.0, .24, .28 + .05 * row, blunt=.85, point=.5)

    # NECKS: pale throat plates, glowing scan lines, a violet ridge.
    def neck(path, thick):
        last = len(path) - 1
        stem = Mesh("", 0)
        ts = np.linspace(0, last, 9)
        size = lambda t: thick * (1.25 - .4 * t / last)
        tube(stem, [curve(path, t) for t in ts], [size(t) * (1.06 if k % 2 else .96) for k, t in enumerate(ts)], BARREL, up=Z)
        low.tris += stem.tris
        way = lambda t: unit(curve(path, min(t + .05, last)) - curve(path, max(t - .05, 0)))
        for t in np.linspace(.3, .86, 4) * last:
            c, a = curve(path, t), way(t)
            tube(glow, [c - a * .1, c, c + a * .1], [size(t) * 1.02, size(t) * 1.17, size(t) * 1.02], BARREL, up=Z)
        for t in np.linspace(.94, .2, 5) * last:
            c, a = curve(path, t), way(t)
            front = unit(-Z - a * np.dot(-Z, a))
            scale(belly, surface([stem], c, front), front, -a, .85, size(t) * 1.5, .2, .28, blunt=.85, point=.55)
        for t in np.linspace(.2, .85, 4) * last:
            c, a = curve(path, t), way(t)
            back = unit(Z - a * np.dot(Z, a)); at = surface([stem], c, back)
            fins.horn([at - back * .2 - a * .2, at + back * .45 - a * .05, at + back * .95 - a * .3], [.6, .56, 0], .16, unit(np.cross(a, back)))

    def put(source, at, size, yaw, roll, pitch, names, on_head):
        """Moves a finished head to its place, into the meshes of the same colour."""
        y, r, p = np.radians((yaw, roll, pitch))
        turn = np.array([[np.cos(y), 0, np.sin(y)], [0, 1, 0], [-np.sin(y), 0, np.cos(y)]]) @ np.array([[np.cos(r), -np.sin(r), 0], [np.sin(r), np.cos(r), 0], [0, 0, 1]]) @ np.array([[1, 0, 0], [0, np.cos(p), -np.sin(p)], [0, np.sin(p), np.cos(p)]])
        for m in source:
            name = names.get(m.name, m.name + ("" if on_head else "Side"))
            goal = next((g for g in parts if g.name == name), None) or parts(name, m.color, m.material, on_head=on_head)
            goal.tris += [(t - v(0, 3.1, 0)) @ turn.T * size + at for t in m.tris]

    neck([v(0, 2.5, -.5), v(0, 3.7, -1.0), v(0, 5.0, -.6), v(0, 6.1, -.85)], .8)
    put(skull(.0, True), v(0, 6.35, -1.35), 1.08, 0, 0, 0, {}, True)
    same = {"Head": "Body", "HeadLow": "BodyLow", "HeadTop": "BodyTop", "HeadFins": "Fins", "HeadGlow": "BodyGlow", "HeadPale": "Belly"}
    for s in (-1, 1):
        neck([v(.6 * s, 2.3, -.35), v(1.5 * s, 3.45, -.25), v(2.75 * s, 3.3, -.8), v(3.68 * s, 4.3, -.95)], .72)
    # One outer head shouts, the other tilts and watches.
    put(skull(.5, False), v(3.78, 4.65, -1.5), .96, -18, -8, 4, same, False)
    put(skull(.0, False), v(-3.78, 4.45, -1.5), .96, 18, 12, -6, same, False)

    # LEGS: stout, with a hexagon on each shoulder and big violet claws.
    def leg(name, x, z, high, wide):
        at = v(x, high, z)
        limb, dark = Mesh(name, TEAL, pivot=at), Mesh(name + "Low", VIOLET, pivot=at)
        tube(limb, [at + v(-.3, .45, 0), at + v(.12, -.15, 0), at + v(.26, -.75, .08), v(x + .28, .5, z)], [wide * .95, wide * 1.25, wide, wide * .92], up=-Z)
        fx, fz = x + .28, z - .08
        limb.loft([[v(fx + a * k, y, fz + b * k) for a, b in ((-.35, -.62), (.35, -.62), (.7, -.12), (.48, .54), (-.46, .54), (-.66, -.1))][::-1] for y, k in ((0, 1.05), (.32, 1.1), (.7, .74))])
        for a in (-34, 0, 34):
            d = v(np.sin(np.radians(a)), 0, -np.cos(np.radians(a))); p = v(fx, 0, fz) + d * .42
            dark.horn([p + Y * .26, p + d * .36 + Y * .27, p + d * .76 + Y * .04], [.4, .44, 0], .26, Y)
        for y in (-1.0, -.55):
            for a in (55, 100, 145, 190):
                out = v(np.sin(np.radians(a)), 0, -np.cos(np.radians(a)))
                spot = surface([limb], at + v(.24, y, .05), out)
                scale(limb, spot, out, -Y, .62, .62, .2, .26)
        side = v(1, .15, -.15)
        spot = surface([limb], at + v(.12, -.2, 0), side)
        hexagon(spot, side, Y, dark, .56, -.35, .14)
        front = surface([limb], at + v(.24, -.7, 0), v(.3, 0, -1))
        hexagon(front, v(.3, 0, -1), Y, dark, .36, -.3, .1)
        parts.pair(limb); parts.pair(dark)
    leg("LegFR", 1.12, -.75, 1.95, .58)
    leg("LegBR", 1.12, 1.15, 1.85, .62)

    # TAIL: striped, finned, curling up and breaking into pixels.
    pivot = v(0, 1.85, 1.55)
    line = [v(0, 1.95, 1.2), v(0, 1.6, 2.4), v(-.5, 1.4, 3.6), v(-1.7, 1.75, 4.5), v(-2.7, 2.9, 4.7), v(-2.9, 4.2, 4.4)]
    tail, tail_low, tail_glow = parts("Tail", TEAL, pivot=pivot), parts("TailLow", VIOLET, pivot=pivot), parts("TailGlow", GLOW, "Neon", pivot=pivot)
    ts = np.linspace(0, 5, 11); girth = lambda t: .95 - .1 * t
    tube(tail, [curve(line, t) for t in ts], [girth(t) * (1.05 if k % 2 else .96) for k, t in enumerate(ts)], BARREL, up=v(.3, .7, 1))
    stem = [Mesh("", 0)]; stem[0].tris = list(tail.tris)
    for t in (1.0, 1.8, 2.6, 3.4, 4.2):
        c, a = curve(line, t), unit(curve(line, t + .05) - curve(line, t - .05))
        tube(tail_glow, [c - a * .1, c, c + a * .1], [girth(t) * 1.03, girth(t) * 1.17, girth(t) * 1.03], BARREL, up=v(.3, .7, 1))
    for t in (.9, 1.5, 2.1, 2.7, 3.3, 3.9):
        c, a = curve(line, t), unit(curve(line, t + .05) - curve(line, t - .05))
        ref = v(.45, .8, .45) if t > 2.4 else Y
        up = unit(ref - a * np.dot(ref, a)); at = surface(stem, c, up)
        tail_low.horn([at - up * .2 - a * .1, at + up * .4 + a * .1, at + up * .95 + a * .55], [.66, .7, 0], .18, unit(np.cross(a, up)))
    def cube(mesh, c, size, turn):
        ca, sa = np.cos(turn), np.sin(turn)
        loop = lambda y, k: [c + v((x * ca - z * sa) * size * k, y * size, (x * sa + z * ca) * size * k) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        mesh.skin([loop(-1, .8), loop(-.7, 1), loop(.7, 1), loop(1, .8)])
    # Every pixel overlaps a corner of the one before, so nothing comes loose.
    for mesh, dx, dy, dz, size in ((tail, 0, .0, 0, .54), (tail_glow, .5, .5, -.2, .36), (tail_low, -.46, .52, .22, .44), (tail, .1, 1.02, .12, .42), (tail_glow, -.5, 1.24, -.12, .3), (tail_low, .62, 1.3, -.1, .33),
                                   (tail_glow, .12, 1.7, .1, .33), (tail, -.36, 1.98, -.08, .25), (tail_low, .5, 2.1, .2, .24), (tail_glow, .86, 1.72, .1, .2), (tail_glow, .16, 2.42, .0, .2), (tail, -.12, 2.72, .1, .15)):
        cube(mesh, line[-1] + v(dx, dy, dz), size, .35)
    # Three heads need room: the whole creature shrinks into the box.
    for m in parts:
        m.tris = [t * SCALE for t in m.tris]
        if m.pivot is not None:
            m.pivot = m.pivot * SCALE
    return drop(parts)
