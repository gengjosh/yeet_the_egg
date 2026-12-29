"""Binary FBX 7.4 writer for faceted meshes.   write_fbx(path, model_name, meshes)

SCALE: UnitScaleFactor is 1 (one file unit = 1 cm, the native FBX unit) and the raw
numbers are studs. This assumes Studio's importer is left on Scale Unit = Stud, its
documented default, so that 1 file unit becomes 1 stud. Blender shows 1 stud as 1 cm.
AXES: Y up, right-handed, no conversion: the same as Roblox. FrontAxis +Z is only the
standard Y-up convention; the creatures still face -Z.
"""
import struct
import zlib

import numpy as np

VERSION = 7400
UV_STUDS = 2.0  # one UV unit = one stud texture tile = CELLS bumps
WELD = 1e-5     # studs; corners closer than this share a vertex

# Fixed signatures: the file id, date and footer id belong together, so keep all three.
FILE_ID = bytes.fromhex("28b32aebb624ccc2bfc8b02aa92bfcf1")
CREATED = b"1970-01-01 10:00:00:000"
FOOT_ID = bytes.fromhex("fabcab09d0c8d466b176fb831cf7267e")
FOOT_END = bytes.fromhex("f85a8c6adef5d97eece90ce3758f290b")


class Node:
    def __init__(self, name, *props):
        self.name, self.props, self.kids = name.encode(), [_prop(p) for p in props], []

    def add(self, name, *props):
        kid = Node(name, *props)
        self.kids.append(kid)
        return kid

    def properties(self, *rows):
        """Rows are (name, type, label, flags, values...)."""
        block = self.add("Properties70")
        for row in rows:
            block.add("P", *row)

    def bytes(self, start):
        props = b"".join(self.props)
        out = self.name + props
        at = start + 13 + len(out)
        for kid in self.kids:
            data = kid.bytes(at)
            out += data
            at += len(data)
        if self.kids or not self.props:  # a nested list ends with a null record
            out += bytes(13)
        return struct.pack("<IIIB", start + 13 + len(out), len(self.props), len(props), len(self.name)) + out


class Long(int):
    """An object id: always written as 64 bit."""


def _prop(p):
    if isinstance(p, bool):
        return b"C" + struct.pack("<?", p)
    if isinstance(p, Long):
        return b"L" + struct.pack("<q", p)
    if isinstance(p, int):
        return b"I" + struct.pack("<i", p)
    if isinstance(p, float):
        return b"D" + struct.pack("<d", p)
    if isinstance(p, str):
        p = p.encode()
        return b"S" + struct.pack("<I", len(p)) + p
    if isinstance(p, bytes):
        return b"R" + struct.pack("<I", len(p)) + p
    if p.dtype.kind == "f":
        code, raw = b"d", p.astype("<f8").tobytes()
    else:
        code, raw = b"i", p.astype("<i4").tobytes()
    packed = zlib.compress(raw) if len(raw) > 128 else raw
    return code + struct.pack("<III", p.size, int(packed is not raw), len(packed)) + packed


def _named(name, kind):
    return f"{name}\0\1{kind}"


def _vec(name, xyz, kind=None):
    kind = kind or name
    return (name, kind, "", "A", *(float(c) for c in xyz))


def _weld(mesh):
    """Shared vertices, triangles of indices, and one unit normal per triangle."""
    seen, points, faces = {}, [], []
    for tri in mesh.tris:
        face = []
        for p in np.asarray(tri, float):
            key = tuple(np.round(p / WELD).astype(np.int64).tolist())
            if key not in seen:
                seen[key] = len(points)
                points.append(p)
            face.append(seen[key])
        a, b, c = (points[i] for i in face)
        if len(set(face)) == 3 and np.linalg.norm(np.cross(b - a, c - a)) > 1e-9:
            faces.append(face)
    if not faces:
        raise ValueError(f"mesh {mesh.name!r} has no triangles")
    # Drop vertices that only collapsed triangles used.
    used, flat = np.unique(faces, return_inverse=True)
    points, faces = np.array(points)[used], flat.reshape(-1, 3)
    t = points[faces]
    n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    return points, faces, n / np.linalg.norm(n, axis=1, keepdims=True)


