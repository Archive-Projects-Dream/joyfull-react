/**
 * VOIDCREW BIOMES
 */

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

// ========================================
// MARK: VC JUNGLE
// ========================================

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


/// VC jungle wasteland strip
/datum/biome/vc/jungle_wasteland
	open_turf_type = /turf/open/misc/dirt/jungle/wasteland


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
