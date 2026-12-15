// Level allocator (Level_Allocator)
//
// Decides where virtual levels and planets live inside the physical z-levels of the world.
//
// The world is made of roots. A root is a stack of consecutive z-levels that share one footprint
// (1..world.maxx by 1..world.maxy), and the footprint is carved into rectangles with a binary cut tree:
// - Flat content (transit space, hotel rooms, away missions) lives in depth 1 roots and shares them.
// - A planetary site can claim a rectangle across consecutive z-levels with ZTRAIT_UP/ZTRAIT_DOWN.
//   Sites with compatible layers can share a root in separate rectangles.
// The traits of a z-level belong to the level and not to the claim inside it, so a root gets them when it is
// created and only serves claims that ask for the same traits.
// BYOND cannot remove z-levels, so roots are never deleted: releasing an allocation scrubs the space and
// puts it back into the pool.

/// The one allocator every virtual level and planet goes through.
GLOBAL_DATUM_INIT(level_allocator, /datum/level_allocator, new)

/datum/level_allocator
	/// Every root that exists, oldest first, so the world fills up from the bottom.
	var/list/datum/level_root/roots = list()
	/// Set while a root is being created: creating z-levels yields, and the levels of a stack must stay consecutive.
	var/growing = FALSE
	/// Allocations that were released and wait for their scrub to finish, oldest first. Their space stays claimed until then.
	var/list/datum/level_allocation/releasing = list()

/**
 * Claims a rectangle of free space, creating a new root when nothing fits. May sleep.
 *
 * Arguments:
 * * width, height - size of the rectangle in turfs
 * * level_traits - for a claim that spans several z-levels: one list of z traits per level, lowest first, and the claim is
 *   as deep as the list is long. The links between the levels are added by the root. Only a root made for the same traits
 *   serves the claim, because the traits belong to the physical levels. Leave it empty for a single level without traits.
 *
 * Returns a /datum/level_allocation, or null when the request can never fit.
 */
/datum/level_allocator/proc/allocate(width, height, list/level_traits)
	if(!length(level_traits))
		level_traits = null
	if(width < 1 || height < 1 || width > world.maxx || height > world.maxy)
		stack_trace("Level allocation of [width]x[height] can never fit a [world.maxx]x[world.maxy] level.")
		return null

	var/datum/level_allocation/allocation = find_room(width, height, level_traits)
	if(allocation)
		return allocation

	// Nothing fits, so the world has to grow. Growing yields, so one caller does it at a time, and a caller
	// that waited looks again first because whoever grew the world before it may have left room behind.
	UNTIL(!growing)
	allocation = find_room(width, height, level_traits)
	if(allocation)
		return allocation

	growing = TRUE
	var/datum/level_root/root = create_root(level_traits)
	growing = FALSE
	if(!root)
		return null
	return claim_in(root, width, height)

/// Gives an allocation back. The space is scrubbed first, detached from the caller's stack, and only then offered again.
/datum/level_allocator/proc/release(datum/level_allocation/allocation)
	if(!allocation || allocation.released)
		return
	// The claim stays on the books until the scrub is done, so nothing is ever placed on top of leftovers.
	// The timer also keeps this out of qdel chains: the scrub deletes atoms, and one of them may be the very
	// thing whose Destroy ended up here.
	allocation.released = TRUE
	if(allocation.planet_state)
		allocation.set_planet_state(PLANET_STACK_UNLOADING)
	releasing += allocation
	addtimer(CALLBACK(src, PROC_REF(finish_release), allocation), 1)

/// Takes back a claim nobody owns any more, which is what a leaked claim looks like. The space is scrubbed like for any other release.
/datum/level_allocator/proc/reclaim(datum/level_root/root, datum/level_node/node)
	if(!node.allocated)
		return
	for(var/datum/level_allocation/pending as anything in releasing)
		if(pending.node == node)
			return
	release(new /datum/level_allocation(root, node, node.width, node.height))

