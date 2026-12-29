"""What every creature is built with, taken from the chick so they all match.

A creature file is tools/models/pet_<snake_name>.py with NAME = "Clover Fox" and
build() -> [Mesh]. Run it to print its triangles and draw it beside the chick.
"""
import collections
import importlib
import pathlib
import sys
import tempfile
from concurrent.futures import ProcessPoolExecutor

import numpy as np

import chick
from chick import crack, feather, finer, jag, radial, ring  # noqa: F401  (for the creature files)
from sculpt import Mesh, hit, png, render, v

ROOT = pathlib.Path(__file__).resolve().parents[2]
INK, WHITE = (24, 16, 44), (255, 255, 255)
# Every mesh that moves by itself has one of these names and a pivot. Another
# mesh of the same limb is called <name>Low, <name>Mid, <name>Tip, <name>Glow...
LIMBS = ("FootL", "FootR", "LegFL", "LegFR", "LegBL", "LegBR", "WingL", "WingR", "EarL", "EarR", "Tail")
ENDINGS = ("Low", "Mid", "Tip", "Glow", "Claw", "Belly")
EYE = [(-.43, -.14), (-.38, .28), (-.14, .53), (.2, .53), (.46, .27), (.48, -.14), (.26, -.47), (-.18, -.49)]


def limb_of(name):
    """WingRTip -> WingR. None for a mesh that is a limb itself or rides along."""
    for limb in LIMBS:
        if name != limb and name.startswith(limb) and name[len(limb):] in ENDINGS:
            return limb
    return None


class Parts(list):
    """parts = Parts(); body = parts("Body", COLOR). Same arguments as Mesh."""

    def __call__(self, *a, **k):
        mesh = Mesh(*a, **k)
        self.append(mesh)
        return mesh

    def pair(self, mesh, name=None):
        """Adds a right-hand mesh (name has an R) and its mirrored left one."""
        name = name or mesh.name
        cut = next(l for l in LIMBS if name.startswith(l))
        self.extend([mesh, mesh.mirrored(cut[:-1] + "L" + name[len(cut):])])


def eyes(parts, under, at, degrees, size=1., rim=(255, 206, 40), iris=(104, 44, 200), light=(186, 112, 255), tilt=.02, suffix="", on_head=True):
    """The chick's eyes: rim, ink, two iris tones and two highlights. `at` is the
    right eye's middle, `degrees` how far it looks outward, `under` the head."""
    def mesh(name, color, material="Gloss"):
        found = next((m for m in parts if m.name == name + suffix), None)
        return found or parts(name + suffix, color, material, on_head=on_head)
    socket, ink, iris_m = mesh("EyeRim", rim, "Stud"), mesh("Eyes", INK), mesh("Iris", iris)
    glow, glint = mesh("IrisGlow", light), mesh("Glint", WHITE)
    shape = lambda k, dx=0, dy=0: [((x * k + dx) * size, (y * k + dy) * size) for x, y in EYE]
    scaled = lambda points: [(x * size, y * size) for x, y in points]
    under = under if isinstance(under, list) else [under]
    for s in (-1, 1):
        N = radial(degrees * s) + v(0, tilt, 0); N /= np.linalg.norm(N)
        X = np.cross(N, v(0, 1, 0)); X /= np.linalg.norm(X); X = X if X[0] * s > 0 else -X
        Y = np.cross(X, N) * s; Y = Y if Y[1] > 0 else -Y
        o, far = v(at[0] * s, at[1], at[2]), [0.]
        for x, y in shape(1):
            for k in (0, .5, .9):
                p = hit(under, o + X * x * k + Y * y * k + N * 4, -N)
                if p is not None:
                    far.append(np.dot(p - o, N))
        f, d = (o + N * (max(far) - .02), X, Y, N), size
        socket.plate(f, shape(1.2), -.45 * d, .07 * d, .93)
        ink.plate(f, shape(1.05), 0, .12 * d, .93)
        iris_m.plate(f, shape(.8), .1 * d, .14 * d, .95)
        glow.plate(f, scaled([(-.31, -.12), (.355, -.12), (.2, -.345), (-.13, -.36)]), .12 * d, .155 * d, .95)
        ink.plate(f, shape(.56, 0, .06), .12 * d, .17 * d, .95)
        glint.plate(f, scaled([(-.29, .12), (-.26, .3), (-.1, .4), (.05, .31), (.04, .14), (-.13, .05)]), .12 * d, .2 * d, .85)
        glint.plate(f, scaled([(.16, -.1), (.17, .02), (.27, .04), (.3, -.07), (.23, -.15)]), .12 * d, .19 * d, .85)


