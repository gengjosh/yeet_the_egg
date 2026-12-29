"""Ash Vulture: hunched in a burnt cloak, its bare neck still red hot.   python tools/models/pet_kit.py ash_vulture"""
import numpy as np

from pet_clover_fox import bib, curve
from pet_ember_gecko import copy, spot
from pet_kit import Parts, drop, eyes, feather, hit, radial, ring
from pet_magma_dragon import BARREL, scale, tube, unit
from pet_stormfeather_phoenix import plume
from sculpt import Mesh, v

NAME = "Ash Vulture"
GIANT = True
BLACK, COAL, SMOKE, ASH = (50, 44, 66), (84, 76, 104), (134, 126, 152), (188, 180, 196)
BONE, RUFF = (255, 236, 206), (232, 218, 214)
SKIN, SKIN_LOW, HOT, EMBER = (255, 92, 48), (206, 46, 52), (255, 206, 62), (255, 128, 28)
BEAK, BEAK_TIP, MOUTH = (255, 202, 72), (92, 58, 80), (120, 26, 48)
UP = v(0, 1, 0)


def build():
    parts = Parts()

    # BODY: a pear, leaning into its shoulders.
    body = parts("Body", COAL)
    body.loft([ring(1.3, .7, .7, .8, .75), ring(1.8, 1.35, 1.2, 1.35, .6), ring(2.6, 1.72, 1.45, 1.5, .4), ring(3.5, 1.66, 1.4, 1.36, .1), ring(4.2, 1.2, 1.1, 1.05, -.15), ring(4.55, .6, .6, .6, -.25)])
    trunk = copy(body)
    low, mid, top = parts("BodyLow", BLACK), parts("Feathers", COAL), parts("BodyTop", SMOKE)
    ember = parts("Embers", EMBER)
    for y, n, off, mesh, l, w in ((1.75, 9, 0, low, 1.15, .95), (2.35, 9, 14, mid, 1.2, .95), (2.95, 9, 0, low, 1.2, .95), (3.5, 8, 16, top, 1.15, .9)):
        for i in range(n):
            a = 62 + off * .5 + i * (236 - off) / (n - 1)
            feather(mesh, trunk, a, y, unit(radial(a) * .42 - UP), l * (1 + .12 * (-1) ** i), w, .26, .34, .1, .55)
            if mesh is low and i % 2 == 0: # the under tier smoulders
                feather(ember, trunk, a + 6, y - .12, unit(radial(a) * .36 - UP), l * 1.24, w * .7, .16, .26, .08, .5)
    belly = parts("Belly", RUFF)
    for t, hem, span, n, out in ((2.2, 1.55, 46, 4, .14), (2.8, 2.0, 54, 5, .2), (3.4, 2.6, 56, 5, .26)):
        bib(belly, trunk, v(0, 0, .2), t, hem, span, n, .3, out)

    # RUFF: a filthy fur collar in two tiers, open where the neck comes out.
    ruff, soot = parts("Ruff", RUFF), parts("RuffLow", ASH)
    for mesh, y, n, r, l, dy, w in ((soot, 3.8, 12, 1.0, 1.55, -.42, .95), (ruff, 4.1, 11, .74, 1.4, -.08, .88)):
        for i in range(n):
            a = (i + (.5 if mesh is ruff else 0)) * 360 / n
            d = radial(a); root = v(0, y, -.35) + d * r * .7
            long = l * (1 + .16 * (-1) ** i) * (.82 if abs((a + 180) % 360 - 180) < 40 else 1)
            mesh.horn([root, root + d * long * .5 + UP * (dy + .16) * long * .6, root + d * long + UP * (dy - .12) * long], [w * .8, w, 0], .36, UP + d * .3)

    # NECK: bare, ringed, glowing between the folds.
    head, fold = parts("Head", SKIN, on_head=True), parts("NeckFolds", SKIN_LOW, on_head=True)
    glow = parts("NeckGlow", HOT, "Neon", on_head=True)
    line = [(0, 3.7, -.2), (0, 4.35, -.85), (0, 4.85, -1.65), (0, 5.45, -2.05), (0, 6.2, -2.0)]
    tube(head, [curve(line, k) for k in np.linspace(0, 4, 9)], [.74, .74, .72, .7, .68, .66, .66, .7, .7], BARREL, up=v(0, 0, -1))
    for k, w in ((.95, .9), (1.75, .86), (2.55, .8)):
        a, b, c = (curve(line, k + d) for d in (-.17, 0, .15))
        tube(fold, [a, b, c], [w * .84, w * 1.06, w * .84], BARREL, up=v(0, 0, -1))
    for k in (1.35, 2.15):
        a, b, c = (curve(line, k + d) for d in (-.13, 0, .13))
        tube(glow, [a, b, c], [.76, .83, .76], BARREL, up=v(0, 0, -1))
    # HEAD: bald and bony, brows like a cliff.
    hz, hy = -2.3, 6.05
    head.loft([ring(hy - .85, .62, .55, .6, hz), ring(hy - .45, 1.16, .95, 1.0, hz), ring(hy + .15, 1.36, 1.02, 1.16, hz, lift=[.05, -.08, .08, 0, 0]), ring(hy + .75, 1.18, .86, 1.04, hz, lift=[-.05, .08, -.05, .05, 0]), ring(hy + 1.12, .6, .4, .6, hz)])
    skull = copy(head)
    eyes(parts, skull, (.78, hy + .22, -3.05), 27, 1.14, rim=HOT, iris=(142, 30, 170), light=(255, 120, 222), tilt=.02)
    brow = parts("Brows", BLACK, on_head=True)
    for s in (-1, 1):
        brow.horn([v(.1 * s, hy + .42, -3.35), v(.55 * s, hy + .82, -3.42), v(1.1 * s, hy + 1.0, -3.05), v(1.6 * s, hy + 1.0, -2.35), v(2.05 * s, hy + 1.25, -1.65)], [.3, .5, .52, .42, 0], .34, v(.35 * s, .7, -1))
        for a, y, l in ((78, hy - .1, .8), (104, hy + .1, 1.0), (92, hy - .42, .75)): # wrinkled cheeks
            out = radial(a * s); at = hit(skull, v(0, y, hz) + out * 6, -out)
            scale(fold, at, out, v(0, -.35, 1), l, .5, .2, .24)
    # A few singed feathers it is still proud of
    tuft, spark = brow, glow
    for x, z, h, lean, bend in ((0, -2.5, 1.0, .5, .05), (-.32, -2.2, .85, .9, -.5), (.34, -2.15, .95, .95, .55), (-.12, -1.8, .8, 1.35, -.2), (.2, -1.7, .7, 1.3, .4)):
        root = v(x, hy + .8, z); tip = root + v(bend, h * .8, lean)
        h_ = lambda k: root + (tip - root) * k + v(0, .3, -.12) * 4 * k * (1 - k) * .6
        tuft.horn([h_(0), h_(.4), h_(.8)], [.3, .42, .3], .22, v(1, 0, -.2))
        spark.horn([h_(.7), h_(.86), h_(1.08)], [.3, .34, 0], .18, v(1, 0, -.2))
    # BEAK: long, heavy, hooked over the chin.
    beak, hook, inside = parts("Beak", BEAK, on_head=True), parts("BeakTip", BEAK_TIP, on_head=True), parts("Mouth", MOUTH, on_head=True)
    arch = [(.5, 1.), (1., -.1), (.72, -.75), (-.72, -.75), (-1., -.1), (-.5, 1.)]
    tube(beak, [v(0, hy - .02, -2.90), v(0, hy + .02, -3.35), v(0, hy - .02, -3.90), v(0, hy - .16, -4.35)], [(.62, .5), (.6, .52), (.5, .46), (.42, .4)], arch)
    tube(hook, [v(0, hy - .08, -4.16), v(0, hy - .2, -4.60), v(0, hy - .62, -4.90), v(0, hy - 1.12, -4.80)], [(.45, .43), (.42, .4), (.28, .28), 0], arch)
    tube(inside, [v(0, hy - .42, -3.00), v(0, hy - .46, -3.60), v(0, hy - .54, -4.20)], [(.44, .16), (.36, .14), (.22, .1)], arch)
    tube(beak, [v(0, hy - .7, -2.90), v(0, hy - .72, -3.50), v(0, hy - .74, -4.00), v(0, hy - .68, -4.32)], [(.46, .22), (.4, .2), (.28, .15), 0], arch)
    for s in (-1, 1):
        n = unit(v(s, .5, -.1)); p = hit([beak], v(.2 * s, hy + .2, -3.60) + n * 3, -n)
        spot(hook, p, n, .12, .03, .1)

    # WINGS: a cloak held up at the wrists, every feather burnt along its edge.
    pivot = v(1.15, 3.7, .1)
    names = (("", COAL, "Stud"), ("Low", BLACK, "Stud"), ("Mid", SMOKE, "Stud"), ("Tip", EMBER, "Stud"), ("Glow", HOT, "Neon"))
    arm, dark, cover, singe, fire = (Mesh("WingR" + n, c, m, pivot=pivot) for n, c, m in names)
    bone = [(.7, 3.5, .1), (1.9, 4.9, .25), (3.1, 6.0, .4), (4.2, 6.1, .75), (5.0, 5.6, 1.2)]
    tube(arm, [curve(bone, k) for k in (0, .6, 1.2, 2, 3, 4)], [.62, .62, .54, .56, .42, .22], BARREL, up=v(0, 0, -1))
    F = v(0, 0, -1)
    tips = [(1.5, 1.35, .9), (2.35, .95, 1.0), (3.15, .75, 1.05), (4.0, .7, 1.05), (4.85, .95, 1.0), (5.65, 1.5, .95), (6.35, 2.35, .85), (6.85, 3.4, .8), (7.1, 4.5, .75), (7.05, 5.5, .65)]
    for i, (x, y, w) in enumerate(tips):
        k = .5 + 3.4 * i / (len(tips) - 1)
        root, tip = curve(bone, k), v(x, y + (.32 if i % 2 else -.1), .7 + .13 * i)
        z = v(0, 0, .13 if i % 2 else -.02)
        along = unit(tip - root); side = unit(np.cross(along, F)); long = np.linalg.norm(tip - root)
        P = lambda a, b=0., c=0.: root + along * long * a + side * b + v(0, 0, c) + z
        # Dark blade with a torn end, a wider burning one behind it
        for c, face in ((-.03, F), (.17, -F)):
            dark.horn([P(0, 0, c), P(.35, .04, c), P(.68, 0, c), P(.93, -.12 * w, c)], [.6 * w, 1.0 * w, .98 * w, 0], .2, face)
            dark.horn([P(.4, .16 * w, c), P(.66, .26 * w, c), P(.8, .36 * w, c)], [.4 * w, .48 * w, 0], .16, face)
        singe.horn([P(.3, 0, .07), P(.62, .02, .07), P(.84, -.04, .07), P(1.04, -.14 * w, .07)], [.8 * w, 1.26 * w, 1.0 * w, 0], .16, F)
        singe.horn([P(.5, .2 * w, .07), P(.74, .36 * w, .07), P(.93, .5 * w, .07)], [.5 * w, .56 * w, 0], .15, F)
        if i % 2 == 0: # a live coal creeping up the quill
            fire.horn([P(.46), P(.6, .07), P(.7, -.08), P(.86, -.08 * w)], [.05, .15, .13, 0], .56, F)
    for row, (n, l, mesh, w, zz, lo, hi) in enumerate(((9, 1.95, arm, 1.0, .2, .45, 3.8), (8, 1.2, cover, .86, .34, .55, 3.7))):
        for i in range(n):
            k = lo + (hi - lo) * i / (n - 1); root = curve(bone, k)
            j = min(k / 3.9 * (len(tips) - 1), len(tips) - 1.01); q = int(j)
            aim = v(*tips[q][:2], .7 + .13 * q) * (1 - j + q) + v(*tips[q + 1][:2], .83 + .13 * q) * (j - q)
            d = unit(aim - root); long = l * (1 + .13 * (-1) ** i)
            for s in (-1, 1): # front and back of the wing alike
                r0 = root + v(0, .12, s * zz * .7) - d * .1
                mesh.horn([r0, r0 + d * long * .55 + v(0, 0, s * .14), r0 + d * long + v(0, 0, s * .02)], [w * .72, w, 0], .24, F * -s)
    # A bone claw at the wrist
    singe.horn([curve(bone, 2.3), curve(bone, 2.3) + v(.1, .5, -.1), curve(bone, 2.3) + v(-.15, .98, -.35)], [.4, .36, 0], .26, F)
    for m in (arm, dark, cover, singe, fire):
        parts.pair(m)

    # TAIL: a short burnt fan.
    pivot = v(0, 2.0, 1.4)
    tail, edge = parts("Tail", BLACK, pivot=pivot), parts("TailTip", EMBER, pivot=pivot)
    for i, a in enumerate((-46, -23, 0, 23, 46)):
        d = v(np.sin(np.radians(a)), -.28 + .05 * (i % 2), np.cos(np.radians(a)))
        r0 = v(0, 2.15, 1.1) + v(d[0] * .4, .06 * (i % 2), 0); l = 2.7 - abs(a) * .012 + .2 * (i % 2)
        plume(tail, r0, r0 + d * l, .95, .24, UP)
        plume(edge, r0 - UP * .09 + d * .5, r0 - UP * .09 + d * (l + .35), 1.12, .14, UP, belly=.7)

    # FEET: ragged breeches, scaly shins, big talons.
    pivot = v(.82, 1.9, .35)
    shin, thigh = (Mesh("FootR" + n, c, pivot=pivot) for n, c in (("", SKIN), ("Mid", BLACK)))
    tube(thigh, [v(.72, 2.35, .35), v(.88, 1.75, .3), v(.92, 1.2, .3)], [.62, .7, .44], up=F)
    hold = copy(thigh)
    for a in range(0, 360, 60):
        d = radial(a); p = hit(hold, v(.88, 1.6, .3) + d * 4, -d)
        thigh.horn([p - d * .1 + UP * .1, p + d * .14 - UP * .4, p - d * .06 - UP * (.8 + .14 * (a % 120 > 0))], [.5, .62, 0], .24, d)
    tube(shin, [v(.9, 1.5, .3), v(.93, .75, .3), v(.95, .22, .15)], [.27, .25, .34], up=F)
    for a, l in ((-34, 1.0), (4, 1.15), (42, 1.0), (180, .65)):
        d = radial(a); at = v(.95, .2, .1)
        shin.horn([at + UP * .06, at + d * l * .55 + UP * .14, at + d * l + UP * .02], [.42, .44, .36], .34, UP)
        t = at + d * l
        thigh.horn([t - d * .14 + UP * .05, t + d * .2 + UP * .12, t + d * .62 - UP * .17], [.34, .32, 0], .3, UP)
    for m in (shin, thigh):
        parts.pair(m)
    return drop(parts)
