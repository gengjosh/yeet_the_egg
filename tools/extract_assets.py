"""Copies ReplicatedStorage.Assets out of a saved place, so repacking can keep it.

Usage: python tools/extract_assets.py <saved place.rbxlx> <Assets.rbxmx>
"""
import pathlib
import sys
import xml.etree.ElementTree as ET


def name_of(item):
    return next((p.text for p in item.findall("Properties/string") if p.get("name") == "Name"), None)


def main(place, out):
    root = ET.parse(place).getroot()
    storage = next(i for i in root.findall("Item") if i.get("class") == "ReplicatedStorage")
    assets = [i for i in storage.findall("Item") if name_of(i) == "Assets"]
    if len(assets) != 1:
        sys.exit(f"FAIL  found {len(assets)} Assets folders in ReplicatedStorage")
    # New ids, so they can't clash with the ones build_place.py hands out.
    ids = {}
    for item in assets[0].iter("Item"):
        ids[item.get("referent")] = f"ASSET{len(ids) + 1}"
        item.set("referent", ids[item.get("referent")])
    for ref in assets[0].iter("Ref"):
        ref.text = ids.get(ref.text, "null")
    used = {s.text.strip() for s in assets[0].iter("SharedString") if s.text}
    model = ET.Element("roblox", version="4")
    model.append(assets[0])
    shared = ET.SubElement(model, "SharedStrings")
    shared.extend(s for s in root.findall("SharedStrings/SharedString") if s.get("md5") in used)
    if len(shared) != len(used):
        sys.exit("FAIL  the place is missing some shared data")
    out = pathlib.Path(out)
    out.parent.mkdir(parents=True, exist_ok=True)
    ET.ElementTree(model).write(out, encoding="utf-8")
    meshes = sum(i.get("class") == "MeshPart" for i in assets[0].iter("Item"))
    print(f"PASS  {meshes} mesh parts written to {out}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
