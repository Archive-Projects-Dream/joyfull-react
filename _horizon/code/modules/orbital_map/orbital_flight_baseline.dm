#ifdef ORBITAL_FLIGHT_BASELINE
// Standalone runner only. See _horizon/tools/orbital/run_baseline.ps1.
// Supply repeatable hardware inputs to the real acceleration, guidance and physics code.
/datum/orbital_object/shuttle/flight_probe
	var/full_power_seconds = 0
	var/installed_pods = 1

/datum/orbital_object/shuttle/flight_probe/get_rcs_module_count(list/ready)
	return installed_pods

/datum/orbital_object/shuttle/flight_probe/turn_acceleration(datum/orbital_vector/axis, both_directions = FALSE, list/ready)
	return angular_acceleration * get_rcs_module_scale()

/// The separate hardware fixtures exercise nozzle allocation. Keep this
/// ideal actuator for the original navigation and timestep comparisons.
/datum/orbital_object/shuttle/flight_probe/fire_rcs(dt, datum/orbital_vector/turn, datum/orbital_vector/translation, list/ready)
	if(turn)
		angular_velocity.AddSelf(turn)
	if(translation)
		velocity.AddSelf(translation)

/datum/orbital_object/shuttle/flight_probe/get_ship_turf_count()
	return 100

/datum/orbital_object/shuttle/flight_probe/get_engine_thrust(power_percent = 100, burn_seconds = 0)
	full_power_seconds += burn_seconds * power_percent / 100
	return list(4, 4 * power_percent / 100, 0)

/// Mirror the console's setTargetCoords and setAutopilotMode for a point.
/datum/orbital_flight_baseline/proc/set_course(datum/orbital_object/shuttle/ship, x, y, z)
	ship.set_pending_position(x, y, z)
	ship.has_target_position = TRUE
	ship.has_pending_target = FALSE
	ship.autopilot_mode = AUTOPILOT_TRAVEL

/// Advance the world.time gates on simulated time. Yielding between steps
/// to keep BYOND responsive must not change the timing of either command.
/datum/orbital_flight_baseline/proc/schedule(datum/orbital_object/shuttle/ship, step_index)
	var/elapsed_ds = round(step_index * ORBITAL_PHYSICS_STEP * 10, 1)
	ship.last_guidance_time = world.time - (elapsed_ds % ORBITAL_GUIDANCE_INTERVAL ? 0 : ORBITAL_GUIDANCE_INTERVAL)
	ship.last_prediction_time = world.time - (elapsed_ds % ORBITAL_PREDICTION_INTERVAL ? 0 : ORBITAL_PREDICTION_INTERVAL)

/datum/orbital_flight_baseline
	var/list/checks = list()
	var/list/failures = list()
	var/list/hardware_routes = list()

/datum/orbital_flight_baseline/proc/check(label, passed)
	checks += label
	if(!passed)
		failures += label

/datum/orbital_flight_baseline/proc/measure_flight()
	var/datum/overmap_star_system/scratch = new(SSsupercruise.default_system_id, "Baseline", "Self checks")
	for(var/result in list(orbital_test_no_force(), orbital_test_constant_acceleration(), orbital_test_circular_orbit(), orbital_test_stopping_distance()))
		check(result, findtext(result, "PASS"))
	qdel(scratch)

	var/list/report = list(
		"step_s" = ORBITAL_PHYSICS_STEP,
		"subsystem_wait_ds" = SSsupercruise.wait,
		"guidance_ds" = ORBITAL_GUIDANCE_INTERVAL,
		"prediction_ds" = ORBITAL_PREDICTION_INTERVAL,
		"gravity_constant" = ORBITAL_G,
		"rotation" = test_rotation(),
		"hardware_routes" = hardware_routes,
		"controls" = controls(),
		"travel" = test_travel_plan(),
		"gravity" = gravity(),
		"maneuvers" = maneuvers(),
		"orbits" = test_orbit_orders(),
		"sensors" = test_sensor_contacts(),
		"routes" = list(
			route("station_coordinates", 365, -70, 70, 98, 484, -44),
			route("station_coordinates_with_star", 365, -70, 70, 98, 484, -44, TRUE),
			route("medium", 0, 0, 0, 1912, 0, 0),
			route("long", 0, 0, 0, 4178, 0, 0),
		),
		"loads" = list(),
	)
	for(var/count in list(10, 30, 50, 100))
		report["loads"] += list(benchmark(count))
	check("scratch systems released", !length(SSsupercruise.star_systems))
	check("no runtime errors", !GLOB.total_runtimes)
	report["checks"] = checks
	report["failures"] = failures
	return report

