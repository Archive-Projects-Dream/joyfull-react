#ifdef ORBITAL_FLIGHT_BASELINE
/// The DMM is compiled into the test world. Only its dimensions are needed
/// for the real port bounds calculation, without reloading it from disk.
/datum/map_template/shuttle/flight_bounds/preload_size(path, cache)
	return TRUE

/// The runner compiles each flight template on a separate z-level. Initialize
/// only its real RCS hardware and port areas, without starting a round.
/datum/orbital_flight_baseline/proc/test_pod(datum/overmap_star_system/system)
	// The runner compiles extra maps without starting SSmapping. Dense
	// machines need level traits for navmap and radios need a Z stack.
	if(!SSmapping.z_list)
		SSmapping.z_list = list()
		for(var/z in 1 to world.maxz)
			SSmapping.z_list += new /datum/space_level(z, "Flight fixture [z]")
			SSmapping.ensure_z_level_bookkeeping(z)
	var/obj/docking_port/mobile/remote_port
	var/turf/remote_deck
	var/list/models = list(
		"mining_box",
		"mining_common_meta",
		"mining_common_northstar",
		"mining_delta",
		"mining_freight",
		"mining_kilo",
		"mining_large",
		"mining_nebula",
		"mining_northstar",
		"ship_delta",
	)
	for(var/i in 1 to length(models))
		var/level = world.maxz - length(models) + i
		var/model = models[i]
		var/list/tiles = block(locate(1, 1, level), locate(28, 17, level))
		var/obj/docking_port/mobile/port
		var/obj/machinery/computer/shuttle_flight/helm
		var/list/pods = list()
		var/list/tanks = list()
		var/list/pipes = list()
		var/list/sensors = list()
		for(var/turf/tile as anything in tiles)
			for(var/obj/fixture in tile)
				if(istype(fixture, /obj/docking_port/mobile))
					port = fixture
				else if(istype(fixture, /obj/machinery/computer/shuttle_flight))
					helm = fixture
				else if(istype(fixture, /obj/structure/shuttle_decoration/rcs))
					pods += fixture
				else if(istype(fixture, /obj/machinery/plumbing/input/rcs))
					tanks += fixture
				else if(istype(fixture, /obj/machinery/duct))
					pipes += fixture
				else if(istype(fixture, /obj/machinery/orbital_signal) || istype(fixture, /obj/machinery/exoscanner/shuttle_part/radar_panel))
					sensors += fixture

		var/expected = model == "ship_delta" ? 4 : 2
		check("[model] mapped hardware", port && length(pods) == expected && length(tanks) == expected / 2 && length(pipes))
		if(!port || !length(pods) || !length(tanks) || !length(pipes))
			continue
		for(var/turf/tile as anything in tiles)
			var/area/hull = get_area(tile)
			if(istype(hull, port.area_type))
				port.shuttle_areas[hull] = TRUE
		for(var/obj/fixture as anything in pods + pipes + tanks + sensors)
			if(!(fixture.flags_1 & INITIALIZED_1))
				fixture.Initialize(TRUE)
		for(var/obj/machinery/machine as anything in pipes + tanks + sensors)
			machine.LateInitialize()
		var/datum/orbital_object/shuttle/ship = new(0, 0, 0, system)
		ship.shuttle_port = port
		check("[model] flight console and sensor range", helm && ship.sensor_range() == (model == "ship_delta" ? ORBITAL_RADAR_RANGE : ORBITAL_SENSOR_RANGE))
		var/datum/map_template/shuttle/flight_bounds/bounds = new
		bounds.width = 28
		bounds.height = 17
		bounds.port_x_offset = port.x
		bounds.port_y_offset = port.y
		port.calculate_docking_port_information(bounds)
		if(model == "mining_box" && helm)
			test_radar_hardware(ship, helm)
			remote_port = port
			remote_deck = get_turf(helm)
		if(model == "ship_delta" && helm)
			test_orbital_signals(ship, helm, sensors, remote_port, remote_deck)
		var/datum/orbital_hull/shape = ship.get_hull_geometry()
		check("[model] measured footprint", shape.mass > 0 && shape.inertia > 0)
		var/list/engines = list()
		for(var/turf/tile as anything in tiles)
			for(var/obj/machinery/power/shuttle_engine/engine in tile)
				if(!engine.engine_power)
					continue
				engines += engine
				var/exhaust = engine.orbital_exhaust()
				check("[model] engine [engine.x],[engine.y] exhaust clear", shape.clear_exhaust(port, engine, exhaust))
				check("[model] engine [engine.x],[engine.y] points forward", shape.reaction(exhaust).x == 1)
		var/obj/machinery/plumbing/input/rcs/tank = tanks[1]
		var/obj/structure/shuttle_decoration/rcs/pod = pods[1]
		var/dt = ORBITAL_PHYSICS_STEP
		var/list/telemetry = ship.rcs_telemetry()
		check("[model] one reading per reservoir", telemetry["ready"] == expected && length(telemetry["lines"]) == length(tanks) && telemetry["capacity"] == length(tanks)*400 && telemetry["water"] == telemetry["capacity"])
		check("[model] water reaches all jets", ship.get_rcs_module_count() == expected)
		if(model == "mining_box" || model == "mining_large")
			test_travel_hardware(ship, model, engines, tank)
		if(model == "mining_large")
			test_engine_moments(ship, engines, tank)
		if(model == "mining_box")
			check("box center and inertia", abs(shape.center_x - 3) < 0.001 && abs(shape.center_y - 4) < 0.001 && abs(shape.inertia - 37 / 6) < 0.001)
			test_single_jet(ship, pods, tank)
			test_assisted_water(ship, tank)
		ship.process(dt)
		check("[model] idle and queries consume nothing", tank.reagents.total_volume == tank.buffer)
		ship.toggle_rotate_left(TRUE)
		ship.process(dt)
		var/rate = ship.angular_velocity.z
		check("[model] manual yaw turns the nose without accelerating", ship.heading > 0 && !ship.velocity.Length())
		var/spent = tank.buffer - tank.reagents.total_volume
		check("[model] wet jets produce torque within flow budget", rate > 0 && spent > 0 && spent <= 2 * dt + 0.001)
		check("[model] interior RCS exhaust blocked", !shape.clear_exhaust(port, pod, REVERSE_DIR(pod.dir)))
		pod.set_anchored(FALSE)
		check("[model] unbolted jet offline", ship.get_rcs_module_count() == expected - 1)
		pod.set_anchored(TRUE)
		check("[model] reattached jet online", ship.get_rcs_module_count() == expected)
		var/output_dir = tank.dir
		tank.setDir(REVERSE_DIR(output_dir))
		check("[model] turning tank away disconnects its pair", ship.get_rcs_module_count() == expected - 2)
		tank.setDir(output_dir)
		check("[model] turning tank back reconnects its pair", ship.get_rcs_module_count() == expected)
		tank.reagents.clear_reagents()
		check("[model] empty tank isolates its pair", ship.get_rcs_module_count() == expected - 2)
		if(expected == 2)
			test_water_loss(ship, tank, pod, rate, model)
		else
			ship.process(dt)
			check("[model] second circuit still turns", ship.angular_velocity.z > rate)
		for(var/obj/fixture as anything in pods + pipes + tanks)
			if(!QDELETED(fixture))
				qdel(fixture)
		var/remaining = 0
		for(var/area/hull as anything in port.shuttle_areas)
			remaining += length(hull.orbital_rcs_pods)
		check("[model] cleanup removes authority", !ship.get_rcs_module_count() && !remaining)
		ship.shuttle_port = null
		qdel(ship)

