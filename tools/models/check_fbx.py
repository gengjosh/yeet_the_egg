"""Reads a binary FBX back and checks it.   python tools/models/check_fbx.py file.fbx

Shares no code with fbx.py. check(path, meshes) also compares against the source Mesh list.
"""
import struct
import sys
import zlib
from collections import Counter

import numpy as np

SCALARS = {"C": "<?", "Y": "<h", "I": "<i", "L": "<q", "F": "<f", "D": "<d"}
ARRAYS = {"i": "<i4", "l": "<i8", "f": "<f4", "d": "<f8", "b": "?"}
FOOT_ID = bytes.fromhex("fabcab09d0c8d466b176fb831cf7267e")
FOOT_END = bytes.fromhex("f85a8c6adef5d97eece90ce3758f290b")


def need(ok, message):
    if not ok:
        raise ValueError(message)


class Node:
    def __init__(self, name, props, kids):
        self.name, self.props, self.kids = name, props, kids

    def all(self, name):
        return [k for k in self.kids if k.name == name]

    def one(self, name):
        found = self.all(name)
        need(len(found) == 1, f"{self.name} has {len(found)} {name} nodes, expected 1")
        return found[0]

    def value(self, name):
        return self.one(name).props[0]

    def settings(self):
        return {p.props[0]: p.props[4:] for p in self.one("Properties70").kids}


def read_prop(data, at):
    code = chr(data[at]); at += 1
    if code in SCALARS:
        size = struct.calcsize(SCALARS[code])
        return struct.unpack_from(SCALARS[code], data, at)[0], at + size
    if code in "SR":
        n, = struct.unpack_from("<I", data, at); at += 4
        raw = data[at:at + n]
        need(len(raw) == n, "string runs past the end")
        return (raw.decode() if code == "S" else raw), at + n
    need(code in ARRAYS, f"unknown property type {code!r} at {at - 1}")
    n, packed, size = struct.unpack_from("<III", data, at); at += 12
    need(packed in (0, 1), f"bad array encoding {packed}")
    raw = data[at:at + size]
    raw = zlib.decompress(raw) if packed else raw
    kind = np.dtype(ARRAYS[code])
    need(len(raw) == n * kind.itemsize, "array length does not match its data")
    return np.frombuffer(raw, kind), at + size


def read_node(data, start, limit):
    end, count, size, letters = struct.unpack_from("<IIIB", data, start)
    if end == 0:
        need(count == size == letters == 0, f"damaged null record at {start}")
        return None, start + 13
    at = start + 13
    name = data[at:at + letters].decode("ascii"); at += letters
    need(at + size <= end <= limit, f"{name} at {start}: end offset {end} is out of range")
    stop, props = at + size, []
    for _ in range(count):
        p, at = read_prop(data, at)
        props.append(p)
    need(at == stop, f"{name}: property list is {at - stop} bytes off")
    kids = []
    if at < end:
        while True:
            kid, at = read_node(data, at, end)
            if kid is None:
                break
            kids.append(kid)
            need(at < end, f"{name}: nested list has no null record")
    need(at == end, f"{name}: ends at {at}, header says {end}")
    return Node(name, props, kids), end


def read(path):
    with open(path, "rb") as f:
        data = f.read()
    need(data[:23] == b"Kaydara FBX Binary  \0\x1a\0", "not a binary FBX")
    version, = struct.unpack_from("<I", data, 23)
    need(version == 7400, f"version {version}, expected 7400")
    at, kids = 27, []
    while True:
        node, at = read_node(data, at, len(data))
        if node is None:
            break
        kids.append(node)
    need(data[at:at + 16] == FOOT_ID, "bad footer id")
    at += 16
    need(data[at:at + 4] == bytes(4), "bad footer gap")
    at += 4
    pad = 16 - at % 16
    need(data[at:at + pad] == bytes(pad), "bad footer padding")
    at += pad
    need(data[at:at + 4] == struct.pack("<I", version), "footer version differs")
    need(data[at + 4:] == bytes(120) + FOOT_END, "bad footer end")
    return Node("", [], kids)


def label(node):
    return node.props[1].split("\0")[0]


def pieces(faces):
    """Groups triangles that share vertices."""
    parent = list(range(int(faces.max()) + 1))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    for a, b, c in faces:
        parent[find(a)] = find(b)
        parent[find(b)] = find(c)
    owner = np.array([find(a) for a in faces[:, 0]])
    return [faces[owner == k] for k in np.unique(owner)]


