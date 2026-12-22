/// Keep installed hardware local to the same mobile port areas used by RCS.
/area
	var/list/orbital_radar_panels
	var/list/orbital_signal_hardware

/// Separate orbital electronics with physical power and mounting requirements.
/obj/machinery/orbital_signal
	abstract_type = /obj/machinery/orbital_signal
	icon = '_horizon/code/modules/shipbreaking/icons/exterior.dmi'
	anchored = TRUE
	density = FALSE
	layer = LOW_ITEM_LAYER
	idle_power_usage = BASE_MACHINE_IDLE_CONSUMPTION
	always_area_sensitive = TRUE

/obj/machinery/orbital_signal/Initialize(mapload)
	. = ..()
	var/area/hull = get_area(src)
	if(hull)
		LAZYOR(hull.orbital_signal_hardware, src)

/obj/machinery/orbital_signal/on_enter_area(datum/source, area/hull)
	. = ..()
	LAZYOR(hull.orbital_signal_hardware, src)

/obj/machinery/orbital_signal/on_exit_area(datum/source, area/hull)
	. = ..()
	LAZYREMOVE(hull.orbital_signal_hardware, src)

/obj/machinery/orbital_signal/Destroy()
	var/area/hull = get_area(src)
	if(hull)
		LAZYREMOVE(hull.orbital_signal_hardware, src)
	return ..()

/obj/machinery/orbital_signal/wrench_act(mob/living/user, obj/item/tool)
	. = ..()
	if(default_unfasten_wrench(user, tool, time = 1 SECONDS) == SUCCESSFUL_UNFASTEN)
		if(anchored)
			SET_BASE_PIXEL(initial(base_pixel_x), initial(base_pixel_y))
		else
			SET_BASE_PIXEL(0, 0)
	return ITEM_INTERACT_SUCCESS

/obj/machinery/orbital_signal/attack_hand(mob/living/user, list/modifiers)
	if(!anchored && try_carry_component(src, user))
		return TRUE
	return ..()

/obj/machinery/orbital_signal/proc/is_ready()
	return anchored && is_operational && !panel_open

/obj/machinery/orbital_signal/transponder
	name = "orbital transponder"
	desc = "An identification beacon and passive orbital signal receiver. Its beacon can be switched off by hand."
	icon_state = "blister_open"
	/// Reception remains available while the beacon is disabled.
	var/broadcast_enabled = TRUE
	/// The physical unit retains its receive/transmit channel when moved or powered down.
	var/orbital_channel = ORBITAL_CHANNEL_DEFAULT

/obj/machinery/orbital_signal/transponder/examine(mob/user)
	. = ..()
	. += span_notice("Identification beacon: [broadcast_enabled ? "enabled" : "disabled"], [orbital_channel / 10] MHz. Working receiver range: [ORBITAL_TRANSPONDER_RANGE] km.")

MAPPING_DIRECTIONAL_HELPERS(/obj/machinery/orbital_signal/transponder, 18)

/obj/machinery/orbital_signal/tightbeam
	name = "orbital tightbeam antenna"
	desc = "A directional optical transceiver. Aim it from the signals station or at the antenna itself."
	icon_state = "dish"
	var/gimbal_enabled = TRUE
	var/datum/orbital_aim/aim = new

MAPPING_DIRECTIONAL_HELPERS(/obj/machinery/orbital_signal/tightbeam, 12)

/// Check the physical hardware on this mobile port, including multiple units for redundancy.
/datum/orbital_object/shuttle/proc/orbital_signal_status()
	var/list/receivers = list()
	var/list/beacons = list()
	var/aim_available = FALSE
	for(var/area/hull as anything in shuttle_port?.shuttle_areas)
		for(var/obj/machinery/orbital_signal/device as anything in hull.orbital_signal_hardware)
			if(QDELETED(device) || !isturf(device.loc) || get_area(device) != hull || !device.is_ready())
				continue
			if(istype(device, /obj/machinery/orbital_signal/transponder))
				var/obj/machinery/orbital_signal/transponder/beacon = device
				receivers |= beacon.orbital_channel
				if(beacon.broadcast_enabled && !signal_silence)
					beacons |= beacon.orbital_channel
			else if(istype(device, /obj/machinery/orbital_signal/tightbeam))
				var/obj/machinery/orbital_signal/tightbeam/dish = device
				aim_available = aim_available || dish.gimbal_enabled
	if(length(beacons) && !radio_network().archive_ready())
		beacons.Cut()
	return list("receivers" = receivers, "beacons" = beacons, "tightbeam" = aim_available)

/// Shared by the map and the send-time pointing check. A bearing alone never qualifies.
/datum/orbital_object/shuttle/proc/received_beacon_channel(datum/orbital_vector/origin, list/receivers)
	if(!length(receivers) || origin.DistanceTo(position) > ORBITAL_TRANSPONDER_RANGE)
		return null
	var/list/signals = orbital_signal_status()
	var/list/matched = receivers & signals["beacons"]
	return length(matched) ? matched[1] : null

/// Self-reported navigation data only. It deliberately uses a distinct render mode.
/datum/orbital_object/shuttle/proc/transponder_map_data(channel)
	return list(
		"id" = unique_id,
		"name" = name,
		"render_mode" = "transponder",
		"position_x" = position.x,
		"position_y" = position.y,
		"position_z" = position.z,
		"velocity_x" = velocity.x,
		"velocity_y" = velocity.y,
		"velocity_z" = velocity.z,
		"radius" = 0,
		"priority" = 10,
		"vel_mult" = velocity_multiplier,
		"supercruise_color" = "#71e5ff",
		"beacon_frequency" = channel / 10,
	)

