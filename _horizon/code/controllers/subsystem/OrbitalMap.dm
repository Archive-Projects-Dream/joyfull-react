/**
 * # Supercruise Subsystem
 *
 * Handles orbital object movement and updates UIs.
 * Based on BeeStation's SSorbits but simplified.
 */
SUBSYSTEM_DEF(supercruise)
	name = "Supercruise"
	dependencies = list(/datum/controller/subsystem/shuttle)
	ss_flags = SS_KEEP_TIMING
	wait = 1 // Update every 0.1 seconds (1 deciseconds) for smoother client interpolation
	priority = FIRE_PRIORITY_DEFAULT

	/// All star systems indexed by system_id
	var/list/datum/overmap_star_system/star_systems = list()

	/// Open UIs that need to be updated
	var/list/open_orbital_maps = list()

	/// The default system ID for new objects
	var/default_system_id = "sol_system"
	/// Orbital anchor for the physical station loaded by SSmapping.
	var/datum/orbital_object/station/home_station
	/// Orbital anchors for other preloaded physical maps.
	var/list/datum/orbital_object/station/mapped_stations_by_z = list()
	/// The station layout must be ready before roundstart shuttles are projected.
	var/stations_ready = FALSE

	/// Leftover real time not yet consumed by a fixed physics step, seconds.
	var/physics_accumulator = 0
	/// Total simulated seconds since round start. Bodies on rails use this
	/// instead of counting ticks, so their phase survives a laggy tick.
	var/simulation_time = 0
	var/next_archive_flush = 0

/datum/controller/subsystem/supercruise/Initialize()
	// Create the first star system (Sol System)
	var/datum/overmap_star_system/sol_system = new("sol_system", "Sol System", "The home system of humanity.")

	var/datum/map_template/orbital_service/outpost = new(null, null, TRUE)
	home_station = load_persistent_station(outpost, 365, -70, 70, "Test Station Alpha", sol_system, "horizon")
	for(var/obj/docking_port/stationary/port as anything in SSshuttle.stationary_docking_ports)
		if(is_station_level(port.z) && (istype(port, /obj/docking_port/stationary/mining_home) || istype(port, /obj/docking_port/stationary/laborcamp_home)))
			home_station?.add_docking_port(port)
	load_persistent_station(outpost, 98, 484, -44, "Sol Shipyard", sol_system, "shipyard")
	load_persistent_station(outpost, -70, -530, 65, "Sol Service Depot", sol_system, "fuel")

	sol_system.load_or_generate_planets(rand(8, 12))

	// Create a second test system (Alpha Centauri)
	var/datum/overmap_star_system/alpha_system = new("alpha_centauri", "Alpha Centauri", "The closest star system to Sol.")
	alpha_system.star_type = /datum/orbital_object/star/orange_dwarf

	load_persistent_station(outpost, 350, -235, 0, "Alpha Station One", alpha_system, "trade")
	load_persistent_station(outpost, -350, -320, 80, "Alpha Mining Station", alpha_system, "mining")
	load_persistent_station(outpost, -95, 505, -130, "Alpha Listening Post", alpha_system, "radar")
	qdel(outpost)

	alpha_system.load_or_generate_planets(rand(5, 8))

	home_station?.setup_spaceport()
	stations_ready = TRUE
	for(var/obj/docking_port/mobile/port as anything in pending_shuttle_ports.Copy())
		if(port.registered)
			register_shuttle_port(port)

	// Both systems can be jumped to (can_jump defaults to TRUE)
	log_world("Supercruise: Initialized [length(star_systems)] star systems")
	log_world("Supercruise: physics core step [ORBITAL_PHYSICS_STEP]s, G [ORBITAL_G], body time scale [ORBITAL_BODY_TIME_SCALE]")

	return SS_INIT_SUCCESS

/datum/controller/subsystem/supercruise/Shutdown()
	flush_ship_archives()
	return ..()

