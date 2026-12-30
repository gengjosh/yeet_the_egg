"""Packs src/ into YeetAnEgg.rbxlx, which Roblox Studio opens directly.

Usage: python build_place.py [output.rbxlx]
Note: this writes a fresh place, so edits made inside Studio are not kept.
The map isn't stored here; MapBuilder generates it.
"""
import itertools
import pathlib
import sys
import xml.etree.ElementTree as ET
from xml.sax.saxutils import escape

HERE = pathlib.Path(__file__).resolve().parent
SRC = HERE / "src"
OUT = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else HERE / "YeetAnEgg.rbxlx"
ids = itertools.count(1)


def item(cls, name, children="", props=""):
    return (f'<Item class="{cls}" referent="RBX{next(ids)}"><Properties>'
            f'<string name="Name">{escape(name)}</string>{props}</Properties>{children}</Item>\n')


def script(path):
    name = path.name
    for suffix, cls in ((".server.luau", "Script"), (".client.luau", "LocalScript"), (".luau", "ModuleScript")):
        if name.endswith(suffix):
            source = path.read_text(encoding="utf-8")
            body = "".join(f"<![CDATA[{part}]]>" for part in [source.replace("]]>", "]]]]><![CDATA[>")])
            return item(cls, name[: -len(suffix)], props=f'<ProtectedString name="Source">{body}</ProtectedString>')
    raise ValueError(f"Unexpected file {path}")


def scripts(folder):
    return "".join(script(p) for p in sorted((SRC / folder).glob("*.luau")))


EVENTS = ["ChargeStart", "ChargeRelease", "Launch", "Explode", "RevealDone", "Announce", "Rep", "Notify", "Pets", "SetSetting", "Intro"]
FUNCTIONS = ["Purchase", "Dev", "Creature"]
remotes = "".join(item("RemoteEvent", n) for n in EVENTS) + "".join(item("RemoteFunction", n) for n in FUNCTIONS)

# Without these, Studio treats the file as a very old place and falls back to
# legacy lighting and chat.
LIGHTING = """<token name="Technology">3</token><token name="LightingStyle">0</token>
<bool name="GlobalShadows">true</bool><float name="Brightness">2.2</float>
<float name="EnvironmentDiffuseScale">1</float><float name="EnvironmentSpecularScale">1</float>
<float name="ShadowSoftness">0.2</float><float name="ExposureCompensation">0</float>"""

# The stud pattern on every creature, pad and prop. The images come from
# tools/models/sculpt.py; the ids are what Roblox gave them on upload.
STUD_COLOR, STUD_NORMAL = "120385720247730", "99779075224486"
content = lambda name, i: f'<Content name="{name}"><uri>rbxassetid://{i}</uri></Content>'
# Stud4, Stud8 and Stud16 are the same pattern, larger, for the giant creatures.
STUD = "".join(item("MaterialVariant", "Stud" + (str(k) if k > 1 else ""), props='<token name="BaseMaterial">272</token>'
               f'<float name="StudsPerTile">{2 * k}</float>' + content("ColorMapContent", STUD_COLOR) + content("NormalMapContent", STUD_NORMAL))
               for k in (1, 4, 8, 16))

# Blender models imported in Studio, saved by tools/extract_assets.py.
ASSETS = HERE / "assets" / "Assets.rbxmx"
assets = shared = ""
if ASSETS.exists():
    model = ET.parse(ASSETS).getroot()
    assets = ET.tostring(model.find("Item"), encoding="unicode")
    strings = model.find("SharedStrings")
    shared = ET.tostring(strings, encoding="unicode") if strings is not None else ""

place = "".join([
    item("Workspace", "Workspace", props='<bool name="StreamingEnabled">true</bool>'
         '<int name="StreamingMinRadius">256</int><int name="StreamingTargetRadius">1024</int>'),
    item("Lighting", "Lighting", item("Sky", "Sky"), LIGHTING),
    item("MaterialService", "MaterialService", STUD),
    item("TextChatService", "TextChatService", props='<token name="ChatVersion">1</token>'),
    item("ReplicatedStorage", "ReplicatedStorage",
         item("Folder", "Modules", scripts("ReplicatedStorage/Modules")) + item("Folder", "Remotes", remotes) + assets),
    item("ServerScriptService", "ServerScriptService", scripts("ServerScriptService")),
    item("StarterPlayer", "StarterPlayer",
         item("StarterPlayerScripts", "StarterPlayerScripts", scripts("StarterPlayer/StarterPlayerScripts"))),
])
OUT.write_text(f'<roblox version="4">\n{place}{shared}</roblox>\n', encoding="utf-8")
print(f"Wrote {OUT} ({OUT.stat().st_size // 1024} KB)")
