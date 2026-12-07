// Level allocator panel
//
// An admin view of GLOB.level_allocator: every root with its z-levels, the free and claimed rectangles of each root,
// who owns each claim and how many players stand in it. From the panel an admin can jump to a claim, allocate an
// empty level and delete what lives in a claim.
// Deleting always asks the owner of the claim (virtual level or planet) to go away, so the space returns to the
// allocator through its scrub like for any other release. A claim that nobody owns is a leak, the panel flags it
// and can hand it back to the allocator.
// The canvas view and the admin actions are adapted from the SubLevelsManager panel of Fenysha/BubberFenyshaEventsFork.

/// Smallest level an admin can allocate from the panel.
#define LEVEL_PANEL_MIN_SIZE 8
/// Longest name an admin can give to a level from the panel.
#define LEVEL_PANEL_MAX_NAME 64

ADMIN_VERB(level_allocator_panel, R_DEBUG, "Level Allocator", "See where virtual levels and planets live and manage them.", ADMIN_CATEGORY_DEBUG)
	var/datum/level_allocator_panel/panel = new
	panel.ui_interact(user.mob)

/datum/level_allocator_panel

/datum/level_allocator_panel/ui_state(mob/user)
	return ADMIN_STATE(R_DEBUG)

/datum/level_allocator_panel/ui_close(mob/user)
	qdel(src)

/datum/level_allocator_panel/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "LevelAllocator")
		ui.open()

/datum/level_allocator_panel/ui_static_data(mob/user)
	return list(
		"world_width" = world.maxx,
		"world_height" = world.maxy,
		"min_size" = LEVEL_PANEL_MIN_SIZE,
	)

/datum/level_allocator_panel/ui_data(mob/user)
	var/list/owners = find_owners()
	var/list/players = count_players()
	var/list/roots = list()
	for(var/datum/level_root/root as anything in GLOB.level_allocator.roots)
		roots += list(describe_root(root, owners, players))
	return list(
		"roots" = roots,
		"scrubbing" = length(GLOB.level_allocator.releasing),
	)

/// Who owns which claim, keyed by the level node of the claim. The allocator does not know its owners, the mapping layer does.
/datum/level_allocator_panel/proc/find_owners()
	var/list/owners = list()
	for(var/datum/map_zone/zone as anything in SSmapping.map_zones)
		var/datum/level_allocation/stack = zone.stack_allocation
		if(stack?.node)
			var/list/level_names = list()
			for(var/datum/virtual_level/vlevel as anything in zone.virtual_levels)
				level_names["[vlevel.z_value]"] = vlevel.name
			owners[stack.node] = list(
				"kind" = "stack",
				"id" = zone.id,
				"name" = zone.name,
				"owner" = "",
				"allocation" = stack,
				"vlevels" = zone.virtual_levels,
				"level_names" = level_names,
			)
		for(var/datum/virtual_level/vlevel as anything in zone.virtual_levels)
			var/datum/level_allocation/claim = vlevel.allocation
			if(!claim?.node)
				continue
			owners[claim.node] = list(
				"kind" = "flat",
				"id" = vlevel.id,
				"name" = vlevel.name,
				"owner" = zone.name,
				"allocation" = claim,
				"vlevels" = list(vlevel),
				"level_names" = list(),
			)
	return owners

/// How many living players stand in each virtual level, keyed by the id of the virtual level as text.
/datum/level_allocator_panel/proc/count_players()
	var/list/counts = list()
	for(var/mob/living/player as anything in GLOB.alive_player_list)
		var/turf/turf = get_turf(player)
		if(turf)
			counts["[turf.virtual_z]"]++
	return counts

/// Adds up the players standing in the given virtual levels.
/datum/level_allocator_panel/proc/count_players_in(list/datum/virtual_level/vlevels, list/players)
	. = 0
	for(var/datum/virtual_level/vlevel as anything in vlevels)
		. += players["[vlevel.id]"]

/// One root as the panel draws it: its levels, the claimed rectangles with their owners and the free rectangles left.
/datum/level_allocator_panel/proc/describe_root(datum/level_root/root, list/owners, list/players)
	var/list/claims = list()
	var/list/free = list()
	var/list/stack_level_names
	var/free_area = 0
	var/largest_width = 0
	var/largest_height = 0

	var/list/datum/level_node/pending = list(root.tree)
	while(length(pending))
		var/datum/level_node/node = pending[length(pending)]
		pending.len--
		if(node.first)
			pending += node.second
			pending += node.first
			continue
		if(node.allocated)
			var/list/owner = owners[node]
			if(owner && owner["kind"] == "stack")
				stack_level_names = owner["level_names"]
			claims += list(describe_claim(root, node, owner, players))
			continue
		free += list(list("x" = node.low_x, "y" = node.low_y, "width" = node.width, "height" = node.height))
		free_area += node.width * node.height
		if(node.width * node.height > largest_width * largest_height)
			largest_width = node.width
			largest_height = node.height

	// A planet names its levels, anything else keeps the name the physical level was created with.
	var/list/levels = list()
	for(var/index in 1 to root.depth)
		var/datum/space_level/level = root.levels[index]
		var/level_name = level.name
		if(stack_level_names && stack_level_names["[level.z_value]"])
			level_name = stack_level_names["[level.z_value]"]
		levels += list(list("index" = index, "z" = level.z_value, "name" = level_name))

	return list(
		"id" = root.id,
		"depth" = root.depth,
		"levels" = levels,
		"claims" = claims,
		"free" = free,
		"area" = root.tree.width * root.tree.height,
		"free_area" = free_area,
		"largest_free" = list("width" = largest_width, "height" = largest_height),
	)

