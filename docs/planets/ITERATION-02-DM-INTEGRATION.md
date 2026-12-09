# Iteration 02 — DM Integration for the Rust Planet Stamper

> **Working branch:** `Archive-Projects-Dream/joyfull-react: orbital-ship-mapgen`
>
> **Rust API branch:** `Archive-Projects-Dream/rust-utils: feat/planet-template-planner`
>
> **Scope:** connect the existing Rust stamper to the current DM planet generator. This does not replace the BYOND map loader or introduce background generation.

## Implemented

1. `rust_utils.dm` exposes `rustg_planet_generator_stamp_templates(config_json)`.
2. The DMM path generates a base four-level planet file, then stamps it to a separate output file. A failed stamp does not load a partial map.
3. DM builds one map-local, 1-based dock plan. The same records are passed to Rust and later used to create physical docking ports.
4. DM reads the Rust JSON report and allocates the returned number of virtual Z levels. The base terrain levels remain 1–4; extra levels are sky levels.
5. The final DMM is loaded once through the existing `/datum/map_template` loader. The DMM path does not run a blanket sky fill after loading, so structures extending into sky Z are preserved.
6. Physical docking ports are created after loading, at the exact coordinates from the Rust report.
7. The legacy non-DMM generation path retains its sky level and fill behavior.
8. The atmosphere override pass now yields with `CHECK_TICK` while iterating large turf lists.

## Current default content

The base generator currently provides overridable lists:

- Surface examples: `abandonedzoo.dmm` and `lavaland_surface_crashsite.dmm`.
- Underground example: `icemoon_underground_library.dmm`.
- Unique POI list: empty by default. Planet subtypes can populate `unique_poi_templates` with authored multi-Z structures and explicit anchor levels.

These ruin paths are starter defaults, not a finished per-biome catalogue. Planet profiles should override them when a ruin does not fit the planet's biome or atmosphere.

## Coordinate contract

All Rust dock coordinates are 1-based and relative to the generated DMM. The map is loaded with `centered = FALSE`, so local coordinate `(x, y)` maps to:

```text
world_x = load_turf.x + x - 1
world_y = load_turf.y + y - 1
world_z = created_levels[z].z_value
```

The current default plan uses 20×20 pads with five tiles of clearance. It places two pads at local `(6, 6)` and `(31, 6)`; planets with an allocated footprint of at least 150 tiles receive two more at `(6, 31)` and `(31, 31)`.

Rust owns reservation and placement validation. DM must not re-roll or shift these coordinates after stamping.

## Validation still required

The Rust stamper itself has a separate CI-tested implementation and real-map fixtures. The DM integration still needs a game-side compile and runtime smoke test.

Recommended smoke test:

1. Generate a normal 100×100 planet and verify the four terrain levels plus one sky level are allocated.
2. Check that the two physical ports occupy the reserved 20×20 footprints and that no ruin overlaps their clearance.
3. Confirm that at least one surface ruin and one underground ruin appear when the map has enough free space.
4. Add a test unique 5Z template with template level 3 anchored to the surface; verify that two levels appear below and two above it, without being overwritten by sky initialization.
5. Trigger a deliberately invalid required POI and verify generation aborts cleanly without loading a partial map or leaving the planet's level allocation behind.
6. Run the same seed twice and compare the reported placement coordinates.

The current `CI Suite` workflow only starts on pushes to `master` / `project/**` and pull requests targeting those branches. A push to `orbital-ship-mapgen` alone does not run that suite. No pull request has been opened for this iteration, so a green game-side CI result must not be inferred from the Rust library's passing checks.
