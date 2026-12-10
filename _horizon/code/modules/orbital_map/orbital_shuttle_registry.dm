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
	/// Consoles in loaded templates request a link before the mobile port reaches its final berth.
	var/list/obj/docking_port/mobile/pending_shuttle_ports = list()

/datum/controller/subsystem/supercruise/proc/register_shuttle_port(obj/docking_port/mobile/port)
	if(!istype(port) || QDELETED(port))
		return null
	if(!stations_ready || port == SSshuttle.preview_shuttle || !(port in SSshuttle.mobile_docking_ports))
		if(!(port in pending_shuttle_ports))
			pending_shuttle_ports += port
			RegisterSignal(port, COMSIG_QDELETING, PROC_REF(on_pending_shuttle_deleted))
		return null
	if(port in pending_shuttle_ports)
		pending_shuttle_ports -= port
		UnregisterSignal(port, COMSIG_QDELETING)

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

	var/obj/docking_port/stationary/current_dock = port.get_docked()
	var/datum/orbital_object/berth_host = get_orbital_berth_host(current_dock)
	if(berth_host)
		spawn_system = berth_host.star_system
	var/datum/orbital_vector/host_position = berth_host?.position
	// Physical x/y/z are allocator coordinates. Unanchored ships start safely clear of the star.
	var/start_x = host_position ? host_position.x : spawn_system.star_x + 320
	var/start_y = host_position ? host_position.y : spawn_system.star_y
	var/start_z = host_position ? host_position.z : spawn_system.star_z
	var/datum/orbital_object/shuttle/new_shuttle = new(start_x, start_y, start_z, spawn_system)
	if(!new_shuttle.bind_to_shuttle_port(port))
		qdel(new_shuttle)
		return null

	new_shuttle.name = port.name || "Shuttle"
	if(berth_host)
		new_shuttle.set_docked_at(berth_host)
		if(!current_dock.delete_after)
			new_shuttle.original_dock = current_dock

	orbital_shuttles_by_port[port] = new_shuttle
	return new_shuttle

/// Called once a runtime shuttle template has been moved out of its preview area.
/datum/controller/subsystem/supercruise/proc/register_placed_shuttle(obj/docking_port/mobile/port)
	if((port in pending_shuttle_ports) && port.get_docked())
		register_shuttle_port(port)

/datum/controller/subsystem/supercruise/proc/on_pending_shuttle_deleted(obj/docking_port/mobile/source)
	SIGNAL_HANDLER
	pending_shuttle_ports -= source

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
