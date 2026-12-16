/**
 * Shrouded Planet Generator
 * Creates a perpetually dark world of packed alien sand, thick with
 * interference and guarded by xenofauna. Everything here hides something.
 */
/datum/map_generator/planet_generator/shrouded
	primary_area_type = /area/planet/shrouded
	cave_area_type = /area/planet/cave/shrouded
	mountain_height = 0.8
	perlin_zoom = 65

	// Whatever came here was swallowed by the storms long ago.
	surface_ruin_files = list(
		"_maps/RandomRuins/SpaceRuins/meatderelict.dmm",
		"_maps/RandomRuins/SpaceRuins/russian_derelict.dmm",
	)
	underground_ruin_files = list(
		"_maps/RandomRuins/SpaceRuins/old_infiltrator.dmm",
	)

	biome_table = list(
		BIOME_COLDEST = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/shrouded,
			BIOME_LOW_HUMIDITY = /datum/biome/shrouded,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/shrouded,
			BIOME_HIGH_HUMIDITY = /datum/biome/shrouded,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/shrouded,
		),
		BIOME_COLD = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/shrouded,
			BIOME_LOW_HUMIDITY = /datum/biome/shrouded,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/shrouded,
			BIOME_HIGH_HUMIDITY = /datum/biome/shrouded,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/shrouded,
		),
		BIOME_WARM = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/shrouded,
			BIOME_LOW_HUMIDITY = /datum/biome/shrouded,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/shrouded,
			BIOME_HIGH_HUMIDITY = /datum/biome/shrouded,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/shrouded,
		),
		BIOME_TEMPERATE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/shrouded,
			BIOME_LOW_HUMIDITY = /datum/biome/shrouded,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/shrouded/disturbed,
			BIOME_HIGH_HUMIDITY = /datum/biome/shrouded/disturbed,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/shrouded/disturbed,
		),
		BIOME_HOT = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/shrouded,
			BIOME_LOW_HUMIDITY = /datum/biome/shrouded,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/shrouded,
			BIOME_HIGH_HUMIDITY = /datum/biome/shrouded/disturbed,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/shrouded/disturbed,
		),
		BIOME_HOTTEST = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/shrouded,
			BIOME_LOW_HUMIDITY = /datum/biome/shrouded,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/shrouded/disturbed,
			BIOME_HIGH_HUMIDITY = /datum/biome/shrouded/disturbed,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/shrouded,
		),
	)

	cave_biome_table = list(
		BIOME_COLDEST_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/cave/shrouded,
			BIOME_LOW_HUMIDITY = /datum/biome/cave/shrouded,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/cave/shrouded,
			BIOME_HIGH_HUMIDITY = /datum/biome/cave/shrouded,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/cave/shrouded,
		),
		BIOME_COLD_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/cave/shrouded,
			BIOME_LOW_HUMIDITY = /datum/biome/cave/shrouded,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/cave/shrouded,
			BIOME_HIGH_HUMIDITY = /datum/biome/cave/shrouded,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/cave/shrouded,
		),
		BIOME_WARM_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/cave/shrouded,
			BIOME_LOW_HUMIDITY = /datum/biome/cave/shrouded,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/cave/shrouded/deep,
			BIOME_HIGH_HUMIDITY = /datum/biome/cave/shrouded/deep,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/cave/shrouded/deep,
		),
		BIOME_HOT_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/cave/shrouded/deep,
			BIOME_LOW_HUMIDITY = /datum/biome/cave/shrouded/deep,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/cave/shrouded/deep,
			BIOME_HIGH_HUMIDITY = /datum/biome/cave/shrouded/deep,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/cave/shrouded/deep,
		),
	)