/datum/orbital_flight_baseline/proc/test_water_loss(datum/orbital_object/shuttle/ship, obj/machinery/plumbing/input/rcs/tank, obj/structure/shuttle_decoration/rcs/pod, rate, model)
	var/dt = ORBITAL_PHYSICS_STEP
	var/old_heading = ship.heading
	ship.set_sas_mode(SAS_HOLD)
	ship.process(dt)
	check("[model] dry SAS coasts", ship.angular_velocity.z == rate && ship.heading != old_heading)
	check("[model] dry altitude change blocked", !!ship.adjust_altitude(10))
	tank.reagents.add_reagent(/datum/reagent/fuel, 10)
	check("[model] fuel cannot replace water", !ship.get_rcs_module_count())
	tank.reagents.add_reagent(/datum/reagent/water, 10)
	ship.rcs_mode = RCS_TRANSLATE
	ship.rcs_strafe.Set(1, 0, 0)
	ship.rcs_power = 10
	ship.process(dt)
	check("[model] refilled jets translate on water only", ship.velocity.Length() > 0 && tank.reagents.get_reagent_amount(/datum/reagent/fuel) == 10 && tank.reagents.get_reagent_amount(/datum/reagent/water) < 10)
	check("[model] refilled SAS brakes", ship.angular_velocity.z < rate)
	tank.reagents.clear_reagents()
	tank.reagents.add_reagent(/datum/reagent/water, dt / 2)
	ship.set_sas_mode(SAS_OFF)
	ship.toggle_rotate_left(TRUE)
	var/datum/orbital_vector/drift = ship.velocity.Copy()
	var/before_rate = ship.angular_velocity.z
	ship.process(dt)
	check("[model] final half pulse limits torque", abs(ship.angular_velocity.z - before_rate) <= 0.5 * ship.angular_acceleration * dt * 3 * 2 / sqrt(ship.hull_geometry.inertia) + 0.001)
	check("[model] joint impulse respects water left", ship.velocity.DistanceTo(drift) <= ship.acceleration * 0.4 * dt * 0.5 + 0.001 && !ship.get_rcs_module_count())
	drift = ship.velocity.Copy()
	tank.reagents.add_reagent(/datum/reagent/water, 5)
	var/turf/wall = get_turf(pod)
	var/nozzle_dir = pod.dir
	qdel(pod)
	check("[model] removed jet offline", ship.get_rcs_module_count() == 1)
	var/obj/structure/hull_module/rcs/kit = new(wall)
	if(!(kit.flags_1 & INITIALIZED_1))
		kit.Initialize(FALSE)
	// A real wall module is initialized before the installer picks its facing.
	kit.setDir(REVERSE_DIR(nozzle_dir))
	check("[model] reversed jet gets no water", ship.get_rcs_module_count() == 1)
	kit.setDir(nozzle_dir)
	check("[model] shipyard replacement on same feed", ship.get_rcs_module_count() == 2)
	var/obj/machinery/duct/feed = locate() in get_step(tank, tank.dir)
	check("[model] tank has physical feed", !!feed)
	if(feed)
		var/turf/line = get_turf(feed)
		qdel(feed)
		before_rate = ship.angular_velocity.z
		ship.process(dt)
		check("[model] cut line stops both jets", !ship.get_rcs_module_count() && !ship.velocity.DistanceTo(drift) && ship.angular_velocity.z == before_rate)
		feed = new(line)
		if(!(feed.flags_1 & INITIALIZED_1))
			feed.Initialize(FALSE)
			feed.LateInitialize()
		check("[model] repaired line restores both jets", ship.get_rcs_module_count() == 2)
		qdel(feed)
	qdel(kit)

