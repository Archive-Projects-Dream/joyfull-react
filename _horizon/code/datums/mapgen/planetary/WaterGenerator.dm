/**
 * Water Planet Generator
 * Creates an ocean world where the surface is entirely stormy water and all
 * the interest is below: flooded cave systems, carp dens and spider nests
 * with dry oxygen pockets between them.
 */
/datum/map_generator/planet_generator/waterplanet
	primary_area_type = /area/planet/waterplanet
	cave_area_type = /area/planet/cave/waterplanet
	mountain_height = 0.40
	perlin_zoom = 55

	initial_closed_chance = 45
	smoothing_iterations = 20
	birth_limit = 4
	death_limit = 3

	// Surface ruins sit on the few rocks that break the waves.
	surface_ruin_files = list(
		"_maps/RandomRuins/SpaceRuins/meateor.dmm",
		"_maps/RandomRuins/SpaceRuins/pod_crash.dmm",
	)
	underground_ruin_files = list(
		"_maps/RandomRuins/IceRuins/icemoon_underground_hermit.dmm",
	)

	biome_table = list(
		BIOME_COLDEST = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_LOW_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_HIGH_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/ocean/stormy,
		),
		BIOME_COLD = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_LOW_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_HIGH_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/ocean/stormy,
		),
		BIOME_WARM = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_LOW_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_HIGH_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/ocean/stormy,
		),
		BIOME_TEMPERATE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_LOW_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_HIGH_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/ocean/stormy,
		),
		BIOME_HOT = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_LOW_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_HIGH_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/ocean/stormy,
		),
		BIOME_HOTTEST = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_LOW_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_HIGH_HUMIDITY = /datum/biome/ocean/stormy,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/ocean/stormy,
		),
	)

	cave_biome_table = list(
		BIOME_COLDEST_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/cave/waterplanet/fault,
			BIOME_LOW_HUMIDITY = /datum/biome/cave/waterplanet/fault,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/cave/waterplanet/flooded/carpden,
			BIOME_HIGH_HUMIDITY = /datum/biome/cave/waterplanet/flooded,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/cave/waterplanet/flooded/partially,
		),
		BIOME_COLD_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/cave/waterplanet/fault,
			BIOME_LOW_HUMIDITY = /datum/biome/cave/waterplanet/flooded,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/cave/waterplanet/flooded,
			BIOME_HIGH_HUMIDITY = /datum/biome/cave/waterplanet,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/cave/waterplanet,
		),
		BIOME_WARM_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/cave/waterplanet/flooded,
			BIOME_LOW_HUMIDITY = /datum/biome/cave/waterplanet/flooded,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/cave/waterplanet/flooded/partially,
			BIOME_HIGH_HUMIDITY = /datum/biome/cave/waterplanet,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/cave/waterplanet,
		),
		BIOME_HOT_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/cave/waterplanet/flooded,
			BIOME_LOW_HUMIDITY = /datum/biome/cave/waterplanet/flooded/carpden,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/cave/waterplanet/flooded/partially,
			BIOME_HIGH_HUMIDITY = /datum/biome/cave/waterplanet,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/cave/waterplanet,
		),
	)
