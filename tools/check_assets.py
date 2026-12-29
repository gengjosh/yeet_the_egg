"""Checks the delivered Blender models against the brief, without running anything in them.

Usage: python -I tools/check_assets.py <folder> [AssetData.luau]
Prints PASS / WARN / FAIL lines and exits 1 on any FAIL. If there are none and a
second path is given, writes the data that import_assets.luau needs.
Positions and sizes are measured from the GLBs; the manifest is cross-checked and
supplies grid positions and pivots.
"""
import array
import json
import math
import pathlib
import re
import struct
import sys

PETS = ("YolkChick EggBunny PuddlePup ScrambleCat CloverFox MossFrog NeonPanda TurboTurtle CircuitOwl "
        "HologramHydra LaserLynx SynthSerpent MagmaDragon GoldenGryphon InfernoRam OmegaYolkDragon "
        "CryoLeviathan EggsistentialDread ERREGGNOTFOUND TheZerothHatchling").split()
EGGS = "EggBackyard EggNeonCity EggLavaCanyon EggCyberTundra EggGlitchVoid EggShards".split()
PROPS = "Slingshot Barbell TreeRound TreePine NeonTower LavaSpire IceCrystal GlitchCube GateArch PenFencePost".split()
PET_PARTS = set("Body Head Belly Eyes EarL EarR WingL WingR FootL FootR Tail Horns Beak Glow Extra".split())
SHARDS = {f"Shard{i}" for i in range(1, 9)}
KINDS = {"Pets": ("pets.glb", PETS, 6000), "Eggs": ("eggs.glb", EGGS, 3000), "Props": ("props.glb", PROPS, 3000)}
MAX_FILE = 20 * 2**20
MAX_MESH_TRIS = 10000
MAX_NODES = 5000
NAME = re.compile(r"[A-Za-z0-9_]{1,40}")
COUNTS = {"PASS": 0, "WARN": 0, "FAIL": 0}


class Bad(Exception):
    pass


def say(level, message):
    COUNTS[level] += 1
    print(f"{level}  {message}")


def verdict(problems, good, level="FAIL"):
    if not problems:
        say("PASS", good)
        return
    for text in problems[:15]:
        say(level, text)
    if len(problems) > 15:
        say(level, f"...and {len(problems) - 15} more like that")


def show(value):
    """Untrusted text, made safe to print."""
    return ascii(str(value))[:80]


# --- GLB ---------------------------------------------------------------------
def pick(items, index, what):
    if type(index) is not int or not isinstance(items, list) or not 0 <= index < len(items) or not isinstance(items[index], dict):
        raise Bad(f"broken {what} reference")
    return items[index]


def numbers(value, count, default=None):
    if value is None and default is not None:
        return list(default)
    if not isinstance(value, list) or len(value) != count or not all(type(v) in (int, float) and math.isfinite(v) for v in value):
        raise Bad("bad number list")
    return [float(v) for v in value]


def load_glb(path):
    size = path.stat().st_size
    if size > MAX_FILE:
        raise Bad(f"is {size / 2**20:.1f} MB (limit 20)")
    raw = path.read_bytes()
    if len(raw) < 20 or raw[:4] != b"glTF":
        raise Bad("is not a GLB file")
    version, length = struct.unpack_from("<II", raw, 4)
    if version != 2 or length != len(raw):
        raise Bad("has a wrong version or length (truncated?)")
    chunks, at = {}, 12
    while at < length:
        if at + 8 > length:
            raise Bad("has a broken chunk")
        n, kind = struct.unpack_from("<II", raw, at)
        if at + 8 + n > length:
            raise Bad("has a chunk running past the end")
        chunks.setdefault(kind, raw[at + 8:at + 8 + n])
        at += 8 + n
    try:
        doc = json.loads(chunks[0x4E4F534A].decode("utf-8"))
    except (KeyError, ValueError, RecursionError):
        raise Bad("has unreadable JSON")
    if not isinstance(doc, dict):
        raise Bad("has unreadable JSON")
    return doc, chunks.get(0x004E4942, b"")


