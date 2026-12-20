/// Use hull-relative labels even after docking rotates the map footprint.
/datum/orbital_hull/proc/exhaust_label(exhaust)
	var/datum/orbital_vector/push = reaction(exhaust)
	if(push.x)
		return push.x > 0 ? "Aft" : "Fore"
	return push.y > 0 ? "Starboard" : "Port"

/// Read connected holders once, even if multiple nozzles or supply ports
/// share them. A mixed tank only contributes the water it actually contains.
/datum/orbital_object/shuttle/proc/rcs_telemetry()
	var/list/nozzles = list()
	var/list/holders = list()
	var/list/lines = list()
	var/list/reserves = list()
	var/online = 0
	var/water = 0
	var/capacity = 0
	var/datum/orbital_hull/shape = get_hull_geometry()
	for(var/area/hull as anything in shuttle_port?.shuttle_areas)
		for(var/datum/component/plumbing/orbital_rcs/pod as anything in hull.orbital_rcs_pods)
			if(QDELETED(pod) || get_area(pod.parent) != hull)
				continue
			var/obj/nozzle = pod.parent
			var/status = pod_status(pod)
			if(status == "Ready")
				online++
			var/datum/ductnet/net = pod.ducts["[pod.demand_connects]"]
			var/line_id = 0
			if(length(net?.ducts))
				line_id = lines[net]
				if(!line_id)
					line_id = length(lines) + 1
					lines[net] = line_id
					var/stored = 0
					var/volume = 0
					for(var/datum/component/plumbing/source as anything in net.suppliers)
						var/datum/reagents/tank = source.reagents
						if(QDELETED(tank) || holders[tank])
							continue
						holders[tank] = TRUE
						stored += tank.get_reagent_amount(/datum/reagent/water)
						volume += tank.maximum_volume
					water += stored
					capacity += volume
					reserves += list(list("water" = round(stored, 0.01), "capacity" = volume))
			nozzles += list(list(
				"face" = shape.exhaust_label(nozzle.dir),
				"status" = status,
				"line" = line_id,
				"arm" = round(shape.arm(nozzle).Length(), 0.1),
			))
	return list("pods" = nozzles, "ready" = online, "water" = round(water, 0.01), "capacity" = capacity, "lines" = reserves)

/// One wall pod contains an outward nozzle and smaller tangential jets.
/// Its three output components share one flow limit. A jet cannot blow back
/// through its own wall. The mounting arm is planar even for vertical thrust.
/datum/orbital_jet
	var/datum/component/plumbing/orbital_rcs/feed
	var/datum/orbital_vector/lever
	var/datum/orbital_vector/normal
	/// Usable torque and translation along the requested axes, before throttling.
	var/moment = 0
	var/push = 0
	var/turn_load = 0
	var/move_load = 0

/datum/orbital_jet/New(datum/component/plumbing/orbital_rcs/pod, datum/orbital_hull/hull)
	feed = pod
	var/obj/nozzle = pod.parent
	lever = hull.arm(nozzle)
	normal = hull.reaction(nozzle.dir)

/// The outward nozzle pushes inward. Smaller tangential jets and the
/// vertical outlets let a single-deck ship control pitch and roll too.
/datum/orbital_jet/proc/outlet_force(datum/orbital_vector/direction)
	var/datum/orbital_vector/force = direction.GetNormalized()
	if(normal.x)
		force.x = normal.x * max(0, force.x * normal.x)
		force.y = clamp(force.y, -0.65, 0.65)
	else
		force.y = normal.y * max(0, force.y * normal.y)
		force.x = clamp(force.x, -0.65, 0.65)
	return force

/// For a turn about u the useful jet direction is u × r. Only the
/// component of r × F along u contributes to the requested rotation.
/datum/orbital_jet/proc/measure(datum/orbital_vector/axis, datum/orbital_vector/course)
	if(axis)
		var/datum/orbital_vector/force = outlet_force(axis.Cross(lever))
		moment = max(0, axis.Dot(lever.Cross(force)))
		turn_load = force.Length()
	if(course)
		var/datum/orbital_vector/force = outlet_force(course)
		push = max(0, course.Dot(force))
		move_load = force.Length()

/datum/orbital_object/shuttle/proc/pod_status(datum/component/plumbing/orbital_rcs/pod)
	var/obj/nozzle = pod.parent
	if(!nozzle.anchored || !iswallturf(nozzle.loc))
		return "Loose"
	if(!get_hull_geometry().clear_exhaust(shuttle_port, nozzle, nozzle.dir))
		return "Blocked"
	if(!pod.water_supply())
		return "Dry"
	return "Ready"

/datum/orbital_object/shuttle/proc/get_rcs_module_count(list/ready)
	var/count = 0
	for(var/area/hull as anything in shuttle_port?.shuttle_areas)
		for(var/datum/component/plumbing/orbital_rcs/pod as anything in hull.orbital_rcs_pods)
			if(QDELETED(pod) || get_area(pod.parent) != hull || pod_status(pod) != "Ready")
				continue
			count++
			if(ready)
				ready += pod
	return count

/// Steering changes body rates only. Translation is a separate, explicit
/// command. Allocate each pod's flow once even when both are requested.
/datum/orbital_object/shuttle/proc/fire_rcs(dt, datum/orbital_vector/turn, datum/orbital_vector/translation)
	if(dt <= 0 || (!turn && !translation))
		return
	var/list/ready = list()
	if(!get_rcs_module_count(ready))
		return
	var/datum/orbital_hull/hull = get_hull_geometry()
	var/datum/orbital_vector/axis = turn?.GetNormalized()
	var/datum/orbital_vector/course = translation ? attitude.to_body(translation).GetNormalized() : null
	// A three-tile reference arm preserves the existing angular tuning.
	var/turn_step = angular_acceleration * 3 * dt / hull.inertia
	var/move_step = acceleration * ORBITAL_RCS_HOLD_ACCEL_SCALE * dt
	var/list/jets = list()
	var/available_turn = 0
	var/available_move = 0
	for(var/datum/component/plumbing/orbital_rcs/pod as anything in ready)
		var/datum/orbital_jet/jet = new(pod, hull)
		jet.measure(axis, course)
		available_turn += jet.moment * turn_step
		available_move += jet.push * move_step
		jets += jet

	var/turn_duty = available_turn > 0 ? min(1, turn.Length() / available_turn) : 0
	var/move_duty = available_move > 0 ? min(1, translation.Length() / available_move) : 0
	var/rotation = 0
	var/movement = 0
	for(var/datum/orbital_jet/jet as anything in jets)
		var/load = jet.turn_load * turn_duty + jet.move_load * move_duty
		if(load <= 0.00001)
			continue
		var/amount = CEILING(min(1, load) * dt, CHEMICAL_VOLUME_ROUNDING)
		var/delivery = jet.feed.water_supply(amount) / max(1, load)
		rotation += delivery * jet.moment * turn_duty * turn_step
		movement += delivery * jet.push * move_duty * move_step
	if(rotation > 0)
		angular_velocity.AddSelf(axis.ScaleSelf(rotation))
	if(movement > 0)
		velocity.AddSelf(translation.GetNormalized().ScaleSelf(movement))
