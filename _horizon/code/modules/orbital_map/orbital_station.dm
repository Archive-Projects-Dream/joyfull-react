/**
 * # Orbital Station
 */
/datum/orbital_object/station
	name = "Space Station"
	render_mode = "station"
	radius = 15
	supercruise_color = "#1e5ac1"
	static_object = TRUE

	var/list/obj/docking_port/stationary/docking_ports = list()
	var/docking_range = 20
	var/max_altitude_difference = 10
	/// Selects the station silhouette on the orbital map.
	var/station_model = "trade"
	/// The station's permanently allocated service area, when it owns one.
	var/datum/virtual_level/station_level
	/// Berths reserved while a physical shuttle move is in progress.
	var/list/datum/orbital_object/shuttle/berth_reservations = list()

	/// Faction affiliation shown on the lobby sector map when set.
	var/faction
	/// Spawn point stations are offered as deployment targets in the lobby.
	var/spawn_point = FALSE

/datum/orbital_object/station/New(x_pos = 0, y_pos = 0, z_pos = 0, name_override, datum/overmap_star_system/spawn_system = null, model_override = null)
	. = ..(x_pos, y_pos, z_pos, spawn_system)
	if(name_override)
		name = name_override
	if(model_override)
		station_model = model_override

/datum/orbital_object/station/Destroy()
	QDEL_NULL(spaceport)
	if(station_level)
		qdel(station_level.parent_map_zone)
		station_level = null
	return ..()

/// Radius of the model on the orbital map. The collision radius stays independent.
/datum/orbital_object/station/proc/get_visual_radius()
	switch(station_model)
		if("horizon")
			return max(radius, 52)
		if("shipyard")
			return max(radius, 46)
		if("mining")
			return max(radius, 38)
		if("radar")
			return max(radius, 30)
	return max(radius, 31)

/// Sanitized station data for the lobby sector view.
/datum/orbital_object/station/proc/get_lobby_map_data()
	var/list/data = get_map_data(null)
	data["spawn_point"] = spawn_point
	if(faction)
		data["faction"] = faction
	return data

/// The approach reaches past the visual hull instead of using the station's center.
/datum/orbital_object/station/proc/get_docking_range()
	return max(docking_range, get_visual_radius() + 10)

/datum/orbital_object/station/get_map_data(obj/docking_port/mobile/for_shuttle)
	var/list/data = ..()
	data["priority"] = 5
	data["station_name"] = name
	data["station_model"] = station_model
	data["station_visual_radius"] = get_visual_radius()
	data["docking_range"] = get_docking_range()
	data["occupied"] = is_occupied()
	if(spaceport && for_shuttle && spaceport.layout_for(for_shuttle.width, for_shuttle.height))
		// A full port can grow, but polling the HUD must never allocate a map.
		data["docking_available"] = !spaceport.expanding || !!get_available_docking_port(for_shuttle)
	else
		data["docking_available"] = !!get_available_docking_port(for_shuttle)
	return data

/datum/orbital_object/station/proc/in_docking_range(datum/orbital_object/shuttle/target_shuttle)
	if(!target_shuttle)
		return FALSE
	return position.DistanceTo(target_shuttle.position) <= get_docking_range()

/datum/orbital_object/station/proc/is_occupied()
	return !spaceport && length(docking_ports) && !get_available_docking_port()

/// Finds a free berth matching the ship's physical footprint, preferring its recorded berth.
/datum/orbital_object/station/proc/get_available_docking_port(obj/docking_port/mobile/for_shuttle, obj/docking_port/stationary/preferred_berth, allow_growth = FALSE)
	if((preferred_berth in docking_ports) && can_use_berth(preferred_berth, for_shuttle))
		var/obj/docking_port/stationary/hangar/previous = preferred_berth
		if(!allow_growth || !istype(previous) || previous.pad_clear())
			return preferred_berth
	if(spaceport && for_shuttle && spaceport.layout_for(for_shuttle.width, for_shuttle.height))
		return spaceport.find_berth(for_shuttle.width, for_shuttle.height, allow_growth)
	for(var/obj/docking_port/stationary/port as anything in docking_ports)
		if(can_use_berth(port, for_shuttle))
			return port
	return null

/datum/orbital_object/station/proc/can_use_berth(obj/docking_port/stationary/port, obj/docking_port/mobile/for_shuttle)
	if(spaceport && spaceport.sale_berth == port)
		return FALSE
	if(QDELETED(port) || !port.registered || berth_reservations[port] || port.current_docking_ticket || port.get_docked())
		return FALSE
	if(!for_shuttle || port.override_can_dock_checks)
		return TRUE
	// Match the adjusted dock's fit check without moving a port during a UI update.
	if(port.adjust_dock_for_landing)
		return !port.is_adjusting_now && ((for_shuttle.width <= port.width && for_shuttle.height <= port.height) || (for_shuttle.width <= port.height && for_shuttle.height <= port.width))
	return for_shuttle.check_dock(port, silent = TRUE)

/datum/orbital_object/station/undock_shuttle(datum/orbital_object/shuttle/target_shuttle)
	for(var/obj/docking_port/stationary/port as anything in berth_reservations)
		if(berth_reservations[port] == target_shuttle)
			berth_reservations -= port
			break
	return null