def accessor(doc, blob, index, wanted):
    acc = pick(doc.get("accessors"), index, "accessor")
    if "sparse" in acc or acc.get("type") != wanted:
        raise Bad("unsupported accessor")
    code, width = {5121: ("B", 1), 5123: ("H", 2), 5125: ("I", 4), 5126: ("f", 4)}.get(acc.get("componentType"), (None, 0))
    if not code or (wanted == "VEC3") != (code == "f"):
        raise Bad("unsupported accessor type")
    view = pick(doc.get("bufferViews"), acc.get("bufferView"), "bufferView")
    parts = 3 if wanted == "VEC3" else 1
    count, step = acc.get("count"), view.get("byteStride", width * parts)
    start, inner, room = view.get("byteOffset", 0), acc.get("byteOffset", 0), view.get("byteLength")
    if not all(type(v) is int and v >= 0 for v in (count, step, start, inner, room)) or view.get("buffer") != 0:
        raise Bad("bad accessor layout")
    row = width * parts
    if count == 0 or step < row or inner + step * (count - 1) + row > room or start + room > len(blob):
        raise Bad("accessor runs past its data")
    first = start + inner
    data = blob[first:first + row * count] if step == row else b"".join(
        blob[first + step * i:first + step * i + row] for i in range(count))
    out = array.array(code)
    if out.itemsize != width:
        out = array.array("L")
    out.frombytes(data)
    if sys.byteorder == "big":
        out.byteswap()
    return out


