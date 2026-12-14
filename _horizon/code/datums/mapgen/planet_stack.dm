/// Virtual level ID -> current non-active stack state.
GLOBAL_ALIST_EMPTY(inactive_planet_levels)

/// Inert storage for unclaimed coordinates in the procedural planet pool.
/// Deliberately outside /turf/open, including /space, so starlight and air ignore it.
/turf/planet_placeholder
	name = "unallocated"
	icon = null
	density = TRUE
	blocks_air = TRUE
	init_air = FALSE
	space_lit = TRUE
	skip_minimap_rendering = TRUE

/turf/planet_placeholder/New()
	SHOULD_CALL_PARENT(FALSE)
	virtual_z = z

/// No area lighting or navigation updates while the slot has no terrain.
/turf/planet_placeholder/on_change_area(area/old_area, area/new_area)
	return

/// Lighting corners belong to coordinates and can also belong to an adjacent site.
/// Keep those references and the virtual level across direct construction.
/turf/planet_placeholder/proc/materialize(turf_type)
	var/level_id = virtual_z
	var/datum/lighting_corner/ne = lighting_corner_NE
	var/datum/lighting_corner/nw = lighting_corner_NW
	var/datum/lighting_corner/se = lighting_corner_SE
	var/datum/lighting_corner/sw = lighting_corner_SW
	var/turf/created = new turf_type(src)
	created.virtual_z = level_id
	created.lighting_corner_NE = ne
	created.lighting_corner_NW = nw
	created.lighting_corner_SE = se
	created.lighting_corner_SW = sw
	return created

/// Only the generated-map reader may replace these placeholders directly. Keep
/// the regular parser for area ownership, var edits, object order and tick checks.
/datum/parsed_map/planet_stack
	isolate_areas = TRUE

/// The Rust writer emits exactly one full-height TGM column per X, then per Z.
/// Reject missing, duplicated or shifted columns before changing area membership.
/datum/parsed_map/planet_stack/proc/valid_shape(size, depth)
	if(!parsed_bounds || key_len != line_len || length(gridSets) != size * depth)
		return FALSE
	var/index = 0
	for(var/z_index in 1 to depth)
		for(var/x_index in 1 to size)
			var/datum/grid_set/column = gridSets[++index]
			if(column.xcrd != x_index || column.zcrd != z_index || column.ycrd != size || length(column.gridLines) != size)
				return FALSE
	return TRUE

/// Keep the map loader usable if a model fails during construction.
/datum/parsed_map/planet_stack/proc/load_into(datum/level_allocation/stack)
	if(stack.released || stack.planet_state != PLANET_STACK_LOADING)
		return FALSE
	try
		return load(stack.low_x + 1, stack.low_y + 1, stack.low_z, crop_map = TRUE, no_changeturf = TRUE, place_on_top = FALSE)
	catch(var/exception/error)
		if(loading)
			SSatoms.map_loader_stop(REF(src))
			loading = FALSE
			Master.StopLoadingMap()
		throw error

/datum/parsed_map/planet_stack/create_atom(path, turf/crds)
	if(!ispath(path, /turf))
		return ..()
	var/turf/planet_placeholder/slot = crds
	if(!istype(slot))
		CRASH("Planet map tried to overwrite [crds.type] at [COORD(crds)]")
	return slot.materialize(path)

/// Scope simulation holds to this allocation's virtual IDs. Other claims on
/// the same physical levels keep running throughout loading and cleanup.
/datum/level_allocation
	var/list/planet_level_ids
	var/planet_state

/datum/level_allocation/proc/set_planet_state(new_state)
	planet_state = new_state
	for(var/level_id in planet_level_ids)
		if(new_state == PLANET_STACK_ACTIVE || new_state == PLANET_STACK_FREE)
			GLOB.inactive_planet_levels.Remove(level_id)
		else
			GLOB.inactive_planet_levels[level_id] = new_state

/// The site is a full rectangle, with a one-tile closed perimeter on every Z.
/// Validate the whole destination before replacing even the first tile.
/datum/level_allocation/proc/prepare_planet(list/levels)
	if(released || planet_state != PLANET_STACK_RESERVED || !root.planet_pool || length(levels) != root.depth)
		return FALSE
	for(var/i in 1 to root.depth)
		var/datum/virtual_level/level = levels[i]
		if(level.z_value != get_z(i) || level.parent_map_zone.stack_allocation != src || level.reserved_margin != 1 || level.id != planet_level_ids[i])
			return FALSE
		if(level.low_x != low_x || level.high_x != high_x || level.low_y != low_y || level.high_y != high_y)
			return FALSE
		for(var/turf/tile as anything in level.get_block())
			if(tile.type != /turf/planet_placeholder || tile.virtual_z != level.id || tile.loc != GLOB.areas_by_type[/area/space])
				return FALSE
			for(var/atom/movable/occupant as anything in tile)
				if(!isobserver(occupant))
					return FALSE
			CHECK_TICK
	set_planet_state(PLANET_STACK_LOADING)
	var/area/space_area = GLOB.areas_by_type[/area/space]
	for(var/datum/virtual_level/level as anything in levels)
		var/z_index = level.z_value
		var/list/border = block(low_x, low_y, z_index, high_x, low_y, z_index)
		border += block(low_x, high_y, z_index, high_x, high_y, z_index)
		border += block(low_x, low_y + 1, z_index, low_x, high_y - 1, z_index)
		border += block(high_x, low_y + 1, z_index, high_x, high_y - 1, z_index)
		LISTASSERTLEN(space_area.turfs_by_zlevel, z_index, list())
		for(var/turf/planet_placeholder/slot as anything in border)
			space_area.turfs_by_zlevel[z_index] += slot
			slot.materialize(/turf/closed/indestructible/edge)
			CHECK_TICK
	return TRUE

/// Bake each coordinate once, including the perimeter. A per-tile nav_dirty()
/// would repeatedly invalidate neighbours that are part of the same new map.
/datum/level_allocation/proc/bake_planet_navigation(list/levels)
	var/list/batch = list()
	for(var/datum/virtual_level/level as anything in levels)
		for(var/turf/tile as anything in level.get_block())
			if(!SSnavmap.initialized || SSnavmap.startup_finalization_pending)
				tile.nav_dirty()
			else
				var/cost_flags = tile.nav_bake(skip_navmap_push = TRUE)
				batch += list(tile.x, tile.y, tile.z, tile.nav_pass, cost_flags)
				if(length(batch) >= 5000)
					navmap_pathfinder_bulk_update(batch)
					batch.Cut()
			CHECK_TICK
	if(length(batch))
		navmap_pathfinder_bulk_update(batch)
