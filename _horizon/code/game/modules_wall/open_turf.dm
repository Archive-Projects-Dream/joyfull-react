// Receiver-side terrain transitions. All appearances stay within a single turf.
/turf/open
	var/icon_prefix
	var/bleed_layer = 0
	/// Only overlays owned by this renderer.
	var/list/edge_overlays

/// One shared definition per logical material, including depth and rocky variants.
/datum/terrain_transition_material
	var/id
	var/priority
	var/draw_order
	var/source_icon
	var/mask_profile
	var/list/masks_to
	var/list/world_states
	var/list/sprites = list()
	var/list/appearances = list()

/datum/terrain_transition_material/New(material_id, visual_priority, legacy_icon, profile = "mask", list/receiver_masks)
	. = ..()
	id = material_id
	priority = visual_priority
	mask_profile = profile
	masks_to = receiver_masks
	if(legacy_icon)
		source_icon = legacy_icon
		return
	source_icon = '_horizon/icons/turf/open/terrain_textures.dmi'
	world_states = new /list(64)
	for(var/phase in 0 to 63)
		world_states[phase + 1] = "[id]@[phase]"

/// The base and every incoming texture sample the same destination coordinate.
/datum/terrain_transition_material/proc/state_at(world_x, world_y)
	if(!world_states)
		return id
	return world_states[1 + ((world_x - 1) & 7) + (((world_y - 1) & 7) << 3)]

/datum/terrain_transition_material/proc/profile_for(receiver_id)
	return masks_to?[receiver_id] || mask_profile

/proc/terrain_transition_bit(direction)
	switch(direction)
		if(NORTHEAST)
			return NORTHEAST_JUNCTION
		if(SOUTHEAST)
			return SOUTHEAST_JUNCTION
		if(SOUTHWEST)
			return SOUTHWEST_JUNCTION
		if(NORTHWEST)
			return NORTHWEST_JUNCTION
	return direction

/// Receiver masks differ from TG's connected-floor masks. A donor side
/// already covers the adjacent donor corners; diagonal-only contacts survive.
/proc/terrain_transition_shape(mask)
	var/static/list/lut
	if(!lut)
		lut = new /list(256)
		for(var/raw in 0 to 255)
			var/shape = raw
			if(shape & NORTH)
				shape &= ~(NORTHEAST_JUNCTION | NORTHWEST_JUNCTION)
			if(shape & SOUTH)
				shape &= ~(SOUTHEAST_JUNCTION | SOUTHWEST_JUNCTION)
			if(shape & EAST)
				shape &= ~(NORTHEAST_JUNCTION | SOUTHEAST_JUNCTION)
			if(shape & WEST)
				shape &= ~(NORTHWEST_JUNCTION | SOUTHWEST_JUNCTION)
			lut[raw + 1] = shape
	return lut[mask + 1]

/// A phase is part of the state. Only build encountered state/profile/shape triples.
/datum/terrain_transition_material/proc/masked_sprite(state, shape, profile)
	var/key = "[state]|[profile]|[shape]"
	var/icon/transition = sprites[key]
	if(transition)
		return transition
	transition = icon(source_icon, state, SOUTH, 1)
	var/icon/mask = icon('_horizon/icons/turf/open/terrain_transition_masks.dmi', "[profile]_[shape]", SOUTH, 1)
	transition.AddAlphaMask(mask)
	sprites[key] = transition
	SSicon_smooth.terrain_sprite_builds++
	return transition

/datum/terrain_transition_material/proc/edge_appearance(turf/open/target, receiver_id, shape)
	var/state = state_at(target.x, target.y)
	var/profile = profile_for(receiver_id)
	var/key = "[state]|[profile]|[shape]|[target.plane]|[num2text(target.layer, 20)]"
	if(appearances[key])
		SSicon_smooth.terrain_cache_hits++
		return appearances[key]
	var/icon/transition = masked_sprite(state, shape, profile)
	var/mutable_appearance/frill/edge = new
	edge.icon = transition
	var/list/sprite_states = icon_states(transition)
	edge.icon_state = sprite_states[1]
	edge.dir = SOUTH
	edge.plane = target.plane
	edge.layer = target.layer + 0.001 + priority * 0.001 + draw_order * 0.00001
	edge.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	. = edge.appearance
	appearances[key] = .

/// Group on the logical material, never on a neighbour's phase-specific icon_state.
/turf/open/proc/rebuild_edges()
	SSicon_smooth.terrain_rebuilds++
	var/datum/terrain_transition_material/receiver
	if(istype(src, /turf/open/auto_turf))
		var/turf/open/auto_turf/terrain = src
		receiver = terrain.terrain_surface
	var/receiver_id = receiver ? receiver.id : "plain"
	var/receiver_priority = receiver ? receiver.priority : bleed_layer
	var/list/donors
	for(var/direction in GLOB.alldirs)
		var/turf/open/auto_turf/neighbor = get_step(src, direction)
		if(!istype(neighbor))
			continue
		var/datum/terrain_transition_material/material = neighbor.terrain_surface
		if(!material || material == receiver || material.priority < receiver_priority)
			continue
		if(material.priority == receiver_priority && (!receiver || material.draw_order <= receiver.draw_order || !material.masks_to?[receiver_id]))
			continue
		if(!donors)
			donors = list()
		donors[material] = donors[material] | terrain_transition_bit(direction)

	var/list/new_overlays
	for(var/datum/terrain_transition_material/material as anything in donors)
		var/shape = terrain_transition_shape(donors[material])
		LAZYADD(new_overlays, material.edge_appearance(src, receiver_id, shape))

	if(length(edge_overlays) == length(new_overlays))
		var/unchanged = TRUE
		for(var/i in 1 to length(new_overlays))
			if(edge_overlays[i] != new_overlays[i])
				unchanged = FALSE
				break
		if(unchanged)
			return
	if(length(edge_overlays))
		cut_overlay(edge_overlays)
	edge_overlays = new_overlays
	if(length(edge_overlays))
		add_overlay(edge_overlays)
	SSicon_smooth.terrain_overlay_changes++