def node_matrix(node):
    if "matrix" in node:
        m = numbers(node["matrix"], 16)
        return [[m[c * 4 + r] for c in range(4)] for r in range(4)]
    x, y, z, w = numbers(node.get("rotation"), 4, (0, 0, 0, 1))
    n = math.sqrt(x * x + y * y + z * z + w * w)
    if n < 1e-9:
        raise Bad("bad rotation")
    x, y, z, w = x / n, y / n, z / n, w / n
    s, t = numbers(node.get("scale"), 3, (1, 1, 1)), numbers(node.get("translation"), 3, (0, 0, 0))
    r = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
         [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
         [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
    return [[r[i][j] * s[j] for j in range(3)] + [t[i]] for i in range(3)] + [[0, 0, 0, 1]]


def mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]


def apply(m, p):
    return [m[i][0] * p[0] + m[i][1] * p[1] + m[i][2] * p[2] + m[i][3] for i in range(3)]


def measure(doc, blob, mesh, m):
    """Triangles, box centre, size, world bounds, signed volume, colour, glow."""
    prims = mesh.get("primitives")
    if not isinstance(prims, list) or not prims:
        raise Bad("mesh has no geometry")
    tris, volume, points, materials = 0, 0.0, [], set()
    for prim in prims[:50]:
        if not isinstance(prim, dict) or prim.get("mode", 4) != 4 or not isinstance(prim.get("attributes"), dict):
            raise Bad("mesh is not plain triangles")
        flat = accessor(doc, blob, prim["attributes"].get("POSITION"), "VEC3")
        verts = [flat[i:i + 3] for i in range(0, len(flat), 3)]
        if not all(math.isfinite(v) for v in flat):
            raise Bad("mesh has invalid positions")
        index = accessor(doc, blob, prim["indices"], "SCALAR") if "indices" in prim else range(len(verts))
        if len(index) % 3 or max(index) >= len(verts):
            raise Bad("mesh has bad indices")
        tris += len(index) // 3
        for i in range(0, len(index), 3):
            a, b, c = verts[index[i]], verts[index[i + 1]], verts[index[i + 2]]
            volume += (a[0] * (b[1] * c[2] - b[2] * c[1]) - a[1] * (b[0] * c[2] - b[2] * c[0])
                       + a[2] * (b[0] * c[1] - b[1] * c[0])) / 6
        points += verts
        materials.add(prim.get("material"))
    low, high = [min(p[i] for p in points) for i in range(3)], [max(p[i] for p in points) for i in range(3)]
    world = [apply(m, p) for p in points]
    colour, glow = None, False
    if len(materials) == 1 and None not in materials:
        material = pick(doc.get("materials"), next(iter(materials)), "material")
        pbr = material.get("pbrMetallicRoughness") or {}
        emissive = numbers(material.get("emissiveFactor"), 3, (0, 0, 0))
        base = numbers(pbr.get("baseColorFactor"), 4, (1, 1, 1, 1))
        glow = max(emissive) > 0.01
        # Glow materials are often a black base with a coloured emission.
        linear = emissive if glow and max(base[:3]) < 0.05 else base[:3]
        colour = "".join(f"{round(255 * (12.92 * v if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055)):02X}"
                         for v in (min(max(c, 0), 1) for c in linear))
    axis = [math.sqrt(sum(m[r][c] ** 2 for r in range(3))) for c in range(3)]
    det = sum(m[0][i] * (m[1][(i + 1) % 3] * m[2][(i + 2) % 3] - m[1][(i + 2) % 3] * m[2][(i + 1) % 3]) for i in range(3))
    turned = any(abs(m[r][c]) > 0.001 * max(axis[c], 1e-9) for r in range(3) for c in range(3) if r != c)
    return {"tris": tris, "materials": len(materials), "centre": apply(m, [(l + h) / 2 for l, h in zip(low, high)]),
            "size": [(h - l) * a for l, h, a in zip(low, high, axis)],
            "low": [min(p[i] for p in world) for i in range(3)], "high": [max(p[i] for p in world) for i in range(3)],
            "volume": volume * (1 if det > 0 else -1), "colour": colour, "glow": glow, "turned": turned}


def split_name(name, assets):
    clean = re.sub(r"\.\d{3}$", "", name)
    for asset in sorted(assets, key=len, reverse=True):
        if clean == asset:
            return asset, "Main"
        if clean.startswith(asset + "_") and NAME.fullmatch(clean[len(asset) + 1:]):
            return asset, clean[len(asset) + 1:]
    return None, None


def read_parts(path, assets):
    doc, blob = load_glb(path)
    if doc.get("extensionsRequired"):
        raise Bad(f"needs extensions {show(doc['extensionsRequired'])}")
    nodes = doc.get("nodes") or []
    if not isinstance(nodes, list) or len(nodes) > MAX_NODES:
        raise Bad("has a bad or huge node list")
    found, problems, seen = {}, [], set()
    scene = pick(doc.get("scenes"), doc.get("scene", 0), "scene")
    identity = [[float(i == j) for j in range(4)] for i in range(4)]
    stack = [(i, identity) for i in (scene.get("nodes") or [])]
    while stack:
        index, parent = stack.pop()
        node = pick(nodes, index, "node")
        if index in seen:
            raise Bad("has a node used twice")
        seen.add(index)
        matrix = mul(parent, node_matrix(node))
        stack += [(child, matrix) for child in (node.get("children") or [])]
        if "mesh" not in node:
            continue
        name = str(node.get("name", ""))
        asset, part = split_name(name, assets)
        if not asset:
            problems.append(f"{path.name}: object {show(name)} does not belong to a known asset")
        elif part in found.setdefault(asset, {}):
            problems.append(f"{path.name}: {asset} has two parts called {part}")
        else:
            try:
                found[asset][part] = measure(doc, blob, pick(doc.get("meshes"), node["mesh"], "mesh"), matrix)
            except Bad as err:
                problems.append(f"{path.name}: {asset}_{part}: {err}")
    extras = [k for k in ("images", "skins", "animations") if doc.get(k)]
    return found, problems, extras


# --- MANIFEST: its exact key names were not specified, so accept near matches --
def key(text):
    return re.sub(r"[^a-z0-9]", "", str(text).lower())


def get(record, *names):
    lookup = {key(k): v for k, v in record.items()}
    return next((lookup[n] for n in names if n in lookup), None)


def vector(value):
    if isinstance(value, dict):
        value = [get(value, axis) for axis in "xyz"]
    try:
        return numbers(value, 3)
    except Bad:
        return None


def named(value):
    """A list of records, or a dict of name -> record, as (name, record) pairs."""
    if isinstance(value, dict):
        return [(str(k), v) for k, v in value.items() if isinstance(v, dict)]
    if isinstance(value, list):
        return [(None, v) for v in value if isinstance(v, dict)]
    return []


def read_manifest(path):
    if path.stat().st_size > 4 * 2**20:
        raise Bad("is too big")
    try:
        doc = json.loads(path.read_text(encoding="utf-8-sig"))
    except (ValueError, RecursionError):
        raise Bad("is not valid JSON")
    known = {key(a): a for a in PETS + EGGS + PROPS}
    assets, stack, steps = {}, named([doc] if isinstance(doc, dict) else doc), 0
    while stack and steps < 20000:
        steps += 1
        label, record = stack.pop()
        names = [label, get(record, "filename", "file"), get(record, "name", "id", "asset", "key"), get(record, "displayname")]
        asset = next((known[key(n)] for n in names if n is not None and key(n) in known), None)
        parts = get(record, "parts", "meshes", "objects")
        if asset and parts is not None:
            table = {}
            for part_label, part in named(parts):
                name = str(part_label if part_label is not None else get(part, "name", "part", "id"))
                name = name[len(asset) + 1:] if name.startswith(asset + "_") else "Main" if name == asset else name
                hexed = str(get(part, "hex", "colorhex", "colourhex", "srgbhex", "color", "colour", "colorsrgb") or "").lstrip("#")
                table[name] = {"tris": get(part, "triangles", "tris", "trianglecount", "tricount"),
                               "colour": hexed.upper() if re.fullmatch(r"[0-9A-Fa-f]{6}", hexed) else None,
                               "glow": get(part, "glow", "glows", "emissive", "isglow"),
                               "follows": get(part, "follows"),
                               "centre": vector(get(part, "centre", "center", "centrerel", "centerrel", "offset")),
                               "size": vector(get(part, "size", "dimensions")), "pivot": vector(get(part, "pivot"))}
            assets[asset] = {"grid": vector(get(record, "gridposition", "grid", "gridpos", "position", "origin", "location")), "parts": table}
        else:
            stack += [(k, v) for k, v in record.items() if isinstance(v, dict)]
            stack += [pair for v in record.values() if isinstance(v, list) for pair in named(v)]
    return assets


def gap(a, b):
    return max(abs(x - y) for x, y in zip(a, b))


# --- CHECKS ------------------------------------------------------------------
def check(folder):
    data = {}
    try:
        manifest = read_manifest(folder / "manifest.json")
        say("PASS", f"manifest.json is readable ({len(manifest)} assets)")
    except (Bad, OSError) as err:
        say("FAIL", f"manifest.json {err}")
        manifest = {}
    for kind, (filename, assets, budget) in KINDS.items():
        print(f"\n{kind}")
        try:
            found, problems, extras = read_parts(folder / filename, assets)
        except (Bad, OSError, OverflowError, TypeError, AttributeError, ValueError) as err:
            say("FAIL", f"{filename} {err}")
            continue
        verdict(problems, f"{filename}: every object is readable and has a known name")
        verdict([f"{filename} contains {e}" for e in extras], f"{filename}: no images, rigs or animations", "WARN")
        verdict([f"{a} is missing" for a in assets if a not in found], f"all {len(assets)} assets are there")

        names, budgets, looks, shape = [], [], [], []
        for asset, parts in found.items():
            have = set(parts)
            if kind == "Pets":
                names += [f"{asset}: part {show(p)} is not in the brief" for p in have - PET_PARTS]
                names += [f"{asset}: {p} is missing" for p in ("Body", "Head") if p not in have]
            elif kind == "Eggs":
                want = SHARDS if asset == "EggShards" else {"Shell"}
                names += [f"{asset}: {p} is missing" for p in sorted(want - have)]
                names += [f"{asset}: part {show(p)} is not in the brief" for p in have - want - ({"Glow"} if asset != "EggShards" else set())]
            total = sum(p["tris"] for p in parts.values())
            if total > budget:
                budgets.append(f"{asset} has {total} triangles (limit {budget})")
            budgets += [f"{asset}_{n} has {p['tris']} triangles (limit {MAX_MESH_TRIS})" for n, p in parts.items() if p["tris"] > MAX_MESH_TRIS]
            looks += [f"{asset}_{n} has {p['materials']} materials or none, so Roblox may split or grey it" for n, p in parts.items() if p["colour"] is None]
            shape += [f"{asset}_{n} may be inside out" for n, p in parts.items() if p["volume"] < 0]
            shape += [f"{asset}_{n} has an unapplied rotation" for n, p in parts.items() if p["turned"]]
        verdict(names, "part names match the brief")
        verdict(budgets, "triangle counts are within budget")
        verdict(looks, "one flat colour per part", "WARN")
        verdict(shape, "normals and rotations look right", "WARN")

        agree, sizes = [], []
        for asset, parts in found.items():
            entry = manifest.get(asset)
            if not entry or not entry["grid"]:
                agree.append(f"{asset}: no manifest entry with a grid position")
                continue
            table = entry["parts"]
            agree += [f"{asset}: {show(n)} is in {where} only" for where, names in
                      (("the GLB", set(parts) - set(table)), ("the manifest", set(table) - set(parts))) for n in sorted(names)]
            both = [n for n in parts if n in table and table[n]["centre"]]
            if not both:
                agree.append(f"{asset}: the manifest gives no part centres")
                continue
            # The grid position may be in Blender axes instead of Roblox axes.
            x, y, z = entry["grid"]

            def error(grid, both=both, parts=parts, table=table):
                return max(gap([c - g for c, g in zip(parts[n]["centre"], grid)], table[n]["centre"]) for n in both)
            grid = min(([x, y, z], [x, z, -y]), key=error)
            if error(grid) > 0.1:
                agree.append(f"{asset}: part centres are up to {error(grid):.2f} studs off the manifest")
            out = {}
            for name, part in parts.items():
                listed = table.get(name, {})
                centre = [c - g for c, g in zip(part["centre"], grid)]
                if listed.get("tris") != part["tris"]:
                    agree.append(f"{asset}_{name}: {part['tris']} triangles, manifest says {show(listed.get('tris'))}")
                if listed.get("size") and gap(listed["size"], part["size"]) > 0.1 and not part["turned"]:
                    agree.append(f"{asset}_{name}: size differs from the manifest")
                if not listed.get("pivot"):
                    agree.append(f"{asset}_{name}: no pivot in the manifest")
                colour = listed.get("colour") or part["colour"]
                if not colour:
                    agree.append(f"{asset}_{name}: no colour anywhere")
                glow = listed.get("glow")
                out[name] = {"World": part["centre"], "Offset": centre, "Size": part["size"], "Pivot": listed.get("pivot") or centre,
                             "Color": colour or "FFFFFF", "Glow": glow if isinstance(glow, bool) else part["glow"] or name == "Glow",
                             "OnHead": listed.get("follows") == "Head"}
            data.setdefault(kind, {})[asset] = out

            low = [min(p["low"][i] for p in parts.values()) - grid[i] for i in range(3)]
            high = [max(p["high"][i] for p in parts.values()) - grid[i] for i in range(3)]
            tall, wide = high[1] - low[1], high[0] - low[0]
            if kind == "Pets":
                if abs(low[1] + 1.9) > 0.25:
                    sizes.append(f"{asset}: lowest point is y = {low[1]:.2f}, not -1.9")
                if not 4 <= tall <= 8 or wide > 12:
                    sizes.append(f"{asset}: is {wide:.1f} wide and {tall:.1f} tall")
                front = next((n for n in ("Beak", "Eyes", "Head") if n in out), None)
                if front and "Body" in out and out[front]["Offset"][2] >= out["Body"]["Offset"][2]:
                    sizes.append(f"{asset}: {front} is behind the body, so it may face backwards")
                sizes += [f"{asset}: {p}L/{p}R are swapped" for p in ("Ear", "Wing", "Foot")
                          if p + "L" in out and p + "R" in out and out[p + "L"]["Offset"][0] >= out[p + "R"]["Offset"][0]]
            elif kind == "Eggs" and (abs(tall - 4.4) > 0.8 or abs(wide - 3.4) > 0.8):
                sizes.append(f"{asset}: is {wide:.1f} wide and {tall:.1f} tall, not about 3.4 x 4.4")
            elif kind == "Props" and abs(low[1]) > 0.25:
                sizes.append(f"{asset}: bottom is at y = {low[1]:.2f}, not 0")
        verdict(agree, "manifest and GLB agree")
        verdict(sizes, "sizes, origins and facing match the brief", "WARN")
    return data


def write_data(data, path):
    """Only checked names, finite numbers and hex colours are written."""
    def vec(v):
        return "{" + ",".join(f"{x:.4f}" for x in v) + "}"
    lines = ["-- Generated by tools/check_assets.py. Vectors are in studs, Roblox axes.", "return {"]
    for kind, assets in data.items():
        lines.append(f"{kind} = {{")
        for asset, parts in assets.items():
            lines.append(f"{asset} = {{")
            for name, p in parts.items():
                assert NAME.fullmatch(name) and re.fullmatch(r"[0-9A-F]{6}", p["Color"])
                lines.append(f'["{name}"] = {{World={vec(p["World"])},Offset={vec(p["Offset"])},Size={vec(p["Size"])},'
                             f'Pivot={vec(p["Pivot"])},Color="{p["Color"]}",Glow={"true" if p["Glow"] else "false"},OnHead={"true" if p["OnHead"] else "false"}}},')
            lines.append("},")
        lines.append("},")
    path.write_text("\n".join(lines + ["}", ""]), encoding="utf-8")


def main(args):
    folder = pathlib.Path(args[0])
    if not (folder / "pets.glb").is_file():
        inner = [p.parent for p in folder.glob("*/pets.glb")]
        folder = inner[0] if len(inner) == 1 else folder
    print(f"Checking {folder}")
    data = check(folder)
    print(f"\n{COUNTS['PASS']} passed, {COUNTS['WARN']} warnings, {COUNTS['FAIL']} failed")
    if len(args) > 1:
        if COUNTS["FAIL"]:
            print("Import data not written because of the failures")
        else:
            write_data(data, pathlib.Path(args[1]))
            print(f"Wrote {args[1]}")
    return 1 if COUNTS["FAIL"] else 0


if __name__ == "__main__":
    if len(sys.argv) not in (2, 3):
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1:]))
