/// Transit and planetary sky can show the same planet while retaining independent maps.
/datum/virtual_level/proc/set_orbital_planet_view(datum/orbital_object/planet/planet, phase, aboard = FALSE)
	if(orbital_view_planet == planet && orbital_view_phase == phase && orbital_view_aboard == aboard)
		return
	orbital_view_planet = planet
	orbital_view_phase = phase
	orbital_view_started_at = world.time
	orbital_view_aboard = aboard
	SEND_SIGNAL(src, COMSIG_VIRTUAL_LEVEL_ORBITAL_VIEW_CHANGED)

/datum/orbital_object/planet/proc/get_stratosphere_range()
	return radius + 55

/datum/orbital_object/planet/proc/get_low_orbit_radius()
	return radius + 24

/// Whole map units, with low orbit always available even for small spheres.
/datum/orbital_object/planet/proc/get_max_orbit_radius()
	return max(get_low_orbit_radius(), round(soi_radius))

/datum/orbital_object/shuttle/proc/update_stratosphere()
	var/phase = stratosphere_level?.orbital_view_phase
	if(phase == ORBITAL_VIEW_ASCENT && !QDELETED(stratosphere_planet))
		return
	if(!QDELETED(stratosphere_planet))
		if(stratosphere_planet.star_system != star_system)
			set_stratosphere(null, null)
		else if(position.DistanceTo(stratosphere_planet.position) <= stratosphere_planet.get_stratosphere_range() + (phase == ORBITAL_VIEW_EXIT ? 0 : 8))
			if(phase == ORBITAL_VIEW_EXIT)
				enter_stratosphere(stratosphere_planet)
			else if(stratosphere_level != shuttle_port?.assigned_transit?.get_virtual_level())
				set_stratosphere(stratosphere_planet, ORBITAL_VIEW_CRUISE)
			return

	var/datum/orbital_object/planet/nearest
	var/nearest_distance
	for(var/datum/orbital_object/planet/planet in star_system?.orbital_objects)
		var/distance = position.DistanceTo(planet.position)
		if(distance <= planet.get_stratosphere_range() && (!nearest || distance < nearest_distance))
			nearest = planet
			nearest_distance = distance
	if(nearest)
		enter_stratosphere(nearest)
	else if(QDELETED(stratosphere_planet) || !stratosphere_level)
		set_stratosphere(null, null)
	else if(phase != ORBITAL_VIEW_EXIT)
		set_stratosphere(stratosphere_planet, ORBITAL_VIEW_EXIT, ORBITAL_EXIT_TIME)
		shuttle_port.flash_orbital_entry_hull(ORBITAL_EXIT_TIME)

/datum/orbital_object/shuttle/proc/enter_stratosphere(datum/orbital_object/planet/planet)
	set_stratosphere(planet, ORBITAL_VIEW_ENTRY, ORBITAL_ENTRY_TIME)
	if(!stratosphere_level)
		return
	shuttle_port.flash_orbital_entry_hull(ORBITAL_ENTRY_TIME)
	playsound(shuttle_port, '_horizon/sound/effects/orbital_landing/entry.ogg', 38, FALSE, pressure_affected = FALSE, mixer_channel = CHANNEL_SHUTTLES)

/datum/orbital_object/shuttle/proc/finish_stratosphere_transition(phase, transition_ends)
	if(stratosphere_transition_ends != transition_ends || stratosphere_level?.orbital_view_phase != phase)
		return
	if(phase == ORBITAL_VIEW_EXIT || QDELETED(stratosphere_planet))
		set_stratosphere(null, null)
	else
		set_stratosphere(stratosphere_planet, ORBITAL_VIEW_CRUISE)
		if(phase == ORBITAL_VIEW_ASCENT)
			update_stratosphere()

/datum/orbital_object/shuttle/proc/set_stratosphere(datum/orbital_object/planet/planet, phase, transition_time = 0)
	var/datum/virtual_level/transit_level = shuttle_port?.assigned_transit?.get_virtual_level()
	stratosphere_transition_ends = 0
	if(!planet || stratosphere_level != transit_level)
		stratosphere_level?.set_orbital_planet_view(null, null)
		stratosphere_level = null
	stratosphere_planet = planet
	if(!planet || !transit_level)
		return
	stratosphere_level = transit_level
	transit_level.set_orbital_planet_view(planet, phase, aboard = TRUE)
	if(transition_time)
		stratosphere_transition_ends = world.time + transition_time
		addtimer(CALLBACK(src, PROC_REF(finish_stratosphere_transition), phase, stratosphere_transition_ends), transition_time)

