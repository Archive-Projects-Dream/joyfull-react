/**
 * Shuttle autopilot: travel, orbit and station keeping modes.
 *
 * The autopilot only commands thrust. SAS or manual rotation owns the nose,
 * except that steering points the nose along the engines.
 */

#define ORBITAL_AUTOPILOT_TRAVEL_DEADBAND 0.2
#define ORBITAL_AUTOPILOT_TRAVEL_POWER_GAIN 70
#define ORBITAL_AUTOPILOT_TRAVEL_POWER_BIAS 30
#define ORBITAL_AUTOPILOT_TRAVEL_MIN_POWER 20
#define ORBITAL_AUTOPILOT_TRAVEL_MAX_POWER 100
#define ORBITAL_AUTOPILOT_ORBIT_DEADBAND 0.3
#define ORBITAL_AUTOPILOT_ORBIT_POWER_GAIN 60
#define ORBITAL_AUTOPILOT_ORBIT_POWER_BIAS 20
#define ORBITAL_AUTOPILOT_ORBIT_MIN_POWER 15
#define ORBITAL_AUTOPILOT_ORBIT_MAX_POWER 100
#define ORBITAL_AUTOPILOT_BRAKE_MARGIN 0.5
#define ORBITAL_AUTOPILOT_GRAVITY_LEAD 3
#define ORBITAL_AUTOPILOT_ORBIT_SPEED_SCALE 3.5
#define ORBITAL_AUTOPILOT_ORBIT_INCLINATION_LIFT 0.3
#define ORBITAL_AUTOPILOT_ORBIT_ALTITUDE_GAIN 0.4
#define ORBITAL_AUTOPILOT_ORBIT_ALTITUDE_LIMIT 8
/// Smallest stand-off distance the orbit mode will circle at. A radius of 0
/// aimed the desired position straight at the target body and the orbital
/// speed blew up as sqrt(mass / 1).
#define ORBITAL_AUTOPILOT_MIN_ORBIT_RADIUS 50

/**
 * Runs the active autopilot mode. Disengages instead of flying on a stale
 * command when the target is gone, but only pauses while the engines are
 * dead: a single unpowered tick used to wipe the whole flight plan.
 */
/datum/orbital_object/shuttle/proc/handle_autopilot()
	var/available_acceleration = get_thrust_acceleration()
	if(available_acceleration <= 0)
		// The engines may only be momentary dead (power blip, heater refill).
		// Cut thrust and hold the course: the autopilot resumes on its own
		// once the engines produce thrust again. The player can still kill
		// thrust from the console to drop the plan entirely.
		cut_engines()
		return

	var/datum/orbital_object/target = null
	if(target_object_id)
		target = SSsupercruise.find_object(target_object_id, star_system)
		if(!target)
			disengage_autopilot()
			cut_engines()
			return

	switch(autopilot_mode)
		if(AUTOPILOT_TRAVEL)
			autopilot_travel(target, available_acceleration)
		if(AUTOPILOT_ORBIT)
			autopilot_orbit(target, available_acceleration)
		if(AUTOPILOT_HOLD)
			autopilot_hold(target)

/// Switches the autopilot off and forgets its target.
/datum/orbital_object/shuttle/proc/disengage_autopilot()
	autopilot_mode = AUTOPILOT_OFF
	target_object_id = null
	has_target_position = FALSE
	has_pending_target = FALSE

/**
 * Points the engines along the velocity error and sets a power that closes it.
 * Returns TRUE while the engines are firing.
 */
/datum/orbital_object/shuttle/proc/steer_toward_velocity(datum/orbital_vector/desired_velocity, available_acceleration, deadband, gain, bias, minimum_power, maximum_power)
	var/datum/orbital_vector/steer = desired_velocity.Subtract(velocity)
	var/steer_magnitude = steer.Length()
	if(steer_magnitude <= deadband)
		cut_engines()
		return FALSE

	var/datum/orbital_vector/direction = steer.GetNormalized()
	var/power = clamp((steer_magnitude / available_acceleration) * gain + bias, minimum_power, maximum_power)
	set_thrust_3d(direction.x, direction.y, direction.z, power)
	sync_attitude_to_engines()
	return TRUE

/// Flies to the target, slowing down so the braking distance fits the gap.
/datum/orbital_object/shuttle/proc/autopilot_travel(datum/orbital_object/target, available_acceleration)
	var/datum/orbital_vector/target_position = target ? target.position : target_pos
	var/datum/orbital_vector/delta = target_position.Subtract(position)
	var/distance = delta.Length()

	if(distance < arrival_threshold)
		autopilot_mode = AUTOPILOT_HOLD
		cut_engines()
		return

	var/current_speed = velocity.Length()
	var/brake_distance = (current_speed * current_speed) / (2 * available_acceleration * ORBITAL_AUTOPILOT_BRAKE_MARGIN)
	var/desired_speed = max_speed
	if(distance < brake_distance + arrival_threshold * 3)
		desired_speed = max(2, (distance / max(brake_distance, 1)) * max_speed * 0.2)

	var/datum/orbital_vector/desired_velocity = delta.GetNormalized().Scale(desired_speed)
	if(target)
		desired_velocity.AddSelf(target.velocity)

	// Lead the central star's pull so the course does not sag into it.
	if(star_system?.central_star)
		var/datum/orbital_vector/star_direction = star_system.central_star.position.Subtract(position)
		var/star_distance = star_direction.Length()
		if(star_distance > 0.1)
			var/star_pull = star_system.central_star.mass / (star_distance * star_distance)
			desired_velocity.AddSelf(star_direction.GetNormalized().Scale(star_pull * ORBITAL_AUTOPILOT_GRAVITY_LEAD))

	steer_toward_velocity(
		desired_velocity,
		available_acceleration,
		ORBITAL_AUTOPILOT_TRAVEL_DEADBAND,
		ORBITAL_AUTOPILOT_TRAVEL_POWER_GAIN,
		ORBITAL_AUTOPILOT_TRAVEL_POWER_BIAS,
		ORBITAL_AUTOPILOT_TRAVEL_MIN_POWER,
		ORBITAL_AUTOPILOT_TRAVEL_MAX_POWER
	)

/// Circles the target at target_orbit_radius.
/datum/orbital_object/shuttle/proc/autopilot_orbit(datum/orbital_object/target, available_acceleration)
	if(!target)
		disengage_autopilot()
		return

	// Clamp the stand-off distance: the console enforces a minimum of 50, but
	// the orbit mode can also be engaged from code with an unset radius.
	var/orbit_radius = max(target_orbit_radius, ORBITAL_AUTOPILOT_MIN_ORBIT_RADIUS)

	var/datum/orbital_vector/to_target = target.position.Subtract(position)
	var/distance = to_target.Length()
	var/datum/orbital_vector/radial = to_target.GetNormalized()
	var/datum/orbital_vector/tangential = new(-radial.y, radial.x, 0)
	if(istype(target, /datum/orbital_object/planet))
		var/datum/orbital_object/planet/planet = target
		tangential.z = sin(TORADIANS(planet.orbit_inclination)) * ORBITAL_AUTOPILOT_ORBIT_INCLINATION_LIFT

	var/orbital_speed = sqrt(target.mass / orbit_radius) * ORBITAL_AUTOPILOT_ORBIT_SPEED_SCALE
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
	sync_attitude_to_engines()