/// Even one unpaired pod may steer without injecting linear momentum.
/datum/orbital_flight_baseline/proc/test_single_jet(datum/orbital_object/shuttle/ship, list/pods, obj/machinery/plumbing/input/rcs/tank)
	var/datum/orbital_hull/shape = ship.get_hull_geometry()
	var/datum/orbital_vector/roll = new(100, 0, 0)
	var/datum/orbital_vector/vertical = new(0, 0, 0.5)
	var/datum/orbital_vector/drift = new(5, -3, 2)
	for(var/obj/structure/shuttle_decoration/rcs/offline as anything in pods)
		var/obj/structure/shuttle_decoration/rcs/online = offline == pods[1] ? pods[2] : pods[1]
		offline.set_anchored(FALSE)
		ship.velocity.Set(drift.x, drift.y, drift.z)
		ship.fire_rcs(ORBITAL_PHYSICS_STEP, roll, null)
		var/expected = abs(shape.arm(online).y) * ship.angular_acceleration * 3 * ORBITAL_PHYSICS_STEP / shape.inertia
		check("jet [online.x] roll uses its own arm", abs(ship.angular_velocity.x - expected) < 0.001 && !ship.angular_velocity.y && !ship.angular_velocity.z)
		check("jet [online.x] steering keeps every velocity component", !ship.velocity.DistanceTo(drift))
		var/spin = ship.angular_velocity.Copy()
		ship.fire_rcs(ORBITAL_PHYSICS_STEP, null, vertical)
		check("jet [online.x] strafe has no steering effect", ship.velocity.z > drift.z && ship.velocity.x == drift.x && ship.velocity.y == drift.y && !ship.angular_velocity.DistanceTo(spin))
		ship.angular_velocity.Set()
		ship.velocity.Set()
		offline.set_anchored(TRUE)
	tank.reagents.add_reagent(/datum/reagent/water, tank.buffer)

/// Exercise actual stock engines with opposing arms, then move neither the
/// hull nor its center while testing an invalid engine deep inside it.
/datum/orbital_flight_baseline/proc/test_engine_moments(datum/orbital_object/shuttle/ship, list/engines, obj/inboard)
	var/obj/docking_port/mobile/port = ship.shuttle_port
	check("large has two main engines", length(engines) == 2)
	if(length(engines) != 2)
		return
	port.engine_list = engines.Copy()
	ship.set_throttle(100)
	ship.apply_main_thrust(ORBITAL_PHYSICS_STEP)
	check("paired main thrust cancels torque", !ship.angular_velocity.Length() && ship.velocity.x > 0 && !ship.velocity.y)
	var/obj/machinery/power/shuttle_engine/propulsion/engine = engines[1]
	port.engine_list = list(engine)
	ship.apply_main_thrust(ORBITAL_PHYSICS_STEP)
	var/list/left = ship.get_engine_thrust()
	port.engine_list = list(engines[2])
	ship.apply_main_thrust(ORBITAL_PHYSICS_STEP)
	var/list/right = ship.get_engine_thrust()
	check("opposite offsets are visible without engine steering", abs(left[3]) > 0.001 && abs(left[3] + right[3]) < 0.001 && !ship.angular_velocity.Length())
	ship.attitude.set_rotation(sqrt(0.5), 0, 0, sqrt(0.5))
	var/old_vx = ship.velocity.x
	ship.apply_main_thrust(ORBITAL_PHYSICS_STEP)
	check("burn along new nose preserves old drift", old_vx > 0 && abs(ship.velocity.x - old_vx) < 0.001 && ship.velocity.y > 0 && !ship.angular_velocity.Length())
	ship.attitude.set_rotation(1, 0, 0, 0)
	ship.velocity.Set()
	engine.setDir(NORTH)
	port.engine_list = list(engine)
	ship.apply_main_thrust(ORBITAL_PHYSICS_STEP)
	check("reversed engine cannot burn through hull", !ship.applied_power && !ship.velocity.Length() && !ship.angular_velocity.Length() && !ship.get_braking_acceleration())
	engine.setDir(engine.x < ship.hull_geometry.center_x ? WEST : EAST)
	ship.apply_main_thrust(ORBITAL_PHYSICS_STEP)
	check("sideways engine cannot steer or accelerate", !ship.velocity.Length() && !ship.angular_velocity.Length() && !ship.get_braking_acceleration())
	engine.setDir(SOUTH)
	ship.velocity.Set()
	ship.angular_velocity.Set()
	// Like the compiled engines, this remains an uninitialized fixture on
	// the isolated level. Moving a machine would start the round's navmap.
	var/obj/machinery/power/shuttle_engine/propulsion/interior = new(get_turf(inboard))
	port.engine_list = list(interior)
	ship.apply_main_thrust(ORBITAL_PHYSICS_STEP)
	check("interior engine gives no thrust or yaw", !ship.applied_power && !ship.velocity.Length() && !ship.angular_velocity.Length())
	check("interior mount fails before welding", !valid_nozzle_mount(get_turf(inboard), SOUTH))
	port.engine_list.Cut()
	ship.kill_thrust()

