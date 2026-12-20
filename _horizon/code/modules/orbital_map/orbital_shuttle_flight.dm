/**
 * Shuttle flight model: engine thrust, attitude control and RCS.
 */

/// SAS uses a higher target rate, but the same angular acceleration budget.
#define ORBITAL_SAS_TURN_RATE 3
/// RCS translation acceleration as a fraction of the main engine acceleration.
#define ORBITAL_RCS_ACCEL_SCALE 0.35
/// RCS station keeping acceleration as a fraction of the main engine acceleration.
#define ORBITAL_RCS_HOLD_ACCEL_SCALE 0.4
/// How much RCS authority one anchored hull RCS pod adds, as a multiplier.
#define ORBITAL_RCS_MODULE_BONUS 0.25
/// Cap on the RCS authority multiplier from hull RCS pods.
#define ORBITAL_RCS_MODULE_MAX 2

/// Mass and the center of mass come from the same occupied footprint.
/datum/orbital_object/shuttle/proc/get_ship_turf_count()
	return get_hull_geometry()?.mass || 0

/datum/orbital_object/shuttle/proc/get_rcs_module_scale(count)
	if(isnull(count))
		count = get_rcs_module_count()
	return count ? min(1 + count * ORBITAL_RCS_MODULE_BONUS, ORBITAL_RCS_MODULE_MAX) : 0

/// The main throttle drives aft-facing exhausts. Report the resulting
/// moment for the helm without silently steering with the main engines.
/datum/orbital_hull/proc/engine_mount(obj/docking_port/mobile/port, obj/machinery/power/shuttle_engine/engine)
	if(!engine.is_welded())
		return "Unwelded"
	var/exhaust = engine.orbital_exhaust()
	if(!clear_exhaust(port, engine, exhaust))
		return "Blocked"
	if(reaction(exhaust).x != 1)
		return "Misaligned"
	return "Clear"

/// Installed power, delivered forward thrust, yaw moment about the center.

/datum/orbital_object/shuttle/proc/get_engine_thrust(power_percent = 100, burn_seconds = 0)
	var/full_thrust = 0
	var/forward = 0
	var/moment = 0
	var/datum/orbital_hull/hull = get_hull_geometry()
	for(var/obj/machinery/power/shuttle_engine/engine as anything in shuttle_port?.engine_list)
		if(QDELETED(engine) || engine.engine_power <= 0 || hull.engine_mount(shuttle_port, engine) != "Clear")
			continue
		var/output = engine.engine_power * power_percent / 100
		if(istype(engine, /obj/machinery/power/shuttle_engine/ship))
			var/obj/machinery/power/shuttle_engine/ship/ship_engine = engine
			if(!ship_engine.enabled || !ship_engine.update_engine())
				continue
			// A nearly empty heater or a brownout can supply only part of the
			// next physics step. Preview the same limit without drawing fuel.
			var/reserve_seconds = INFINITY
			if(istype(ship_engine, /obj/machinery/power/shuttle_engine/ship/fueled))
				var/obj/machinery/power/shuttle_engine/ship/fueled/gas_engine = ship_engine
				reserve_seconds = gas_engine.fuel_use > 0 ? gas_engine.return_fuel() / gas_engine.fuel_use : 0
			else if(istype(ship_engine, /obj/machinery/power/shuttle_engine/ship/electric))
				var/obj/machinery/power/shuttle_engine/ship/electric/ion_engine = ship_engine
				reserve_seconds = ion_engine.power_per_burn > 0 ? ion_engine.newavail() / ion_engine.power_per_burn : 0
			if(reserve_seconds <= 0)
				continue
			if(burn_seconds > 0)
				output = max(0, ship_engine.burn_engine(power_percent * burn_seconds) / burn_seconds)
			else if(reserve_seconds < ORBITAL_PHYSICS_STEP)
				output = min(output, engine.engine_power * reserve_seconds / ORBITAL_PHYSICS_STEP)
		full_thrust += engine.engine_power
		forward += output
		// (r × F).z = -r.y * F.x for an axial main engine.
		moment -= hull.arm(engine).y * output
	return list(full_thrust, forward, moment)

/datum/orbital_object/shuttle/proc/engine_acceleration_factor(full_thrust)
	if(full_thrust <= 0)
		return 0
	var/thrust_ratio = full_thrust * CUSTOM_ENGINE_POWER_MULTIPLIER / (get_ship_turf_count() + CUSTOM_ENGINE_POWER_TURF_COUNT_OFFSET)
	return acceleration * (1 - NUM_E ** -thrust_ratio) / full_thrust

/// Guidance can rely only on the component pushing along the bow.
/datum/orbital_object/shuttle/proc/get_thrust_acceleration(power_percent = 100)
	var/list/sample = get_engine_thrust(power_percent)
	return max(0, sample[2]) * engine_acceleration_factor(sample[1])