/// Walks the existing roots that serve the wanted traits and claims in the first one that has room.
/datum/level_allocator/proc/find_room(width, height, list/level_traits)
	for(var/datum/level_root/root as anything in roots)
		if(!root.serves(level_traits))
			continue
		var/datum/level_allocation/allocation = claim_in(root, width, height)
		if(allocation)
			return allocation
	return null

/datum/level_allocator/proc/claim_in(datum/level_root/root, width, height)
	var/datum/level_node/spot = root.claim(width, height)
	if(!spot)
		return null
#ifdef TESTING
	root.validate()
#endif
	return new /datum/level_allocation(root, spot, width, height)

/// Creates a root for the given traits out of brand new consecutive z-levels. May sleep.
/datum/level_allocator/proc/create_root(list/level_traits)
	var/datum/level_root/root = new(level_traits)
	// The whole connected stack is known up front. Grow each HUD once, before
	// add_new_zlevel yields between physical levels. Reused roots need no work.
	SSmapping.ensure_plane_offset(root.depth - 1)
	for(var/index in 1 to root.depth)
		// Blanks have a BYOND loc but never enter /area/space's gameplay index.
		// The perimeter and the map reader register only the tiles actually used.
		var/datum/space_level/level = SSmapping.add_new_zlevel(root.get_level_name(index), root.get_level_traits(index), contain_turfs = !root.planet_pool)
		if(!level)
			stack_trace("Level root [root.id] could not create z-level [index] of [root.depth].")
			return null
		// add_new_zlevel is locked, so back to back calls stay consecutive. Someone adding a z by other means would break the stack.
		if(index > 1 && level.z_value != root.levels[index - 1].z_value + 1)
			stack_trace("Level root [root.id] got z[level.z_value] after z[root.levels[index - 1].z_value], the stack is not consecutive.")
			return null
		root.levels += level
	if(root.planet_pool)
		// Reserve all physical Zs first. Preparing blanks yields many times.
		for(var/datum/space_level/level as anything in root.levels)
			// Only new, untouched space can be converted without running Destroy.
			for(var/turf/tile as anything in Z_TURFS(level.z_value))
				if(tile.type == world.turf && !(tile.flags_1 & INITIALIZED_1))
					new /turf/planet_placeholder(tile)
				CHECK_TICK
	roots += root
	log_mapping("LEVEL ALLOCATOR: root [root.id] created, depth [root.depth], from z[root.levels[1].z_value].")
	return root

/// Scrubs what an allocation left behind, then returns its space to the root.
/datum/level_allocator/proc/finish_release(datum/level_allocation/allocation)
	var/datum/level_root/root = allocation.root
	// Remove transparent sky before the terrain it displays. Otherwise every
	// change below it rebuilds a neighbourhood that's about to disappear.
	for(var/index in 1 to root.depth)
		var/datum/space_level/level = root.levels[root.planet_pool ? root.depth - index + 1 : index]
		scrub_region(level.z_value, allocation.low_x, allocation.low_y, allocation.high_x, allocation.high_y, root.planet_pool)
	if(root.planet_pool)
		allocation.set_planet_state(PLANET_STACK_FREE)
	root.free(allocation.node)
	releasing -= allocation
	allocation.root = null
	allocation.node = null
#ifdef TESTING
	root.validate()
#endif

