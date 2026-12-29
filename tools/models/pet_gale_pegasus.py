"""Gale Pegasus: a winged horse whose mane and tail are a strong wind.   python tools/models/pet_kit.py gale_pegasus"""
import numpy as np

from pet_breeze_finch import whorl
from pet_clover_fox import unit
from pet_cosmic_stag import fit, lock
from pet_kit import Parts, eyes, feather, radial, ring
from pet_magma_dragon import BARREL, surface, tube
from sculpt import Mesh, v

NAME = "Gale Pegasus"
GIANT = True
COAT, SHADE, NAVY = (116, 170, 255), (62, 112, 232), (36, 58, 164)
WHITE, PALE, AQUA = (252, 254, 255), (150, 204, 255), (70, 226, 232)
GOLD = (255, 196, 52)
X, Y, Z = v(1, 0, 0), v(0, 1, 0), v(0, 0, 1)
# The head is sculpted round the origin at the chick's size, then grown and moved.
NECK, HEAD_AT, HEAD_SIZE = v(0, 2.3, 0), v(0, 5.05, -2.35), 1.36


def stream(mesh, root, way, out, length, width, wave=.3, thick=.24, lift=.3, face=None):
    """A lock of wind: a long blade that swells, dips and lifts again."""
    way, out = unit(way), unit(out)
    root = np.asarray(root, float)
    pts = [root + way * length * k + out * (lift * length * k * k + wave * np.sin(k * 2 * np.pi)) for k in (0, .2, .42, .64, .84, 1)]
    mesh.horn(pts, [width * .62, width * .95, width, width * .8, width * .45, 0], thick, out if face is None else face)


