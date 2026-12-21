/**
 * VOIDCREW BIOMES
 * The five Voidcrew2 worlds (planets branch) as distinct biome sets:
 * snow/icey, lavaland, beach/ocean, jungle and wasteland/nuclear/ruins.
 *
 * Ported from Voidcrew2's voidcrew/datums/mapgen/biomes/. Voidcrew's
 * dangerous_mob_spawn_list tiers are folded into the regular fauna lists;
 * /beach mob variants, NPC hermits/pirates and spice pods exist only in
 * Voidcrew and are dropped or mapped onto the nearest local type
 * (polarbear -> /mob/living/basic/bear/snow, planetary spawners ->
 * lavaland_mob / ice_moon spawners). Turfs without local equivalents map
 * to the closest ones: misc/wasteland -> ashplanet, dust -> whitesands
 * sand, snow breathable -> icemoon snow, dirt/dry -> rockplanet sand.
 *
 * Flora uses the REAL Shiptest ports (see shiptest_flora.dm): puce
 * crystals, ash gardens, cave ferns, dead pines and tall dead trees,
 * instead of stand-ins.
 */

// ========================================
// MARK: VC SNOW SURFACE
// ========================================

/// VC snow - pine forests belonging to the packs
/datum/biome/vc/snow
	open_turf_type = /turf/open/misc/asteroid/snow
	flora_density = 10
	flora_types = list(
		/obj/structure/flora/tree/pine = 2,
		/obj/structure/flora/rock/icy = 2,
		/obj/structure/flora/rock/pile/icy = 2,
		/obj/structure/flora/grass/both = 6,
		/obj/structure/flora/ash/chilly = 2,
	)
	fauna_density = 1
	fauna_types = list(
		/mob/living/basic/mining/wolf = 40,
		/obj/structure/spawner/ice_moon = 3,
		/obj/structure/spawner/ice_moon/polarbear = 3,
		/mob/living/basic/bear/snow = 35,
		/mob/living/basic/mining/legion/snow = 20,
		/mob/living/basic/mining/goldgrub = 10,
		/mob/living/basic/mining/ice_demon = 5,
		/mob/living/basic/mining/ice_whelp = 5,
	)
	feature_density = 0.1
	feature_types = list(
		/obj/structure/spawner/ice_moon/demonic_portal = 1,
		/obj/structure/spawner/ice_moon/demonic_portal/ice_whelp = 1,
		/obj/structure/spawner/ice_moon/demonic_portal/snowlegion = 1,
	)

/// VC lush snow
/datum/biome/vc/snow/lush
	open_turf_type = /turf/open/misc/asteroid/snow
	flora_density = 30
	flora_types = list(
		/obj/structure/flora/grass/both = 1,
	)

/// VC thawed snow
/datum/biome/vc/snow/thawed
	open_turf_type = /turf/open/misc/dirt/jungle/dark
	flora_density = 40
	flora_types = list(
		/obj/structure/flora/bush/fullgrass = 1,
		/obj/structure/flora/bush/sparsegrass = 1,
		/obj/structure/flora/bush = 1,
		/obj/structure/flora/bush/flowers_pp = 1,
		/obj/structure/flora/bush/lavendergrass = 1,
	)

/// VC snow forest
/datum/biome/vc/snow/forest
	open_turf_type = /turf/open/misc/asteroid/snow
	flora_density = 15
	flora_types = list(
		/obj/structure/flora/tree/pine = 10,
		/obj/structure/flora/tree/dead = 3,
		/obj/structure/flora/grass/both = 4,
	)

/// VC dense snow forest
/datum/biome/vc/snow/forest/dense
	open_turf_type = /turf/open/misc/asteroid/snow
	flora_density = 25
	flora_types = list(
		/obj/structure/flora/tree/pine = 20,
		/obj/structure/flora/grass/both = 6,
		/obj/structure/flora/tree/dead = 3,
	)

/// VC christmas forest - pines, presents and way too much snow
/datum/biome/vc/snow/forest/dense/christmas
	open_turf_type = /turf/open/misc/asteroid/snow
	flora_density = 60
	flora_types = list(
		/obj/structure/flora/tree/pine = 500,
		/obj/structure/flora/tree/dead = 100,
		/obj/structure/flora/grass/both = 350,
		/obj/structure/flora/tree/pine/xmas/presents = 1,
	)
	feature_density = 10
	feature_types = list(
		/obj/item/gift = 50,
		/obj/item/gift/anything = 1,
		/obj/item/clothing/head/costume/santa = 1,
		/obj/item/storage/backpack/santabag = 1,
	)