/// One claimed rectangle: whose it is, how big it is and how many players stand in it.
/// A claim without an owner is either waiting for its scrub to finish or leaked.
/datum/level_allocator_panel/proc/describe_claim(datum/level_root/root, datum/level_node/node, list/owner, list/players)
	var/datum/level_allocation/allocation
	var/kind
	var/id = 0
	var/name
	var/owner_name = ""
	var/player_count = 0
	if(owner)
		allocation = owner["allocation"]
		kind = owner["kind"]
		id = owner["id"]
		name = owner["name"]
		owner_name = owner["owner"]
		player_count = count_players_in(owner["vlevels"], players)
	else
		for(var/datum/level_allocation/pending as anything in GLOB.level_allocator.releasing)
			if(pending.node == node)
				allocation = pending
				break
		kind = allocation ? "releasing" : "orphan"
		name = allocation ? "Scrubbing" : "Leaked claim"

	// An allocation knows the rectangle it was asked for, which is smaller than its cell when it took a whole root.
	var/low_x = allocation ? allocation.low_x : node.low_x
	var/low_y = allocation ? allocation.low_y : node.low_y
	var/high_x = allocation ? allocation.high_x : node.low_x + node.width - 1
	var/high_y = allocation ? allocation.high_y : node.low_y + node.height - 1
	return list(
		"kind" = kind,
		"id" = id,
		"name" = name,
		"owner" = owner_name,
		"x" = low_x,
		"y" = low_y,
		"width" = high_x - low_x + 1,
		"height" = high_y - low_y + 1,
		"exclusive" = allocation ? allocation.exclusive : node == root.tree,
		"players" = player_count,
	)

/datum/level_allocator_panel/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	var/mob/user = ui.user
	if(!check_rights_for(user.client, R_DEBUG))
		return FALSE
	switch(action)
		if("jump")
			jump_to(user, params)
			return TRUE
		if("create")
			create_level(user, params)
			return TRUE
		if("delete")
			delete_claim(user, params)
			return TRUE
		if("reclaim")
			reclaim_claim(user, params)
			return TRUE
	return FALSE

/// Moves the admin to a spot of a level of a root.
/datum/level_allocator_panel/proc/jump_to(mob/user, list/params)
	var/datum/level_root/root = find_root(text2num(params["root"]))
	var/z_index = text2num(params["z_index"])
	if(!root || !isnum(z_index) || z_index < 1 || z_index > root.depth)
		return
	var/turf/destination = locate(clamp(text2num(params["x"]), 1, world.maxx), clamp(text2num(params["y"]), 1, world.maxy), root.levels[z_index].z_value)
	if(!destination)
		return
	user.admin_jump(destination)
	log_admin("[key_name(user)] jumped to [AREACOORD(destination)] with the level allocator panel.")
	message_admins("[key_name_admin(user)] jumped to [AREACOORD(destination)] with the level allocator panel.")

/// Allocates an empty level of the asked size in its own map zone, for events and for trying the allocator out.
/datum/level_allocator_panel/proc/create_level(mob/user, list/params)
	var/width = clamp(round(text2num(params["width"])), LEVEL_PANEL_MIN_SIZE, world.maxx)
	var/height = clamp(round(text2num(params["height"])), LEVEL_PANEL_MIN_SIZE, world.maxy)
	var/level_name = params["name"]
	level_name = istext(level_name) ? trim(STRIP_HTML_SIMPLE(level_name, LEVEL_PANEL_MAX_NAME + 1)) : ""
	if(!length(level_name))
		level_name = "Admin Level"

	var/datum/map_zone/zone = SSmapping.create_map_zone(level_name)
	var/datum/virtual_level/vlevel = SSmapping.create_virtual_level(level_name, list(), zone, width, height)
	if(!vlevel)
		qdel(zone)
		to_chat(user, span_warning("No level space could be allocated for [width]x[height]."))
		return
	log_admin("[key_name(user)] allocated the [width]x[height] level [level_name] with the level allocator panel.")
	message_admins("[key_name_admin(user)] allocated the [width]x[height] level [level_name] with the level allocator panel.")