/datum/orbital_flight_baseline/proc/controls()
	var/datum/overmap_star_system/system = new("controls", "Controls", "Empty space")
	var/datum/orbital_object/shuttle/ship = new(99, 0, 0, system)
	var/start_key = system.get_grid_key(99, 0, 0)
	ship.velocity.Set(5, -3, 2)
	var/datum/orbital_vector/initial_velocity = ship.velocity.Copy()
	ship.rotating_left = TRUE
	for(var/i in 1 to round(10 / ORBITAL_PHYSICS_STEP))
		schedule(ship, i - 1)
		ship.process(ORBITAL_PHYSICS_STEP)
		if(i == round(1 / ORBITAL_PHYSICS_STEP))
			ship.rotating_left = FALSE
	var/datum/orbital_vector/expected = new(149, -30, 20)
	check("3D drift through manual turn", ship.position.DistanceTo(expected) < 0.01 && ship.velocity.DistanceTo(initial_velocity) < 0.001)
	check("grid follows ship", !system.spatial_grid[start_key] && (ship in system.spatial_grid[system.get_grid_key(ship.position.x, ship.position.y, ship.position.z)]))
	check("bounded history", length(ship.position_history) == ship.max_history)
	var/datum/orbital_vector/before = ship.position.Copy()
	var/list/path = ship.predict_path()
	check("prediction preserves flight state", length(path) == ORBITAL_PREDICTION_STEPS * 3 && !ship.position.DistanceTo(before) && !ship.velocity.DistanceTo(initial_velocity))

	set_course(ship, 500, 0, 0)
	ship.thrust_power = 100
	schedule(ship, 0)
	ship.process(ORBITAL_PHYSICS_STEP)
	check("no engine preserves course without thrust", ship.autopilot_phase == ORBITAL_PHASE_NO_THRUST && ship.has_target_position && ship.autopilot_mode == AUTOPILOT_TRAVEL && !ship.thrust_power && !ship.velocity.DistanceTo(initial_velocity))
	ship.clear_pending_target()
	check("cancel clears plan", ship.autopilot_mode == AUTOPILOT_OFF && !ship.has_pending_target && !ship.has_target_position)

	// Observations, not pass criteria. The rework is expected to change these.
	var/list/data = list("rcs_modules" = ship.get_rcs_module_count(), "manual_yaw_1s_deg" = ship.heading)
	ship.velocity.Set(0, 5, 0)
	ship.set_sas_mode(SAS_PROGRADE)
	for(var/i in 1 to round(1 / ORBITAL_PHYSICS_STEP))
		ship.process(ORBITAL_PHYSICS_STEP)
	data["sas_yaw_from_x_to_y_1s_deg"] = ship.heading
	ship.set_sas_mode(SAS_OFF)
	ship.rcs_mode = RCS_TRANSLATE
	ship.rcs_power = 10
	ship.rcs_strafe.Set(1, 0, 0)
	data["right_delta_v"] = list()
	for(var/yaw in list(0, 90, 180, 270))
		ship.attitude.set_rotation(cos(yaw / 2), 0, 0, sin(yaw / 2))
		ship.update_heading()
		ship.velocity.Set(0, 0, 0)
		ship.process(ORBITAL_PHYSICS_STEP)
		data["right_delta_v"]["[yaw]"] = list(ship.velocity.x, ship.velocity.y, ship.velocity.z)
	ship.rcs_mode = RCS_OFF
	ship.velocity.Set(ship.max_speed * 1.2, 0, 0)
	data["overspeed_before"] = ship.velocity.x
	ship.process(ORBITAL_PHYSICS_STEP)
	data["overspeed_after"] = ship.velocity.x
	check("overspeed persists without thrust", ship.velocity.x == data["overspeed_before"])
	qdel(system)
	return data