def drop(parts):
    """Stands the creature on y = 0. Call it last."""
    low = min(t[:, 1].min() for m in parts for t in m.tris)
    for m in parts:
        m.tris = [t - v(0, low, 0) for t in m.tris]
        if m.pivot is not None:
            m.pivot = m.pivot - v(0, low, 0)
    return parts


def check(parts, limit):
    """Everything that would break in the game. Returns a list of problems."""
    out, names = [], [m.name for m in parts]
    total = sum(len(m.tris) for m in parts)
    points = np.concatenate([np.array(m.tris).reshape(-1, 3) for m in parts if m.tris])
    if total > limit:
        out.append(f"{total} triangles, limit {limit}")
    if len(set(names)) != len(names):
        out.append("two meshes share a name: " + ", ".join(sorted({n for n in names if names.count(n) > 1})))
    for need in ("Body", "Head", "Belly", "Eyes", "Glint"):
        if need not in names:
            out.append("no mesh called " + need)
    if len(parts) > 36:
        out.append(f"{len(parts)} meshes, limit 36: each one is a draw call")
    if np.abs(points[:, 0]).max() > 7.8 or np.abs(points[:, 2]).max() > 7.8 or points[:, 1].max() > 7.8:
        out.append(f"too big: {points.min(0).round(1)} to {points.max(0).round(1)}, keep within 7.8")
    if abs(points[:, 1].min()) > .01:
        out.append("does not stand on y = 0: call drop()")
    for m in parts:
        if not m.tris:
            out.append(m.name + " is empty")
        limb = limb_of(m.name)
        if limb and limb not in names:
            out.append(f"{m.name} needs a {limb}")
        if (m.name in LIMBS or limb) and m.pivot is None:
            out.append(m.name + " has no pivot")
        if m.name in ("LegFL", "LegBL", "FootL", "WingL", "EarL") and m.name[:-1] + "R" not in names:
            out.append(m.name + " has no right-hand twin")
    return out + shells(parts)


def touch(a, b):
    """Does an edge of one shell cross a face of the other, or lie inside it?"""
    if (a.min((0, 1)) > b.max((0, 1))).any() or (b.min((0, 1)) > a.max((0, 1))).any():
        return False
    for x, y in ((a, b), (b, a)):
        e1, e2 = y[:, 1] - y[:, 0], y[:, 2] - y[:, 0]
        for i in range(3):
            o, d = x[:, i][:, None], (x[:, (i + 1) % 3] - x[:, i])[:, None]
            h = np.cross(d, e2[None])
            det = (e1 * h).sum(-1)
            det = np.where(abs(det) < 1e-12, np.inf, det)
            s = o - y[None, :, 0]
            q = np.cross(s, e1[None])
            a1, a2, k = (s * h).sum(-1) / det, (q * d).sum(-1) / det, (e2 * q).sum(-1) / det
            if ((a1 >= 0) & (a2 >= 0) & (a1 + a2 <= 1) & (k >= 0) & (k <= 1)).any():
                return True
    return False


def shells(parts):
    """Faults the renderer hides but the game shows: inside-out, open or floating pieces."""
    out, pieces = [], []
    for m in parts:
        keys = [[tuple(np.round(q, 5)) for q in t] for t in m.tris]
        root = {}

        def find(a):
            while root[a] != a:
                a = root[a]
            return a
        for t in keys:
            for q in t:
                root.setdefault(q, q)
            for q in t[1:]:
                root[find(q)] = find(t[0])
        groups = collections.defaultdict(list)
        for t, k in zip(m.tris, keys):
            groups[find(k[0])].append((t, k))
        for g in groups.values():
            tris = np.array([t for t, _ in g])
            c = tris - tris.mean((0, 1))
            edges = collections.Counter(frozenset((k[i], k[(i + 1) % 3])) for _, k in g for i in range(3))
            where = tris.mean((0, 1)).round(1)
            if any(n % 2 for n in edges.values()):
                out.append(f"{m.name}: a piece at {where} is not closed")
            elif np.einsum("ij,ij->", c[:, 0], np.cross(c[:, 1], c[:, 2])) <= 0:
                out.append(f"{m.name}: a piece at {where} is inside out")
            pieces.append((m.name, where, tris))
    reached, todo = {0}, [0]
    while todo:
        i = todo.pop()
        for j in range(len(pieces)):
            if j not in reached and touch(pieces[i][2], pieces[j][2]):
                reached.add(j)
                todo.append(j)
    return out + [f"{name}: a piece at {where} floats" for j, (name, where, _) in enumerate(pieces) if j not in reached]