/// Return one layer to its pool's empty type, preserving ghosts and restoring physical Z IDs.
/datum/level_allocator/proc/scrub_region(z_value, low_x, low_y, high_x, high_y, planet_pool = FALSE)
	var/area/space_area = GLOB.areas_by_type[/area/space]
	var/list/turf/block_turfs = block(locate(low_x, low_y, z_value), locate(high_x, high_y, z_value))

	var/static/list/ignored_atoms = typecacheof(list(/mob/dead))
	for(var/turf/turf as anything in block_turfs)
		if(planet_pool)
			SSair.remove_from_active(turf)
			SSair.adjacent_rebuild -= turf
			SSair.high_pressure_delta -= turf
			SSair.active_super_conductivity -= turf
			for(var/turf/neighbor as anything in turf.atmos_adjacent_turfs)
				neighbor?.atmos_adjacent_turfs?.Remove(turf)
			turf.atmos_adjacent_turfs = null
			CHECK_TICK
		for(var/atom/movable/thing as anything in turf.contents)
			// A thing that is already being deleted is the one whose Destroy led here, deleting it twice crashes.
			if(ignored_atoms[thing.type] || QDELETED(thing))
				continue
			// Lighting objects refuse ordinary deletion while still attached.
			qdel(thing, force = planet_pool && thing == turf.lighting_object)
			// DO NOT CHECK_TICK HERE. IT CAN CAUSE ITEMS TO GET LEFT BEHIND

	var/list/area/isolated_areas = list()
	var/list/nav_batch = planet_pool ? list() : null
	for(var/turf/turf as anything in block_turfs)
		if(planet_pool)
			// Destroy the live turf normally, but never initialize space or enqueue
			// AfterChange, starlight, smoothing or atmospheric work for the blank.
			if(length(turf.contents))
				// null selects empty()'s default turf, creating live space first.
				turf.empty(FALSE)
			if(turf.type != /turf/planet_placeholder)
				turf.ChangeTurf(/turf/planet_placeholder, null, CHANGETURF_IGNORE_AIR|CHANGETURF_DEFER_CHANGE|CHANGETURF_NO_AREA_CHANGE)
			SSair.adjacent_rebuild -= turf
		else
			turf.empty(RESERVED_TURF_TYPE, RESERVED_TURF_TYPE, null, CHANGETURF_IGNORE_AIR|CHANGETURF_DEFER_CHANGE)
		var/area/old_area = get_area(turf)
		if(old_area.is_isolated_map_area)
			isolated_areas[old_area] = TRUE
		if(planet_pool && old_area == space_area)
			// A perimeter tile or explicit space model already has the right loc.
			if(length(space_area.turfs_by_zlevel) >= z_value)
				space_area.turfs_by_zlevel[z_value]?.Remove(turf)
		else
			turf.change_area(old_area, space_area, register_turf = !planet_pool)
		// Back to the physical z default, which means "not in a virtual level".
		turf.virtual_z = turf.z
		if(planet_pool && SSnavmap.initialized)
			// The perimeter is still impassable, but the old paths inside must vanish.
			SSnavmap.publish_nav_cost_flags(turf, NONE)
			nav_batch += list(turf.x, turf.y, turf.z, NAV_BAKED, NONE)
			if(length(nav_batch) >= 5000)
				navmap_pathfinder_bulk_update(nav_batch)
				nav_batch.Cut()
		CHECK_TICK
	if(length(nav_batch))
		navmap_pathfinder_bulk_update(nav_batch)

	for(var/area/old_area as anything in isolated_areas)
		if(!old_area.has_contained_turfs())
			qdel(old_area)

	if(planet_pool)
		return
	for(var/turf/turf as anything in block_turfs)
		turf.AfterChange(CHANGETURF_IGNORE_AIR)
		// The inside is empty space and needs no smoothing, only the border has to meet its neighbours.
		if(turf.x != low_x && turf.x != high_x && turf.y != low_y && turf.y != high_y)
			CHECK_TICK
			continue
		QUEUE_SMOOTH(turf)
		QUEUE_SMOOTH_NEIGHBORS(turf)
		CHECK_TICK

/// A stack of consecutive z-levels sharing one footprint, which is carved into rectangles by a cut tree.
/datum/level_root
	/// Only generated sites request this trait. Flat and authored maps keep ordinary space.
	var/planet_pool = FALSE
	var/id
	var/static/next_id = 0
	/// How many z-levels the stack has. Fixed for the whole life of the root.
	var/depth
	/// The traits the levels were created with, one list per level and lowest first. Null for a single level without traits.
	var/list/level_traits
	/// The physical levels, lowest first.
	var/list/datum/space_level/levels = list()
	/// The whole footprint. A leaf is a free or claimed rectangle, anything else is a cut into two halves.
	var/datum/level_node/tree

