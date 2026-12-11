/**
 * Supercruise physics self checks.
 *
 * Run from the debug verb rather than the unit test framework so the branch
 * stays buildable on servers that do not compile unit tests.
 */

/client/proc/orbital_run_physics_tests()
	set name = "Orbital: Run Physics Tests"
	set category = "Debug"
	set desc = "Runs the supercruise physics self checks and reports results."

	if(!check_rights(R_DEBUG))
		return

	var/list/results = list()
	results += orbital_test_no_force()
	results += orbital_test_constant_acceleration()
	results += orbital_test_circular_orbit()
	results += orbital_test_stopping_distance()
	results += orbital_test_planet_rail_velocity()
	results += orbital_test_approach_profile()
	to_chat(src, results.Join("<br>"))

/// An object with no gravity source must keep its velocity exactly.
/proc/orbital_test_no_force()
	var/datum/orbital_object/probe = new(0, 0, 0)
	probe.ignore_gravity = TRUE
	probe.velocity.Set(5, 0, 0)
	for(var/i in 1 to 100)
		probe.physics_step(ORBITAL_PHYSICS_STEP)
	var/expected_x = 5 * 100 * ORBITAL_PHYSICS_STEP
	var/passed = abs(probe.position.x - expected_x) < 0.001 && abs(probe.velocity.x - 5) < 0.001
	var/report = "no force: [passed ? "PASS" : "FAIL"] (x [round(probe.position.x, 0.001)], expected [expected_x])"
	qdel(probe)
	return report

/// Constant acceleration must reproduce v = a t within the Euler error bound.
/proc/orbital_test_constant_acceleration()
	var/datum/orbital_object/probe = new(0, 0, 0)
	probe.ignore_gravity = TRUE
	var/acceleration = 2
	var/steps = 50
	for(var/i in 1 to steps)
		probe.velocity.x += acceleration * ORBITAL_PHYSICS_STEP
		probe.physics_step(ORBITAL_PHYSICS_STEP)
	var/elapsed = steps * ORBITAL_PHYSICS_STEP
	var/expected_v = acceleration * elapsed
	var/passed = abs(probe.velocity.x - expected_v) < 0.001
	var/report = "constant acceleration: [passed ? "PASS" : "FAIL"] (v [round(probe.velocity.x, 0.001)], expected [expected_v])"
	qdel(probe)
	return report

/// A circular orbit must hold its radius within 5% over a full revolution.
/proc/orbital_test_circular_orbit()
	var/datum/overmap_star_system/test_system = new("physics_test", "Physics Test", "Scratch system for self checks.")
	var/datum/orbital_object/star/anchor = new(0, 0, 0, "Test Anchor", test_system)
	var/orbit_radius = 200
	var/datum/orbital_object/probe = new(orbit_radius, 0, 0, test_system)
	probe.velocity.Set(0, orbital_circular_speed(anchor, orbit_radius), 0)

	var/period = 2 * PI * sqrt((orbit_radius ** 3) / anchor.get_gravitational_parameter())
	var/steps = round(period / ORBITAL_PHYSICS_STEP)
	var/min_radius = orbit_radius
	var/max_radius = orbit_radius
	for(var/i in 1 to steps)
		probe.physics_step(ORBITAL_PHYSICS_STEP)
		var/current_radius = probe.position.DistanceTo(anchor.position)
		min_radius = min(min_radius, current_radius)
		max_radius = max(max_radius, current_radius)

	var/drift = max(abs(max_radius - orbit_radius), abs(orbit_radius - min_radius)) / orbit_radius
	var/passed = drift < 0.05
	var/report = "circular orbit: [passed ? "PASS" : "FAIL"] (radius drift [round(drift * 100, 0.1)]%, period [round(period, 0.1)]s)"
	qdel(test_system)
	return report

