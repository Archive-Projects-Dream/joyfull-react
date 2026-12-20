/**
 * # Orbital Shuttle
 *
 * The physical body of a player-controlled ship in supercruise. It owns the
 * flight state and runs the flight pipeline once per tick.
 *
 * Engine and attitude control live in orbital_shuttle_flight.dm, navigation
 * in orbital_shuttle_autopilot.dm, and docking and jumps in
 * orbital_shuttle_docking.dm.
 */

#define SAS_OFF 0
#define SAS_PROGRADE 1
#define SAS_RETROGRADE 2
#define SAS_TARGET 3
#define SAS_HOLD 4
/// Pilot commands a body rate. Released axes request zero rate through RCS.
#define SAS_ASSISTED 5

#define RCS_OFF 0
#define RCS_TRANSLATE 1
#define RCS_HOLD_POS 2

#define AUTOPILOT_OFF 0
#define AUTOPILOT_TRAVEL 1
#define AUTOPILOT_ORBIT 2
#define AUTOPILOT_HOLD 3

/datum/orbital_object/shuttle
	render_mode = "shuttle"
	radius = 5

	/// Top speed in ou/s. The old 50 was multiplied by three after the physics
	/// ran, so the real figure was 150 while every gain in the autopilot was
	/// computed against 50. Same speed, now honest.
	var/max_speed = 150
	/// Yaw of the nose in degrees, 0 to 360.
	var/heading = 0
	/// Pitch of the nose in degrees, -90 to 90.
	var/heading_pitch = 0
	/// Acceleration in ou/s^2 the engines reach when their thrust is large for
	/// the ship. Raised with max_speed so time to top speed stays ~5 s.
	var/acceleration = 30
	var/space_drag = 0
	/// Last tick the guidance was recomputed. Physics runs at 10 Hz,
	/// navigation at 5 Hz; recomputing a PD controller every substep is waste.
	var/last_guidance_time = 0
	/// Last tick the trajectory prediction was rebuilt.
	var/last_prediction_time = 0
	/// Cached flat x, y, z list of the predicted path.
	var/list/predicted_path = list()
	/// Phase string the autopilot is in, surfaced to the console.
	var/autopilot_phase = ORBITAL_PHASE_IDLE
	/// Actual burn direction, zero while waiting to line up.
	var/datum/orbital_vector/thrust = new()
	var/thrust_power = 0
	var/applied_power = 0
	var/braking_active = FALSE
	var/braking_reference_id
	var/thrust_angle = 0
	var/thrust_pitch = 0

	/// Target picked by the player but not confirmed yet.
	var/datum/orbital_vector/pending_target = new()
	var/has_pending_target = FALSE

	/// Free space point the autopilot steers to when there is no object target.
	var/datum/orbital_vector/target_pos = new()
	var/has_target_position = FALSE
	var/autopilot_enabled = FALSE
	var/autopilot_mode = AUTOPILOT_OFF
	var/target_object_id = null
	/// Stand-off distance from the target used by the orbit and hold modes.
	var/target_orbit_radius = 0

	/// Local translation command for the RCS thrusters.
	var/datum/orbital_vector/rcs_strafe = new()
	var/rcs_power = 0
	/// One world-Z translation request, consumed at the next physics step.
	var/altitude_impulse = 0
	/// World acceleration requested by fine position hold.
	var/datum/orbital_vector/hold_correction

	var/datum/orbital_vector/docked_offset = new()
	var/obj/docking_port/mobile/shuttle_port = null
	/// Object the shuttle is docked to. Stations and planets both qualify.
	var/datum/orbital_object/docked_at = null
	/// Station whose berth is reserved while its physical docking operation runs.
	var/datum/orbital_object/station/docking_station = null
	var/obj/docking_port/stationary/original_dock = null
	var/is_docking = FALSE
	/// Planet followed while a landing is being prepared or committed.
	var/datum/planet_landing_site/landing_site
	var/datum/orbital_landing_scene/landing_scene
	var/datum/orbital_object/planet/stratosphere_planet
	var/datum/virtual_level/stratosphere_level
	var/stratosphere_transition_ends = 0
	var/landing_error
	var/landing_retry_after = 0

	/// Flat list of x, y, z triples that make up the trail.
	var/list/position_history = list()
	/// Maximum flat length of the trail list, three entries per point. 150
	/// entries at the 0.2 s supercruise tick is roughly ten seconds of flight,
	/// enough for a visible arc at full burn; the old 40 gave under three.
	var/max_history = 150

	var/slowdown_distance = 100
	var/arrival_threshold = 5

	var/has_jump_drive = TRUE
	var/jump_cooldown = 60 SECONDS
	var/last_jump_time = 0
	var/is_jumping = FALSE

	var/rotating_left = FALSE
	var/rotating_right = FALSE
	var/rotating_pitch_up = FALSE
	var/rotating_pitch_down = FALSE
	/// Turn rate in degrees per second while rotating manually.
	var/rotation_rate = 30

	var/sas_mode = SAS_OFF
	var/rcs_mode = RCS_OFF