/datum/level_root/New(list/new_level_traits)
	id = ++next_id
	depth = max(1, length(new_level_traits))
	if(length(new_level_traits))
		var/list/first_traits = new_level_traits[1]
		planet_pool = !!first_traits[ZTRAIT_PLANET_POOL]
		level_traits = list()
		for(var/list/traits as anything in new_level_traits)
			level_traits += list(traits.Copy())
	tree = new /datum/level_node(1, 1, world.maxx, world.maxy)

/datum/level_root/proc/get_level_name(index)
	if(depth == 1)
		return "Level Pool [id]"
	return "Level Stack [id] ([index]/[depth])"

/// Whether the levels of this root were made for the wanted traits, which is what decides if a claim may share the root.
/datum/level_root/proc/serves(list/wanted_traits)
	return deep_compare_list(level_traits, wanted_traits)

/// The traits of a level of this root: the ones it was made for, plus the links to the neighbours that make a stack a stack.
/datum/level_root/proc/get_level_traits(index)
	var/list/own_traits = length(level_traits) ? level_traits[index] : null
	. = own_traits ? own_traits.Copy() : list()
	if(index > 1)
		.[ZTRAIT_DOWN] = TRUE
	if(index < depth)
		.[ZTRAIT_UP] = TRUE

/// Claims a rectangle anchored at the origin of the returned node, or returns null when nothing fits.
/// The tightest free leaf that is big enough is cut down to the size that was asked for.
/datum/level_root/proc/claim(width, height)
	var/datum/level_node/spot = find_spot(width, height)
	if(!spot)
		return null
	spot = spot.carve(width, height)
	spot.allocated = TRUE
	return spot

/// Best fit: the free leaf that is big enough and wastes the least area, an exact fit wins right away.
/datum/level_root/proc/find_spot(width, height)
	var/datum/level_node/best
	var/best_waste
	var/list/datum/level_node/pending = list(tree)
	while(length(pending))
		var/datum/level_node/node = pending[length(pending)]
		pending.len--
		if(node.first)
			pending += node.second
			pending += node.first
			continue
		if(node.allocated || node.width < width || node.height < height)
			continue
		var/waste = node.width * node.height - width * height
		if(!best || waste < best_waste)
			best = node
			best_waste = waste
			if(!waste)
				break
	return best

/// Frees a claimed leaf and folds every pair of free siblings back into the cell they were cut from.
/datum/level_root/proc/free(datum/level_node/node)
	node.allocated = FALSE
	var/datum/level_node/current = node
	while(current.parent)
		var/datum/level_node/parent = current.parent
		if(!parent.first.is_free_leaf() || !parent.second.is_free_leaf())
			break
		QDEL_NULL(parent.first)
		QDEL_NULL(parent.second)
		current = parent

#ifdef TESTING
/// Checks the invariants the tree depends on and crashes on the first one that does not hold.
/datum/level_root/proc/validate()
	var/list/datum/level_node/leaves = list()
	var/list/datum/level_node/pending = list(tree)
	while(length(pending))
		var/datum/level_node/node = pending[length(pending)]
		pending.len--
		if(!node.first)
			leaves += node
			continue
		if(node.allocated || !node.second || node.first.parent != node || node.second.parent != node)
			CRASH("Level root [id] has a malformed cut at [node.low_x],[node.low_y].")
		if(node.first.is_free_leaf() && node.second.is_free_leaf())
			CRASH("Level root [id] left two free siblings unmerged at [node.low_x],[node.low_y].")
		pending += node.first
		pending += node.second

	var/covered = 0
	for(var/i in 1 to length(leaves))
		var/datum/level_node/leaf = leaves[i]
		covered += leaf.width * leaf.height
		if(leaf.width < 1 || leaf.height < 1 || leaf.low_x < tree.low_x || leaf.low_y < tree.low_y || leaf.low_x + leaf.width > tree.low_x + tree.width || leaf.low_y + leaf.height > tree.low_y + tree.height)
			CRASH("Level root [id] has a leaf outside of its footprint at [leaf.low_x],[leaf.low_y].")
		for(var/j in (i + 1) to length(leaves))
			var/datum/level_node/other = leaves[j]
			if(leaf.low_x < other.low_x + other.width && other.low_x < leaf.low_x + leaf.width && leaf.low_y < other.low_y + other.height && other.low_y < leaf.low_y + leaf.height)
				CRASH("Level root [id] has overlapping leaves at [leaf.low_x],[leaf.low_y] and [other.low_x],[other.low_y].")
	if(covered != tree.width * tree.height)
		CRASH("Level root [id] leaves cover [covered] turfs of [tree.width * tree.height].")
