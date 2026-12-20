/**
 * Shuttle docking, undocking and jump drive.
 */

/// Records the object the shuttle docked at and its offset from it.
/datum/orbital_object/shuttle/proc/set_docked_at(datum/orbital_object/dock)
	docked_at = dock
	if(!dock)
		return
	set_stratosphere(null, null)
	var/datum/orbital_vector/offset = position.Subtract(dock.position)
	docked_offset.Set(offset.x, offset.y, offset.z)

/datum/orbital_object/shuttle/proc/adjust_altitude(dz)
	if(!IS_FINITE(dz))
		return "Invalid altitude command"
	if(!dz)
		return null
	if(is_docked() || is_docking)
		return "Cannot change altitude while docked"
	if(!get_rcs_module_count())
		return "No working RCS pods. Check the hull mounts and water ducts."
	if(flight_orbit)
		cut_engines()
		disengage_autopilot()
	altitude_impulse = dz
	return null

/**
 * Docks at a station. Returns null on success or an error message.
 */
/datum/orbital_object/shuttle/proc/dock_at_station(datum/orbital_object/station/target_station)
	if(!target_station)
		return "No target station specified"
	if(is_docking)
		return "Already docking"
	if(is_docked())
		return "Already docked"
	if(!shuttle_port)
		return "Shuttle has no docking port"
	if(!target_station.in_docking_range(src))
		return "Out of docking range ([target_station.get_docking_range()]km)"

	// An on-demand hangar can yield during map loading. Recheck the approach before moving.
	is_docking = TRUE
	var/obj/docking_port/stationary/target_dock = target_station.get_available_docking_port(shuttle_port, original_dock, allow_growth = TRUE)
	if(QDELETED(src) || QDELETED(target_station) || QDELETED(shuttle_port) || is_docked() || !target_station.in_docking_range(src))
		is_docking = FALSE
		return "Docking cancelled while preparing a hangar"
	if(!target_dock)
		is_docking = FALSE
		return "No free berth fits this shuttle"

	docking_station = target_station
	target_station.berth_reservations[target_dock] = src

	var/docking_result = shuttle_port.initiate_docking(target_dock)
	if(QDELETED(src))
		return "Shuttle was removed during docking"
	if(!QDELETED(target_station))
		target_station.berth_reservations -= target_dock
	docking_station = null
	is_docking = FALSE
	if(docking_result != DOCKING_SUCCESS)
		return "Failed to dock shuttle ([docking_result])"

	original_dock = target_dock
	if(!QDELETED(target_station))
		set_docked_at(target_station)
		set_position(target_station.position.x, target_station.position.y, target_station.position.z)
	autopilot_enabled = FALSE
	has_target_position = FALSE
	reset_flight_state()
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

	var/datum/orbital_object/departure = docked_at
	var/obj/docking_port/stationary/current_dock = shuttle_port.get_docked()
	if(!current_dock || istype(current_dock, /obj/docking_port/stationary/transit))
		if(!QDELETED(departure))
			departure.undock_shuttle(src)
		docked_at = null
		return "Error: Shuttle not physically docked"

	var/datum/orbital_object/physical_host = SSsupercruise.get_orbital_berth_host(current_dock)
	if(physical_host && physical_host != departure)
		departure = physical_host
		docked_offset.Set(0, 0, 0)

	is_docking = TRUE
	if(!shuttle_port.assigned_transit)
		var/success = SSshuttle.generate_transit_dock(shuttle_port)
		if(QDELETED(src))
			return "Shuttle was removed during undocking"
		if(!success)
			is_docking = FALSE
			return "Error: Failed to generate transit dock"

	var/turf/launch_site
	var/datum/orbital_landing_scene/launch_scene
	if(istype(departure, /datum/orbital_object/planet))
		launch_site = get_turf(current_dock)
		var/obj/docking_port/mobile/launch_ship = shuttle_port
		var/obj/docking_port/stationary/transit/launch_dock = launch_ship.assigned_transit
		playsound(launch_ship, '_horizon/sound/effects/orbital_landing/spool.ogg', 35, FALSE, mixer_channel = CHANNEL_SHUTTLES)
		var/ready_at = world.time + ORBITAL_ASCENT_WARMUP
		launch_scene = prepare_orbital_landing_scene(current_dock, taking_off = TRUE)
		// Send the assembled first frame before moving any of the crew to transit.
		sleep(max(world.tick_lag, ready_at - world.time))
		if(QDELETED(src) || QDELETED(departure) || QDELETED(launch_ship) || QDELETED(current_dock) || QDELETED(launch_dock) || shuttle_port != launch_ship || launch_ship.assigned_transit != launch_dock || launch_ship.get_docked() != current_dock)
			qdel(launch_scene)
			if(!QDELETED(src))
				is_docking = FALSE
			return "Departure berth is no longer available"

	var/docking_result = shuttle_port.initiate_docking(shuttle_port.assigned_transit)
	if(QDELETED(src))
		return "Shuttle was removed during undocking"
	if(docking_result != DOCKING_SUCCESS)
		qdel(launch_scene)
		is_docking = FALSE
		stack_trace("Failed to move shuttle [shuttle_port.shuttle_id] to transit dock. Error code: [docking_result]")
		return "Error: Failed to move shuttle to transit ([docking_result])"

	if(!original_dock && !QDELETED(current_dock))
		if(!current_dock.delete_after)
			original_dock = current_dock
	if(!QDELETED(departure))
		// Leave room for the visible hull on the same side as the approach.
		var/datum/orbital_vector/direction = docked_offset.Length() > 0.01 ? docked_offset.GetNormalized() : attitude.forward.Copy()
		var/departure_radius = departure.radius
		if(istype(departure, /datum/orbital_object/station))
			var/datum/orbital_object/station/station = departure
			departure_radius = station.get_visual_radius()
		var/clearance = departure_radius + radius * 3 + 2
		var/datum/orbital_vector/new_pos = departure.position.Add(direction.Scale(clearance))
		set_position(new_pos.x, new_pos.y, new_pos.z)
		if(departure.star_system && departure.star_system != star_system)
			departure.star_system.add_object(src)
		departure.undock_shuttle(src)
	docked_at = null
	reset_flight_state()
	if(!QDELETED(departure))
		velocity.Set(departure.velocity.x, departure.velocity.y, departure.velocity.z)
		if(istype(departure, /datum/orbital_object/planet))
			set_stratosphere(departure, ORBITAL_VIEW_ASCENT, ORBITAL_ASCENT_TIME)
			if(!QDELETED(launch_scene))
				launch_scene.play(taking_off = TRUE)
			playsound(launch_site, '_horizon/sound/effects/orbital_landing/liftoff_outside.ogg', 52, FALSE, mixer_channel = CHANNEL_SHUTTLES)
			playsound(shuttle_port, '_horizon/sound/effects/orbital_landing/launch.ogg', 47, FALSE, pressure_affected = FALSE, mixer_channel = CHANNEL_SHUTTLES)
	is_docking = FALSE
	position_history.Cut()
	predicted_path.Cut()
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
