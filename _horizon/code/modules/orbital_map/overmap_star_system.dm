/**
 * # Overmap Star System
 *
 * Represents a star system containing planets, stations, and other orbital objects.
 * Each system is isolated - shuttles can only interact with objects in their current system.
 */
/datum/overmap_star_system
	/// Unique identifier for this system
	var/system_id = ""
	/// Display name of the system
	var/system_name = "Unknown System"
	/// Description of the system
	var/system_description = "A distant star system."
	/// All orbital objects in this system
	var/list/datum/orbital_object/orbital_objects = list()
	/// Central star position (for future star rendering)
	var/star_x = 0
	var/star_y = 0
	var/star_z = 0
	/// Type of the central star.
	var/star_type = /datum/orbital_object/star
	/// System bounds (for rendering limits)
	var/min_height = -300
	var/max_height = 600
	/// Whether this system can be jumped to
	var/can_jump = TRUE
	/// Central star object (for future star rendering)
	var/datum/orbital_object/star/central_star = null

	/// Spatial grid for optimized collision detection
	var/list/spatial_grid = list()
	/// Size of one spatial grid cell
	var/grid_cell_size = 100

/datum/overmap_star_system/New(id, name, description)
	. = ..()
	system_id = id || "system_[time2text(world.realtime, "YYYY-MM-DD_hh:mm:ss")]_[rand(1000, 9999)]"
	system_name = name || "System [system_id]"
	system_description = description || "A mysterious star system."

	// Add this system to the global registry
	SSsupercruise.star_systems[system_id] = src

/datum/overmap_star_system/Destroy()
	// Remove all orbital objects
	for(var/datum/orbital_object/obj in orbital_objects)
		obj.star_system = null
		qdel(obj)
	orbital_objects.Cut()

	SSsupercruise.star_systems -= system_id
	return ..()

/**
 * Add an orbital object to this system
 */
/datum/overmap_star_system/proc/add_object(datum/orbital_object/obj)
	if(!obj)
		return FALSE

	// Remove from old system if it has one
	if(obj.star_system && obj.star_system != src)
		obj.star_system.remove_object(obj)

	obj.star_system = src
	orbital_objects |= obj
	add_to_grid(obj)
	return TRUE

/**
 * Remove an orbital object from this system
 */
/datum/overmap_star_system/proc/remove_object(datum/orbital_object/obj)
	if(!obj)
		return FALSE
	orbital_objects -= obj
	remove_from_grid(obj, obj.position.x, obj.position.y, obj.position.z)
	if(obj.star_system == src)
		if(istype(obj, /datum/orbital_object/shuttle))
			var/datum/orbital_object/shuttle/ship = obj
			ship.reset_sensor_picture()
		obj.star_system = null
	return TRUE

/**
 * GENERATION SYSTEM AND PLANETS
 */
