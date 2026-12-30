"""Simulates players with the game's real configs. Nothing is copied: the numbers come from src/.

Usage: python tools/sim/run.py [--config-from GIT_REF] [--players 1000] [--what table|blockers|gaps|check] [--luau PATH]
Needs luau.exe (github.com/luau-lang/luau); give its path with --luau or the LUAU variable.
"""
import argparse
import concurrent.futures as cf
import os
import pathlib
import re
import subprocess
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[1]
MODULES = "src/ReplicatedStorage/Modules/"
# Just enough of Roblox for the config files to load outside it.
STUBS = """
local function any() return setmetatable({}, { __index = function() return any() end }) end
local Color3: any = { fromRGB = function() return {} end, new = function() return {} end }
local Enum: any = setmetatable({}, { __index = function() return setmetatable({}, { __index = function() return 0 end }) end })
local Vector3: any = { new = function(x, y, z) return { X = x, Y = y, Z = z } end }
local workspace: any = nil
"""


def source(name, ref):
    if ref:
        done = subprocess.run(["git", "show", f"{ref}:{MODULES}{name}.luau"], cwd=ROOT, capture_output=True, encoding="utf-8")
        return done.stdout if done.returncode == 0 else None
    path = ROOT / MODULES / f"{name}.luau"
    return path.read_text(encoding="utf-8") if path.exists() else None


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("--config-from")
    ask.add_argument("--players", type=int, default=1000)
    ask.add_argument("--what", default="table")
    ask.add_argument("--luau", default=os.environ.get("LUAU", "luau"))
    args = ask.parse_args()
    with tempfile.TemporaryDirectory() as folder:
        out = pathlib.Path(folder)
        for name in ("GameConfig", "Balance"):
            text = source(name, args.config_from)
            if text:
                text = text.replace("--!strict", "")
                text = re.sub(r"local GameConfig = \{\}", "local GameConfig: any = {}", text)
                text = re.sub(r"local Balance = require.*", 'local Balance: any = require("./Balance")', text)
                (out / f"{name}.luau").write_text(STUBS + text, encoding="utf-8")
        # Older versions kept the guarantees in GameConfig itself.
        hidden = ROOT / "src/ServerScriptService/HiddenLuck.luau"
        text = 'return require("./GameConfig")'
        if not args.config_from and hidden.exists():
            text = hidden.read_text(encoding="utf-8").replace("--!strict", "")
            text = re.sub(r"local ReplicatedStorage = .*\n", "", text)
            text = re.sub(r"local GameConfig: any = require.*", 'local GameConfig: any = require("./GameConfig")', text)
        (out / "HiddenLuck.luau").write_text(text, encoding="utf-8")
        if args.what == "check":
            (out / "check.luau").write_text((HERE / "check.luau").read_text(encoding="utf-8"), encoding="utf-8")
            done = subprocess.run([args.luau, "check.luau"], cwd=out, capture_output=True, encoding="utf-8")
            print(done.stdout + done.stderr)
            return
        (out / "sim.luau").write_text((HERE / "sim.luau").read_text(encoding="utf-8"), encoding="utf-8")

        def run(job):
            done = subprocess.run([args.luau, "sim.luau", "-a", *map(str, job)], cwd=out, capture_output=True, encoding="utf-8")
            return done.stdout + done.stderr

        kinds = ["unlucky", "average", "lucky", "casual"]
        if args.what == "blockers":
            jobs = [("average", args.players, "biomes", change) for change in ("none", "distance", "money", "luck")]
        elif args.what == "gaps":
            jobs = [(kind, args.players, "gaps", "none") for kind in kinds]
        else:
            jobs = [(kind, args.players, "biomes", "none") for kind in kinds]
        with cf.ThreadPoolExecutor(4) as pool:
            for job, text in zip(jobs, pool.map(run, jobs)):
                print(f"== {job[0]}" + (f", {job[3]} doubled" if job[3] != "none" else ""))
                print(text)


main()
