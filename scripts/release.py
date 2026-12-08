#!/usr/bin/env python3
"""Release helpers (REL-01).

  check VERSION   the plugin table version, the newest CHANGELOG release and
                  plugins.json are VERSION, and plugins.json hashes this tree's record
  build DIR       write DIR/LOTJ-Companion-<version>.zip, its .sha256 and the
                  repository record LOTJ-Companion-<version>.json
  index           rewrite plugins.json, the MudForge plugin repository index
  notes VERSION   print that version's CHANGELOG section

plugins.json is what MudForge's Plugin Manager -> Repositories reads when a player
adds https://github.com/maxjonata/LotJ-MudForge-Plugin (MudForge guide 16.6). Its
listing points at the release asset LOTJ-Companion-<version>.json: a plugin record
with the main script in "script" and the module files in "files" (path -> source),
because a repository listing is a .lua or a .json record, never a ZIP.
"""

import argparse
import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import build_preview_zip  # noqa: E402

VERSION = re.compile(r'^\s*version\s*=\s*"(\d+\.\d+\.\d+)"', re.M)
RELEASE = re.compile(r"^## \[(\d+\.\d+\.\d+)\]", re.M)
DATED = re.compile(r"^## \[(\d+\.\d+\.\d+)\] - (\d{4}-\d{2}-\d{2})", re.M)
FIELD = re.compile(r'^\s*(id|name|author|description)\s*=\s*"([^"]*)"', re.M)
REPO = "maxjonata/LotJ-MudForge-Plugin"
INDEX = "plugins.json"
LISTING_ID = "lotj"  # MudForge keys installs on it: never change it
CATEGORY = "ui-enhancement"


def plugin_version(root: Path = ROOT) -> str:
    match = VERSION.search((root / "src/lotj.lua").read_text(encoding="utf-8"))
    if not match:
        raise ValueError("src/lotj.lua has no plugin version")
    return match.group(1)


def changelog(root: Path = ROOT) -> str:
    return (root / "CHANGELOG.md").read_text(encoding="utf-8")


def notes(version: str, root: Path = ROOT) -> str:
    text = changelog(root)
    heads = list(RELEASE.finditer(text))
    for index, head in enumerate(heads):
        if head.group(1) == version:
            end = heads[index + 1].start() if index + 1 < len(heads) else len(text)
            body = text[head.end():end].split("\n", 1)
            return (body[1] if len(body) > 1 else "").strip() + "\n"
    raise ValueError(f"CHANGELOG.md has no release {version}")


def metadata(root: Path = ROOT) -> dict:
    """The plugin table's id, name, author and description, and its version."""
    text = (root / "src/lotj.lua").read_text(encoding="utf-8")
    table = text[:text.index("}")] if "}" in text else text
    meta = dict(FIELD.findall(table))
    meta["version"] = plugin_version(root)
    return meta


def record_name(version: str) -> str:
    return f"LOTJ-Companion-{version}.json"


def record(root: Path = ROOT) -> bytes:
    """The MudForge plugin record a repository listing downloads (guide 16.4, 16.6).

    Line ends are LF whatever the checkout, so the bytes and their hash are the
    same on Windows and on the release runner."""
    meta = metadata(root)
    files = build_preview_zip.plugin_files(root)
    main = f"{build_preview_zip.NAME}.lua"
    prefix = f"{build_preview_zip.NAME}/"

    def text(data: bytes) -> str:
        return data.decode("utf-8").replace("\r\n", "\n")

    body = {
        "id": LISTING_ID,
        "name": meta["name"],
        "version": meta["version"],
        "author": meta["author"],
        "description": meta["description"],
        "category": CATEGORY,
        "script": text(files.pop(main)),
        "files": {name[len(prefix):]: text(data) for name, data in sorted(files.items())},
    }
    return (json.dumps(body, ensure_ascii=False, indent=1) + "\n").encode("utf-8")


def release_date(version: str, root: Path = ROOT) -> str:
    for found, date in DATED.findall(changelog(root)):
        if found == version:
            return f"{date}T00:00:00.000Z"
    raise ValueError(f"CHANGELOG.md has no dated release {version}")


def index(root: Path = ROOT) -> dict:
    """plugins.json for this tree: one listing pointing at the release's record."""
    meta = metadata(root)
    version = meta["version"]
    data = record(root)
    return {
        "schemaVersion": 1,
        "name": "LOTJ Companion",
        "description": "MudForge plugins for Legends of the Jedi.",
        "plugins": [{
            "id": LISTING_ID,
            "name": meta["name"],
            "version": version,
            "author": meta["author"],
            "description": meta["description"],
            "category": CATEGORY,
            "tags": ["lotj", "legends-of-the-jedi", "star-wars", "space", "hud"],
            "downloadUrl": f"https://github.com/{REPO}/releases/download/v{version}/{record_name(version)}",
            "format": "json",
            "sha256": hashlib.sha256(data).hexdigest(),
            "size": len(data),
            "license": "MIT",
            "lastUpdated": release_date(version, root),
        }],
    }


def index_text(root: Path = ROOT) -> str:
    return json.dumps(index(root), indent=2) + "\n"


def write_index(root: Path = ROOT) -> Path:
    path = root / INDEX
    path.write_text(index_text(root), encoding="utf-8", newline="\n")
    return path


def check_index(root: Path = ROOT, hashes: bool = True) -> None:
    """plugins.json matches the plugin table; with hashes, also this tree's record."""
    path = root / INDEX
    if not path.exists():
        raise ValueError(f"{INDEX} is missing: run python3 scripts/release.py index")
    found = json.loads(path.read_text(encoding="utf-8"))
    if hashes:
        if found != index(root):
            raise ValueError(f"{INDEX} is out of date: run python3 scripts/release.py index")
        return
    # Between releases plugins.json keeps naming the last release's record and its
    # hash; only a version bump in src/lotj.lua makes it stale.
    version = plugin_version(root)
    listings = found.get("plugins") if isinstance(found, dict) else None
    listing = listings[0] if isinstance(listings, list) and len(listings) == 1 else {}
    url = f"https://github.com/{REPO}/releases/download/v{version}/{record_name(version)}"
    if (listing.get("id"), listing.get("version"), listing.get("downloadUrl")) != (LISTING_ID, version, url):
        raise ValueError(f"{INDEX} does not list version {version}: run python3 scripts/release.py index")


def check(version: str, root: Path = ROOT, repository: bool = True) -> None:
    found = plugin_version(root)
    if found != version:
        raise ValueError(f"plugin version is {found}, expected {version}")
    heads = RELEASE.findall(changelog(root))
    if not heads or heads[0] != version:
        raise ValueError(f"the newest CHANGELOG.md release must be {version}")
    if repository:
        check_index(root)


def build(out: Path, root: Path = ROOT) -> Path:
    out.mkdir(parents=True, exist_ok=True)
    version = plugin_version(root)
    archive = out / f"LOTJ-Companion-{version}.zip"
    build_preview_zip.build(archive)
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    (out / (archive.name + ".sha256")).write_text(f"{digest}  {archive.name}\n", encoding="ascii")
    (out / record_name(version)).write_bytes(record(root))
    return archive


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("action", choices=["check", "build", "index", "notes"])
    parser.add_argument("value", nargs="?")
    args = parser.parse_args()
    try:
        if args.action != "index" and not args.value:
            parser.error(f"{args.action} needs a value")
        if args.action == "index":
            print(write_index())
        elif args.action == "check":
            check(args.value)
        elif args.action == "build":
            print(build(Path(args.value)))
        else:
            sys.stdout.write(notes(args.value))
    except (OSError, ValueError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
