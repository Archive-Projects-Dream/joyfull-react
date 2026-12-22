/**
 * # Ported Planet Turfs (from Shiptest)
 *
 * Turf families used by the ported planet generators: moon, shrouded,
 * waterplanet and asteroid. All of them derive from /turf/open/misc/asteroid
 * (like TG's own planetary surfaces, e.g. icemoon snow), which provides
 * floor_variance, dig_result, worm_chance and shovel digging behaviour.
 * planetary_atmos keeps them on the planet's gas mix after
 * override_turf_atmospheres().
 *
 * Ported from Shiptest's code/game/turfs/open/floor/plating/{moon,shrouded,waterplanet}.dm
 * with smoothing/lighting kept intact; icon assets live in _horizon/icons/turf.
 */

// ============================================================================
// MARK: MOON TURFS
// ============================================================================

/// Fine regolith dust, the default lunar surface.
/turf/open/misc/asteroid/moon
	gender = PLURAL
	name = "regolith"
	desc = "Supposedly poisonous to humanoids."
	baseturfs = /turf/open/misc/asteroid/moon_coarse
	icon = '_horizon/icons/turf/floors/moonsand.dmi'
	icon_state = "sand-255"
	base_icon_state = "sand"
	turf_flags = IS_SOLID
	footstep = FOOTSTEP_SAND
	barefootstep = FOOTSTEP_SAND
	clawfootstep = FOOTSTEP_SAND
	heavyfootstep = FOOTSTEP_GENERIC_HEAVY
	planetary_atmos = TRUE
	initial_gas_mix = AIRLESS_ATMOS
	slowdown = 0
	worm_chance = 0
	smoothing_flags = SMOOTH_BITMASK
	smoothing_groups = list(SMOOTH_GROUP_TURF_OPEN, SMOOTH_GROUP_FLOOR_ASH)
	canSmoothWith = list(SMOOTH_GROUP_CLOSED_TURFS, SMOOTH_GROUP_FLOOR_ASH)
	floor_variance = 0 // variance comes from bitmask smoothing, not random states
	dig_result = /obj/item/stack/ore/glass

/turf/open/misc/asteroid/moon/Initialize(mapload)
	. = ..()
	if(prob(83))
		add_overlay("sandalt_[rand(1, 5)]")

// Craters show through the smoothing mask as pre-dug pits, like Shiptest's
// surface_craters: 1 in 12 tiles starts excavated.
/turf/open/misc/asteroid/moon/lit/surface_craters/Initialize(mapload)
	. = ..()
	if(prob(8.3))
		getDug()

/turf/open/misc/asteroid/moon/broken_states()
	return list("[base_icon_state]_dug")

/turf/open/misc/asteroid/moon/lit
	light_range = 2
	light_power = 1
	light_color = COLOR_WHITE // should look liminal, due to moons lighting

/// Harder moonrock with crater variants, used for the "rocky" heat band.
/turf/open/misc/asteroid/moon_coarse
	name = "coarse regolith"
	desc = "Harder moonrock, less dusty."
	baseturfs = /turf/open/misc/asteroid/moon_coarse
	icon = '_horizon/icons/turf/planetary/moon.dmi'
	icon_state = "moonsand_coarse"
	base_icon_state = "moonsand_coarse"
	gender = PLURAL
	footstep = FOOTSTEP_SAND
	floor_variance = 0
	planetary_atmos = TRUE
	initial_gas_mix = AIRLESS_ATMOS
	worm_chance = 0
	dig_result = /obj/item/stack/ore/glass

/turf/open/misc/asteroid/moon_coarse/broken_states()
	return list("[base_icon_state]_dug")

/turf/open/misc/asteroid/moon_coarse/lit
	light_range = 2
	light_power = 1
	light_color = COLOR_WHITE

// Cratered highlands: variance picks a dug look on the [state]0 variant,
// mirroring Shiptest's moon_coarse surface_craters.
/turf/open/misc/asteroid/moon_coarse/lit/surface_craters/Initialize(mapload)
	. = ..()
	if(icon_state == "[base_icon_state]0")
		getDug()

// ============================================================================
// MARK: SHROUDED TURFS
// ============================================================================

