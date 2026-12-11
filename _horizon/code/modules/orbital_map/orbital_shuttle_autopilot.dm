/**
 * Shuttle autopilot: travel, orbit, hold and stop.
 *
 * Every mode only decides a desired velocity, and the acceleration that
 * velocity is changing by. track_velocity() turns the gap to the real velocity
 * into one main engine command, with the gravity of the primary body cancelled
 * by feed-forward. There is no bias power and no deadband to chatter around:
 * the thrust fades out smoothly as the error closes.
 *
 * While the autopilot is engaged it owns the main engines, the nose and the
 * RCS. SAS, manual rotation and RCS take over again when it lets go.
 */

/**
 * Speed the ship should have at a distance from its goal, ou/s: the fastest
 * the brakes can still stop from, capped by cruise speed, and tapering
 * linearly near the goal so the ship does not hunt around it.
 */
/proc/orbital_approach_speed(distance, braking_acceleration, cruise_speed)
	if(distance <= 0)
		return 0
	return min(cruise_speed, sqrt(2 * braking_acceleration * distance), ORBITAL_AUTOPILOT_APPROACH_GAIN * distance)

/**
 * How fast the speed from orbital_approach_speed() is falling at this
 * distance, ou/s^2. Zero while cruising, since the speed is not changing.
 */
/proc/orbital_approach_deceleration(distance, braking_acceleration, cruise_speed)
	if(distance <= 0)
		return 0
	var/linear_speed = ORBITAL_AUTOPILOT_APPROACH_GAIN * distance
	var/braking_speed = sqrt(2 * braking_acceleration * distance)
	if(cruise_speed <= min(linear_speed, braking_speed))
		return 0
	if(linear_speed <= braking_speed)
		return ORBITAL_AUTOPILOT_APPROACH_GAIN * linear_speed
	return braking_acceleration

/// Returns a unit vector perpendicular to direction, for when nothing else says which way to turn.
/proc/orbital_any_perpendicular(datum/orbital_vector/direction)
	var/datum/orbital_vector/axis = abs(direction.z) < 0.9 ? new /datum/orbital_vector(0, 0, 1) : new /datum/orbital_vector(1, 0, 0)
	var/datum/orbital_vector/perpendicular = direction.Cross(axis)
	return perpendicular.GetNormalized()

/**
 * Distance an autopilot travel stops short of an object's centre. Each type
 * says where its own business happens, so a station approach ends inside the
 * docking range and a planet approach inside the landing range.
 */
/datum/orbital_object/proc/get_autopilot_standoff()
	return max(radius, get_collision_radius()) + ORBITAL_AUTOPILOT_CLEARANCE

/datum/orbital_object/station/get_autopilot_standoff()
	return get_docking_range() * ORBITAL_AUTOPILOT_DOCKING_FRACTION

/datum/orbital_object/planet/get_autopilot_standoff()
	return get_landing_range() - ORBITAL_AUTOPILOT_LANDING_MARGIN

/// Radius the orbit mode circles an object at when the player gave none.
/datum/orbital_object/proc/get_autopilot_orbit_radius()
	return get_autopilot_standoff()

/datum/orbital_object/planet/get_autopilot_orbit_radius()
	return get_low_orbit_radius()

/**
 * Runs the active autopilot mode. Disengages instead of flying on a stale
 * command when the target is gone, but only pauses while the engines are
 * dead: a single unpowered tick used to wipe the whole flight plan.
 */
