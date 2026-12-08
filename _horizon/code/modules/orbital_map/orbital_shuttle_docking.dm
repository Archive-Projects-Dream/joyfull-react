/**
 * Shuttle docking, undocking and jump drive.
 */

/// Records the object the shuttle docked at and its offset from it.
/datum/orbital_object/shuttle/proc/set_docked_at(datum/orbital_object/dock)
	docked_at = dock
	if(!dock)
		return
	var/datum/orbital_vector/offset = position.Subtract(dock.position)
	docked_offset.Set(offset.x, offset.y, offset.z)

/datum/orbital_object/shuttle/proc/adjust_altitude(dz)
	if(!dz)
		return null
	if(is_docked())
		return "Cannot change altitude while docked"
	velocity.z += dz
	return null

/**
 * Docks at a station. Returns null on success or an error message.
 */
/datum/orbital_object/shuttle/proc/dock_at_station(datum/orbital_object/station/target_station)
	if(!target_station)
		return "No target station specified"
	if(docked_at)
		return "Already docked at [docked_at.name]"
	if(is_docking)
		return "Already docking"
	if(!shuttle_port)
		return "Shuttle has no docking port"

	var/dock_error = target_station.dock_shuttle(src)
	if(dock_error)
		return dock_error

	is_docking = TRUE
	autopilot_enabled = FALSE
	has_target_position = FALSE
	velocity.Set(0, 0, 0)
	kill_thrust()

	// Record the station before the fallible steps. dock_shuttle() already
	// flagged it occupied; with docked_at set, Destroy() and the failure paths
	// below release that flag through the same undock path, so the station
	// cannot get stuck occupied when docking aborts halfway or the shuttle is
	// deleted mid-dock.
	set_docked_at(target_station)

	// Prefer the dock the shuttle originally undocked from when it is still free,
	// then fall back to any free port of the station.
	var/obj/docking_port/stationary/target_dock = null
	if(original_dock && !QDELETED(original_dock))
		var/obj/docking_port/mobile/port_occupant = original_dock.get_docked()
		if(!port_occupant || port_occupant == shuttle_port)
			target_dock = original_dock
	if(!target_dock)
		target_dock = target_station.get_available_docking_port(shuttle_port)

	if(!target_dock)
		target_station.undock_shuttle(src)
		docked_at = null
		is_docking = FALSE
		return "No docking port available at station"

	var/docking_result = shuttle_port.initiate_docking(target_dock)
	if(docking_result != DOCKING_SUCCESS)
		target_station.undock_shuttle(src)
		docked_at = null
		is_docking = FALSE
		return "Failed to dock shuttle ([docking_result])"

	original_dock = target_dock
	is_docking = FALSE
	return null

/**
 * Undocks from whatever the shuttle is docked to and moves it to a transit
 * dock. Returns null on success or an error message.
 */
/datum/orbital_object/shuttle/proc/undock_from_station()
	if(is_docking)
		return "Currently docking, please wait"
	if(!shuttle_port)
		return "Shuttle has no docking port"

	if(docked_at)
		var/datum/orbital_vector/new_pos = docked_at.position.Add(docked_offset)
		var/undock_error = docked_at.undock_shuttle(src)
		if(undock_error)
			return undock_error
		// set_position keeps the collision grid in sync with the restore.
		set_position(new_pos.x, new_pos.y, new_pos.z)

	var/obj/docking_port/stationary/current_dock = shuttle_port.get_docked()
	if(!current_dock)
		if(docked_at)
			docked_at = null
		return "Error: Shuttle not physically docked"

	if(!original_dock)
		original_dock = current_dock

	if(!shuttle_port.assigned_transit)
		var/success = SSshuttle.generate_transit_dock(shuttle_port)
		if(!success)
			docked_at = null
			return "Error: Failed to generate transit dock"

	var/docking_result = shuttle_port.initiate_docking(shuttle_port.assigned_transit)
	if(docking_result != DOCKING_SUCCESS)
		docked_at = null
		stack_trace("Failed to move shuttle [shuttle_port.shuttle_id] to transit dock. Error code: [docking_result]")
		return "Error: Failed to move shuttle to transit ([docking_result])"

	docked_at = null
	return null

/datum/orbital_object/shuttle/proc/jump_to_system(system_id, mob/user)
	if(!has_jump_drive)
		return "This shuttle does not have a jump drive installed"
	if(is_jumping)
		return "Jump drive is already charging"
	if(docked_at || is_docking)
		return "Cannot jump while docked - undock first"

	var/time_since_jump = (world.time - last_jump_time)
	if(time_since_jump < jump_cooldown)
		var/remaining = jump_cooldown - time_since_jump
		return "Jump drive is cooling down - [round(remaining)] seconds remaining"

	if(!star_system)
		return "Error: Shuttle is not in a star system"

	var/datum/overmap_star_system/target_system = SSsupercruise.get_system(system_id)
	if(!target_system)
		return "Error: Target system not found"
	if(target_system == star_system)
		return "Already in target system"

	// Arrive away from the destination star. Both systems place their star at
	// the map origin, so reusing the departure coordinates could drop the ship
	// straight into the arrival system's star.
	var/arrival_x = position.x
	var/arrival_y = position.y
	var/arrival_z = position.z
	var/datum/orbital_object/star/arrival_star = target_system.central_star
	if(arrival_star)
		var/datum/orbital_vector/star_delta = new(
			arrival_x - arrival_star.position.x,
			arrival_y - arrival_star.position.y,
			arrival_z - arrival_star.position.z
		)
		var/star_distance = star_delta.Length()
		var/safe_distance = (arrival_star.collision_radius || arrival_star.radius) + 50
		if(star_distance < safe_distance)
			if(star_distance < 0.001)
				star_delta.Set(1, 0, 0)
				star_distance = 1
			star_delta.ScaleSelf(safe_distance / star_distance)
			arrival_x = arrival_star.position.x + star_delta.x
			arrival_y = arrival_star.position.y + star_delta.y
			arrival_z = arrival_star.position.z + star_delta.z

	is_jumping = TRUE
	if(user)
		to_chat(user, span_notice("Initiating jump to [target_system.system_name]..."))

	var/jump_result = SSsupercruise.move_to_system(src, target_system, arrival_x, arrival_y, arrival_z)
	if(!jump_result)
		is_jumping = FALSE
		return "Error: Failed to execute jump"

	last_jump_time = world.time
	is_jumping = FALSE

	if(user)
		to_chat(user, span_notice("Jump complete! Now in [target_system.system_name]."))
	return null

/datum/orbital_object/shuttle/proc/get_jump_destinations()
	if(!star_system)
		return list()
	var/list/destinations = list()
	for(var/system_id in SSsupercruise.star_systems)
		var/datum/overmap_star_system/system = SSsupercruise.star_systems[system_id]
		if(system == star_system || !system.can_jump)
			continue
		destinations += list(list(
			"id" = system.system_id,
			"name" = system.system_name,
			"description" = system.system_description
		))
	return destinations
