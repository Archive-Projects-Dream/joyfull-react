/**
 * Shuttle flight model: engine thrust, attitude control and RCS.
 */

/// SAS turns this many times faster than manual rotation.
#define ORBITAL_SAS_TURN_RATE 3
/// RCS translation acceleration as a fraction of the main engine acceleration.
#define ORBITAL_RCS_ACCEL_SCALE 0.35
/// RCS station keeping acceleration as a fraction of the main engine acceleration.
#define ORBITAL_RCS_HOLD_ACCEL_SCALE 0.4
/// How much RCS authority one anchored hull RCS pod adds, as a multiplier.
#define ORBITAL_RCS_MODULE_BONUS 0.25
/// Cap on the RCS authority multiplier from hull RCS pods.
#define ORBITAL_RCS_MODULE_MAX 2

/**
 * Returns the turf count of the ship, which is its mass for the engines.
 * Falls back to counting the shuttle areas when the shuttle port has no count.
 */
/datum/orbital_object/shuttle/proc/get_ship_turf_count()
	if(!shuttle_port)
		return 0
	if(shuttle_port.turf_count)
		return shuttle_port.turf_count
	if(world.time < turf_count_cache_expires)
		return turf_count_cache
	turf_count_cache = 0
	for(var/area/shuttle_area as anything in shuttle_port.shuttle_areas)
		turf_count_cache += length(shuttle_area.get_turfs_from_all_zlevels())
	turf_count_cache_expires = world.time + 30 SECONDS
	return turf_count_cache

/**
 * Counts the RCS pods bolted to the wall turfs of this shuttle, cached for half
 * a minute. The pods are shipyard wall modules anchored to hull walls, see the
 * wall_modules.dm in the shipyard module.
 */
/datum/orbital_object/shuttle/proc/get_rcs_module_count()
	if(!shuttle_port)
		return 0
	if(world.time < rcs_module_cache_expires)
		return rcs_module_cache
	rcs_module_cache = 0
	for(var/area/shuttle_area as anything in shuttle_port.shuttle_areas)
		for(var/turf/shuttle_turf as anything in shuttle_area.get_turfs_from_all_zlevels())
			for(var/obj/structure/hull_module/rcs/module in shuttle_turf)
				if(module.anchored)
					rcs_module_cache++
	rcs_module_cache_expires = world.time + 30 SECONDS
	return rcs_module_cache

/**
 * Returns the RCS authority multiplier from the hull RCS pods: each anchored
 * pod adds ORBITAL_RCS_MODULE_BONUS, capped at ORBITAL_RCS_MODULE_MAX.
 */
/datum/orbital_object/shuttle/proc/get_rcs_module_scale()
	return min(1 + get_rcs_module_count() * ORBITAL_RCS_MODULE_BONUS, ORBITAL_RCS_MODULE_MAX)

/**
 * Returns the thrust of the shuttle engines as list(full thrust, produced thrust).
 * Ship engines burn their fuel or power for burn_seconds at power_percent; pass 0
 * to only read the values. Only welded engines count. Ship engines also need to be
 * enabled and to have power or a heater. Other engines give their whole thrust.
 */
/datum/orbital_object/shuttle/proc/get_engine_thrust(power_percent = 100, burn_seconds = 0)
	var/full_thrust = 0
	var/produced_thrust = 0
	for(var/obj/machinery/power/shuttle_engine/engine as anything in shuttle_port?.engine_list)
		if(QDELETED(engine) || !engine.is_welded())
			continue
		if(!istype(engine, /obj/machinery/power/shuttle_engine/ship))
			full_thrust += engine.engine_power
			produced_thrust += engine.engine_power * power_percent / 100
			continue
		var/obj/machinery/power/shuttle_engine/ship/ship_engine = engine
		ship_engine.update_engine()
		if(!ship_engine.enabled || !ship_engine.thruster_active)
			continue
		full_thrust += ship_engine.engine_power
		if(burn_seconds > 0)
			produced_thrust += ship_engine.burn_engine(power_percent * burn_seconds) / burn_seconds
		else
			produced_thrust += ship_engine.engine_power * power_percent / 100
	return list(full_thrust, produced_thrust)

/**
 * Returns the acceleration the engines give the ship at power_percent, 0 without
 * working engines. Uses the same thrust to turf count ratio as custom shuttles,
 * so a bigger ship needs more engines. Burns fuel for burn_seconds; pass 0 to read.
 */