def check_layers(geo, name, points, faces):
    """Normals, smoothing, UVs and material mapping. Returns the corner positions."""
    count = len(faces)
    corners = points[faces]
    cross = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    length = np.linalg.norm(cross, axis=1)
    need(length.min() > 1e-9, f"{name}: degenerate triangle")
    flat = cross / length[:, None]

    def layer(kind, mapping, reference):
        node = geo.one("LayerElement" + kind)
        got = node.value("MappingInformationType"), node.value("ReferenceInformationType")
        need(got == (mapping, reference), f"{name}: {kind} is {got}")
        return node

    normals = layer("Normal", "ByPolygonVertex", "Direct").value("Normals")
    need(normals.size == count * 9, f"{name}: {normals.size} normal values for {count} triangles")
    worst = np.abs(normals.reshape(-1, 3, 3) - flat[:, None]).max()
    need(worst < 1e-6, f"{name}: a normal is {worst:.2g} off its face normal or winding")
    smoothing = layer("Smoothing", "ByPolygon", "Direct").value("Smoothing")
    need(smoothing.size == count and not smoothing.any(), f"{name}: smoothing is not 0 on every face")

    uvs = layer("UV", "ByPolygonVertex", "IndexToDirect")
    table, index = uvs.value("UV").reshape(-1, 2), uvs.value("UVIndex")
    need(index.size == count * 3 and index.min() >= 0 and index.max() < len(table), f"{name}: bad UV indices")
    # Box projection: UV edges must equal the 3D edges, without the main axis, over 2 studs.
    uv = table[index].reshape(-1, 3, 2)
    axis = np.abs(flat).argmax(1)
    for i in (1, 2):
        edge = (corners[:, i] - corners[:, 0]) / 2
        edge[np.arange(count), axis] = 0
        got = np.linalg.norm(uv[:, i] - uv[:, 0], axis=1)
        need(np.abs(got - np.linalg.norm(edge, axis=1)).max() < 1e-5, f"{name}: UV scale is not 2 studs a tile")
    (ax, ay), (bx, by) = (uv[:, 1] - uv[:, 0]).T, (uv[:, 2] - uv[:, 0]).T
    need((ax * by - ay * bx > 0).all(), f"{name}: mirrored or empty UV triangle")
    need(list(layer("Material", "AllSame", "IndexToDirect").value("Materials")) == [0], f"{name}: bad material layer")

    listed = {e.value("Type") for e in geo.one("Layer").all("LayerElement")}
    need(listed == {"LayerElement" + k for k in ("Normal", "Smoothing", "UV", "Material")}, f"{name}: Layer lists {listed}")
    return corners


def winding(faces, points):
    """(closed pieces, open pieces). A closed piece must enclose positive volume."""
    closed = opened = inward = 0
    for piece in pieces(faces):
        edges = Counter((int(f[i]), int(f[(i + 1) % 3])) for f in piece for i in range(3))
        if all(edges[b, a] == n for (a, b), n in edges.items()):
            closed += 1
            t = points[piece]
            t = t - t.mean((0, 1))
            inward += np.einsum("ij,ij->i", t[:, 0], np.cross(t[:, 1], t[:, 2])).sum() <= 0
        else:
            opened += 1
    return closed, opened, int(inward)