/datum/orbital_object/shuttle/proc/handle_autopilot()
	var/available_acceleration = get_thrust_acceleration()
	if(available_acceleration <= 0)
		// The engines may only be momentary dead (power blip, heater refill).
		// Hold the course: the autopilot resumes on its own once the engines
		// produce thrust again. The player can still kill thrust from the
		// console to drop the plan entirely.
		autopilot_phase = ORBITAL_PHASE_NO_THRUST
		cut_main_thrust()
		return

	var/datum/orbital_object/target = null
	if(target_object_id)
		target = SSsupercruise.find_object(target_object_id, star_system)
		if(!target)
			disengage_autopilot()
			cut_main_thrust()
			return
	else if(autopilot_mode == AUTOPILOT_ORBIT)
		disengage_autopilot()
		cut_main_thrust()
		return

	var/datum/orbital_object/body = primary_body || resolve_primary_body()
	var/datum/orbital_vector/gravity = get_gravity_acceleration(body)

	switch(autopilot_mode)
		if(AUTOPILOT_TRAVEL)
			autopilot_position(target, available_acceleration, gravity, FALSE)
		if(AUTOPILOT_HOLD)
			autopilot_position(target, available_acceleration, gravity, TRUE)
		if(AUTOPILOT_ORBIT)
			autopilot_orbit(target, available_acceleration, gravity)
		if(AUTOPILOT_STOP)
			autopilot_stop(target, available_acceleration, gravity)

/**
 * Engages an autopilot mode on the current target. orbit_radius overrides the
 * stand-off distance of the orbit mode and of travel and hold, zero leaves it
 * to the target's own default.
 */
/datum/orbital_object/shuttle/proc/engage_autopilot(mode, orbit_radius = 0)
	autopilot_mode = mode
	autopilot_phase = (mode == AUTOPILOT_STOP) ? ORBITAL_PHASE_BRAKE : ORBITAL_PHASE_APPROACH
	target_orbit_radius = max(orbit_radius, 0)
	orbit_normal.Set(0, 0, 0)
	stop_all_rotation()
	// Plan on the next physics step instead of waiting out the guidance interval.
	last_guidance_time = 0

/// Switches the autopilot off and forgets its target.
/datum/orbital_object/shuttle/proc/disengage_autopilot()
	autopilot_mode = AUTOPILOT_OFF
	autopilot_phase = ORBITAL_PHASE_IDLE
	target_object_id = null
	has_target_position = FALSE
	has_pending_target = FALSE

/**
 * Commands the main engines so the velocity moves toward desired_velocity.
 *
 * feed_forward is the acceleration the desired velocity itself is changing by.
 * The thrust must also cancel gravity, which is exactly known, so it is added
 * rather than left to the error term. When the command is more than the engines
 * can give, the whole vector is scaled so the direction stays right.
 */
/datum/orbital_object/shuttle/proc/track_velocity(datum/orbital_vector/desired_velocity, datum/orbital_vector/feed_forward, datum/orbital_vector/gravity, available_acceleration)
	var/datum/orbital_vector/command = desired_velocity.Subtract(velocity)
	command.ScaleSelf(1 / ORBITAL_AUTOPILOT_VELOCITY_TIME)
	command.AddSelf(feed_forward)
	command.AddSelf(gravity.Scale(-1))

	var/power = min(command.Length() / available_acceleration * 100, 100)
	if(power < ORBITAL_AUTOPILOT_MIN_POWER)
		cut_main_thrust()
		return
	set_thrust_3d(command.x, command.y, command.z, power)
	sync_attitude_to_engines()

/**
 * Looks for a star or planet the straight line to goal would pass too close
 * to. Returns null when the way is clear, else list(waypoint, zone radius):
 * the point on the near side of the obstacle's keep-out sphere that gets the
 * ship around it on the shorter side.
 *
 * ignored is the target itself. A body whose keep-out zone holds the goal is
 * skipped, since the goal is meant to be there, and so is one the ship is
 * already inside the hull of, where nothing can be steered around.
 */
