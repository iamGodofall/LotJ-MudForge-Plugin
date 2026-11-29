#!/usr/bin/env python3
"""Release helpers (REL-01).

  check VERSION   the plugin table version and the newest CHANGELOG release are VERSION
  build DIR       write DIR/LOTJ-Companion-<version>.zip and its .sha256
  notes VERSION   print that version's CHANGELOG section
"""

import argparse
import hashlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import build_preview_zip  # noqa: E402

VERSION = re.compile(r'^\s*version\s*=\s*"(\d+\.\d+\.\d+)"', re.M)
RELEASE = re.compile(r"^## \[(\d+\.\d+\.\d+)\]", re.M)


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


def check(version: str, root: Path = ROOT) -> None:
    found = plugin_version(root)
    if found != version:
        raise ValueError(f"plugin version is {found}, expected {version}")
    heads = RELEASE.findall(changelog(root))
    if not heads or heads[0] != version:
        raise ValueError(f"the newest CHANGELOG.md release must be {version}")


def build(out: Path, root: Path = ROOT) -> Path:
    out.mkdir(parents=True, exist_ok=True)
    archive = out / f"LOTJ-Companion-{plugin_version(root)}.zip"
    build_preview_zip.build(archive)
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    (out / (archive.name + ".sha256")).write_text(f"{digest}  {archive.name}\n", encoding="ascii")
    return archive


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("action", choices=["check", "build", "notes"])
    parser.add_argument("value")
    args = parser.parse_args()
    try:
        if args.action == "check":
            check(args.value)
        elif args.action == "build":
            print(build(Path(args.value)))
        else:
            sys.stdout.write(notes(args.value))
    except (OSError, ValueError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
