/**
 * # Orbital physics core
 *
 * Everything that moves a body lives here. No UI, no shuttle specifics, no
 * timers: one function takes a time step and advances the state.
 *
 * Model: one dominant gravity source per object (patched spheres of
 * influence), semi-implicit Euler integration, fixed time step. Celestial
 * bodies are kinematic and override process() instead.
 */

/datum/orbital_object
	/// Body whose sphere of influence we are currently inside. Cached between
	/// ticks so the hysteresis has something to compare against.
	var/datum/orbital_object/primary_body = null
	/// Cached acceleration from the last physics step, in ou/s^2. Debug only.
	var/datum/orbital_vector/last_acceleration = null

/// Standard gravitational parameter of this body, ou^3/s^2.
/datum/orbital_object/proc/get_gravitational_parameter()
	return ORBITAL_MU(mass)

/**
 * Radius of this body's sphere of influence in ou. Zero means the body never
 * captures anything, which is the right answer for ships and stations.
 */
/datum/orbital_object/proc/get_soi_radius()
	return 0

/// A star owns everything in its system that no planet has captured.
/datum/orbital_object/star/get_soi_radius()
	return INFINITY

/datum/orbital_object/planet/get_soi_radius()
	return soi_radius

/**
 * Radius of the hull a ship collides with, in ou. Zero means the object cannot
 * be collided with: stations are docked to, not flown into.
 */
/datum/orbital_object/proc/get_collision_radius()
	return 0

/datum/orbital_object/planet/get_collision_radius()
	return radius + 5

/datum/orbital_object/star/get_collision_radius()
	return collision_radius || radius

/**
 * Picks the body whose sphere of influence we are in.
 *
 * Capture happens below ORBITAL_SOI_ENTER_FACTOR of the radius and release
 * above ORBITAL_SOI_EXIT_FACTOR, so an object skimming the boundary does not
 * change parent every tick. The smallest qualifying sphere wins: a moon beats
 * its planet, a planet beats the star.
 *
 * Positions are global, so changing parent changes nothing about position or
 * velocity. That is what makes the patch seamless.
 */
/datum/orbital_object/proc/resolve_primary_body()
	if(!star_system)
		primary_body = null
		return null

	var/datum/orbital_object/best = null
	var/best_soi = INFINITY

	for(var/datum/orbital_object/body as anything in star_system.orbital_objects)
		if(body == src || QDELETED(body) || !body.mass)
			continue
		var/soi = body.get_soi_radius()
		if(soi <= 0)
			continue
		if(soi >= INFINITY)
			// The star is the fallback, never a positive capture candidate.
			if(!best)
				best = body
				best_soi = INFINITY
			continue
		var/distance = position.DistanceTo(body.position)
		// Staying captured is easier than being captured.
		var/threshold = (body == primary_body) ? soi * ORBITAL_SOI_EXIT_FACTOR : soi * ORBITAL_SOI_ENTER_FACTOR
		if(distance > threshold)
			continue
		if(soi < best_soi)
			best = body
			best_soi = soi

	if(best != primary_body && best && primary_body && !QDELETED(primary_body))
		log_world("ORBITAL: [name] SOI change [primary_body.name] -> [best.name]")
	primary_body = best
	return best

/**
 * Gravitational acceleration this object feels from body, in ou/s^2.
 * Returns a fresh vector, zero when the pull is negligible.
 */
/datum/orbital_object/proc/get_gravity_acceleration(datum/orbital_object/body)
	if(!body || QDELETED(body) || !body.mass)
		return new /datum/orbital_vector()

	var/datum/orbital_vector/delta = body.position.Subtract(position)
	var/distance = max(delta.Length(), ORBITAL_MIN_GRAVITY_DISTANCE)
	var/magnitude = body.get_gravitational_parameter() / (distance * distance)
	if(magnitude < ORBITAL_MIN_GRAVITY_ACCEL)
		return new /datum/orbital_vector()
	return delta.GetNormalized().ScaleSelf(magnitude)

/**
 * Total acceleration acting on this object this step. Base implementation is
 * gravity from the dominant body only; the shuttle adds engine thrust through
 * its own pipeline before the integrator runs.
 *
 * Note what is NOT here any more: the old code summed the dominant body plus a
 * hard coded 5% of the star and cut gravity off entirely past 1000 ou, which
 * put a step discontinuity in the acceleration field. One source, continuous
 * everywhere inside the sphere, is both cheaper and stable.
 */