/// Run the descent only after a real landing berth is known. The loading hold stays in force.
/datum/orbital_object/shuttle/proc/play_planet_descent(obj/docking_port/stationary/berth)
	var/datum/planet_landing_site/site = landing_site
	var/obj/docking_port/mobile/ship = shuttle_port
	if(QDELETED(site) || QDELETED(berth) || QDELETED(ship))
		return FALSE
	var/datum/orbital_landing_scene/scene = prepare_orbital_landing_scene(berth)
	var/entry_remaining = stratosphere_transition_ends - world.time
	if(stratosphere_level?.orbital_view_phase == ORBITAL_VIEW_ENTRY && entry_remaining > 0)
		sleep(entry_remaining)
	if(QDELETED(src) || QDELETED(site) || QDELETED(berth) || QDELETED(ship) || landing_site != site || shuttle_port != ship)
		qdel(scene)
		return FALSE
	set_stratosphere(site.planet, ORBITAL_VIEW_DESCENT)
	scene?.play(taking_off = FALSE)
	ship.create_ripples(berth, ORBITAL_DESCENT_TIME)
	var/list/landing_preview = ship.ripples.Copy()
	var/static/list/cabin_cues = list(
		list(ORBITAL_DESCENT_HEAT_START, '_horizon/sound/effects/orbital_landing/entry.ogg', 55),
		list(1 SECONDS, '_horizon/sound/effects/orbital_landing/clouds.ogg', 45),
		list(3 SECONDS, '_horizon/sound/effects/orbital_landing/thrusters.ogg', 50),
	)
	var/channel = SSsounds.random_available_channel()
	var/list/listeners = list()
	var/descent_started = world.time
	var/touchdown = descent_started + ORBITAL_DESCENT_TIME
	for(var/list/cue as anything in cabin_cues)
		sleep(max(1, descent_started + cue[1] - world.time))
		if(QDELETED(src) || QDELETED(berth) || QDELETED(ship) || landing_site != site || shuttle_port != ship)
			break
		if(cue[1] == ORBITAL_DESCENT_HEAT_START)
			ship.flash_orbital_entry_hull(ORBITAL_DESCENT_HEAT_TIME)
		listeners |= playsound(ship, cue[2], cue[3], FALSE, channel = channel, pressure_affected = FALSE, mixer_channel = CHANNEL_SHUTTLES)
	if(!QDELETED(src) && !QDELETED(berth) && !QDELETED(ship) && landing_site == site && shuttle_port == ship)
		sleep(max(1, touchdown - 1.4 SECONDS - world.time))
		if(!QDELETED(src) && !QDELETED(berth) && !QDELETED(ship) && landing_site == site && shuttle_port == ship)
			ship.show_orbital_touchdown_dust(berth)
			playsound(berth, '_horizon/sound/effects/orbital_landing/approach.ogg', 48, FALSE, mixer_channel = CHANNEL_SHUTTLES)
			sleep(max(1, touchdown - world.time))

	for(var/mob/listener as anything in listeners)
		if(listener?.client)
			SEND_SOUND(listener, sound(null, channel = channel))
	if(!QDELETED(ship))
		ship.ripples -= landing_preview
	QDEL_LIST(landing_preview)
	if(QDELETED(src) || QDELETED(berth) || QDELETED(ship) || shuttle_port != ship || landing_site != site)
		scene?.fade_away()
		return FALSE
	// The physical move can yield after transferring the crew. Retire the exterior
	// stand-in first so it cannot briefly cover the cabin on the new level.
	if(!QDELETED(scene))
		QDEL_NULL(scene.hull)
		QDEL_NULL(scene.shadow)
	return TRUE

/datum/orbital_object/shuttle/proc/play_planet_touchdown()
	shuttle_port.show_orbital_touchdown_dust()
	playsound(shuttle_port, '_horizon/sound/effects/orbital_landing/touchdown.ogg', 55, FALSE, mixer_channel = CHANNEL_SHUTTLES)
