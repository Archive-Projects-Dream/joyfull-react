# World-aligned AutoTurf materials

This module is built for the `factorio-terrain` branch of `Archive-Projects-Dream/joyfull-react`. The shipped atlases work immediately. Rebuild them only when editing artwork or mask profiles. There are no additional game runtime dependencies.

## Use in DM

The existing AutoTurf paths select their default visual material from `icon_prefix`, `bleed_layer` and the optional variant. A mapper can set `terrain_material_id` on any AutoTurf. During play use the setter so the local smoothing queue sees the change.

```dm
var/turf/open/auto_turf/tile = locate(8, 8, 1)
if(istype(tile))
	tile.set_terrain_material("snow_1")
	// Later, restore this physical turf's current default.
	tile.set_terrain_material(null)
```

The setter returns FALSE for an unknown ID. It leaves the turf type, physical depth and movement rules intact. The same operation can be used after changing the physical depth and calling `update_icon()`. Plain open turfs remain eligible to receive edges. Existing maps and generators are unchanged.

## Configure a material

Edit `terrain_material_catalog()` in `_horizon/code/game/modules_wall/floor_types.dm`. The constructor takes a unique material ID, visual priority, optional legacy DMI, default mask profile and optional receiver-to-profile map. Lower priority surfaces receive the edge. For equal priorities, a later catalog entry can paint an earlier one only if the receiver is explicitly listed. The catalog order breaks ties between overlapping donors. Unregistered open floors are called `plain`.

```dm
new /datum/terrain_transition_material("snow_1", 1, null, "snow", list("sand_1" = "snow_sand")),
```

This entry renders shallow snow over standard sand at the same physical depth. It uses the snow profile elsewhere. Two depths of a material can share artwork rules. Use the same profile name on any number of materials.

| Material IDs | Base | Default edge |
| --- | --- | --- |
| sand_0 | 256px red dirt | Base only |
| sand_1 | 256px sand | sand |
| snow_1 and snow_2 | Two 256px snow sheets | snow, with snow_sand over sand_1 |
| sand_1_1 | Legacy rocky sand | sand |
| snow_3 and snow_4 | Legacy snow | snow |
| varadero_1 | Legacy dunes | mask |
| varadero_0 and snow_0 | Legacy ground | Base only |

For a new world texture add a tileable opaque 256×256 PNG to `tools/factorio_terrain/textures/<material_id>.png`, register it with a null legacy DMI, then rebuild the texture atlas. The artwork must already repeat at the outer edges. For a legacy DMI use a state matching the material ID. Masked legacy edges use its first SOUTH frame.

## Art pipeline

Use Python 3 and Pillow with the repository's `tools/dmi`. Run from the repository root.

```sh
python tools/factorio_terrain/build_textures.py
python tools/factorio_terrain/build_masks.py
python tools/factorio_terrain/test_assets.py -v
```

The output files are `_horizon/icons/turf/open/terrain_textures.dmi` and `terrain_transition_masks.dmi` in the same directory. Keep source PNGs and generated DMIs together in version control.

To create a custom edge family add a key to `PROFILES` in `build_masks.py`. Use a tuple of width, feather radius, displacement and grain, or use `None` to inherit the shared shapes. A 32×32 grayscale PNG or the alpha channel of a 32×32 RGBA/LA PNG in `masks/<profile>/<shape>.png` next to the script replaces that shape. White or opaque pixels reveal the donor. Missing overrides continue using the generated shapes. Reserve shape 0 for transparency.

The donor bits in ascending order are N 1, S 2, E 4, W 8, NE 16, SE 32, SW 64 and NW 128. A side removes both diagonals touching it. For example, `masks/snow_sand/5.png` overrides the north-east inside corner on sand, including raw mask 21. Shape 16 is the isolated north-east corner. Keep edge endpoints aligned with the neighbouring shapes.

## Rendering and cost

Each base is a single 32×32 DMI state on the turf. A world sheet has 64 states. Frame 0 is the south-west corner at (1, 1) and frame 63 is the north-east corner at (8, 8). The address repeats independently in X and Y every eight tiles. There are no large on-map sprites or pixel offsets.

The receiver groups its eight contacts by logical material. Adjacent donors with different texture frames share one edge. The receiver's coordinates select the texture fragment for both the base and every incoming material. `copyTurf` reselects the destination fragment. The existing smoothing queue handles local updates and deduplicates plain receivers.

The first use of a material, frame, profile and normalized shape builds one masked icon via `AddAlphaMask`. Appearance caching also separates planes and layers. One 256px donor can create up to 64 × 46 = 2,944 sprites per profile before appearance variants. The cache is lazy and has no eviction. Watch `SSicon_smooth.terrain_sprite_builds`, `terrain_cache_hits`, `terrain_rebuilds` and `terrain_overlay_changes` on representative maps. The 47 shapes include an unused empty mask.

## Checks

The asset tests verify every packaged frame against its corresponding PNG region, all mask states, selected side/corner seams, artist overrides and invalid inputs. The DM tests in `code/modules/unit_tests/terrain_transitions.dm` cover addressing, grouping, cache separation, local material overrides, mixed contacts, removal and copying. To inspect visually, place red dirt across coordinates 7 to 10 on both axes with sand and snow on opposite sides, then move one edge across (8, 8). Ground and transition patterns should stay fixed in world coordinates.

Design references include [FFF-199](https://factorio.com/blog/post/fff-199) and [FFF-214](https://factorio.com/blog/post/fff-214). Artwork and implementation are independent of Factorio assets.
