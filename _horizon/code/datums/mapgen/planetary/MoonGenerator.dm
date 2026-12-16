/**
 * Moon Planet Generator
 * Creates an airless regolith world pocked with craters and rich mineral tunnels
 */
/datum/map_generator/planet_generator/moon
	primary_area_type = /area/planet/moon
	cave_area_type = /area/planet/cave/moon
	mountain_height = 0.8
	perlin_zoom = 65

	// Airless, exposed crash sites and derelicts fit the dead surface best.
	surface_ruin_files = list(
		"_maps/RandomRuins/SpaceRuins/crashedship.dmm",
		"_maps/RandomRuins/SpaceRuins/derelict3.dmm",
	)
	underground_ruin_files = list(
		"_maps/RandomRuins/SpaceRuins/oldteleporter.dmm",
	)

	biome_table = list(
		BIOME_COLDEST = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/lunar,
			BIOME_LOW_HUMIDITY = /datum/biome/lunar,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/lunar,
			BIOME_HIGH_HUMIDITY = /datum/biome/lunar,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/lunar,
		),
		BIOME_COLD = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/lunar,
			BIOME_LOW_HUMIDITY = /datum/biome/lunar,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/lunar,
			BIOME_HIGH_HUMIDITY = /datum/biome/lunar,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/lunar,
		),
		BIOME_WARM = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/lunar,
			BIOME_LOW_HUMIDITY = /datum/biome/lunar,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/lunar,
			BIOME_HIGH_HUMIDITY = /datum/biome/lunar,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/lunar,
		),
		BIOME_TEMPERATE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/lunar,
			BIOME_LOW_HUMIDITY = /datum/biome/lunar,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/lunar,
			BIOME_HIGH_HUMIDITY = /datum/biome/lunar,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/lunar,
		),
		BIOME_HOT = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/lunar/rocky,
			BIOME_LOW_HUMIDITY = /datum/biome/lunar/rocky,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/lunar,
			BIOME_HIGH_HUMIDITY = /datum/biome/lunar,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/lunar,
		),
		BIOME_HOTTEST = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/lunar/rocky,
			BIOME_LOW_HUMIDITY = /datum/biome/lunar/rocky,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/lunar/rocky,
			BIOME_HIGH_HUMIDITY = /datum/biome/lunar/rocky,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/lunar,
		),
	)

	cave_biome_table = list(
		BIOME_COLDEST_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/cave/moon,
			BIOME_LOW_HUMIDITY = /datum/biome/cave/moon,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/cave/moon,
			BIOME_HIGH_HUMIDITY = /datum/biome/cave/moon,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/cave/moon,
		),
		BIOME_COLD_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/cave/moon,
			BIOME_LOW_HUMIDITY = /datum/biome/cave/moon,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/cave/moon,
			BIOME_HIGH_HUMIDITY = /datum/biome/cave/moon,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/cave/moon,
		),
		BIOME_WARM_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/cave/moon,
			BIOME_LOW_HUMIDITY = /datum/biome/cave/moon,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/cave/moon/deep,
			BIOME_HIGH_HUMIDITY = /datum/biome/cave/moon/deep,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/cave/moon/deep,
		),
		BIOME_HOT_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/cave/moon/deep,
			BIOME_LOW_HUMIDITY = /datum/biome/cave/moon/deep,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/cave/moon/deep,
			BIOME_HIGH_HUMIDITY = /datum/biome/cave/moon/deep,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/cave/moon/deep,
		),
	)