/// Packed alien sand of the perpetually dark shrouded worlds.
/turf/open/misc/asteroid/shrouded
	gender = PLURAL
	name = "packed sand"
	desc = "Sand that has been packed into solid earth."
	baseturfs = /turf/open/misc/asteroid/shrouded
	icon = '_horizon/icons/turf/floors/shroudedsand.dmi'
	icon_state = "sand-255"
	base_icon_state = "sand"
	turf_flags = IS_SOLID
	footstep = FOOTSTEP_SAND
	barefootstep = FOOTSTEP_SAND
	clawfootstep = FOOTSTEP_SAND
	heavyfootstep = FOOTSTEP_GENERIC_HEAVY
	floor_variance = 0 // variance comes from the sandalt overlay below
	slowdown = 0
	worm_chance = 0
	planetary_atmos = TRUE
	// Shiptest uses a dense particle soup; keep it exotic but breathable-adjacent.
	initial_gas_mix = "o2=14;n2=82;co2=4;TEMP=248.15"
	smoothing_flags = SMOOTH_BITMASK
	smoothing_groups = list(SMOOTH_GROUP_TURF_OPEN, SMOOTH_GROUP_FLOOR_ASH)
	canSmoothWith = list(SMOOTH_GROUP_CLOSED_TURFS, SMOOTH_GROUP_FLOOR_ASH)
	dig_result = /obj/item/stack/ore/glass

/turf/open/misc/asteroid/shrouded/Initialize(mapload)
	. = ..()
	if(prob(83))
		add_overlay("sandalt_[rand(1, 5)]")

// ============================================================================
// MARK: WATERPLANET TURFS
// ============================================================================

/// Damp rocky ground lining the ocean floor and submerged caverns.
/turf/open/misc/asteroid/wateryrock
	gender = PLURAL
	name = "wet rocky ground"
	desc = "The ground has water flowing through it."
	baseturfs = /turf/open/misc/asteroid/wateryrock
	icon = '_horizon/icons/turf/planetary/jungle.dmi'
	icon_state = "wateryrock"
	base_icon_state = "wateryrock"
	turf_flags = IS_SOLID
	footstep = FOOTSTEP_FLOOR
	initial_gas_mix = "o2=22;n2=82;TEMP=255.37"
	planetary_atmos = TRUE
	floor_variance = 0
	worm_chance = 0

/// Surface ocean water of the aqua worlds. Dark and stormy.
/turf/open/water/stormy_planet
	color = "#1b364d"
	light_color = "#09121a"
	light_range = 2
	light_power = 1
	initial_gas_mix = "o2=22;n2=82;TEMP=255.37"
	baseturfs = /turf/open/water/stormy_planet

/// Lit surface variant used by the ocean biome, per Shiptest's stormy_planet_lit.
/turf/open/water/stormy_planet/lit
	baseturfs = /turf/open/water/stormy_planet/lit

/// Underground variant: no light source, same murky waters.
/turf/open/water/stormy_planet/underground
	light_range = 0
	initial_gas_mix = "o2=22;n2=82;TEMP=255.37"
	baseturfs = /turf/open/water/stormy_planet/underground

// ============================================================================
// MARK: ASTEROID TURFS
// ============================================================================

/// Airless, smoothed asteroid sand used by the asteroid field generator.
/turf/open/misc/asteroid/field
	name = "asteroid sand"
	planetary_atmos = FALSE
	initial_gas_mix = AIRLESS_ATMOS
	worm_chance = 0

/// Airless ice shelf found in cold pockets of asteroid fields.
/turf/open/misc/asteroid/snow/field_ice
	name = "ice shelf"
	desc = "A sheet of ancient ice, out here of all places."
	baseturfs = /turf/open/misc/asteroid/snow/field_ice
	initial_gas_mix = AIRLESS_ATMOS
	planetary_atmos = FALSE
	slowdown = 0
	floor_variance = 0

// ============================================================================
// MARK: WHITESANDS TURFS
// ============================================================================

/// Salted sand - the default whitesands surface.
/turf/open/misc/asteroid/whitesands
	gender = PLURAL
	name = "salted sand"
	desc = "Sand, but salted. Gruesome."
	baseturfs = /turf/open/misc/asteroid/whitesands
	icon = '_horizon/icons/turf/planetary/whitesands.dmi'
	icon_state = "sand"
	base_icon_state = "sand"
	turf_flags = IS_SOLID
	footstep = FOOTSTEP_SAND
	barefootstep = FOOTSTEP_SAND
	clawfootstep = FOOTSTEP_SAND
	heavyfootstep = FOOTSTEP_GENERIC_HEAVY
	planetary_atmos = TRUE
	initial_gas_mix = "o2=5;n2=10;TEMP=248.15"
	slowdown = 0
	worm_chance = 0
	smoothing_flags = SMOOTH_BITMASK
	smoothing_groups = list(SMOOTH_GROUP_TURF_OPEN, SMOOTH_GROUP_FLOOR_ASH)
	canSmoothWith = list(SMOOTH_GROUP_CLOSED_TURFS, SMOOTH_GROUP_FLOOR_ASH)
	floor_variance = 0 // variance comes from the sandalt overlay below
	dig_result = /obj/item/stack/ore/glass

