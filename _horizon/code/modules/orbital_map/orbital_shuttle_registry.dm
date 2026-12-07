/**
 * # Physical Shuttle / Orbital Object Bridge
 *
 * BYOS and shuttle templates own the physical /obj/docking_port/mobile.
 * Supercruise owns a single orbital projection for that port. All creation
 * paths (blueprint construction and flight consoles) go through this API.
 */

/datum/controller/subsystem/supercruise
	/// One orbital shuttle per physical mobile docking port.
	var/list/datum/orbital_object/shuttle/orbital_shuttles_by_port = list()

/datum/controller/subsystem/supercruise/proc/register_shuttle_port(obj/docking_port/mobile/port)
	if(!istype(port) || QDELETED(port))
		return null

	var/datum/orbital_object/shuttle/registered_shuttle = orbital_shuttles_by_port[port]
	if(istype(registered_shuttle) && !QDELETED(registered_shuttle) && registered_shuttle.shuttle_port == port)
		registered_shuttle.name = port.name || registered_shuttle.name
		return registered_shuttle

	orbital_shuttles_by_port -= port

	// Recover an older/directly-created orbital object instead of making a duplicate.
	for(var/system_id in star_systems)
		var/datum/overmap_star_system/system = star_systems[system_id]
		for(var/datum/orbital_object/shuttle/existing_shuttle as anything in system.get_shuttles())
			if(QDELETED(existing_shuttle) || existing_shuttle.shuttle_port != port)
				continue
			existing_shuttle.bind_to_shuttle_port(port)
			existing_shuttle.name = port.name || existing_shuttle.name
			orbital_shuttles_by_port[port] = existing_shuttle
			return existing_shuttle

	var/datum/overmap_star_system/spawn_system = get_default_system()
	if(!spawn_system)
		return null

	// Use the same world-to-overmap scale as physical docking-port station mapping.
	var/start_x = port.x * 0.5
	var/start_y = port.y * 0.5
	var/start_z = port.z * 0.5
	var/obj/docking_port/stationary/current_dock = port.get_docked()
	var/datum/orbital_object/station/docked_station

	// Temporary BYOS spawn docks are deleted after undocking and must not become
	// permanent orbital stations. Real stationary docks can safely be mapped.
	if(current_dock && !istype(current_dock, /obj/docking_port/stationary/transit) && !current_dock.delete_after)
		docked_station = /datum/orbital_object/station/find_or_create_for_port(current_dock, spawn_system)
		if(docked_station)
			spawn_system = docked_station.star_system || spawn_system

	var/datum/orbital_object/shuttle/new_shuttle = new(start_x, start_y, start_z, spawn_system)
	if(!new_shuttle.bind_to_shuttle_port(port))
		qdel(new_shuttle)
		return null

	new_shuttle.name = port.name || "Shuttle"
	if(docked_station)
		new_shuttle.docked_at = docked_station
		new_shuttle.original_dock = current_dock
		new_shuttle.docked_offset.Set(
			start_x - docked_station.position.x,
			start_y - docked_station.position.y,
			start_z - docked_station.position.z
		)
		docked_station.occupied = TRUE

	orbital_shuttles_by_port[port] = new_shuttle
	return new_shuttle

/datum/controller/subsystem/supercruise/proc/unregister_shuttle_port(obj/docking_port/mobile/port, datum/orbital_object/shuttle/orbital_shuttle)
	if(orbital_shuttles_by_port[port] == orbital_shuttle)
		orbital_shuttles_by_port -= port

/datum/orbital_object/shuttle/proc/bind_to_shuttle_port(obj/docking_port/mobile/new_port)
	if(!istype(new_port) || QDELETED(new_port))
		return FALSE
	if(shuttle_port == new_port)
		return TRUE

	if(shuttle_port)
		UnregisterSignal(shuttle_port, COMSIG_QDELETING)
		if(SSsupercruise)
			SSsupercruise.unregister_shuttle_port(shuttle_port, src)

	shuttle_port = new_port
	RegisterSignal(shuttle_port, COMSIG_QDELETING, PROC_REF(on_shuttle_port_deleting))
	return TRUE

/datum/orbital_object/shuttle/proc/on_shuttle_port_deleting(obj/docking_port/mobile/source)
	SIGNAL_HANDLER
	if(shuttle_port != source)
		return

	shuttle_port = null
	if(SSsupercruise)
		SSsupercruise.unregister_shuttle_port(source, src)
	qdel(src)
