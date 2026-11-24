"""Put the studio site and Godot export into one Cloudflare Pages upload."""

import json
import shutil
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
PAGES_ASSET_LIMIT = 25 * 1024 * 1024
GAME_ASSETS = {
    "index.pck": "application/octet-stream",
    "index.wasm": "application/wasm",
}


def package_web(export: Path, destination: Path) -> None:
    for name in ("index.html", "index.js", *GAME_ASSETS):
        path = export / name
        if not path.is_file() or path.stat().st_size == 0:
            raise SystemExit(f"Godot export is missing a nonempty {path}")

    shutil.copytree(ROOT / "website", destination, ignore=shutil.ignore_patterns(".gdignore"))
    game = destination / "play"
    shutil.copytree(export, game)

    split_assets = {}
    for name, content_type in GAME_ASSETS.items():
        asset = game / name
        if asset.stat().st_size <= PAGES_ASSET_LIMIT:
            continue

        # Keep Godot's original URL while storing the upload as smaller static assets.
        parts = []
        with asset.open("rb") as source:
            while chunk := source.read(PAGES_ASSET_LIMIT):
                part = game / f"{name}.part{len(parts)}"
                part.write_bytes(chunk)
                parts.append(f"/play/{part.name}")
        asset.unlink()
        split_assets[f"/play/{name}"] = {"contentType": content_type, "parts": parts}

    if split_assets:
        worker = (ROOT / "tools/ci/serve_web_parts.js").read_text(encoding="utf-8")
        (destination / "_worker.js").write_text(
            f"const splitAssets = {json.dumps(split_assets)};\n{worker}", encoding="utf-8"
        )
        (destination / "_routes.json").write_text(
            json.dumps({"version": 1, "include": list(split_assets), "exclude": []}),
            encoding="utf-8",
        )

    for path in destination.rglob("*"):
        if path.is_file() and path.stat().st_size > PAGES_ASSET_LIMIT:
            raise SystemExit(f"{path} exceeds the Cloudflare Pages 25 MiB asset limit.")


if __name__ == "__main__":
    package_web(Path(sys.argv[1]), Path(sys.argv[2]))