/// Fly a complete outward burn, unpowered reversal and retrograde burn with
/// the actual mounted engines, shared reservoir and asymmetric torque limits.
/datum/orbital_flight_baseline/proc/test_travel_hardware(datum/orbital_object/shuttle/ship, model, list/engines, obj/machinery/plumbing/input/rcs/tank)
	var/obj/docking_port/mobile/port = ship.shuttle_port
	port.engine_list = engines.Copy()
	var/dt = ORBITAL_PHYSICS_STEP
	set_course(ship, 750, 0, 0)
	ship.handle_autopilot()
	check("[model] planning takes no water", ship.travel_turn_seconds > 0 && ship.travel_turn_seconds < INFINITY && tank.reagents.total_volume == tank.buffer)
	var/list/measurements = list("name" = model, "turn_estimate_s" = ship.travel_turn_seconds, "acceleration" = ship.get_thrust_acceleration())
	hardware_routes += list(measurements)
	tank.reagents.clear_reagents()
	schedule(ship, 1)
	ship.process(dt)
	check("[model] loss of water between guidance ticks cancels the pending burn", ship.autopilot_phase == ORBITAL_PHASE_NO_RCS && !ship.applied_power && !ship.velocity.Length() && ship.has_target_position)
	tank.reagents.add_reagent(/datum/reagent/water, tank.buffer)
	if(length(engines) > 1)
		port.engine_list = list(engines[1])
		ship.handle_autopilot()
		check("[model] lost main engine reduces available acceleration", ship.get_thrust_acceleration() > 0 && ship.get_thrust_acceleration() < measurements["acceleration"])
		port.engine_list = engines.Copy()
	var/accelerated = FALSE
	var/flipped = FALSE
	var/braked = FALSE
	var/wrong_burn = FALSE
	var/speed_at_turn = 0
	var/water_at_turn = 0
	for(var/i in 1 to 1200)
		schedule(ship, i - 1)
		var/forward_speed = ship.velocity.x
		ship.process(dt)
		if(ship.autopilot_phase == ORBITAL_PHASE_ACCELERATE && ship.applied_power > 0 && ship.velocity.x > forward_speed)
			accelerated = TRUE
		if(ship.autopilot_phase == ORBITAL_PHASE_TURN && accelerated)
			if(!flipped)
				measurements["flip_s"] = i * dt
				measurements["range_ou"] = ship.position.DistanceTo(ship.target_pos)
				speed_at_turn = forward_speed
				water_at_turn = tank.reagents.total_volume
			flipped = TRUE
			if(ship.applied_power || abs(ship.velocity.x - speed_at_turn) > 0.001)
				wrong_burn = TRUE
		if(ship.autopilot_phase == ORBITAL_PHASE_BRAKE && ship.applied_power > 0)
			if(!braked)
				measurements["brake_s"] = i * dt
			if(!flipped || ship.attitude.forward.x > -0.99 || ship.velocity.x >= forward_speed)
				wrong_burn = TRUE
			braked = TRUE
		if(ship.autopilot_mode == AUTOPILOT_HOLD)
			measurements["hold_s"] = i * dt
			measurements["water_used"] = tank.buffer - tank.reagents.total_volume
			break
	check("[model] burns, coasts through flip and brakes with main engine", accelerated && flipped && braked && !wrong_burn)
	check("[model] turn consumes water", tank.reagents.total_volume < water_at_turn)
	check("[model] travel ends in stable hold", ship.autopilot_mode == AUTOPILOT_HOLD && ship.velocity.Length() <= ORBITAL_ARRIVAL_VELOCITY_TOLERANCE && ship.position.DistanceTo(ship.target_pos) <= ORBITAL_ARRIVAL_POSITION_TOLERANCE)
	ship.kill_thrust()

	// From the actual arrival attitude, select an inclined course, interrupt
	// the second flip and restore pressure while still rotating.
	set_course(ship, ship.position.x + 220, -380, 75)
	var/interrupted = FALSE
	for(var/i in 1 to 1200)
		schedule(ship, i - 1)
		ship.process(dt)
		if(!interrupted && ship.autopilot_phase == ORBITAL_PHASE_TURN && ship.angular_velocity.Length() > 1)
			interrupted = TRUE
			var/datum/orbital_vector/spin = ship.angular_velocity.Copy()
			var/datum/orbital_vector/drift = ship.velocity.Copy()
			tank.reagents.clear_reagents()
			schedule(ship, 0)
			ship.process(dt)
			check("[model] unpowered flip coasts", ship.autopilot_phase == ORBITAL_PHASE_NO_RCS && !spin.DistanceTo(ship.angular_velocity) && !drift.DistanceTo(ship.velocity))
			tank.reagents.add_reagent(/datum/reagent/water, tank.buffer)
		if(ship.autopilot_mode == AUTOPILOT_HOLD)
			break
	check("[model] inclined course recovers after water loss", interrupted && ship.autopilot_mode == AUTOPILOT_HOLD && ship.velocity.Length() <= ORBITAL_ARRIVAL_VELOCITY_TOLERANCE && ship.position.DistanceTo(ship.target_pos) <= ORBITAL_ARRIVAL_POSITION_TOLERANCE)
	test_orbit_hardware(ship, model, tank, measurements)
	ship.kill_thrust()
	ship.reset_flight_state()
	ship.attitude.set_rotation(1, 0, 0, 0)
	ship.update_heading()
	port.engine_list.Cut()
	tank.reagents.add_reagent(/datum/reagent/water, tank.buffer)

