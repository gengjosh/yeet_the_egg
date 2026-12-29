"""Low-poly sculpting: faceted building blocks, stud texture maps and a small renderer.

Models are lists of flat triangles, so there is no smoothing to switch off.
Axes match Roblox: +X right, +Y up, the creature faces -Z. Units are studs.
"""
import struct
import zlib

import numpy as np

STUD = 0.5  # studs from one bump to the next, the same on every creature, pad and prop
CELLS = 4  # bumps per texture tile, so one tile covers STUD * CELLS = 2 studs
BUMP = .042  # how hard the normal map tilts, shared by the map and the renderer


def v(*a):
    return np.array(a, float)


class Mesh:
    def __init__(self, name, color, material="Stud", on_head=False, pivot=None):
        self.name, self.color, self.material = name, color, material
        self.on_head, self.pivot = on_head, pivot
        self.tris = []

    def tri(self, a, b, c):
        if np.linalg.norm(np.cross(b - a, c - a)) > 1e-7:
            self.tris.append(np.array([a, b, c], float))

    def solid(self, faces):
        """Adds a closed convex-ish shape, turning every face away from its middle."""
        middle = np.mean([p for f in faces for p in f], axis=0)
        for f in faces:
            for i in range(1, len(f) - 1):
                a, b, c = f[0], f[i], f[i + 1]
                if np.dot(np.cross(b - a, c - a), (a + b + c) / 3 - middle) < 0:
                    b, c = c, b
                self.tri(a, b, c)

    def loft(self, rings, cap=(True, True)):
        """Joins rings (each counter-clockwise seen from above, lowest first)."""
        n = len(rings[0])
        for low, high in zip(rings, rings[1:]):
            for i in range(n):
                j = (i + 1) % n
                a, b, c, d = low[i], low[j], high[j], high[i]
                # Fold each quad along its outward diagonal for crisp planes.
                if np.linalg.norm(a - c) <= np.linalg.norm(b - d):
                    self.tri(a, b, c); self.tri(a, c, d)
                else:
                    self.tri(a, b, d); self.tri(b, c, d)
        for ring, up in ((rings[0], False), (rings[-1], True)):
            if cap[1 if up else 0]:
                m = np.mean(ring, axis=0)
                for i in range(n):
                    a, b = ring[i], ring[(i + 1) % n]
                    self.tri(m, a, b) if up else self.tri(m, b, a)

    def blade(self, root, tip, width, thick, face, belly=0.42, bend=0.0, keel=1.0):
        """A pointed feather: thick wedge root, widest at `belly`, ridge down the middle."""
        root, tip, face = map(np.asarray, (root, tip, face))
        along = tip - root
        side = np.cross(along, face); side = side / np.linalg.norm(side)
        out = np.cross(side, along); out = out / np.linalg.norm(out)
        if np.dot(out, face) < 0:
            out = -out
        mid = root + along * belly + out * bend
        a, b = root - side * width * .3, root + side * width * .3
        c, d = mid - side * width * .5, mid + side * width * .5
        rf, rb = root + out * thick * .6, root - out * thick * .5
        mf, mb = mid + out * thick * keel, mid - out * thick * .5
        for l, r, front, back in ((a, b, rf, rb),):
            self.solid([[l, front, mf, c], [front, r, d, mf], [c, mf, tip], [mf, d, tip],
                        [l, c, mb, back], [back, mb, d, r], [c, tip, mb], [mb, tip, d],
                        [l, back, r, front]])

    def skin(self, rings):
        """A closed tube through rings of equal length; a ring may shrink to a point."""
        # One winding for the whole tube, then flipped as a piece if it came out inside out.
        n, tris = len(rings[0]), []
        for low, high in zip(rings, rings[1:]):
            for i in range(n):
                j = (i + 1) % n
                tris += [(low[i], low[j], high[j]), (low[i], high[j], high[i])]
        first, last = np.mean(rings[0], axis=0), np.mean(rings[-1], axis=0)
        for i in range(n):
            j = (i + 1) % n
            tris += [(first, rings[0][j], rings[0][i]), (last, rings[-1][i], rings[-1][j])]
        inside_out = sum(np.dot(a - first, np.cross(b - first, c - first)) for a, b, c in tris) < 0
        for a, b, c in tris:
            self.tri(a, c, b) if inside_out else self.tri(a, b, c)

    def horn(self, path, widths, thick, face):
        """A curved blade: ridge in front, keel behind, chunky root, sharp end."""
        path, rings = [np.asarray(p, float) for p in path], []
        for k, (p, w) in enumerate(zip(path, widths)):
            along = path[min(k + 1, len(path) - 1)] - path[max(k - 1, 0)]
            side = np.cross(along, face); side = side / np.linalg.norm(side)
            out = np.cross(side, along); out = out / np.linalg.norm(out)
            out = out if np.dot(out, face) > 0 else -out
            t = thick * w / max(widths)
            rings.append([p - side * w / 2, p + out * t, p + side * w / 2, p - out * t * .6])
        self.skin(rings)

    def plate(self, frame, outline, low, high, inset=.92, dome=0.):
        """A bevelled slab in a frame (origin, x, y, normal), its top raised to a low point."""
        o, X, Y, N = frame
        at = lambda x, y, z: o + X * x + Y * y + N * z
        cx, cy = np.mean(outline, axis=0)
        top = [(cx + (x - cx) * inset, cy + (y - cy) * inset) for x, y in outline]
        base, lid = [at(x, y, low) for x, y in outline], [at(x, y, high) for x, y in top]
        peak, n = at(cx, cy, high + dome), len(outline)
        faces = [[base[i], base[(i + 1) % n], lid[(i + 1) % n], lid[i]] for i in range(n)]
        faces += [[lid[i], lid[(i + 1) % n], peak] for i in range(n)]
        faces += [[base[i], base[(i + 1) % n], at(cx, cy, low)] for i in range(n)]
        self.solid(faces)

    def mirrored(self, name):
        m = Mesh(name, self.color, self.material, self.on_head,
                 None if self.pivot is None else self.pivot * v(-1, 1, 1))
        m.tris = [t[[0, 2, 1]] * v(-1, 1, 1) for t in self.tris]
        return m


