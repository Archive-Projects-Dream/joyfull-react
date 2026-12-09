# Planet Architecture — Horizon-Dream

> **Status:** proposed direction. This document describes the target architecture and the boundaries of the first implementation. It is not a claim that every subsystem already exists.

## 1. The goal

A planet in Horizon-Dream should offer several destinations worth visiting, not just one landing pad in the middle of a generated field.

It does **not** need to be a fully simulated globe. The intended first version is deliberately smaller:

- The orbital map presents a planet and several selectable points of interest.
- A point of interest can represent a settlement, mining site, research facility, crash site, ruin, underground complex, or another destination.
- The current visual idea of circles on the orbital map is enough for the first UI. The data model should not depend on a specific visual treatment.
- The player chooses a destination and arrives at its landing/docking location.
- Destinations can share one generated local planet map. They do not need to be separate full maps or independently simulated worlds.

The target is a compact set of meaningful destinations with playable local terrain and structures. A planet-wide economy, population simulation, path network, or detailed global surface is not required for this stage.

## 2. Two layers of the planet

### 2.1 Strategic layer: destinations on the orbital map

This layer describes **where a player can go**. It stores a list of planet sites and the information needed to display and select them.

A future `PlanetPOI` record should contain at least:

| Field | Purpose |
| --- | --- |
| `id` | Stable identifier for saves, references, and docking |
| `kind` | Settlement, mine, facility, ruin, wreck, landmark, etc. |
| `display_name` | Name shown in the orbital interface |
| `local_x`, `local_y` | Destination position on the generated local map |
| `landing_id` | ID of the landing/docking reservation, when applicable |
| `template_id` | Unique authored structure associated with the site, if any |
| `status` | Discovered, available, occupied, hostile, depleted, visited, etc. |
| `metadata` | Small type-specific data such as resources, faction, or danger |

A point of interest does not have to be a large building. A marker may lead to a natural landmark or a landing zone from which the player explores nearby terrain.

The orbital interface is only a presentation and selection layer. It should not own map-generation rules or invent destination coordinates.

### 2.2 Local layer: the playable planet map

This layer is the actual BYOND map loaded when the planet is generated.

The initial plan is one shared local map per generated planet:

- Procedural surface and cave terrain.
- Multiple Z levels for underground areas.
- One or more landing/docking locations.
- Unique authored points of interest.
- Random surface ruins.
- Random underground ruins.
- Optional empty sky levels for structures that extend above the surface.

Several orbital destinations can point to different coordinates on this same map. This avoids creating a separate world instance for every circle in the UI.

A future version may stream or instantiate large destination areas separately, but that is not a prerequisite for the first usable planet.

## 3. Generation pipeline

The generation process should be deterministic from the planet seed and should have a clear boundary between planning, Rust map work, and BYOND object creation.

1. **Create the planet plan in DM.** Decide the planet profile, generated dimensions/Z layout, landing locations, and the set of unique POIs. The DM-side planner determines each dock's exact local map coordinates and dimensions.
2. **Generate the base terrain in Rust.** The current Perlin/biome/cellular-automata generator produces the multi-Z base DMM.
3. **Stamp the content in Rust.** Pass the dock plan, unique POIs, surface ruin group, and underground ruin group to the template stamper.
4. **Reserve docks first.** Rust validates each dock footprint and its clearance, then marks those coordinates unavailable to templates.
5. **Place unique POIs.** Each explicit DMM is handled as one structure with one complete 3D bounding box. Its XY footprint and full Z range are reserved together.
6. **Place ordinary surface ruins.** These are selected from a directory or explicit file list and placed after all unique content.
7. **Place ordinary underground ruins.** Underground ruins are placed last and remain below the surface.
8. **Return a placement report.** Rust returns the actual final map dimensions, dock coordinates, POI/ruin coordinates, and skipped or failed placements.
9. **Load the final DMM once in DM.** Allocate the required Z levels and load the completed map through the existing map loader.
10. **Create physical docking ports in DM.** Use the exact coordinates from the plan/report. Rust edits DMM data only; it does not instantiate BYOND atoms.
11. **Run post-processing.** Smooth turfs, apply atmosphere overrides, lighting, and other map post-processing with tick yielding where the DM code permits it.

The planned order is:

```text
DM planet plan
   |
   +--> dock coordinates and sizes
   +--> unique POI list
   +--> ruin groups
   |
Rust base terrain DMM
   |
Rust template stamper
   |
   +--> reserve docks
   +--> unique POIs (2Z / 3Z / 5Z structures)
   +--> surface ruins
   +--> underground ruins
   |
final DMM + JSON report
   |
DM allocates Z and loads the map
   |
DM creates docking ports at the planned coordinates
```

The dock plan is authoritative. DM must not independently roll new coordinates after stamping, or the physical port and the reserved map area will diverge.

## 4. Template categories

Keep authored unique content separate from random ruins. They have different content rules and should not be mixed into one random directory selection.

### 4.1 Ordinary surface ruins

