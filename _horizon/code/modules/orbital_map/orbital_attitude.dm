/**
 * Unit quaternion from hull to world. The right-handed local basis is
 * +X forward, +Y port, +Z up. Positive pitch input rotates about -Y.
 * BYOND trigonometric functions take degrees.
 */
/datum/orbital_attitude
	var/w = 1
	var/x = 0
	var/y = 0
	var/z = 0
	var/datum/orbital_vector/forward = new(1, 0, 0)
	var/datum/orbital_vector/port = new(0, 1, 0)
	var/datum/orbital_vector/up = new(0, 0, 1)

/datum/orbital_attitude/proc/set_rotation(qw, qx, qy, qz)
	var/inverse_length = 1 / sqrt(qw * qw + qx * qx + qy * qy + qz * qz)
	w = qw * inverse_length
	x = qx * inverse_length
	y = qy * inverse_length
	z = qz * inverse_length
	forward.Set(1 - 2 * (y*y + z*z), 2 * (x*y + w*z), 2 * (x*z - w*y))
	port.Set(2 * (x*y - w*z), 1 - 2 * (x*x + z*z), 2 * (y*z + w*x))
	up.Set(2 * (x*z + w*y), 2 * (y*z - w*x), 1 - 2 * (x*x + y*y))

/// Right multiply by the exponential of the local angular displacement.
/// With isotropic inertia a constant body rate also preserves the world spin axis.
/datum/orbital_attitude/proc/integrate(datum/orbital_vector/rate, dt)
	var/speed = rate.Length()
	if(!speed || dt <= 0)
		return FALSE
	var/half_angle = speed * dt * 0.5
	var/c = cos(half_angle)
	var/s = sin(half_angle) / speed
	var/dx = rate.x * s
	var/dy = rate.y * s
	var/dz = rate.z * s
	set_rotation(
		w*c - x*dx - y*dy - z*dz,
		x*c + w*dx + y*dz - z*dy,
		y*c + w*dy + z*dx - x*dz,
		z*c + w*dz + x*dy - y*dx,
	)
	return TRUE

/// Shortest local rotation to a unit direction. Directly astern, turn about up.
/datum/orbital_attitude/proc/aim_error(datum/orbital_vector/direction)
	var/along = forward.Dot(direction)
	var/pitch = -up.Dot(direction)
	var/yaw = port.Dot(direction)
	var/across = sqrt(pitch * pitch + yaw * yaw)
	if(across < 0.000001)
		return new /datum/orbital_vector(0, 0, along < 0 ? 180 : 0)
	var/angle = arcsin(min(across, 1))
	if(along < 0)
		angle = 180 - angle
	return new /datum/orbital_vector(0, pitch * angle / across, yaw * angle / across)

/// SAS HOLD also locks roll. Use conjugate(current) * goal on the shorter arc.
/datum/orbital_attitude/proc/hold_error(datum/orbital_attitude/goal)
	var/dot = w*goal.w + x*goal.x + y*goal.y + z*goal.z
	var/datum/orbital_vector/axis = new(
		w*goal.x - x*goal.w - y*goal.z + z*goal.y,
		w*goal.y - y*goal.w - z*goal.x + x*goal.z,
		w*goal.z - z*goal.w - x*goal.y + y*goal.x,
	)
	var/magnitude = axis.Length()
	if(magnitude < 0.000001)
		return axis.Set()
	return axis.ScaleSelf((dot < 0 ? -2 : 2) * arcsin(min(magnitude, 1)) / magnitude)

/datum/orbital_object/shuttle
	var/datum/orbital_attitude/attitude = new
	/// Body rates in degrees/s, independent of the linear velocity and command state.
	var/datum/orbital_vector/angular_velocity = new()
	var/datum/orbital_attitude/held_attitude
	var/datum/orbital_vector/steering_target
	var/heading_roll = 0
	var/rotating_roll_left = FALSE
	var/rotating_roll_right = FALSE
	/// Degrees/s² before the installed pod multiplier.
	var/angular_acceleration = 30

/// Euler angles are display values only. Preserve the last yaw at the poles.
/datum/orbital_object/shuttle/proc/update_heading()
	var/datum/orbital_vector/nose = attitude.forward
	var/horizontal = sqrt(nose.x*nose.x + nose.y*nose.y)
	heading_pitch = ATAN2(horizontal, nose.z)
	if(horizontal > 0.00001)
		heading = MODULUS(ATAN2(nose.x, nose.y), 360)
		heading_roll = ATAN2(attitude.up.z, attitude.port.z)
	else
		var/port_projection = attitude.port.y * cos(heading) - attitude.port.x * sin(heading)
		var/up_projection = attitude.up.y * cos(heading) - attitude.up.x * sin(heading)
		heading_roll = ATAN2(port_projection, -up_projection)
	thrust_angle = heading
	thrust_pitch = heading_pitch

