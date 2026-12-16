/**
 * JUNGLE BIOMES
 * Used by jungle planet generator
 */

// ========================================
// MARK: SURFACE BIOMES
// ========================================

/// Base jungle biome - dense vegetation
/datum/biome/jungle
	open_turf_type = /turf/open/misc/grass/jungle
	fauna_density = 0.3
	flora_density = 25
	feature_density = 0.05
	fauna_types = list(
		/mob/living/carbon/human/species/monkey = 5,
		/mob/living/basic/gorilla = 3,
		/mob/living/basic/spider/giant/tarantula = 1,
	)
	flora_types = list(
		/obj/structure/flora/grass/jungle/a/style_random = 1,
		/obj/structure/flora/grass/jungle/b/style_random = 1,
		/obj/structure/flora/tree/jungle = 1,
		/obj/structure/flora/rock/pile/jungle = 1,
		/obj/structure/flora/bush/jungle/a/style_random = 1,
		/obj/structure/flora/bush/jungle/b = 1,
		/obj/structure/flora/bush/jungle/c = 1,
		/obj/structure/flora/bush/large = 1,
	)
	feature_types = list(
		/obj/structure/geyser/random = 1,
	)

/// Dense jungle - extremely heavy vegetation
/datum/biome/jungle/dense
	open_turf_type = /turf/open/misc/dirt/jungle/dark
	fauna_density = 0.6
	flora_density = 30
	flora_types = list(
		/obj/structure/flora/grass/jungle/a/style_random = 1,
		/obj/structure/flora/grass/jungle/b/style_random = 1,
		/obj/structure/flora/tree/jungle = 2,
		/obj/structure/flora/rock/pile/jungle = 1,
		/obj/structure/flora/bush/jungle/a/style_random = 1,
		/obj/structure/flora/bush/jungle/b = 1,
		/obj/structure/flora/bush/jungle/c = 1,
		/obj/structure/flora/bush/large = 1,
	)
	fauna_types = list(
		/mob/living/basic/gorilla = 1,
		/mob/living/carbon/human/species/monkey = 3,
	)

/// Jungle water biome - rivers and ponds
/datum/biome/jungle/water
	open_turf_type = /turf/open/water/jungle
	fauna_density = 1
	fauna_types = list(
		/mob/living/basic/carp = 1,
	)
	flora_density = 1
	flora_types = list(
		/obj/structure/flora/rock = 1,
	)

/// Mudlands - dark dirt with sparse flora
/datum/biome/mudlands
	open_turf_type = /turf/open/misc/dirt/jungle/dark
	flora_density = 3
	flora_types = list(
		/obj/structure/flora/grass/jungle/a/style_random = 1,
		/obj/structure/flora/grass/jungle/b/style_random = 1,
		/obj/structure/flora/rock/pile/jungle = 1,
	)
	fauna_density = 0.05
	fauna_types = list(
		/mob/living/basic/spider/giant/tarantula = 1,
	)

// ========================================
// MARK: CAVE BIOMES
// ========================================

/// Jungle cave - dirt underground
/datum/biome/cave/jungle
	open_turf_type = /turf/open/misc/dirt/jungle
	closed_turf_type = /turf/closed/mineral/random/jungle
	fauna_density = 1
	flora_density = 5
	fauna_types = list(
		/mob/living/basic/mining/wolf = 1,
		/mob/living/basic/bear = 1,
		/mob/living/basic/bat = 1,
		/mob/living/basic/snake = 1,
	)
	flora_types = list(
		/obj/structure/flora/rock/pile/jungle = 1,
		/obj/structure/flora/rock/pile = 1,
		/obj/structure/flora/rock = 1,
		/obj/structure/flora/ash/leaf_shroom = 1,
		/obj/structure/flora/ash/cap_shroom = 1,
		/obj/structure/flora/ash/stem_shroom = 1,
	)

/// Dirt-heavy jungle cave
/datum/biome/cave/jungle/dirt
	open_turf_type = /turf/open/misc/dirt/jungle
	closed_turf_type = /turf/closed/mineral/random/jungle
	flora_density = 4
	flora_types = list(
		/obj/structure/flora/bush/jungle/a/style_random = 1,
		/obj/structure/flora/bush/jungle/b = 1,
		/obj/structure/flora/bush/jungle/c = 1,
		/obj/structure/flora/bush/large = 1,
		/obj/structure/flora/rock/pile/jungle/large = 1,
		/obj/structure/flora/grass/jungle/a/style_random = 1,
		/obj/structure/flora/grass/jungle/b/style_random = 1,
	)

/// Lush cave - grass floors with small trees
/datum/biome/cave/lush
	open_turf_type = /turf/open/misc/dirt/jungle
	closed_turf_type = /turf/closed/mineral/random/jungle
	fauna_density = 1
	flora_density = 50
	flora_types = list(
		/obj/structure/flora/tree/jungle/small = 1,
		/obj/structure/flora/bush/flowers_br = 1,
		/obj/structure/flora/bush/ferny = 1,
		/obj/structure/flora/bush/fullgrass = 1,
		/obj/structure/flora/bush/generic = 1,
		/obj/structure/flora/bush/grassy = 1,
		/obj/structure/flora/bush/lavendergrass = 1,
		/obj/structure/flora/bush/leafy = 1,
		/obj/structure/flora/bush/pale = 1,
		/obj/structure/flora/bush/pointy = 1,
		/obj/structure/flora/bush/flowers_pp = 1,
		/obj/structure/flora/bush/reed = 1,
		/obj/structure/flora/bush/sparsegrass = 1,
		/obj/structure/flora/bush/stalky = 1,
		/obj/structure/flora/bush/sunny = 1,
		/obj/structure/flora/bush/flowers_yw = 1,
		/obj/structure/flora/bush = 20,
		/obj/structure/flora/rock/pile/jungle = 1,
	)
	fauna_types = list(
		/mob/living/basic/bee/toxin = 1,
		/mob/living/basic/mushroom = 1,
		/mob/living/basic/pet/dog/corgi = 1,
	)

/// Bright lush cave - heavily vegetated underground
/datum/biome/cave/lush/bright
	fauna_density = 1
	flora_density = 40
	feature_density = 0.1
	flora_types = list(
		/obj/structure/flora/tree/jungle/small = 1,
		/obj/structure/flora/bush/grassy = 1,
		/obj/structure/flora/bush/ferny = 1,
		/obj/structure/flora/bush/fullgrass = 1,
		/obj/structure/flora/bush/generic = 1,
		/obj/structure/flora/bush/leafy = 1,
		/obj/structure/flora/bush/pale = 1,
		/obj/structure/flora/bush/pointy = 1,
		/obj/structure/flora/bush/reed = 1,
		/obj/structure/flora/bush/sparsegrass = 1,
		/obj/structure/flora/bush/stalky = 1,
		/obj/structure/flora/bush/sunny = 1,
		/obj/structure/flora/bush/flowers_yw = 1,
	)
	fauna_types = list(
		/mob/living/basic/lightgeist = 1,
	)
