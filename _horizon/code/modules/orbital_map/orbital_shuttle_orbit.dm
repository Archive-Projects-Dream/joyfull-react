/// A capture is only allowed on the requested circle, with its tangent velocity.
#define ORBITAL_CAPTURE_DISTANCE 0.2
#define ORBITAL_CAPTURE_SPEED 0.08

/datum/shuttle_orbit
	var/datum/orbital_object/body
	var/radius
	var/speed
	var/inclination
	var/direction
	var/datum/orbital_vector/normal
	/// A unit vector from the centre. Null throughout the powered approach.
	var/datum/orbital_vector/radial

/datum/orbital_object/shuttle
	/// Independent of the cursor and the next unconfirmed destination.
	var/datum/shuttle_orbit/flight_orbit

/datum/orbital_object/shuttle/proc/begin_orbit(datum/orbital_object/body, requested_radius, inclination = 0, direction = -1)
	if(QDELETED(body) || !star_system || body.star_system != star_system || is_docked() || is_docking || is_jumping)
		return FALSE
	if(!IS_FINITE(requested_radius) || !IS_FINITE(inclination) || abs(inclination) > 90 || !(direction in list(-1, 1)))
		return FALSE
	if(round(requested_radius) != requested_radius || round(inclination) != inclination)
		return FALSE
	var/min_radius
	var/max_radius
	if(istype(body, /datum/orbital_object/planet))
		var/datum/orbital_object/planet/planet = body
		min_radius = planet.get_low_orbit_radius()
		max_radius = planet.get_max_orbit_radius()
	else if(istype(body, /datum/orbital_object/star))
		var/datum/orbital_object/star/star = body
		min_radius = max(star.collision_radius, star.radius) + radius
		max_radius = max(min_radius, ORBITAL_SOI_MAX)
	else
		return FALSE

	cut_engines()
	disengage_autopilot()
	target_object_id = body.unique_id
	autopilot_mode = AUTOPILOT_ORBIT
	target_orbit_radius = clamp(requested_radius, min_radius, max_radius)
	flight_orbit = new
	flight_orbit.body = body
	flight_orbit.radius = target_orbit_radius
	flight_orbit.speed = clamp(orbital_circular_speed(body, target_orbit_radius), ORBITAL_MIN_ORBIT_SPEED, max_speed * ORBITAL_MAX_ORBIT_SPEED_FRACTION)
	flight_orbit.inclination = inclination
	flight_orbit.direction = direction
	flight_orbit.normal = new(0, -sin(inclination) * direction, cos(inclination) * direction)
	return TRUE

/datum/orbital_object/shuttle/proc/release_orbit()
	if(!flight_orbit)
		return
	flight_orbit = null
	predicted_path = list()
	target_orbit_radius = 0