/datum/orbital_flight_baseline/proc/gravity()
	var/datum/overmap_star_system/system = new("gravity", "Gravity", "Single star and rocky planet")
	var/datum/orbital_object/star/star = new(0, 0, 0, "Sun", system)
	var/datum/orbital_object/planet/rocky/planet = new(1000, 0, 0, "Planet", /datum/orbital_object/planet/rocky, system)
	var/datum/orbital_object/probe = new(365, -70, 70, system)
	var/list/data = list("home_ou_s2" = probe.get_total_acceleration().Length())
	probe.set_position(1000 + planet.soi_radius, 0, 0)
	check("outside capture threshold", probe.resolve_primary_body() == star)
	var/low_radius = planet.get_low_orbit_radius()
	probe.set_position(1000 + low_radius, 0, 0)
	var/datum/orbital_vector/pull = probe.get_total_acceleration()
	data["low_orbit_radius_ou"] = low_radius
	data["low_orbit_ou_s2"] = pull.Length()
	check("planet capture and inward pull", probe.primary_body == planet && pull.x < 0 && !pull.y && !pull.z)
	probe.set_position(1000 + planet.soi_radius, 0, 0)
	check("remain captured at SOI boundary", probe.resolve_primary_body() == planet)
	probe.set_position(1000 + planet.soi_radius * ORBITAL_SOI_EXIT_FACTOR + 1, 0, 0)
	check("release outside SOI", probe.resolve_primary_body() == star)
	qdel(system)
	return data

/// Exercise the actual one-shot stop and orbit commands, including thrust after capture.
/datum/orbital_flight_baseline/proc/maneuvers()
	var/datum/overmap_star_system/system = new("maneuvers", "Maneuvers", "Stop and orbit")
	var/datum/orbital_object/shuttle/flight_probe/ship = new(0, 0, 0, system)
	ship.velocity.Set(60, 0, 0)
	var/list/data = list("brake_budget_ou" = ship.get_stopping_distance(60))
	ship.command_full_stop()
	for(var/i in 1 to round(10 / ORBITAL_PHYSICS_STEP))
		schedule(ship, i - 1)
		ship.process(ORBITAL_PHYSICS_STEP)
	data["stop_speed_10s_ou_s"] = ship.velocity.Length()
	data["stop_power_10s_pct"] = ship.thrust_power
	check("full stop ends burn", ship.velocity.Length() <= ORBITAL_ARRIVAL_VELOCITY_TOLERANCE && !ship.thrust_power)
	ship.kill_thrust()
	var/burn = ship.full_power_seconds
	ship.process(ORBITAL_PHYSICS_STEP)
	check("kill thrust stops burn", burn > 0 && ship.full_power_seconds == burn)
	qdel(ship)

	system.central_star = new(0, 0, 0, "Sun", system)
	var/orbit_radius = 200
	ship = new(orbit_radius, 0, 0, system)
	ship.velocity.Set(0, -orbital_circular_speed(system.central_star, orbit_radius), 0)
	ship.target_object_id = system.central_star.unique_id
	ship.target_orbit_radius = orbit_radius
	ship.autopilot_mode = AUTOPILOT_ORBIT
	var/max_error = 0
	for(var/i in 1 to round(60 / ORBITAL_PHYSICS_STEP))
		schedule(ship, i - 1)
		system.process_objects(ORBITAL_PHYSICS_STEP)
		max_error = max(max_error, abs(ship.position.Length() - orbit_radius))
	data["orbit_60s_full_power_s"] = ship.full_power_seconds
	data["orbit_60s_max_error_ou"] = max_error
	check("circular entry needs no maintenance burns", ship.flight_orbit?.radial && !ship.full_power_seconds && max_error < 0.001)
	qdel(system.central_star)
	schedule(ship, 0)
	ship.process(ORBITAL_PHYSICS_STEP)
	check("lost target cancels guidance", ship.autopilot_mode == AUTOPILOT_OFF && !ship.thrust_power)
	qdel(system)
	return data