/datum/orbital_object/shuttle/process(seconds_per_tick)
	// Drop a lost track before any actuator can use the previous guidance.
	// A pending selection is independent of an already captured orbit.
	if(target_object_id && !resolve_contact(target_object_id))
		clear_pending_target()
		if(sas_mode == SAS_TARGET && !target_object_id)
			set_sas_mode(SAS_OFF)
	if(is_docking)
		if(landing_site && !QDELETED(landing_site.planet))
			update_planet_landing_position()
		return
	if(is_docked())
		reset_flight_state()
		return

	record_trail()

	// Navigation produces a direction request. Only the attitude integrator turns the hull.
	if(flight_orbit && (QDELETED(flight_orbit.body) || flight_orbit.body.star_system != star_system))
		disengage_autopilot()
		cut_engines()
	if(!flight_orbit?.radial && autopilot_mode != AUTOPILOT_OFF && world.time >= last_guidance_time + ORBITAL_GUIDANCE_INTERVAL)
		last_guidance_time = world.time
		handle_autopilot()
	if(braking_active)
		update_braking(seconds_per_tick)
	// Use one live hardware sample for steering and firing this physics step.
	var/list/ready = list()
	var/rcs_scale = get_rcs_module_scale(get_rcs_module_count(ready))
	var/outbound_burn = autopilot_mode == AUTOPILOT_TRAVEL && autopilot_phase == ORBITAL_PHASE_ACCELERATE
	var/orbit_approach = flight_orbit && !flight_orbit.radial && autopilot_phase != ORBITAL_PHASE_NO_THRUST
	if(!rcs_scale && (outbound_burn || orbit_approach))
		// A feed can fail between guidance updates. Never keep accelerating
		// into a reversal we can no longer make.
		cut_engines()
		autopilot_phase = ORBITAL_PHASE_NO_RCS
	var/datum/orbital_vector/turn_request = request_turn(seconds_per_tick, rcs_scale, ready)
	var/datum/orbital_vector/linear_request = request_translation(seconds_per_tick, rcs_scale)
	fire_rcs(seconds_per_tick, turn_request, linear_request, ready)
	if(attitude.integrate(angular_velocity, seconds_per_tick))
		update_heading()
	if(flight_orbit?.radial)
		advance_orbit(seconds_per_tick)
	else
		apply_main_thrust(seconds_per_tick)
		. = ..(seconds_per_tick)
	if(is_docking)
		return

	update_stratosphere()
	if(world.time >= last_prediction_time + ORBITAL_PREDICTION_INTERVAL)
		last_prediction_time = world.time
		predicted_path = predict_path()

/**
 * Returns TRUE while the shuttle is docked to an orbital object or resting on
 * a real docking port. Transit docks do not count as docked.
 */
/datum/orbital_object/shuttle/proc/is_docked()
	if(docked_at)
		return TRUE
	var/obj/docking_port/stationary/current_dock = shuttle_port?.get_docked()
	return current_dock && !istype(current_dock, /obj/docking_port/stationary/transit)

/**
 * Clears every control input while the shuttle is docked. The pending autopilot
 * target survives the wipe: docking used to drop it every tick, so a course
 * queued while docked was always gone by the time the ship undocked.
 */
/datum/orbital_object/shuttle/proc/reset_flight_state()
	release_orbit()
	velocity.Set(0, 0, 0)
	angular_velocity.Set()
	cut_engines()
	autopilot_mode = AUTOPILOT_OFF
	set_sas_mode(SAS_OFF)
	rcs_mode = RCS_OFF
	autopilot_phase = ORBITAL_PHASE_IDLE

/// Appends the current position to the trail and drops the oldest triple.
/datum/orbital_object/shuttle/proc/record_trail()
	position_history += list(position.x, position.y, position.z)
	if(length(position_history) > max_history)
		position_history.Cut(1, 4)

/// Marks an orbital object as the pending autopilot target.
/datum/orbital_object/shuttle/proc/set_pending_object(object_id)
	var/datum/orbital_object/target = resolve_contact(object_id)
	if(!target)
		return FALSE
	has_pending_target = TRUE
	target_object_id = object_id
	return TRUE

