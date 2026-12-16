
// ========================================
// MARK: WATERPLANET SURFACE BIOMES
// ========================================

/// Stormy open ocean - the whole surface of an aqua world
/datum/biome/ocean/stormy
	open_turf_type = /turf/open/water/stormy_planet/lit
	flora_density = 0
	fauna_density = 1.4
	fauna_types = list(
		/mob/living/basic/carp = 6,
	)
	feature_density = 0

// ========================================
// MARK: WATERPLANET CAVE BIOMES
// ========================================

/// Waterplanet cave - dry chambers with oxygen pockets
/datum/biome/cave/waterplanet
	open_turf_type = /turf/open/misc/asteroid/wateryrock
	closed_turf_type = /turf/closed/mineral/random/waterplanet
	flora_density = 4
	flora_types = list(
		/obj/structure/flora/rock = 1,
		/obj/structure/flora/rock/pile = 6,
	)
	fauna_density = 1
	fauna_types = list(
		/mob/living/basic/bear = 5,
		/mob/living/basic/mining/lobstrosity = 1,
	)
	feature_density = 0.5
	feature_types = list(
		/obj/structure/vein/waterplanet = 6,
		/obj/structure/vein/waterplanet/classtwo = 4,
		/obj/structure/vein/waterplanet/classthree = 2,
	)

/// Flooded cave - the ceiling gave in ages ago
/datum/biome/cave/waterplanet/flooded
	open_turf_type = /turf/open/water/stormy_planet/underground

/// Partially flooded cave - patches of dry rock between pools
/datum/biome/cave/waterplanet/flooded/partially
	open_turf_type = /turf/open/misc/asteroid/wateryrock

/// Carp den - open water thick with hostile life
/datum/biome/cave/waterplanet/flooded/carpden
	open_turf_type = /turf/open/misc/asteroid/wateryrock
	flora_types = list(
		/obj/structure/flora/rock = 1,
		/obj/structure/flora/rock/pile = 6,
	)
	fauna_density = 6
	fauna_types = list(
		/mob/living/basic/carp = 60,
		/mob/living/basic/carp/mega = 20,
	)

/// Spider nest - webbed dry galleries
/datum/biome/cave/waterplanet/spider
	open_turf_type = /turf/open/misc/asteroid/wateryrock
	closed_turf_type = /turf/closed/mineral/random/waterplanet
	flora_density = 2
	flora_types = list(
		/obj/structure/flora/rock = 1,
		/obj/structure/spider/stickyweb = 6,
	)
	fauna_density = 3
	fauna_types = list(
		/mob/living/basic/spider/giant/tarantula = 20,
		/mob/living/basic/spider/giant/hunter = 8,
		/mob/living/basic/spider/giant/viper = 1,
	)

/// Fault line - rock split by tectonic shifts, mostly dry
/datum/biome/cave/waterplanet/fault
	open_turf_type = /turf/open/misc/asteroid/wateryrock
	flora_density = 0
	fauna_density = 0