/datum/overmap_star_system/proc/generate_planet_records(num_planets)
	// Station hulls stay inside the inner edge of the first planetary orbit.
	var/inner_edge = central_star.collision_radius
	for(var/datum/orbital_object/station/station as anything in get_stations())
		inner_edge = max(inner_edge, central_star.position.DistanceTo(station.position) + station.get_visual_radius())
	inner_edge += 120

	// Keep every surface family visible, while retaining the existing landing biomes.
	var/list/planet_types = GLOB.planet_types
	var/list/surface_types = list()
	for(var/datum/orbital_object/planet/planet_type as anything in planet_types)
		var/surface = initial(planet_type.planet_surface)
		LAZYADD(surface_types[surface], planet_type)
	// The Mycelial Abyss world is always charted in a fresh system: its
	// generation is hooked up through its own /datum/map_generator
	// override, and it should never depend on a lucky random pick.
	var/list/guaranteed_types = list(/datum/orbital_object/planet/mycelial)
	if(num_planets >= length(surface_types))
		for(var/surface in surface_types)
			var/list/family = surface_types[surface] - guaranteed_types
			if(length(family))
				guaranteed_types += pick(family)

	// Pick every planet up front so worlds of the same map family can be
	// numbered (and named) after the full roster is known.
	var/list/picked_types = list()
	for(var/i in 1 to num_planets)
		picked_types += i <= length(guaranteed_types) ? guaranteed_types[i] : pick(planet_types)
	var/list/family_totals = list()
	var/list/family_seen = list()
	for(var/datum/orbital_object/planet/planet_type in picked_types)
		var/map_name = initial(planet_type.map_name)
		family_totals[map_name] = (family_totals[map_name] || 0) + 1

	var/list/records = list()
	for(var/datum/orbital_object/planet/planet_type in picked_types)
		var/planet_radius = initial(planet_type.radius)
		var/orbit_radius = inner_edge + planet_radius + rand(0, 18)
		inner_edge = orbit_radius + planet_radius + 55
		// Planets carry the name of the map they generate — the
		// orbital map now says what you are landing on. Same-family
		// worlds get a Roman numeral to stay distinct.
		var/map_name = initial(planet_type.map_name)
		family_seen[map_name] = (family_seen[map_name] || 0) + 1
		var/planet_name = map_name
		if(family_totals[map_name] > 1)
			planet_name = "[map_name] \Roman[family_seen[map_name]]"
		records += list(list(
			"name" = planet_name,
			"type" = "[planet_type]",
			"radius" = planet_radius,
			"color" = initial(planet_type.supercruise_color),
			"surface" = initial(planet_type.planet_surface),
			"surface_seed" = rand(1, 9999999),
			"orbit_radius" = orbit_radius,
			"inclination" = rand(-75, 75),
			"ascension" = rand(0, 359),
			"initial_angle" = rand(0, 359),
			"angular_speed" = orbital_rail_angular_speed(central_star, orbit_radius) * (100 / orbit_radius) * pick(-1, 1),
		))
	return records

/datum/overmap_star_system/proc/gen_planet_name()
	. = ""
	switch(rand(1,10))
		if(1 to 4)
			for(var/i in 1 to rand(2,3))
				. += capitalize(pick(GLOB.alphabet))
			. += "-"
			. += "[pick(rand(1,999))]"
		if(4 to 9)
			. += "[pick(GLOB.planet_names)] \Roman[rand(1,9)]"
		if(10)
			. += "[pick(GLOB.planet_prefixes)] [pick(GLOB.planet_names)]"
	return .

/**
 * Get all objects of a specific type in this system
 */
/datum/overmap_star_system/proc/get_objects_by_type(type_path)
	var/list/result = list()
	for(var/datum/orbital_object/obj in orbital_objects)
		if(istype(obj, type_path))
			result += obj
	return result

/datum/overmap_star_system/proc/get_shuttles()
	return get_objects_by_type(/datum/orbital_object/shuttle)

/datum/overmap_star_system/proc/get_stations()
	return get_objects_by_type(/datum/orbital_object/station)

/datum/overmap_star_system/proc/get_planets()
	return get_objects_by_type(/datum/orbital_object/planet)

/**
 * Process all objects in this system
 */
/datum/overmap_star_system/proc/process_objects(seconds_per_tick)
	var/list/objs_to_process = orbital_objects.Copy()
	// A ship may have registered before its planet. Sample all moving
	// centres at the same time before advancing their satellites.
	for(var/datum/orbital_object/planet/planet in objs_to_process)
		if(!QDELETED(planet))
			planet.process(seconds_per_tick)
	for(var/datum/orbital_object/obj in objs_to_process)
		if(QDELETED(obj) || istype(obj, /datum/orbital_object/planet))
			continue
		obj.process(seconds_per_tick)

/**
 * Player snapshots are scoped to the observing ship. The full-fleet benchmark
 * explicitly requests every ship to keep its historical load comparable.
 */