/// Start before the planet in the system list to exercise centre update order.
/datum/orbital_flight_baseline/proc/test_orbit_hardware(datum/orbital_object/shuttle/ship, model, obj/machinery/plumbing/input/rcs/tank, list/measurements)
	var/datum/overmap_star_system/system = ship.star_system
	var/datum/orbital_object/star/sun = new(0, 0, 0, "Sun", system)
	var/datum/orbital_object/planet/rocky/planet = new(0, 0, 0, "Planet", /datum/orbital_object/planet/rocky, system)
	planet.setup_orbit(sun, 1200, 24, 38, orbital_rail_angular_speed(sun, 1200), 15)
	var/dt = ORBITAL_PHYSICS_STEP
	var/datum/orbital_vector/prev = planet.position.Copy()
	planet.process(dt)
	check("[model] inclined planet velocity matches displacement", planet.position.Subtract(prev).ScaleSelf(1 / dt).DistanceTo(planet.velocity) < 0.01)
	ship.kill_thrust()
	ship.reset_flight_state()
	ship.set_position(planet.position.x + 600, planet.position.y + 70, planet.position.z - 80)
	var/direction = model == "mining_box" ? -1 : 1
	var/radius = direction < 0 ? planet.get_low_orbit_radius() : 150
	tank.reagents.clear_reagents()
	check("[model] accepts planet orbit", ship.begin_orbit(planet, radius, 35, direction))
	ship.handle_autopilot()
	check("[model] dry orbit order cannot capture remotely", ship.autopilot_phase == ORBITAL_PHASE_NO_RCS && !ship.flight_orbit?.radial && ship.position.DistanceTo(planet.position) > 590)
	tank.reagents.add_reagent(/datum/reagent/water, tank.buffer)
	var/burn = 0
	var/insertion = FALSE
	for(var/i in 1 to 1500)
		schedule(ship, i - 1)
		system.process_objects(dt)
		burn += ship.applied_power * dt / 100
		if(ship.autopilot_phase == ORBITAL_PHASE_INSERT && ship.applied_power)
			insertion = TRUE
		if(ship.flight_orbit?.radial)
			measurements["orbit_capture_s"] = i * dt
			break
	measurements["orbit_burn_s"] = burn
	measurements["orbit_water"] = tank.buffer - tank.reagents.total_volume
	measurements["orbit_phase"] = ship.autopilot_phase
	measurements["orbit_distance"] = ship.position.DistanceTo(planet.position)
	check("[model] powered insertion consumes water and thrust", insertion && burn > 0 && measurements["orbit_water"] > 0)
	check("[model] captured inclined ring", ship.flight_orbit?.radial && ship.autopilot_phase == ORBITAL_PHASE_ORBIT)
	if(ship.flight_orbit?.radial)
		var/water = tank.reagents.total_volume
		var/datum/orbital_vector/start = ship.position.Subtract(planet.position)
		var/datum/orbital_vector/predicted = new(ship.predicted_path[1], ship.predicted_path[2], ship.predicted_path[3])
		var/max_error = 0
		var/max_plane = 0
		var/thrust = 0
		for(var/i in 1 to 1800)
			schedule(ship, i - 1)
			system.process_objects(dt)
			var/datum/orbital_vector/offset = ship.position.Subtract(planet.position)
			max_error = max(max_error, abs(offset.Length() - radius))
			max_plane = max(max_plane, abs(offset.y * sin(35) - offset.z * cos(35)))
			thrust += ship.applied_power
			if(i == round(ORBITAL_PREDICTION_STEP_SECONDS / dt))
				check("[model] predicted arc follows the moving planet", predicted.DistanceTo(ship.position) < 0.03)
				check("[model] chosen direction of motion", start.Cross(offset).z * direction > 0)
		measurements["orbit_max_error"] = max_error
		check("[model] constant radius and plane over 180 s", max_error < 0.005 && max_plane < 0.005)
		check("[model] no water or thrust for orbital motion", !thrust && tank.reagents.total_volume == water)
		ship.toggle_rotate_left(TRUE)
		ship.process(dt)
		check("[model] independent paid rotation", ship.flight_orbit?.radial && ship.angular_velocity.z > 0 && tank.reagents.total_volume < water)
		ship.shuttle_port.engine_list.Cut()
		tank.reagents.clear_reagents()
		ship.set_pending_position(10, 20, 30)
		for(var/i in 1 to 30)
			schedule(ship, i - 1)
			system.process_objects(dt)
		check("[model] equipment loss and cursor leave captured orbit intact", ship.flight_orbit?.body == planet && abs(ship.position.DistanceTo(planet.position) - radius) < 0.005)
		ship.clear_pending_target()
		check("[model] cancelling a pending point restores orbital target", ship.flight_orbit?.radial && !ship.has_pending_target && ship.target_object_id == planet.unique_id)
		var/datum/orbital_vector/exit_velocity = ship.velocity.Copy()
		var/datum/orbital_vector/tangent = ship.flight_orbit.normal.Cross(ship.flight_orbit.radial).ScaleSelf(ship.flight_orbit.speed)
		ship.kill_thrust()
		check("[model] release retains world tangent", !ship.flight_orbit && !exit_velocity.DistanceTo(ship.velocity) && tangent.Add(planet.velocity).DistanceTo(ship.velocity) < 0.001)
		ship.process(dt)
		check("[model] gravity resumes after release", ship.velocity.DistanceTo(exit_velocity) > 0.001)
	ship.primary_body = null
	ship.set_position(0, 0, 0)
	qdel(planet)
	qdel(sun)