/datum/orbital_object/shuttle/proc/get_thrust_acceleration(power_percent = 100, burn_seconds = 0)
	var/list/engine_thrust = get_engine_thrust(power_percent, burn_seconds)
	var/full_thrust = engine_thrust[1]
	if(full_thrust <= 0)
		return 0
	var/thrust_ratio = full_thrust * CUSTOM_ENGINE_POWER_MULTIPLIER / (get_ship_turf_count() + CUSTOM_ENGINE_POWER_TURF_COUNT_OFFSET)
	return acceleration * (1 - NUM_E ** -thrust_ratio) * (engine_thrust[2] / full_thrust)

/**
 * Applies the main engine command for this tick. The engines burn fuel here, so
 * this must run at most once per tick.
 */
/datum/orbital_object/shuttle/proc/apply_main_thrust(seconds_per_tick)
	if(thrust_power <= 0)
		return
	var/direction = thrust.Length()
	if(direction <= 0.001)
		return
	var/effective_acceleration = get_thrust_acceleration(thrust_power, seconds_per_tick)
	if(effective_acceleration <= 0)
		return
	var/datum/orbital_vector/normalized_thrust = thrust.GetNormalized()
	velocity.AddSelf(normalized_thrust.ScaleSelf(effective_acceleration * seconds_per_tick))

/**
 * Acceleration available for braking, ou/s^2. Reads the engines without
 * burning fuel, so it is safe to call from guidance and from the UI.
 */
/datum/orbital_object/shuttle/proc/get_braking_acceleration()
	return get_thrust_acceleration(100, 0)

/**
 * Distance needed to come to a stop from speed, ou, including the safety
 * factor. Returns INFINITY with dead engines: a ship that cannot brake has no
 * braking distance, and callers must treat that as "do not accelerate".
 */
/datum/orbital_object/shuttle/proc/get_stopping_distance(speed)
	var/braking = get_braking_acceleration()
	if(braking <= 0)
		return INFINITY
	return ((speed * speed) / (2 * braking)) * ORBITAL_BRAKE_SAFETY

/// TRUE when the gap left is no larger than what braking needs.
/datum/orbital_object/shuttle/proc/should_begin_braking(distance, relative_speed)
	return distance <= get_stopping_distance(relative_speed)

/**
 * Kills velocity relative to a reference body, or absolutely when there is
 * none. This is the "full stop" the player expects from a Homeworld style
 * order, and it is the only place that is allowed to fight gravity for free:
 * it still costs engine fuel through apply_main_thrust().
 */
/datum/orbital_object/shuttle/proc/command_full_stop(datum/orbital_object/reference = null)
	autopilot_mode = AUTOPILOT_OFF
	autopilot_phase = ORBITAL_PHASE_BRAKE
	var/datum/orbital_vector/reference_velocity = reference ? reference.velocity.Copy() : new /datum/orbital_vector()
	var/datum/orbital_vector/relative = velocity.Subtract(reference_velocity)
	var/speed = relative.Length()
	if(speed < ORBITAL_ARRIVAL_VELOCITY_TOLERANCE)
		cut_engines()
		autopilot_phase = ORBITAL_PHASE_IDLE
		return TRUE
	var/datum/orbital_vector/direction = relative.GetNormalized()
	set_thrust_3d(-direction.x, -direction.y, -direction.z, 100)
	sync_attitude_to_engines()
	sas_mode = SAS_RETROGRADE
	return TRUE

/// Matches velocity with an object without closing the distance to it.
/datum/orbital_object/shuttle/proc/command_match_velocity(datum/orbital_object/target)
	if(!target)
		return FALSE
	target_object_id = target.unique_id
	rcs_mode = RCS_HOLD_POS
	return command_full_stop(target)

/// Clamps the velocity to max_speed.
/datum/orbital_object/shuttle/proc/clamp_speed()
	var/current_speed = velocity.Length()
	if(current_speed > max_speed && current_speed > 0)
		velocity.ScaleSelf(max_speed / current_speed)

/// Returns TRUE while any manual rotation input is held.
/datum/orbital_object/shuttle/proc/is_rotating()
	return rotating_left || rotating_right || rotating_pitch_up || rotating_pitch_down

/// Points the engine command along yaw and pitch without turning the nose.
/datum/orbital_object/shuttle/proc/point_engines_at(yaw, pitch)
	var/horizontal = cos(pitch)
	thrust.Set(cos(yaw) * horizontal, sin(yaw) * horizontal, sin(pitch))
	thrust_angle = yaw
	thrust_pitch = pitch

