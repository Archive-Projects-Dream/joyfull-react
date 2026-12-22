#!/usr/bin/env python3
"""Render shipyard hulls and individual room maps into transparent PNG layers.

Adapted from Voidcrew's ship preview pipeline (AGPL-3.0):
https://github.com/voidcrew/Voidcrew/blob/a8f36735c93b8945e658a177aa9704cb09607124/tools/ship_previews/generate_ship_previews.py

Run after changing a hull or room. Requires SpacemanDMM and Pillow.
"""

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "_horizon/assets/ship_previews"
MANIFEST = OUTPUT / "manifest.json"
TILE_SIZE = 32


def ship_maps():
    # The two stock TG hulls are sold alongside the Horizon-specific ones.
    stock = ROOT / "_maps/shuttles/mining"
    hulls = ROOT / "_maps/_horizon/shuttle"
    modules = ROOT / "_maps/_horizon/ship_modules"
    return sorted([
        stock / "mining_box.dmm",
        stock / "mining_large.dmm",
        *hulls.rglob("ship_*.dmm"),
        *hulls.glob("diy_diy_*.dmm"),
        hulls / "outbound_expedition.dmm",
        *modules.rglob("*.dmm"),
    ])


def map_key(path):
    return path.relative_to(ROOT).as_posix()


def preview_name(path):
    path_hash = hashlib.sha256(map_key(path).encode()).hexdigest()[:12]
    return f"ship-preview-{path.stem}-{path_hash}.png"


def source_hash(path):
    return hashlib.md5(path.read_bytes()).hexdigest()


def find_renderer(explicit):
    candidate = explicit or os.environ.get("DMM_TOOLS") or shutil.which("dmm-tools")
    if not candidate:
        executable = "dmm-tools.exe" if os.name == "nt" else "dmm-tools"
        local_cache = ROOT / "tools/bootstrap/.cache/ship-previews" / executable
        candidate = (
            local_cache if local_cache.is_file()
            else Path.home() / "code/tg-tools/bin" / executable
        )
    path = Path(candidate).expanduser().resolve()
    if path.is_dir():
        path /= "dmm-tools.exe" if os.name == "nt" else "dmm-tools"
    if not path.is_file():
        raise SystemExit("dmm-tools not found; pass --renderer or set DMM_TOOLS.")
    return path


def dimensions(image_path):
    with Image.open(image_path) as image:
        width, height = image.size
        image.verify()
    if not width or not height or width % TILE_SIZE or height % TILE_SIZE:
        raise ValueError(f"Invalid map preview dimensions: {image_path}")
    return width // TILE_SIZE, height // TILE_SIZE


def entry_for(path, image_path):
    width, height = dimensions(image_path)
    return {
        "png": preview_name(path),
        "width": width,
        "height": height,
        "source_md5": source_hash(path),
    }


def check(maps):
    entries = json.loads(MANIFEST.read_text(encoding="utf-8"))
    expected = {
        map_key(path): entry_for(path, OUTPUT / preview_name(path)) for path in maps
    }
    if entries != expected:
        raise SystemExit("Ship previews are outdated. Re-run the generator.")
    print(f"Verified {len(expected)} ship preview images and DMM hashes.")


def render(maps, renderer):
    # CBT chooses the actual game icon for MAP_SWITCH declarations instead of
    # editor-only icons. Include the current DME in the same directory so its
    # relative include paths continue to work.
    with tempfile.NamedTemporaryFile(
        mode="w", encoding="utf-8", suffix=".dme", dir=ROOT, delete=False
    ) as environment:
        environment.write('#define CBT\n#include "tgstation.dme"\n')
        environment_path = Path(environment.name)

    try:
        with tempfile.TemporaryDirectory(prefix="horizon-ship-previews-") as temp:
            temp_path = Path(temp)
            entries = {}
            for index, path in enumerate(maps):
                map_output = temp_path / str(index)
                map_output.mkdir()
                subprocess.run([
                    str(renderer), "-e", str(environment_path), "minimap",
                    "-o", str(map_output), map_key(path),
                ], cwd=ROOT, check=True)
                pictures = list(map_output.glob("*.png"))
                if len(pictures) != 1:
                    raise ValueError(f"Expected a single-Z render for {path}")
                image_path = pictures[0]
                entry = entry_for(path, image_path)
                entries[map_key(path)] = entry
                # Preserve the alpha channel so template_noop exposes the
                # original hull floor when an equipment-only room is selected.
                shutil.copyfile(image_path, temp_path / entry["png"])

            OUTPUT.mkdir(parents=True, exist_ok=True)
            for entry in entries.values():
                png = entry["png"]
                shutil.copyfile(temp_path / png, OUTPUT / png)
            MANIFEST.write_text(json.dumps(entries, indent=2) + "\n", encoding="utf-8")
    finally:
        environment_path.unlink()

    check(maps)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--renderer", help="Path to the SpacemanDMM dmm-tools executable")
    parser.add_argument("--check", action="store_true", help="Verify the committed previews without rendering")
    args = parser.parse_args()
    maps = ship_maps()
    if args.check:
        check(maps)
    else:
        render(maps, find_renderer(args.renderer))


if __name__ == "__main__":
    main()