/// VC arctic - open windswept flats, legion country
/datum/biome/vc/arctic
	open_turf_type = /turf/open/misc/asteroid/snow
	feature_density = 0.1
	feature_types = list(
		/obj/structure/statue/snow/snowman = 3,
		/obj/structure/statue/snow/snowlegion = 1,
	)
	fauna_density = 1
	fauna_types = list(
		/mob/living/basic/mining/wolf = 15,
		/obj/structure/spawner/ice_moon = 3,
		/obj/structure/spawner/ice_moon/polarbear = 3,
		/mob/living/basic/bear/snow = 15,
		/mob/living/basic/mining/legion/snow = 45,
		/mob/living/basic/mining/goldgrub = 15,
		/mob/living/basic/mining/ice_demon = 10,
		/mob/living/basic/mining/ice_whelp = 10,
	)

/// VC rocky arctic
/datum/biome/vc/arctic/rocky
	open_turf_type = /turf/open/misc/asteroid/snow
	flora_density = 5
	flora_types = list(
		/obj/structure/flora/rock/icy = 2,
		/obj/structure/flora/rock/pile/icy = 2,
	)

/// VC icey - frozen lakes, demon territory
/datum/biome/vc/icey
	open_turf_type = /turf/open/misc/asteroid/snow/ice
	fauna_density = 2
	fauna_types = list(
		/mob/living/basic/mining/wolf = 10,
		/mob/living/basic/bear/snow = 15,
		/mob/living/basic/mining/legion/snow = 15,
		/mob/living/basic/mining/goldgrub = 10,
		/mob/living/basic/mining/ice_demon = 30,
		/mob/living/basic/mining/ice_whelp = 25,
	)
	feature_density = 0.2
	feature_types = list(
		/obj/structure/spawner/ice_moon/demonic_portal = 1,
		/obj/structure/spawner/ice_moon/demonic_portal/ice_whelp = 1,
		/obj/structure/spawner/ice_moon/demonic_portal/snowlegion = 1,
	)

/// VC frozen lake
/datum/biome/vc/icey/lake
	open_turf_type = /turf/open/misc/ice

// ========================================
// MARK: VC SNOW CAVES
// ========================================

/// VC snow cave - dens and burrowers
/datum/biome/vc/cave/snow
	open_turf_type = /turf/open/misc/asteroid/icerock/standard_air
	closed_turf_type = /turf/closed/mineral/random/snow
	flora_density = 6
	flora_types = list(
		/obj/structure/flora/grass/both = 5,
		/obj/structure/flora/rock/pile = 1,
		/obj/structure/flora/ash/leaf_shroom = 1,
		/obj/structure/flora/ash/cap_shroom = 1,
		/obj/structure/flora/ash/stem_shroom = 1,
	)
	fauna_density = 2
	fauna_types = list(
		/mob/living/basic/mining/wolf = 30,
		/obj/structure/spawner/ice_moon = 3,
		/obj/structure/spawner/ice_moon/polarbear = 3,
		/mob/living/basic/bear/snow = 20,
		/mob/living/basic/mining/legion/snow = 20,
		/mob/living/basic/mining/goldgrub = 25,
		/mob/living/basic/mining/ice_demon = 10,
		/mob/living/basic/mining/ice_whelp = 10,
	)
	feature_density = 0.1
	feature_types = list(
		/obj/structure/spawner/ice_moon/demonic_portal = 1,
		/obj/structure/spawner/ice_moon/demonic_portal/ice_whelp = 1,
		/obj/structure/spawner/ice_moon/demonic_portal/snowlegion = 1,
	)

/// VC thawed snow cave
/datum/biome/vc/cave/snow/thawed
	open_turf_type = /turf/open/misc/dirt/jungle/dark
	closed_turf_type = /turf/closed/mineral/random/snow

/// VC ice cave
/datum/biome/vc/cave/snow/ice
	open_turf_type = /turf/open/misc/asteroid/snow/ice
	closed_turf_type = /turf/closed/mineral/random/snow

