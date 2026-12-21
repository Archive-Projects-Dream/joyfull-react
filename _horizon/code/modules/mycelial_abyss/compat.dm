// =============================================================================
// MYCELIAL ABYSS — joyfull COMPATIBILITY SHIMS
// Voidcrew2's generator talks to a native rustdream terrain pipeline and the
// SSovermap worldgen scheduler; this codebase has neither. These shims keep the
// ported module source byte-similar to upstream while always selecting the
// pure-DM reference implementations.
// =============================================================================

/// rustdream grid native helpers: always report "native unavailable".
/proc/rd_grid_smooth_noise(size, period, seed, throttled = FALSE)
        return null

/proc/rd_grid_warped_fbm(size, seed, scale = 24, warp_amp = 8, throttled = FALSE)
        return null

/proc/rd_grid_smooth_mask(list/mask, size, passes, throttled = FALSE)
        return null

/proc/rd_grid_distance_field(list/mask, size, from_truthy = TRUE, throttled = FALSE)
        return null

/proc/rd_grid_flood_reach(list/walkable, list/seeds, size, seed_truthy = null, throttled = FALSE)
        return null

/proc/rd_grid_weighted_path(list/costs, size, src_idx, dst_idx, min_x, max_x, min_y, max_y, throttled = FALSE)
        return null

/proc/rd_grid_pipeline(size, list/ops, filter = null, post = null, throttled = FALSE)
        return null

/// Global appearance-baking target; never set on this codebase.
GLOBAL_VAR(rd_baked_appearance_target)

/// Budget tracker used by the recipe pipeline; a no-op here.
/datum/rd_planet_plan
        var/budget_spent = 0
        var/budget_limit = INFINITY

/datum/rd_planet_plan/proc/check_budget(overhead = 0)
        return

/// Yields CPU like SSovermap.worldgen_yield did.
/proc/worldgen_yield_compat(throttled, min_iterations = 0)
        if(throttled)
                CHECK_TICK
        return

// ─── FAUNA SPAWNING ──────────────────────────────────────────────────────────
// VC2 registers spawn turfs with SSplanet_mobs for on-demand spawning. This
// codebase spawns directly with a hard population cap per site generation.

GLOBAL_VAR_INIT(mycelial_fauna_cap, 96)
GLOBAL_VAR_INIT(mycelial_fauna_spawned, 0)

/proc/mycelial_fauna_register(turf/spawn_turf, mob_type)
        if(!isturf(spawn_turf) || !ispath(mob_type))
                return
        if(GLOB.mycelial_fauna_spawned >= GLOB.mycelial_fauna_cap)
                return
        GLOB.mycelial_fauna_spawned++
        new mob_type(spawn_turf)