/datum/orbital_object/station/interact(datum/orbital_object/shuttle/interacting_shuttle, mob/user, obj/machinery/computer/shuttle_flight/flight_console = null)
	if(!istype(interacting_shuttle))
		return "Only shuttles can dock with stations"
	var/dock_result = interacting_shuttle.dock_at_station(src)
	if(dock_result)
		return dock_result
	if(user)
		to_chat(user, span_notice("Docking successful at [name]"))
	return null

/datum/orbital_object/station/proc/add_docking_port(obj/docking_port/stationary/port)
	if(QDELETED(port) || !port.registered || port.delete_after || istype(port, /obj/docking_port/stationary/transit))
		return
	docking_ports |= port

/datum/controller/subsystem/supercruise/proc/load_persistent_station(datum/map_template/outpost, x, y, z, station_name, datum/overmap_star_system/system, model)
	// Leave room for the service module, a clear 65x65 berth, and a margin.
	var/berth_size = 65
	if(!outpost.width || !outpost.height)
		log_mapping("Unable to read the orbital station service module for [station_name].")
		return null
	var/datum/map_zone/zone = SSmapping.create_map_zone(station_name)
	var/datum/virtual_level/site = SSmapping.create_virtual_level(station_name, list(ZTRAIT_ORBITAL_STATION = TRUE), zone, berth_size + 4, berth_size + outpost.height + 4)
	if(!site)
		qdel(zone)
		log_mapping("Unable to allocate an orbital station service area for [station_name].")
		return null
	site.reserve_margin(1)
	var/berth_center = site.low_x + round((berth_size + 3) / 2)
	var/structure_bottom = site.low_y + berth_size + 2
	var/turf/module_origin = locate(berth_center - round(outpost.width / 2), structure_bottom, site.z_value)
	if(!outpost.load(module_origin))
		qdel(zone)
		log_mapping("Unable to load the orbital station service module for [station_name].")
		return null

	var/datum/orbital_object/station/station = new(x, y, z, station_name, system, model)
	station.station_level = site
	var/turf/berth_origin = locate(berth_center, site.low_y + 2 + round(berth_size / 2), site.z_value)
	var/obj/docking_port/stationary/orbital_berth/port = new(berth_origin, station, berth_size)
	station.add_docking_port(port)
	return station

/area/ruin/space/has_grav/powered/orbital_service
	name = "Orbital Service Module"

/datum/map_template/orbital_service
	name = "Orbital Service Module"
	mappath = '_horizon/maps/orbital/service_module.dmm'

/datum/map_template/orbital_service/initTemplateBounds(list/bounds)
	// ChangeTurf can leave deferred lighting overlays when loading a template after
	// the lighting subsystem has started. The template's lighting pass rebuilds them.
	for(var/turf/tile as anything in block(bounds[MAP_MINX], bounds[MAP_MINY], bounds[MAP_MINZ], bounds[MAP_MAXX], bounds[MAP_MAXY], bounds[MAP_MAXZ]))
		for(var/atom/movable/lighting_object/overlay in tile)
			if(!(overlay.flags_1 & INITIALIZED_1))
				qdel(overlay, force = TRUE)
	return ..()

/obj/docking_port/stationary/orbital_berth/Initialize(mapload, datum/orbital_object/station/station, berth_size)
	name = "[station.name] Service Berth"
	shuttle_id = "orbital_berth_[station.unique_id]"
	width = berth_size
	height = berth_size
	dwidth = round(berth_size / 2)
	dheight = dwidth
	return ..()

/// Resolves an actual port to its orbital host. Temporary construction ports never become destinations.
/datum/controller/subsystem/supercruise/proc/get_orbital_berth_host(obj/docking_port/stationary/port)
	if(QDELETED(port) || istype(port, /obj/docking_port/stationary/transit))
		return null
	var/datum/virtual_level/site = port.get_virtual_level()
	for(var/system_id in star_systems)
		var/datum/overmap_star_system/system = star_systems[system_id]
		for(var/datum/orbital_object/station/station in system.get_stations())
			if((port in station.docking_ports) || (site && site == station.station_level))
				return station
		if(site)
			for(var/datum/orbital_object/planet/planet in system.get_planets())
				if(site in planet.get_planet_levels())
					return planet

	if(home_station && is_station_level(port.z))
		home_station.add_docking_port(port)
		return home_station
	if(site || !port.registered || port.delete_after || port.hidden || is_reserved_level(port.z))
		return null

	// Legacy stations already loaded on physical levels keep those levels and berths.
	var/key = "[port.z]"
	var/datum/orbital_object/station/station = mapped_stations_by_z[key]
	if(QDELETED(station))
		var/datum/overmap_star_system/system = get_default_system()
		if(!system)
			return null
		var/angle = port.z * 137.5
		station = new(system.star_x + 320 * cos(angle), system.star_y + 320 * sin(angle), system.star_z, port.name, system)
		mapped_stations_by_z[key] = station
	station.add_docking_port(port)
	return station
