/**
 * Shuttle autopilot: travel, orbit and station keeping modes.
 *
 * Guidance requests a direction and throttle. RCS must turn the actual hull
 * before the main engine can fire along that direction.
 */

/// Finish low-speed approaches with the existing RCS hold actuators.
#define ORBITAL_TRIM_DISTANCE (2 * ORBITAL_ARRIVAL_POSITION_TOLERANCE)
#define ORBITAL_TRIM_SPEED (6 * ORBITAL_ARRIVAL_VELOCITY_TOLERANCE)
#define ORBITAL_AUTOPILOT_ORBIT_DEADBAND 0.3
#define ORBITAL_AUTOPILOT_ORBIT_POWER_GAIN 60
#define ORBITAL_AUTOPILOT_ORBIT_POWER_BIAS 20
#define ORBITAL_AUTOPILOT_ORBIT_MIN_POWER 15
#define ORBITAL_AUTOPILOT_ORBIT_MAX_POWER 100
#define ORBITAL_AUTOPILOT_ORBIT_ALTITUDE_GAIN 0.4
#define ORBITAL_AUTOPILOT_ORBIT_ALTITUDE_LIMIT 8
/// Smallest stand-off distance the orbit mode will circle at. A radius of 0
/// aimed the desired position straight at the target body and the orbital
/// speed blew up as sqrt(mass / 1).
#define ORBITAL_AUTOPILOT_MIN_ORBIT_RADIUS 50

/datum/orbital_object/shuttle
	/// Current guidance estimates in seconds and ou, also shown at the helm.
	var/travel_turn_seconds
	var/travel_stop_distance

/// Losing the target cancels the course even during an equipment outage.
/datum/orbital_object/shuttle/proc/handle_autopilot()
	var/datum/orbital_object/target
	if(flight_orbit)
		if(QDELETED(flight_orbit.body) || flight_orbit.body.star_system != star_system)
			disengage_autopilot()
			cut_engines()
			return
		if(flight_orbit.radial)
			return
		target = flight_orbit.body
	else if(target_object_id)
		target = SSsupercruise.find_object(target_object_id, star_system)
		if(!target)
			disengage_autopilot()
			cut_engines()
			return

	var/available_acceleration = get_thrust_acceleration()
	if(available_acceleration <= 0)
		autopilot_phase = ORBITAL_PHASE_NO_THRUST
		// The engines may only be momentary dead (power blip, heater refill).
		// Cut thrust and hold the course: the autopilot resumes on its own
		// once the engines produce thrust again. The player can still kill
		// thrust from the console to drop the plan entirely.
		cut_engines()
		return

	switch(autopilot_mode)
		if(AUTOPILOT_TRAVEL)
			autopilot_travel(target, available_acceleration)
		if(AUTOPILOT_ORBIT)
			if(flight_orbit)
				guide_orbit(available_acceleration)
			else
				autopilot_orbit(target, available_acceleration)
		if(AUTOPILOT_HOLD)
			autopilot_phase = ORBITAL_PHASE_HOLD
			autopilot_hold(target)

/// Switches the autopilot off and forgets its target.
/datum/orbital_object/shuttle/proc/disengage_autopilot()
	release_orbit()
	hold_correction = null
	autopilot_mode = AUTOPILOT_OFF
	autopilot_phase = ORBITAL_PHASE_IDLE
	target_object_id = null
	has_target_position = FALSE
	has_pending_target = FALSE

/**
 * Request a burn along the velocity error, limited to the remaining delta-v.
 */
/datum/orbital_object/shuttle/proc/steer_toward_velocity(datum/orbital_vector/desired_velocity, available_acceleration, deadband, gain, bias, minimum_power, maximum_power)
	var/datum/orbital_vector/steer = desired_velocity.Subtract(velocity)
	var/steer_magnitude = steer.Length()
	if(steer_magnitude <= deadband)
		cut_engines()
		return FALSE

	var/datum/orbital_vector/direction = steer.GetNormalized()
	var/power = clamp((steer_magnitude / available_acceleration) * gain + bias, minimum_power, maximum_power)
	var/max_power = 100 * steer_magnitude / (available_acceleration * ORBITAL_GUIDANCE_INTERVAL * 0.1)
	set_thrust_3d(direction.x, direction.y, direction.z, min(power, max_power))
	return TRUE