/// Exercise the same paired jets, hull and plumbing as a live mining shuttle.
/datum/orbital_flight_baseline/proc/test_assisted_water(datum/orbital_object/shuttle/ship, obj/machinery/plumbing/input/rcs/tank)
	var/dt = ORBITAL_PHYSICS_STEP
	ship.velocity.Set(5, -3, 2)
	var/datum/orbital_vector/drift = ship.velocity.Copy()
	ship.set_sas_mode(SAS_ASSISTED)
	ship.toggle_rotate_left(TRUE)
	for(var/i in 1 to 5)
		ship.process(dt)
	ship.toggle_rotate_left(FALSE)
	var/speed = ship.angular_velocity.z
	var/released_at = ship.heading
	var/water = tank.reagents.total_volume
	ship.process(dt)
	check("Assisted brakes on release with real jets", ship.angular_velocity.z > 0 && ship.angular_velocity.z < speed && tank.reagents.total_volume < water)
	tank.reagents.clear_reagents()
	speed = ship.angular_velocity.z
	ship.process(dt)
	check("dry Assisted coasts", speed == ship.angular_velocity.z && ship.sas_mode == SAS_ASSISTED)
	tank.reagents.add_reagent(/datum/reagent/water, 0.01)
	ship.process(dt)
	check("last drop only partially brakes", ship.angular_velocity.z < speed && ship.angular_velocity.z > speed * 0.9 && !ship.get_rcs_module_count())
	tank.reagents.add_reagent(/datum/reagent/water, 10)
	var/monotone = TRUE
	for(var/i in 1 to 30)
		speed = ship.angular_velocity.z
		ship.process(dt)
		if(ship.angular_velocity.z < -0.0001 || ship.angular_velocity.z > speed + 0.0001)
			monotone = FALSE
	check("refill resumes Assisted without reversing or recapturing heading", monotone && ship.heading > released_at && ship.angular_velocity.Length() < 0.0001 && !ship.held_attitude)
	water = tank.reagents.total_volume
	ship.process(dt)
	check("settled Assisted preserves water and all linear velocity", water == tank.reagents.total_volume && !ship.velocity.DistanceTo(drift))
	ship.set_sas_mode(SAS_OFF)
	ship.toggle_rotate_right(TRUE)
	ship.process(dt)
	ship.toggle_rotate_right(FALSE)
	speed = ship.angular_velocity.z
	water = tank.reagents.total_volume
	ship.process(dt)
	check("Manual release coasts without consuming water", speed < 0 && ship.angular_velocity.z == speed && water == tank.reagents.total_volume)
	ship.reset_flight_state()
	ship.attitude.set_rotation(1, 0, 0, 0)
	ship.update_heading()
	tank.reagents.add_reagent(/datum/reagent/water, tank.buffer)