/// Marks a free space point as the pending autopilot target.
/datum/orbital_object/shuttle/proc/set_pending_position(x, y, z)
	has_pending_target = TRUE
	target_object_id = null
	target_pos.Set(x, y, z)
	pending_target.Set(x, y, z)

/// Forgets the pending target, disengaging the autopilot if it was using it.
/datum/orbital_object/shuttle/proc/clear_pending_target()
	if(flight_orbit && has_pending_target && !QDELETED(flight_orbit.body))
		has_pending_target = FALSE
		has_target_position = FALSE
		target_object_id = flight_orbit.body.unique_id
		return
	has_pending_target = FALSE
	has_target_position = FALSE
	target_object_id = null
	if(autopilot_mode != AUTOPILOT_OFF)
		disengage_autopilot()
		cut_engines()

/datum/orbital_object/shuttle/Destroy()
	flight_orbit = null
	QDEL_NULL(landing_scene)
	set_stratosphere(null, null)
	if(shuttle_port)
		UnregisterSignal(shuttle_port, COMSIG_QDELETING)
		if(SSsupercruise)
			SSsupercruise.unregister_shuttle_port(shuttle_port, src)
		shuttle_port = null
	if(docked_at && !QDELETED(docked_at))
		docked_at.undock_shuttle(src)
	if(docking_station && docking_station != docked_at && !QDELETED(docking_station))
		docking_station.undock_shuttle(src)
	if(!QDELETED(landing_site))
		landing_site.approaching_shuttles -= src
	landing_site = null
	docked_at = null
	docking_station = null
	// The parent Destroy() removes us from the spatial grid and still needs position.
	QDEL_NULL(thrust)
	QDEL_NULL(hull_geometry)
	QDEL_NULL(attitude)
	QDEL_NULL(angular_velocity)
	held_attitude = null
	steering_target = null
	hold_correction = null
	QDEL_NULL(pending_target)
	QDEL_NULL(target_pos)
	QDEL_NULL(rcs_strafe)
	QDEL_NULL(docked_offset)
	return ..()

/datum/orbital_object/shuttle/get_map_data(datum/orbital_object/shuttle/viewer)
	var/list/data = ..()
	data["priority"] = 10
	data["is_docked"] = is_docked() ? TRUE : FALSE
	data["heading"] = heading
	data["heading_pitch"] = heading_pitch
	data["attitude"] = list(attitude.w, attitude.x, attitude.y, attitude.z)
	data["applied_power"] = applied_power
	if(viewer && viewer != src)
		// Only observable state. A contact cannot reveal private orders,
		// pre-detection trails, predicted paths or another ship's targets.
		viewer.add_contact_motion(data, src)
		return data
	data["position_history"] = position_history
	data["thrust_x"] = thrust.x
	data["thrust_y"] = thrust.y
	data["thrust_z"] = thrust.z
	data["thrust_angle"] = thrust_angle
	data["thrust_pitch"] = thrust_pitch
	data["thrust_power"] = thrust_power
	data["heading_roll"] = heading_roll
	data["angular_velocity"] = list(angular_velocity.x, angular_velocity.y, angular_velocity.z)
	data["max_speed"] = max_speed
	data["autopilot_enabled"] = autopilot_enabled
	data["predicted_path"] = predicted_path
	data["autopilot_phase"] = autopilot_phase
	data["primary_body"] = primary_body?.name
	data["braking_distance"] = round(get_stopping_distance(velocity.Length()), 0.1)
	data["acceleration"] = round(get_thrust_acceleration(), 0.01)
	var/datum/orbital_object/pending_object = has_pending_target ? resolve_contact(target_object_id) : null
	data["hasPendingTarget"] = has_pending_target && (!target_object_id || !!pending_object)
	if(data["hasPendingTarget"])
		var/datum/orbital_vector/marker = pending_object ? pending_object.position : pending_target
		data["pendingTargetX"] = marker.x
		data["pendingTargetY"] = marker.y
		data["pendingTargetZ"] = marker.z
	return data

/datum/orbital_object/shuttle/proc/get_nearby_stations()
	var/list/nearby = list()
	if(!star_system)
		return nearby
	for(var/datum/orbital_object/station/station in star_system.get_stations())
		if(station.in_docking_range(src))
			nearby += station
	return nearby

/datum/orbital_object/shuttle/proc/get_nearby_objects(interaction_range = 30)
	var/list/nearby = list()
	if(!star_system)
		return nearby
	var/datum/orbital_vector/origin = docked_at ? docked_at.position : position
	for(var/datum/orbital_object/obj in star_system.orbital_objects)
		if(origin.DistanceTo(obj.position) <= interaction_range && can_track(obj))
			nearby += obj
	return nearby