/datum/orbital_object/shuttle/proc/find_autopilot_detour(datum/orbital_vector/goal, datum/orbital_object/ignored)
	if(!star_system)
		return null
	var/datum/orbital_vector/segment = goal.Subtract(position)
	var/segment_length_sq = segment.Dot(segment)
	if(segment_length_sq < 0.000001)
		return null

	var/datum/orbital_object/obstacle = null
	var/datum/orbital_vector/obstacle_offset = null
	var/obstacle_zone = 0
	var/obstacle_fraction = INFINITY
	for(var/datum/orbital_object/body as anything in star_system.orbital_objects)
		if(body == src || body == ignored || QDELETED(body))
			continue
		var/hull_radius = body.get_collision_radius()
		if(hull_radius <= 0)
			continue
		var/zone_radius = hull_radius + ORBITAL_AUTOPILOT_CLEARANCE
		var/datum/orbital_vector/to_body = body.position.Subtract(position)
		if(to_body.Length() <= hull_radius + 2)
			continue
		if(goal.DistanceTo(body.position) <= zone_radius)
			continue
		var/fraction = clamp(to_body.Dot(segment) / segment_length_sq, 0, 1)
		if(fraction >= obstacle_fraction)
			continue
		var/datum/orbital_vector/closest_point = position.Add(segment.Scale(fraction))
		var/datum/orbital_vector/offset = closest_point.Subtract(body.position)
		if(offset.Length() >= zone_radius)
			continue
		obstacle = body
		obstacle_offset = offset
		obstacle_zone = zone_radius
		obstacle_fraction = fraction

	if(!obstacle)
		return null

	var/datum/orbital_vector/from_obstacle = position.Subtract(obstacle.position)
	var/distance = from_obstacle.Length()
	var/datum/orbital_vector/away = from_obstacle.GetNormalized()
	// Pass on the side the straight line already leans to.
	var/datum/orbital_vector/lean = obstacle_offset.Subtract(away.Scale(obstacle_offset.Dot(away)))
	var/datum/orbital_vector/side = lean.Length() > 0.001 ? lean.GetNormalized() : orbital_any_perpendicular(away)
	// A hair outside the zone, so the ship does not graze it and drop the detour.
	var/waypoint_radius = obstacle_zone * 1.02
	var/lead = distance > waypoint_radius ? arccos(waypoint_radius / distance) : ORBITAL_AUTOPILOT_DETOUR_LEAD
	var/datum/orbital_vector/direction = away.Scale(cos(lead))
	direction.AddSelf(side.Scale(sin(lead)))
	var/datum/orbital_vector/waypoint = obstacle.position.Add(direction.ScaleSelf(waypoint_radius))
	return list(waypoint, obstacle_zone)

/**
 * Flies to goal and arrives with goal_velocity, braking along the way at what
 * the engines can really do. detour is the result of find_autopilot_detour():
 * the ship aims at its waypoint first and slows down enough to take the turn.
 */
/datum/orbital_object/shuttle/proc/fly_to_point(datum/orbital_vector/goal, datum/orbital_vector/goal_velocity, list/detour, available_acceleration, datum/orbital_vector/gravity)
	var/datum/orbital_vector/aim = goal
	if(detour)
		aim = detour[1]
	var/datum/orbital_vector/to_aim = aim.Subtract(position)
	var/leg_length = to_aim.Length()
	var/remaining = leg_length
	if(detour)
		remaining += goal.DistanceTo(aim)
	var/datum/orbital_vector/line = to_aim.GetNormalized()

	// Gravity along the line makes the brakes weaker or stronger, but never
	// trust them below a fraction of the full thrust.
	var/braking = max(available_acceleration / ORBITAL_BRAKE_SAFETY - max(gravity.Dot(line), 0), ORBITAL_AUTOPILOT_MIN_BRAKE_FRACTION * available_acceleration)
	var/cruise = max_speed * ORBITAL_AUTOPILOT_CRUISE_FRACTION
	var/speed = orbital_approach_speed(remaining, braking, cruise)
	var/deceleration = orbital_approach_deceleration(remaining, braking, cruise)

	if(detour)
		// The turn at the waypoint costs lateral speed: the sharper it is, the
		// slower the ship has to be there.
		var/datum/orbital_vector/exit_line = goal.Subtract(aim)
		var/turn_angle = max(line.AngleBetween(exit_line) * (PI / 180), 0.1)
		var/corner_speed = min(cruise, sqrt(ORBITAL_AUTOPILOT_CORNER_ACCEL * available_acceleration * detour[2] / turn_angle))
		var/capped_speed = sqrt(corner_speed * corner_speed + 2 * braking * leg_length)
		if(capped_speed < speed)
			speed = capped_speed
			deceleration = capped_speed < cruise ? braking : 0

	if(speed >= cruise - 0.001)
		autopilot_phase = ORBITAL_PHASE_CRUISE
	else if(sqrt(2 * braking * remaining) < ORBITAL_AUTOPILOT_APPROACH_GAIN * remaining)
		autopilot_phase = ORBITAL_PHASE_BRAKE
	else
		autopilot_phase = ORBITAL_PHASE_APPROACH

	var/datum/orbital_vector/desired_velocity = goal_velocity.Add(line.Scale(speed))
	var/datum/orbital_vector/feed_forward = line.Scale(-deceleration)
	track_velocity(desired_velocity, feed_forward, gravity, available_acceleration)

