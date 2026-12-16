/**
 * BEACH/OCEAN BIOMES
 * Used by beach planet generator
 */

// ========================================
// MARK: SURFACE BIOMES
// ========================================

/// Base beach biome - sandy shores
/datum/biome/beach
	open_turf_type = /turf/open/misc/beach/sand
	fauna_density = 1
	flora_density = 5
	feature_density = 3
	fauna_types = list(
		/mob/living/basic/crab = 7,
		/mob/living/basic/turtle = 4,
	)
	flora_types = list(
		/obj/structure/flora/tree/palm = 1,
		/obj/structure/flora/rock = 2,
		/obj/structure/flora/rock/pile = 3,
		/obj/structure/flora/bush = 2,
	)
	feature_types = list(
		/obj/structure/chair/plastic = 7,
		/obj/item/toy/beach_ball = 12,
		/obj/structure/fluff/beach_umbrella = 20,
		/obj/structure/fluff/beach_umbrella/engine = 18,
		/obj/item/storage/cans/sixbeer = 2,
		/obj/item/cigarette/rollie/cannabis = 2,
		/obj/item/clothing/under/shorts/purple = 4,
		/obj/item/clothing/under/shorts/red = 4,
	)

/// Dense beach - heavier sand coverage
/datum/biome/beach/dense
	open_turf_type = /turf/open/misc/beach/sand
	flora_density = 0.6
	flora_types = list(
		/obj/structure/flora/rock = 6,
		/obj/structure/flora/rock/pile = 1,
	)

/// Beach jungle - tropical coastal vegetation
/datum/biome/beach_jungle
	open_turf_type = /turf/open/misc/dirt
	flora_density = 70
	flora_types = list(
		/obj/structure/flora/grass/jungle = 10,
		/obj/structure/flora/grass/jungle/b = 10,
		/obj/structure/flora/tree/jungle = 20,
		/obj/structure/flora/rock/pile/jungle = 5,
		/obj/structure/flora/bush/jungle = 50,
		/obj/structure/flora/bush/jungle = 40,
		/obj/structure/flora/bush/jungle = 35,
		/obj/structure/flora/bush/jungle = 10,
		/obj/structure/spacevine = 20,
		/obj/structure/flora/bush = 40,
	)

/// Grass biome - grassy coastal areas
/datum/biome/grass
	open_turf_type = /turf/open/floor/grass
	fauna_density = 1
	flora_density = 25
	fauna_types = list(
		/mob/living/basic/butterfly = 1,
		/mob/living/basic/rabbit = 1,
		/mob/living/basic/chicken = 1,
		/mob/living/basic/chick = 1,
		/mob/living/basic/mouse = 1,
		/mob/living/basic/cow = 1,
		/mob/living/basic/deer = 1,
	)
	flora_types = list(
		/obj/structure/flora/tree/jungle = 1,
		/obj/structure/flora/bush/flowers_br/style_random = 1,
		/obj/structure/flora/bush/ferny/style_random = 1,
		/obj/structure/flora/bush/fullgrass/style_random = 1,
		/obj/structure/flora/bush/generic/style_random = 1,
		/obj/structure/flora/bush/grassy/style_random = 1,
		/obj/structure/flora/bush/lavendergrass/style_random = 1,
		/obj/structure/flora/bush/leavy/style_random = 1,
		/obj/structure/flora/bush/pale/style_random = 1,
		/obj/structure/flora/bush/pointy/style_random = 1,
		/obj/structure/flora/bush/flowers_pp/style_random = 1,
		/obj/structure/flora/bush/reed/style_random = 1,
		/obj/structure/flora/bush/sparsegrass/style_random = 1,
		/obj/structure/flora/bush/stalky/style_random = 1,
		/obj/structure/flora/bush/stalky/style_random = 1,
		/obj/structure/flora/bush/sunny/style_random = 1,
		/obj/structure/flora/bush/flowers_yw/style_random = 1,
		/obj/structure/flora/tree/palm = 1,
		/obj/structure/flora/ash/garden/seaweed = 2,
	)

/// Dense grass - heavy grass coverage
/datum/biome/grass/dense
	fauna_density = 2
	flora_density = 70
	feature_density = 1.2
	fauna_types = list(
		/mob/living/basic/pet/cat/cak = 1,
		/mob/living/basic/butterfly = 4,
		/mob/living/basic/snake = 5,
		/mob/living/basic/bee/toxin = 3,
	)

/// Ocean biome - shallow water
/datum/biome/ocean
	open_turf_type = /turf/open/water/beach
	fauna_density = 0.8
	flora_density = 0.5
	feature_density = 0.04
	fauna_types = list(
		/mob/living/basic/carp = 1,
		/mob/living/basic/carp/mega = 2,
	)
	flora_types = list(
		/obj/structure/flora/rock = 1,
		/obj/structure/flora/rock/pile = 1,
	)
	feature_types = list(
		/obj/vehicle/ridden/lavaboat/dragon = 1,
	)

/// Deep ocean - deep water areas
/datum/biome/ocean/deep
	open_turf_type = /turf/open/water/deep_beach
	fauna_density = 1
	fauna_types = list(
		/mob/living/basic/carp = 6,
		/mob/living/basic/carp/mega = 2,
	)
	feature_density = 0.1
	feature_types = list(
		/obj/structure/spawner/mining/goliath = 1,
	)

// ========================================
// MARK: CAVE BIOMES
// ========================================

/// Beach cave - sandy underground chambers
/datum/biome/cave/beach
	open_turf_type = /turf/open/misc/beach/sand
	closed_turf_type = /turf/closed/mineral/random/jungle
	fauna_density = 1
	flora_density = 4
	fauna_types = list(
		/mob/living/basic/carp = 5,
	)
	flora_types = list(
		/obj/structure/flora/rock = 1,
		/obj/structure/flora/rock/pile = 6,
	)

/// Beach cove - coastal cave formations
/datum/biome/cave/beach/cove
	open_turf_type = /turf/open/misc/beach/sand
	flora_density = 20
	flora_types = list(
		/obj/structure/flora/tree/dead = 1,
		/obj/structure/flora/rock = 1,
		/obj/structure/flora/tree/pine = 3,
	)

/// Magical beach cave - enchanted underground
/datum/biome/cave/beach/magical
	open_turf_type = /turf/open/misc/dirt/jungle
	flora_density = 20
	flora_types = list(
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
	)
	fauna_density = 5
	fauna_types = list(
		/mob/living/basic/butterfly = 1,
		/mob/living/basic/slime/pet = 1,
		/mob/living/basic/lightgeist = 1,
	)
