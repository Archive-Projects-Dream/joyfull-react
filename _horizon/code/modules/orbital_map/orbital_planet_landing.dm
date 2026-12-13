/// Starts the transition before the physics step returns. Site-less requests come from impacts.
/datum/orbital_object/shuttle/proc/begin_planet_landing(datum/orbital_object/planet/planet, site_id, mob/user, obj/machinery/computer/shuttle_flight/flight_console)
	if(QDELETED(planet) || !planet.landable || planet.star_system != star_system)
		return "Planet is unavailable for landing"
	if(!shuttle_port || is_docking || is_docked() || is_jumping)
		return "Shuttle is unavailable for landing"
	var/datum/planet_landing_site/site = site_id ? planet.landing_sites[site_id] : planet.get_default_landing_site()
	if(!site)
		return site_id ? "Unknown landing site" : "No available expedition site"
	var/status = site.get_status()
	if(!(status in list("charted", "loading", "available")))
		return "Landing site is [status]"

	var/datum/orbital_vector/offset = position.Subtract(planet.position)
	var/distance = offset.Length()
	if(distance > planet.get_landing_range())
		return "Move closer to the planet before landing"
	if(distance <= 0.01)
		offset = attitude_vector(heading, heading_pitch)
	else
		offset.ScaleSelf(1 / distance)
	offset.ScaleSelf(max(distance, planet.radius + 6))
	docked_offset.Set(offset.x, offset.y, offset.z)
	QDEL_NULL(landing_scene)
	is_docking = TRUE
	landing_site = site
	if(stratosphere_planet != planet || stratosphere_level?.orbital_view_phase == ORBITAL_VIEW_EXIT)
		enter_stratosphere(planet)
	landing_error = null
	site.approaching_shuttles |= src
	site.empty_since = null
	clear_pending_target()
	rotating_left = FALSE
	rotating_right = FALSE
	rotating_pitch_up = FALSE
	rotating_pitch_down = FALSE
	reset_flight_state()
	position_history.Cut()
	predicted_path.Cut()
	update_planet_landing_position()

	// Terrain loads yield. Run them outside the orbital physics tick.
	addtimer(CALLBACK(src, PROC_REF(complete_planet_landing), user, flight_console), 1)
	return null

/datum/orbital_object/shuttle/proc/update_planet_landing_position()
	var/datum/orbital_vector/centre = landing_site.planet.position
	var/datum/orbital_vector/body_velocity = landing_site.planet.velocity
	set_position(centre.x + docked_offset.x, centre.y + docked_offset.y, centre.z + docked_offset.z)
	velocity.Set(body_velocity.x, body_velocity.y, body_velocity.z)

/datum/orbital_object/shuttle/proc/complete_planet_landing(mob/user, obj/machinery/computer/shuttle_flight/flight_console)
	var/datum/planet_landing_site/site = landing_site
	var/error
	try
		if(QDELETED(site?.planet) || !site.ensure_loaded())
			error = "Landing site could not be loaded"
		else if(!QDELETED(src))
			if(flight_console)
				if(QDELETED(flight_console) || QDELETED(user))
					error = "Flight console or pilot is unavailable"
				else
					var/obj/machinery/computer/camera_advanced/shuttle_docker/orbital/docker = new()
					if(docker.launch(user, flight_console, site))
						return
					qdel(docker)
					error = "Failed to launch navigation camera"
			else
				error = land_at_planet_berth(site)
	catch(var/exception/landing_exception)
		log_world("ORBITAL: Landing failed for [name]: [landing_exception] ([landing_exception.file]:[landing_exception.line])")
		error = "Planetary landing failed"

	if(!QDELETED(src))
		end_planet_landing(error, user)

/datum/orbital_object/shuttle/proc/end_planet_landing(error, mob/user)
	if(error)
		landing_scene?.fade_away()
	else
		QDEL_NULL(landing_scene)
	var/datum/planet_landing_site/site = landing_site
	if(!QDELETED(site))
		site.approaching_shuttles -= src
		if(error && !QDELETED(site.planet))
			// Release the ship outside the collision shell with no inward momentum.
			var/distance = docked_offset.Length()
			docked_offset.ScaleSelf((distance + 12) / distance)
			update_planet_landing_position()
			set_stratosphere(site.planet, ORBITAL_VIEW_CRUISE)
	landing_site = null
	is_docking = FALSE
	if(error)
		shuttle_port?.clear_docking_ticket()
		landing_error = error
		landing_retry_after = world.time + 5 SECONDS
		if(!QDELETED(user))
			to_chat(user, span_warning(error))

/// Searches for a berth only within the selected site's loaded stack.
/datum/orbital_object/shuttle/proc/land_at_planet_berth(datum/planet_landing_site/site)
	var/datum/orbital_object/planet/planet = site.planet
	if(QDELETED(shuttle_port) || is_docked() || QDELETED(planet) || !site.landing_level)
		return "Shuttle or destination changed during landing"

	for(var/obj/docking_port/stationary/berth as anything in site.get_available_berths())
		var/datum/docking_ticket/ticket = shuttle_port.issue_docking_ticket(berth, planet, src)
		if(!ticket || ticket.docking_error)
			shuttle_port.clear_docking_ticket()
			continue
		if(!play_planet_descent(berth))
			return "Planetary descent cancelled"
		var/result = shuttle_port.initiate_docking(berth)
		if(QDELETED(src))
			return "Shuttle was removed during landing"
		shuttle_port?.clear_docking_ticket()
		if(result != DOCKING_SUCCESS || QDELETED(planet))
			return "Physical landing failed"
		update_planet_landing_position()
		set_docked_at(planet)
		play_planet_touchdown()
		reset_flight_state()
		return null
	return "No free landing berth fits this shuttle"