/// Stopping distance must be consistent with actually braking from that speed.
/proc/orbital_test_stopping_distance()
	var/speed = 60
	var/braking = 30
	var/analytic = ((speed * speed) / (2 * braking)) * ORBITAL_BRAKE_SAFETY

	var/simulated_distance = 0
	var/simulated_speed = speed
	while(simulated_speed > 0)
		simulated_speed = max(simulated_speed - braking * ORBITAL_PHYSICS_STEP, 0)
		simulated_distance += simulated_speed * ORBITAL_PHYSICS_STEP

	var/passed = simulated_distance <= analytic
	return "stopping distance: [passed ? "PASS" : "FAIL"] (needs [round(simulated_distance, 0.1)] ou, budget [round(analytic, 0.1)] ou)"

/// A body on rails must report the velocity its position actually changes with.
/proc/orbital_test_planet_rail_velocity()
	var/datum/overmap_star_system/test_system = new("rail_test", "Rail Test", "Scratch system for self checks.")
	var/datum/orbital_object/star/anchor = new(0, 0, 0, "Test Anchor", test_system)
	var/datum/orbital_object/planet/probe = new(0, 0, 0, "Test Planet", /datum/orbital_object/planet/rocky, test_system)
	// A tilted, rotated orbit exercises every term of the rail equations.
	probe.setup_orbit(anchor, 500, 25, 120, 0.5, 200)
	var/datum/orbital_vector/start = probe.position.Copy()
	var/datum/orbital_vector/start_velocity = probe.velocity.Copy()
	var/interval = 0.5
	probe.process(interval)
	var/datum/orbital_vector/travelled = probe.position.Subtract(start)
	// The mean of both end velocities stands for the middle of the interval.
	var/datum/orbital_vector/velocity_sum = start_velocity.Add(probe.velocity)
	var/datum/orbital_vector/expected = velocity_sum.Scale(0.5 * interval)
	var/datum/orbital_vector/residual = travelled.Subtract(expected)
	var/error = residual.Length() / interval
	var/passed = error < 0.01
	var/report = "planet rail velocity: [passed ? "PASS" : "FAIL"] (error [round(error, 0.001)] ou/s)"
	qdel(test_system)
	return report

/**
 * The autopilot's approach profile, flown in one dimension with the same
 * control law and update rate as the shuttle. It has to stop on the goal
 * without ever crossing it, for weak engines as well as strong ones.
 */
/proc/orbital_test_approach_profile()
	var/passed = TRUE
	var/worst = ""
	for(var/list/scenario as anything in list(list(30, 500), list(5, 500), list(60, 80), list(30, 20)))
		var/acceleration = scenario[1]
		var/braking = acceleration / ORBITAL_BRAKE_SAFETY
		var/cruise = 150 * ORBITAL_AUTOPILOT_CRUISE_FRACTION
		var/remaining = scenario[2]
		var/closing_speed = 0
		var/command = 0
		var/nearest = remaining
		// Sixty seconds, guidance on every other physics step.
		for(var/step in 0 to 599)
			if(step % 2 == 0)
				var/desired_speed = orbital_approach_speed(remaining, braking, cruise)
				var/deceleration = orbital_approach_deceleration(remaining, braking, cruise)
				command = clamp((desired_speed - closing_speed) / ORBITAL_AUTOPILOT_VELOCITY_TIME - deceleration, -acceleration, acceleration)
			closing_speed += command * ORBITAL_PHYSICS_STEP
			remaining -= closing_speed * ORBITAL_PHYSICS_STEP
			nearest = min(nearest, remaining)
		if(nearest < -1 || abs(remaining) > 1 || abs(closing_speed) > 1)
			passed = FALSE
			worst = " (a [acceleration] from [scenario[2]] ou: ended [round(remaining, 0.01)] ou at [round(closing_speed, 0.01)] ou/s, nearest [round(nearest, 0.01)])"
	return "approach profile: [passed ? "PASS" : "FAIL"][worst]"
