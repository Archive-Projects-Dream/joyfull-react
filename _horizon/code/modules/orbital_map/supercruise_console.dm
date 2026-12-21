/**
 * # Supercruise Flight Console
 */

// The board makes the console buildable in the shipyard: a ship assembled from
// blueprints gets its flight console bolted in like any other machine.
/obj/item/circuitboard/computer/supercruise_flight
	name = "Supercruise Flight Console"
	greyscale_colors = CIRCUIT_COLOR_ENGINEERING
	build_path = /obj/machinery/computer/shuttle_flight

/obj/machinery/computer/shuttle_flight
	name = "supercruise flight console"
	desc = "A console for controlling a vessel in supercruise."
	icon_screen = "shuttle"
	icon_keyboard = "generic_key"
	circuit = /obj/item/circuitboard/computer/supercruise_flight

	var/datum/orbital_object/shuttle/controlled_shuttle
	/// Physical mobile port, retained when the template is linked before orbital setup.
	var/obj/docking_port/mobile/flight_port
	var/last_action_error = ""
	/// Links us to a shuttle raised around the console after it was built, see on_loc_added_to_shuttle().
	var/static/list/connections = list(COMSIG_TURF_ADDED_TO_SHUTTLE = PROC_REF(on_loc_added_to_shuttle))

/obj/machinery/computer/shuttle_flight/Initialize(mapload)
	. = ..()
	// A console built before its ship was blueprinted in has no port to link to
	// yet; watch the turfs so we bind the moment the frame is christened.
	if(!connect_to_shuttle(mapload, SSshuttle.get_containing_shuttle(src)))
		AddElement(/datum/element/connect_loc, connections)

/// The turf under the console joined a shuttle. Bind to that shuttle.
/obj/machinery/computer/shuttle_flight/proc/on_loc_added_to_shuttle(turf/source, obj/docking_port/mobile/port)
	SIGNAL_HANDLER
	if(!istype(port))
		return
	if(connect_to_shuttle(TRUE, port))
		RemoveElement(/datum/element/connect_loc, connections)

/obj/machinery/computer/shuttle_flight/connect_to_shuttle(mapload, obj/docking_port/mobile/port, obj/docking_port/stationary/dock)
	if(!port)
		return FALSE

	flight_port = port
	controlled_shuttle = SSsupercruise.register_shuttle_port(port)
	return TRUE

/obj/machinery/computer/shuttle_flight/Destroy()
	SStgui.close_uis(src)
	return ..()

/obj/machinery/computer/shuttle_flight/ui_interact(mob/user, datum/tgui/ui)
	. = ..()
	SSsupercruise.open_map(src, user, ui)

/datum/controller/subsystem/supercruise/proc/open_map(obj/machinery/computer/console, mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, console, ui)
	if(!ui)
		ui = new(user, console, "SupercruiseMap")
		ui.open()
	open_orbital_maps |= ui
	ui.set_autoupdate(FALSE)

/obj/machinery/computer/shuttle_flight/ui_close(mob/user, datum/tgui/ui)
	. = ..()
	SSsupercruise.open_orbital_maps -= ui

/obj/machinery/computer/shuttle_flight/ui_state(mob/user)
	return GLOB.default_state

/obj/machinery/computer/shuttle_flight/ui_data(mob/user)
	if(QDELETED(controlled_shuttle))
		controlled_shuttle = SSsupercruise.register_shuttle_port(flight_port)
	var/list/data = SSsupercruise.get_orbital_map_data(controlled_shuttle?.star_system?.system_id, controlled_shuttle)
	data += get_flight_data()
	data["engineInfo"] = get_engine_data()
	data["estThrust"] = data["currentAcceleration"] || 0
	data["lastActionError"] = last_action_error || (controlled_shuttle?.landing_retry_after > world.time ? controlled_shuttle.landing_error : null)
	last_action_error = ""
	return data

