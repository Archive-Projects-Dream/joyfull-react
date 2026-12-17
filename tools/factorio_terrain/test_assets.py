"""Offline regression tests for the shipped atlases and the public PNG inputs."""
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import build_masks
from build_masks import PROFILES, build_mask, canonical
from build_textures import DEST, HERE, PERIOD, TILE, Dmi, Image, pack_texture


class TerrainAssets(unittest.TestCase):
    def test_world_atlas(self):
        atlas = Dmi.from_file(DEST / "terrain_textures.dmi")
        self.assertEqual((atlas.width, atlas.height), (32, 32))
        inputs = sorted((HERE / "textures").glob("*.png"))
        self.assertTrue(inputs)
        self.assertEqual(len(atlas.states), len(inputs) * PERIOD**2)
        for path in inputs:
            with Image.open(path) as src:
                original = src.convert("RGBA")
            for y in range(PERIOD):
                for x in range(PERIOD):
                    state = atlas.get_state(f"{path.stem}@{x + y * PERIOD}")
                    self.assertEqual((state.dirs, state.framecount), (1, 1))
                    left, top = x * TILE, (PERIOD - y - 1) * TILE
                    frame = original.crop((left, top, left + TILE, top + TILE))
                    self.assertEqual(frame.tobytes(), state.frames[0].tobytes(), state.name)

    def test_profiles(self):
        atlas = Dmi.from_file(DEST / "terrain_transition_masks.dmi")
        shapes = {canonical(mask) for mask in range(256)}
        self.assertEqual(len(shapes), 47)
        self.assertEqual(len(atlas.states), len(shapes) * len(PROFILES))
        for name, profile in PROFILES.items():
            for shape in shapes:
                self.assertEqual(canonical(shape), shape)
                frame = atlas.get_state(f"{name}_{shape}").frames[0]
                self.assertEqual(frame.tobytes(), build_mask(name, shape, profile).tobytes())
                self.assertEqual(frame.size, (32, 32))
                self.assertEqual(bool(frame.getchannel("A").getbbox()), bool(shape))

    def test_mask_seams(self):
        atlas = Dmi.from_file(DEST / "terrain_transition_masks.dmi")
        for name in PROFILES:
            def edge(shape, box):
                frame = atlas.get_state(f"{name}_{shape}").frames[0]
                return frame.getchannel("A").crop(box).tobytes()

            # An east-west boundary may be touched by a side or an isolated corner.
            for left, right in ((1, 1), (1, 128), (16, 1), (2, 64), (32, 2)):
                self.assertEqual(edge(left, (31, 0, 32, 32)), edge(right, (0, 0, 1, 32)), name)
            for top, bottom in ((4, 4), (4, 16), (32, 4), (8, 128), (64, 8)):
                self.assertEqual(edge(top, (0, 31, 32, 32)), edge(bottom, (0, 0, 32, 1)), name)

    def test_override_and_invalid_sources(self):
        with tempfile.TemporaryDirectory() as temp, patch.object(build_masks, "HERE", Path(temp)):
            folder = Path(temp, "masks", "artist")
            folder.mkdir(parents=True)
            custom = Image.new("L", (32, 32), 0)
            custom.putpixel((12, 0), 173)
            custom.save(folder / "1.png")
            self.assertEqual(build_mask("artist", 1, None).getchannel("A").tobytes(), custom.tobytes())
            for size in (32, 256):
                png = Path(temp, "bad.png")
                Image.new("RGBA", (size, size), (0, 0, 0, 0)).save(png)
                with self.assertRaises(ValueError):
                    pack_texture(Dmi(32, 32), png)


if __name__ == "__main__":
    unittest.main()