/datum/orbital_flight_baseline/proc/test_orbit_orders()
	var/datum/overmap_star_system/system = new("orbits", "Orbit", "Orbit orders")
	var/datum/orbital_object/planet/rocky/planet = new(0, 0, 0, "Planet", /datum/orbital_object/planet/rocky, system)
	var/datum/orbital_object/shuttle/flight_probe/ship = new(0, 0, 400, system)
	var/dt = ORBITAL_PHYSICS_STEP
	var/list/results = list()
	check("invalid orbit arguments leave flight unchanged", !ship.begin_orbit(ship, 100) && !ship.begin_orbit(planet, null) && !ship.begin_orbit(planet, 100, 91) && !ship.begin_orbit(planet, 100, 0, 0) && !ship.flight_orbit)
	ship.begin_orbit(planet, 1000)
	check("orbit radius is bounded by sphere", ship.flight_orbit.radius == planet.get_max_orbit_radius())
	ship.begin_orbit(planet, 1)
	check("low orbit clears planet and remains in landing range", ship.flight_orbit.radius == planet.get_low_orbit_radius() && ship.flight_orbit.radius <= planet.get_landing_range())
	ship.acceleration = 0
	ship.handle_autopilot()
	check("unpowered approach cannot acquire orbit", ship.autopilot_phase == ORBITAL_PHASE_NO_THRUST && !ship.flight_orbit.radial)
	ship.acceleration = initial(ship.acceleration)
	for(var/list/order as anything in list(list(78, 0, -1), list(125, 0, -1), list(125, 0, 1), list(95, 90, 1), list(78, -45, -1)))
		var/datum/orbital_vector/entry_velocity = ship.velocity.Copy()
		var/datum/orbital_vector/entry_position = ship.position.Copy()
		var/burn = ship.full_power_seconds
		ship.begin_orbit(planet, order[1], order[2], order[3])
		var/label = "[order[1]] ou [order[2]] degrees sign [order[3]]"
		check("[label] new orbit order preserves momentum and position", !ship.flight_orbit.radial && !entry_velocity.DistanceTo(ship.velocity) && !entry_position.DistanceTo(ship.position))
		var/elapsed = 0
		for(var/i in 1 to 1500)
			schedule(ship, i - 1)
			system.process_objects(dt)
			elapsed = i * dt
			if(ship.flight_orbit?.radial)
				break
		results += list(list("order" = label, "seconds" = elapsed, "phase" = ship.autopilot_phase, "radius" = ship.position.Length(), "speed" = ship.velocity.Length(), "burn" = ship.full_power_seconds - burn))
		check("[label] paid capture", ship.flight_orbit?.radial && abs(ship.position.Length() - order[1]) < 0.005 && ship.full_power_seconds > burn)
	ship.set_throttle(50)
	check("manual throttle cancels orbit", !ship.flight_orbit && ship.autopilot_mode == AUTOPILOT_OFF && ship.thrust_power == 50)
	ship.begin_orbit(planet, 100)
	ship.adjust_altitude(1)
	check("translation cancels orbit order", !ship.flight_orbit && ship.altitude_impulse == 1)
	ship.begin_orbit(planet, 100)
	ship.reset_flight_state()
	check("docking clears the orbit", !ship.flight_orbit && ship.autopilot_mode == AUTOPILOT_OFF)
	qdel(system)
	return results