def swung(parts, amount=30):
    """The creature with every limb swung out, to look for gaps where they join."""
    c, s = np.cos(np.radians(amount)), np.sin(np.radians(amount))
    for m in parts:
        limb = limb_of(m.name) or m.name
        if limb in LIMBS:
            way = -s if limb in ("LegFL", "LegBR", "FootL", "WingL", "EarL") else s
            turn = np.array([[c, -way, 0], [way, c, 0], [0, 0, 1]] if limb[:4] in ("Wing", "Tail") else [[1, 0, 0], [0, c, -way], [0, way, c]])
            m.tris = [(t - m.pivot) @ turn.T + m.pivot for t in m.tris]
    return parts


def shoot(job):
    """One picture, in a process of its own. Returns the pixels."""
    parts, eye, at, size, back = job
    path = pathlib.Path(tempfile.mkdtemp()) / "shot.png"
    image = render(parts, path, eye, at, size=size, focal=4.2, **({"sun": v(.5, .78, .45)} if back else {}))
    path.unlink(missing_ok=True)
    path.parent.rmdir()
    return image


def views(parts, size):
    points = np.concatenate([np.array(m.tris).reshape(-1, 3) for m in parts])
    low, high = points.min(0), points.max(0)
    at = v(0, high[1] * .48, (low[2] + high[2]) / 2)
    far = max(high[1], (high[0] - low[0]) * .95, (high[2] - low[2]) * .95) * 2.5
    ways = (v(0, .08, -1), v(-1, .08, 0), v(-.62, .22, -.72), v(.4, .22, .9))
    return [(list(parts), at + way / np.linalg.norm(way) * far, at, size, way[2] > 0) for way in ways]


def sheet(parts, folder, size=520):
    """Front, side, three-quarter and back: this creature on top, the chick below."""
    folder.mkdir(parents=True, exist_ok=True)
    # The chick never changes, so its row is drawn once and kept outside the project.
    kept = pathlib.Path(tempfile.gettempdir()) / f"yeet_chick_{size}.npy"
    jobs = views(parts, size) + ([] if kept.exists() else views(chick.build(), size))
    with ProcessPoolExecutor(4) as pool:
        images = list(pool.map(shoot, jobs))
    if len(images) > 4:
        np.save(kept, np.concatenate(images[4:], 1))
    png(folder / "sheet.png", np.concatenate([np.concatenate(images[:4], 1), np.load(kept)], 0))


def main(module, limit=5000):
    """Run by `python tools/models/pet_kit.py clover_fox`."""
    parts = module.build()
    print(module.NAME, sum(len(m.tris) for m in parts), "triangles", {m.name: len(m.tris) for m in parts})
    for problem in check(parts, limit):
        print("PROBLEM:", problem)
    folder = ROOT / "assets" / "pets" / module.NAME.replace(" ", "").replace("_", "")
    sheet(parts, folder)
    print("picture:", folder / "sheet.png")


def extras(module, folder):
    """`... pet_kit.py clover_fox swing C:/folder`: larger pictures, at rest and limbs swung."""
    folder = pathlib.Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    jobs = views(module.build(), 700) + views(swung(module.build(), 30), 700) + views(swung(module.build(), -30), 700)
    with ProcessPoolExecutor(4) as pool:
        images = list(pool.map(shoot, jobs))
    for k, name in enumerate(("rest", "swing_out", "swing_back")):
        a = images[k * 4:k * 4 + 4]
        png(folder / (name + ".png"), np.concatenate([np.concatenate(a[:2], 1), np.concatenate(a[2:], 1)], 0))
        print("picture:", folder / (name + ".png"))


if __name__ == "__main__":
    # The small ones are common to rare; giants may have 15,000 triangles.
    module = importlib.import_module("pet_" + sys.argv[1])
    if len(sys.argv) > 3:
        extras(module, sys.argv[3])
    else:
        main(module, 15000 if getattr(module, "GIANT", False) else 5000)
