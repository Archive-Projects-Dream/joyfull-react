/**
 * # Orbital Star
 * Central celestial object that emits gravity and light.
 */
/datum/orbital_object/star
	render_mode = "star"
	radius = 128
	supercruise_color = "#ffde7a"
	name = "Star"
	mass = 5000
	var/collision_radius = 134
	var/star_class = "yellow_dwarf"

/datum/orbital_object/star/orange_dwarf
	radius = 104
	collision_radius = 110
	supercruise_color = "#ffa173"
	star_class = "orange_dwarf"

/datum/orbital_object/star/New(x_pos = 0, y_pos = 0, z_pos = 0, star_name = "Star", datum/overmap_star_system/spawn_system = null)
	. = ..(x_pos, y_pos, z_pos, spawn_system)
	name = star_name

/datum/orbital_object/star/process(seconds_per_tick)
	return

/datum/orbital_object/star/get_map_data()
	var/list/data = ..()
	data["star_class"] = star_class
	return data

/datum/orbital_object/star/interact(datum/orbital_object/shuttle/interacting_shuttle, mob/user)
	return "Cannot dock with a star"