/// Time for a rest-to-rest flip. Accelerate and brake with the weaker
/// of the two available torques, coasting at the SAS rate limit if needed.
/datum/orbital_object/shuttle/proc/estimate_turn_time(datum/orbital_vector/direction, full_flip = FALSE)
	var/datum/orbital_vector/error = attitude.aim_error(direction)
	var/angle = error.Length()
	var/spin = angular_velocity.Length()
	if(!full_flip && angle <= 1 && spin < 0.1)
		return 0
	var/datum/orbital_vector/axis = angle > 0 ? error.ScaleSelf(1 / angle) : new /datum/orbital_vector(0, 0, 1)
	var/torque = turn_acceleration(axis, TRUE)
	var/rate_limit = rotation_rate * ORBITAL_SAS_TURN_RATE
	if(torque <= 0 || rate_limit <= 0)
		return INFINITY
	// While accelerating, budget a complete reversal after the outbound burn.
	// During the turn, credit spin along the requested axis and damp cross-spin.
	var/along = full_flip ? 0 : angular_velocity.Dot(axis)
	var/cross_spin = sqrt(max(0, spin * spin - along * along))
	var/remaining = (full_flip ? 180 : angle) + along * along / (2 * torque)
	var/peak = min(rate_limit, sqrt(torque * remaining))
	if(peak <= 0)
		return spin / torque
	var/ramp_time = max(0, peak - along) / torque + peak / torque
	var/coast_time = max(0, remaining - peak * peak / torque) / peak
	return ramp_time + coast_time + cross_spin / torque

/// Plan in the target's moving frame. Solve d = v * turn_time + v² / (2a)
/// for the maximum closing speed, including one guidance interval of latency.
/datum/orbital_object/shuttle/proc/autopilot_travel(datum/orbital_object/target, available_acceleration, datum/orbital_vector/destination)
	if(!destination)
		destination = target ? target.position : target_pos
	var/datum/orbital_vector/delta = destination.Subtract(position)
	var/distance = delta.Length()
	var/datum/orbital_vector/target_velocity = target ? target.velocity : new /datum/orbital_vector()
	var/datum/orbital_vector/relative = velocity.Subtract(target_velocity)
	var/speed = relative.Length()
	if(!flight_orbit && distance <= ORBITAL_ARRIVAL_POSITION_TOLERANCE && speed <= ORBITAL_ARRIVAL_VELOCITY_TOLERANCE)
		cut_engines()
		autopilot_mode = AUTOPILOT_HOLD
		autopilot_phase = ORBITAL_PHASE_HOLD
		target_orbit_radius = 0
		autopilot_hold(target)
		return

	// The preceding physics step has already resolved the sphere of influence.
	var/datum/orbital_vector/gravity = ignore_gravity ? new /datum/orbital_vector() : get_gravity_acceleration(primary_body || resolve_primary_body())
	// Limit the closing rate so an RCS correction cannot itself force a flip.
	if(distance <= ORBITAL_TRIM_DISTANCE && speed <= ORBITAL_TRIM_SPEED && get_rcs_module_count())
		cut_engines()
		autopilot_phase = ORBITAL_PHASE_APPROACH
		var/datum/orbital_vector/trim_velocity = delta.Scale(min(0.5, ORBITAL_TRIM_SPEED / max(distance, 0.01)))
		hold_correction = trim_velocity.Subtract(relative).ScaleSelf(2)
		hold_correction.AddSelf(gravity.Scale(-1))
		return

	hold_correction = null
	var/datum/orbital_vector/course = distance > 0 ? delta.ScaleSelf(1 / distance) : relative.GetNormalized()
	var/closing = relative.Dot(course)
	var/datum/orbital_vector/retro = speed > 0 ? relative.Scale(-1 / speed) : course.Scale(-1)
	var/interval = ORBITAL_GUIDANCE_INTERVAL * 0.1
	// Once committed, keep turning even as the remaining flip time shrinks.
	var/braking = closing > 0 && (autopilot_phase == ORBITAL_PHASE_TURN || autopilot_phase == ORBITAL_PHASE_BRAKE)
	travel_turn_seconds = estimate_turn_time(retro, !braking)
	if(travel_turn_seconds >= INFINITY)
		cut_engines()
		autopilot_phase = ORBITAL_PHASE_NO_RCS
		return

	var/inward_gravity = max(0, gravity.Dot(course))
	var/deceleration = (available_acceleration - inward_gravity) / ORBITAL_BRAKE_SAFETY
	var/delay = travel_turn_seconds + interval
	var/gravity_drift = inward_gravity * delay * delay / 2
	var/closing_after_turn = max(0, closing) + inward_gravity * delay
	travel_stop_distance = INFINITY
	if(deceleration > 0)
		travel_stop_distance = max(0, closing) * delay + gravity_drift + closing_after_turn ** 2 / (2 * deceleration)
	if(braking || (closing > 0 && distance <= travel_stop_distance))
		autopilot_reverse(course, relative, gravity, closing, distance, available_acceleration, interval)
		return

	// Include gravity picked up while the engines are off. The speed sphere
	// is in world coordinates, so a moving target changes the available headroom.
	var/budget = max(0, deceleration)
	var/offset = budget * delay
	var/safe_speed = sqrt(offset * offset + 2 * budget * (distance + gravity_drift)) - offset - inward_gravity * delay
	var/limit = min(max(0, safe_speed), available_delta_v(target_velocity, course, max_speed))
	var/datum/orbital_vector/change = course.Scale(limit).Subtract(relative)
	change.AddSelf(gravity.Scale(-interval))
	var/impulse = change.Length()
	if(impulse < 0.01 || (closing >= limit && change.Dot(course) < 0 && limit > 0))
		autopilot_phase = ORBITAL_PHASE_CRUISE
		steering_target = course
		thrust_power = 0
		return
	steering_target = change.ScaleSelf(1 / impulse)
	// The nearest point on a ring can move by more than one degree between
	// guidance samples. Arm that burn now and check the actual nose after
	// the attitude step, otherwise we can chase the tangent forever.
	thrust_power = min(100, 100 * impulse / (available_acceleration * interval))
	if(attitude.forward.Dot(steering_target) < cos(1))
		autopilot_phase = ORBITAL_PHASE_ALIGN
		if(!flight_orbit)
			thrust_power = 0
		return
	autopilot_phase = ORBITAL_PHASE_ACCELERATE

