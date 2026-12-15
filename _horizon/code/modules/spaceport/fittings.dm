/// Coordinates are one-based from the lower left of the unrotated shuttle template.
/// Each entry is (x, y, object type). Multiple items may share a work surface.
/datum/map_template/shuttle
	var/list/compartments

/datum/map_template/shuttle/horizon/delta
	compartments = list(
		"crew" = list(
			"name" = "Crew annex",
			"area" = /area/shuttle/horizon/delta/cafe,
			"options" = list(
				"stock" = list("name" = "Open floor", "description" = "Keep the cafeteria clear for expansion."),
				"bunks" = list(
					"name" = "Rest area",
					"description" = "Two additional beds for the crew.",
					"items" = list(
						list(24, 15, /obj/structure/bed),
						list(25, 15, /obj/structure/bed),
					),
				),
				"mess" = list(
					"name" = "Mess extension",
					"description" = "A dining table with two stools.",
					"items" = list(
						list(24, 15, /obj/structure/table),
						list(24, 14, /obj/structure/chair/stool),
						list(25, 15, /obj/structure/chair/stool),
					),
				),
			),
		),
		"cargo" = list(
			"name" = "Cargo annex",
			"area" = /area/shuttle/horizon/delta/cargo,
			"options" = list(
				"stock" = list("name" = "Open floor", "description" = "Leave room for extra freight."),
				"repair" = list(
					"name" = "Workshop",
					"description" = "A tool locker and a workbench with a mechanical toolbox.",
					"items" = list(
						list(23, 3, /obj/structure/closet/toolcloset),
						list(25, 3, /obj/structure/table),
						list(25, 3, /obj/item/storage/toolbox/mechanical),
					),
				),
				"rescue" = list(
					"name" = "Emergency supplies",
					"description" = "An emergency locker and a first aid station.",
					"items" = list(
						list(23, 3, /obj/structure/closet/emcloset),
						list(25, 3, /obj/structure/table),
						list(25, 3, /obj/item/storage/medkit/regular),
					),
				),
			),
		),
	)

/// Send only display data and occupied tiles to the deck viewer.
/datum/map_template/shuttle/proc/compartment_data()
	var/list/sections = list()
	for(var/id in compartments)
		var/list/section = compartments[id]
		var/list/choices = list()
		for(var/key in section["options"])
			var/list/option = section["options"][key]
			var/list/tiles = list()
			for(var/list/item as anything in option["items"])
				if(ispath(item[3], /obj/structure))
					tiles += list(list(item[1], item[2]))
			choices += list(list(
				"id" = key,
				"name" = option["name"],
				"description" = option["description"],
				"tiles" = tiles,
			))
		sections += list(list("id" = id, "name" = section["name"], "options" = choices))
	return sections

/datum/map_template/shuttle/proc/valid_fittings(list/fittings)
	if(isnull(fittings))
		return TRUE
	if(!islist(fittings) || length(fittings) > length(compartments))
		return FALSE
	for(var/id in fittings)
		if(!istext(id) || !compartments[id] || !istext(fittings[id]) || !compartments[id]["options"][fittings[id]])
			return FALSE
	return TRUE

/// The caller discards the entire staged hull on a map mismatch, before charging the buyer.
/datum/map_template/shuttle/proc/install_fittings(turf/origin, list/fittings)
	for(var/id in fittings)
		var/list/section = compartments[id]
		var/list/option = section["options"][fittings[id]]
		for(var/list/item as anything in option["items"])
			var/turf/target = locate(origin.x + item[1] - 1, origin.y + item[2] - 1, origin.z)
			if(!isopenturf(target) || !istype(get_area(target), section["area"]))
				return FALSE
			var/object_type = item[3]
			if(ispath(object_type, /obj/structure) && (locate(/obj/structure) in target || locate(/obj/machinery) in target))
				return FALSE
			new object_type(target)
	return TRUE