/// A coarse direction contains neither the emitter's identity nor its true distance.
/datum/orbital_object/shuttle/proc/radar_bearing(datum/orbital_vector/origin)
	var/datum/orbital_vector/offset = position.Subtract(origin)
	var/distance = offset.Length()
	if(!distance || distance > ORBITAL_RADAR_EMISSION_RANGE || sensor_range(origin) != ORBITAL_RADAR_RANGE)
		return null
	return list(round(offset.x / distance, 0.1), round(offset.y / distance, 0.1), round(offset.z / distance, 0.1))

/obj/machinery/exoscanner/shuttle_part/radar_panel
	always_area_sensitive = TRUE
	/// Standby affects only the orbital radar, never the exoscanner network.
	var/orbital_radar_enabled = TRUE
	var/sector_enabled = FALSE
	var/datum/orbital_aim/aim = new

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
	. += span_notice("Orbital radar: [orbital_radar_enabled ? "enabled" : "standby"].")

/datum/orbital_object/shuttle
	/// This inhibit follows the ship, even if a panel is replaced during silence.
	var/signal_silence = FALSE
	/// Previous public samples only, keyed by ID. Never retain a target datum.
	var/list/sensor_samples
	var/sensor_sample_time
	var/list/recent_losses
	var/list/sensor_journal

/datum/orbital_object/shuttle/proc/reset_sensor_picture()
	sensor_samples = null
	sensor_sample_time = null
	recent_losses = null
	sensor_journal = null

/// Reuse the visibility pass. Multiple stations can read the same picture.
/// Only a transition into loss creates a log entry.
/datum/orbital_object/shuttle/proc/finish_sensor_scan(list/data, list/observations, now)
	for(var/id in sensor_samples)
		if(observations[id])
			continue
		var/list/sample = sensor_samples[id]
		var/source = sample["render_mode"] == "transponder" ? "Beacon" : (sample["contact_range"] > ORBITAL_SENSOR_RANGE ? "Radar" : "Sensor")
		var/list/point = list(sample["position_x"], sample["position_y"], sample["position_z"])
		var/list/motion = list(sample["velocity_x"], sample["velocity_y"], sample["velocity_z"])
		LAZYINITLIST(recent_losses)
		recent_losses[id] = list("id" = id, "name" = sample["name"], "source" = source, "seen" = sensor_sample_time, "point" = point, "motion" = motion)
		LAZYINITLIST(sensor_journal)
		if(length(sensor_journal) >= 128)
			sensor_journal.Cut(1, 2)
		sensor_journal += list(list(sample["name"], source, sensor_sample_time, point))
	sensor_samples = observations
	sensor_sample_time = now
	data["sensorTime"] = now
	data["sensorJournal"] = sensor_journal
	// After ten seconds only the station following a particular sample
	// keeps it locally. No per-ship trajectory calculation here.
	var/list/marks = list()
	for(var/id in recent_losses)
		var/list/lost = recent_losses[id]
		if(observations[id] || round(now - lost["seen"], 0.1) >= 10)
			recent_losses -= id
		else
			marks += list(lost)
	data["lostContacts"] = marks

/// With no point, return maximum reach. With a point, test every active
/// panel's sector. The same test gates radar tracks and passive intercepts.
/datum/orbital_object/shuttle/proc/sensor_range(datum/orbital_vector/point, list/snapshot)
	var/list/sectors
	if(snapshot)
		sectors = list()
		snapshot["radarSectors"] = sectors
		snapshot["radarOmni"] = FALSE
	if(signal_silence)
		return ORBITAL_SENSOR_RANGE
	var/datum/orbital_vector/origin = docked_at ? docked_at.position : position
	var/reach = ORBITAL_SENSOR_RANGE
	for(var/area/hull as anything in shuttle_port?.shuttle_areas)
		for(var/obj/machinery/exoscanner/shuttle_part/radar_panel/panel as anything in hull.orbital_radar_panels)
			if(QDELETED(panel) || !isturf(panel.loc) || get_area(panel) != hull || !panel.orbital_radar_enabled || !panel.is_ready())
				continue
			if(panel.sector_enabled && point && !panel.aim.covers(origin, point, ORBITAL_RADAR_HALF_ANGLE))
				continue
			if(!snapshot)
				return ORBITAL_RADAR_RANGE
			reach = ORBITAL_RADAR_RANGE
			if(panel.sector_enabled)
				sectors += list(list(panel.aim.azimuth, panel.aim.elevation))
			else
				snapshot["radarOmni"] = TRUE
	return reach

/// Charted bodies stay available to navigation throughout the system.
/datum/orbital_object/shuttle/proc/can_track(datum/orbital_object/contact, detection_range)
	if(QDELETED(contact) || contact == src || !star_system || contact.star_system != star_system)
		return FALSE
	if(!istype(contact, /datum/orbital_object/shuttle))
		return TRUE
	var/datum/orbital_object/shuttle/other = contact
	if(other.is_docked())
		return FALSE
	var/datum/orbital_vector/origin = docked_at ? docked_at.position : position
	var/distance = origin.DistanceTo(other.position)
	if(distance <= ORBITAL_SENSOR_RANGE)
		return TRUE
	if(distance > ORBITAL_RADAR_RANGE || (!isnull(detection_range) && distance > detection_range))
		return FALSE
	return sensor_range(other.position) == ORBITAL_RADAR_RANGE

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