/// Auto turfs are already in the normal smoothing queue. Only the plain
/// receivers need tickets in the deduplicated second pass.
/turf/open/auto_turf/proc/update_neighbors()
	for(var/direction in GLOB.alldirs)
		var/turf/open/neighbor = get_step(src, direction)
		if(istype(neighbor) && !istype(neighbor, /turf/open/auto_turf) && (length(neighbor.edge_overlays) || (terrain_surface && terrain_surface.priority > neighbor.bleed_layer)))
			SSicon_smooth.queue_terrain_transition(neighbor)

/// A ChangeTurf can remove the donor entirely (including replacement by a wall).
/// Queue after construction rather than rebuilding from an incomplete map.
/turf/proc/invalidate_terrain_transitions(old_type)
	if(ispath(old_type, /turf/open/auto_turf))
		for(var/direction in GLOB.alldirs)
			var/turf/open/neighbor = get_step(src, direction)
			if(!istype(neighbor))
				continue
			if(istype(neighbor, /turf/open/auto_turf))
				QUEUE_SMOOTH(neighbor)
			else if(length(neighbor.edge_overlays))
				SSicon_smooth.queue_terrain_transition(neighbor)
	if(isopenturf(src) && !istype(src, /turf/open/auto_turf))
		SSicon_smooth.queue_terrain_transition(src)

// MARK: AUTO-TURF (Sand/Snow)
/turf/open/auto_turf
	name = "auto-sand"
	icon = '_horizon/icons/turf/open/auto_sand.dmi'
	icon_state = "sand_1" //editor icon
	icon_prefix = "sand"
	bleed_layer = 1
	var/list/layer_name = list("layer 1", "layer2", "layer 3", "layer 4", "layer 5")
	var/variant = 0
	var/variant_prefix_name = ""
	smoothing_flags = SMOOTH_BITMASK_CARDINALS
	smoothing_groups = null
	canSmoothWith = null

	/// Optional map/runtime visual override. Null follows the physical turf's legacy state.
	var/terrain_material_id
	var/datum/terrain_transition_material/terrain_surface

/turf/open/auto_turf/Initialize(mapload)
	. = ..()
	refresh_terrain_surface()

/turf/open/auto_turf/proc/refresh_terrain_surface()
	var/list/catalog = terrain_material_catalog()
	var/default_id = "[icon_prefix]_[bleed_layer]"
	if(variant && bleed_layer == initial(bleed_layer))
		default_id += "_[variant]"
	terrain_surface = catalog[terrain_material_id] || catalog[default_id]
	if(!terrain_surface)
		icon = initial(icon)
		icon_state = default_id
		return
	icon = terrain_surface.source_icon
	icon_state = terrain_surface.state_at(x, y)
	if(terrain_surface.world_states)
		dir = SOUTH

/// Pass null to resume following the physical turf. Reject unknown overrides atomically.
/turf/open/auto_turf/proc/set_terrain_material(material_id)
	var/list/catalog = terrain_material_catalog()
	if(!isnull(material_id) && (!istext(material_id) || !catalog[material_id]))
		return FALSE
	if(terrain_material_id != material_id)
		terrain_material_id = material_id
		update_icon()
	return TRUE

/// copyTurf copies the source icon_state verbatim. Re-anchor it at the destination.
/turf/open/auto_turf/copyTurf(turf/copy_to_turf, copy_air = FALSE, flags = null)
	. = ..()
	if(istype(copy_to_turf, /turf/open/auto_turf))
		var/turf/open/auto_turf/target = copy_to_turf
		target.terrain_material_id = terrain_material_id
		target.update_icon()

/turf/open/auto_turf/smooth_icon()
	smoothing_flags &= ~SMOOTH_QUEUED
	rebuild_edges()
	update_neighbors()

/turf/open/auto_turf/update_icon()
	var/datum/terrain_transition_material/previous_surface = terrain_surface
	. = ..()
	refresh_terrain_surface()

	var/name_to_set
	switch(bleed_layer)
		if(0)
			name_to_set = layer_name[1]
		if(1)
			name_to_set = layer_name[2]
		if(2)
			name_to_set = layer_name[3]
		if(3)
			name_to_set = layer_name[4]
		if(4)
			name_to_set = layer_name[5]

	if(bleed_layer == initial(bleed_layer))
		name = variant_prefix_name + " " + name_to_set
	else
		name = name_to_set
	if(previous_surface != terrain_surface && (flags_1 & INITIALIZED_1))
		QUEUE_SMOOTH(src)
		QUEUE_SMOOTH_NEIGHBORS(src)
		update_neighbors()

/turf/open/auto_turf/setDir()
	SHOULD_CALL_PARENT(FALSE)
	dir = terrain_surface?.world_states ? SOUTH : pick(NORTH, SOUTH, EAST, WEST, NORTHEAST, NORTHWEST, SOUTHEAST, SOUTHWEST)
