/**
 * # Orbital Planet
 */
/datum/orbital_object/planet
	render_mode = "planet"
	radius = 54
	mass = 200
	static_object = FALSE
	ignore_gravity = TRUE

	var/description = "A distant celestial body."
	/// Name of the map family this planet generates (e.g. "Mycelial Abyss",
	/// "Rocky Wastes") — what the player actually lands on. Shown on the
	/// orbital map so a planet's name says what its map is.
	var/map_name = "Uncharted World"
	/// Determines the surface pattern on the orbital map, independent of the landing biome.
	var/planet_surface = "rocky"
	/// Seed for the orbital appearance. The temporary terrain has its own generator.
	var/surface_seed
	var/planet_size = 250
	var/landable = TRUE
	var/map_generator_type = /datum/map_generator/planet_generator/rocky
	var/baseturf_type = /turf/open/space/basic
	var/preserve_level = FALSE
	/// Optional site subtypes keyed by their stable chart ID.
	var/list/landing_site_types
	var/list/datum/planet_landing_site/landing_sites = list()

	var/datum/orbital_object/star/orbit_center = null
	var/orbit_radius = 100
	var/soi_radius = 150

	var/orbit_inclination = 0
	var/orbit_ascension = 0
	var/orbit_angle = 0
	var/orbit_speed = 1.0

/datum/orbital_object/planet/New(x_pos, y_pos, z_pos, planet_name, set_type = /datum/orbital_object/planet/rocky, datum/overmap_star_system/spawn_system = null)
	. = ..(x_pos, y_pos, z_pos, spawn_system)
	name = planet_name
	if(landable)
		var/list/chart_positions = list(list(25, 30), list(73, 35), list(31, 72), list(76, 75))
		var/site_count = planet_size + 2 >= 150 ? 4 : 2
		for(var/i in 1 to site_count)
			var/id = "landing_[i]"
			var/site_type = landing_site_types?[id] || /datum/planet_landing_site
			var/list/coordinates = chart_positions[i]
			landing_sites[id] = new site_type(src, id, "Expedition Site [i]", coordinates[1], coordinates[2])

/datum/orbital_object/planet/proc/setup_orbit(datum/orbital_object/star/center, _radius, inclination, ascension, angular_speed, initial_angle)
	if(!center)
		return
	orbit_center = center
	orbit_radius = _radius
	orbit_inclination = inclination
	orbit_ascension = ascension
	orbit_speed = angular_speed
	orbit_angle = initial_angle

	// Sphere of influence from the mass ratio, clamped to a playable band.
	// A ship inside this radius treats the planet, not the star, as its
	// gravity source.
	var/mass_ratio = center.mass > 0 ? (mass / center.mass) : 0
	if(mass_ratio > 0)
		soi_radius = clamp(orbit_radius * (mass_ratio ** 0.4), ORBITAL_SOI_MIN, ORBITAL_SOI_MAX)
	else
		soi_radius = ORBITAL_SOI_MIN

	process(0)

/datum/orbital_object/planet/proc/get_landing_range()
	return radius + 35

/datum/orbital_object/planet/proc/get_default_landing_site()
	for(var/id in landing_sites)
		var/datum/planet_landing_site/site = landing_sites[id]
		if(site.site_type == "expedition" && (site.get_status() in list("charted", "loading", "available")))
			return site
	return null

/// Returns all loaded levels, including the upper and lower floors of each site.
/datum/orbital_object/planet/proc/get_planet_levels()
	. = list()
	for(var/id in landing_sites)
		var/datum/planet_landing_site/site = landing_sites[id]
		if(site.landing_level)
			. += site.landing_level.parent_map_zone.virtual_levels

