// ========================================
// MARK: MOON SURFACE BIOMES
// ========================================

/// Base lunar surface - fine regolith, pre-dug crater pits, sparse features
/datum/biome/lunar
	open_turf_type = /turf/open/misc/asteroid/moon/lit/surface_craters
	flora_density = 0
	fauna_density = 0
	feature_density = 1
	feature_types = list(
		/obj/structure/vein/moon = 2,
		/obj/structure/vein/moon/classtwo = 4,
		/obj/structure/vein/moon/classthree = 1,
	)

/// Coarse regolith highlands - bare rock, impact debris
/datum/biome/lunar/rocky
	open_turf_type = /turf/open/misc/asteroid/moon_coarse/lit/surface_craters
	flora_density = 0
	fauna_density = 0
	feature_density = 0.3
	feature_types = list(
		/obj/structure/vein/moon = 1,
	)

// ========================================
// MARK: MOON CAVE BIOMES
// ========================================

/// Lunar cave - dust-choked tunnels; the veins themselves provide the defence
/datum/biome/cave/moon
	open_turf_type = /turf/open/misc/asteroid/moon
	closed_turf_type = /turf/closed/mineral/random/moon
	flora_density = 0
	fauna_density = 0
	feature_density = 0.1
	feature_types = list(
		/obj/structure/vein/moon = 6,
		/obj/structure/vein/moon/classtwo = 4,
		/obj/structure/vein/moon/classthree = 1,
	)

/// Deep lunar cave - kept for the deep band
/datum/biome/cave/moon/deep
	open_turf_type = /turf/open/misc/asteroid/moon
	closed_turf_type = /turf/closed/mineral/random/moon
	feature_density = 0.1
	feature_types = list(
		/obj/structure/vein/moon = 6,
		/obj/structure/vein/moon/classtwo = 4,
		/obj/structure/vein/moon/classthree = 1,
	)

// ========================================
// MARK: SHROUDED SURFACE BIOMES
// ========================================

/// Base shrouded surface - packed alien sand, silent and trackless
/datum/biome/shrouded
	open_turf_type = /turf/open/misc/asteroid/shrouded
	flora_density = 0
	fauna_density = 0
	feature_density = 0.1
	feature_types = list(
		/obj/structure/vein/shrouded = 4,
		/obj/structure/vein/shrouded/classtwo = 6,
		/obj/structure/vein/shrouded/classthree = 2,
	)

/// Disturbed ground
/// this variant stays for the hot band and keeps the same values
/datum/biome/shrouded/disturbed
	open_turf_type = /turf/open/misc/asteroid/shrouded
	flora_density = 0
	fauna_density = 0
	feature_density = 0.1
	feature_types = list(
		/obj/structure/vein/shrouded = 4,
		/obj/structure/vein/shrouded/classtwo = 6,
		/obj/structure/vein/shrouded/classthree = 2,
	)

// ========================================
// MARK: SHROUDED CAVE BIOMES
// ========================================

/// Shrouded cave - humid tunnels under the packed sand
/datum/biome/cave/shrouded
	open_turf_type = /turf/open/misc/asteroid/shrouded
	closed_turf_type = /turf/closed/mineral/random/shrouded
	flora_density = 0
	fauna_density = 0
	feature_density = 0.4
	feature_types = list(
		/obj/structure/vein/shrouded = 6,
		/obj/structure/vein/shrouded/classtwo = 4,
		/obj/structure/vein/shrouded/classthree = 2,
	)

/// Deep shrouded cave - kept for the deep band
/datum/biome/cave/shrouded/deep
	open_turf_type = /turf/open/misc/asteroid/shrouded
	closed_turf_type = /turf/closed/mineral/random/shrouded
	feature_density = 0.4
	feature_types = list(
		/obj/structure/vein/shrouded = 6,
		/obj/structure/vein/shrouded/classtwo = 4,
		/obj/structure/vein/shrouded/classthree = 2,
	)