/**
 * Point travel and hold aim at: the target's own position for a free point,
 * else the spot at the stand-off distance on the side the ship is on.
 */
/datum/orbital_object/shuttle/proc/get_autopilot_goal(datum/orbital_object/target)
	if(!target)
		return target_pos.Copy()
	var/datum/orbital_vector/outward = position.Subtract(target.position)
	if(outward.Length() < 0.01)
		outward.Set(1, 0, 0)
	var/standoff = target_orbit_radius > 0 ? target_orbit_radius : target.get_autopilot_standoff()
	var/datum/orbital_vector/direction = outward.GetNormalized()
	return target.position.Add(direction.ScaleSelf(standoff))

/**
 * Travel and hold. Both fly to the goal point the same way; travel hands
 * over to hold on arrival, and hold keeps the ship there against gravity and
 * a moving target.
 */
/datum/orbital_object/shuttle/proc/autopilot_position(datum/orbital_object/target, available_acceleration, datum/orbital_vector/gravity, holding)
	var/datum/orbital_vector/goal = get_autopilot_goal(target)
	var/datum/orbital_vector/goal_velocity = target ? target.velocity : new /datum/orbital_vector()
	var/list/detour = find_autopilot_detour(goal, target)
	fly_to_point(goal, goal_velocity, detour, available_acceleration, gravity)

	if(!holding && !detour && position.DistanceTo(goal) <= ORBITAL_ARRIVAL_POSITION_TOLERANCE)
		var/datum/orbital_vector/relative_velocity = velocity.Subtract(goal_velocity)
		if(relative_velocity.Length() <= ORBITAL_AUTOPILOT_ARRIVAL_SPEED)
			autopilot_mode = AUTOPILOT_HOLD
			holding = TRUE
	if(holding)
		autopilot_phase = ORBITAL_PHASE_HOLD

/**
 * Circles the target at its orbit radius.
 *
 * Far away the ship simply flies to the orbit radius. Close in, the desired
 * velocity blends from "close the radial gap" into "circular speed along the
 * orbit", with the centripetal acceleration fed forward. The orbit plane and
 * direction are taken from the ship's own motion around the target, so it
 * keeps going the way it was already going.
 */