def check(path, meshes=None):
    """Raises ValueError on any fault. Returns a list of per-mesh dicts."""
    root = read(path)
    for name in ("FBXHeaderExtension", "FileId", "CreationTime", "Creator", "GlobalSettings", "Documents",
                 "References", "Definitions", "Objects", "Connections", "Takes"):
        root.one(name)
    world = root.one("GlobalSettings").settings()
    for key, want in dict(UpAxis=1, UpAxisSign=1, FrontAxis=2, FrontAxisSign=1, CoordAxis=0, CoordAxisSign=1,
                          UnitScaleFactor=1.0).items():
        need(world[key] == [want], f"{key} is {world[key]}, expected {want}")

    objects = {}
    for o in root.one("Objects").kids:
        need(o.props[0] not in objects and o.props[0] != 0, f"object id {o.props[0]} is reused")
        need(o.props[1].split("\0\1")[1:] == [o.name], f"bad object name {o.props[1]!r}")
        objects[o.props[0]] = o
    defined = {d.props[0]: d.value("Count") for d in root.one("Definitions").all("ObjectType")}
    need(defined.pop("GlobalSettings", 0) == 1, "GlobalSettings is not defined")
    need(defined == Counter(o.name for o in objects.values()), "Definitions counts are wrong")

    kids, parents = {}, {}
    for c in root.one("Connections").kids:
        kind, child, parent = c.props
        need(kind == "OO" and child in objects and (parent == 0 or parent in objects), f"bad connection {c.props}")
        need(child not in parents, f"object {child} has two parents")
        parents[child] = parent
        kids.setdefault(parent, []).append(objects[child])
    need(set(parents) == set(objects), "an object is not connected")
    need(len(kids[0]) == 1 and kids[0][0].props[2] == "Null", "expected one root Null")
    top = kids[0][0]
    need(top.settings()["Lcl Translation"] == [0, 0, 0], "root Null is moved")
    need(sorted(k.name for k in kids[top.props[0]] if k.name != "Model") == ["NodeAttribute"], "bad root children")

    report = []
    for model in (k for k in kids[top.props[0]] if k.name == "Model"):
        name = label(model)
        under = {k.name: k for k in kids[model.props[0]]}
        need(model.props[2] == "Mesh" and len(kids[model.props[0]]) == 2 and set(under) == {"Geometry", "Material"},
             f"{name}: needs exactly one Geometry and one Material")
        geo, place = under["Geometry"], model.settings()
        need(place["Lcl Rotation"] == [0, 0, 0] and place["Lcl Scaling"] == [1, 1, 1], f"{name}: is rotated or scaled")
        points = geo.value("Vertices").reshape(-1, 3)
        index = geo.value("PolygonVertexIndex").reshape(-1, 3)
        need((index[:, :2] >= 0).all() and (index[:, 2] < 0).all(), f"{name}: not all triangles")
        faces = np.column_stack([index[:, :2], ~index[:, 2]])
        need(np.array_equal(np.unique(faces), np.arange(len(points))), f"{name}: unused or missing vertices")
        need(len(np.unique(np.round(points, 7), axis=0)) == len(points), f"{name}: vertices are not welded")
        need(np.abs(points.min(0) + points.max(0)).max() < 1e-9, f"{name}: is not centred")
        corners = check_layers(geo, name, points, faces) + place["Lcl Translation"]
        closed, opened, inward = winding(faces, points)
        need(not inward, f"{name}: {inward} closed pieces are inside out")
        report.append(dict(name=name, triangles=len(faces), vertices=len(points), corners=corners,
                           low=corners.min((0, 1)), high=corners.max((0, 1)),
                           color=under["Material"].settings()["DiffuseColor"], material=label(under["Material"]),
                           closed=closed, open=opened))

    if meshes is not None:
        need([r["name"] for r in report] == [m.name for m in meshes], "mesh names or order differ")
        for r, m in zip(report, meshes):
            t = np.array(m.tris)
            need(r["triangles"] == len(t), f"{m.name}: {r['triangles']} triangles, source has {len(t)}")
            need(np.abs(r["corners"] - t).max() < 2e-5, f"{m.name}: corners moved or were reordered")
            need(np.abs(r["low"] - t.min((0, 1))).max() < 2e-5 and np.abs(r["high"] - t.max((0, 1))).max() < 2e-5,
                 f"{m.name}: bounds differ")
            need(np.allclose(np.array(r["color"]) * 255, m.color), f"{m.name}: colour differs")
    return report


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    try:
        rows = check(sys.argv[1])
    except (ValueError, KeyError, IndexError, struct.error, zlib.error) as e:
        sys.exit(f"FAILED: {type(e).__name__}: {e}")
    xyz = lambda p: "(" + ", ".join(f"{c:6.2f}" for c in p) + ")"
    for r in rows:
        rgb = tuple(round(c * 255) for c in r["color"])
        note = f"  {r['open']} open piece(s), outward side not provable" if r["open"] else ""
        print(f"{r['name']:<13}{r['triangles']:>5} tris  {xyz(r['low'])} to {xyz(r['high'])}  rgb{rgb}  {r['material']}{note}")
    print(f"OK: {len(rows)} meshes, {sum(r['triangles'] for r in rows)} triangles")
