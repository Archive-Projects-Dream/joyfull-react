/// A mobile port moves a single deck. Each owned tile is a unit square with
/// unit mass, matching the flight model. Work relative to the port to avoid
/// subtracting large world coordinates when computing the second moment.
/datum/orbital_hull
	var/turf/origin
	var/port_dir
	var/port_side
	var/port_count
	var/valid_until
	var/mass = 0
	var/center_x = 0
	var/center_y = 0
	/// Polar moment per unit mass in tile². Free spin still uses isotropic inertia.
	var/inertia = 0
	var/bow_x
	var/bow_y
	var/min_x
	var/min_y
	var/max_x
	var/max_y

/datum/orbital_hull/New(obj/docking_port/mobile/port, list/tiles)
	origin = get_turf(port)
	port_dir = port.dir
	port_side = port.port_direction
	port_count = port.turf_count
	valid_until = world.time + 1 SECOND
	// Mobile dir points into the hull. port_direction is relative to the bow.
	var/bow = angle2dir(dir2angle(port_dir) + 180 - dir2angle(port_side))
	bow_x = (bow == EAST) - (bow == WEST)
	bow_y = (bow == NORTH) - (bow == SOUTH)
	min_x = max_x = port.x
	min_y = max_y = port.y
	for(var/turf/tile as anything in tiles)
		if(tile.z != port.z || !port.shuttle_areas[tile.loc])
			continue
		min_x = min(min_x, tile.x)
		max_x = max(max_x, tile.x)
		min_y = min(min_y, tile.y)
		max_y = max(max_y, tile.y)
		var/dx = tile.x - port.x
		var/dy = tile.y - port.y
		mass++
		center_x += dx
		center_y += dy
		inertia += dx*dx + dy*dy
	if(mass)
		center_x /= mass
		center_y /= mass
		inertia = max(0, inertia / mass - center_x*center_x - center_y*center_y) + 1 / 6
		center_x += port.x
		center_y += port.y

/datum/orbital_object/shuttle
	var/datum/orbital_hull/hull_geometry

/datum/orbital_object/shuttle/proc/get_hull_geometry()
	var/obj/docking_port/mobile/port = shuttle_port
	if(!port)
		return null
	var/datum/orbital_hull/hull = hull_geometry
	if(!hull || hull.origin != port.loc || hull.port_dir != port.dir || hull.port_side != port.port_direction || hull.port_count != port.turf_count || world.time >= hull.valid_until)
		hull_geometry = new(port, port.return_turfs())
	return hull_geometry

/// The attachment must belong to this hull. Check the entire exhaust line
/// through its bounding box, including pockets of space inside a split hull.
/datum/orbital_hull/proc/clear_exhaust(obj/docking_port/mobile/port, obj/nozzle, exhaust_dir)
	if(!mass || !nozzle.anchored || !isturf(nozzle.loc) || nozzle.z != port.z || !port.shuttle_areas[get_area(nozzle)])
		return FALSE
	if(!(exhaust_dir in GLOB.cardinals) || nozzle.x < min_x || nozzle.x > max_x || nozzle.y < min_y || nozzle.y > max_y)
		return FALSE
	var/turf/exit = get_step(nozzle, exhaust_dir)
	while(exit)
		if(port.shuttle_areas[exit.loc] || (!isspaceturf(exit) && !isopenspaceturf(exit) && !istype(exit, /turf/template_noop)))
			return FALSE
		for(var/obj/obstacle in exit)
			if(obstacle.density && obstacle.anchored)
				return FALSE
		if(exit.x < min_x || exit.x > max_x || exit.y < min_y || exit.y > max_y)
			break
		exit = get_step(exit, exhaust_dir)
	return TRUE

/// Rotate deck coordinates into +X forward, +Y port, +Z up.
/datum/orbital_hull/proc/local_vector(dx, dy)
	return new /datum/orbital_vector(dx*bow_x + dy*bow_y, dy*bow_x - dx*bow_y, 0)

/datum/orbital_hull/proc/arm(obj/nozzle)
	return local_vector(nozzle.x - center_x, nozzle.y - center_y)

/datum/orbital_hull/proc/reaction(exhaust_dir)
	return local_vector((exhaust_dir == WEST) - (exhaust_dir == EAST), (exhaust_dir == SOUTH) - (exhaust_dir == NORTH))

/// Stock propulsion sprites face the exhaust. Horizon engines face their
/// intake (the heater, for fuel engines). Both produce the opposite reaction.
/obj/machinery/power/shuttle_engine/proc/orbital_exhaust()
	return dir

/obj/machinery/power/shuttle_engine/ship/orbital_exhaust()
	return REVERSE_DIR(dir)

/datum/orbital_attitude/proc/to_world(datum/orbital_vector/local)
	var/datum/orbital_vector/result = forward.Scale(local.x)
	result.AddSelf(port.Scale(local.y))
	return result.AddSelf(up.Scale(local.z))

/datum/orbital_attitude/proc/to_body(datum/orbital_vector/direction)
	return new /datum/orbital_vector(forward.Dot(direction), port.Dot(direction), up.Dot(direction))
