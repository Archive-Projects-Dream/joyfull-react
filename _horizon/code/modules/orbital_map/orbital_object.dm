/**
 * # Orbital Object
 *
 * Represents an object in orbital space (supercruise).
 * Has a position and velocity, gets updated by SSsupercruise.
 */
/datum/orbital_object
	/// Unique identifier, stable for the lifetime of the object and never
	/// recycled. The old "\ref[src]" id could be handed to a new datum after
	/// the original was deleted, which made find_object() return the wrong
	/// object for a stale id.
	var/unique_id = ""
	/// Display name
	var/name = "Unknown Object"
	/// Mass of the object in solar masses
	var/mass = 0
	/// Radius of the object in arbitrary space units
	var/radius = 1
	/// Position of the object. (0, 0, 0) is the center of the map.
	var/datum/orbital_vector/position
	/// Velocity of the object
	var/datum/orbital_vector/velocity
	/// Render mode for UI (default, planet, shuttle, etc)
	var/render_mode = RENDER_MODE_DEFAULT
	/// Color for rendering
	var/supercruise_color = "#c17a23"
	/// The star system this object belongs to
	var/datum/overmap_star_system/star_system = null

	var/velocity_multiplier = 1
	var/static_object = FALSE
	var/ignore_gravity = FALSE

	/// Monotonic counter backing unique_id, so ids are never recycled.
	var/static/id_counter = 0

/datum/orbital_object/New(x_pos = 0, y_pos = 0, z_pos = 0, datum/overmap_star_system/spawn_system = null)
	. = ..()
	id_counter++
	unique_id = "orbital_[id_counter]"
	position = new(x_pos, y_pos, z_pos)
	velocity = new()

	if(!spawn_system)
		spawn_system = SSsupercruise.get_default_system()
	if(spawn_system)
		spawn_system.add_object(src)

/datum/orbital_object/Destroy()
	if(star_system)
		star_system.remove_object(src)
	QDEL_NULL(position)
	QDEL_NULL(velocity)
	return ..()

/datum/orbital_object/process(seconds_per_tick)
	if(static_object || ignore_gravity || !star_system)
		return

	var/datum/orbital_vector/total_accel = new()
	var/datum/orbital_object/dominant_body = null
	var/max_pull = 0

	// Find the dominating body, the sphere of influence we are in.
	for(var/datum/orbital_object/body in star_system.orbital_objects)
		if(!body.mass || body == src)
			continue
		var/datum/orbital_vector/delta = body.position.Subtract(position)
		var/dist_sq = delta.Dot(delta)
		if(dist_sq > 1000000)
			continue
		var/pull = body.mass / max(dist_sq, 1)
		if(pull > max_pull)
			max_pull = pull
			dominant_body = body

	// Acceleration from the dominating body.
	if(dominant_body)
		var/datum/orbital_vector/delta = dominant_body.position.Subtract(position)
		var/dist = max(delta.Length(), 0.1)
		var/pull = dominant_body.mass / (dist * dist)
		var/datum/orbital_vector/norm = delta.GetNormalized()
		total_accel.AddSelf(norm.Scale(pull))

	// A weak pull from the central star keeps long term orbits stable.
	if(star_system.central_star && dominant_body != star_system.central_star)
		var/datum/orbital_vector/delta = star_system.central_star.position.Subtract(position)
		var/dist = max(delta.Length(), 0.1)
		var/pull = star_system.central_star.mass / (dist * dist) * 0.05
		var/datum/orbital_vector/norm = delta.GetNormalized()
		total_accel.AddSelf(norm.Scale(pull))

	velocity.AddSelf(total_accel.ScaleSelf(seconds_per_tick))
	var/old_x = position.x
	var/old_y = position.y
	var/old_z = position.z
	position.AddSelf(velocity.Scale(seconds_per_tick * velocity_multiplier))
	// Keep the collision grid honest: without this every moving object stays
	// registered in the cell it spawned in, and collision detection reads
	// stale positions.
	star_system.on_body_moved(src, old_x, old_y, old_z)
	check_collisions()

/**
 * Moves the object to a new position and keeps the star system's spatial grid
 * in sync. Use this instead of writing to position directly: the grid is what
 * collision detection reads, and a stale cell means missed or phantom hits.
 */
/datum/orbital_object/proc/set_position(x_pos, y_pos, z_pos)
	var/old_x = position.x
	var/old_y = position.y
	var/old_z = position.z
	position.Set(x_pos, y_pos, z_pos)
	if(star_system)
		star_system.on_body_moved(src, old_x, old_y, old_z)

/datum/orbital_object/proc/check_collisions()
	return

/**
 * Releases a shuttle docked at this object. Stations and planets override it.
 * Returns null on success or an error message.
 */
/datum/orbital_object/proc/undock_shuttle(datum/orbital_object/shuttle/target_shuttle)
	return "[name] has no docking ports"

/datum/orbital_object/proc/get_map_data()
	return list(
		"id" = unique_id,
		"name" = name,
		"position_x" = position.x,
		"position_y" = position.y,
		"position_z" = position.z,
		"velocity_x" = velocity.x,
		"velocity_y" = velocity.y,
		"velocity_z" = velocity.z,
		"radius" = radius,
		"render_mode" = render_mode,
		"vel_mult" = velocity_multiplier,
		"priority" = 0,
		"supercruise_color" = supercruise_color,
		"system_id" = star_system?.system_id
	)

/datum/orbital_object/proc/interact(datum/orbital_object/shuttle/interacting_shuttle, mob/user, obj/machinery/computer/shuttle_flight/flight_console = null)
	to_chat(user, span_notice("You examine [name] from a distance. Nothing happens."))
	return null