/turf/open/misc/asteroid/whitesands/Initialize(mapload)
	. = ..()
	if(prob(83))
		add_overlay("sandalt_[rand(1, 5)]")

/turf/open/misc/asteroid/whitesands/broken_states()
	return list("sand_dug")

/turf/open/misc/asteroid/whitesands/rocky
	desc = "Rocky, salted sand. Still grim."

/turf/open/misc/asteroid/whitesands/rocky/Initialize(mapload)
	. = ..()
	add_overlay("sandalt_[rand(6, 9)]")

/// Dried sand - the cracked dry riverbeds.
/turf/open/misc/asteroid/whitesands/dried
	name = "dried sand"
	desc = "Sand that has long since been drained of moisture."
	baseturfs = /turf/open/misc/asteroid/whitesands/dried
	icon_state = "dried_up"
	base_icon_state = "dried_up"
	//footstep = FOOTSTEP_ASTEROID

/// Purple grass - the whitesands flora strips.
/turf/open/misc/asteroid/whitesands/grass
	name = "purple grass"
	desc = "The few known flora on Whitesands are in a purplish color."
	baseturfs = /turf/open/misc/asteroid/whitesands/grass/dead
	icon = '_horizon/icons/turf/floors/whitesands_grass.dmi'
	icon_state = "ws_grass"
	base_icon_state = "ws_grass"
	footstep = FOOTSTEP_GRASS
	smoothing_flags = SMOOTH_BITMASK
	smoothing_groups = list(SMOOTH_GROUP_TURF_OPEN, SMOOTH_GROUP_FLOOR_GRASS)
	canSmoothWith = list(SMOOTH_GROUP_CLOSED_TURFS, SMOOTH_GROUP_FLOOR_GRASS)

/// Dead grass - the greyed-out strips.
/turf/open/misc/asteroid/whitesands/grass/dead
	name = "dead grass"
	desc = "The few known flora on Whitesands also don't tend to live for very long, especially after the war."
	color = "#ddffb3"
	baseturfs = /turf/open/misc/asteroid/whitesands

// ============================================================================
// MARK: ROCKPLANET TURFS
// ============================================================================

/// Iron sand - the default rockplanet surface.
/turf/open/misc/asteroid/rockplanet
	gender = PLURAL
	name = "iron sand"
	desc = "Sand loaded with iron oxide. Rust-world."
	baseturfs = /turf/open/misc/asteroid/rockplanet
	icon = '_horizon/icons/turf/floors/rockplanet_dry.dmi'
	icon_state = "rock-255"
	base_icon_state = "rock"
	turf_flags = IS_SOLID
	footstep = FOOTSTEP_SAND
	barefootstep = FOOTSTEP_SAND
	clawfootstep = FOOTSTEP_SAND
	heavyfootstep = FOOTSTEP_GENERIC_HEAVY
	planetary_atmos = TRUE
	// Shiptest rockplanet: CO2-heavy, mildly toxic
	initial_gas_mix = "co2=5;n2=1;TEMP=255.37"
	slowdown = 0
	worm_chance = 0
	smoothing_flags = SMOOTH_BITMASK
	smoothing_groups = list(SMOOTH_GROUP_TURF_OPEN, SMOOTH_GROUP_FLOOR_ASH)
	canSmoothWith = list(SMOOTH_GROUP_CLOSED_TURFS, SMOOTH_GROUP_FLOOR_ASH)
	floor_variance = 0 // variance comes from the rockalt overlay below
	dig_result = /obj/item/stack/ore/glass

/turf/open/misc/asteroid/rockplanet/Initialize(mapload)
	. = ..()
	if(prob(80))
		add_overlay("rockalt_[rand(1, 4)]")

/// Cracked iron sand - the cave floor.
/turf/open/misc/asteroid/rockplanet/cracked
	name = "iron cracked sand"
	icon = '_horizon/icons/turf/floors/rockplanet_caves.dmi'
	baseturfs = /turf/open/misc/asteroid/rockplanet
	smoothing_groups = list(SMOOTH_GROUP_TURF_OPEN, SMOOTH_GROUP_FLOOR_ASH_ROCKY)
	canSmoothWith = list(SMOOTH_GROUP_CLOSED_TURFS, SMOOTH_GROUP_FLOOR_ASH_ROCKY)
	floor_variance = 0

/// Wet iron sand - the wetlands.
/turf/open/misc/asteroid/rockplanet/wet
	icon = '_horizon/icons/turf/floors/rockplanet_wet.dmi'

/// Snowy iron sand - the icecaps.
/turf/open/misc/asteroid/rockplanet/snow
	baseturfs = /turf/open/misc/asteroid/rockplanet