- Usually one Z level.
- Loaded from a configured directory or explicit file list.
- Randomly placed with a deterministic seed.
- Respect map margins, dock reservations, other template footprints, and minimum separation.
- May use `/turf/template_noop` to preserve natural terrain in selected parts of the footprint.

### 4.2 Ordinary underground ruins

- Usually one Z level for the first implementation.
- Placed strictly below the surface.
- Use the same deterministic placement and collision rules.
- Do not overlap or sit too close to docks or other reserved structures.

### 4.3 Unique authored POIs

- An explicit file selected by the planet plan, not a random member of a ruin directory.
- A multi-Z DMM is loaded and stamped as one coherent structure.
- The complete rectangular XY/Z footprint is reserved after placement.
- Supports a required/optional distinction. A required POI failing to load or fit aborts stamping before the output map is written; an optional POI is reported as skipped.
- Each template has an explicit anchor level. The stamper must not guess which floor is the surface-facing level from the number of Z levels.

For a template with `N` levels and an anchor at template level `A`:

- Lower extent: `A - 1` levels below the anchor.
- Upper extent: `N - A` levels above the anchor.

For example, a 5Z structure anchored at its third template level needs two world levels below the surface anchor and two levels above it. The generated planet must have enough underground depth, and the stamper must add enough sky levels when needed.

### Anchor modes

- `surface`: align `anchor_template_z` with the planet's surface Z. Lower template levels go into the existing underground stack; upper levels may require extra sky Z levels.
- `underground`: choose a valid world anchor below the surface so the full structure remains underground.
- `fixed`: use an explicitly supplied world Z anchor. The full structure must fit inside the map's allocated Z range.

The number of Z levels in a template alone is not enough to decide its placement. Its anchor must be explicit.

## 5. What template_noop means

`/turf/template_noop` is a transparent tile marker used by the stamper:

- Keep the planet turf and area at that coordinate.
- Keep existing planet movables.
- Add movables from the template tile.

A normal template turf replaces the planet tile's turf, area, and movables with the template's content.

This is how an authored map can leave selected areas as natural terrain and blend into the generated world. It does **not** automatically generate roads, a clearing, a terrain ring, or other surroundings around a structure.

Generating a site environment around a template (for example a cleared mining yard or paths leading to a settlement) can be added later as a separate site-dressing step driven by the POI type. It is not a prerequisite for stamping.

## 6. How to use the Fenyasha work

The Fenyasha Rust work is useful as a source of ideas for the strategic layer, but it should not be copied wholesale into the current rectangular DMM generator.

Potentially useful ideas:

- Lightweight planet/region properties such as heat, humidity, geology, resources, or biome suitability.
- Candidate scoring for choosing where different types of destinations could exist.
- Simple route or proximity data if the orbital map later needs to explain how sites relate to each other.

What is **not** required now:

- A complete hex-grid world.
- A detailed global heightmap presented to the player.
- Full road, caravan, and path simulation.
- A colony/population/economy simulator.
- A second independent local map-generation architecture.

The first version can choose a few site types from a small planet profile and place them on the local map. Candidate scoring can improve how those sites are selected later, without changing the overall map-loading pipeline.

## 7. Runtime state and future simulation

The initial implementation should keep runtime state minimal.

A future site registry can track:

- Site identity and type.
- Coordinates and landing/docking ID.
- Whether the site has been visited or discovered.
- Whether a facility is intact, abandoned, occupied, depleted, or hostile.
- Small quantities of resources, supplies, or faction state where gameplay needs them.

An abstract simulation while a destination is unloaded may be useful later. It is not part of the first map-stamping task. Avoid simulating population or production until actual gameplay needs those values.

## 8. Performance and server stalls

Do not assume that adding `CHECK_TICK` around a Rust call makes the Rust work yield. A synchronous FFI call occupies the BYOND thread until Rust returns.

The current BYOND map loader already has its own tick-yield logic while parsing and creating map atoms. Replacing it or transplanting an entire external world-generation queue is not the first step.

Measure the stages separately:

- Base terrain generation in Rust.
- Template file reading, parsing, placement, and DMM writing in Rust.
- Existing DM map loading.
- Turf smoothing.
- Atmosphere overrides.
- Lighting updates.

The current atmosphere override pass should receive a tick-yield check if it can process a large map without yielding.

Only if Rust generation or stamping is measurably too slow should it be converted into a background job API. Such a worker must operate only on Rust-owned memory and files; it must never call BYOND APIs from a worker thread.

## 9. Development boundaries

The work is intentionally incremental.

**First implementation:** Rust template stamping with dock reservations, explicit unique POIs, 3D bounds, ordinary surface ruins, ordinary underground ruins, deterministic placement, and a machine-readable report.

**Next integration step:** DM creates a dock plan, calls the Rust stamper, allocates the returned Z range, loads the final DMM, and creates physical ports at the planned coordinates.

**Later steps:** site dressing, several richer destination types, lightweight planet metadata, dynamic visit state, and optional abstract simulation.

Do not mix these stages into one large change. The Rust API and test cases should be stable before connecting it to the DM planet generator.