/// VC volcanic cave - whelps bask, demons hunt them
/datum/biome/vc/cave/volcanic
	open_turf_type = /turf/open/misc/asteroid/basalt
	closed_turf_type = /turf/closed/mineral/random/snow
	flora_density = 3
	flora_types = list(
		/obj/structure/flora/ash/leaf_shroom = 3,
		/obj/structure/flora/ash/cap_shroom = 3,
		/obj/structure/flora/ash/stem_shroom = 3,
	)
	fauna_density = 2
	fauna_types = list(
		/mob/living/basic/mining/wolf = 10,
		/obj/structure/spawner/ice_moon = 3,
		/obj/structure/spawner/ice_moon/polarbear = 3,
		/mob/living/basic/bear/snow = 10,
		/mob/living/basic/mining/legion/snow = 15,
		/mob/living/basic/mining/goldgrub = 15,
		/mob/living/basic/mining/ice_demon = 20,
		/mob/living/basic/mining/ice_whelp = 30,
	)

// ========================================
// MARK: VC LAVALAND
// ========================================

/// VC lavaland - flat basalt, megafauna country
/datum/biome/vc/lavaland
	open_turf_type = /turf/open/misc/asteroid/basalt/lava_land_surface
	flora_density = 3
	flora_types = list(
		/obj/structure/flora/rock/lava = 100,
	)
	feature_density = 3
	feature_types = list(
		/obj/structure/elite_tumor = 1,
		/obj/structure/geyser/random = 5,
	)
	fauna_density = 3
	fauna_types = list(
		/obj/effect/spawner/random/lavaland_mob = 50,
		/obj/structure/spawner/mining/goliath = 1,
	)

/// VC lavaland cave - nests instead of lone mobs
/datum/biome/vc/cave/lavaland
	open_turf_type = /turf/open/misc/asteroid/basalt/lava_land_surface
	closed_turf_type = /turf/closed/mineral/random/volcanic
	flora_density = 2
	flora_types = list(
		/obj/structure/flora/rock/lava = 70,
	)
	fauna_density = 3
	fauna_types = list(
		/obj/effect/spawner/random/lavaland_mob = 40,
		/obj/structure/spawner/mining/goliath = 5,
	)
	feature_density = 2
	feature_types = list(
		/obj/structure/elite_tumor = 1,
		/obj/structure/geyser/random = 7,
	)

// ========================================
// MARK: VC BEACH
// ========================================

/// VC beach grass - tame inland meadows
/datum/biome/vc/grass
	open_turf_type = /turf/open/floor/grass
	flora_density = 25
	flora_types = list(
		/obj/structure/flora/tree/jungle = 1,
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
		/obj/structure/flora/tree/palm = 1,
	)
	fauna_density = 1
	fauna_types = list(
		/mob/living/basic/butterfly = 1,
		/mob/living/basic/slime/pet = 1,
		/mob/living/basic/rabbit = 1,
		/mob/living/basic/chicken = 1,
		/mob/living/basic/chick = 1,
		/mob/living/basic/mouse = 1,
		/mob/living/basic/cow = 1,
		/mob/living/basic/deer = 1,
	)

/// VC dense grass - cak cats and snakes
/datum/biome/vc/grass/dense
	open_turf_type = /turf/open/floor/grass
	flora_density = 65
	fauna_density = 2
	fauna_types = list(
		/mob/living/basic/pet/cat/cak = 1,
		/mob/living/basic/butterfly = 4,
		/mob/living/basic/snake = 5,
		/mob/living/basic/slime/random = 3,
		/mob/living/basic/bee/toxin = 3,
	)

/// VC beach proper - chairs, balls and crabs
/datum/biome/vc/beach
	open_turf_type = /turf/open/misc/beach/sand
	fauna_density = 0.3
	fauna_types = list(
		/mob/living/basic/crab = 7,
		/mob/living/basic/turtle = 4,
	)
	feature_density = 3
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
	flora_density = 1
	flora_types = list(
		/obj/structure/flora/tree/palm = 1,
	)

/// VC dense beach - rocky debris
/datum/biome/vc/beach/dense
	open_turf_type = /turf/open/misc/beach/sand
	flora_density = 0.6
	flora_types = list(
		/obj/structure/flora/rock = 6,
		/obj/structure/flora/rock/pile = 1,
	)

