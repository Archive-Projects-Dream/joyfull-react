"""Pack tileable, opaque 256px material PNGs into 32px world-space DMI states."""
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from dmi import Dmi

DEST = HERE.parents[1] / "_horizon/icons/turf/open"
TILE = 32
PERIOD = 8


def pack_texture(atlas, path):
    with Image.open(path) as raw:
        if raw.size != (TILE * PERIOD, TILE * PERIOD):
            raise ValueError(f"{path}: expected a 256x256 PNG")
        image = raw.convert("RGBA")
    if image.getchannel("A").getextrema() != (255, 255):
        raise ValueError(f"{path}: base textures must be opaque")
    for phase in range(PERIOD * PERIOD):
        left = phase % PERIOD * TILE
        # PNG starts at the top. In BYOND (1, 1) is the bottom-left cell.
        top = (PERIOD - 1 - phase // PERIOD) * TILE
        cell = image.crop((left, top, left + TILE, top + TILE))
        atlas.state(f"{path.stem}@{phase}").frame(cell)


def main():
    atlas = Dmi(TILE, TILE)
    for path in sorted((HERE / "textures").glob("*.png")):
        pack_texture(atlas, path)
    if not atlas.states:
        raise ValueError("No textures to pack")
    atlas.to_file(DEST / "terrain_textures.dmi")
    print(f"Packed {len(atlas.states)} terrain frames")


if __name__ == "__main__":
    main()