/// Fly to the near side of the requested circle using Travel's braking plan.
/// Close to the ring the main engine supplies the tangential burn. RCS
/// removes residual drift and corrects the plane through the usual water feed.
/datum/orbital_object/shuttle/proc/guide_orbit(available_acceleration)
	var/datum/shuttle_orbit/plan = flight_orbit
	var/datum/orbital_object/body = plan.body
	var/datum/orbital_vector/offset = position.Subtract(body.position)
	var/datum/orbital_vector/radial = offset.Subtract(plan.normal.Scale(offset.Dot(plan.normal)))
	if(radial.Length() < 0.001)
		radial.Set(1, 0, 0)
	else
		radial = radial.GetNormalized()
	var/datum/orbital_vector/tangent = plan.normal.Cross(radial)
	var/datum/orbital_vector/destination = body.position.Add(radial.Scale(plan.radius))
	var/datum/orbital_vector/error = destination.Subtract(position)
	var/datum/orbital_vector/relative = velocity.Subtract(body.velocity)
	var/datum/orbital_vector/change = tangent.Scale(plan.speed).Subtract(relative)
	var/distance = error.Length()
	if(distance <= ORBITAL_CAPTURE_DISTANCE && change.Length() <= ORBITAL_CAPTURE_SPEED)
		cut_engines()
		plan.radial = radial
		autopilot_phase = ORBITAL_PHASE_ORBIT
		last_prediction_time = world.time - ORBITAL_PREDICTION_INTERVAL
		return

	if(!get_rcs_module_count())
		cut_engines()
		autopilot_phase = ORBITAL_PHASE_NO_RCS
		return

	var/along = relative.Dot(tangent)
	var/datum/orbital_vector/drift = relative.Subtract(tangent.Scale(along))
	if(distance > ORBITAL_TRIM_DISTANCE || drift.Length() > ORBITAL_TRIM_SPEED || abs(along) > plan.speed + ORBITAL_TRIM_SPEED)
		autopilot_travel(body, available_acceleration, destination)
		return

	cut_engines()
	autopilot_phase = ORBITAL_PHASE_INSERT
	var/remaining = plan.speed - along
	if(abs(remaining) > ORBITAL_TRIM_SPEED)
		steering_target = tangent.Scale(remaining > 0 ? 1 : -1)
		thrust_power = min(100, 100 * abs(remaining) / (available_acceleration * ORBITAL_GUIDANCE_INTERVAL * 0.1))
		// Reserve the along-track component for the main engine.
		change = drift.Scale(-1)
	// Track the ring while turning and compensate for the acceleration already
	// supplied by gravity. All of this goes through the finite RCS actuators.
	hold_correction = error.Scale(1.5).AddSelf(change.ScaleSelf(2.5))
	hold_correction.AddSelf(radial.Scale(-along * along / plan.radius))
	hold_correction.AddSelf(get_total_acceleration().ScaleSelf(-1))

/// Rotate the in-plane basis in degrees. Reprojection prevents long-term drift.
/datum/shuttle_orbit/proc/radial_after(seconds)
	var/angle = seconds * speed / radius * (180 / PI)
	var/datum/orbital_vector/next = radial.Scale(cos(angle)).AddSelf(normal.Cross(radial).ScaleSelf(sin(angle)))
	return next.Subtract(normal.Scale(normal.Dot(next))).GetNormalized()

/// The planet has already advanced this step. Write the world tangent every
/// tick so switching back to ordinary gravity needs no exit impulse.
/datum/orbital_object/shuttle/proc/advance_orbit(dt)
	var/datum/shuttle_orbit/plan = flight_orbit
	plan.radial = plan.radial_after(dt)
	var/datum/orbital_vector/next = plan.body.position.Add(plan.radial.Scale(plan.radius))
	var/datum/orbital_vector/motion = plan.body.velocity.Add(plan.normal.Cross(plan.radial).ScaleSelf(plan.speed))
	set_position(next.x, next.y, next.z)
	velocity.Set(motion.x, motion.y, motion.z)
	primary_body = plan.body
	last_acceleration = plan.radial.Scale(-plan.speed * plan.speed / plan.radius)
	check_collisions()
	if(position.DistanceTo(next) > 0.001)
		disengage_autopilot()

/datum/orbital_object/shuttle/predict_path(steps = ORBITAL_PREDICTION_STEPS, step_seconds = ORBITAL_PREDICTION_STEP_SECONDS)
	var/datum/shuttle_orbit/plan = flight_orbit
	if(!plan?.radial || QDELETED(plan.body))
		return ..()
	var/list/path = list()
	var/datum/orbital_object/planet/planet = plan.body
	for(var/i in 1 to steps)
		var/time_ahead = i * step_seconds
		var/datum/orbital_vector/centre = istype(planet) ? planet.orbit_position(time_ahead) : plan.body.position
		var/datum/orbital_vector/point = centre.Add(plan.radial_after(time_ahead).ScaleSelf(plan.radius))
		path += list(round(point.x, 0.01), round(point.y, 0.01), round(point.z, 0.01))
	return path

#undef ORBITAL_CAPTURE_DISTANCE
#undef ORBITAL_CAPTURE_SPEED