/// VC ocean - carp under the surface
/datum/biome/vc/ocean
	open_turf_type = /turf/open/water/beach
	fauna_density = 0.4
	fauna_types = list(
		/mob/living/basic/carp = 1,
		/mob/living/basic/carp/mega = 2,
	)
	flora_density = 1
	flora_types = list(
		/obj/structure/flora/rock = 1,
		/obj/structure/flora/rock/pile = 1,
	)
	feature_density = 0.04
	feature_types = list(
		/obj/vehicle/ridden/lavaboat/dragon = 1,
	)

/// VC deep ocean - megacarp and worse
/datum/biome/vc/ocean/deep
	open_turf_type = /turf/open/water/deep_beach
	fauna_density = 0.6
	fauna_types = list(
		/mob/living/basic/carp = 6,
		/mob/living/basic/carp/mega = 2,
	)
	feature_density = 0.1
	feature_types = list(
		/obj/structure/spawner/mining/goliath = 1,
	)

// ========================================
// MARK: VC BEACH CAVES
// ========================================

/// VC beach cave
/datum/biome/vc/cave/beach
	open_turf_type = /turf/open/misc/beach/sand
	closed_turf_type = /turf/closed/mineral/random
	flora_density = 4
	flora_types = list(
		/obj/structure/flora/rock = 1,
		/obj/structure/flora/rock/pile = 6,
	)

/// VC beach cove
/datum/biome/vc/cave/beach/cove
	open_turf_type = /turf/open/misc/beach/sand
	closed_turf_type = /turf/closed/mineral/random
	flora_density = 6
	flora_types = list(
		/obj/structure/flora/tree/dead = 1,
		/obj/structure/flora/rock = 1,
		/obj/structure/flora/tree/pine = 3,
	)

/// VC magical beach cave
/datum/biome/vc/cave/beach/magical
	open_turf_type = /turf/open/misc/dirt/jungle
	closed_turf_type = /turf/closed/mineral/random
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

// ========================================
// MARK: VC JUNGLE
// ========================================

/// VC jungle - monkeys in the canopy
/datum/biome/vc/jungle
	open_turf_type = /turf/open/misc/grass/jungle
	flora_density = 20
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
	fauna_density = 0.3
	fauna_types = list(
		/mob/living/carbon/human/species/monkey = 5,
		/mob/living/basic/gorilla = 3,
		/mob/living/basic/spider/giant/tarantula = 1,
	)

/// VC dense jungle
/datum/biome/vc/jungle/dense
	open_turf_type = /turf/open/misc/dirt/jungle/dark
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
	fauna_density = 0.6
	fauna_types = list(
		/mob/living/basic/gorilla = 1,
		/mob/living/carbon/human/species/monkey = 3,
	)

/// VC jungle plains
/datum/biome/vc/jungle/plains
	open_turf_type = /turf/open/misc/grass/jungle
	flora_density = 7
	flora_types = list(
		/obj/structure/flora/grass/jungle/a/style_random = 1,
		/obj/structure/flora/tree/jungle = 1,
	)
	fauna_density = 1
	fauna_types = list(
		/mob/living/carbon/human/species/monkey = 1,
	)

/// VC mudlands
/datum/biome/vc/mudlands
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

/// VC jungle wasteland strip
/datum/biome/vc/jungle_wasteland
	open_turf_type = /turf/open/misc/dirt/jungle/wasteland

/// VC jungle water
/datum/biome/vc/jungle/water
	open_turf_type = /turf/open/water/jungle
	fauna_density = 1
	fauna_types = list(
		/mob/living/basic/carp = 1,
	)
	flora_density = 1
	flora_types = list(
		/obj/structure/flora/rock = 1,
	)

// ========================================
// MARK: VC JUNGLE CAVES
// ========================================

/// VC jungle cave
/datum/biome/vc/cave/jungle
	open_turf_type = /turf/open/misc/dirt/jungle
	closed_turf_type = /turf/closed/mineral/random/jungle
	flora_density = 5
	flora_types = list(
		/obj/structure/flora/rock/pile/jungle = 1,
		/obj/structure/flora/rock/pile = 1,
		/obj/structure/flora/rock = 1,
		/obj/structure/flora/ash/leaf_shroom = 1,
		/obj/structure/flora/ash/cap_shroom = 1,
		/obj/structure/flora/ash/stem_shroom = 1,
	)
	fauna_density = 1
	fauna_types = list(
		/mob/living/basic/mining/wolf = 1,
		/mob/living/basic/bear = 1,
		/mob/living/basic/bat = 1,
		/mob/living/basic/snake = 1,
	)

