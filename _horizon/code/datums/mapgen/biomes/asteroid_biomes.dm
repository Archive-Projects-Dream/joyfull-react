
// ========================================
// MARK: ASTEROID SURFACE BIOMES
// ========================================

/// Open space between asteroid rocks
/datum/biome/asteroid
	open_turf_type = /turf/open/space/basic
	flora_density = 0
	fauna_density = 0

/// Carp-infested stretch of space, asteroid/carp
/datum/biome/asteroid/carp
	open_turf_type = /turf/open/space/basic
	fauna_density = 2
	fauna_types = list(
		/mob/living/basic/carp = 1,
	)

// ========================================
// MARK: ASTEROID CAVE BIOMES
// ========================================

/// Vanilla asteroid cave - dense mineral-filled rock
/datum/biome/cave/asteroid
	open_turf_type = /turf/open/misc/asteroid/field
	closed_turf_type = /turf/closed/mineral/random
	flora_density = 2
	flora_types = list(
		/obj/structure/flora/rock = 1,
		/obj/structure/flora/rock/pile = 1,
	)
	feature_density = 1
	feature_types = list(
		/obj/structure/spawner/mining/goliath = 3,
		/obj/structure/geyser/random = 1,
		/obj/structure/vein/asteroid = 5,
		/obj/structure/vein/asteroid/classtwo = 10,
		/obj/structure/vein/asteroid/classtwo/rare = 3,
		/obj/structure/vein/asteroid/classthree = 5,
		/obj/structure/vein/asteroid/classthree/rare = 1,
	)
	fauna_density = 6
	fauna_types = list(
		/mob/living/basic/mining/goliath = 25,
		/mob/living/basic/mining/basilisk = 25,
		/mob/living/basic/mining/hivelord = 25,
		/mob/living/basic/mining/goldgrub = 10,
	)

/// Ice pocket asteroid cave - frozen shut long ago
/datum/biome/cave/asteroid/ice
	open_turf_type = /turf/open/misc/asteroid/snow/field_ice
	closed_turf_type = /turf/closed/mineral/random
	flora_density = 0
	fauna_density = 2
	fauna_types = list(
		/mob/living/basic/mining/goliath = 25,
		/mob/living/basic/mining/basilisk = 25,
		/mob/living/basic/mining/hivelord = 25,
		/mob/living/basic/mining/goldgrub = 10,
	)

/// Carp den asteroid cave - hollowed out and colonized
/datum/biome/cave/asteroid/carp_den
	open_turf_type = /turf/open/misc/asteroid/field
	closed_turf_type = /turf/closed/mineral/random
	flora_density = 15
	flora_types = list(
		/obj/structure/flora/rock = 1,
		/obj/structure/flora/rock/pile = 1,
	)
	feature_density = 10
	feature_types = list(
		/obj/structure/geyser/random = 5,
		/obj/structure/spawner/mining/goliath = 5,
		/obj/structure/vein/asteroid = 10,
		/obj/structure/vein/asteroid/classtwo = 15,
		/obj/structure/vein/asteroid/classthree = 12,
	)
	fauna_density = 18
	fauna_types = list(
		/mob/living/basic/carp = 25,
		/mob/living/basic/carp/mega = 30,
	)