/// All bridge instruments share one compass and map origin, including while berthed.
/datum/orbital_object/shuttle/proc/add_bridge_telemetry(list/data)
	data["shuttleName"] = name
	data["shuttleAngle"] = thrust_angle
	data["shuttlePitch"] = thrust_pitch
	data["shuttleThrust"] = thrust_power
	data["shuttleHeading"] = heading
	data["shuttleHeadingPitch"] = heading_pitch
	data["shuttleMaxSpeed"] = max_speed
	data["shuttleVelX"] = velocity.x
	data["shuttleVelY"] = velocity.y
	data["shuttleVelZ"] = velocity.z
	data["currentSystemName"] = star_system?.system_name || "Unknown"
	var/list/our_object = get_map_data()
	if(docked_at)
		our_object["position_x"] = docked_at.position.x
		our_object["position_y"] = docked_at.position.y
		our_object["position_z"] = docked_at.position.z
	data["ourObject"] = our_object
	data["isDocked"] = our_object["is_docked"]

/// Builds the shuttle block of the UI payload.
/obj/machinery/computer/shuttle_flight/proc/get_flight_data()
	var/list/data = list()
	var/datum/orbital_object/shuttle/shuttle = controlled_shuttle
	if(!shuttle)
		data["linkedToShuttle"] = FALSE
		return data

	data["linkedToShuttle"] = TRUE
	shuttle.add_bridge_telemetry(data)
	var/list/rcs = shuttle.rcs_telemetry()
	data["rcsModules"] = rcs["ready"]
	data["rcsInfo"] = rcs

	var/datum/orbital_vector/display_position = shuttle.docked_at ? shuttle.docked_at.position : shuttle.position
	data["shuttlePosX"] = display_position.x
	data["shuttlePosY"] = display_position.y
	data["shuttlePosZ"] = display_position.z

	var/list/our_object_data = data["ourObject"]
	data["autopilotEnabled"] = shuttle.autopilot_mode > 0
	data["autopilotMode"] = shuttle.autopilot_mode
	var/datum/orbital_object/target_object = shuttle.resolve_contact(shuttle.target_object_id)
	data["targetObjectId"] = target_object?.unique_id
	data["autopilotPhase"] = shuttle.autopilot_phase
	data["predictedPath"] = shuttle.predicted_path
	var/datum/shuttle_orbit/plan = shuttle.flight_orbit
	if(plan && !QDELETED(plan.body))
		data["orbitPlan"] = list(
			"id" = plan.body.unique_id,
			"name" = plan.body.name,
			"radius" = plan.radius,
			"speed" = round(plan.speed, 0.01),
			"inclination" = plan.inclination,
			"direction" = plan.direction,
			"locked" = !!plan.radial,
		)
	var/travel_plan = (shuttle.autopilot_mode == AUTOPILOT_TRAVEL || plan) && !isnull(shuttle.travel_turn_seconds)
	data["brakingDistance"] = round(shuttle.get_stopping_distance(shuttle.velocity.Length()), 0.1)
	data["travelStopDistance"] = travel_plan ? round(shuttle.travel_stop_distance, 0.1) : null
	data["turnSeconds"] = travel_plan ? round(shuttle.travel_turn_seconds, 0.1) : null
	var/list/drive = shuttle.get_engine_thrust()
	data["currentAcceleration"] = round(drive[2] * shuttle.engine_acceleration_factor(drive[1]), 0.01)
	data["thrustOffset"] = drive[2] > 0 ? round(-drive[3] / drive[2], 0.1) : null
	data["primaryBodyName"] = shuttle.primary_body?.name
	data["primaryBodyId"] = shuttle.primary_body?.unique_id
	data["speed"] = round(shuttle.velocity.Length(), 0.1)
	data["sasMode"] = shuttle.sas_mode
	data["rcsMode"] = shuttle.rcs_mode

	var/is_docked = data["isDocked"]
	data["landingPlanet"] = shuttle.landing_site?.planet?.name
	data["landingSite"] = shuttle.landing_site?.name
	data["stratospherePlanet"] = shuttle.stratosphere_planet?.name
	data["landingDescent"] = shuttle.stratosphere_level?.orbital_view_phase == ORBITAL_VIEW_DESCENT

	var/docked_station_name = null
	if(shuttle.docked_at)
		docked_station_name = shuttle.docked_at.name
	else if(is_docked)
		var/obj/docking_port/stationary/current_dock = shuttle.shuttle_port?.get_docked()
		docked_station_name = current_dock?.name
	data["dockedStation"] = docked_station_name

	var/list/nearby_stations = list()
	for(var/datum/orbital_object/station/station in shuttle.get_nearby_stations())
		nearby_stations += list(list(
			"id" = station.unique_id,
			"name" = station.name,
			"distance" = round(shuttle.position.DistanceTo(station.position), 0.1),
			"occupied" = station.is_occupied()
		))
	data["nearbyStations"] = nearby_stations

	var/list/nearby_objects = list()
	for(var/datum/orbital_object/orbital_object in shuttle.get_nearby_objects(30))
		var/datum/orbital_object/station/station = orbital_object
		nearby_objects += list(list(
			"id" = orbital_object.unique_id,
			"name" = orbital_object.name,
			"distance" = round(display_position.DistanceTo(orbital_object.position), 0.1),
			"type" = orbital_object.render_mode,
			"occupied" = istype(station) && station.is_occupied()
		))
	data["nearbyObjects"] = nearby_objects

	if(target_object)
		data["targetX"] = target_object.position.x
		data["targetY"] = target_object.position.y
		data["targetZ"] = target_object.position.z
	else if(!shuttle.target_object_id && (shuttle.has_target_position || shuttle.has_pending_target))
		data["targetX"] = shuttle.target_pos.x
		data["targetY"] = shuttle.target_pos.y
		data["targetZ"] = shuttle.target_pos.z

	data["hasPendingTarget"] = our_object_data["hasPendingTarget"]
	if(data["hasPendingTarget"])
		data["pendingTargetX"] = our_object_data["pendingTargetX"]
		data["pendingTargetY"] = our_object_data["pendingTargetY"]
		data["pendingTargetZ"] = our_object_data["pendingTargetZ"]

	data["hasJumpDrive"] = shuttle.has_jump_drive
	data["isJumping"] = shuttle.is_jumping
	data["jumpCooldown"] = shuttle.jump_cooldown
	var/time_since_jump = world.time - shuttle.last_jump_time
	data["jumpReady"] = time_since_jump >= shuttle.jump_cooldown
	data["jumpCooldownRemaining"] = max(0, shuttle.jump_cooldown - time_since_jump) / 10
	data["jumpDestinations"] = shuttle.get_jump_destinations()
	return data