/// VC dirt jungle cave
/datum/biome/vc/cave/jungle/dirt
	open_turf_type = /turf/open/misc/dirt/jungle/wasteland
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

/// VC lush cave
/datum/biome/vc/cave/lush
	open_turf_type = /turf/open/misc/grass/jungle
	closed_turf_type = /turf/closed/mineral/random/jungle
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
	fauna_density = 1
	fauna_types = list(
		/mob/living/basic/bee/toxin = 1,
		/mob/living/basic/mushroom = 1,
		/mob/living/basic/pet/dog/corgi = 1,
	)

/// VC bright lush cave
/datum/biome/vc/cave/lush/bright
	open_turf_type = /turf/open/misc/grass/jungle
	flora_density = 40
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
	fauna_density = 1
	fauna_types = list(
		/mob/living/basic/lightgeist = 1,
	)
	feature_density = 0.1

// ========================================
// MARK: VC WASTELAND SURFACE
// ========================================

/// VC wasteland - dead trees, mines and shard-strewn dirt
/datum/biome/vc/wasteland
	open_turf_type = /turf/open/misc/ashplanet
	flora_density = 5
	flora_types = list(
		/obj/structure/flora/rock = 30,
		/obj/structure/flora/tree/dead/tall = 10,
		/obj/structure/flora/tree/dead_pine = 4,
		/obj/structure/flora/rock/volcano = 10,
		/obj/structure/flora/ash/cacti = 10,
	)
	feature_density = 3
	feature_types = list(
		/obj/item/bodypart/arm/right/robot = 40,
		/obj/item/assembly/prox_sensor = 40,
		/obj/effect/mine/explosive = 8,
		/obj/structure/geyser/random = 4,
		/obj/item/shard = 30,
		/obj/item/stack/cable_coil/cut = 30,
		/obj/item/stack/rods = 30,
		/obj/structure/spawner/ice_moon/demonic_portal = 3,
	)
	fauna_density = 7
	fauna_types = list(
		/mob/living/basic/spider/giant = 1,
		/mob/living/basic/spider/giant/tarantula = 1,
		/mob/living/basic/mining/legion = 3,
	)

/// VC wasteland plains - deadgrass and dust
/datum/biome/vc/wasteland/plains
	open_turf_type = /turf/open/misc/asteroid/whitesands
	flora_density = 45
	flora_types = list(
		/obj/structure/flora/bush/sparsegrass = 50,
		/obj/structure/flora/bush/fullgrass = 5,
		/obj/structure/flora/rock = 1,
	)
	fauna_density = 15
	fauna_types = list(
		/mob/living/basic/mining/legion = 3,
		/mob/living/basic/spider/giant = 1,
	)

/// VC wasteland forest - petrified woods
/datum/biome/vc/wasteland/forest
	open_turf_type = /turf/open/misc/asteroid/rockplanet
	flora_density = 25
	flora_types = list(
		/obj/structure/flora/tree/dead/tall = 35,
		/obj/structure/flora/tree/dead/barren = 10,
		/obj/structure/flora/bush = 10,
		/obj/structure/flora/bush/sparsegrass = 80,
		/obj/structure/flora/tree/dead_pine = 15,
	)

/// VC nuclear zone - green-glowing fallout
/datum/biome/vc/nuclear
	open_turf_type = /turf/open/misc/asteroid/snow
	feature_density = 2.5
	feature_types = list(
		/obj/effect/decal/cleanable/greenglow = 10,
		/obj/item/stack/ore/slag = 10,
		/obj/structure/flora/ash/cacti = 20,
		/obj/structure/spawner/ice_moon/demonic_portal = 1,
	)
	flora_density = 1
	flora_types = list(
		/obj/structure/flora/rock = 30,
		/obj/effect/decal/cleanable/greenglow = 30,
		/obj/structure/elite_tumor = 1,
	)
	fauna_density = 20
	fauna_types = list(
		/mob/living/basic/hivebot/range = 5,
		/mob/living/basic/spider/giant = 1,
		/mob/living/basic/spider/giant/tarantula = 1,
	)