def _box_uv(corners, normals):
    """Projects each face along its main axis, never mirrored, in model-space studs."""
    x, y, z = np.moveaxis(corners, 2, 0)
    axis = np.abs(normals).argmax(1)
    s = np.sign(normals[np.arange(len(normals)), axis])[:, None]
    axis = axis[:, None]
    u = np.where(axis == 0, -s * z, np.where(axis == 1, x, s * x))
    w = np.where(axis == 1, -s * z, y)
    return np.stack([u, w], 2) / UV_STUDS


def _layer(geo, kind, name, mapping, reference="Direct", version=101):
    layer = geo.add(kind, 0)
    layer.add("Version", version)
    layer.add("Name", name)
    layer.add("MappingInformationType", mapping)
    layer.add("ReferenceInformationType", reference)
    return layer


def _geometry(objects, uid, mesh):
    points, faces, normals = _weld(mesh)
    centre = (points.min(0) + points.max(0)) / 2
    geo = objects.add("Geometry", uid, _named(mesh.name, "Geometry"), "Mesh")
    geo.add("GeometryVersion", 124)
    geo.add("Vertices", (points - centre).ravel())
    index = faces.copy()
    index[:, 2] = ~index[:, 2]  # the last corner of a polygon is stored as -(i + 1)
    geo.add("PolygonVertexIndex", index.ravel())

    layer = _layer(geo, "LayerElementNormal", "", "ByPolygonVertex")
    layer.add("Normals", np.repeat(normals, 3, axis=0).ravel())

    # Face smoothing. Each value is a bit mask of smoothing groups and an edge is smooth
    # only where its two faces share a group. 0 is "no group", so every edge stays hard.
    layer = _layer(geo, "LayerElementSmoothing", "", "ByPolygon", version=102)
    layer.add("Smoothing", np.zeros(len(faces), int))

    layer = _layer(geo, "LayerElementUV", "UVMap", "ByPolygonVertex", "IndexToDirect")
    uv, uv_index = np.unique(np.round(_box_uv(points[faces], normals).reshape(-1, 2), 7), axis=0, return_inverse=True)
    layer.add("UV", uv.ravel())
    layer.add("UVIndex", uv_index.ravel())

    layer = _layer(geo, "LayerElementMaterial", "", "AllSame", "IndexToDirect")
    layer.add("Materials", np.zeros(1, int))

    layer = geo.add("Layer", 0)
    layer.add("Version", 100)
    for kind in ("Normal", "Smoothing", "UV", "Material"):
        element = layer.add("LayerElement")
        element.add("Type", "LayerElement" + kind)
        element.add("TypedIndex", 0)
    return centre


def _model(objects, uid, name, kind, centre=(0, 0, 0)):
    model = objects.add("Model", uid, _named(name, "Model"), kind)
    model.add("Version", 232)
    model.properties(("InheritType", "enum", "", "", 1),
                     ("DefaultAttributeIndex", "int", "Integer", "", 0),
                     _vec("Lcl Translation", centre), _vec("Lcl Rotation", (0, 0, 0)), _vec("Lcl Scaling", (1, 1, 1)))
    model.add("Shading", True)
    model.add("Culling", "CullingOff")


def _material(objects, uid, mesh):
    rgb = [c / 255 for c in mesh.color]  # sRGB, not linear
    mat = objects.add("Material", uid, _named(f"{mesh.name}_{mesh.material}", "Material"), "")
    mat.add("Version", 102)
    mat.add("ShadingModel", "lambert")
    mat.add("MultiLayer", 0)
    mat.properties(_vec("AmbientColor", (0, 0, 0), "Color"),
                   _vec("DiffuseColor", rgb, "Color"), ("DiffuseFactor", "Number", "", "A", 1.0),
                   _vec("EmissiveColor", (0, 0, 0), "Color"), ("EmissiveFactor", "Number", "", "A", 0.0),
                   ("Opacity", "double", "Number", "", 1.0))