def project(meshes, x, y):
    """Nearest surface point looking at the creature from the front."""
    best = None
    for m in meshes:
        for a, b, c in m.tris:
            d = (b[0]-a[0])*(c[1]-a[1]) - (c[0]-a[0])*(b[1]-a[1])
            if abs(d) < 1e-9:
                continue
            s = ((x-a[0])*(c[1]-a[1]) - (c[0]-a[0])*(y-a[1])) / d
            t = ((b[0]-a[0])*(y-a[1]) - (x-a[0])*(b[1]-a[1])) / d
            if s >= -1e-6 and t >= -1e-6 and s + t <= 1 + 1e-6:
                z = a[2] + s*(b[2]-a[2]) + t*(c[2]-a[2])
                if best is None or z < best:
                    best = z
    return best


def hit(meshes, origin, way):
    """First surface point along a ray, or None."""
    t = np.concatenate([np.array(m.tris) for m in meshes])
    e1, e2 = t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]
    h = np.cross(way, e2); d = (e1 * h).sum(1)
    d = np.where(np.abs(d) < 1e-9, np.inf, d)
    s = origin - t[:, 0]; a = (s * h).sum(1) / d
    q = np.cross(s, e1); b = (q @ way) / d; far = (e2 * q).sum(1) / d
    ok = (a >= -1e-6) & (b >= -1e-6) & (a + b <= 1 + 1e-6) & (far > 1e-6)
    return origin + way * far[ok].min() if ok.any() else None


# STUDS ------------------------------------------------------------------------
def stud_height(u, w):
    """0..1 bump in a cell: a low rounded brick, wider than tall, with soft shoulders."""
    x, y = np.abs(u % 1 - .5) - .2, np.abs(w % 1 - .5) - .1
    d = np.hypot(np.maximum(x, 0), np.maximum(y, 0)) + np.minimum(np.maximum(x, y), 0)
    t = np.clip((.17 - d) / .15, 0, 1)
    return t * t * (3 - 2 * t)


def stud_shade(u, w):
    """Colour map: bright top, a soft shadow tucked under the lower edge."""
    return np.clip(.91 + .09 * stud_height(u, w) - .13 * np.clip(stud_slope(u, w)[1] / 10, 0, 1), 0, 1)


def stud_slope(u, w, e=.02):
    return ((stud_height(u + e, w) - stud_height(u - e, w)) / (2 * e),
            (stud_height(u, w + e) - stud_height(u, w - e)) / (2 * e))


def png(path, rgb):
    rgb = np.clip(rgb * 255 + .5, 0, 255).astype(np.uint8)
    h, w, _ = rgb.shape
    raw = b"".join(b"\0" + rgb[y].tobytes() for y in range(h))
    chunk = lambda k, d: struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d))
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                           + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def stud_maps(folder, size=1024, cells=CELLS):
    """Tiling colour and normal maps. One tile covers cells * STUD studs."""
    g = (np.arange(size) + .5) / size * cells
    u, w = np.meshgrid(g, g)
    w = -w  # images run downwards, the pattern runs up
    gx, gy = stud_slope(u, w)
    shade = stud_shade(u, w)
    png(f"{folder}/stud_color.png", np.repeat(shade[..., None], 3, 2))
    n = np.dstack([-gx * BUMP, -gy * BUMP, np.ones_like(gx)])  # green up, as Roblox expects
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    png(f"{folder}/stud_normal.png", n * .5 + .5)


