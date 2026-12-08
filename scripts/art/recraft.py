#!/usr/bin/env python3
"""ART-01: art for the deck from Recraft (https://www.recraft.ai/docs), kept with its prompt.

Usage:
  python scripts/art/recraft.py generate --name neutral --out scratch/art/cockpit \\
      --prompt "..." [--model recraftv4_1] [--size 2:1] [--n 2] [--style-id ID] [--colors #3c4048 #d08a2a]
  python scripts/art/recraft.py key IN.png OUT.png [--key #00ff00]

The token is read from RECRAFT_API_TOKEN, else from ~/.config/lotj/recraft-token (outside the
repository). It is never printed, logged or written to the manifest. Each image costs API
units (the manifest records the "credits" Recraft reports).
"""

from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import sys
import urllib.error
import urllib.request

API = "https://external.api.recraft.ai/v1"
TOKEN_FILE = Path(".config") / "lotj" / "recraft-token"


class ArtError(Exception):
    pass


def token(environ=os.environ, home: Path | None = None) -> str:
    value = (environ.get("RECRAFT_API_TOKEN") or "").strip()
    if value:
        return value
    path = (home or Path.home()) / TOKEN_FILE
    if path.is_file():
        value = path.read_text(encoding="utf-8").strip()
        if value:
            return value
    raise ArtError(f"no Recraft token: set RECRAFT_API_TOKEN or write it to ~/{TOKEN_FILE.as_posix()}")


def rgb(hex_color: str) -> list[int]:
    value = hex_color.lstrip("#")
    if len(value) != 6:
        raise ArtError(f"not a #rrggbb colour: {hex_color}")
    return [int(value[i:i + 2], 16) for i in (0, 2, 4)]


def request_body(prompt: str, model: str = "recraftv4_1", size: str | None = None, n: int = 1,
                 style_id: str | None = None, colors: list[str] | None = None) -> dict:
    body = {"prompt": prompt, "model": model, "n": n, "response_format": "url"}
    if size:
        body["size"] = size
    if style_id:
        body["style_id"] = style_id
    if colors:
        body["controls"] = {"colors": [{"rgb": rgb(c)} for c in colors]}
    return body


def _call(opener, req):
    try:
        with opener(req, timeout=180) as response:
            return response.read()
    except urllib.error.HTTPError as error:
        detail = error.read().decode("utf-8", "replace")[:300]
        raise ArtError(f"Recraft answered {error.code}: {detail}") from None
    except urllib.error.URLError as error:
        raise ArtError(f"Recraft unreachable: {error.reason}") from None


def generate(prompt: str, out: Path, api_token: str, name: str = "art", opener=urllib.request.urlopen,
             **options) -> list[Path]:
    body = request_body(prompt, **options)
    req = urllib.request.Request(f"{API}/images/generations", data=json.dumps(body).encode("utf-8"),
                                 method="POST", headers={"Authorization": f"Bearer {api_token}",
                                                         "Content-Type": "application/json"})
    answer = json.loads(_call(opener, req))
    out.mkdir(parents=True, exist_ok=True)
    manifest_path = out / "manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8")) if manifest_path.is_file() else []
    taken = {entry["file"] for entry in manifest}
    saved = []
    for item in answer.get("data", []):
        data = _call(opener, urllib.request.Request(item["url"]))
        suffix = ".svg" if data.lstrip().startswith((b"<svg", b"<?xml")) else ".webp" if data[:4] == b"RIFF" else ".png"
        index = 1
        while f"{name}-{index}{suffix}" in taken:
            index += 1
        path = out / f"{name}-{index}{suffix}"
        taken.add(path.name)
        path.write_bytes(data)
        saved.append(path)
        manifest.append({"file": path.name, "image_id": item.get("image_id"), "prompt": prompt,
                         "model": body["model"], "size": body.get("size"), "style_id": body.get("style_id"),
                         "credits": answer.get("credits")})
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return saved


def chroma_key(source: Path, target: Path, key: str = "#00ff00", low: int = 40, high: int = 160) -> Path:
    """Makes the key colour (the canopy glass painted flat green) transparent, softly at the edges."""
    from PIL import Image

    key_rgb = rgb(key)
    channel = key_rgb.index(max(key_rgb))
    others = [i for i in range(3) if i != channel]
    image = Image.open(source).convert("RGBA")
    out = []
    pixels = image.get_flattened_data() if hasattr(image, "get_flattened_data") else image.getdata()
    for r, g, b, a in pixels:
        px = [r, g, b]
        rest = max(px[i] for i in others)
        spill = px[channel] - rest
        if spill <= 0:
            out.append((r, g, b, a))
            continue
        if spill <= low:  # metal that stays, lit by the green glass: take the glow off
            px[channel] = rest
            out.append((px[0], px[1], px[2], a))
            continue
        alpha = 0 if spill >= high else round(255 * (1 - (spill - low) / (high - low)))
        px[channel] = max(px[i] for i in others)  # take the green light off the edge
        out.append((px[0], px[1], px[2], min(a, alpha)))
    image.putdata(out)
    target.parent.mkdir(parents=True, exist_ok=True)
    image.save(target)
    return target


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="action", required=True)
    gen = sub.add_parser("generate")
    gen.add_argument("--prompt", required=True)
    gen.add_argument("--name", default="art")
    gen.add_argument("--out", type=Path, required=True)
    gen.add_argument("--model", default="recraftv4_1")
    gen.add_argument("--size")
    gen.add_argument("--n", type=int, default=1)
    gen.add_argument("--style-id")
    gen.add_argument("--colors", nargs="*")
    cut = sub.add_parser("key")
    cut.add_argument("source", type=Path)
    cut.add_argument("target", type=Path)
    cut.add_argument("--key", default="#00ff00")
    args = parser.parse_args(argv)
    try:
        if args.action == "generate":
            for path in generate(args.prompt, args.out, token(), name=args.name, model=args.model,
                                 size=args.size, n=args.n, style_id=args.style_id, colors=args.colors):
                print(path)
        else:
            print(chroma_key(args.source, args.target, key=args.key))
    except ArtError as error:
        print(f"recraft: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
