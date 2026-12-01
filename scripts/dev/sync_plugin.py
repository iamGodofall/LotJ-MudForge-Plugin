#!/usr/bin/env python3
"""Mirror the plugin into MudForge's watched plugins folder for hot reload.

The desktop app watches ~/MudForge/plugins/: saving `LOTJ Companion.lua` or a
module under `LOTJ Companion/` restarts the plugin about half a second later
(MudForge guide §19.6). This copies only the files that changed (modules
first), then rewrites the main file whenever anything changed, so a module
edit always reloads the plugin even if the app only reacts to the main file.

    python scripts/dev/sync_plugin.py            # sync once
    python scripts/dev/sync_plugin.py --watch    # sync on every change in src/
    python scripts/dev/sync_plugin.py --force    # re-save every file (MudForge was closed during a sync)

Stale files in the plugin folder are reported, never deleted.
"""

import argparse
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
from build_preview_zip import NAME, plugin_files  # noqa: E402

DEFAULT_DEST = Path.home() / "MudForge" / "plugins"
MAIN = f"{NAME}.lua"


def sync(dest: Path, root: Path = ROOT, force: bool = False) -> list:
    """Write changed files (every file with force) into dest; return the relative paths written.

    force re-saves files that are already up to date: MudForge only copies a
    module into its plugin list when it sees the file saved while it runs."""
    files = plugin_files(root)
    written = []
    for name in sorted(files, key=lambda n: n == MAIN):  # main file last
        target = dest / name
        data = files[name]
        if name == MAIN and written:
            pass  # something changed: always rewrite the main file to trigger the reload
        elif not force and target.exists() and target.read_bytes() == data:
            continue
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
        written.append(name)
    return written


def stale(dest: Path, root: Path = ROOT) -> list:
    """Lua files in the plugin folder that the plugin no longer loads."""
    known = set(plugin_files(root))
    folder = dest / NAME
    if not folder.is_dir():
        return []
    return sorted(str(p.relative_to(dest).as_posix()) for p in folder.rglob("*.lua")
                  if p.relative_to(dest).as_posix() not in known)


def snapshot(root: Path = ROOT) -> dict:
    return {p: p.stat().st_mtime_ns for p in (root / "src").rglob("*.lua")}


def report(written: list, dest: Path) -> None:
    if written:
        stamp = time.strftime("%H:%M:%S")
        print(f"{stamp} synced {len(written)} file(s) to {dest}: " + ", ".join(written), flush=True)
    for path in stale(dest):
        print(f"stale (not loaded any more, left in place): {path}", flush=True)


def watch(dest: Path, interval: float, force: bool = False) -> None:
    report(sync(dest, force=force), dest)
    last = snapshot()
    print(f"watching {ROOT / 'src'} (Ctrl+C stops)", flush=True)
    while True:
        time.sleep(interval)
        now = snapshot()
        if now != last:
            last = now
            try:
                report(sync(dest), dest)
            except (OSError, ValueError) as error:
                print(f"sync failed: {error}", flush=True)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--dest", type=Path, default=DEFAULT_DEST, help="MudForge plugins folder")
    parser.add_argument("--watch", action="store_true", help="keep syncing on every change in src/")
    parser.add_argument("--force", action="store_true",
                        help="re-save every file once (MudForge was closed during an earlier sync)")
    parser.add_argument("--interval", type=float, default=0.5, help="watch poll interval in seconds")
    args = parser.parse_args()
    try:
        if args.watch:
            watch(args.dest, args.interval, args.force)
        else:
            written = sync(args.dest, force=args.force)
            report(written, args.dest)
            if not written:
                print("already in sync")
    except KeyboardInterrupt:
        pass
    except (OSError, ValueError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