/// VC ruins - rusted plating and barrels
/datum/biome/vc/ruins
	open_turf_type = /turf/open/floor/plating/rust
	feature_density = 5
	feature_types = list(
		/obj/structure/reagent_dispensers/fueltank = 6,
		/obj/item/shard = 12,
		/obj/item/stack/cable_coil/cut = 12,
		/obj/effect/mine/explosive = 2,
		/obj/item/food/canned/beans = 2,
		/obj/structure/mecha_wreckage/ripley = 6,
		/obj/structure/mecha_wreckage/ripley/mk2 = 2,
		/obj/structure/spawner/ice_moon/demonic_portal = 1,
	)
	flora_density = 1
	flora_types = list(
		/obj/structure/girder = 1,
	)
	fauna_density = 10
	fauna_types = list(
		/mob/living/basic/mining/legion = 15,
		/mob/living/basic/mining/watcher/magmawing = 1,
	)

// ========================================
// MARK: VC WASTELAND CAVES
// ========================================

/// VC wasteland cave - graves and rusted pickaxes
/datum/biome/vc/cave/wasteland
	open_turf_type = /turf/open/misc/asteroid/rockplanet
	closed_turf_type = /turf/closed/mineral/random/high_chance
	flora_density = 10
	flora_types = list(
		/obj/structure/flora/rock = 5,
		/obj/structure/flora/ash/leaf_shroom = 4,
		/obj/structure/flora/ash/cap_shroom = 4,
		/obj/structure/flora/ash/stem_shroom = 4,
		/obj/structure/flora/ash/cacti = 2,
		/obj/structure/flora/ash/tall_shroom = 4,
	)
	fauna_density = 1
	fauna_types = list(
		/mob/living/basic/wumborian_fugu = 15,
		/mob/living/basic/mining/wolf = 15,
		/obj/structure/spawner/ice_moon/demonic_portal = 1,
	)
	feature_density = 3
	feature_types = list(
		/obj/structure/closet/crate/grave/filled = 40,
		/obj/item/pickaxe/rusted = 40,
		/obj/item/pickaxe/diamond = 1,
		/obj/item/shovel/serrated/dull = 30,
		/obj/effect/decal/cleanable/greenglow = 30,
		/obj/item/stack/ore/slag = 60,
	)

/// VC rubble cave - collapsed tunnels
/datum/biome/vc/cave/rubble
	open_turf_type = /turf/open/floor/plating/rust
	closed_turf_type = /turf/closed/wall/rust
	flora_density = 1
	flora_types = list(
		/obj/structure/flora/rock = 1,
	)
	feature_density = 5
	feature_types = list(
		/obj/effect/spawner/random/maintenance = 10,
		/obj/item/stack/rods = 5,
		/obj/structure/closet/crate/secure/loot = 1,
		/obj/structure/reagent_dispensers/fueltank = 2,
		/obj/structure/girder = 2,
		/obj/item/shard = 2,
		/obj/item/stack/cable_coil/cut = 2,
		/obj/effect/mine/explosive = 2,
		/obj/item/healthanalyzer = 2,
		/obj/item/storage/medkit = 2,
	)
	fauna_density = 5
	fauna_types = list(
		/mob/living/basic/spider/giant/tarantula = 1,
		/mob/living/basic/mining/goliath = 20,
		/obj/structure/spawner/ice_moon/demonic_portal = 1,
	)

/// VC mossy stone cave - canisters and glowshrooms
/datum/biome/vc/cave/mossy_stone
	open_turf_type = /turf/open/misc/ashplanet
	closed_turf_type = /turf/closed/mineral/random/high_chance
	flora_density = 30
	flora_types = list(
		/obj/structure/flora/ash/glowshroom = 20,
	)
	feature_density = 5
	feature_types = list(
		/obj/effect/decal/cleanable/greenglow = 30,
		/obj/machinery/portable_atmospherics/canister/plasma = 15,
		/obj/machinery/portable_atmospherics/canister/miasma = 15,
		/obj/machinery/portable_atmospherics/canister/carbon_dioxide = 15,
		/obj/structure/geyser/random = 1,
	)
	fauna_density = 5
	fauna_types = list(
		/mob/living/basic/blob_minion/blobbernaut = 1,
		/mob/living/basic/mining/watcher/magmawing = 4,
		/mob/living/basic/mining/goldgrub = 3,
		/mob/living/basic/mining/legion = 3,
	)
