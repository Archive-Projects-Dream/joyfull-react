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
	set_stratosphere(site.planet, ORBITAL_VIEW_DESCENT)
	ship.create_ripples(berth, ORBITAL_DESCENT_TIME)
	playsound(berth, 'sound/ambience/earth_rumble/earth_rumble_distant1.ogg', 35, FALSE)
	sleep(ORBITAL_DESCENT_TIME)
	if(!QDELETED(ship))
		ship.remove_ripples()
	return !QDELETED(src) && !QDELETED(berth) && !QDELETED(ship) && shuttle_port == ship && landing_site == site

/datum/orbital_object/shuttle/proc/play_planet_touchdown()
	playsound(shuttle_port, 'sound/effects/heavy_drop1.ogg', 45, FALSE)