/// Builds the engine block of the UI payload.
/obj/machinery/computer/shuttle_flight/proc/get_engine_data()
	var/list/engine_info_list = list()
	var/datum/orbital_object/shuttle/shuttle = controlled_shuttle
	if(!shuttle?.shuttle_port)
		return engine_info_list

	var/datum/orbital_hull/hull = shuttle.get_hull_geometry()
	for(var/obj/machinery/power/shuttle_engine/engine as anything in shuttle.shuttle_port.engine_list)
		if(QDELETED(engine) || engine.engine_power <= 0)
			continue
		var/exhaust = engine.orbital_exhaust()
		var/mount = hull.engine_mount(shuttle.shuttle_port, engine)
		if(!istype(engine, /obj/machinery/power/shuttle_engine/ship))
			engine_info_list += list(list(
				"name" = engine.name,
				"fixed" = TRUE,
				"mount" = mount,
				"face" = hull.exhaust_label(exhaust),
				"enabled" = TRUE,
				"connected" = mount == "Clear",
				"ref" = REF(engine),
			))
			continue
		var/obj/machinery/power/shuttle_engine/ship/ship_engine = engine
		ship_engine.update_engine()

		var/has_smes = FALSE
		if(istype(ship_engine, /obj/machinery/power/shuttle_engine/ship/electric))
			var/obj/machinery/power/shuttle_engine/ship/electric/electric_engine = ship_engine
			has_smes = electric_engine.has_smes()

		engine_info_list += list(list(
			"name" = ship_engine.name,
			"mount" = mount,
			"face" = hull.exhaust_label(exhaust),
			"fuel" = ship_engine.thruster_active ? (ship_engine.return_fuel() || 0) : 0,
			"maxFuel" = ship_engine.thruster_active ? (ship_engine.return_fuel_cap() || 100) : 100,
			"enabled" = ship_engine.enabled,
			"connected" = ship_engine.thruster_active,
			"hasSmes" = has_smes,
			"ref" = REF(ship_engine)
		))
	return engine_info_list