/datum/orbital_object/planet/get_map_data()
	var/list/data = ..()
	if(orbit_center)
		data["orbit_center_id"] = orbit_center.unique_id
		data["orbit_radius"] = orbit_radius
		data["orbit_inclination"] = orbit_inclination
		data["orbit_ascension"] = orbit_ascension
	data["landable"] = landable
	data["planet_surface"] = planet_surface
	data["planet_map_name"] = map_name
	data["planet_surface_seed"] = surface_seed
	data["atmosphere_radius"] = get_stratosphere_range()
	if(landable)
		data["landing_range"] = get_landing_range()
		var/list/site_data = list()
		for(var/id in landing_sites)
			var/datum/planet_landing_site/site = landing_sites[id]
			site_data += list(list(
				"id" = site.id,
				"name" = site.name,
				"type" = site.site_type,
				"x" = site.chart_x,
				"y" = site.chart_y,
				"status" = site.get_status(),
			))
		data["landing_sites"] = site_data
	return data

/datum/orbital_object/planet/process(seconds_per_tick)
	if(!orbit_center)
		return

	orbit_angle = MODULUS(orbit_angle + (orbit_speed * seconds_per_tick), 360)
	var/base_x = orbit_radius * cos(orbit_angle)
	var/base_y = orbit_radius * sin(orbit_angle)

	var/inc_y = base_y * cos(orbit_inclination)
	var/inc_z = base_y * sin(orbit_inclination)

	var/final_x = base_x * cos(orbit_ascension) - inc_y * sin(orbit_ascension)
	var/final_y = base_x * sin(orbit_ascension) + inc_y * cos(orbit_ascension)
	var/final_z = inc_z

	// set_position keeps the star system's collision grid in sync with the
	// orbit; a plain position.Set left the planet in its spawn cell forever.
	set_position(
		orbit_center.position.x + final_x,
		orbit_center.position.y + final_y,
		orbit_center.position.z + final_z
	)

	var/d_omega = orbit_speed * (PI / 180)
	var/vx = -orbit_radius * sin(orbit_angle) * d_omega * cos(orbit_ascension) - (orbit_radius * cos(orbit_angle) * cos(orbit_inclination) * sin(orbit_ascension)) * d_omega
	var/vy = orbit_radius * cos(orbit_angle) * d_omega * sin(orbit_ascension) - (orbit_radius * sin(orbit_angle) * cos(orbit_inclination) * cos(orbit_ascension)) * d_omega
	var/vz = (orbit_radius * sin(orbit_angle) * sin(orbit_inclination)) * d_omega

	velocity.Set(vx, vy, vz)

/datum/orbital_object/planet/interact(datum/orbital_object/shuttle/interacting_shuttle, mob/user, obj/machinery/computer/shuttle_flight/flight_console = null)
	if(!istype(interacting_shuttle))
		return "Only shuttles can interact with planets"

	if(!landable)
		to_chat(user, span_warning("[name] is not suitable for landing. [description]"))
		return "Not landable"

	if(flight_console)
		return interacting_shuttle.begin_planet_landing(src, user = user, flight_console = flight_console)

	return list_based_dock(interacting_shuttle, user)

/datum/orbital_object/planet/proc/list_based_dock(datum/orbital_object/shuttle/interacting_shuttle, mob/user)
	if(interacting_shuttle.position.DistanceTo(position) > get_landing_range())
		return "Move closer to the planet before landing"
	var/list/available = list()
	for(var/id in landing_sites)
		var/datum/planet_landing_site/site = landing_sites[id]
		if(site.get_status() in list("charted", "loading", "available"))
			available[site.name] = id
	if(!length(available))
		return "No available landing sites"
	var/selected = tgui_input_list(user, "Select a landing site:", "Planet Landing", available)
	if(!selected)
		return "Cancelled"
	if(QDELETED(src) || QDELETED(interacting_shuttle))
		return "Landing site is no longer available"
	return interacting_shuttle.begin_planet_landing(src, available[selected], user)

/datum/orbital_object/planet/undock_shuttle(datum/orbital_object/shuttle/target_shuttle)
	if(!target_shuttle)
		return "Invalid shuttle"
	target_shuttle.docked_at = null
	return null
