# Factorio-style terrain transitions (master experiment)

Reference design: Factorio FFF-199 (receiver-side transitions), FFF-214 (material texture multiplied by shared alpha mask), and the public TileTransitionSpritesheetLayout data. This is an independent BYOND implementation, not a port of Factorio's proprietary renderer.

The existing sand, varadero and snow AutoTurf types remain unchanged physically. Their texture, depth priority and the receiver-side shape are independent. A receiver collects one mask per higher-priority donor material/depth/base state; the 256 raw masks reduce to 47 including empty. Shared mask geometry is generated in one DMI. The first request of a texture/shape pair builds a masked icon with BYOND AddAlphaMask. Cached immutable appearances retain the receiver's plane/layer. There is no separate terrain grid, Rust, recipe sidecar, or per-tile GPU filter. This is an intentionally small CPU-side adaptation, not equivalent to Factorio's GPU shader. Distinct donor groups still need separate overlays.

Rebuild: `python tools/factorio_terrain/build_masks.py` (stdlib only). PNG compression may vary by encoder but pixels/state ordering are deterministic. No Factorio artwork or code was copied.

## Test
Use existing /turf/open/auto_turf/sand/layer0, /layer1, /sand_white, /snow/layer1 through /layer4 in a test map. A sand border north/south of a low turf should create one overlay; snow on one side and sand on the other two. Change or remove the donor and let SSicon_smooth drain. Compare the same map with master. Counters on SSicon_smooth: terrain_rebuilds, terrain_sprite_builds, terrain_cache_hits, terrain_overlay_changes. Cold-cache sprite generation and client resource transfer must be measured independently of warm-cache smoothing and client FPS.

This is phase 1: the source textures are existing 32px base sprites, not a world-aligned 128px material texture. No water-specific shoreline, per-material geometric profiles, multi-tile detail textures, or GPU masking are introduced yet. Runtime icon masking is deliberately tested separately before adding any of those features. DreamMaker and actual client performance need validation.