/// Acceleration to stop at the target at constant radial deceleration,
/// plus lateral correction over the remaining time and local gravity trim.
/datum/orbital_object/shuttle/proc/autopilot_reverse(datum/orbital_vector/course, datum/orbital_vector/relative, datum/orbital_vector/gravity, closing, distance, available_acceleration, interval)
	var/time_left = max(interval, 2 * distance / closing)
	var/datum/orbital_vector/sideways = relative.Subtract(course.Scale(closing))
	var/datum/orbital_vector/burn = course.Scale(-closing / time_left)
	burn.AddSelf(sideways.ScaleSelf(-4 / time_left))
	burn.AddSelf(gravity.ScaleSelf(-1))
	var/required = burn.Length()
	if(required < 0.0001 || burn.Dot(relative) >= 0)
		steering_target = relative.GetNormalized().ScaleSelf(-1)
		thrust_power = 0
		autopilot_phase = ORBITAL_PHASE_TURN
		return
	steering_target = burn.ScaleSelf(1 / required)
	var/aligned = attitude.forward.Dot(steering_target) >= cos(1)
	autopilot_phase = aligned ? ORBITAL_PHASE_BRAKE : ORBITAL_PHASE_TURN
	if(!flight_orbit && !aligned)
		thrust_power = 0
		return
	var/max_impulse = max(0, -relative.Dot(attitude.forward))
	thrust_power = min(100, 100 * min(required, max_impulse / interval) / available_acceleration)