def write_fbx(path, model_name, meshes):
    """Writes `meshes` as separate objects under one Null called `model_name`."""
    meshes = list(meshes)
    names = [m.name for m in meshes]
    if not meshes or len(set(names)) != len(names):
        raise ValueError(f"need at least one mesh and unique names, got {names}")

    root = Node("")
    head = root.add("FBXHeaderExtension")
    head.add("FBXHeaderVersion", 1003)
    head.add("FBXVersion", VERSION)
    head.add("EncryptionType", 0)
    stamp = head.add("CreationTimeStamp")
    for key, value in (("Version", 1000), ("Year", 1970), ("Month", 1), ("Day", 1), ("Hour", 10),
                       ("Minute", 0), ("Second", 0), ("Millisecond", 0)):
        stamp.add(key, value)
    head.add("Creator", "fbx.py")
    root.add("FileId", FILE_ID)
    root.add("CreationTime", CREATED.decode())
    root.add("Creator", "fbx.py")

    settings = root.add("GlobalSettings")
    settings.add("Version", 1000)
    whole = lambda k, n: (k, "int", "Integer", "", n)
    settings.properties(whole("UpAxis", 1), whole("UpAxisSign", 1), whole("FrontAxis", 2), whole("FrontAxisSign", 1),
                        whole("CoordAxis", 0), whole("CoordAxisSign", 1),
                        whole("OriginalUpAxis", 1), whole("OriginalUpAxisSign", 1),
                        ("UnitScaleFactor", "double", "Number", "", 1.0),
                        ("OriginalUnitScaleFactor", "double", "Number", "", 1.0),
                        ("TimeMode", "enum", "", "", 11))

    documents = root.add("Documents")
    documents.add("Count", 1)
    document = documents.add("Document", Long(1000), "Scene", "Scene")
    document.properties(("SourceObject", "object", "", ""), ("ActiveAnimStackName", "KString", "", "", ""))
    document.add("RootNode", Long(0))
    root.add("References")

    n = len(meshes)
    definitions = root.add("Definitions")
    definitions.add("Version", 100)
    counts = (("GlobalSettings", 1), ("NodeAttribute", 1), ("Model", n + 1), ("Geometry", n), ("Material", n))
    definitions.add("Count", sum(c for _, c in counts))
    for kind, count in counts:
        definitions.add("ObjectType", kind).add("Count", count)

    objects, links = root.add("Objects"), Node("Connections")
    link = lambda child, parent: links.add("C", "OO", Long(child), Long(parent))
    null, top = Long(2000), Long(2001)
    attribute = objects.add("NodeAttribute", null, _named(model_name, "NodeAttribute"), "Null")
    attribute.add("TypeFlags", "Null")
    _model(objects, top, model_name, "Null")
    link(top, 0)
    link(null, top)
    for i, mesh in enumerate(meshes):
        geo, model, mat = (Long(k + i) for k in (1_000_000, 2_000_000, 3_000_000))
        centre = _geometry(objects, geo, mesh)
        _model(objects, model, mesh.name, "Mesh", centre)
        _material(objects, mat, mesh)
        link(model, top)
        link(geo, model)
        link(mat, model)
    root.kids.append(links)
    takes = root.add("Takes")
    takes.add("Current", "")

    out = bytearray(b"Kaydara FBX Binary  \0\x1a\0" + struct.pack("<I", VERSION))
    for node in root.kids:
        out += node.bytes(len(out))
    out += bytes(13)
    out += FOOT_ID + bytes(4)
    out += bytes(16 - len(out) % 16)  # 1 to 16 bytes, never none
    out += struct.pack("<I", VERSION) + bytes(120) + FOOT_END
    with open(path, "wb") as f:
        f.write(out)
