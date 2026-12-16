/**
 * SAND/DESERT BIOMES
 * Used by the desert and whitesands planet generators.
 *
 * SandGenerator values (whitesands): mushroom
 * dunes, dead-grass strips with whitesands pines, icecaps, riverbeds,
 * sulfur plains and volcanic/acidic caves. Turfs map onto the ported
 * /turf/open/misc/asteroid/whitesands family.
 */

// ========================================
// MARK: SURFACE BIOMES
// ========================================

/// Base sand biome - white dunes with ash mushrooms
/datum/biome/sand
	open_turf_type = /turf/open/misc/asteroid/whitesands
	flora_density = 3
	flora_types = list(
		/obj/structure/flora/ash/leaf_shroom = 4,
		/obj/structure/flora/ash/cap_shroom = 4,
		/obj/structure/flora/ash/stem_shroom = 4,
	)
	feature_density = 0.1
	feature_types = list(
		/obj/structure/geyser/random = 8,
		/obj/structure/vein/sand = 8,
		/obj/structure/vein/sand/classtwo = 4,
		/obj/structure/vein/sand/classtwo/rare = 2,
		/obj/structure/vein/sand/classthree = 2,
		/obj/structure/vein/sand/classthree/rare = 1,
	)
	fauna_density = 4
	fauna_types = list(
		/mob/living/basic/mining/goliath = 50,
		/mob/living/basic/mining/basilisk = 40,
		/mob/living/basic/mining/legion = 30,
		/mob/living/basic/mining/goldgrub = 10,
	)

/// Wasteland sand - debris and wreckage
/datum/biome/sand/wasteland
	open_turf_type = /turf/open/misc/asteroid/whitesands
	flora_density = 20
	flora_types = list(
		/obj/structure/flora/ash/leaf_shroom = 4,
		/obj/structure/flora/ash/cap_shroom = 4,
		/obj/structure/flora/ash/stem_shroom = 4,
		/obj/effect/decal/remains/human = 4,
		/obj/effect/spawner/random/maintenance = 40,
	)

/// Grassy areas - whitesands pines and cacti
/datum/biome/sand/grass
	open_turf_type = /turf/open/misc/asteroid/whitesands/grass
	flora_density = 5
	flora_types = list(
		/obj/structure/flora/ash/cacti = 2,
		/obj/structure/flora/ash/fern = 4,
		/obj/structure/flora/tree/tall/whitesands = 4,
		/obj/structure/flora/rock = 3,
		/obj/structure/flora/rock/pile = 3,
	)

/// Dead grass - petrified trunks
/datum/biome/sand/grass/dead
	open_turf_type = /turf/open/misc/asteroid/whitesands/grass/dead
	flora_density = 5
	flora_types = list(
		/obj/structure/flora/ash/leaf_shroom = 2,
		/obj/structure/flora/ash/cap_shroom = 2,
		/obj/structure/flora/ash/stem_shroom = 2,
		/obj/structure/flora/ash/fern = 4,
		/obj/structure/flora/tree/dead/barren = 4,
		/obj/structure/flora/rock = 3,
		/obj/structure/flora/rock/pile = 3,
	)

/// Ice cap on sand - frozen dunes
/datum/biome/sand/icecap
	open_turf_type = /turf/open/misc/asteroid/snow
	flora_density = 4
	flora_types = list(
		/obj/structure/flora/ash/leaf_shroom = 2,
		/obj/structure/flora/ash/cap_shroom = 2,
		/obj/structure/flora/ash/stem_shroom = 2,
		/obj/structure/flora/rock = 3,
		/obj/structure/flora/rock/pile = 3,
	)

/// Riverbed - dried river channels
/datum/biome/sand/riverbed
	open_turf_type = /turf/open/misc/asteroid/whitesands/dried
	flora_density = 0
	fauna_density = 4
	fauna_types = list(
		/mob/living/basic/mining/goliath = 40,
		/mob/living/basic/mining/basilisk = 30,
		/mob/living/basic/mining/legion = 20,
		/mob/living/basic/mining/goldgrub = 10,
	)

/// Sulfur plains - hot volcanic sand flats
/datum/biome/sand/sulfur_plains
	open_turf_type = /turf/open/misc/asteroid/whitesands
	flora_density = 0
	feature_density = 1.4
	feature_types = list(
		/obj/structure/geyser/random = 1,
	)
	fauna_density = 0

// ========================================
// MARK: CAVE BIOMES
// ========================================

/// Sand cave - rocky tunnels under the dunes
/datum/biome/cave/sand
	open_turf_type = /turf/open/misc/asteroid/whitesands
	closed_turf_type = /turf/closed/mineral/random
	flora_density = 4
	flora_types = list(
		/obj/structure/flora/rock = 4,
		/obj/structure/flora/rock/pile = 4,
		/obj/structure/flora/ash/fern = 2,
		/obj/structure/flora/ash/whitesands/puce = 1,
	)
	feature_density = 1
	feature_types = list(
		/obj/structure/vein/sand = 8,
		/obj/structure/geyser/random = 4,
		/obj/structure/vein/sand/classtwo = 4,
	)
	fauna_density = 4
	fauna_types = list(
		/mob/living/basic/mining/goliath = 50,
		/mob/living/basic/mining/basilisk = 40,
		/mob/living/basic/mining/legion = 30,
		/mob/living/basic/mining/goldgrub = 10,
	)

/// Deep sand cave - richer ores, meaner fauna
/datum/biome/cave/sand/deep
	open_turf_type = /turf/open/misc/asteroid/whitesands
	closed_turf_type = /turf/closed/mineral/random
	flora_density = 0
	fauna_density = 4
	fauna_types = list(
		/mob/living/basic/mining/goliath = 50,
		/mob/living/basic/mining/basilisk = 40,
		/mob/living/basic/mining/legion = 30,
		/mob/living/basic/mining/goldgrub = 20,
	)

/// Volcanic sand cave - hot dry tunnels
/datum/biome/cave/sand/volcanic
	open_turf_type = /turf/open/misc/asteroid/whitesands/dried
	closed_turf_type = /turf/closed/mineral/random
	fauna_density = 2
	fauna_types = list(
		/mob/living/basic/mining/goliath = 50,
		/mob/living/basic/mining/basilisk = 40,
		/mob/living/basic/mining/legion = 30,
	)

/// Volcanic sand cave with lava
/datum/biome/cave/sand/volcanic/lava
	open_turf_type = /turf/open/lava/smooth

/// Acidic volcanic cave - murky pools
/datum/biome/cave/sand/volcanic/acidic
	open_turf_type = /turf/open/misc/asteroid/whitesands/dried
	flora_density = 0