# RENDER -----------------------------------------------------------------------
def look(eye, at):
    f = at - eye; f = f / np.linalg.norm(f)
    r = np.cross(f, v(0, 1, 0)); r = r / np.linalg.norm(r)
    return np.stack([r, np.cross(r, f), f])


def clip_near(tris, near=.2):
    """Cuts camera-space triangles at the near plane, so big scenes can surround the camera."""
    out, ids = [], []
    for i, t in enumerate(tris):
        if (t[:, 2] > near).all():
            out.append(t); ids.append(i)
        elif (t[:, 2] > near).any():
            poly = []
            for a, b in zip(t, np.roll(t, -1, 0)):
                if a[2] > near:
                    poly.append(a)
                if (a[2] > near) != (b[2] > near):
                    poly.append(a + (b - a) * (near - a[2]) / (b[2] - a[2]))
            for k in range(1, len(poly) - 1):
                out.append(np.array([poly[0], poly[k], poly[k + 1]])); ids.append(i)
    return np.array(out), np.array(ids)


def raster(tris, basis, origin, size, focal=None, half=None):
    """Depth and triangle index per pixel. Perspective with focal, else orthographic."""
    p = (tris.reshape(-1, 3) - origin) @ basis.T
    ids = np.arange(len(tris))
    if focal:
        p, ids = clip_near(p.reshape(-1, 3, 3))
        p = p.reshape(-1, 3)
    if focal:
        xy, inv = p[:, :2] / p[:, 2:3] * focal, 1 / p[:, 2]
    else:
        xy, inv = p[:, :2] / half, -p[:, 2]
    s = np.stack([(xy[:, 0] * .5 + .5) * size, (.5 - xy[:, 1] * .5) * size], 1).reshape(-1, 3, 2)
    inv = inv.reshape(-1, 3)
    depth, index = np.full((size, size), -np.inf), np.full((size, size), -1)
    for i, q, d in zip(ids, s, inv):
        x0, y0 = np.maximum(np.floor(q.min(0)).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(q.max(0)).astype(int) + 1, size)
        if x0 >= x1 or y0 >= y1:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5)
        (ax, ay), (bx, by), (cx, cy) = q
        area = (bx-ax)*(cy-ay) - (cx-ax)*(by-ay)
        if abs(area) < 1e-9:
            continue
        b = ((gx-ax)*(cy-ay) - (cx-ax)*(gy-ay)) / area
        c = ((bx-ax)*(gy-ay) - (gx-ax)*(by-ay)) / area
        a = 1 - b - c
        z = a*d[0] + b*d[1] + c*d[2]
        view = (slice(y0, y1), slice(x0, x1))
        hit = (a >= 0) & (b >= 0) & (c >= 0) & (z > depth[view])
        depth[view][hit] = z[hit]
        index[view][hit] = i
    return depth, index


def figure(x, z, y=0., height=5.):
    """A blocky stand-in player, to judge size by. Never export it."""
    m, k = Mesh("Figure", (70, 110, 220), "Plain"), height / 5
    for cx, cy, sx, sy, sz in ((0, 1, 2, 2, 1), (0, 3, 2, 2, 1), (-1.5, 3, 1, 2, 1), (1.5, 3, 1, 2, 1), (0, 4.5, 1.2, 1, 1.2)):
        X, Y, Z = [np.array([-.5, .5]) * s * k for s in (sx, sy, sz)]
        c = v(x + cx * k, y + cy * k, z)
        P = lambda i, j, l: c + v(X[i], Y[j], Z[l])
        m.solid([[P(0,0,0),P(1,0,0),P(1,1,0),P(0,1,0)], [P(0,0,1),P(1,0,1),P(1,1,1),P(0,1,1)],
                 [P(0,0,0),P(0,0,1),P(0,1,1),P(0,1,0)], [P(1,0,0),P(1,0,1),P(1,1,1),P(1,1,0)],
                 [P(0,1,0),P(1,1,0),P(1,1,1),P(0,1,1)], [P(0,0,0),P(1,0,0),P(1,0,1),P(0,0,1)]])
    return m