/datum/orbital_flight_baseline/proc/test_travel_plan()
	var/datum/overmap_star_system/system = new("travel_plan", "Travel", "Adaptive braking")
	var/datum/orbital_object/shuttle/flight_probe/ship = new(0, 0, 0, system)
	set_course(ship, 5000, 0, 0)
	ship.velocity.Set(60, 0, 0)
	ship.handle_autopilot()
	var/weak_time = ship.travel_turn_seconds
	var/weak_stop = ship.travel_stop_distance
	ship.installed_pods = 4
	ship.handle_autopilot()
	check("more jets reduce flip time and distance", ship.travel_turn_seconds < weak_time && ship.travel_stop_distance < weak_stop)
	var/strong_stop = ship.travel_stop_distance
	ship.acceleration *= 0.5
	ship.handle_autopilot()
	check("thrust loss extends braking distance", ship.travel_stop_distance > strong_stop)
	ship.installed_pods = 0
	ship.handle_autopilot()
	ship.process(ORBITAL_PHYSICS_STEP)
	check("dry navigation cuts thrust and preserves the plan", ship.autopilot_phase == ORBITAL_PHASE_NO_RCS && ship.has_target_position && ship.velocity.x == 60 && !ship.full_power_seconds)
	ship.installed_pods = 1
	ship.handle_autopilot()
	check("restored pods allow the outward burn", ship.thrust_power > 0)
	ship.acceleration = 0
	ship.handle_autopilot()
	check("power loss pauses travel without clearing destination", ship.autopilot_phase == ORBITAL_PHASE_NO_THRUST && !ship.thrust_power && ship.has_target_position)
	ship.acceleration = 30
	ship.handle_autopilot()
	check("power recovery recalculates the plan", ship.thrust_power > 0 && abs(ship.travel_stop_distance - weak_stop) < 0.01)
	ship.kill_thrust()
	check("cancel discards flip plan", !ship.thrust_power && !ship.steering_target && isnull(ship.travel_turn_seconds))
	qdel(ship)

	ship = new(0, 0, 0, system)
	var/datum/orbital_object/target = new(600, -180, 90, system)
	target.velocity.Set(5, 3, -1)
	ship.velocity.Set(0, 7, -3)
	ship.target_object_id = target.unique_id
	ship.autopilot_mode = AUTOPILOT_TRAVEL
	ship.target_orbit_radius = 150
	for(var/i in 1 to 1200)
		schedule(ship, i - 1)
		system.process_objects(ORBITAL_PHYSICS_STEP)
		if(ship.autopilot_mode == AUTOPILOT_HOLD)
			break
	check("moving contact captured in its own frame", ship.autopilot_mode == AUTOPILOT_HOLD && ship.velocity.DistanceTo(target.velocity) <= ORBITAL_ARRIVAL_VELOCITY_TOLERANCE && ship.position.DistanceTo(target.position) <= ORBITAL_ARRIVAL_POSITION_TOLERANCE && !ship.target_orbit_radius)
	qdel(ship)
	qdel(target)

	ship = new(0, 0, 0, system)
	set_course(ship, 9, 0, 0)
	for(var/i in 1 to 150)
		schedule(ship, i - 1)
		ship.process(ORBITAL_PHYSICS_STEP)
	check("short RCS trim settles without main engine cycles", ship.autopilot_mode == AUTOPILOT_HOLD && !ship.full_power_seconds && ship.velocity.Length() <= ORBITAL_ARRIVAL_VELOCITY_TOLERANCE)
	qdel(ship)

	// Too fast to stop before passing the waypoint. Brake physically, then
	// reacquire it. At no point may proximity alone declare a successful stop.
	ship = new(0, 0, 0, system)
	ship.velocity.Set(60, 0, 0)
	set_course(ship, 55, 0, 0)
	var/passed_fast = FALSE
	for(var/i in 1 to 1200)
		schedule(ship, i - 1)
		ship.process(ORBITAL_PHYSICS_STEP)
		if(ship.position.x > 55 && ship.velocity.x > 50 && ship.autopilot_mode == AUTOPILOT_TRAVEL)
			passed_fast = TRUE
		if(ship.autopilot_mode == AUTOPILOT_HOLD)
			break
	check("late course reacquires after an unavoidable overshoot", passed_fast && ship.autopilot_mode == AUTOPILOT_HOLD && ship.velocity.Length() <= ORBITAL_ARRIVAL_VELOCITY_TOLERANCE && ship.position.DistanceTo(ship.target_pos) <= ORBITAL_ARRIVAL_POSITION_TOLERANCE)
	qdel(system)
	return list("one_pod_turn_s" = weak_time, "one_pod_stop_ou" = weak_stop, "four_pod_stop_ou" = strong_stop)

/// Record both the controller's decision and the first physically settled arrival.
/datum/orbital_flight_baseline/proc/route(label, start_x, start_y, start_z, end_x, end_y, end_z, with_star = FALSE)
	var/datum/overmap_star_system/system = new("route", "Route", label)
	if(with_star)
		system.central_star = new(0, 0, 0, "Sun", system)
	var/datum/orbital_object/shuttle/flight_probe/ship = new(start_x, start_y, start_z, system)
	set_course(ship, end_x, end_y, end_z)
	var/start_distance = ship.position.DistanceTo(ship.target_pos)
	var/list/data = list("name" = label, "distance_ou" = start_distance, "acceleration_ou_s2" = ship.get_thrust_acceleration())
	var/peak_speed = 0
	var/stable_steps = 0
	var/required_steps = round(2 / ORBITAL_PHYSICS_STEP)
	for(var/i in 1 to round(600 / ORBITAL_PHYSICS_STEP))
		schedule(ship, i - 1)
		system.process_objects(ORBITAL_PHYSICS_STEP)
		var/elapsed = i * ORBITAL_PHYSICS_STEP
		var/distance = ship.position.DistanceTo(ship.target_pos)
		var/speed = ship.velocity.Length()
		peak_speed = max(peak_speed, speed)
		if(ship.autopilot_phase == ORBITAL_PHASE_TURN && isnull(data["flip_s"]))
			data["flip_s"] = elapsed
			data["flip_range_ou"] = distance
		if(ship.autopilot_phase == ORBITAL_PHASE_BRAKE && ship.applied_power > 0 && isnull(data["brake_s"]))
			data["brake_s"] = elapsed
		if(isnull(data["hold_s"]) && ship.autopilot_mode == AUTOPILOT_HOLD)
			data["hold_s"] = elapsed
			data["hold_speed_ou_s"] = speed
		if(distance <= ORBITAL_ARRIVAL_POSITION_TOLERANCE && speed <= ORBITAL_ARRIVAL_VELOCITY_TOLERANCE)
			stable_steps++
			if(stable_steps >= required_steps)
				data["settled_s"] = (i - required_steps + 1) * ORBITAL_PHYSICS_STEP
				break
		else
			stable_steps = 0
		if(i % 300 == 0)
			sleep(world.tick_lag)
	data["peak_speed_ou_s"] = peak_speed
	data["full_power_s"] = ship.full_power_seconds
	data["end_distance_ou"] = ship.position.DistanceTo(ship.target_pos)
	data["end_speed_ou_s"] = ship.velocity.Length()
	check("[label] powered approach", ship.full_power_seconds > 0 && data["end_distance_ou"] < start_distance)
	check("[label] coasting turn precedes braking", data["flip_s"] > 0 && data["brake_s"] > data["flip_s"])
	check("[label] settled within observation window", !isnull(data["settled_s"]))
	qdel(system)
	return data

