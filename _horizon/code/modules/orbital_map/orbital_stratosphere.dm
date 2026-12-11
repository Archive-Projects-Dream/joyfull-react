/// Transit and planetary sky can show the same planet while retaining independent maps.
/datum/virtual_level/proc/set_orbital_planet_view(datum/orbital_object/planet/planet, phase)
	if(orbital_view_planet == planet && orbital_view_phase == phase)
		return
	orbital_view_planet = planet
	orbital_view_phase = phase
	SEND_SIGNAL(src, COMSIG_VIRTUAL_LEVEL_ORBITAL_VIEW_CHANGED)

/datum/orbital_object/planet/proc/get_stratosphere_range()
	return radius + 55

/datum/orbital_object/planet/proc/get_low_orbit_radius()
	return radius + 24

/datum/orbital_object/shuttle/proc/update_stratosphere()
	if(stratosphere_planet?.star_system == star_system && !QDELETED(stratosphere_planet))
		if(position.DistanceTo(stratosphere_planet.position) <= stratosphere_planet.get_stratosphere_range() + 8)
			if(stratosphere_level != shuttle_port?.assigned_transit?.get_virtual_level())
				set_stratosphere(stratosphere_planet, ORBITAL_VIEW_CRUISE)
			return
	var/datum/orbital_object/planet/nearest
	var/nearest_distance
	for(var/datum/orbital_object/planet/planet in star_system?.orbital_objects)
		var/distance = position.DistanceTo(planet.position)
		if(distance <= planet.get_stratosphere_range() && (!nearest || distance < nearest_distance))
			nearest = planet
			nearest_distance = distance
	set_stratosphere(nearest, nearest ? ORBITAL_VIEW_CRUISE : null)

/datum/orbital_object/shuttle/proc/set_stratosphere(datum/orbital_object/planet/planet, phase)
	var/datum/virtual_level/transit_level = shuttle_port?.assigned_transit?.get_virtual_level()
	if(!planet || stratosphere_level != transit_level)
		stratosphere_level?.set_orbital_planet_view(null, null)
		stratosphere_level = null
	stratosphere_planet = planet
	if(planet && transit_level)
		stratosphere_level = transit_level
		transit_level.set_orbital_planet_view(planet, phase)

/// Run the descent only after a real landing berth is known. The loading hold stays in force.
/datum/orbital_object/shuttle/proc/play_planet_descent(obj/docking_port/stationary/berth)
	var/datum/planet_landing_site/site = landing_site
	var/obj/docking_port/mobile/ship = shuttle_port
	if(QDELETED(site) || QDELETED(berth) || QDELETED(ship))
		return FALSE
	var/datum/orbital_landing_scene/scene = prepare_orbital_landing_scene(berth)
	scene?.play(taking_off = FALSE)
	if(QDELETED(src) || QDELETED(berth) || QDELETED(ship) || landing_site != site || shuttle_port != ship)
		qdel(scene)
		return FALSE
	set_stratosphere(site.planet, ORBITAL_VIEW_DESCENT)
	ship.create_ripples(berth, ORBITAL_DESCENT_TIME)
	var/list/landing_preview = ship.ripples.Copy()
	ship.flash_orbital_entry_hull()
	playsound(berth, '_horizon/sound/effects/orbital_landing/approach.ogg', 48, FALSE, mixer_channel = CHANNEL_SHUTTLES)

	var/static/list/cabin_cues = list(
		list('_horizon/sound/effects/orbital_landing/entry.ogg', 48, 1.8 SECONDS),
		list('_horizon/sound/effects/orbital_landing/clouds.ogg', 38, 1.5 SECONDS),
		list('_horizon/sound/effects/orbital_landing/thrusters.ogg', 45, ORBITAL_DESCENT_TIME - 3.3 SECONDS),
	)
	var/channel = SSsounds.random_available_channel()
	var/list/listeners = list()
	var/cue_time = world.time
	for(var/list/cue as anything in cabin_cues)
		if(QDELETED(src) || QDELETED(berth) || QDELETED(ship) || landing_site != site || shuttle_port != ship)
			break
		listeners |= playsound(ship, cue[1], cue[2], FALSE, channel = channel, pressure_affected = FALSE, mixer_channel = CHANNEL_SHUTTLES)
		cue_time += cue[3]
		sleep(max(1, cue_time - world.time))

	for(var/mob/listener as anything in listeners)
		if(listener?.client)
			SEND_SOUND(listener, sound(null, channel = channel))
	if(!QDELETED(ship))
		ship.ripples -= landing_preview
	QDEL_LIST(landing_preview)
	if(QDELETED(src) || QDELETED(berth) || QDELETED(ship) || shuttle_port != ship || landing_site != site)
		qdel(scene)
		return FALSE
	return TRUE

/datum/orbital_object/shuttle/proc/play_planet_touchdown()
	shuttle_port.show_orbital_touchdown_dust()
	playsound(shuttle_port, '_horizon/sound/effects/orbital_landing/touchdown.ogg', 55, FALSE, mixer_channel = CHANNEL_SHUTTLES)
