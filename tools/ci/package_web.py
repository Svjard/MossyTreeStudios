"""Package the studio site and Godot export for Cloudflare Workers."""

import json
import shutil
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
WORKER_ASSET_LIMIT = 25 * 1024 * 1024
GAME_ASSETS = {
    "index.pck": "application/octet-stream",
    "index.wasm": "application/wasm",
}


def package_web(export: Path, destination: Path) -> None:
    for name in ("index.html", "index.js", *GAME_ASSETS):
        path = export / name
        if not path.is_file() or path.stat().st_size == 0:
            raise SystemExit(f"Godot export is missing a nonempty {path}")

    assets = destination / "assets"
    destination.mkdir()
    shutil.copytree(ROOT / "website", assets, ignore=shutil.ignore_patterns(".gdignore"))
    game = assets / "play"
    shutil.copytree(export, game)

    split_assets = {}
    for name, content_type in GAME_ASSETS.items():
        asset = game / name
        byte_length = asset.stat().st_size
        if byte_length <= WORKER_ASSET_LIMIT:
            continue

        # Keep Godot's original URL while storing the upload as smaller static assets.
        parts = []
        with asset.open("rb") as source:
            while chunk := source.read(WORKER_ASSET_LIMIT):
                part = game / f"{name}.part{len(parts)}"
                part.write_bytes(chunk)
                parts.append(f"/play/{part.name}")
        asset.unlink()
        split_assets[f"/play/{name}"] = {
            "contentType": content_type,
            "byteLength": byte_length,
            "parts": parts,
        }

    for path in assets.rglob("*"):
        if path.is_file() and path.stat().st_size > WORKER_ASSET_LIMIT:
            raise SystemExit(f"{path} exceeds the Cloudflare Workers 25 MiB asset limit.")

    config = {
        "compatibility_date": "2026-11-24",
        "keep_vars": True,
        "assets": {"directory": "./assets"},
    }
    if split_assets:
        worker = (ROOT / "tools/ci/serve_web_parts.js").read_text(encoding="utf-8")
        (destination / "worker.js").write_text(
            f"const splitAssets = {json.dumps(split_assets)};\n{worker}", encoding="utf-8"
        )
        config["main"] = "./worker.js"
        config["assets"].update({"binding": "ASSETS", "run_worker_first": list(split_assets)})

    (destination / "wrangler.json").write_text(json.dumps(config, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    package_web(Path(sys.argv[1]), Path(sys.argv[2]))