/// Measure only the real process_objects() and snapshot paths, excluding test setup.
/datum/orbital_flight_baseline/proc/benchmark(count)
	var/datum/overmap_star_system/system = new("load", "Load", "Parallel courses")
	system.central_star = new(0, 0, 0, "Sun", system)
	for(var/i in 1 to 8)
		var/datum/orbital_object/planet/rocky/planet = new(0, 0, 0, "Planet [i]", /datum/orbital_object/planet/rocky, system)
		planet.setup_orbit(system.central_star, 700 + i * 150, 5 * i, 10 * i, 0.05, 45 * i)
	var/list/ships = list()
	for(var/i in 1 to count)
		var/datum/orbital_object/shuttle/flight_probe/ship = new(2500, 30 * i, 0, system)
		set_course(ship, 6678, 30 * i, 0)
		ships += ship

	var/total_us = 0
	var/peak_us = 0
	var/map_us = 0
	var/map_bytes = 0
	var/snapshots = 0
	var/complete_snapshots = 0
	var/sensor_us = 0
	var/sensor_bytes = 0
	var/sensor_snapshots = 0
	var/datum/orbital_object/shuttle/viewer = ships[1]
	var/warmup_steps = 50
	var/steps = 100
	for(var/i in 1 to warmup_steps + steps)
		for(var/datum/orbital_object/shuttle/ship as anything in ships)
			schedule(ship, i - 1)
		rustg_time_reset("flight")
		system.process_objects(ORBITAL_PHYSICS_STEP)
		var/cost_us = rustg_time_microseconds("flight")
		if(i > warmup_steps)
			total_us += cost_us
			peak_us = max(peak_us, cost_us)
			if(i % 10 == 0)
				rustg_time_reset("flight")
				var/list/map = system.get_map_data(full_snapshot = TRUE)
				var/payload = json_encode(map)
				map_us += rustg_time_microseconds("flight")
				map_bytes += length(payload)
				snapshots++
				if(length(map["map_objects"]) == count + 9)
					complete_snapshots++
				// The formation starts 30 ou apart along Y. Use actual
				// positions after guidance to check the filtered snapshot.
				rustg_time_reset("flight")
				var/list/observed = system.get_map_data(viewer)
				var/observed_payload = json_encode(observed)
				sensor_us += rustg_time_microseconds("flight")
				sensor_bytes += length(observed_payload)
				var/expected = 9
				for(var/datum/orbital_object/shuttle/other as anything in ships)
					if(viewer.position.DistanceTo(other.position) <= ORBITAL_SENSOR_RANGE)
						expected++
				if(length(observed["map_objects"]) == expected)
					sensor_snapshots++
		if(TICK_USAGE_REAL > 70)
			sleep(world.tick_lag)
	check("[count] ships timing and snapshots", total_us > 0 && map_us > 0 && complete_snapshots == 10)
	check("[count] ships filtered snapshots", sensor_us > 0 && sensor_snapshots == 10)
	qdel(system)
	return list(
		"ships" = count, "steps" = steps,
		"step_mean_ms" = total_us / steps / 1000, "step_max_ms" = peak_us / 1000,
		"snapshot_mean_ms" = map_us / snapshots / 1000, "snapshot_bytes" = round(map_bytes / snapshots),
		"sensor_mean_ms" = sensor_us / snapshots / 1000, "sensor_bytes" = round(sensor_bytes / snapshots),
	)
#endif