/// Deletes what lives in a claim by asking its owner: a virtual level is deleted, a planet is unloaded.
/datum/level_allocator_panel/proc/delete_claim(mob/user, list/params)
	var/id = text2num(params["id"])
	switch(params["kind"])
		if("flat")
			var/datum/virtual_level/vlevel = find_virtual_level(id)
			if(!vlevel)
				return
			var/players = count_players_in(list(vlevel), count_players())
			var/question = "Delete [vlevel.name]?"
			if(players)
				question += " [players] living player\s inside will be deleted with it."
			if(tgui_alert(user, question, "Delete level", list("Delete", "Cancel")) != "Delete")
				return
			// The alert yields, so the level may be gone by now.
			if(QDELETED(vlevel))
				return
			log_admin("[key_name(user)] deleted the level [vlevel.name] with the level allocator panel.")
			message_admins("[key_name_admin(user)] deleted the level [vlevel.name] with the level allocator panel.")
			var/datum/map_zone/zone = vlevel.parent_map_zone
			qdel(vlevel)
			// A zone with nothing left in it has no reason to stay around.
			if(zone && !length(zone.virtual_levels) && !zone.stack_allocation)
				qdel(zone)
		if("stack")
			var/datum/map_zone/zone = find_map_zone(id)
			var/datum/orbital_object/planet/planet = zone ? find_planet(zone) : null
			if(!planet)
				to_chat(user, span_warning("No planet owns this stack, it may still be generating."))
				return
			if(!planet.can_unload_planet())
				to_chat(user, span_warning("[planet.name] cannot be unloaded while players are inside or a shuttle is docked."))
				return
			if(tgui_alert(user, "Unload [planet.name]? Its levels are deleted and the system generates a replacement planet.", "Unload planet", list("Unload", "Cancel")) != "Unload")
				return
			// The alert yields, so someone may have landed or the planet may be gone by now.
			if(QDELETED(planet) || !planet.can_unload_planet())
				return
			log_admin("[key_name(user)] unloaded the planet [planet.name] with the level allocator panel.")
			message_admins("[key_name_admin(user)] unloaded the planet [planet.name] with the level allocator panel.")
			planet.unload_planet()

/// Hands a leaked claim back to the allocator. Only a claim that no virtual level, map zone or pending release holds can be reclaimed.
/datum/level_allocator_panel/proc/reclaim_claim(mob/user, list/params)
	var/datum/level_root/root = find_root(text2num(params["root"]))
	if(!root)
		return
	var/datum/level_node/node = find_claimed_node(root, text2num(params["x"]), text2num(params["y"]))
	if(!node || !is_leaked(node))
		to_chat(user, span_warning("That claim is not leaked."))
		return
	if(tgui_alert(user, "Give the leaked claim at [node.low_x],[node.low_y] of root [root.id] back to the allocator? Everything inside it is deleted.", "Reclaim", list("Reclaim", "Cancel")) != "Reclaim")
		return
	// The alert yields, so the claim may have been taken over or released by now.
	if(QDELETED(node) || !is_leaked(node))
		return
	log_admin("[key_name(user)] reclaimed the leaked claim at [node.low_x],[node.low_y] of level root [root.id] with the level allocator panel.")
	message_admins("[key_name_admin(user)] reclaimed the leaked claim at [node.low_x],[node.low_y] of level root [root.id] with the level allocator panel.")
	GLOB.level_allocator.reclaim(root, node)

/// Whether a claimed cell has no owner and is not already being scrubbed.
/datum/level_allocator_panel/proc/is_leaked(datum/level_node/node)
	if(!node.allocated)
		return FALSE
	var/list/owners = find_owners()
	if(owners[node])
		return FALSE
	for(var/datum/level_allocation/pending as anything in GLOB.level_allocator.releasing)
		if(pending.node == node)
			return FALSE
	return TRUE

/// The claimed cell of a root that starts at the given corner, or null.
/datum/level_allocator_panel/proc/find_claimed_node(datum/level_root/root, x, y)
	var/list/datum/level_node/pending = list(root.tree)
	while(length(pending))
		var/datum/level_node/node = pending[length(pending)]
		pending.len--
		if(node.first)
			pending += node.second
			pending += node.first
			continue
		if(node.allocated && node.low_x == x && node.low_y == y)
			return node
	return null

/datum/level_allocator_panel/proc/find_root(root_id)
	for(var/datum/level_root/root as anything in GLOB.level_allocator.roots)
		if(root.id == root_id)
			return root
	return null

/datum/level_allocator_panel/proc/find_map_zone(zone_id)
	for(var/datum/map_zone/zone as anything in SSmapping.map_zones)
		if(zone.id == zone_id)
			return zone
	return null

/datum/level_allocator_panel/proc/find_virtual_level(vlevel_id)
	return SSmapping.virtual_z_translation["[vlevel_id]"]

/// The loaded planet that lives in a map zone, if there is one.
/datum/level_allocator_panel/proc/find_planet(datum/map_zone/zone)
	for(var/system_id in SSsupercruise.star_systems)
		var/datum/overmap_star_system/system = SSsupercruise.star_systems[system_id]
		for(var/datum/orbital_object/planet/planet in system.orbital_objects)
			if(planet.planet_level?.parent_map_zone == zone)
				return planet
	return null

#undef LEVEL_PANEL_MIN_SIZE
#undef LEVEL_PANEL_MAX_NAME
