/**
 * VOIDCREW PLANET GENERATORS
 * The five Voidcrew2 worlds (planets branch) as distinct generator profiles.
 *
 * Ported from Voidcrew2's voidcrew/datums/mapgen/planets/{snow,lava,beach,jungle,wasteland}.dm.
 * Each profile keeps Voidcrew's biome tables; Voidcrew's weather layer
 * (snow_storm/ash_storm/rain_storm/sand_storm) and ruin/river settings are
 * not ported (no weather wiring on this codebase yet).
 */

// ------------------------------ VC SNOW -------------------------------------

/*
/datum/map_generator/planet_generator/vc_snow
	primary_area_type = /area/planet/vc_snow
	cave_area_type = /area/planet/cave/vc_snow
	mountain_height = 0.45
	perlin_zoom = 55
	biome_table = list(
		BIOME_COLDEST = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/arctic/rocky,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/snow,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/icey/lake,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/icey,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/snow,
		),
		BIOME_COLD = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/arctic,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/arctic/rocky,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/snow/lush,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/snow,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/icey,
		),
		BIOME_WARM = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/snow/thawed,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/snow/forest,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/snow,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/snow/lush,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/icey,
		),
		BIOME_TEMPERATE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/snow/lush,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/snow/forest/dense,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/snow/forest/dense/christmas,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/snow/forest,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/snow/lush,
		),
		BIOME_HOT = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/snow,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/snow/forest,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/snow/thawed,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/snow/lush,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/snow,
		),
		BIOME_HOTTEST = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/snow/forest/dense,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/snow/forest,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/snow/thawed,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/snow/forest/dense,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/snow/thawed,
		),
	)

	cave_biome_table = list(
		BIOME_COLDEST_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/snow,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/snow,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/snow,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/snow,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/snow/ice,
		),
		BIOME_COLD_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/snow,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/snow,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/snow,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/snow/ice,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/snow/ice,
		),
		BIOME_WARM_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/snow,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/snow,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/snow/thawed,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/snow/thawed,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/snow,
		),
		BIOME_HOT_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/snow/thawed,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/snow/thawed,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/snow/thawed,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/snow/thawed,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/snow/thawed,
		),
	)

// ------------------------------ VC LAVA -------------------------------------

/datum/map_generator/planet_generator/vc_lava
	primary_area_type = /area/planet/vc_lava
	cave_area_type = /area/planet/cave/vc_lava
	mountain_height = 0.45
	perlin_zoom = 65

	biome_table = list(
		BIOME_COLDEST = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/lavaland,
		),
		BIOME_COLD = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/lavaland,
		),
		BIOME_WARM = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/lavaland,
		),
		BIOME_TEMPERATE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/lavaland,
		),
		BIOME_HOT = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/lavaland,
		),
		BIOME_HOTTEST = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/lavaland,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/lavaland,
		),
	)

	cave_biome_table = list(
		BIOME_COLDEST_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/lavaland,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/lavaland,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/lavaland,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/lavaland,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/lavaland,
		),
		BIOME_COLD_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/lavaland,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/lavaland,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/lavaland,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/lavaland,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/lavaland,
		),
		BIOME_WARM_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/lavaland,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/lavaland,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/lavaland,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/lavaland,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/lavaland,
		),
		BIOME_HOT_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/lavaland,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/lavaland,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/lavaland,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/lavaland,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/lavaland,
		),
	)

// ------------------------------ VC BEACH ------------------------------------

/datum/map_generator/planet_generator/vc_beach
	primary_area_type = /area/planet/vc_beach
	cave_area_type = /area/planet/cave/vc_beach
	mountain_height = 0.95
	perlin_zoom = 75

	biome_table = list(
		BIOME_COLDEST = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/grass,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/beach,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/beach/dense,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/ocean,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/ocean/deep,
		),
		BIOME_COLD = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/grass,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/beach,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/beach/dense,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/ocean,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/ocean/deep,
		),
		BIOME_WARM = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/grass,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/grass/dense,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/beach,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/ocean,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/ocean/deep,
		),
		BIOME_TEMPERATE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/beach/dense,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/jungle/dense,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/beach,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/beach,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/beach,
		),
		BIOME_HOT = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/jungle/dense,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/grass/dense,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/beach,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/ocean,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/ocean/deep,
		),
		BIOME_HOTTEST = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/grass,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/beach,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/beach,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/ocean,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/ocean/deep,
		),
	)

	cave_biome_table = list(
		BIOME_COLDEST_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/beach/cove,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/beach,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/beach/magical,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/beach,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/beach,
		),
		BIOME_COLD_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/beach,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/beach,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/beach,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/beach/magical,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/beach/cove,
		),
		BIOME_WARM_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/beach,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/beach,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/beach/magical,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/beach,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/beach,
		),
		BIOME_HOT_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/beach,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/beach,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/beach,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/beach/cove,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/beach,
		),
	)

// ------------------------------ VC JUNGLE -----------------------------------

/datum/map_generator/planet_generator/vc_jungle
	primary_area_type = /area/planet/vc_jungle
	cave_area_type = /area/planet/cave/vc_jungle
	mountain_height = 0.85
	perlin_zoom = 65

	biome_table = list(
		BIOME_COLDEST = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/jungle_wasteland,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/jungle_wasteland,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/jungle/plains,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/jungle/plains,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/mudlands,
		),
		BIOME_COLD = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/jungle_wasteland,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/jungle/plains,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/jungle/plains,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/mudlands,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/mudlands,
		),
		BIOME_WARM = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/jungle/plains,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/jungle/plains,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/mudlands,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/mudlands,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/jungle,
		),
		BIOME_TEMPERATE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/jungle/dense,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/mudlands,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/jungle/water,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/jungle/water,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/mudlands,
		),
		BIOME_HOT = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/jungle/plains,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/jungle,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/jungle,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/jungle/dense,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/jungle/dense,
		),
		BIOME_HOTTEST = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/jungle/dense,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/jungle/dense,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/mudlands,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/jungle/water,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/jungle/water,
		),
	)

	cave_biome_table = list(
		BIOME_COLDEST_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/jungle,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/jungle,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/jungle,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/jungle,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/jungle,
		),
		BIOME_COLD_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/jungle/dirt,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/jungle/dirt,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/jungle/dirt,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/jungle/dirt,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/jungle/dirt,
		),
		BIOME_WARM_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/jungle/dirt,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/jungle/dirt,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/jungle,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/jungle,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/jungle,
		),
		BIOME_HOT_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/jungle,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/jungle/dirt,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/lush,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/lush/bright,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/lush/bright,
		),
	)
*/
// ---------------------------- VC WASTELAND ----------------------------------

