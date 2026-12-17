// Sand
/turf/open/auto_turf/sand
	layer_name = list("red dirt", "sand", "rocky sand", "this layer does not exist", "call a coder")

/turf/open/auto_turf/sand/layer0
	icon_state = "sand_0"
	bleed_layer = 0

/turf/open/auto_turf/sand/layer1
	icon_state = "sand_1"
	bleed_layer = 1

/turf/open/auto_turf/sand/layer2
	icon_state = "sand_1_1"
	bleed_layer = 1
	variant = 1
	variant_prefix_name = "rocky"

/turf/open/auto_turf/sand_white
	layer_name = list("aged igneous", "wind swept dunes", "warn a coder", "warn a coder", "warn a coder")
	icon_state = "varadero_1"
	icon_prefix = "varadero"

//Ice
/turf/open/auto_turf/snow
	name = "auto-snow"
	icon = '_horizon/icons/turf/open/snow2.dmi'
	icon_state = "snow_0"
	icon_prefix = "snow"
	layer_name = list("icy dirt", "shallow snow", "deep snow", "very deep snow", "rock filled snow")

/turf/open/auto_turf/snow/layer0
	icon_state = "snow_0"
	bleed_layer = 0

/turf/open/auto_turf/snow/layer1
	icon_state = "snow_1"
	bleed_layer = 1

/turf/open/auto_turf/snow/layer2
	icon_state = "snow_2"
	bleed_layer = 2

/turf/open/auto_turf/snow/layer3
	icon_state = "snow_3"
	bleed_layer = 3

/turf/open/auto_turf/snow/layer4
	icon_state = "snow_4"
	bleed_layer = 4

// A null source selects the shared world atlas. Legacy states keep their original DMI.
// At equal priority a later entry may paint an earlier one only via an explicit pair.
/proc/terrain_material_catalog()
	var/static/list/catalog
	if(!catalog)
		var/list/definitions = list(
			new /datum/terrain_transition_material("sand_0", 0),
			new /datum/terrain_transition_material("varadero_0", 0, '_horizon/icons/turf/open/auto_sand.dmi'),
			new /datum/terrain_transition_material("snow_0", 0, '_horizon/icons/turf/open/snow2.dmi'),
			new /datum/terrain_transition_material("sand_1", 1, null, "sand"),
			new /datum/terrain_transition_material("sand_1_1", 1, '_horizon/icons/turf/open/auto_sand.dmi', "sand"),
			new /datum/terrain_transition_material("varadero_1", 1, '_horizon/icons/turf/open/auto_sand.dmi'),
			new /datum/terrain_transition_material("snow_1", 1, null, "snow", list("sand_1" = "snow_sand")),
			new /datum/terrain_transition_material("snow_2", 2, null, "snow", list("sand_1" = "snow_sand")),
			new /datum/terrain_transition_material("snow_3", 3, '_horizon/icons/turf/open/snow2.dmi', "snow"),
			new /datum/terrain_transition_material("snow_4", 4, '_horizon/icons/turf/open/snow2.dmi', "snow"),
		)
		catalog = list()
		for(var/datum/terrain_transition_material/material as anything in definitions)
			material.draw_order = length(catalog) + 1
			catalog[material.id] = material
	return catalog