#endif

/// One cell of a root's cut tree.
/datum/level_node
	var/low_x
	var/low_y
	var/width
	var/height
	var/datum/level_node/parent
	/// The halves this cell was cut into: left/bottom and right/top. Both exist or neither does.
	var/datum/level_node/first
	var/datum/level_node/second
	/// Only leaves are ever claimed.
	var/allocated = FALSE

/datum/level_node/New(new_low_x, new_low_y, new_width, new_height, datum/level_node/new_parent)
	low_x = new_low_x
	low_y = new_low_y
	width = new_width
	height = new_height
	parent = new_parent

/datum/level_node/Destroy()
	// Parent and children point at each other, so the links have to be cut for the nodes to ever be freed.
	parent = null
	first = null
	second = null
	return ..()

/datum/level_node/proc/is_free_leaf()
	return !first && !allocated

/// Cuts a free leaf into a left part of the given width and the rest. Returns the left part.
/datum/level_node/proc/split_x(left_width)
	first = new /datum/level_node(low_x, low_y, left_width, height, src)
	second = new /datum/level_node(low_x + left_width, low_y, width - left_width, height, src)
	return first

/// Cuts a free leaf into a bottom part of the given height and the rest. Returns the bottom part.
/datum/level_node/proc/split_y(bottom_height)
	first = new /datum/level_node(low_x, low_y, width, bottom_height, src)
	second = new /datum/level_node(low_x, low_y + bottom_height, width, height - bottom_height, src)
	return first

/// Cuts a free leaf down to a piece of exactly the wanted size at its origin and returns that piece.
/// The direction with the bigger leftover is cut first, so what remains stays in as few and as large rectangles as possible.
/datum/level_node/proc/carve(want_width, want_height)
	var/datum/level_node/piece = src
	var/spare_x = width - want_width
	var/spare_y = height - want_height
	if(spare_x > spare_y)
		piece = piece.split_x(want_width)
		if(spare_y > 0)
			piece = piece.split_y(want_height)
	else
		if(spare_y > 0)
			piece = piece.split_y(want_height)
		if(spare_x > 0)
			piece = piece.split_x(want_width)
	return piece

/// A claim on a rectangle of one root. Keep it for as long as the space is in use and hand it to release() when done.
/datum/level_allocation
	var/datum/level_root/root
	var/datum/level_node/node
	var/low_x
	var/low_y
	var/high_x
	var/high_y
	/// Z of the lowest level the claim spans. The claim covers as many consecutive levels as the root is deep.
	var/low_z
	/// Set by release(), the space is not reusable until the scrub that follows is done.
	var/released = FALSE

/datum/level_allocation/New(datum/level_root/new_root, datum/level_node/new_node, width, height)
	root = new_root
	node = new_node
	low_x = node.low_x
	low_y = node.low_y
	high_x = low_x + width - 1
	high_y = low_y + height - 1
	low_z = root.levels[1].z_value

/// Z of the level at the given position of the stack, 1 being the lowest.
/datum/level_allocation/proc/get_z(index = 1)
	return root.levels[index].z_value

/// A copy of the traits of the level at the given position of the stack, 1 being the lowest. The level is shared with every other
/// claim of the root, so these are what the level is, not something the claim could change.
/datum/level_allocation/proc/get_level_traits(index = 1)
	return root.get_level_traits(index)