def render(meshes, path, eye, at, size=900, focal=2.6, ss=2, sun=(-.42, .78, -.58)):
    """Draws one picture. `eye` and `at` are studs; a larger focal zooms in."""
    big = size * ss
    points = np.concatenate([np.array(m.tris).reshape(-1, 3) for m in meshes])
    small = np.abs(points).max() < 8
    middle = v(0, 2.2, 0) if small else (points.min(0) + points.max(0)) / 2
    reach = 5.0 if small else np.linalg.norm(points.max(0) - points.min(0)) / 2 * 1.05
    g = 8.0 if small else reach * 6
    ground = np.array([[v(-g, 0, -g), v(-g, 0, g), v(g, 0, g)], [v(-g, 0, -g), v(g, 0, g), v(g, 0, -g)]])
    tris = np.concatenate([np.array([t for m in meshes for t in m.tris]), ground])
    owner = np.concatenate([[k] * len(m.tris) for k, m in enumerate(meshes)] + [[len(meshes)] * 2])
    normal = np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0])
    normal /= np.linalg.norm(normal, axis=1, keepdims=True)
    basis = look(eye, at)
    depth, index = raster(tris, basis, eye, big, focal=focal)
    hit = index >= 0
    yy, xx = np.mgrid[0:big, 0:big]
    rays = np.stack([((xx + .5) / big * 2 - 1) / focal, (1 - (yy + .5) / big * 2) / focal, np.ones_like(xx, float)], -1) @ basis
    sky = np.clip((yy / big)[..., None], 0, 1)
    image = v(.13, .52, .93) * (1 - sky) + v(.55, .82, 1) * sky
    pos = eye + rays[hit] / depth[hit][:, None]
    i = index[hit]; n = normal[i].copy(); flat = n.copy(); o = owner[i]
    palette = np.array([m.color for m in meshes] + [(0, 0, 0)], float) / 255
    kinds = np.array([m.material for m in meshes] + ["Stud"])
    base = palette[o]
    floor = o == len(meshes)
    tile = 2 if small else 8
    checker = ((np.floor(pos[:, 0] / tile) + np.floor(pos[:, 2] / tile)) % 2 == 0)[:, None]
    base = np.where(floor[:, None], np.where(checker, v(.22, .8, .14), v(.13, .66, .1)), base)
    # Studs, box-projected in studs exactly as Roblox projects a tiling material.
    stud = kinds[o] == "Stud"
    axis = np.abs(n).argmax(1)
    U = np.choose(axis, [2, 0, 0]); W = np.choose(axis, [1, 2, 1])
    rows = np.arange(len(n))
    step = np.where(floor, 1.0 if small else 2.0, STUD)
    u, w = pos[rows, U] / step, pos[rows, W] / step
    gu, gw = stud_slope(u, w)
    n[rows, U] -= gu * BUMP * stud; n[rows, W] -= gw * BUMP * stud
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    base = base * np.where(stud, stud_shade(u, w), 1)[:, None]
    # Sun with a shadow map, sky and bounce light, soft contact shading.
    sun = v(*sun); sun /= np.linalg.norm(sun)
    centre = middle
    sb = look(centre + sun * reach * 6, centre)
    sd, _ = raster(tris[:-2], sb, centre + sun * reach * 6, 1200, half=reach)
    q = (pos + flat * .006 * reach - centre - sun * reach * 6) @ sb.T
    lit = np.zeros(len(pos))
    for ox, oy in ((-1, -1), (1, -1), (-1, 1), (1, 1), (0, 0)):
        px = np.clip(((q[:, 0] / reach * .5 + .5) * 1200 + ox * 1.6).astype(int), 0, 1199)
        py = np.clip(((.5 - q[:, 1] / reach * .5) * 1200 + oy * 1.6).astype(int), 0, 1199)
        lit += (sd[py, px] <= -q[:, 2] + .006 * reach) / 5
    facing = np.clip(n @ sun, 0, None) * lit
    up = n[:, 1] * .5 + .5
    ambient = up[:, None] * v(.80, .76, .76) + (1 - up)[:, None] * v(.68, .62, .56)
    color = base * (ambient + facing[:, None] * v(.44, .41, .34))
    back = eye - pos; back /= np.linalg.norm(back, axis=1, keepdims=True)
    half = back + sun; half /= np.linalg.norm(half, axis=1, keepdims=True)
    gloss = kinds[o] == "Gloss"
    shine = np.where(gloss, .7, .13) * np.clip((n * half).sum(1), 0, 1) ** np.where(gloss, 60, 18) * lit
    color += shine[:, None]
    neon = kinds[o] == "Neon"
    color[neon] = base[neon] * 1.15
    image[hit] = color
    image = np.clip(image, 0, 1).reshape(size, ss, size, ss, 3).mean((1, 3))
    png(path, image)
    return image
