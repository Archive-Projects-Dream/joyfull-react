/*
 * ## Ship assembly
 *
 * Links the custom shuttle construction system (shuttle blueprints) to the shipyard:
 * a shuttle registered from blueprints must carry at least one engine welded to the
 * deck, making engines a required component of every player-built ship instead of
 * an afterthought. Without welded engines a frame cannot be christened at all.
 */

/// Counts the shuttle engines welded to the deck across the given turfs.
/proc/count_welded_ship_engines(list/turfs)
	var/welded_engines = 0
	for(var/turf/frame_turf in turfs)
		for(var/obj/machinery/power/shuttle_engine/engine in frame_turf)
			if(engine.is_welded() && engine.engine_power > 0 && valid_nozzle_mount(frame_turf, engine.orbital_exhaust()))
				welded_engines++
	return welded_engines

/datum/crafting_recipe/crude_shuttle_blueprints
	name = "Crude Shuttle Blueprints"
	result = /obj/item/shuttle_blueprints/crude
	reqs = list(
		/obj/item/paper = 5,
		/obj/item/stack/sheet/plastic = 1,
	)
	tool_paths = list(/obj/item/pen)
	time = 5 SECONDS
	category = CAT_TOOLS