/// Largest nonnegative impulse along a unit direction within the speed sphere.
/// Above the limit preserve existing momentum and still allow counterthrust.
/datum/orbital_object/shuttle/proc/available_delta_v(datum/orbital_vector/current, datum/orbital_vector/direction, limit)
	var/along = current.Dot(direction)
	var/headroom = max(0, limit * limit - current.Dot(current))
	return max(0, sqrt(along * along + headroom) - along)

/// Turning never redirects the momentum already accumulated. Only a paid
/// burn adds velocity along the current nose, even on an asymmetric ship.
/datum/orbital_object/shuttle/proc/apply_main_thrust(seconds_per_tick)
	thrust.Set()
	applied_power = 0
	if(thrust_power <= 0 || seconds_per_tick <= 0)
		return
	var/datum/orbital_vector/nose = attitude.forward
	if(steering_target && nose.Dot(steering_target) < cos(1))
		if(flight_orbit && autopilot_phase == ORBITAL_PHASE_BRAKE)
			autopilot_phase = ORBITAL_PHASE_TURN
		return
	var/room = available_delta_v(velocity, nose, max_speed)
	if(room <= 0)
		return
	var/power = thrust_power
	if(room < acceleration * seconds_per_tick)
		var/available = get_thrust_acceleration()
		if(available <= 0)
			return
		power = min(power, 100 * room / (available * seconds_per_tick))
	var/list/burn = get_engine_thrust(power, seconds_per_tick)
	if(burn[1] <= 0 || burn[2] <= 0)
		return
	var/impulse = burn[2] * engine_acceleration_factor(burn[1]) * seconds_per_tick
	applied_power = min(power, 100 * burn[2] / burn[1])
	if(flight_orbit)
		if(autopilot_phase == ORBITAL_PHASE_ALIGN)
			autopilot_phase = ORBITAL_PHASE_ACCELERATE
		else if(autopilot_phase == ORBITAL_PHASE_TURN)
			autopilot_phase = ORBITAL_PHASE_BRAKE
	thrust.Set(nose.x, nose.y, nose.z)
	velocity.AddSelf(nose.Scale(min(room, impulse)))

/**
 * Acceleration available for braking, ou/s^2. Reads the engines without
 * burning fuel, so it is safe to call from guidance and from the UI.
 */
/datum/orbital_object/shuttle/proc/get_braking_acceleration()
	return get_thrust_acceleration()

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

/// Track relative velocity while the hull turns. Never burn through zero.
/datum/orbital_object/shuttle/proc/command_full_stop(datum/orbital_object/reference = null)
	kill_thrust()
	braking_active = TRUE
	braking_reference_id = reference?.unique_id
	autopilot_phase = ORBITAL_PHASE_BRAKE
	return TRUE

/datum/orbital_object/shuttle/proc/update_braking(dt)
	var/datum/orbital_object/reference
	if(braking_reference_id)
		reference = SSsupercruise.find_object(braking_reference_id, star_system)
		if(!reference)
			kill_thrust()
			return
	var/datum/orbital_vector/relative = reference ? velocity.Subtract(reference.velocity) : velocity.Copy()
	var/speed = relative.Length()
	if(speed <= ORBITAL_ARRIVAL_VELOCITY_TOLERANCE)
		kill_thrust()
		return
	steering_target = relative.ScaleSelf(-1 / speed)
	var/available = get_braking_acceleration()
	thrust_power = available > 0 ? min(100, speed * 100 / (available * dt)) : 0

/datum/orbital_object/shuttle/proc/command_match_velocity(datum/orbital_object/target)
	if(!target)
		return FALSE
	command_full_stop(target)
	target_object_id = target.unique_id
	rcs_mode = RCS_HOLD_POS
	return TRUE

/datum/orbital_object/shuttle/proc/is_rotating()
	return rotating_left || rotating_right || rotating_pitch_up || rotating_pitch_down || rotating_roll_left || rotating_roll_right