/datum/controller/subsystem/supercruise/fire(resumed)
	if(world.time >= next_archive_flush)
		next_archive_flush = world.time + 2 SECONDS
		flush_ship_archives()
	// Fixed timestep. The subsystem fires on a wall clock that stretches under
	// load; the physics must not. Accumulate real time and spend it in equal
	// ORBITAL_PHYSICS_STEP chunks, so the same manoeuvre gives the same result
	// on an empty server and on a full one.
	physics_accumulator += wait / 10

	var/substeps = 0
	while(physics_accumulator >= ORBITAL_PHYSICS_STEP && substeps < ORBITAL_PHYSICS_MAX_SUBSTEPS)
		for(var/system_id in star_systems)
			var/datum/overmap_star_system/system = star_systems[system_id]
			system.process_objects(ORBITAL_PHYSICS_STEP)
		simulation_time += ORBITAL_PHYSICS_STEP
		physics_accumulator -= ORBITAL_PHYSICS_STEP
		substeps++

	// Spiral of death guard: after a long hitch, drop the debt instead of
	// trying to catch up. Catching up would teleport every ship in flight.
	if(physics_accumulator > ORBITAL_PHYSICS_STEP * ORBITAL_PHYSICS_MAX_SUBSTEPS)
		log_world("Supercruise: dropped [round(physics_accumulator, 0.01)]s of physics debt after a stall")
		physics_accumulator = 0

	// Update all open UIs
	for(var/datum/tgui/ui in open_orbital_maps)
		// Check if UI is still valid and has a user
		if(!ui || !ui.user || !ui.user.client)
			open_orbital_maps -= ui
			continue
		ui.send_update()

/**
 * Get data for rendering the orbital map
 * If system_id is provided, returns data for that system only
 * If system_id is null, returns data for the default system
 */
/datum/controller/subsystem/supercruise/proc/get_orbital_map_data(system_id = null, datum/orbital_object/shuttle/viewer)
	if(!system_id)
		system_id = default_system_id

	var/datum/overmap_star_system/system = star_systems[system_id]
	if(!system)
		// Fall back to the first available system. star_systems is keyed by id,
		// so indexing it with a value (star_systems[star_systems[1]]) returned
		// null and the map data call crashed on a null system.
		for(var/fallback_id in star_systems)
			system = star_systems[fallback_id]
			break
		if(!system)
			return list("error" = "No systems available")

	var/list/data = system.get_map_data(viewer)
	data["update_index"] = times_fired
	return data

/**
 * Get a list of all available star systems for UI selection
 */
/datum/controller/subsystem/supercruise/proc/get_systems_list()
	var/list/systems = list()
	for(var/system_id in star_systems)
		var/datum/overmap_star_system/system = star_systems[system_id]
		systems += list(list(
			"id" = system.system_id,
			"name" = system.system_name,
			"description" = system.system_description
		))
	return systems

/**
 * Get the default system (usually where the main station is)
 */
/datum/controller/subsystem/supercruise/proc/get_default_system()
	return star_systems[default_system_id]

/**
 * Get a system by ID
 */
/datum/controller/subsystem/supercruise/proc/get_system(system_id)
	return star_systems[system_id]

/**
 * Find an orbital object by its unique ID
 * If system is specified, searches only that system
 * If system is null, searches the default system
 */
/datum/controller/subsystem/supercruise/proc/find_object(object_id, datum/overmap_star_system/system = null)
	if(!system)
		system = get_default_system()
	if(!system)
		return null

	for(var/datum/orbital_object/obj in system.orbital_objects)
		if(obj.unique_id == object_id)
			return obj
	return null

/**
 * Get the current system an orbital object is in
 */
/datum/controller/subsystem/supercruise/proc/get_current_system(datum/orbital_object/obj)
	return obj?.star_system

/**
 * Move an orbital object to a different star system
 * Returns TRUE on success, FALSE on failure
 */
/datum/controller/subsystem/supercruise/proc/move_to_system(datum/orbital_object/obj, datum/overmap_star_system/new_system, x_pos = 0, y_pos = 0, z_pos = 0)
	if(!obj || !new_system)
		return FALSE

	// Don't move if object is a docked/docking shuttle
	if(istype(obj, /datum/orbital_object/shuttle))
		var/datum/orbital_object/shuttle/shuttle = obj
		if(shuttle.docked_at || shuttle.is_docking)
			return FALSE

	// Remove from current system
	if(obj.star_system)
		obj.star_system.remove_object(obj)

	// Set the new position before registering in the system: add_object()
	// bins the object into the spatial grid at its current position, and a
	// later plain position.Set left the grid pointing at the old coordinates.
	obj.set_position(x_pos, y_pos, z_pos)

	// Add to new system
	new_system.add_object(obj)

	// Reset movement for shuttles
	if(istype(obj, /datum/orbital_object/shuttle))
		var/datum/orbital_object/shuttle/shuttle = obj
		shuttle.velocity.Set(0, 0, 0)
		shuttle.autopilot_enabled = FALSE
		shuttle.has_target_position = FALSE
		shuttle.kill_thrust()

	return TRUE