/datum/orbital_object/proc/get_total_acceleration()
	if(ignore_gravity)
		return new /datum/orbital_vector()
	var/datum/orbital_object/body = resolve_primary_body()
	if(!body)
		return new /datum/orbital_vector()
	return get_gravity_acceleration(body)

/**
 * Advances this object by one fixed physics step.
 *
 * Semi-implicit (symplectic) Euler: velocity is updated from the acceleration
 * first, then position from the NEW velocity. That ordering is what keeps a
 * circular orbit from spiralling the way plain Euler does.
 */
/datum/orbital_object/proc/physics_step(delta_time)
	var/datum/orbital_vector/acceleration = get_total_acceleration()
	last_acceleration = acceleration.Copy()

	velocity.AddSelf(acceleration.Scale(delta_time))

	var/old_x = position.x
	var/old_y = position.y
	var/old_z = position.z
	position.AddSelf(velocity.Scale(delta_time))

	if(star_system)
		star_system.on_body_moved(src, old_x, old_y, old_z)
	check_collisions()

/**
 * Forward integrates a copy of the current state and returns a flat list of
 * x, y, z triples: the dotted "where am I going" line on the map.
 *
 * Engines are deliberately ignored, the prediction answers "where does this
 * ship end up if the player does nothing". Gravity sources are sampled at
 * their current positions, which is accurate enough over a minute or two and
 * avoids simulating the whole system forward.
 */
/datum/orbital_object/proc/predict_path(steps = ORBITAL_PREDICTION_STEPS, step_seconds = ORBITAL_PREDICTION_STEP_SECONDS)
	var/list/path = list()
	if(!star_system || static_object)
		return path

	var/sim_x = position.x
	var/sim_y = position.y
	var/sim_z = position.z
	var/sim_vx = velocity.x
	var/sim_vy = velocity.y
	var/sim_vz = velocity.z

	var/datum/orbital_object/body = primary_body || resolve_primary_body()
	var/body_mu = body ? body.get_gravitational_parameter() : 0
	var/body_x = body ? body.position.x : 0
	var/body_y = body ? body.position.y : 0
	var/body_z = body ? body.position.z : 0

	for(var/i in 1 to steps)
		if(body_mu && !ignore_gravity)
			var/dx = body_x - sim_x
			var/dy = body_y - sim_y
			var/dz = body_z - sim_z
			var/distance = max(sqrt(dx * dx + dy * dy + dz * dz), ORBITAL_MIN_GRAVITY_DISTANCE)
			var/magnitude = body_mu / (distance * distance)
			sim_vx += (dx / distance) * magnitude * step_seconds
			sim_vy += (dy / distance) * magnitude * step_seconds
			sim_vz += (dz / distance) * magnitude * step_seconds
		sim_x += sim_vx * step_seconds
		sim_y += sim_vy * step_seconds
		sim_z += sim_vz * step_seconds
		path += list(round(sim_x, 0.01), round(sim_y, 0.01), round(sim_z, 0.01))

	return path

/**
 * Circular orbital speed around body at radius, ou/s. One formula, used by
 * the autopilot and by the console readout, so they can never disagree.
 */
/proc/orbital_circular_speed(datum/orbital_object/body, radius)
	if(!body || radius <= 0)
		return 0
	return sqrt(body.get_gravitational_parameter() / radius)

/**
 * Kinematic angular speed in degrees per second for a body on rails at
 * orbit_radius around parent. Keplerian shape, scaled by
 * ORBITAL_BODY_TIME_SCALE so a revolution takes tens of minutes.
 */
/proc/orbital_rail_angular_speed(datum/orbital_object/parent_body, orbit_radius)
	if(!parent_body || orbit_radius <= 0)
		return 0
	var/mu = parent_body.get_gravitational_parameter()
	if(mu <= 0)
		return 0
	var/angular_rad = sqrt(mu / (orbit_radius * orbit_radius * orbit_radius))
	return angular_rad * (180 / PI) * ORBITAL_BODY_TIME_SCALE