/// Returns a unit vector pointing along yaw and pitch.
/datum/orbital_object/shuttle/proc/attitude_vector(yaw, pitch)
	var/horizontal = cos(pitch)
	return new /datum/orbital_vector(cos(yaw) * horizontal, sin(yaw) * horizontal, sin(pitch))

/// Returns list(yaw, pitch) of a direction vector.
/datum/orbital_object/shuttle/proc/attitude_from_direction(datum/orbital_vector/direction)
	var/yaw = ATAN2(direction.y, direction.x)
	if(yaw < 0)
		yaw += 360
	var/horizontal = sqrt(direction.x * direction.x + direction.y * direction.y)
	return list(yaw, ATAN2(direction.z, horizontal))

/// Turns the nose toward yaw and pitch, limited to max_turn degrees.
/datum/orbital_object/shuttle/proc/turn_toward(target_yaw, target_pitch, max_turn)
	var/yaw_diff = MODULUS(target_yaw - heading, 360)
	if(yaw_diff > 180)
		yaw_diff -= 360
	var/pitch_diff = target_pitch - heading_pitch
	if(abs(yaw_diff) > 0.1)
		heading = MODULUS(heading + clamp(yaw_diff, -max_turn, max_turn), 360)
	if(abs(pitch_diff) > 0.1)
		heading_pitch = clamp(heading_pitch + clamp(pitch_diff, -max_turn, max_turn), -90, 90)

/**
 * Recomputes the engine angles from the thrust vector and, when nothing else
 * owns the attitude, turns the nose with it.
 */
/datum/orbital_object/shuttle/proc/sync_engine_attitude()
	thrust_angle = ATAN2(thrust.y, thrust.x)
	if(thrust_angle < 0)
		thrust_angle += 360
	var/horizontal = sqrt(thrust.x * thrust.x + thrust.y * thrust.y)
	if(horizontal < 0.001)
		thrust_pitch = thrust.z > 0 ? 90 : -90
	else
		thrust_pitch = ATAN2(thrust.z, horizontal)
	if(sas_mode == SAS_OFF && autopilot_mode == AUTOPILOT_OFF && !is_rotating())
		heading = thrust_angle
		heading_pitch = thrust_pitch

/// Points the nose along the engine command, for autopilot steering.
/datum/orbital_object/shuttle/proc/sync_attitude_to_engines()
	heading = thrust_angle
	heading_pitch = thrust_pitch

/datum/orbital_object/shuttle/proc/handle_manual_rotation(seconds_per_tick)
	var/is_rotating = FALSE
	if(rotating_left)
		thrust_angle = MODULUS(thrust_angle + rotation_rate * seconds_per_tick, 360)
		is_rotating = TRUE
	if(rotating_right)
		thrust_angle = MODULUS(thrust_angle - rotation_rate * seconds_per_tick, 360)
		is_rotating = TRUE
	if(rotating_pitch_up)
		thrust_pitch += rotation_rate * seconds_per_tick
		is_rotating = TRUE
	if(rotating_pitch_down)
		thrust_pitch -= rotation_rate * seconds_per_tick
		is_rotating = TRUE

	if(thrust_pitch > 90)
		thrust_pitch = 180 - thrust_pitch
		thrust_angle = MODULUS(thrust_angle + 180, 360)
	else if(thrust_pitch < -90)
		thrust_pitch = -180 - thrust_pitch
		thrust_angle = MODULUS(thrust_angle + 180, 360)

	if(is_rotating)
		point_engines_at(thrust_angle, thrust_pitch)
		heading = thrust_angle
		heading_pitch = thrust_pitch

/**
 * Switches the SAS mode. SAS_HOLD captures the current nose attitude here,
 * so update_sas() has something to steer back to.
 */
/datum/orbital_object/shuttle/proc/set_sas_mode(mode)
	sas_mode = clamp(mode, SAS_OFF, SAS_HOLD)
	if(sas_mode == SAS_HOLD)
		sas_hold_heading = heading
		sas_hold_pitch = heading_pitch