/datum/orbital_flight_baseline/proc/test_assisted_inputs(datum/overmap_star_system/system)
	var/dt = ORBITAL_PHYSICS_STEP
	var/datum/orbital_object/shuttle/flight_probe/ship = new(0, 0, 0, system)
	var/step = ship.angular_acceleration * ship.get_rcs_module_scale() * dt
	check("Manual by default", ship.sas_mode == SAS_OFF)
	ship.toggle_rotate_right(TRUE)
	ship.set_sas_mode(SAS_ASSISTED)
	ship.toggle_rotate_pitch_down(TRUE)
	ship.toggle_rotate_roll_left(TRUE)
	ship.process(dt)
	var/datum/orbital_vector/spin = ship.angular_velocity.Copy()
	check("Assisted shares one budget across held keys", abs(spin.Length() - step) < 0.001 && spin.x < 0 && spin.y > 0 && spin.z < 0)
	for(var/i in 1 to 12)
		ship.process(dt)
	check("diagonal turn respects pilot rate limit", abs(ship.angular_velocity.Length() - ship.rotation_rate) < 0.001)
	ship.toggle_rotate_pitch_down(FALSE)
	ship.toggle_rotate_right(FALSE)
	for(var/i in 1 to 12)
		ship.process(dt)
	check("release pitch and yaw while holding roll", abs(ship.angular_velocity.x + ship.rotation_rate) < 0.001 && abs(ship.angular_velocity.y) < 0.001 && abs(ship.angular_velocity.z) < 0.001)
	ship.toggle_rotate_roll_left(FALSE)
	ship.process(dt)
	check("roll brakes gradually", abs(ship.angular_velocity.x + ship.rotation_rate - step) < 0.001)
	ship.set_sas_mode(SAS_OFF)
	spin = ship.angular_velocity.Copy()
	ship.process(dt)
	check("Manual interrupts damping without changing spin", !ship.angular_velocity.DistanceTo(spin))
	ship.set_sas_mode(SAS_ASSISTED)
	ship.installed_pods = 0
	ship.process(dt)
	check("Assisted cannot brake without pods", !ship.angular_velocity.DistanceTo(spin))
	ship.installed_pods = 1
	for(var/i in 1 to 12)
		ship.process(dt)
	check("Assisted stops remaining spin when jets recover", ship.angular_velocity.Length() < 0.0001)
	ship.toggle_rotate_pitch_up(TRUE)
	ship.process(dt)
	ship.toggle_rotate_pitch_down(TRUE)
	ship.process(dt)
	check("opposed pitch inputs request rest", ship.angular_velocity.Length() < 0.0001)
	ship.set_sas_mode(SAS_HOLD)
	ship.toggle_rotate_left(TRUE)
	check("SAS direction lock takes over all axes", !ship.is_rotating() && ship.held_attitude)
	check("invalid modes preserve SAS lock", !ship.set_sas_mode(1.5) && !ship.set_sas_mode(99) && ship.sas_mode == SAS_HOLD && ship.held_attitude)
	ship.set_sas_mode(SAS_ASSISTED)
	ship.set_thrust_3d(0, 1, 0, 0)
	ship.process(dt)
	check("direction request takes priority over damping", ship.angular_velocity.z > 0 && !ship.held_attitude)
	ship.toggle_rotate_right(TRUE)
	check("pilot can take back steering in Assisted", !ship.steering_target && ship.rotating_right)
	ship.kill_thrust()
	spin = ship.angular_velocity.Copy()
	ship.process(dt)
	check("cut returns to Manual and coasts", ship.sas_mode == SAS_OFF && !ship.is_rotating() && !spin.DistanceTo(ship.angular_velocity))
	ship.set_sas_mode(SAS_ASSISTED)
	set_course(ship, 0, 500, 0)
	ship.toggle_rotate_right(TRUE)
	schedule(ship, 0)
	ship.process(dt)
	check("autopilot retains steering authority in Assisted", !ship.rotating_right && ship.steering_target && ship.angular_velocity.z > spin.z)
	ship.reset_flight_state()
	check("berth resets Assisted", ship.sas_mode == SAS_OFF && !ship.angular_velocity.Length())
	qdel(ship)

