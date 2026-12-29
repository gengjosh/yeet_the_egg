"""Safely extracts yeet_assets.zip. Nothing is written unless every entry passes.

Usage: python -I tools/unpack_assets.py <yeet_assets.zip> <new or empty folder>
"""
import pathlib
import re
import stat
import sys
import zipfile

ALLOWED = {".glb": 20 * 2**20, ".json": 4 * 2**20, ".py": 2 * 2**20, ".png": 15 * 2**20,
           ".jpg": 15 * 2**20, ".md": 2**20, ".txt": 2**20}
MAX_ENTRIES = 200
MAX_TOTAL = 200 * 2**20
SAFE_PART = re.compile(r"[A-Za-z0-9_\- ().]{1,80}")
RESERVED = re.compile(r"(con|prn|aux|nul|com\d|lpt\d)(\..*)?", re.I)


def problem(info):
    """Why this entry is unsafe, or None."""
    name = info.orig_filename  # before zipfile cleans it up
    if "\\" in name or ":" in name or "\0" in name or name.startswith("/"):
        return "unsafe path"
    for part in name.rstrip("/").split("/"):
        if part in ("", ".", "..") or not SAFE_PART.fullmatch(part) or part[-1] in ". " or RESERVED.fullmatch(part):
            return "unsafe path"
    mode = info.external_attr >> 16
    if stat.S_IFMT(mode) not in (0, stat.S_IFREG, stat.S_IFDIR):
        return "link or special file"
    if info.is_dir():
        return None
    if info.flag_bits & 1:
        return "encrypted"
    limit = ALLOWED.get(pathlib.PurePosixPath(name).suffix.lower())
    if limit is None:
        return "unexpected file type"
    if info.file_size > limit:
        return f"too big ({info.file_size} bytes)"
    return None


def main(archive, target):
    target = pathlib.Path(target)
    if target.exists() and (not target.is_dir() or any(target.iterdir())):
        sys.exit(f"FAIL  {target} already exists and is not an empty folder")
    try:
        with zipfile.ZipFile(archive) as z:
            entries = z.infolist()
            bad = [f"{i.orig_filename!r}: {why}" for i in entries if (why := problem(i))]
            if len(entries) > MAX_ENTRIES:
                bad.append(f"{len(entries)} entries (limit {MAX_ENTRIES})")
            if sum(i.file_size for i in entries) > MAX_TOTAL:
                bad.append("too big in total")
            files = [i for i in entries if not i.is_dir()]
            if len({i.filename.lower() for i in files}) != len(files):
                bad.append("two entries share a name")
            if bad:
                sys.exit("FAIL  nothing extracted\n  " + "\n  ".join(bad))
            target.mkdir(parents=True, exist_ok=True)
            for info in files:
                out = target.joinpath(*info.filename.split("/"))
                out.parent.mkdir(parents=True, exist_ok=True)
                # zipfile stops at the declared size and checks the CRC.
                with z.open(info) as src, open(out, "xb") as dst:
                    while chunk := src.read(2**20):
                        dst.write(chunk)
                print(f"  {info.filename} ({info.file_size // 1024} KB)")
    except (zipfile.BadZipFile, OSError, NotImplementedError, EOFError, RuntimeError) as err:
        sys.exit(f"FAIL  {err}")
    print(f"PASS  extracted {len(files)} files to {target.resolve()}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