/// RCS mode controls translation. Rotation uses the same physical pods even
/// when the pilot has not selected a translation mode.
/datum/orbital_object/shuttle/proc/request_translation(seconds_per_tick, rcs_scale)
	if(flight_orbit?.radial)
		return
	var/vertical = altitude_impulse
	altitude_impulse = 0
	if(!rcs_scale)
		return
	var/datum/orbital_vector/command
	var/impulse
	var/full_acceleration = acceleration * ORBITAL_RCS_HOLD_ACCEL_SCALE * rcs_scale
	if(hold_correction && (flight_orbit || autopilot_mode == AUTOPILOT_HOLD || (autopilot_mode == AUTOPILOT_TRAVEL && autopilot_phase == ORBITAL_PHASE_APPROACH)))
		command = hold_correction.Copy()
		impulse = min(command.Length(), full_acceleration) * seconds_per_tick
	else if(vertical)
		command = new(0, 0, vertical > 0 ? 1 : -1)
		full_acceleration = acceleration * ORBITAL_RCS_ACCEL_SCALE * rcs_scale
		impulse = min(abs(vertical), full_acceleration * seconds_per_tick)
	else if(rcs_power <= 0 || rcs_mode == RCS_OFF)
		return
	else if(rcs_mode == RCS_TRANSLATE)
		command = attitude.forward.Scale(rcs_strafe.z)
		command.AddSelf(attitude.port.Scale(-rcs_strafe.x))
		command.AddSelf(attitude.up.Scale(rcs_strafe.y))
		full_acceleration = acceleration * ORBITAL_RCS_ACCEL_SCALE * rcs_scale
		impulse = (rcs_power / 10) * full_acceleration * seconds_per_tick
	else if(rcs_mode == RCS_HOLD_POS && target_object_id)
		var/datum/orbital_object/target = SSsupercruise.find_object(target_object_id, star_system)
		if(!target)
			return
		command = target.velocity.Subtract(velocity)
		var/error = command.Length()
		if(error <= 0.2)
			return
		impulse = min(error, full_acceleration * seconds_per_tick)
	else
		return
	var/magnitude = command.Length()
	if(magnitude > 0.001)
		command.ScaleSelf(1 / magnitude)
		impulse = min(impulse, available_delta_v(velocity, command, max_speed))
		if(impulse > 0)
			return command.ScaleSelf(impulse)

/// Manual throttle follows the moving hull. It never requests a new attitude.
/datum/orbital_object/shuttle/proc/set_throttle(power)
	if(!IS_FINITE(power))
		return
	if(autopilot_mode != AUTOPILOT_OFF || braking_active)
		cut_engines()
		disengage_autopilot()
	steering_target = null
	thrust_power = clamp(power, 0, 100)

/// Direction is an order, distinct from the actual nose and burn vector.
/datum/orbital_object/shuttle/proc/set_thrust_3d(tx, ty, tz, power)
	if(!IS_FINITE(tx) || !IS_FINITE(ty) || !IS_FINITE(tz) || !IS_FINITE(power))
		return
	var/datum/orbital_vector/direction = new(tx, ty, tz)
	var/magnitude = direction.Length()
	if(!IS_FINITE(magnitude) || magnitude < 0.001)
		cut_engines()
		return
	if(flight_orbit && power > 0)
		cut_engines()
		disengage_autopilot()
	steering_target = direction.ScaleSelf(1 / magnitude)
	thrust_power = clamp(power, 0, 100)

/datum/orbital_object/shuttle/proc/set_thrust(angle, power, pitch)
	if(!IS_FINITE(angle) || !IS_FINITE(power) || !IS_FINITE(pitch))
		return
	pitch = clamp(pitch, -90, 90)
	set_thrust_3d(cos(angle) * cos(pitch), sin(angle) * cos(pitch), sin(pitch), power)

/datum/orbital_object/shuttle/proc/set_thrust_toward(target_x, target_y, target_z, power)
	set_thrust_3d(target_x - position.x, target_y - position.y, target_z - position.z, power)

/// Cancels commands only. Linear and angular velocities are physical state.
/datum/orbital_object/shuttle/proc/cut_engines()
	travel_turn_seconds = null
	travel_stop_distance = null
	thrust.Set()
	thrust_power = 0
	applied_power = 0
	braking_active = FALSE
	braking_reference_id = null
	steering_target = null
	hold_correction = null
	rcs_power = 0
	altitude_impulse = 0
	rcs_strafe.Set()
	stop_all_rotation()

/datum/orbital_object/shuttle/proc/kill_thrust()
	cut_engines()
	disengage_autopilot()
	set_sas_mode(SAS_OFF)

/datum/orbital_object/shuttle/proc/stop_all_rotation()
	rotating_left = FALSE
	rotating_right = FALSE
	rotating_pitch_up = FALSE
	rotating_pitch_down = FALSE
	rotating_roll_left = FALSE
	rotating_roll_right = FALSE

/// Always accept releases, including releases after a controller handoff.
/datum/orbital_object/shuttle/proc/manual_rotation_input(enable)
	if(!enable || !pilot_controls_attitude())
		return FALSE
	steering_target = null
	return TRUE

/datum/orbital_object/shuttle/proc/toggle_rotate_left(enable)
	rotating_left = manual_rotation_input(enable)

/datum/orbital_object/shuttle/proc/toggle_rotate_right(enable)
	rotating_right = manual_rotation_input(enable)

/datum/orbital_object/shuttle/proc/toggle_rotate_pitch_up(enable)
	rotating_pitch_up = manual_rotation_input(enable)

/datum/orbital_object/shuttle/proc/toggle_rotate_pitch_down(enable)
	rotating_pitch_down = manual_rotation_input(enable)

/datum/orbital_object/shuttle/proc/toggle_rotate_roll_left(enable)
	rotating_roll_left = manual_rotation_input(enable)

/datum/orbital_object/shuttle/proc/toggle_rotate_roll_right(enable)
	rotating_roll_right = manual_rotation_input(enable)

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