/datum/orbital_flight_baseline/proc/test_rotation()
	var/datum/overmap_star_system/system = new("rotation", "Rotation", "Inertial controls")
	test_pod(system)
	test_assisted_inputs(system)
	var/dt = ORBITAL_PHYSICS_STEP
	var/datum/orbital_object/shuttle/flight_probe/ship = new(0, 0, 0, system)
	ship.velocity.Set(5, -3, 2)
	var/datum/orbital_vector/drift = ship.velocity.Copy()
	ship.toggle_rotate_left(TRUE)
	ship.toggle_rotate_pitch_up(TRUE)
	ship.toggle_rotate_roll_right(TRUE)
	ship.process(dt)
	var/datum/orbital_vector/spin = ship.angular_velocity.Copy()
	check("three local axes share one torque budget", spin.x > 0 && spin.y < 0 && spin.z > 0 && abs(spin.Length() - ship.angular_acceleration * ship.get_rcs_module_scale() * dt) < 0.001)
	ship.stop_all_rotation()
	ship.process(dt)
	check("manual release coasts", !ship.angular_velocity.DistanceTo(spin))
	var/datum/orbital_vector/before = ship.attitude.forward.Copy()
	ship.installed_pods = 0
	check("altitude request needs RCS", !!ship.adjust_altitude(100) && !ship.altitude_impulse)
	ship.toggle_rotate_right(TRUE)
	ship.toggle_rotate_pitch_down(TRUE)
	ship.toggle_rotate_roll_left(TRUE)
	ship.rcs_mode = RCS_TRANSLATE
	ship.rcs_power = 10
	ship.rcs_strafe.Set(1, 0, 0)
	for(var/i in 1 to 10)
		ship.process(dt)
	check("no pods preserve spin and drift", !ship.angular_velocity.DistanceTo(spin) && !ship.velocity.DistanceTo(drift) && ship.attitude.forward.DistanceTo(before) > 0.01)
	ship.kill_thrust()
	ship.set_thrust(180, 100, 0)
	ship.process(dt)
	check("requested direction cannot rotate hull or burn sideways", !ship.angular_velocity.DistanceTo(spin) && !ship.full_power_seconds)
	ship.kill_thrust()
	ship.set_sas_mode(SAS_HOLD)
	for(var/i in 1 to 10)
		ship.process(dt)
	check("unpowered SAS cannot damp", !ship.angular_velocity.DistanceTo(spin))
	ship.command_full_stop()
	ship.process(dt)
	check("unpowered braking cannot turn", !ship.angular_velocity.DistanceTo(spin))
	ship.kill_thrust()
	set_course(ship, -500, 0, 0)
	for(var/i in 1 to 10)
		schedule(ship, i - 1)
		ship.process(dt)
	check("unpowered navigation cannot turn", !ship.angular_velocity.DistanceTo(spin) && !ship.full_power_seconds)
	ship.kill_thrust()
	ship.installed_pods = 1
	ship.set_sas_mode(SAS_HOLD)
	ship.process(dt)
	check("restored RCS bounds first counterturn", ship.angular_velocity.DistanceTo(spin) <= ship.angular_acceleration * ship.get_rcs_module_scale() * dt + 0.001)
	for(var/i in 1 to 40)
		ship.process(dt)
	check("SAS captures full attitude", ship.angular_velocity.Length() < 0.01 && ship.attitude.hold_error(ship.held_attitude).Length() < 0.01)
	var/list/report = list("coast_rate_deg_s" = list(spin.x, spin.y, spin.z))
	qdel(ship)

	ship = new(0, 0, 0, system)
	ship.velocity.Set(0, 10, 0)
	ship.set_sas_mode(SAS_PROGRADE)
	for(var/i in 1 to 60)
		ship.process(dt)
	check("prograde turns X to Y", abs(ship.heading - 90) < 0.05 && ship.angular_velocity.Length() < 0.01)
	ship.set_sas_mode(SAS_OFF)
	ship.rcs_mode = RCS_TRANSLATE
	ship.rcs_power = 10
	ship.rcs_strafe.Set(1, 0, 0)
	ship.process(dt)
	check("right strafe at yaw 90 points along X", ship.velocity.x > 1 && abs(ship.velocity.y - 10) < 0.001)
	qdel(ship)

	ship = new(0, 0, 0, system)
	ship.angular_velocity.Set(90, 0, 0)
	for(var/i in 1 to 10)
		ship.process(dt)
	check("roll leaves nose fixed", ship.attitude.forward.x > 0.9999 && abs(ship.heading_roll - 90) < 0.05)
	ship.angular_velocity.Set()
	ship.rcs_mode = RCS_TRANSLATE
	ship.rcs_power = 10
	ship.rcs_strafe.Set(1, 0, 0)
	ship.process(dt)
	check("roll rotates lateral RCS", ship.velocity.z < -1 && abs(ship.velocity.y) < 0.001)
	ship.kill_thrust()
	ship.velocity.Set()
	ship.angular_velocity.Set(0, 0, 20)
	ship.set_throttle(50)
	ship.process(dt)
	check("engine follows spinning nose", ship.velocity.GetNormalized().DistanceTo(ship.attitude.forward) < 0.0001 && ship.angular_velocity.z == 20)
	ship.kill_thrust()
	ship.reset_flight_state()
	check("berth resets spin", !ship.angular_velocity.Length())
	qdel(ship)

	ship = new(0, 0, 0, system)
	ship.adjust_altitude(100)
	ship.adjust_altitude(100)
	ship.process(dt)
	var/applied_z = ship.velocity.z
	ship.process(dt)
	check("one bounded altitude impulse per step", applied_z > 0 && applied_z < ship.acceleration * dt && ship.velocity.z == applied_z)
	ship.velocity.Set(ship.max_speed - 0.5, 0, 0)
	ship.set_throttle(100)
	ship.process(dt)
	check("limit meters the last burn", abs(ship.velocity.x - ship.max_speed) < 0.001 && ship.applied_power > 0 && ship.applied_power < 100)
	var/burn = ship.full_power_seconds
	ship.velocity.Set(ship.max_speed + 30, 0, 0)
	ship.process(dt)
	check("overspeed cannot burn forward", ship.velocity.x == ship.max_speed + 30 && ship.full_power_seconds == burn)
	ship.velocity.Set(-ship.max_speed - 30, 0, 0)
	ship.process(dt)
	check("overspeed can brake", ship.velocity.x > -ship.max_speed - 30 && ship.velocity.x < -ship.max_speed && ship.full_power_seconds > burn)
	qdel(ship)

	ship = new(0, 0, 0, system)
	ship.angular_velocity.Set(0, -90, 0)
	for(var/i in 1 to 40)
		ship.process(dt)
		if(i == 10)
			check("vertical pitch", ship.attitude.forward.z > 0.9999 && abs(ship.heading_pitch - 90) < 0.05)
	check("pitch crosses both poles", ship.attitude.forward.x > 0.9999 && ship.angular_velocity.y == -90)
	ship.angular_velocity.Set(17, -23, 41)
	var/datum/orbital_attitude/basis = ship.attitude
	var/datum/orbital_vector/world_spin = body_spin(ship)
	for(var/i in 1 to 3600)
		basis.integrate(ship.angular_velocity, dt)
	report["world_axis_drift_deg_s"] = world_spin.DistanceTo(body_spin(ship))
	check("world spin axis survives 3600 steps", report["world_axis_drift_deg_s"] < 0.01)
	check("orthonormal hull after 3600 steps", abs(basis.forward.Length() - 1) < 0.0001 && basis.forward.Cross(basis.port).DistanceTo(basis.up) < 0.0001)
	qdel(system)
	return report

/datum/orbital_flight_baseline/proc/body_spin(datum/orbital_object/shuttle/ship)
	var/datum/orbital_vector/spin = ship.attitude.forward.Scale(ship.angular_velocity.x)
	spin.AddSelf(ship.attitude.port.Scale(ship.angular_velocity.y))
	return spin.AddSelf(ship.attitude.up.Scale(ship.angular_velocity.z))
#endif
