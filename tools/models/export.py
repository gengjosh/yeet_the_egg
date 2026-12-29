"""Exports sculpted models as one FBX plus the data import_assets.luau needs.

Usage: python tools/models/export.py chick | launch_pad | pets | ...
Writes assets/<name>/<name>.fbx and assets/<name>/<name>_data.luau
"pets" is every tools/models/pet_*.py in one file; "new_pets" only those that aren't in
assets/Assets.rbxmx yet, so finished ones needn't be uploaded again.
"""
import importlib
import pathlib
import sys

import numpy as np

from pet_kit import limb_of
from fbx import write_fbx

ROOT = pathlib.Path(__file__).resolve().parents[2]
# Meshes that move together with another one.
JOINTS = {"WingMidR": "WingR", "WingTipR": "WingR", "WingMidL": "WingL", "WingTipL": "WingL", "TailLow": "Tail"}


def assets_of(name):
    """(kind, {asset: meshes}) of a model file."""
    if name in ("pets", "new_pets"):
        files = sorted(p.stem for p in pathlib.Path(__file__).parent.glob("pet_*.py") if p.stem != "pet_kit")
        models = [importlib.import_module(f) for f in files]
        built = {m.NAME.replace(" ", "").replace("_", ""): m.build for m in models}
        if name == "new_pets":
            done = (ROOT / "assets" / "Assets.rbxmx").read_text(encoding="utf-8")
            built = {k: b for k, b in built.items() if f'"Name">{k}<' not in done}
        return "Pets", {k: b() for k, b in built.items()}
    model = importlib.import_module(name)
    if name == "chick":
        return "Pets", {"YolkChick": model.build()}
    if name == "launch_pad":
        return "Pads", {"LaunchPad": model.build_base(), "Catapult": model.build_catapult()}
    if name == "training_pad":
        return "Pads", {"TrainingPad": model.build()}
    prefix = "".join(w.title() for w in name.split("_"))
    return "Scenery", {prefix + key: meshes for key, meshes in model.build_all().items()}


def lua(value):
    if isinstance(value, bool):
        return str(value).lower()
    if isinstance(value, str):
        return f'"{value}"'
    return "{ " + ", ".join(f"{x:.4f}" for x in value) + " }"


def export(name):
    kind, assets = assets_of(name)
    out, x, lines = [], 0., []
    for asset, meshes in assets.items():
        points = np.concatenate([np.array(m.tris).reshape(-1, 3) for m in meshes])
        shift = np.array([x - points[:, 0].min(), 0, 0])  # side by side in the file
        x += np.ptp(points[:, 0]) + 5
        # A pet turns around the middle of its body, everything else stands on y=0.
        body = next((np.array(m.tris).reshape(-1, 3) for m in meshes if kind == "Pets" and m.name == "Body"), None)
        origin = np.array([0, 0 if body is None else (body[:, 1].min() + body[:, 1].max()) / 2, 0])
        lines.append(f"\t\t{asset} = {{")
        for m in meshes:
            tris = np.array(m.tris)
            low, high = tris.reshape(-1, 3).min(0), tris.reshape(-1, 3).max(0)
            centre = (low + high) / 2
            copy = type(m)(f"{asset}_{m.name}", m.color, m.material)
            copy.tris = [t + shift for t in tris]
            out.append(copy)
            info = {"World": centre + shift, "Size": high - low, "Offset": centre - origin, "Pivot": (centre if m.pivot is None else m.pivot) - origin,
                    "Color": "%02X%02X%02X" % tuple(int(c) for c in m.color), "Glow": m.material == "Neon", "OnHead": bool(m.on_head),
                    "Stud": m.material == "Stud", "Eye": kind == "Pets" and m.material == "Gloss", "Moves": m.pivot is not None}
            joint = JOINTS.get(m.name) or (kind == "Pets" and limb_of(m.name))
            if joint:
                info["Joint"] = joint
            lines.append(f"\t\t\t{m.name} = {{ " + ", ".join(f"{k} = {lua(v)}" for k, v in info.items()) + " },")
        lines.append("\t\t},")
    # Simple invisible boxes to walk on; the detailed meshes never collide.
    boxes = {}
    for attribute, asset in (("COLLISION", next(iter(assets))), ("CATAPULT_COLLISION", "Catapult")):
        found = kind != "Pets" and getattr(importlib.import_module(name), attribute, None)
        if found:
            boxes[asset] = found
    colliders = "".join(f"\t\t{a} = {{\n" + "".join(f"\t\t\t{{ At = {lua(at)}, Size = {lua(size)} }},\n" for at, size in b) + "\t\t},\n" for a, b in boxes.items())
    folder = ROOT / "assets" / name
    folder.mkdir(parents=True, exist_ok=True)
    write_fbx(str(folder / f"{name}.fbx"), name, out)
    (folder / f"{name}_data.luau").write_text("return {\n\t" + kind + " = {\n" + "\n".join(lines) + "\n\t},\n\tColliders = {\n" + colliders + "\t},\n}\n", encoding="utf-8", newline="\n")
    print(f"{name}: {len(assets)} assets, {len(out)} meshes, {sum(len(m.tris) for m in out)} triangles")


if __name__ == "__main__":
    for name in sys.argv[1:]:
        export(name)
