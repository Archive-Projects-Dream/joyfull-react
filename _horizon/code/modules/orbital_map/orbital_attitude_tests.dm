#ifdef ORBITAL_FLIGHT_BASELINE
/// The DMM is compiled into the test world. Only its dimensions are needed
/// for the real port bounds calculation, without reloading it from disk.
/datum/map_template/shuttle/flight_bounds/preload_size(path, cache)
	return TRUE

/// The runner compiles each flight template on a separate z-level. Initialize
/// only its real RCS hardware and port areas, without starting a round.
/datum/orbital_flight_baseline/proc/test_pod(datum/overmap_star_system/system)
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
		var/list/pods = list()
		var/list/tanks = list()
		var/list/pipes = list()
		for(var/turf/tile as anything in tiles)
			for(var/obj/fixture in tile)
				if(istype(fixture, /obj/docking_port/mobile))
					port = fixture
				else if(istype(fixture, /obj/structure/shuttle_decoration/rcs))
					pods += fixture
				else if(istype(fixture, /obj/machinery/plumbing/input/rcs))
					tanks += fixture
				else if(istype(fixture, /obj/machinery/duct))
					pipes += fixture

		var/expected = model == "ship_delta" ? 4 : 2
		check("[model] mapped hardware", port && length(pods) == expected && length(tanks) == expected / 2 && length(pipes))
		if(!port || !length(pods) || !length(tanks) || !length(pipes))
			continue
		for(var/turf/tile as anything in tiles)
			var/area/hull = get_area(tile)
			if(istype(hull, port.area_type))
				port.shuttle_areas[hull] = TRUE
		for(var/obj/fixture as anything in pods + pipes + tanks)
			if(!(fixture.flags_1 & INITIALIZED_1))
				fixture.Initialize(TRUE)
		for(var/obj/machinery/machine as anything in pipes + tanks)
			machine.LateInitialize()
		var/datum/orbital_object/shuttle/ship = new(0, 0, 0, system)
		ship.shuttle_port = port
		var/datum/map_template/shuttle/flight_bounds/bounds = new
		bounds.width = 28
		bounds.height = 17
		bounds.port_x_offset = port.x
		bounds.port_y_offset = port.y
		port.calculate_docking_port_information(bounds)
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
		if(model == "mining_large")
			test_engine_moments(ship, engines, tank)
		if(model == "mining_box")
			check("box center and inertia", abs(shape.center_x - 3) < 0.001 && abs(shape.center_y - 4) < 0.001 && abs(shape.inertia - 37 / 6) < 0.001)
			test_single_jet(ship, pods, tank)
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

/datum/orbital_flight_baseline/proc/test_rotation()
	var/datum/overmap_star_system/system = new("rotation", "Rotation", "Inertial controls")
	test_pod(system)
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
