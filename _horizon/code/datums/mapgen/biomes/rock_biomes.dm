/**
 * ROCK BIOMES
 * Used by the rockplanet generator.
 *
 * RockGenerator values: russet stones, maguaro
 * cacti, arid gardens and cottongrass wetlands over iron sand, with
 * fern-and-puce caves. Netherworld migo/fugu map onto the nearest local
 * lavaland fauna (watchers, fugu, goliaths).
 */

// ========================================
// MARK: SURFACE BIOMES
// ========================================

/// Base rock biome - russet stones and cacti
/datum/biome/rock
	open_turf_type = /turf/open/misc/asteroid/rockplanet
	flora_density = 5
	flora_types = list(
		/obj/structure/flora/rock/rockplanet = 6,
		/obj/structure/flora/tree/cactus = 8,
		/obj/structure/flora/ash/cacti = 2,
		/obj/structure/flora/ash/garden/arid = 2,
	)
	feature_density = 0.25
	feature_types = list(
		/obj/structure/geyser/random = 80,
		/obj/structure/vein/rockplanet = 60,
		/obj/structure/vein/rockplanet/classtwo = 40,
		/obj/structure/vein/rockplanet/classthree = 10,
		/obj/structure/vein/rockplanet/classthree/rare = 5,
	)
	fauna_density = 3
	fauna_types = list(
		/mob/living/basic/wumborian_fugu = 30,
		/mob/living/basic/mining/goliath = 30,
		/mob/living/basic/mining/watcher = 50,
	)

/// Rock wetlands - cottongrass and geyser marsh
/datum/biome/rock/wetlands
	open_turf_type = /turf/open/misc/asteroid/rockplanet/wet
	flora_density = 5
	flora_types = list(
		/obj/structure/flora/rock/rockplanet = 6,
		/obj/structure/flora/tree/cactus = 8,
		/obj/structure/flora/ash/cacti = 2,
		/obj/structure/flora/grass/rockplanet/dead = 8,
		/obj/structure/flora/ash/garden/arid = 1,
	)
	fauna_density = 4
	fauna_types = list(
		/mob/living/basic/wumborian_fugu = 30,
		/mob/living/basic/mining/goliath = 10,
		/mob/living/basic/mining/watcher = 30,
	)

/// Rock icecap - frozen iron
/datum/biome/rock/icecap
	open_turf_type = /turf/open/misc/asteroid/rockplanet/snow
	flora_density = 1
	fauna_density = 2
	fauna_types = list(
		/mob/living/basic/mining/goliath = 30,
		/mob/living/basic/mining/watcher = 50,
	)

// ========================================
// MARK: CAVE BIOMES
// ========================================

/// Rock cave - cracked iron tunnels
/datum/biome/cave/rock
	open_turf_type = /turf/open/misc/asteroid/rockplanet/cracked
	closed_turf_type = /turf/closed/mineral/random
	flora_density = 4
	flora_types = list(
		/obj/structure/flora/rock/rockplanet = 8,
		/obj/structure/flora/rock/pile/rockplanet = 8,
		/obj/structure/flora/ash/fern = 4,
		/obj/structure/flora/ash/whitesands/puce = 2,
	)
	feature_density = 0.5
	feature_types = list(
		/obj/structure/vein/rockplanet = 3,
		/obj/structure/geyser/random = 2,
		/obj/structure/vein/rockplanet/classtwo = 2,
		/obj/structure/vein/rockplanet/classthree = 1,
	)
	fauna_density = 6
	fauna_types = list(
		/mob/living/basic/wumborian_fugu = 20,
		/mob/living/basic/mining/goliath = 30,
		/mob/living/basic/mining/watcher = 50,
		/mob/living/basic/mining/goldgrub = 20,
	)

/// Wet rock cave - ferns and glow
/datum/biome/cave/rock/wet
	open_turf_type = /turf/open/misc/asteroid/rockplanet/cracked
	flora_density = 5
	flora_types = list(
		/obj/structure/flora/rock/rockplanet = 8,
		/obj/structure/flora/rock/pile/rockplanet = 8,
		/obj/structure/flora/ash/fern = 6,
		/obj/structure/flora/ash/whitesands/puce = 4,
		/obj/structure/flora/ash/garden/arid = 2,
	)
	fauna_density = 4
	fauna_types = list(
		/mob/living/basic/wumborian_fugu = 30,
		/mob/living/basic/mining/goliath = 10,
		/mob/living/basic/mining/watcher = 30,
	)
