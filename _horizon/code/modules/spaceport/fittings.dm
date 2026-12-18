// Order-scoped adaptation of Voidcrew's modular ship upgrades for the Horizon spaceport.
/datum/ship_upgrade_module
	var/id
	var/name
	var/description
	var/list/jobs
	/// Root type on this hull. Never hold a reference to a live ship.
	var/obj/modular_map_root/ship_upgrade/root_type

/datum/ship_upgrade_module/proc/room_template(hull, theme)
	var/base = "_maps/_horizon/ship_modules/[hull]/[initial(root_type.key)]_[id]"
	var/path = "[base].dmm"
	if(theme && fexists("[base]_[theme].dmm"))
		path = "[base]_[theme].dmm"
	if(!fexists(path))
		return null
	var/datum/map_template/map_module/ship_upgrade/room = new(path, name, TRUE)
	if(!room.cached_map || room.width != initial(root_type.room_width) || room.height != initial(root_type.room_height))
		return null
	if(room.x_offset || room.y_offset || room.cached_map.bounds[MAP_MAXZ] != 1 || room.cached_map.check_for_errors())
		return null
	return room

/obj/modular_map_root/ship_upgrade
	load_on_initialize = FALSE
	var/room_area
	var/room_width
	var/room_height

/obj/modular_map_root/ship_upgrade/load_map(datum/ship_upgrade_module/module, hull, theme)
	if(!module || type != module.root_type)
		return FALSE
	var/datum/map_template/map_module/ship_upgrade/room = module.room_template(hull, theme)
	if(!room)
		return FALSE
	var/turf/origin = get_turf(src)
	for(var/turf/target as anything in room.get_affected_turfs(origin, FALSE))
		if(!istype(get_area(target), room_area))
			return FALSE
	return room.load(origin, FALSE, room.mappath)

/obj/modular_map_connector/ship_upgrade/Initialize(mapload)
	. = ..()
	return INITIALIZE_HINT_QDEL

/// The hull initializes the combined machinery once, after all rooms are in place.
/datum/map_template/map_module/ship_upgrade/initTemplateBounds(list/bounds)
	return

/datum/map_template/map_module/ship_upgrade/discover_offset(obj/marker)
	return ship_marker_offset(/obj/modular_map_connector/ship_upgrade)

/datum/map_template/shuttle
	/// Indexed by slot key and then module ID. Only server-defined entries can be selected.
	var/list/compartments
	/// Optional faction-specific room file suffix.
	var/room_theme
	var/assembly_failed = FALSE

/datum/map_template/shuttle/horizon
	/// Root type -> ordered list of allowed module types.
	var/list/upgrade_layout
	var/list/upgrade_selections

/datum/map_template/shuttle/horizon/New()
	. = ..()
	if(!length(upgrade_layout))
		return
	compartments = list()
	for(var/obj/modular_map_root/ship_upgrade/root as anything in upgrade_layout)
		var/list/options = list()
		for(var/module_type in upgrade_layout[root])
			var/datum/ship_upgrade_module/module = new module_type()
			module.root_type = root
			options[module.id] = module
		compartments[initial(root.key)] = options

/datum/map_template/shuttle/proc/valid_fittings(list/fittings)
	if(isnull(fittings))
		return TRUE
	if(!islist(fittings) || length(fittings) > length(compartments))
		return FALSE
	for(var/id in fittings)
		if(!istext(id) || !compartments[id] || !istext(fittings[id]) || !compartments[id][fittings[id]])
			return FALSE
	return TRUE

/// Map loading can sleep. The sale owns this template and its roster, even across yields.
/datum/map_template/shuttle/horizon/proc/prepare_order(list/fittings)
	upgrade_selections = list()
	for(var/id in compartments)
		var/list/options = compartments[id]
		var/datum/ship_upgrade_module/module = options[fittings?[id] || options[1]]
		upgrade_selections[id] = module
		for(var/title in module.jobs)
			job_slots[title] = module.jobs[title]

/datum/map_template/shuttle/horizon/initTemplateBounds(list/bounds)
	if(!upgrade_selections)
		prepare_order(null)
	var/list/remaining = upgrade_selections.Copy()
	assembly_failed = FALSE
	// dispatch() waits for every root. Always release them, including after a bad module.
	for(var/turf/tile as anything in block(bounds[MAP_MINX], bounds[MAP_MINY], bounds[MAP_MINZ], bounds[MAP_MAXX], bounds[MAP_MAXY], bounds[MAP_MAXZ]))
		for(var/obj/modular_map_root/ship_upgrade/root in tile)
			if(!assembly_failed && !root.load_map(remaining[root.key], suffix, room_theme))
				log_mapping("Failed to assemble [shuttle_id] at [root.key].")
				assembly_failed = TRUE
			remaining -= root.key
			qdel(root, force = TRUE)
	if(length(remaining))
		log_mapping("Missing module roots for [shuttle_id]: [jointext(remaining, ", ")].")
		assembly_failed = TRUE
	return ..()