/datum/orbital_object/shuttle/proc/update_sas(seconds_per_tick)
	if(sas_mode == SAS_HOLD)
		// Hold the attitude the mode was engaged at. This branch used to be a
		// bare return, so "hold" was indistinguishable from SAS_OFF apart from
		// locking manual rotation out.
		turn_toward(sas_hold_heading, sas_hold_pitch, rotation_rate * seconds_per_tick * ORBITAL_SAS_TURN_RATE)
		point_engines_at(heading, heading_pitch)
		return

	var/list/target_attitude = get_sas_target_attitude()
	turn_toward(target_attitude[1], target_attitude[2], rotation_rate * seconds_per_tick * ORBITAL_SAS_TURN_RATE)
	point_engines_at(heading, heading_pitch)

/// Returns list(yaw, pitch) that the SAS mode is trying to hold.
/datum/orbital_object/shuttle/proc/get_sas_target_attitude()
	switch(sas_mode)
		if(SAS_PROGRADE)
			if(velocity.Length() > 0.5)
				return attitude_from_direction(velocity)
		if(SAS_RETROGRADE)
			if(velocity.Length() > 0.5)
				return attitude_from_direction(velocity.Scale(-1))
		if(SAS_TARGET)
			if(target_object_id)
				var/datum/orbital_object/target = SSsupercruise.find_object(target_object_id, star_system)
				if(target)
					return attitude_from_direction(target.position.Subtract(position))
	return list(heading, heading_pitch)

/datum/orbital_object/shuttle/proc/apply_rcs_thrust(seconds_per_tick)
	if(rcs_power <= 0 || rcs_mode == RCS_OFF)
		return

	var/rcs_module_scale = get_rcs_module_scale()

	if(rcs_mode == RCS_TRANSLATE)
		var/yaw = TORADIANS(heading)
		var/pitch = TORADIANS(heading_pitch)
		var/cy = cos(yaw)
		var/sy = sin(yaw)
		var/sp = sin(pitch)

		var/datum/orbital_vector/forward = attitude_vector(heading, heading_pitch)
		var/datum/orbital_vector/right = new(sy, -cy, 0)
		var/datum/orbital_vector/up = new(-cy * sp, -sy * sp, cos(pitch))

		var/datum/orbital_vector/world_command = new()
		world_command.AddSelf(right.Scale(rcs_strafe.x))
		world_command.AddSelf(up.Scale(rcs_strafe.y))
		world_command.AddSelf(forward.Scale(rcs_strafe.z))

		var/magnitude = world_command.Length()
		if(magnitude > 0.001)
			// The console sends RCS power on a 0-10 scale, not 0-100: scale it
			// back to a fraction here. The old /100 division made full RCS a
			// tenth of the intended authority and translation was uselessly weak.
			var/acceleration_step = (rcs_power / 10) * acceleration * ORBITAL_RCS_ACCEL_SCALE * rcs_module_scale * seconds_per_tick
			velocity.AddSelf(world_command.Scale(acceleration_step / magnitude))

	else if(rcs_mode == RCS_HOLD_POS)
		if(!target_object_id)
			return
		var/datum/orbital_object/target = SSsupercruise.find_object(target_object_id, star_system)
		if(!target)
			return

		var/datum/orbital_vector/desired_velocity = target.velocity.Copy()
		var/datum/orbital_vector/velocity_error = desired_velocity.Subtract(velocity)
		var/error_magnitude = velocity_error.Length()
		if(error_magnitude > 0.2)
			var/datum/orbital_vector/direction = velocity_error.GetNormalized()
			var/acceleration_step = acceleration * ORBITAL_RCS_HOLD_ACCEL_SCALE * rcs_module_scale * seconds_per_tick
			velocity.AddSelf(direction.Scale(min(error_magnitude, acceleration_step)))

/datum/orbital_object/shuttle/proc/set_thrust_3d(tx, ty, tz, power)
	thrust_power = clamp(power, 0, 100)
	if(thrust_power == 0)
		thrust.Set(0, 0, 0)
		return

	var/magnitude = sqrt(tx * tx + ty * ty + tz * tz)
	if(magnitude < 0.001)
		thrust.Set(0, 0, 0)
		thrust_power = 0
		return

	thrust.Set(tx / magnitude, ty / magnitude, tz / magnitude)
	sync_engine_attitude()

/datum/orbital_object/shuttle/proc/set_thrust(angle, power, pitch)
	thrust_angle = MODULUS(angle, 360)
	if(thrust_angle < 0)
		thrust_angle += 360
	thrust_pitch = isnull(pitch) ? thrust_pitch : clamp(pitch, -90, 90)
	thrust_power = clamp(power, 0, 100)

	heading = thrust_angle
	heading_pitch = thrust_pitch

	if(thrust_power == 0)
		thrust.Set(0, 0, 0)
		return
	point_engines_at(thrust_angle, thrust_pitch)

