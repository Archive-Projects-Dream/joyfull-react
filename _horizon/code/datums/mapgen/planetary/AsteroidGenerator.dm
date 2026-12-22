/**
 * Asteroid Field Generator
 * Creates a scattered field of mineral-rich rocks drifting through space:
 * low gravity, no atmosphere, and carp-infested hollows between the ore.
 */
/datum/map_generator/planet_generator/asteroid
	primary_area_type = /area/planet/asteroid
	cave_area_type = /area/planet/cave/asteroid
	mountain_height = 0.7
	perlin_zoom = 20

	initial_closed_chance = 45
	smoothing_iterations = 20
	birth_limit = 4
	death_limit = 3

	// Hulks and habitat wrecks drifted into the field and stayed.
	surface_ruin_files = list(
		"_maps/RandomRuins/SpaceRuins/asteroid1.dmm",
		"_maps/RandomRuins/SpaceRuins/asteroid2.dmm",
		"_maps/RandomRuins/SpaceRuins/asteroid3.dmm",
	)
	underground_ruin_files = list(
		"_maps/RandomRuins/SpaceRuins/gondolaasteroid.dmm",
	)

	biome_table = list(
		BIOME_COLDEST = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/asteroid,
			BIOME_LOW_HUMIDITY = /datum/biome/asteroid,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/asteroid,
			BIOME_HIGH_HUMIDITY = /datum/biome/asteroid,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/asteroid,
		),
		BIOME_COLD = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/asteroid,
			BIOME_LOW_HUMIDITY = /datum/biome/asteroid,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/asteroid,
			BIOME_HIGH_HUMIDITY = /datum/biome/asteroid,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/asteroid,
		),
		BIOME_WARM = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/asteroid,
			BIOME_LOW_HUMIDITY = /datum/biome/asteroid,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/asteroid/carp,
			BIOME_HIGH_HUMIDITY = /datum/biome/asteroid/carp,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/asteroid,
		),
		BIOME_TEMPERATE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/asteroid,
			BIOME_LOW_HUMIDITY = /datum/biome/asteroid/carp,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/asteroid/carp,
			BIOME_HIGH_HUMIDITY = /datum/biome/asteroid/carp,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/asteroid/carp,
		),
		BIOME_HOT = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/asteroid,
			BIOME_LOW_HUMIDITY = /datum/biome/asteroid/carp,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/asteroid/carp,
			BIOME_HIGH_HUMIDITY = /datum/biome/asteroid/carp,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/asteroid/carp,
		),
		BIOME_HOTTEST = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/asteroid/carp,
			BIOME_LOW_HUMIDITY = /datum/biome/asteroid,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/asteroid,
			BIOME_HIGH_HUMIDITY = /datum/biome/asteroid/carp,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/asteroid/carp, //gee what a diverse place
		),
	)

	cave_biome_table = list(
		BIOME_COLDEST_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/cave/asteroid,
			BIOME_LOW_HUMIDITY = /datum/biome/cave/asteroid/ice,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/cave/asteroid/ice,
			BIOME_HIGH_HUMIDITY = /datum/biome/cave/asteroid/ice,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/cave/asteroid/ice,
		),
		BIOME_COLD_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/cave/asteroid,
			BIOME_LOW_HUMIDITY = /datum/biome/cave/asteroid,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/cave/asteroid,
			BIOME_HIGH_HUMIDITY = /datum/biome/cave/asteroid,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/cave/asteroid/ice,
		),
		BIOME_WARM_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/cave/asteroid,
			BIOME_LOW_HUMIDITY = /datum/biome/cave/asteroid,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/cave/asteroid,
			BIOME_HIGH_HUMIDITY = /datum/biome/cave/asteroid/carp_den,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/cave/asteroid/carp_den,
		),
		BIOME_HOT_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/cave/asteroid,
			BIOME_LOW_HUMIDITY = /datum/biome/cave/asteroid,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/cave/asteroid/carp_den,
			BIOME_HIGH_HUMIDITY = /datum/biome/cave/asteroid/carp_den,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/cave/asteroid/carp_den,
		),
	)