/// The preview and builder must agree on one exact marker, including repeated DMM keys.
/datum/map_template/proc/ship_marker_offset(marker)
	var/list/cache = cached_map.build_cache(FALSE)
	var/list/keys = list()
	for(var/key in cached_map.grid_models)
		var/list/members = cache[key][1]
		if(marker in members)
			keys[key] = TRUE
	var/list/offset
	var/stride = cached_map.key_len
	for(var/datum/grid_set/grid as anything in cached_map.gridSets)
		var/y = grid.ycrd
		for(var/line in grid.gridLines)
			var/x = grid.xcrd
			for(var/i in 1 to length(line) step stride)
				if(keys[copytext(line, i, i + stride)])
					if(offset)
						return null
					offset = list(x, y)
				x++
			y--
	return offset

/// Send real preview assets and a schematic fallback, without exposing map paths.
/datum/map_template/shuttle/proc/shipyard_data()
	var/datum/map_template/plan = new(mappath, name, TRUE)
	if(!plan.cached_map)
		return null
	var/datum/asset/simple/horizon_ship_previews/previews = get_asset_datum(/datum/asset/simple/horizon_ship_previews)
	var/list/sections = list()
	for(var/id in compartments)
		var/list/options = compartments[id]
		var/datum/ship_upgrade_module/stock = options[options[1]]
		var/obj/modular_map_root/ship_upgrade/root = stock.root_type
		var/list/offset = plan.ship_marker_offset(root)
		if(!offset)
			return null
		var/list/choices = list()
		for(var/key in options)
			var/datum/ship_upgrade_module/module = options[key]
			var/datum/map_template/map_module/ship_upgrade/room = module.room_template(suffix, room_theme)
			if(!room)
				return null
			var/list/jobs = list()
			for(var/title in module.jobs)
				jobs += "[title] +[module.jobs[title]["slots"]]"
			choices += list(list(
				"id" = key, "name" = module.name, "description" = module.description,
				"jobs" = jobs, "deck" = room.deck_preview(), "preview" = previews.preview_for(room),
			))
		sections += list(list(
			"id" = id, "name" = initial(root.name), "options" = choices,
			"x" = offset[1] - 1, "y" = height - offset[2] - initial(root.room_height) + 1,
		))
	return list(
		"id" = shuttle_id, "name" = name, "width" = width, "height" = height,
		"sections" = sections, "deck" = plan.deck_preview(), "preview" = previews.preview_for(plan),
	)

/// First match wins, even when a lower-priority object appears first in the map cell.
/datum/map_template/proc/deck_symbol(list/members)
	var/static/list/symbol_by_path = list(
		/obj/machinery/door = "+",
		/turf/closed = "#",
		/obj/structure/window = "#",
		/obj/machinery/cryopod = "C",
		/obj/machinery/hydroponics = "G",
		/obj/structure/bed = "B",
		/obj/structure/closet = "S",
		/obj/structure/table = "T",
		/obj/structure/rack = "T",
		/obj/structure/chair = "o",
		/obj/machinery/vending = "M",
		/obj/machinery/computer = "M",
		/turf/template_noop = " ",
		/turf/open/space = " ",
	)
	for(var/path in symbol_by_path)
		for(var/member in members)
			if(ispath(member, path))
				return symbol_by_path[path]
	return "."

/// Convert map keys to compact rows, with north at the top like the map editor.
/datum/map_template/proc/deck_preview()
	var/list/cache = cached_map.build_cache(FALSE)
	var/list/symbols = list()
	for(var/key in cached_map.grid_models)
		symbols[key] = deck_symbol(cache[key][1])
	var/list/rows = list()
	for(var/y in 1 to height)
		rows += list(new /list(width))
	var/step_size = cached_map.key_len
	for(var/datum/grid_set/grid as anything in cached_map.gridSets)
		var/y = height - grid.ycrd + 1
		for(var/line in grid.gridLines)
			var/x = grid.xcrd
			for(var/i in 1 to length(line) step step_size)
				rows[y][x++] = symbols[copytext(line, i, i + step_size)]
			y++
	for(var/y in 1 to height)
		rows[y] = jointext(rows[y], "")
	return rows
