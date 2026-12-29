"""Ember Gecko: sticky toe pads, embers along its back, a candle for a tail.   python tools/models/pet_kit.py ember_gecko"""
import numpy as np

from pet_clover_fox import bib, curve
from pet_kit import Parts, drop, eyes, hit, radial, ring
from pet_magma_dragon import BARREL, scale, tube, unit
from sculpt import Mesh, v

NAME = "Ember Gecko"
SKIN, LIGHT, DEEP = (242, 58, 84), (255, 116, 92), (168, 24, 74)
CREAM, PEACH, MOUTH = (255, 232, 172), (255, 186, 112), (104, 18, 58)
PAD, FLAME, FLAME_LOW, HOT = (255, 176, 44), (255, 122, 24), (232, 58, 24), (255, 222, 70)
UP = v(0, 1, 0)
HEX = [(-1, -.15), (-.52, -.9), (.45, -.95), (1, -.05), (.5, .9), (-.48, .95)]


def copy(*meshes):
    """What `hit` should aim at, frozen before more is added."""
    out = Mesh("", 0)
    out.tris = [t for m in meshes for t in m.tris]
    return [out]


def spot(mesh, at, out, r, high=.08, sink=.16, flow=UP, stretch=1., inset=.76, dome=0.):
    """A bevelled patch lying on a surface."""
    out = unit(out)
    side = unit(np.cross(out, flow)) if abs(np.dot(unit(flow), out)) < .98 else unit(np.cross(out, v(1, 0, .2)))
    mesh.plate((at, side, np.cross(side, out), out), [(x * r, y * r * stretch) for x, y in HEX], -sink, high, inset, dome)


def flame(outer, inner, foot, high, wide, lean=(0, 0, 0), turn=20):
    """Tongues of fire that lick outward round a hot core."""
    foot, lean = v(*foot), v(*lean)
    for i, k in enumerate((1., .66, .84, .58, .76)):
        d = radial(turn + i * 72); side = radial(turn + i * 72 + 90)
        outer.horn([foot - UP * .25, foot + d * wide * .62 + UP * high * .2, foot + d * wide * .5 + side * wide * .16 + UP * high * .55 * k + lean * .3,
                    foot + d * wide * (.95 if i else .25) - side * wide * .1 + UP * high * k + lean], [wide * .8, wide * 1.05, wide * .7, 0], wide * .3, d)
    inner.horn([foot - UP * .1, foot + UP * high * .28, foot + UP * high * .6 + lean * .4, foot + UP * high * .92 + lean * 1.4], [wide * .9, wide * 1.35, wide * .85, 0], wide * .72, v(.5, .1, -1))