/datum/orbital_object/shuttle/proc/set_sas_mode(mode)
	if(!(mode in list(SAS_OFF, SAS_ASSISTED, SAS_PROGRADE, SAS_RETROGRADE, SAS_TARGET, SAS_HOLD)))
		return FALSE
	sas_mode = mode
	held_attitude = null
	if(sas_mode == SAS_HOLD)
		held_attitude = new
		held_attitude.set_rotation(attitude.w, attitude.x, attitude.y, attitude.z)
	// Keep held keys across Manual / Assisted changes. A direction lock
	// takes over all three axes and must not leave latent pilot commands.
	if(!pilot_controls_attitude())
		stop_all_rotation()
	if((autopilot_mode == AUTOPILOT_OFF || flight_orbit?.radial) && !braking_active)
		steering_target = null
	return TRUE

/datum/orbital_object/shuttle/proc/pilot_controls_attitude()
	return (autopilot_mode == AUTOPILOT_OFF || flight_orbit?.radial) && !braking_active && (sas_mode == SAS_OFF || sas_mode == SAS_ASSISTED)

/datum/orbital_object/shuttle/proc/assisted_error()
	if(steering_target)
		return attitude.aim_error(steering_target)
	switch(sas_mode)
		if(SAS_HOLD)
			if(held_attitude)
				return attitude.hold_error(held_attitude)
		if(SAS_PROGRADE, SAS_RETROGRADE)
			if(velocity.Length() > ORBITAL_ARRIVAL_VELOCITY_TOLERANCE)
				var/datum/orbital_vector/direction = velocity.GetNormalized()
				if(sas_mode == SAS_RETROGRADE)
					direction.ScaleSelf(-1)
				return attitude.aim_error(direction)
		if(SAS_TARGET)
			if(target_object_id)
				var/datum/orbital_object/target = SSsupercruise.find_object(target_object_id, star_system)
				if(target)
					return attitude.aim_error(target.position.Subtract(position).GetNormalized())
	return new /datum/orbital_vector()

/// All controllers request a body-rate change. Only fire_rcs can deliver it.
/datum/orbital_object/shuttle/proc/request_turn(dt, rcs_scale, list/ready)
	if(dt <= 0 || rcs_scale <= 0)
		return
	var/authority = angular_acceleration * rcs_scale
	var/max_change = authority * dt
	var/datum/orbital_vector/desired
	if(steering_target || !pilot_controls_attitude())
		desired = assisted_error()
		var/angle = desired.Length()
		if(angle > 0)
			// Leave enough angle to shed the requested rate over discrete steps.
			var/counter = authority
			if(autopilot_mode == AUTOPILOT_TRAVEL || flight_orbit || braking_active)
				counter = turn_acceleration(desired.Scale(-1 / angle), FALSE, ready)
			var/half_step = counter * dt * 0.5
			var/brake_rate = sqrt(2 * counter * angle + half_step * half_step) - half_step
			var/rate = min(rotation_rate * ORBITAL_SAS_TURN_RATE, angle / dt, brake_rate)
			desired.ScaleSelf(rate / angle)
	else
		if(!is_rotating() && (sas_mode == SAS_OFF || !angular_velocity.Length()))
			return
		desired = new(
			rotating_roll_right - rotating_roll_left,
			rotating_pitch_down - rotating_pitch_up,
			rotating_left - rotating_right,
		)
		var/strength = desired.Length()
		if(strength)
			desired.ScaleSelf(1 / strength)
		if(sas_mode == SAS_OFF)
			// Manual adds acceleration only along the requested axis.
			if(!strength)
				return
			var/increment = min(max_change, available_delta_v(angular_velocity, desired, rotation_rate))
			if(increment > 0)
				return desired.ScaleSelf(increment)
			return
		// Assisted targets a rate, not a remembered attitude. A released
		// axis brakes even while the pilot keeps turning on another axis.
		desired.ScaleSelf(rotation_rate)

	var/datum/orbital_vector/change = desired.Subtract(angular_velocity)
	var/difference = change.Length()
	if(difference > max_change)
		change.ScaleSelf(max_change / difference)
	if(difference > 0.00001)
		return change