/datum/overmap_star_system/proc/get_map_data(datum/orbital_object/shuttle/viewer, full_snapshot = FALSE)
	var/list/data = list()
	data["system_id"] = system_id
	data["system_name"] = system_name
	data["system_description"] = system_description
	data["star_x"] = star_x
	data["star_y"] = star_y
	data["star_z"] = star_z
	data["star_color"] = central_star?.supercruise_color
	data["map_objects"] = list()
	if(QDELETED(viewer) || viewer.star_system != src)
		viewer = null
	var/detection_range = viewer?.sensor_range(snapshot = data)
	data["sensorRange"] = detection_range
	data["baseSensorRange"] = ORBITAL_SENSOR_RANGE
	data["signalSilence"] = viewer?.signal_silence || FALSE
	data["radarOnline"] = detection_range == ORBITAL_RADAR_RANGE
	var/list/signal_status = viewer?.orbital_signal_status()
	var/list/receivers = signal_status?["receivers"]
	var/list/beacons = signal_status?["beacons"]
	data["beaconOnline"] = !!length(beacons)
	data["receiverOnline"] = !!length(receivers)
	data["beaconRange"] = ORBITAL_TRANSPONDER_RANGE
	if(length(beacons))
		data["beaconFrequency"] = beacons[1] / 10
		data["beaconCount"] = length(beacons)
	data["bearingRange"] = ORBITAL_RADAR_EMISSION_RANGE
	data["tightbeamOnline"] = signal_status?["tightbeam"] || FALSE
	data["tightbeamRange"] = ORBITAL_TIGHTBEAM_RANGE
	var/list/bearings = list()
	data["radarBearings"] = bearings
	var/datum/orbital_vector/origin = viewer?.docked_at ? viewer.docked_at.position : viewer?.position
	var/list/observations = list()

	for(var/datum/orbital_object/obj in orbital_objects)
		if(istype(obj, /datum/orbital_object/shuttle) && !full_snapshot)
			var/datum/orbital_object/shuttle/ship = obj
			if(!viewer || QDELETED(ship))
				continue
			if(ship == viewer || viewer.can_track(ship, detection_range))
				var/list/contact = ship.get_map_data(viewer)
				data["map_objects"] += list(contact)
				if(ship != viewer)
					observations[ship.unique_id] = contact
			else if(length(receivers) && !ship.is_docked())
				var/channel = ship.received_beacon_channel(origin, receivers)
				if(channel)
					var/list/report = ship.transponder_map_data(channel)
					observations[ship.unique_id] = report
					data["map_objects"] += list(report)
					continue
				var/list/bearing = ship.radar_bearing(origin)
				if(bearing)
					bearings += list(bearing)
		else if(istype(obj, /datum/orbital_object/station))
			var/datum/orbital_object/station/station = obj
			data["map_objects"] += list(station.get_map_data(viewer?.shuttle_port))
		else
			data["map_objects"] += list(obj.get_map_data())

	if(viewer && !full_snapshot)
		viewer.finish_sensor_scan(data, observations, SSsupercruise.simulation_time)
	return data

/**
 * SPATIAL GRID
 */
/datum/overmap_star_system/proc/get_grid_key(x, y, z)
	return "[round(x / grid_cell_size)],[round(y / grid_cell_size)],[round(z / grid_cell_size)]"

/datum/overmap_star_system/proc/add_to_grid(datum/orbital_object/obj)
	var/key = get_grid_key(obj.position.x, obj.position.y, obj.position.z)
	if(!spatial_grid[key])
		spatial_grid[key] = list()
	spatial_grid[key] |= obj

/datum/overmap_star_system/proc/remove_from_grid(datum/orbital_object/obj, old_x, old_y, old_z)
	var/key = get_grid_key(old_x, old_y, old_z)
	if(spatial_grid[key])
		spatial_grid[key] -= obj
		if(!length(spatial_grid[key]))
			spatial_grid -= key

/**
 * Called by base orbital_object process() when position changes
 */
/datum/overmap_star_system/proc/on_body_moved(datum/orbital_object/obj, old_x, old_y, old_z)
	var/old_key = get_grid_key(old_x, old_y, old_z)
	var/new_key = get_grid_key(obj.position.x, obj.position.y, obj.position.z)
	if(old_key == new_key)
		return
	remove_from_grid(obj, old_x, old_y, old_z)
	add_to_grid(obj)

/**
 * Returns nearby objects in a 3x3x3 grid area around the object
 */
/datum/overmap_star_system/proc/get_nearby_objects_for_collision(datum/orbital_object/obj)
	var/list/result = list()
	// The central star's collision radius can extend beyond the adjacent cells.
	if(!QDELETED(central_star))
		result += central_star
	var/cx = round(obj.position.x / grid_cell_size)
	var/cy = round(obj.position.y / grid_cell_size)
	var/cz = round(obj.position.z / grid_cell_size)

	for(var/dx in list(-1, 0, 1))
		for(var/dy in list(-1, 0, 1))
			for(var/dz in list(-1, 0, 1))
				var/key = "[cx+dx],[cy+dy],[cz+dz]"
				if(spatial_grid[key])
					result |= spatial_grid[key]
	return result
