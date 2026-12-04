// MARK: Z stack
// The levels of a multi-Z map are real z levels linked by ZTRAIT_UP and ZTRAIT_DOWN, the same as the levels of a station. Openspace, shooting
// and the render (every level of a stack has its own plane offset) work through them. A common turf reservation would put the levels side by side on one z.
// The stacks are never deleted, a z level cannot be: a stack of a height is created once and reused by the next rounds.

/datum/turf_reservation/arena_stack
	/// z values of the levels, the lowest first. The same order as bottom_left_turfs and top_right_turfs, and the levels of the map file
	var/list/stack

/datum/turf_reservation/arena_stack/reserve(width, height, z_size, z_reservation)
	if(width + 2 * ARENA_STACK_BORDER > world.maxx || height + 2 * ARENA_STACK_BORDER > world.maxy)
		return FALSE
	stack = SSarena.take_stack(z_size)
	if(!length(stack))
		return FALSE
	src.width = width
	src.height = height
	src.z_size = z_size
	for(var/z_level in stack)
		// The same place on every level, so the stairs and the openspace meet
		var/turf/bottom_left = locate(ARENA_STACK_BORDER, ARENA_STACK_BORDER, z_level)
		var/turf/top_right = locate(bottom_left.x + width - 1, bottom_left.y + height - 1, z_level)
		bottom_left_turfs += bottom_left
		top_right_turfs += top_right
		reserved_turfs += block(bottom_left, top_right)
		for(var/turf/cordon_turf as anything in CORNER_OUTLINE(bottom_left, width, height))
			cordon_turfs += cordon_turf
			SSarena.put_turf_in_area(cordon_turf, GLOB.areas_by_type[/area/misc/cordon] || new /area/misc/cordon)
			cordon_turf.empty(/turf/cordon, /turf/cordon)
		CHECK_TICK
	return TRUE

/datum/turf_reservation/arena_stack/Release()
	var/list/release_turfs = reserved_turfs + cordon_turfs
	var/list/freed_stack = stack
	reserved_turfs = list()
	cordon_turfs = list()
	bottom_left_turfs.Cut()
	top_right_turfs.Cut()
	stack = null
	z_size = 0
	if(length(freed_stack))
		INVOKE_ASYNC(SSarena, TYPE_PROC_REF(/datum/controller/subsystem/arena, clear_stack), freed_stack, release_turfs)

// MARK: Subsystem
/// Gives a stack of the height: a free one, or the levels are created
/datum/controller/subsystem/arena/proc/take_stack(height)
	var/key = "[height]"
	UNTIL(!clearing_stacks[key]) // a stack of this height is being cleared, it comes back soon
	var/list/free_of_height = free_stacks[key]
	if(length(free_of_height))
		var/list/free_stack = free_of_height[length(free_of_height)]
		free_of_height.len--
		return free_stack
	var/list/created = list()
	for(var/level in 1 to height)
		// Gravity is a trait of the level: an arena stack has no generators
		var/list/traits = list(ZTRAIT_GRAVITY = STANDARD_GRAVITY)
		if(level > 1)
			traits[ZTRAIT_DOWN] = TRUE
		if(level < height)
			traits[ZTRAIT_UP] = TRUE
		var/datum/space_level/new_level = SSmapping.add_new_zlevel("Arena [height]Z level [level]", traits)
		// Nobody must take a z between the levels of a stack, the link between them is the neighbour z
		if(length(created) && new_level.z_value != created[length(created)] + 1)
			CRASH("The levels of an arena stack are not in a row: [new_level.z_value] after [created[length(created)]].")
		created += new_level.z_value
	return created

/// Empties the turfs of a released reservation and gives the stack back
/datum/controller/subsystem/arena/proc/clear_stack(list/stack, list/turfs)
	var/key = "[length(stack)]"
	clearing_stacks[key]++
	var/area/space_area = GLOB.areas_by_type[world.area]
	for(var/turf/to_clear as anything in turfs)
		to_clear.empty(RESERVED_TURF_TYPE, RESERVED_TURF_TYPE, null, CHANGETURF_IGNORE_AIR)
		put_turf_in_area(to_clear, space_area)
		CHECK_TICK
	LAZYINITLIST(free_stacks[key])
	free_stacks[key] += list(stack)
	clearing_stacks[key]--

/// The turf leaves its area and joins another one
/datum/controller/subsystem/arena/proc/put_turf_in_area(turf/target, area/new_area)
	var/area/old_area = target.loc
	if(old_area == new_area)
		return
	LISTASSERTLEN(old_area.turfs_to_uncontain_by_zlevel, target.z, list())
	LISTASSERTLEN(new_area.turfs_by_zlevel, target.z, list())
	old_area.turfs_to_uncontain_by_zlevel[target.z] += target
	new_area.turfs_by_zlevel[target.z] += target
	new_area.contents += target
	// The lighting of the area for the turfs of the lower levels is an overlay of the turf
	target.on_change_area(old_area, new_area)
