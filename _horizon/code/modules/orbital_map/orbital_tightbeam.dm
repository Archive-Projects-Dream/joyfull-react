/// Inertial pointing shared by steerable instruments. 0° is +X, 90° is +Y.
/// No target ref is retained. Slewing a mount never tracks an unseen ship.
/datum/orbital_aim
	var/azimuth = 0
	var/elevation = 0
	var/revision = 0
	var/datum/orbital_vector/axis = new(1, 0, 0)

/datum/orbital_aim/proc/point(az, el, expected_revision)
	if(!isnum(expected_revision) || revision != expected_revision || !isnum(az) || !isnum(el))
		return FALSE
	if(!ISINRANGE(az, 0, 360) || !ISINRANGE(el, -90, 90))
		return FALSE
	azimuth = MODULUS(round(az, 0.1), 360)
	elevation = round(el, 0.1)
	axis.Set(cos(azimuth) * cos(elevation), sin(azimuth) * cos(elevation), sin(elevation))
	revision++
	return TRUE

/datum/orbital_aim/proc/covers(datum/orbital_vector/origin, datum/orbital_vector/target, half_angle)
	var/datum/orbital_vector/offset = target.Subtract(origin)
	var/distance = offset.Length()
	return distance > 0 && axis.Dot(offset) >= distance * cos(half_angle)

/datum/orbital_object/shuttle
	/// Bounded shipboard log, visible at the signals console and receiver only.
	var/list/tightbeam_log
	COOLDOWN_DECLARE(tightbeam_delay)

/datum/orbital_object/shuttle/proc/record_tightbeam(message, azimuth, elevation, outgoing)
	LAZYINITLIST(tightbeam_log)
	if(length(tightbeam_log) >= 6)
		tightbeam_log.Cut(1, 2)
	tightbeam_log += list(list(
		"text" = message,
		"azimuth" = azimuth,
		"elevation" = elevation,
		"outgoing" = outgoing,
	))
	if(!outgoing)
		var/datum/ship_radio_network/network = radio_network()
		network.store_archive("beam", "RX", message, null, null, null, null, "AZ [azimuth] EL [elevation]")

/// No recipient selection or delivery confirmation. A blind transmission
/// must not tell the sender which ships are present beyond sensor range.
/datum/orbital_object/shuttle/proc/send_tightbeam(obj/machinery/orbital_signal/tightbeam/dish, list/params, mob/living/operator)
	if(signal_silence || !star_system || is_docked() || !COOLDOWN_FINISHED(src, tightbeam_delay))
		return FALSE
	var/datum/ship_radio_network/network = radio_network()
	if(!network.archive_ready())
		return FALSE
	if(QDELETED(dish) || !dish.is_ready() || !dish.gimbal_enabled || !isnum(params["revision"]) || params["revision"] != dish.aim.revision)
		return FALSE
	var/message = params["message"]
	if(!istext(message) || length_char(message) > ORBITAL_TIGHTBEAM_TEXT_LIMIT)
		return FALSE
	message = trim(message)
	if(!length(message) || findtext(message, "\n") || findtext(message, ascii2text(13)))
		return FALSE
	// Re-sample the direction at send time. Never resolve a prediction or
	// anonymous bearing into a live ship.
	var/datum/orbital_vector/offset
	var/track_id = params["trackId"]
	if(!isnull(track_id))
		if(!istext(track_id))
			return FALSE
		var/datum/orbital_object/shuttle/target = SSsupercruise.find_object(track_id, star_system)
		if(!istype(target) || QDELETED(target) || target == src || target.star_system != star_system || target.is_docked())
			return FALSE
		if(!can_track(target) && !target.received_beacon_channel(position, orbital_signal_status()["receivers"]))
			return FALSE
		offset = target.position.Subtract(position)
		var/distance = offset.Length()
		if(!distance || distance > ORBITAL_TIGHTBEAM_RANGE)
			return FALSE
	if(operator)
		if(!operator.client || (operator.client.prefs.muted & MUTE_IC) || is_ic_filtered(message) || operator.client.handle_spam_prevention(message, MUTE_IC))
			return FALSE
	if(offset)
		var/flat = sqrt(offset.x * offset.x + offset.y * offset.y)
		var/az = flat ? MODULUS(360 + ATAN2(offset.x, offset.y), 360) : 0
		if(!dish.aim.point(az, ATAN2(flat, offset.z), params["revision"]))
			return FALSE
	if(!network.store_archive("beam", "TX", message, null, null, null, null, "AZ [dish.aim.azimuth] EL [dish.aim.elevation]"))
		return FALSE
	if(operator)
		operator.log_talk(html_encode(message), LOG_SAY, tag = "Tightbeam from [name]")

	COOLDOWN_START(src, tightbeam_delay, 2 SECONDS)
	record_tightbeam(message, dish.aim.azimuth, dish.aim.elevation, TRUE)
	for(var/datum/orbital_object/shuttle/receiver in star_system.orbital_objects)
		if(receiver == src || QDELETED(receiver) || receiver.is_docked() || receiver.star_system != star_system)
			continue
		if(position.DistanceTo(receiver.position) > ORBITAL_TIGHTBEAM_RANGE || !dish.aim.covers(position, receiver.position, ORBITAL_TIGHTBEAM_HALF_ANGLE))
			continue
		if(!receiver.orbital_signal_status()["tightbeam"])
			continue
		// The recipient can point back along the arrival direction. No range,
		// live coordinates, flight data or target ID is sent with the text.
		var/datum/orbital_vector/back = position.Subtract(receiver.position)
		var/horizontal = sqrt(back.x * back.x + back.y * back.y)
		var/azimuth = horizontal ? MODULUS(round(360 + ATAN2(back.x, back.y), 0.1), 360) : 0
		receiver.record_tightbeam(message, azimuth, round(ATAN2(horizontal, back.z), 0.1), FALSE)
	return TRUE
