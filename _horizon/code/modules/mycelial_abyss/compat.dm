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
		return null
	if(GLOB.mycelial_fauna_spawned >= GLOB.mycelial_fauna_cap)
		return null
	GLOB.mycelial_fauna_spawned++
	return new mob_type(spawn_turf)

// ─── ZONE NPC SPAWNS (Voidcrew2 SSplanet_mobs shim) ─────────────────────────
// VC2's landmarks build an /datum/npc_spawn_context and ask SSplanet_mobs to
// spawn fauna through spawn_npc_in_zone(). We keep the same data surface but
// spawn immediately under the module-wide fauna cap; the Sovereign bypasses the
// cap because a Red-zone Sanctum without its boss would be an anticlimax.

/// Spawn context handed to zone fauna: the requesting generator datum and the
/// danger band (ZONE_GREEN / ZONE_YELLOW / ZONE_RED) of the spawn site.
/datum/npc_spawn_context
	/// Worldgen datum that requested the spawn.
	var/datum/source
	/// Danger band of the spawn site, kept so landmark scaling stays portable.
	var/zone_band

/datum/npc_spawn_context/New(datum/source, zone_band)
	src.source = source
	src.zone_band = zone_band

/// Voidcrew2's zone-aware NPC spawn; returns the spawned mob or null.
/proc/spawn_npc_in_zone(mob_type, turf/spawn_turf, datum/npc_spawn_context/context)
	if(!isturf(spawn_turf) || !ispath(mob_type))
		return null
	if(ispath(mob_type, /mob/living/simple_animal/hostile/mycelial_sovereign))
		return new mob_type(spawn_turf)
	return mycelial_fauna_register(spawn_turf, mob_type)

// ─── ZONE LOOT CACHES (Voidcrew2 zone_loot crates) ──────────────────────────
// Landmark caches whose stock scales with the danger band they were placed in.
// PopulateContents() runs lazily on first open, long after the landmark placer
// has stamped loot_zone, so the band always applies.

/obj/structure/closet/crate/zone_loot
	name = "survey cache"
	desc = "A weathered expedition crate stamped with an old survey guild mark."
	/// ZONE_GREEN / ZONE_YELLOW / ZONE_RED band this cache was placed in.
	var/loot_zone = ZONE_GREEN

/obj/structure/closet/crate/zone_loot/proc/loot_tier()
	return loot_zone == ZONE_RED ? 2 : (loot_zone == ZONE_YELLOW ? 1 : 0)

/obj/structure/closet/crate/zone_loot/expedition
	name = "expedition cache"
	desc = "A battered prospector crate of rope, tools and spare cells."

/obj/structure/closet/crate/zone_loot/expedition/PopulateContents()
	var/tier = loot_tier()
	new /obj/item/flashlight(src)
	new /obj/item/stack/cable_coil(src, 15 + tier * 10)
	if(tier >= 1)
		new /obj/item/pickaxe(src)
	if(tier >= 2)
		new /obj/item/gps(src)

/obj/structure/closet/crate/zone_loot/medical
	name = "medical cache"
	desc = "A sealed field-medic crate smelling of antiseptic and crushed lichen."
	icon_state = "medicalcrate"
	base_icon_state = "medicalcrate"

/obj/structure/closet/crate/zone_loot/medical/PopulateContents()
	var/tier = loot_tier()
	new /obj/item/stack/medical/bruise_pack(src, 2 + tier)
	new /obj/item/stack/medical/suture(src, 2 + tier)
	new /obj/item/stack/medical/ointment(src, 1 + tier)
	if(tier >= 2)
		new /obj/item/stack/spore_filter_poultice(src, 2)

/obj/structure/closet/crate/zone_loot/research
	name = "research cache"
	desc = "A stencilled science crate packed with sampling kits."
	icon_state = "scicrate"
	base_icon_state = "scicrate"

/obj/structure/closet/crate/zone_loot/research/PopulateContents()
	var/tier = loot_tier()
	new /obj/item/analyzer(src)
	new /obj/item/stack/ore/plasma(src, 2 + tier * 2)
	if(tier >= 1)
		new /obj/item/stack/ore/bluespace_crystal(src, tier)
	if(tier >= 2)
		new /obj/item/stack/ore/uranium(src, 3)

// ─── WANTED-LEDGER BUYBACKS (Voidcrew2 shop system) ─────────────────────────
// VC2's expedition shops price these entries off the wanted ledger. This
// codebase has no shop consumer yet; the datum keeps the ported entry data
// intact so a future ledger can pick it up unchanged.

/// One priced buyback entry: pay_credits per amount of item_path, with the
/// shop's restocking demand rolling between demand_min and demand_max.
/datum/shop_buyback
	var/name = "buyback"
	var/desc = ""
	var/category = "General"
	var/obj/item/item_path
	var/amount = 1
	var/pay_credits = 0
	var/demand_min = 1
	var/demand_max = 3

/datum/shop_buyback/general