/// Retain powered circling for other contacts. Only celestial bodies support capture.
/datum/orbital_object/shuttle/proc/autopilot_orbit(datum/orbital_object/target, available_acceleration)
	if(!target)
		disengage_autopilot()
		return
	if(istype(target, /datum/orbital_object/planet) || istype(target, /datum/orbital_object/star))
		if(begin_orbit(target, target_orbit_radius))
			guide_orbit(available_acceleration)
		return

	// Clamp the stand-off distance: the console enforces a minimum of 50, but
	// the orbit mode can also be engaged from code with an unset radius.
	var/orbit_radius = max(target_orbit_radius, ORBITAL_AUTOPILOT_MIN_ORBIT_RADIUS)
	autopilot_phase = ORBITAL_PHASE_HOLD

	var/datum/orbital_vector/to_target = target.position.Subtract(position)
	var/distance = to_target.Length()
	var/datum/orbital_vector/radial = to_target.GetNormalized()
	var/datum/orbital_vector/tangential = new(-radial.y, radial.x, 0)

	// True circular speed: sqrt(mu / r). The floor keeps a stand-off around a
	// light body legible on the map instead of a crawl, and the ceiling stops
	// a close pass around a star asking for more than the ship can hold.
	var/orbital_speed = clamp(
		orbital_circular_speed(target, orbit_radius),
		ORBITAL_MIN_ORBIT_SPEED,
		max_speed * ORBITAL_MAX_ORBIT_SPEED_FRACTION
	)
	var/altitude_error = distance - orbit_radius
	var/datum/orbital_vector/desired_velocity = target.velocity.Copy()
	desired_velocity.AddSelf(tangential.Scale(orbital_speed))
	desired_velocity.AddSelf(radial.Scale(-clamp(
		altitude_error * ORBITAL_AUTOPILOT_ORBIT_ALTITUDE_GAIN,
		-ORBITAL_AUTOPILOT_ORBIT_ALTITUDE_LIMIT,
		ORBITAL_AUTOPILOT_ORBIT_ALTITUDE_LIMIT
	)))

	if(!steer_toward_velocity(
		desired_velocity,
		available_acceleration,
		ORBITAL_AUTOPILOT_ORBIT_DEADBAND,
		ORBITAL_AUTOPILOT_ORBIT_POWER_GAIN,
		ORBITAL_AUTOPILOT_ORBIT_POWER_BIAS,
		ORBITAL_AUTOPILOT_ORBIT_MIN_POWER,
		ORBITAL_AUTOPILOT_ORBIT_MAX_POWER
	))
		sas_mode = SAS_PROGRADE

/// Holds position at target_orbit_radius from the target.
/datum/orbital_object/shuttle/proc/autopilot_hold(datum/orbital_object/target)
	var/datum/orbital_vector/target_position = target ? target.position : target_pos
	var/datum/orbital_vector/delta = target_position.Subtract(position)
	var/datum/orbital_vector/desired_position = target ? target_position.Subtract(delta.GetNormalized().Scale(target_orbit_radius)) : target_position.Copy()
	var/datum/orbital_vector/position_error = desired_position.Subtract(position)
	var/error_magnitude = position_error.Length()

	var/datum/orbital_vector/target_velocity = target ? target.velocity.Copy() : new()
	var/datum/orbital_vector/relative_velocity = velocity.Subtract(target_velocity)
	var/relative_speed = relative_velocity.Length()

	// A full reversal for every small correction cannot hold against gravity.
	// Request an ordinary, authority-limited RCS burn near the destination.
	if(error_magnitude <= ORBITAL_ARRIVAL_POSITION_TOLERANCE && get_rcs_module_count())
		cut_engines()
		hold_correction = position_error.ScaleSelf(ORBITAL_GUIDANCE_POSITION_GAIN)
		hold_correction.AddSelf(relative_velocity.ScaleSelf(-ORBITAL_GUIDANCE_VELOCITY_GAIN))
		hold_correction.AddSelf(get_total_acceleration().ScaleSelf(-1))
		return
	hold_correction = null

	// Two phases: kill relative velocity first, then drift to the hold point.
	if(relative_speed > 1.5)
		var/datum/orbital_vector/direction = relative_velocity.GetNormalized()
		set_thrust_3d(-direction.x, -direction.y, -direction.z, 40)
	else if(error_magnitude > 2)
		var/datum/orbital_vector/direction = position_error.GetNormalized()
		set_thrust_3d(direction.x, direction.y, direction.z, 25)
	else
		cut_engines()
		return