/obj/machinery/computer/shuttle_flight/ui_act(action, list/params)
	. = ..()
	if(.)
		return

	if(!controlled_shuttle)
		return

	var/list/flight_actions = list(
		"set_thrust", "set_thrust_3d", "set_heading", "setTargetCoords",
		"setAutopilotMode", "orbit_planet", "leave_orbit", "adjust_altitude", "kill_thrust",
		"full_stop", "match_velocity",
		"set_rcs", "set_rcs_mode", "set_sas_mode",
		"toggle_rotate_left", "toggle_rotate_right",
		"toggle_rotate_pitch_up", "toggle_rotate_pitch_down",
		"toggle_rotate_roll_left", "toggle_rotate_roll_right"
	)

	if(controlled_shuttle.is_docking && ((action in flight_actions) || (action in list("dock", "undock", "land_at_site", "clearPendingTarget", "jump"))))
		last_action_error = "Docking operation in progress"
		return FALSE

	if(controlled_shuttle.is_docked() && (action in flight_actions))
		last_action_error = "Cannot perform flight actions while docked"
		to_chat(usr, span_warning("Cannot control thrust while docked!"))
		return FALSE

	switch(action)
		if("orbit_planet")
			var/datum/orbital_object/planet/planet = SSsupercruise.find_object(params["planetId"], controlled_shuttle.star_system)
			if(!istype(planet))
				last_action_error = "Unknown planet"
				return FALSE
			var/orbit_radius = isnull(params["orbitRadius"]) ? planet.get_low_orbit_radius() : text2num(params["orbitRadius"])
			var/inclination = isnull(params["inclination"]) ? 0 : text2num(params["inclination"])
			var/direction = isnull(params["direction"]) ? -1 : text2num(params["direction"])
			if(!controlled_shuttle.begin_orbit(planet, orbit_radius, inclination, direction))
				last_action_error = "Invalid orbit parameters"
				return FALSE
			return TRUE

		if("leave_orbit")
			if(!controlled_shuttle.flight_orbit)
				return FALSE
			controlled_shuttle.cut_engines()
			controlled_shuttle.disengage_autopilot()
			return TRUE

		if("land_at_site")
			var/datum/orbital_object/planet/planet = SSsupercruise.find_object(params["planetId"], controlled_shuttle.star_system)
			var/site_id = params["siteId"]
			if(!istype(planet) || !istext(site_id) || !length(site_id))
				last_action_error = "Unknown landing site"
				return FALSE
			last_action_error = controlled_shuttle.begin_planet_landing(planet, site_id, usr)
			return TRUE

		if("set_thrust")
			// The throttle sends back the last displayed angles. They may be
			// several steps old, especially when coasting through a roll.
			var/power = text2num(params["power"])
			if(!IS_FINITE(power))
				return FALSE
			controlled_shuttle.set_throttle(power)
			return TRUE

		if("set_thrust_3d")
			var/tx = text2num(params["tx"])
			var/ty = text2num(params["ty"])
			var/tz = text2num(params["tz"])
			var/power = text2num(params["power"])
			if(!isnull(tx) && !isnull(ty) && !isnull(tz) && !isnull(power))
				controlled_shuttle.set_thrust_3d(tx, ty, tz, power)
			return TRUE

		if("set_heading")
			var/new_x = text2num(params["x"])
			var/new_y = text2num(params["y"])
			var/new_z = text2num(params["z"])
			if(!isnull(new_x) && !isnull(new_y))
				var/datum/orbital_vector/delta = new(new_x - controlled_shuttle.position.x, new_y - controlled_shuttle.position.y, (isnull(new_z) ? 0 : new_z) - controlled_shuttle.position.z)
				var/magnitude = delta.Length()
				if(magnitude > 0.001)
					controlled_shuttle.set_thrust_3d(delta.x / magnitude, delta.y / magnitude, delta.z / magnitude, controlled_shuttle.thrust_power)
			return TRUE

		if("setTargetCoords")
			var/x = text2num(params["x"])
			var/y = text2num(params["y"])
			var/z = text2num(params["z"])
			var/object_id = params["objectId"]
			if(params["altKey"])
				controlled_shuttle.kill_thrust()
			else if(object_id)
				if(!controlled_shuttle.set_pending_object(object_id))
					last_action_error = "Contact unavailable"
					return FALSE
			else if(!isnull(x) && !isnull(y) && !isnull(z))
				controlled_shuttle.set_pending_position(x, y, z)
			return TRUE

		if("setAutopilotMode")
			var/mode = text2num(params["mode"])
			var/orbit_radius = text2num(params["orbitRadius"]) || 150

			if(controlled_shuttle.has_pending_target && controlled_shuttle.target_object_id)
				if(!(mode in list(AUTOPILOT_TRAVEL, AUTOPILOT_ORBIT, AUTOPILOT_HOLD)))
					return FALSE
				var/datum/orbital_object/body = controlled_shuttle.resolve_contact(controlled_shuttle.target_object_id)
				if(!body)
					controlled_shuttle.clear_pending_target()
					last_action_error = "Contact lost"
					return FALSE
				if(mode == AUTOPILOT_ORBIT)
					if(istype(body, /datum/orbital_object/planet) || istype(body, /datum/orbital_object/star))
						return controlled_shuttle.begin_orbit(body, orbit_radius)
				controlled_shuttle.release_orbit()
				controlled_shuttle.cut_engines()
				controlled_shuttle.autopilot_mode = mode
				controlled_shuttle.autopilot_phase = ORBITAL_PHASE_IDLE
				controlled_shuttle.target_orbit_radius = mode == AUTOPILOT_TRAVEL ? 0 : max(orbit_radius, 50)
				controlled_shuttle.has_pending_target = FALSE
				controlled_shuttle.has_target_position = FALSE
				return TRUE
			if(controlled_shuttle.has_pending_target)
				controlled_shuttle.release_orbit()
				controlled_shuttle.cut_engines()
				controlled_shuttle.autopilot_mode = AUTOPILOT_TRAVEL
				controlled_shuttle.autopilot_phase = ORBITAL_PHASE_IDLE
				controlled_shuttle.has_target_position = TRUE
				controlled_shuttle.has_pending_target = FALSE
				return TRUE
			return FALSE

		if("clearPendingTarget")
			controlled_shuttle.clear_pending_target()
			return TRUE

		if("adjust_altitude")
			var/dz = text2num(params["dz"])
			if(isnull(dz))
				return FALSE
			var/alt_result = controlled_shuttle.adjust_altitude(dz)
			if(alt_result)
				to_chat(usr, span_warning("Altitude change failed: [alt_result]"))
			return TRUE

		if("kill_thrust")
			controlled_shuttle.kill_thrust()
			return TRUE

		if("full_stop")
			// Absolute stop, or stop relative to the current target when there
			// is one. Reports why it cannot comply instead of failing silently.
			if(controlled_shuttle.get_braking_acceleration() <= 0)
				last_action_error = "Unable to brake: no engine thrust available"
				to_chat(usr, span_warning("AUTOPILOT: no thrust available, cannot brake."))
				return FALSE
			var/datum/orbital_object/stop_reference = controlled_shuttle.resolve_contact(controlled_shuttle.target_object_id)
			if(controlled_shuttle.target_object_id && !stop_reference)
				last_action_error = "Contact lost"
				return FALSE
			controlled_shuttle.command_full_stop(stop_reference)
			to_chat(usr, span_notice("AUTOPILOT: braking manoeuvre started."))
			return TRUE

		if("match_velocity")
			var/datum/orbital_object/match_target = controlled_shuttle.resolve_contact(params["objectId"])
			if(!match_target)
				last_action_error = "Contact unavailable"
				return FALSE
			if(!controlled_shuttle.command_match_velocity(match_target))
				last_action_error = "Unable to match velocity"
				return FALSE
			to_chat(usr, span_notice("AUTOPILOT: matching velocity with [match_target.name]."))
			return TRUE

		if("toggle_rotate_left")
			controlled_shuttle.toggle_rotate_left(params["enable"] == TRUE || params["enable"] == "1")
			return TRUE
		if("toggle_rotate_right")
			controlled_shuttle.toggle_rotate_right(params["enable"] == TRUE || params["enable"] == "1")
			return TRUE
		if("toggle_rotate_pitch_up")
			controlled_shuttle.toggle_rotate_pitch_up(params["enable"] == TRUE || params["enable"] == "1")
			return TRUE
		if("toggle_rotate_pitch_down")
			controlled_shuttle.toggle_rotate_pitch_down(params["enable"] == TRUE || params["enable"] == "1")
			return TRUE
		if("toggle_rotate_roll_left")
			controlled_shuttle.toggle_rotate_roll_left(params["enable"] == TRUE || params["enable"] == "1")
			return TRUE
		if("toggle_rotate_roll_right")
			controlled_shuttle.toggle_rotate_roll_right(params["enable"] == TRUE || params["enable"] == "1")
			return TRUE

		if("set_rcs")
			var/sx = text2num(params["sx"]) || 0
			var/sy = text2num(params["sy"]) || 0
			var/sz = text2num(params["sz"]) || 0
			var/power = text2num(params["power"]) || 0
			if(!IS_FINITE(sx) || !IS_FINITE(sy) || !IS_FINITE(sz) || !IS_FINITE(power))
				return FALSE

			if(sx == 0 && sy == 0 && sz == 0)
				controlled_shuttle.rcs_power = 0
			else
				if(controlled_shuttle.flight_orbit && controlled_shuttle.rcs_mode != RCS_OFF && power > 0)
					controlled_shuttle.cut_engines()
					controlled_shuttle.disengage_autopilot()
				controlled_shuttle.rcs_power = clamp(power, 0, 10)

			controlled_shuttle.rcs_strafe.Set(clamp(sx, -1, 1), clamp(sy, -1, 1), clamp(sz, -1, 1))
			return TRUE

		if("toggle_engine")
			var/engine_ref = params["engine"]
			var/obj/machinery/power/shuttle_engine/ship/engine = locate(engine_ref)
			if(istype(engine) && (engine in controlled_shuttle.shuttle_port.engine_list))
				engine.enabled = !engine.enabled
				engine.update_appearance()
			return TRUE

		if("dock")
			var/object_id = params["stationId"]
			if(!object_id)
				last_action_error = "No target specified"
				return FALSE

			// Docking somewhere else while still docked silently overwrote
			// docked_at and left the previous station flagged occupied forever.
			if(controlled_shuttle.is_docked())
				last_action_error = "Already docked - undock first"
				to_chat(usr, span_warning("Undock before docking somewhere else!"))
				return FALSE

			var/datum/orbital_object/target_object = controlled_shuttle.resolve_contact(object_id)
			if(!target_object)
				last_action_error = "Object not found in current system"
				to_chat(usr, span_warning("Object not found in current system!"))
				return FALSE

			var/interact_result = target_object.interact(controlled_shuttle, usr, src)
			if(interact_result)
				last_action_error = interact_result
				to_chat(usr, span_warning("Docking failed: [interact_result]"))
			return TRUE

		if("undock")
			var/undock_result = controlled_shuttle.undock_from_station()
			if(undock_result)
				last_action_error = undock_result
				to_chat(usr, span_warning("Undocking failed: [undock_result]"))
			else
				last_action_error = ""
				to_chat(usr, span_notice("Undocked successfully"))
			return TRUE

		if("jump")
			var/target_system_id = params["systemId"]
			if(!target_system_id)
				to_chat(usr, span_warning("No target system specified!"))
				return FALSE

			var/jump_result = controlled_shuttle.jump_to_system(target_system_id, usr)
			if(jump_result)
				to_chat(usr, span_warning("Jump failed: [jump_result]"))
			return TRUE

		if("set_sas_mode")
			var/mode = params["mode"]
			if(istext(mode))
				mode = text2num(mode)
			return isnum(mode) && controlled_shuttle.set_sas_mode(mode)

		if("set_rcs_mode")
			controlled_shuttle.rcs_mode = clamp(text2num(params["mode"]) || RCS_OFF, RCS_OFF, RCS_HOLD_POS)
			return TRUE