/datum/map_generator/planet_generator/vc_wasteland
	primary_area_type = /area/planet/vc_wasteland
	cave_area_type = /area/planet/cave/vc_wasteland
	mountain_height = 0.5
	perlin_zoom = 65

	biome_table = list(
		BIOME_COLDEST = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/ruins,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/wasteland/plains,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/wasteland,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/wasteland,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/wasteland/plains,
		),
		BIOME_COLD = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/wasteland,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/wasteland,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/wasteland/forest,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/ruins,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/wasteland/plains,
		),
		BIOME_WARM = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/wasteland,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/wasteland,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/wasteland/forest,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/wasteland/plains,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/nuclear,
		),
		BIOME_TEMPERATE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/nuclear,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/wasteland/forest,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/wasteland/forest,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/wasteland/plains,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/wasteland,
		),
		BIOME_HOT = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/wasteland,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/wasteland/forest,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/wasteland,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/nuclear,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/wasteland,
		),
		BIOME_HOTTEST = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/wasteland,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/wasteland/forest,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/wasteland,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/nuclear,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/nuclear,
		),
	)

	cave_biome_table = list(
		BIOME_COLDEST_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/wasteland,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/wasteland,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/mossy_stone,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/rubble,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/rubble,
		),
		BIOME_COLD_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/wasteland,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/wasteland,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/rubble,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/rubble,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/rubble,
		),
		BIOME_WARM_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/rubble,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/wasteland,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/wasteland,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/rubble,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/mossy_stone,
		),
		BIOME_HOT_CAVE = list(
			BIOME_LOWEST_HUMIDITY = /datum/biome/vc/cave/wasteland,
			BIOME_LOW_HUMIDITY = /datum/biome/vc/cave/wasteland,
			BIOME_MEDIUM_HUMIDITY = /datum/biome/vc/cave/rubble,
			BIOME_HIGH_HUMIDITY = /datum/biome/vc/cave/mossy_stone,
			BIOME_HIGHEST_HUMIDITY = /datum/biome/vc/cave/rubble,
		),
	)
