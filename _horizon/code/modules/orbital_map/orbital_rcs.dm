/// One wall pod contains an outward nozzle and smaller tangential jets.
/// Its three output components share one flow limit. A jet cannot blow back
/// through its own wall. The mounting arm is planar even for vertical thrust.
/datum/orbital_jet
	var/datum/component/plumbing/orbital_rcs/feed
	var/datum/orbital_vector/lever
	var/datum/orbital_vector/normal
	var/datum/orbital_vector/force = new

/datum/orbital_jet/New(datum/component/plumbing/orbital_rcs/pod, datum/orbital_hull/hull, radius)
	feed = pod
	var/obj/nozzle = pod.parent
	lever = hull.arm(nozzle).ScaleSelf(1 / radius)
	normal = hull.reaction(nozzle.dir)

/// Project a force correction onto the physical outlets. The adjoint of
/// r × F is residual_torque × r. lever.z is zero on a single deck.
/datum/orbital_jet/proc/adjust(datum/orbital_vector/linear, datum/orbital_vector/rotational, gain)
	var/fx = force.x + gain * (linear.x - rotational.z * lever.y)
	var/fy = force.y + gain * (linear.y + rotational.z * lever.x)
	var/fz = force.z + gain * (linear.z + rotational.x * lever.y - rotational.y * lever.x)
	if(normal.x)
		fx = normal.x * max(0, fx * normal.x)
		fy = clamp(fy, -0.65, 0.65)
	else
		fy = normal.y * max(0, fy * normal.y)
		fx = clamp(fx, -0.65, 0.65)
	force.Set(fx, fy, fz)
	var/load = force.Length()
	if(load > 1)
		force.ScaleSelf(1 / load)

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

/// Compute the closest feasible combination of force and moment together.
/// A common gradient step keeps symmetric pairs symmetric. Its denominator
/// bounds the squared norm of the stacked force/moment allocation matrix.
/datum/orbital_object/shuttle/proc/fire_rcs(dt, datum/orbital_vector/turn, datum/orbital_vector/translation)
	if(!turn && !translation)
		return
	var/list/ready = list()
	if(!get_rcs_module_count(ready))
		return
	var/datum/orbital_hull/hull = get_hull_geometry()
	var/radius = sqrt(hull.inertia)
	var/linear_step = acceleration * 0.4 * dt
	// Calibrate the existing turn acceleration at a three-tile radius of gyration.
	var/angular_step = angular_acceleration * dt * 3 / radius
	var/datum/orbital_vector/target_force = translation ? attitude.to_body(translation).ScaleSelf(1 / linear_step) : new()
	var/datum/orbital_vector/target_moment = turn ? turn.Scale(1 / angular_step) : new()
	var/list/jets = list()
	var/weight = 0
	for(var/datum/component/plumbing/orbital_rcs/pod as anything in ready)
		var/datum/orbital_jet/jet = new(pod, hull, radius)
		jets += jet
		weight += 1 + jet.lever.Dot(jet.lever)

	var/datum/orbital_vector/residual = target_force.Copy()
	var/datum/orbital_vector/error = target_moment.Copy()
	for(var/pass_index in 1 to 8)
		if(residual.Dot(residual) + error.Dot(error) < 0.00000001)
			break
		for(var/datum/orbital_jet/jet as anything in jets)
			jet.adjust(residual, error, 1 / weight)
		residual.Set(target_force.x, target_force.y, target_force.z)
		error.Set(target_moment.x, target_moment.y, target_moment.z)
		for(var/datum/orbital_jet/jet as anything in jets)
			var/datum/orbital_vector/force = jet.force
			var/datum/orbital_vector/arm = jet.lever
			residual.x -= force.x
			residual.y -= force.y
			residual.z -= force.z
			error.x -= arm.y * force.z
			error.y += arm.x * force.z
			error.z -= arm.x * force.y - arm.y * force.x

	// Charge each feed once for its own pulse, then apply only delivered
	// forces. A nearly empty shared reservoir can leave a pair unbalanced.
	var/datum/orbital_vector/net_force = new()
	var/datum/orbital_vector/net_moment = new()
	for(var/datum/orbital_jet/jet as anything in jets)
		var/load = jet.force.Length()
		if(load < 0.00001)
			continue
		var/amount = max(CHEMICAL_VOLUME_ROUNDING, round(load * dt, CHEMICAL_VOLUME_ROUNDING))
		jet.force.ScaleSelf(jet.feed.water_supply(amount))
		net_force.AddSelf(jet.force)
		net_moment.AddSelf(jet.lever.Cross(jet.force))
	angular_velocity.AddSelf(net_moment.ScaleSelf(angular_step))
	var/magnitude = net_force.Length()
	if(magnitude > 0.00001)
		var/datum/orbital_vector/direction = attitude.to_world(net_force).ScaleSelf(1 / magnitude)
		velocity.AddSelf(direction.ScaleSelf(min(magnitude * linear_step, available_delta_v(velocity, direction, max_speed))))