def build():
    parts = Parts()

    # BODY: low and long, chest up, hips down.
    body = parts("Body", SKIN)
    path = [(0, 1.9, -1.5), (0, 1.85, -.8), (0, 1.62, 0), (0, 1.5, .8), (0, 1.42, 1.6), (0, 1.35, 2.1)]
    tube(body, path, [(.8, .7), (1.16, .88), (1.3, .92), (1.34, .9), (1.06, .74), (.6, .5)], BARREL)
    trunk = copy(body)
    top, low = parts("BodyTop", LIGHT), parts("BodyLow", DEEP)
    ember, burnt = parts("Embers", HOT, "Neon"), low
    mid = lambda z: v(0, np.interp(z, [p[2] for p in path], [p[1] for p in path]), z)
    def on(z, degrees, s=1):
        out = v(np.sin(np.radians(degrees)) * s, np.cos(np.radians(degrees)), 0)
        return hit(trunk, mid(z) + out * 5, -out), out
    # Flanks: pointed scales, dark under light. A pale ridge down the middle.
    for s in (-1, 1):
        for z in (-.7, -.1, .5, 1.1):
            at, out = on(z, 108, s)
            scale(low, at, out, v(0, -.4, 1), 1., .8, .2, .26)
        for z in (-.95, -.35, .25, .85, 1.4):
            at, out = on(z, 72, s)
            scale(top, at, out, v(0, -.3, 1), .95, .76, .2, .26)
    for z in (-1.0, -.4, .2, .8, 1.4):
        at, out = on(z, 0)
        scale(top, at, out, v(0, 0, 1), .95, .86, .22, .22)
    # EMBERS: glowing spots in dark sockets, in two rows.
    for s in (-1, 1):
        for z, r in ((-.55, .27), (.15, .34), (.85, .3), (1.5, .22)):
            at, out = on(z, 38, s)
            spot(burnt, at, out, r * 1.5, .2, .2, v(0, 0, 1), 1.15)
            spot(ember, at, out, r, .29, .1, v(0, 0, 1), 1.15, dome=.05)

    # BELLY
    belly = parts("Belly", CREAM)
    for top_, hem, span, out in ((1.75, .98, 56, .14), (2.15, 1.42, 62, .22)):
        bib(belly, trunk, v(0, 0, -1.1), top_, hem, span, 3, .26, out)
    at, out = on(.2, 180)
    scale(belly, at, out, v(0, 0, 1), 1.6, 1.6, .16, .1)

    # HEAD: a broad wedge, wide at the jaw, with a smile that never ends.
    hz = -1.75
    head, jaw, mouth = parts("Head", SKIN, on_head=True), parts("Jaw", CREAM, on_head=True), parts("Mouth", MOUTH, on_head=True)
    grin = [-.02, .1, .4, .2, 0]
    lip = lambda y, k: ring(y, 1.86 * k, 1.72 * k, 1.2 * k, hz, lift=grin)
    jaw.loft([ring(2.06, .8, 1.0, .7, hz), ring(2.26, 1.46, 1.5, 1.0, hz, lift=[.02, -.02, .1, 0, 0]), lip(2.5, .97), lip(2.56, .8)])
    mouth.loft([lip(2.5, .93), lip(2.72, .93)])
    head.loft([lip(2.68, .84), lip(2.62, 1.03), ring(3.1, 1.94, 1.66, 1.34, hz, lift=[-.1, .06, .16, .06, -.04]),
               ring(3.72, 1.62, 1.18, 1.26, hz, lift=[-.02, .1, -.1, .12, -.08]), ring(4.2, 1.06, .62, .96, hz, lift=[.04, -.06, .06, -.06, .04]), ring(4.36, .5, .3, .5, hz)])
    skull = copy(head)
    eyes(parts, skull, (1.02, 3.42, -2.85), 31, 1.2, rim=PAD, iris=(20, 146, 150), light=(110, 240, 206), tilt=.08)
    # Nostrils, blush of light scales, dark freckles
    crown, dark = parts("Crown", LIGHT, on_head=True), parts("Marks", DEEP, on_head=True)
    for s in (-1, 1):
        n = unit(v(.2 * s, .45, -1)); p = hit(skull, v(.26 * s, 3.0, -2.4) + n * 4, -n)
        spot(dark, p, n, .1, .03)
        # Lids: heavy, tilted up, ending in little flames
        dark.horn([v(.42 * s, 4.06, -2.9), v(.95 * s, 4.32, -2.98), v(1.6 * s, 4.24, -2.5), v(2.16 * s, 4.5, -1.7)], [.3, .42, .4, 0], .24, v(.3 * s, .6, -1))
        for a, y, dy, l, w in ((98, 3.5, .3, 1.15, .62), (100, 3.0, -.1, 1.2, .7), (128, 3.75, -.2, 1.1, .74), (132, 3.15, -.5, 1.05, .74)):
            out = radial(a * s)
            scale(crown, hit(skull, v(0, y, hz) + out * 6, -out), out, v(.35 * s, dy, 1), l, w, .22, .42)
    for x, z, l, w in ((0, -2.35, .9, .7), (-.52, -1.85, .95, .66), (.52, -1.85, .95, .66), (0, -1.5, 1.2, .84)):
        at = hit(skull, v(x, 9, z), -UP)
        scale(crown, at, v(x * .4, 1, 0), v(x * .25, .1, 1), l, w, .22, .3)
    back = radial(180)
    for y, l in ((3.7, 1.0), (3.1, .9)):
        scale(dark, hit(skull, v(0, y, hz) + back * 6, -back), back, -UP, l, 1., .2, .3)
    # One ember on the brow, two on the crown
    glow = parts("HeadGlow", HOT, "Neon", on_head=True)
    for x, y, r in ((0, 3.78, .25),):
        n = unit(v(0, .7, -1)); p = hit(skull, v(x, y, -2.6) + n * 4, -n)
        spot(dark, p, n, r * 1.55, .12, stretch=1.2); spot(glow, p, n, r, .2, stretch=1.25, dome=.05)

    # LEGS: elbows out, every toe a round sticky pad.
    def leg(name, hip, knee, foot, turn):
        hip, knee, foot = v(*hip), v(*knee), v(*foot)
        limb, pad, glove, cuff = (Mesh(name + n, c, pivot=hip) for n, c in (("", SKIN), ("Tip", PAD), ("Low", DEEP), ("Mid", LIGHT)))
        tube(limb, [hip + (hip - knee) * .35, hip * .5 + knee * .5, knee, knee * .45 + foot * .55, foot + UP * .3], [.56, .62, .54, .42, .4], twist=.12)
        glove.loft([[foot + UP * y + radial(a) * r for a in (60, 0, -60, -120, -180, 120)] for y, r in ((.0, .5), (.24, .56), (.5, .4))])
        for a, l in ((-66, .92), (-22, 1.08), (22, 1.08), (66, .92)):
            d = radial(turn + a); tip = foot + d * l
            glove.horn([foot + UP * .16, foot + d * l * .6 + UP * .22, tip + UP * .12 + d * .1], [.36, .3, .26], .16, UP)
            side = unit(np.cross(d, UP))
            pad.plate((tip + d * .14, side, d, UP), [(x * .42, y * .42) for x, y in HEX], 0., .2, .7, .06)
        # Two pale scales over the shoulder and one at the elbow
        solid, down = copy(limb), unit(knee - hip)
        for p, out, flow, l, w in ((hip * .55 + knee * .45, UP + down * .2, down, .95, .84), (knee * .85 + foot * .15, down + UP * .1, foot - knee, .9, .72)):
            out = unit(out)
            glow = hit(solid, p + out * 4, -out)
            cuff.horn([glow - out * .14 - unit(flow) * .2, glow + out * .16 + unit(flow) * l * .35, glow + out * .28 + unit(flow) * l], [w * .8, w, 0], .2, out)
        for m in (limb, pad, glove, cuff):
            parts.pair(m)
    leg("LegFR", (.9, 1.6, -.75), (1.95, 1.62, -.75), (2.25, 0, -1.25), 24)
    leg("LegBR", (.9, 1.3, 1.15), (2.0, 1.5, 1.25), (2.35, 0, 1.75), 62)

    # TAIL: ringed, in an S, held up like a candle.
    pivot = v(0, 1.4, 1.75)
    tail, band, wick, core = (parts(n, c, m, pivot=pivot) for n, c, m in (("Tail", SKIN, "Stud"), ("TailLow", DEEP, "Stud"), ("TailTip", FLAME, "Stud"), ("TailGlow", HOT, "Neon")))
    line = [(0, 1.4, 1.5), (0, 1.12, 2.5), (-.1, .95, 3.5), (.2, 1.2, 4.5), (.95, 1.9, 5.0), (1.7, 2.8, 4.7), (1.75, 3.7, 4.1), (1.3, 4.5, 4.0)]
    t = np.linspace(0, 7, 15)
    wide = lambda k: float(np.interp(k, [0, 1, 2, 4, 7], [.72, .78, .72, .56, .36]))
    tube(tail, [curve(line, k) for k in t], [wide(k) for k in t], BARREL)
    for k in (1.2, 3.0, 4.6, 6.0):
        a, b, c = curve(line, k - .14), curve(line, k), curve(line, k + .24)
        tube(band, [a, b, c], [wide(k) * .9, wide(k) * 1.2, wide(k) * .92], BARREL)
        along = unit(c - a); out = unit(np.cross(v(1, 0, 0), along)); out = out if (out[1] - out[2] * (k > 3)) * 1 > -9 else -out
        for s in (1, -1):
            if k < 5:
                spot(core, curve(line, k + .55), out * s, .24, wide(k) + .05, .1, along, 1.2)
    end = curve(line, 7)
    flame(wick, core, end, 2.5, .95, (-.25, 0, .25))
    band.loft([[end + UP * y + radial(a) * r for a in (150, 90, 30, -30, -90, -150)] for y, r in ((-.4, .4), (-.05, .62), (.16, .44))])
    return drop(parts)
