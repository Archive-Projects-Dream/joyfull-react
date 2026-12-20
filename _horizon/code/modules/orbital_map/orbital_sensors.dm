/// Keep installed hardware local to the same mobile port areas used by RCS.
/area
	var/list/orbital_radar_panels

/obj/machinery/exoscanner/shuttle_part/radar_panel
	always_area_sensitive = TRUE

/obj/machinery/exoscanner/shuttle_part/radar_panel/Initialize(mapload)
	. = ..()
	var/area/hull = get_area(src)
	if(hull)
		LAZYOR(hull.orbital_radar_panels, src)

/obj/machinery/exoscanner/shuttle_part/radar_panel/on_enter_area(datum/source, area/hull)
	. = ..()
	LAZYOR(hull.orbital_radar_panels, src)

/obj/machinery/exoscanner/shuttle_part/radar_panel/on_exit_area(datum/source, area/hull)
	. = ..()
	LAZYREMOVE(hull.orbital_radar_panels, src)

/obj/machinery/exoscanner/shuttle_part/radar_panel/Destroy()
	var/area/hull = get_area(src)
	if(hull)
		LAZYREMOVE(hull.orbital_radar_panels, src)
	return ..()

/obj/machinery/exoscanner/shuttle_part/radar_panel/examine(mob/user)
	. = ..()
	. += span_notice("A powered panel secured aboard a shuttle extends ship detection from [ORBITAL_SENSOR_RANGE] to [ORBITAL_RADAR_RANGE] km.")

/datum/orbital_object/shuttle/proc/sensor_range()
	for(var/area/hull as anything in shuttle_port?.shuttle_areas)
		for(var/obj/machinery/exoscanner/shuttle_part/radar_panel/panel as anything in hull.orbital_radar_panels)
			if(!QDELETED(panel) && isturf(panel.loc) && get_area(panel) == hull && panel.is_ready())
				return ORBITAL_RADAR_RANGE
	return ORBITAL_SENSOR_RANGE

/// Charted bodies stay available to navigation throughout the system.
/datum/orbital_object/shuttle/proc/can_track(datum/orbital_object/contact, detection_range)
	if(QDELETED(contact) || contact == src || !star_system || contact.star_system != star_system)
		return FALSE
	if(!istype(contact, /datum/orbital_object/shuttle))
		return TRUE
	var/datum/orbital_object/shuttle/other = contact
	if(other.is_docked())
		return FALSE
	if(isnull(detection_range))
		detection_range = sensor_range()
	var/datum/orbital_vector/origin = docked_at ? docked_at.position : position
	return origin.DistanceTo(other.position) <= detection_range

/// The same visibility rule applies to a new order and to a previously acquired ID.
/datum/orbital_object/shuttle/proc/resolve_contact(object_id)
	if(!istext(object_id) || !star_system)
		return null
	var/datum/orbital_object/contact = SSsupercruise.find_object(object_id, star_system)
	return can_track(contact) ? contact : null

/// Positive closure means the distance is falling. A transverse pass can have
/// high relative speed with zero closure. At zero range there is no sight line.
/datum/orbital_object/shuttle/proc/add_contact_motion(list/data, datum/orbital_object/shuttle/contact)
	var/datum/orbital_object/origin = docked_at || src
	var/datum/orbital_vector/offset = contact.position.Subtract(origin.position)
	var/datum/orbital_vector/relative = origin.velocity.Subtract(contact.velocity)
	var/distance = offset.Length()
	data["contact_range"] = distance
	data["relative_speed"] = relative.Length()
	if(distance > 0)
		data["closing_speed"] = relative.Dot(offset) / distance