/datum/orbital_object/shuttle/proc/set_thrust_toward(target_x, target_y, target_z, power)
	var/datum/orbital_vector/delta = new(target_x - position.x, target_y - position.y, target_z - position.z)
	var/magnitude = delta.Length()
	if(magnitude < 0.001)
		return
	set_thrust_3d(delta.x / magnitude, delta.y / magnitude, delta.z / magnitude, power)

/// Cuts engine and RCS thrust without touching the autopilot or its target.
/datum/orbital_object/shuttle/proc/cut_engines()
	thrust.Set(0, 0, 0)
	thrust_power = 0
	rcs_power = 0
	rcs_strafe.Set(0, 0, 0)
	stop_all_rotation()

/// Cuts thrust and disengages the autopilot. Console "kill thrust" action.
/datum/orbital_object/shuttle/proc/kill_thrust()
	cut_engines()
	disengage_autopilot()

/datum/orbital_object/shuttle/proc/stop_all_rotation()
	rotating_left = FALSE
	rotating_right = FALSE
	rotating_pitch_up = FALSE
	rotating_pitch_down = FALSE

/**
 * Manual rotation inputs are ignored while the autopilot owns the attitude:
 * handle_manual_rotation() does not run, so the flags would just sit armed and
 * start spinning the ship the moment the autopilot disengages.
 */
/datum/orbital_object/shuttle/proc/toggle_rotate_left(enable)
	if(autopilot_mode != AUTOPILOT_OFF)
		return
	rotating_left = enable

/datum/orbital_object/shuttle/proc/toggle_rotate_right(enable)
	if(autopilot_mode != AUTOPILOT_OFF)
		return
	rotating_right = enable

/datum/orbital_object/shuttle/proc/toggle_rotate_pitch_up(enable)
	if(autopilot_mode != AUTOPILOT_OFF)
		return
	rotating_pitch_up = enable

/datum/orbital_object/shuttle/proc/toggle_rotate_pitch_down(enable)
	if(autopilot_mode != AUTOPILOT_OFF)
		return
	rotating_pitch_down = enable

/datum/orbital_object/shuttle/check_collisions()
	if(!star_system)
		return

	var/list/nearby_objects = star_system.get_nearby_objects_for_collision(src)

	for(var/datum/orbital_object/obj in nearby_objects)
		if(obj == src || !obj.mass)
			continue

		var/datum/orbital_vector/delta = obj.position.Subtract(position)
		var/dist_sq = delta.Dot(delta)

		if(istype(obj, /datum/orbital_object/planet))
			var/datum/orbital_object/planet/planet = obj
			var/coll_radius = planet.radius + 5
			if(dist_sq < coll_radius * coll_radius)
				if(planet.landable && world.time >= landing_retry_after && isnull(begin_planet_landing(planet)))
					return

				var/dist = sqrt(dist_sq)
				if(dist > 0.01)
					var/datum/orbital_vector/norm = delta.ScaleSelf(-1 / dist)
					// set_position keeps the collision grid honest about the pushout.
					set_position(planet.position.x + norm.x * coll_radius, planet.position.y + norm.y * coll_radius, planet.position.z + norm.z * coll_radius)

					var/velocity_dot_norm = velocity.Dot(norm)
					if(velocity_dot_norm < 0)
						velocity.AddSelf(norm.ScaleSelf(-velocity_dot_norm))

		else if(istype(obj, /datum/orbital_object/star))
			var/datum/orbital_object/star/star = obj
			var/coll_radius = star.collision_radius || star.radius
			if(dist_sq < coll_radius * coll_radius)
				var/dist = sqrt(dist_sq)
				// Push the ship back out of the star before reflecting. The old
				// code only flipped velocity, so the ship stayed inside the
				// collision radius, flipped again on the next tick and could
				// never leave the star while its gravity kept pulling it in.
				if(dist > 0.01)
					var/datum/orbital_vector/norm = delta.ScaleSelf(-1 / dist)
					set_position(star.position.x + norm.x * coll_radius, star.position.y + norm.y * coll_radius, star.position.z + norm.z * coll_radius)

					// Reflect the inward velocity component back out at 80%,
					// like the planet pushout but with some bounce to it.
					var/velocity_dot_norm = velocity.Dot(norm)
					if(velocity_dot_norm < 0)
						velocity.AddSelf(norm.ScaleSelf(-velocity_dot_norm * 1.8))
