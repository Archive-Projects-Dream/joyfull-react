#define LANDING_SITE_MIN_LIFETIME (10 MINUTES)
#define LANDING_SITE_IDLE_TIME (5 MINUTES)
#define LANDING_SITE_COOLDOWN (5 MINUTES)

/// One location on the planet chart, with a physical stack allocated only when visited.
/datum/planet_landing_site
	var/datum/orbital_object/planet/planet
	var/id
	var/name
	var/chart_x
	var/chart_y
	var/site_type = "expedition"
	var/datum/virtual_level/landing_level
	var/list/obj/docking_port/stationary/berths
	var/generating = FALSE
	var/list/datum/orbital_object/shuttle/approaching_shuttles = list()
	var/loaded_at
	var/empty_since
	var/available_at = 0
	var/datum/level_allocation/releasing_stack

/datum/planet_landing_site/New(datum/orbital_object/planet/parent, site_id, site_name, x, y)
	planet = parent
	id = site_id
	if(!name)
		name = site_name
	chart_x = x
	chart_y = y

/datum/planet_landing_site/proc/build_terrain()
	var/generator_type = planet.map_generator_type
	if(!generator_type)
		return null
	var/datum/map_generator/planet_generator/generator = new generator_type()
	return generator.generate_planet_level("[planet.name] — [name]", planet.planet_size, planet.baseturf_type)

/datum/planet_landing_site/proc/ensure_loaded()
	if(generating)
		UNTIL(QDELETED(src) || !generating)
		return !QDELETED(src) && !QDELETED(landing_level)
	if(landing_level)
		return TRUE
	if(releasing_stack || world.time < available_at)
		return FALSE

	generating = TRUE
	var/list/result
	try
		result = build_terrain()
	catch(var/exception/error)
		log_world("ORBITAL: Generation failed for [planet?.name] / [name]: [error]")
	generating = FALSE
	if(!result)
		return FALSE
	landing_level = result[1]
	berths = result[2]
	if(site_type == "expedition")
		for(var/datum/virtual_level/level as anything in landing_level.parent_map_zone.virtual_levels)
			if(level.z_value > landing_level.z_value)
				level.set_orbital_planet_view(planet, ORBITAL_VIEW_CRUISE)
	loaded_at = world.time
	empty_since = null
	addtimer(CALLBACK(src, PROC_REF(check_and_unload)), 5 SECONDS)
	return TRUE

/datum/planet_landing_site/proc/get_available_berths()
	. = list()
	for(var/obj/docking_port/stationary/berth as anything in berths)
		if(!QDELETED(berth) && !berth.get_docked() && !berth.current_docking_ticket)
			. += berth

/datum/planet_landing_site/proc/get_status()
	if(releasing_stack)
		return "unloading"
	if(world.time < available_at)
		return "cooldown"
	if(generating)
		return "loading"
	if(landing_level)
		return length(get_available_berths()) ? "available" : "occupied"
	return "charted"

/datum/planet_landing_site/proc/can_unload()
	if(!landing_level || generating || length(approaching_shuttles))
		return FALSE
	var/datum/map_zone/zone = landing_level.parent_map_zone
	if(length(zone.get_mind_mobs()))
		return FALSE
	for(var/obj/docking_port/mobile/shuttle as anything in SSshuttle.mobile_docking_ports)
		var/datum/virtual_level/shuttle_level = shuttle.get_virtual_level()
		if(shuttle_level?.parent_map_zone == zone)
			return FALSE
	for(var/obj/docking_port/stationary/berth as anything in berths)
		if(!QDELETED(berth) && (berth.get_docked() || berth.current_docking_ticket))
			return FALSE
	return TRUE

/datum/planet_landing_site/proc/check_and_unload()
	if(!landing_level)
		return
	if(!can_unload())
		empty_since = null
	else
		if(isnull(empty_since))
			empty_since = world.time
		if(!planet.preserve_level && world.time >= loaded_at + LANDING_SITE_MIN_LIFETIME && world.time >= empty_since + LANDING_SITE_IDLE_TIME)
			unload()
			return
	addtimer(CALLBACK(src, PROC_REF(check_and_unload)), 5 SECONDS)

/datum/planet_landing_site/proc/unload()
	if(!can_unload())
		return FALSE
	var/datum/map_zone/zone = landing_level.parent_map_zone
	releasing_stack = zone.stack_allocation
	landing_level = null
	empty_since = null
	for(var/obj/docking_port/stationary/berth as anything in berths)
		qdel(berth, TRUE)
	berths = null
	qdel(zone)
	check_stack_released()
	return TRUE

/datum/planet_landing_site/proc/check_stack_released()
	if(releasing_stack?.node)
		addtimer(CALLBACK(src, PROC_REF(check_stack_released)), 1 SECONDS)
		return
	releasing_stack = null
	available_at = world.time + LANDING_SITE_COOLDOWN

/// A hand-authored DMM owns its entire stack, including the floor on which ships arrive.
/datum/planet_landing_site/authored
	site_type = "special"
	var/map_path
	/// Local level names ordered bottom to top, one per Z in the DMM.
	var/list/level_names
	var/landing_level_index = 1
	/// Uses the same 1-based x, y, z, width and height as the procedural dock plan.
	var/list/docking_plan

/datum/planet_landing_site/authored/build_terrain()
	if(!map_path || !length(level_names) || !length(docking_plan))
		return null
	var/datum/map_generator/planet_generator/generator = new()
	return generator.load_authored_planet_site("[planet.name] — [name]", map_path, level_names, landing_level_index, docking_plan)

#undef LANDING_SITE_MIN_LIFETIME
#undef LANDING_SITE_IDLE_TIME
#undef LANDING_SITE_COOLDOWN