/datum/orbital_object/shuttle/proc/autopilot_orbit(datum/orbital_object/target, available_acceleration, datum/orbital_vector/gravity)
	var/orbit_radius = max(target_orbit_radius, target.get_autopilot_orbit_radius(), ORBITAL_AUTOPILOT_MIN_ORBIT_RADIUS)
	var/datum/orbital_vector/from_target = position.Subtract(target.position)
	var/distance = from_target.Length()
	if(distance < 0.01)
		from_target.Set(1, 0, 0)
		distance = 1
	var/datum/orbital_vector/outward = from_target.GetNormalized()
	var/radius_error = distance - orbit_radius
	var/radius_sign = radius_error > 0 ? 1 : -1

	if(radius_error > 0.5 * orbit_radius + ORBITAL_AUTOPILOT_CLEARANCE)
		var/datum/orbital_vector/entry_point = target.position.Add(outward.Scale(orbit_radius))
		var/list/detour = find_autopilot_detour(entry_point, target)
		if(detour)
			fly_to_point(entry_point, target.velocity, detour, available_acceleration, gravity)
			return

	var/datum/orbital_vector/relative_velocity = velocity.Subtract(target.velocity)
	var/circular_speed = clamp(
		orbital_circular_speed(target, orbit_radius),
		ORBITAL_MIN_ORBIT_SPEED,
		max_speed * ORBITAL_MAX_ORBIT_SPEED_FRACTION
	)

	// Orbit plane: the ship's angular momentum when it has some, else the
	// ecliptic. Kept between passes so a slow moment does not flip it.
	var/datum/orbital_vector/angular_momentum = from_target.Cross(relative_velocity)
	var/sideways_speed = angular_momentum.Length() / distance
	if(sideways_speed > ORBITAL_AUTOPILOT_PLANE_SPEED_FRACTION * circular_speed || (orbit_normal.IsZero() && sideways_speed > 1))
		var/datum/orbital_vector/plane = angular_momentum.GetNormalized()
		orbit_normal.Set(plane.x, plane.y, plane.z)
	else if(orbit_normal.IsZero())
		if(abs(outward.z) < 0.95)
			orbit_normal.Set(0, 0, 1)
		else
			orbit_normal.Set(1, 0, 0)
	var/datum/orbital_vector/tangent = orbit_normal.Cross(outward)
	if(tangent.Length() < 0.001)
		tangent = orbital_any_perpendicular(outward)
	else
		tangent = tangent.GetNormalized()

	var/cruise = max_speed * ORBITAL_AUTOPILOT_CRUISE_FRACTION
	var/braking = max(available_acceleration / ORBITAL_BRAKE_SAFETY, ORBITAL_AUTOPILOT_MIN_BRAKE_FRACTION * available_acceleration)
	var/radial_speed = -radius_sign * orbital_approach_speed(abs(radius_error), braking, cruise)
	var/radial_deceleration = orbital_approach_deceleration(abs(radius_error), braking, cruise)
	// Sideways speed is brought in as the radius closes, not before: a ship
	// that is far out has no business going round yet.
	var/blend = clamp(1 - abs(radius_error) / (0.5 * orbit_radius + ORBITAL_AUTOPILOT_CLEARANCE), 0, 1)
	var/sideways_target = circular_speed * blend

	var/datum/orbital_vector/desired_velocity = target.velocity.Add(outward.Scale(radial_speed))
	desired_velocity.AddSelf(tangent.Scale(sideways_target))
	var/feed_forward_radial = radius_sign * radial_deceleration - (sideways_target * sideways_target) / orbit_radius
	var/datum/orbital_vector/feed_forward = outward.Scale(feed_forward_radial)
	track_velocity(desired_velocity, feed_forward, gravity, available_acceleration)

	if(abs(radius_error) < 0.25 * orbit_radius)
		autopilot_phase = ORBITAL_PHASE_HOLD
	else if(abs(radius_error) < orbit_radius)
		autopilot_phase = ORBITAL_PHASE_APPROACH
	else
		autopilot_phase = ORBITAL_PHASE_CRUISE

/// Brakes to rest relative to the target, or absolutely without one, then releases the engines.
/datum/orbital_object/shuttle/proc/autopilot_stop(datum/orbital_object/target, available_acceleration, datum/orbital_vector/gravity)
	var/datum/orbital_vector/reference_velocity = target ? target.velocity : new /datum/orbital_vector()
	var/datum/orbital_vector/relative_velocity = velocity.Subtract(reference_velocity)
	if(relative_velocity.Length() < ORBITAL_ARRIVAL_VELOCITY_TOLERANCE)
		autopilot_mode = AUTOPILOT_OFF
		autopilot_phase = ORBITAL_PHASE_IDLE
		cut_main_thrust()
		return

	autopilot_phase = ORBITAL_PHASE_BRAKE
	track_velocity(reference_velocity, new /datum/orbital_vector(), gravity, available_acceleration)
