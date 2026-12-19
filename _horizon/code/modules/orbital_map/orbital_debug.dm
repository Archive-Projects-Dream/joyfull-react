/**
 * Supercruise diagnostics.
 *
 * Tuning a guidance loop without being able to read the vectors is guesswork.
 */

/client/proc/orbital_debug_object()
	set name = "Orbital: Inspect Object"
	set category = "Debug"
	set desc = "Dumps the physics state of an orbital object."

	if(!check_rights(R_DEBUG))
		return

	var/list/choices = list()
	for(var/system_id in SSsupercruise.star_systems)
		var/datum/overmap_star_system/system = SSsupercruise.star_systems[system_id]
		for(var/datum/orbital_object/object as anything in system.orbital_objects)
			choices["[object.name] ([system.system_name])"] = object

	if(!length(choices))
		to_chat(src, span_warning("No orbital objects exist."))
		return

	var/choice = tgui_input_list(usr, "Object to inspect", "Orbital Debug", choices)
	if(!choice)
		return
	var/datum/orbital_object/target = choices[choice]
	if(QDELETED(target))
		return
	to_chat(src, target.get_debug_report())

/client/proc/orbital_debug_system()
	set name = "Orbital: System Report"
	set category = "Debug"
	set desc = "Summarises every object in a star system."

	if(!check_rights(R_DEBUG))
		return

	var/list/choices = list()
	for(var/system_id in SSsupercruise.star_systems)
		var/datum/overmap_star_system/system = SSsupercruise.star_systems[system_id]
		choices[system.system_name] = system

	var/choice = tgui_input_list(usr, "System", "Orbital Debug", choices)
	if(!choice)
		return
	var/datum/overmap_star_system/system = choices[choice]

	var/list/lines = list("<b>[system.system_name]</b>, sim time [round(SSsupercruise.simulation_time, 0.1)]s")
	for(var/datum/orbital_object/object as anything in system.orbital_objects)
		lines += "[object.name]: pos ([round(object.position.x, 0.1)], [round(object.position.y, 0.1)], [round(object.position.z, 0.1)]) \
			speed [round(object.velocity.Length(), 0.01)] ou/s SOI parent [object.primary_body?.name || "none"]"
	to_chat(src, lines.Join("<br>"))

/// Human readable dump of this object's physics state.
/datum/orbital_object/proc/get_debug_report()
	var/datum/orbital_vector/acceleration = last_acceleration || new /datum/orbital_vector()
	var/list/lines = list(
		"<b>[name]</b> ([unique_id])",
		"system: [star_system?.system_name || "none"]",
		"position: ([round(position.x, 0.01)], [round(position.y, 0.01)], [round(position.z, 0.01)]) ou",
		"velocity: ([round(velocity.x, 0.01)], [round(velocity.y, 0.01)], [round(velocity.z, 0.01)]) ou/s, speed [round(velocity.Length(), 0.01)]",
		"acceleration: ([round(acceleration.x, 0.0001)], [round(acceleration.y, 0.0001)], [round(acceleration.z, 0.0001)]) ou/s^2",
		"mass: [mass], mu: [get_gravitational_parameter()]",
		"SOI radius: [get_soi_radius() >= INFINITY ? "infinite" : get_soi_radius()]",
		"primary body: [primary_body?.name || "none"]",
		"ignores gravity: [ignore_gravity ? "yes" : "no"], static: [static_object ? "yes" : "no"]"
	)
	if(primary_body)
		var/distance = position.DistanceTo(primary_body.position)
		lines += "distance to primary: [round(distance, 0.1)] ou, circular speed there: [round(orbital_circular_speed(primary_body, distance), 0.01)] ou/s"
	return lines.Join("<br>")

/datum/orbital_object/shuttle/get_debug_report()
	. = ..()
	var/list/lines = list(
		"autopilot: mode [autopilot_mode], phase [autopilot_phase]",
		"thrust: requested [thrust_power]%, applied [applied_power]%",
		"attitude: yaw [round(heading, 0.1)], pitch [round(heading_pitch, 0.1)], roll [round(heading_roll, 0.1)]",
		"body rates (deg/s): roll [round(angular_velocity.x, 0.01)], pitch [round(-angular_velocity.y, 0.01)], yaw [round(angular_velocity.z, 0.01)]",
		"available acceleration: [round(get_braking_acceleration(), 0.01)] ou/s^2",
		"stopping distance: [round(get_stopping_distance(velocity.Length()), 0.1)] ou",
		"max speed: [max_speed] ou/s, SAS [sas_mode], RCS [rcs_mode], pods [get_rcs_module_count()]"
	)
	return "[.]<br>[lines.Join("<br>")]"