def build():
    parts = Parts()

    # BODY: a deep chest, a short back and round haunches.
    body = parts("Body", COAT)
    spine = [(-1.95, 3.3, .5, .5, .6), (-1.45, 3.2, 1.16, 1.0, 1.15), (-.6, 3.1, 1.36, 1.0, 1.15), (.35, 3.1, 1.24, .95, .95), (1.2, 3.2, 1.44, 1.1, 1.05), (1.85, 3.25, 1.16, .92, .9), (2.3, 3.3, .5, .45, .5)]
    body.skin([[v(x * w, y + (up if o > 0 else dn) * o, z) for x, o in BARREL] for z, y, w, up, dn in spine])
    trunk = [Mesh("", 0)]
    trunk[0].tris = list(body.tris)
    # NECK: thick at the chest, arched, slim under the jaw.
    arch = [(2.9, -1.05, 1.0, 1.25), (3.7, -1.5, .92, 1.12), (4.5, -1.95, .8, .95), (5.3, -2.2, .74, .84), (5.8, -2.25, .6, .7)]
    body.skin([[v(np.cos(a) * w, y, z - np.sin(a) * d) for a in np.arange(8) * np.pi / 4 + .39] for y, z, w, d in arch])
    nape = [Mesh("", 0)]
    nape[0].tris = list(body.tris)
    along = lambda y: v(0, y, np.interp(y, [a[0] for a in arch], [a[1] for a in arch]))

    low, belly = parts("BodyLow", NAVY), parts("Belly", WHITE)
    white = belly
    for s in (-1, 1):
        for z, a, l in ((-.7, 124, 1.0), (0, 128, 1.05), (.7, 124, 1.05), (1.35, 116, .95)):
            r = np.radians(a)
            lock(low, trunk, v(0, 3.1, z - .3), v(np.sin(r) * s, np.cos(r), 0), v(0, -.25, 1), l, .78, .18, .2)
        for z, a, l in ((1.3, 76, 1.05), (.85, 48, 1.0), (1.55, 44, .9)):
            r = np.radians(a)
            lock(body, trunk, v(0, 3.15, z), v(np.sin(r) * s, np.cos(r), 0), v(0, -.25, 1), l, .85, .2, .22)
    # A white chest, blown to points.
    for y, angles, l in ((3.0, (-34, 0, 34), .95), (3.55, (-52, -18, 18, 52), 1.0), (4.1, (-40, 0, 40), 1.0), (4.6, (-24, 24), .85)):
        for a in angles:
            lock(belly, nape, along(y), radial(a), v(.1 * np.sign(a), -1, .12), l, .8, .2, .2, .9)
    # A swirl on each haunch: the mark of the gale.
    for s in (-1, 1):
        at = surface(trunk, v(0, 3.25, 1.35), v(s, .05, 0))
        whorl(white, at + v(-.02 * s, -.55, -.35), v(0, 0, 1), Y, .62, -1.8, 1.7, .2, .14, steps=13)

    # MANE: three layers of wind from the crest of the neck, the ends rolling up.
    mid, deep = parts("Mane", AQUA), low
    for y, l, w in ((3.7, 2.1, .95), (4.35, 2.5, 1.), (5.0, 2.7, 1.), (5.6, 2.6, .95)):
        for s in (-1, 1):
            stream(deep, along(y) + v(.42 * s, 0, .55), v(.34 * s, .05, 1), v(.75 * s, .5, .2), l, w, .2, .24, .12)
    for y, l, w in ((4.0, 2.3, .85), (4.7, 2.8, .92), (5.4, 3.1, .92)):
        for s in (-1, 1):
            stream(mid, along(y) + v(.3 * s, .05, .62), v(.2 * s, .25, 1), v(.5 * s, .9, .1), l, w, .24, .26, .16)
    for y, l, w in ((3.9, 2.0, .8), (4.6, 2.6, .9), (5.3, 3.1, .95), (5.95, 3.3, .95)):
        stream(white, along(min(y, 5.8)) + v(0, y - min(y, 5.8), .6), v(0, .42, 1), Y, l, w, .26, .3, .16, face=v(1, .35, 0))
    whorl(white, along(4.5) + v(0, 0, .55), Z, Y, .62, -1.75, 1.5, .3, .24, lead=(0, .3, 1.7), start=1.1)

    # LEGS: strong, with white feathering over golden hooves and a small wing at each heel.
    def leg(name, path, sizes, z):
        at = path[0] - Y * .2
        limb, cuff, hoof = Mesh(name, COAT, pivot=at), Mesh(name + "Mid", WHITE, pivot=at), Mesh(name + "Low", GOLD, pivot=at)
        tube(limb, path, sizes, up=v(0, 0, -1))
        foot = v(path[-1][0], 0, z)
        ringed = lambda y, w, n=8: [foot + v(np.cos(a) * w, y, -np.sin(a) * w * 1.1 - .04) for a in np.arange(n) * 2 * np.pi / n + .39]
        hoof.loft([ringed(0, .62), ringed(.22, .6), ringed(.62, .44)])
        for i, a in enumerate(np.arange(7) * 360 / 7):
            d = radial(a)
            root = foot + Y * 1.15 + d * .26
            cuff.horn([root, root + d * .3 - Y * .42, root + d * (.3 + .06 * (i % 2)) - Y * (.78 + .1 * (i % 2))], [.36, .52, 0], .22, d + Y * .2)
        for k, l in ((0, 1.1), (1, .85)):
            root = foot + v(.16, 1.2 - k * .24, .2)
            cuff.horn([root, root + v(.2, .1, l * .5), root + v(.24, .45 - k * .1, l)], [.26, .4, 0], .16, v(1, 0, -.2))
        for m in (limb, cuff, hoof):
            parts.pair(m)
    leg("LegFR", [v(.55, 3.3, -1.2), v(.8, 2.65, -1.25), v(.84, 1.85, -1.2), v(.84, 1.3, -1.25), v(.84, .45, -1.2)], [(.5, .62), (.58, .7), (.42, .46), (.36, .4), (.32, .32)], -1.25)
    leg("LegBR", [v(.55, 3.4, 1.35), v(.9, 2.75, 1.3), v(.94, 1.95, 1.5), v(.92, 1.4, 1.85), v(.92, .45, 1.7)], [(.55, .7), (.7, .95), (.48, .58), (.36, .42), (.32, .32)], 1.65)

    # WINGS: half open and lifted, drawn in their own plane: u outward, w up, d towards the front.
    pivot = v(.95, 3.85, -.5)
    yaw = np.radians(30)
    U, N = v(np.cos(yaw), 0, np.sin(yaw)), v(np.sin(yaw), 0, -np.cos(yaw))
    P = lambda u, w, d=0.: pivot + U * u + Y * w + N * (d - .05 * max(u, 0) ** 2)
    wing, second, tip = (Mesh("WingR" + n, c, pivot=pivot) for n, c in (("", SHADE), ("Mid", PALE), ("Tip", WHITE)))
    bone = [(-.4, -.35), (.45, .35), (1.35, 1.35), (2.25, 1.95), (3.2, 1.8)]
    def along_bone(k):
        k = np.clip(k, 0, 1) * (len(bone) - 1); i = min(int(k), len(bone) - 2)
        return np.array(bone[i]) + (np.array(bone[i + 1]) - bone[i]) * (k - i)
    tube(wing, [P(*b) for b in bone], [(.42, .5), (.46, .56), (.46, .52), (.42, .46), (.2, .2)], up=N)
    ends = [(5.7, 3.7), (6.1, 2.6), (5.9, 1.45), (5.2, .45), (4.3, -.35), (3.3, -.9), (2.2, -1.2), (1.2, -1.2)]
    def fan(mesh, reach, d, width, thick, count, shift=0.):
        for i in range(count):
            j = shift + i * (len(ends) - 1 - shift) / (count - 1); a = min(int(j), len(ends) - 2)
            end = np.array(ends[a]) + (np.array(ends[a + 1]) - ends[a]) * (j - a)
            start = along_bone(1 - .82 * j / (len(ends) - 1))
            end = start + (end - start) * reach
            flat = unit((-(end - start)[1], (end - start)[0])); long = np.hypot(*(end - start))
            up = U * flat[0] + Y * flat[1]
            deep = d + (.05 if i % 2 else -.05)
            r, t = P(*start, deep * .5), P(*end, deep)
            at = lambda k: r + (t - r) * k + up * long * .13 * 4 * k * (1 - k)  # arched, so the tips droop
            mesh.horn([at(0), at(.36), at(.74), at(.92), at(1)], [width * .5, width * .85, width, width * .62, 0], thick, N)
    fan(tip, 1., 0., 1.0, .18, 8)
    for s in (1, -1):
        fan(second, .76, .2 * s, .9, .18, 7, .3)
        fan(wing, .5, .38 * s, .8, .18, 7, .3)
    # The wind rolls off the leading edge.
    whorl(tip, P(1.5, 1.45), U, Y, .62, -.5, 1.55, .34, .26, lead=U * .75 + Y * .85, start=1.1)
    for m in (wing, second, tip):
        parts.pair(m)

    # TAIL: the gale itself, long locks that roll up at the end.
    pivot = v(0, 3.6, 2.1)
    tail, tailmid, taillow = parts("Tail", WHITE, pivot=pivot), parts("TailMid", AQUA, pivot=pivot), parts("TailLow", NAVY, pivot=pivot)
    root = v(0, 3.5, 1.95)
    for x, y, l, w, mesh in ((-.62, -.55, 3.2, 1.05, taillow), (.62, -.55, 3.2, 1.05, taillow), (0, -.8, 3.0, 1.1, taillow), (-.42, -.1, 3.6, .95, tailmid), (.42, -.1, 3.6, .95, tailmid), (-.2, .28, 3.6, .9, tail), (.2, .3, 3.9, .95, tail)):
        way = unit(v(x, y, 1))
        stream(mesh, root + way * .1, way, v(x * .8, 1, 0), l, w, .34, .32, .14, face=v(x * 1.6 + .01, .9, -.2))
    whorl(tail, root, Z, Y, .85, -1.75, 1.6, .42, .34, lead=v(0, .55, 2.3), start=1.1)
    for s in (-1, 1):
        whorl(tailmid, root, v(.5 * s, 0, 1), Y, .62, -1.75, 1.5, .34, .28, lead=v(.95 * s, -.35, 2.1), start=1.1)

    # HEAD: a long horse's face with a white blaze.
    head = parts("Head", COAT, on_head=True)
    head.loft([ring(2.1, .66, .8, .6), ring(2.45, 1.16, 1.12, .95, lift=[-.05, -.1, .12, -.04, -.1]), ring(3.0, 1.42, 1.22, 1.15, lift=[.02, -.12, .1, -.12, .1]),
               ring(3.6, 1.3, 1.14, 1.1, lift=[.06, .1, -.1, .12, -.1]), ring(4.1, .86, .74, .8), ring(4.3, .46, .36, .46)])
    skull = [Mesh("", 0)]
    skull[0].tris = list(head.tris)
    eyes(parts, skull, (.86, 3.2, -1.0), 36, 1.06, rim=WHITE, iris=(214, 92, 14), light=(255, 206, 60))
    muzzle, blaze = parts("HeadLow", NAVY, on_head=True), parts("Blaze", WHITE, on_head=True)
    snout = lambda z, w, t, m, b: [v(-w * .55, t, z), v(-w, m, z), v(-w * .62, b, z), v(w * .62, b, z), v(w, m, z), v(w * .55, t, z)]
    head.skin([snout(-.7, .8, 3.3, 2.6, 2.05), snout(-1.45, .62, 3.0, 2.5, 1.95), snout(-1.9, .56, 2.72, 2.35, 1.86)])
    blaze.skin([snout(-1.8, .5, 2.74, 2.3, 1.86), snout(-2.05, .7, 2.74, 2.26, 1.74), snout(-2.5, .66, 2.6, 2.2, 1.76), snout(-2.72, .4, 2.44, 2.16, 1.9)])
    blaze.horn([v(0, 4.05, -.72), v(0, 3.6, -1.16), v(0, 3.1, -1.48), v(0, 2.72, -2.1)], [.1, .52, .42, .5], .2, v(0, .7, -1))
    for s in (-1, 1):  # nostrils, a line for the mouth, brave brows
        muzzle.horn([v(.2 * s, 2.5, -2.62), v(.36 * s, 2.44, -2.6), v(.46 * s, 2.24, -2.56)], [.1, .2, .06], .16, v(.3 * s, .3, -1))
        muzzle.horn([v(.14 * s, 2.0, -2.72), v(.46 * s, 1.98, -2.58), v(.72 * s, 2.12, -2.2)], [.05, .09, .03], .12, v(.4 * s, 0, -1))
        muzzle.horn([v(.3 * s, 3.66, -1.12), v(.78 * s, 3.96, -1.1), v(1.3 * s, 3.94, -.72), v(1.6 * s, 4.1, -.3)], [.16, .27, .2, 0], .18, v(.5 * s, .2, -1))
        for a, y, dy, l, w, m in ((84, 2.7, -.2, 1.1, .7, muzzle), (74, 2.35, -.4, 1.0, .6, muzzle), (118, 2.8, -.5, 1.2, .8, head)):
            feather(m, skull, a * s, y, radial((a + 58) * s) + v(0, dy, 0), l, w, .22, .3, blunt=.8)
    # FORELOCK: swept over one side, with a curl; more wind from between the ears.
    fringe, fringe_mid, fringe_low = blaze, parts("Forelock", AQUA, on_head=True), muzzle
    fringe.horn([v(0, 4.1, -.45), v(.2, 4.6, -.5), v(.62, 5.0, -.1), v(.85, 5.6, .35)], [.5, .62, .5, 0], .26, v(.2, .4, -1))
    fringe.horn([v(0, 4.15, -.2), v(-.35, 4.32, -.8), v(-.85, 3.98, -1.14), v(-1.3, 3.7, -.95), v(-1.75, 3.85, -.6)], [.5, .62, .56, .36, 0], .24, v(-.2, .5, -1))
    fringe_mid.horn([v(.1, 4.2, -.1), v(.1, 4.45, -.66), v(-.2, 4.1, -1.08), v(-.5, 3.72, -1.24)], [.4, .56, .46, 0], .22, v(0, .5, -1))
    for s in (-1, 1):
        stream(fringe_low, v(.35 * s, 3.9, .5), v(.35 * s, -.1, 1), v(.7 * s, .6, 0), 2.0, .8, .16, .22, .12)
        stream(fringe_mid, v(.22 * s, 4.1, .3), v(.2 * s, .22, 1), v(.4 * s, 1, 0), 2.2, .75, .18, .24, .12)
    stream(fringe, v(0, 4.15, .1), v(0, .42, 1), Y, 2.4, .8, .2, .28, .12, face=v(1, .4, 0))
    # EARS: upright, alert.
    base, end = v(.78, 3.95, .1), v(1.32, 5.25, .2)
    ear = Mesh("EarR", COAT, on_head=True, pivot=base)
    way = end - base
    ear.horn([base - way * .12, base + way * .32 + X * .1, base + way * .66 + X * .08, end], [.5, .72, .56, 0], .26, v(.35, 0, -1))
    parts.pair(ear)
    # A golden halter: brow gem and nose band.
    gold = parts("Halter", GOLD, on_head=True)
    band = lambda z, k: [v(x * k, y, z) for x, y in ((-.38, 3.0), (-.68, 2.46), (-.42, 1.88), (.42, 1.88), (.68, 2.46), (.38, 3.0))]
    gold.skin([band(-1.62, .94), band(-1.6, 1.12), band(-1.82, 1.08), band(-1.8, .9)])

    inside = next(m for m in parts if m.name == "Blaze")
    rim = next(m for m in parts if m.name == "EyeRim")
    inside.tris += rim.tris
    parts.remove(rim)
    return fit(parts, NECK, HEAD_AT, HEAD_SIZE)
