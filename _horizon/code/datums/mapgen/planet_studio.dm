/**
 * # Planet Gen Studio
 *
 * Admin preview of the procedural planets. The preview is built by the same
 * pipeline as a real landing (/datum/map_generator/planet_generator/proc/build_planet_map:
 * terrain, dock reservations, template stamping), and "load" feeds that very
 * file to load_planet_map, so what is shown is what gets loaded.
 *
 * The frontend is tgui/packages/tgui/_horizonUI/interfaces/PlanetGenStudio. The
 * map is too large for ui_data, so it is sent as a JSON asset.
 */

GLOBAL_LIST_EMPTY(planet_gen_studios)

/// Both landing pads of build_planet_docking_plan() need this much room.
#define PLANET_STUDIO_MIN_SIZE 50
#define PLANET_STUDIO_MAX_SEED 999999

/// Object kinds marked on the preview, in the order the frontend receives them.
#define PLANET_STUDIO_STAIRS 1
#define PLANET_STUDIO_BOSS_VENT 2
#define PLANET_STUDIO_VENT 3
#define PLANET_STUDIO_GEYSER 4
#define PLANET_STUDIO_MOB 5
#define PLANET_STUDIO_FLORA 6

/proc/planet_studio_planet_types()
	return list(
		"Lava" = /datum/map_generator/planet_generator/lava,
		"Ice" = /datum/map_generator/planet_generator/ice,
		"Jungle" = /datum/map_generator/planet_generator/jungle,
		"Rocky" = /datum/map_generator/planet_generator/rocky,
		"Desert" = /datum/map_generator/planet_generator/desert,
		"Beach" = /datum/map_generator/planet_generator/beach,
		"Grassland" = /datum/map_generator/planet_generator/grassland,
		"Wasteland" = /datum/map_generator/planet_generator/wasteland,
		"Moon" = /datum/map_generator/planet_generator/moon,
		"Shrouded" = /datum/map_generator/planet_generator/shrouded,
		"Water" = /datum/map_generator/planet_generator/waterplanet,
		"Asteroid" = /datum/map_generator/planet_generator/asteroid,
	)

/// Average color of the turf's own sprite, so new biomes need no color table.
/proc/planet_studio_turf_color(turf/turf_type)
	var/static/list/cache = list()
	. = cache[turf_type]
	if(.)
		return

	var/red = 0
	var/green = 0
	var/blue = 0
	var/samples = 0
	var/icon_file = initial(turf_type.icon)
	if(icon_file)
		var/icon/sprite = icon(icon_file, initial(turf_type.icon_state), SOUTH, 1)
		var/tint = initial(turf_type.color)
		if(istext(tint))
			sprite.Blend(tint, ICON_MULTIPLY)
		for(var/x in 1 to sprite.Width() step 4)
			for(var/y in 1 to sprite.Height() step 4)
				var/pixel = sprite.GetPixel(x, y)
				if(!pixel)
					continue
				var/list/channels = rgb2num(pixel)
				red += channels[1]
				green += channels[2]
				blue += channels[3]
				samples++

	if(samples)
		. = rgb(round(red / samples), round(green / samples), round(blue / samples))
	else
		// Missing or fully transparent sprite.
		. = ispath(turf_type, /turf/closed) ? "#4a4540" : "#80786a"
	cache[turf_type] = .

/// Which marker a map object gets, or null when it is not shown.
/proc/planet_studio_object_kind(path)
	if(ispath(path, /obj/structure/stairs))
		return PLANET_STUDIO_STAIRS
	if(ispath(path, /obj/structure/ore_vent/boss))
		return PLANET_STUDIO_BOSS_VENT
	if(ispath(path, /obj/structure/ore_vent))
		return PLANET_STUDIO_VENT
	if(ispath(path, /obj/structure/geyser))
		return PLANET_STUDIO_GEYSER
	if(ispath(path, /mob) || ispath(path, /obj/structure/spawner))
		return PLANET_STUDIO_MOB
	if(ispath(path, /obj/structure/flora))
		return PLANET_STUDIO_FLORA

/**
 * Turns a finished planet DMM into the preview payload:
 * * turfs - list of {path, color, see_through}, referenced by index (0-based)
 * * levels - bottom level first; "rows" are top row first, each a flat
 *   run-length list (count, turf, count, turf, ...); "objects" are (x, y, kind)
 *
 * Returns null if the file does not have the shape of a planet map.
 */
/proc/planet_studio_read_map(file_name, size, depth)
	var/datum/parsed_map/planet_stack/parsed = new(file(file_name))
	if(!parsed.valid_shape(size, depth))
		return null
	var/list/models = parsed.build_cache(FALSE)

	var/list/turfs = list()
	var/list/turf_indices = list()
	/// Map key -> list(turf index, list of object kinds)
	var/list/keys = list()
	for(var/key in models)
		var/list/members = models[key][1]
		var/turf_index
		var/list/kinds = list()
		for(var/path in members)
			if(ispath(path, /turf))
				turf_index = turf_indices[path]
				if(isnull(turf_index))
					turf_index = length(turfs)
					turf_indices[path] = turf_index
					turfs += list(list(
						"path" = "[path]",
						"color" = planet_studio_turf_color(path),
						"see_through" = ispath(path, /turf/open/openspace),
					))
				continue
			var/kind = planet_studio_object_kind(path)
			if(kind)
				kinds += kind
		if(isnull(turf_index))
			return null
		keys[key] = list(turf_index, kinds)
		CHECK_TICK

	var/list/levels = list()
	for(var/z in 1 to depth)
		var/list/rows = list()
		var/list/objects = list()
		// valid_shape() guarantees the columns of a level are adjacent and ordered.
		var/first_column = (z - 1) * size
		for(var/row in 1 to size)
			var/list/runs = list()
			var/previous
			var/count = 0
			for(var/x in 1 to size)
				var/datum/grid_set/column = parsed.gridSets[first_column + x]
				var/list/entry = keys[column.gridLines[row]]
				if(!entry)
					return null
				for(var/kind in entry[2])
					objects += list(list(x, size - row + 1, kind))
				if(entry[1] == previous)
					count++
					continue
				if(count)
					runs += count
					runs += previous
				previous = entry[1]
				count = 1
			runs += count
			runs += previous
			rows += list(runs)
			CHECK_TICK
		levels += list(list("rows" = rows, "objects" = objects))

	return list("turfs" = turfs, "levels" = levels)

/// One preview as a uniquely named runtime JSON asset.
/datum/asset/json/planetstudio_preview
	/// Placeholder: every instance gets its own name.
	name = "planetstudio_preview"
	var/list/preview_data

/datum/asset/json/planetstudio_preview/New(asset_name, list/payload)
	if(asset_name)
		name = asset_name
	preview_data = payload
	return ..()

/datum/asset/json/planetstudio_preview/generate()
	return preview_data

/datum/asset/json/planetstudio_preview/Destroy()
	if(name != initial(name))
		unregister()
	return ..()

/datum/planet_gen_studio
	var/client/owner
	var/ckey

	// Controls.
	var/planet_name = "Lava"
	var/planet_size = 250
	var/seed = 0

	// The last built map.
	/// Stamped DMM, kept until the next generation so it can be loaded or exported.
	var/preview_file
	/// Rust placement report of preview_file.
	var/list/preview_report
	var/preview_name
	var/preview_size
	var/preview_seed
	var/preview_ms
	var/datum/asset/json/planetstudio_preview/preview_asset

	/// "idle" / "busy" / "ok" / "error".
	var/status_phase = "idle"
	var/status_text = "выберите тип планеты и сгенерируйте превью"

	// The studio planet currently loaded into the world.
	var/datum/map_zone/loaded_zone
	var/list/obj/docking_port/stationary/loaded_ports

	var/static/next_asset_id = 0

/datum/planet_gen_studio/New(client/new_owner)
	. = ..()
	owner = new_owner
	ckey = new_owner.ckey
	seed = rand(1, PLANET_STUDIO_MAX_SEED)
	GLOB.planet_gen_studios[ckey] = src

/datum/planet_gen_studio/Destroy()
	if(GLOB.planet_gen_studios[ckey] == src)
		GLOB.planet_gen_studios -= ckey
	discard_preview()
	// A loaded planet stays in the world.
	owner = null
	loaded_zone = null
	loaded_ports = null
	return ..()

/datum/planet_gen_studio/proc/discard_preview()
	if(preview_file)
		fdel(preview_file)
		preview_file = null
	preview_report = null
	QDEL_NULL(preview_asset)

/datum/planet_gen_studio/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "PlanetGenStudio")
		ui.open()

/datum/planet_gen_studio/ui_state(mob/user)
	return ADMIN_STATE(R_DEBUG)

/datum/planet_gen_studio/ui_assets(mob/user)
	return preview_asset ? list(preview_asset) : list()

/datum/planet_gen_studio/ui_static_data(mob/user)
	var/list/types = list()
	for(var/type_name in planet_studio_planet_types())
		types += type_name
	return list(
		"types" = types,
		"min_size" = PLANET_STUDIO_MIN_SIZE,
		"max_size" = min(world.maxx, world.maxy) - 2,
		"max_seed" = PLANET_STUDIO_MAX_SEED,
	)

/datum/planet_gen_studio/ui_data(mob/user)
	return list(
		"planet_type" = planet_name,
		"size" = planet_size,
		"seed" = seed,
		"status_phase" = status_phase,
		"status_text" = status_text,
		"loaded" = !!loaded_zone,
		"preview_asset" = preview_asset ? "[preview_asset.name].json" : null,
	)

/datum/planet_gen_studio/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(. || status_phase == "busy" || !check_rights_for(ui.user.client, R_DEBUG))
		return
	switch(action)
		if("generate")
			var/type_name = params["planet"]
			if(!planet_studio_planet_types()[type_name])
				return
			planet_name = type_name
			var/size = params["size"]
			if(isnum(size))
				planet_size = clamp(round(size), PLANET_STUDIO_MIN_SIZE, min(world.maxx, world.maxy) - 2)
			var/new_seed = params["seed"]
			seed = isnum(new_seed) ? clamp(round(new_seed), 1, PLANET_STUDIO_MAX_SEED) : rand(1, PLANET_STUDIO_MAX_SEED)
			start_job("генерация [planet_name] [planet_size]x[planet_size], сид [seed]...", CALLBACK(src, PROC_REF(generate_preview), ui))
		if("load")
			if(!preview_file)
				return
			start_job("загрузка в мир...", CALLBACK(src, PROC_REF(load_preview)))
		if("unload")
			unload_planet()
		if("jump")
			jump_to_planet()
		if("export")
			export_preview()
	return TRUE

/**
 * Marks the studio busy and runs the job on the next tick, after the window
 * has been told about it. A runtime inside the job must not leave it busy.
 */
/datum/planet_gen_studio/proc/start_job(text, datum/callback/job)
	status_phase = "busy"
	status_text = text
	addtimer(CALLBACK(src, PROC_REF(run_job), job), 1)

/datum/planet_gen_studio/proc/run_job(datum/callback/job)
	try
		job.Invoke()
	catch(var/exception/error)
		log_world("PLANET STUDIO: [error] ([error.file]:[error.line])")
		set_status("error", "рантайм: [error]")
	SStgui.update_uis(src)

/datum/planet_gen_studio/proc/set_status(phase, text)
	status_phase = phase
	status_text = text

/datum/planet_gen_studio/proc/new_generator(type_name, generator_seed)
	var/path = planet_studio_planet_types()[type_name]
	var/datum/map_generator/planet_generator/generator = new path()
	generator.dmm_seed = generator_seed
	generator.deterministic_heat = TRUE
	return generator

/datum/planet_gen_studio/proc/generate_preview(datum/tgui/ui)
	var/started = REALTIMEOFDAY
	var/type_name = planet_name
	var/size = planet_size
	var/map_seed = seed
	discard_preview()

	var/datum/map_generator/planet_generator/generator = new_generator(type_name, map_seed)
	var/list/report = generator.build_planet_map("Studio [type_name]", size)
	if(!report)
		set_status("error", "генерация не удалась, подробности в world.log (MAPGEN)")
		return
	preview_file = report["output_path"]
	preview_report = report

	var/list/payload = planet_studio_read_map(preview_file, size, report["levels"])
	if(!payload)
		discard_preview()
		set_status("error", "не удалось разобрать карту")
		return
	preview_name = type_name
	preview_size = size
	preview_seed = map_seed
	preview_ms = round((REALTIMEOFDAY - started) * 100)

	payload["type"] = type_name
	payload["size"] = size
	payload["seed"] = map_seed
	payload["ms"] = preview_ms
	payload["terrain_levels"] = PLANET_TERRAIN_Z_LEVELS
	payload["docks"] = report["docks"]
	payload["templates"] = report["placed"]

	preview_asset = new /datum/asset/json/planetstudio_preview("planetstudio_preview_[++next_asset_id]", payload)
	// The asset mapping has to reach the window before ui_data names it.
	if(!QDELETED(ui) && ui.window?.send_asset(preview_asset))
		owner?.browse_queue_flush()
	set_status("ok", "готово за [preview_ms] мс")
	log_game("Planet Studio: generated [type_name] [size]x[size] seed [map_seed] for [key_name(owner)]")

/datum/planet_gen_studio/proc/load_preview()
	if(loaded_zone)
		if(!unload_planet())
			return
		set_status("busy", "выгрузка предыдущей планеты...")
		SStgui.update_uis(src)
		// The allocator frees the old levels asynchronously.
		sleep(1.5 SECONDS)
	if(!preview_file)
		set_status("error", "сначала сгенерируйте превью")
		return

	// load_planet_map() consumes its file; keep the preview for export and reloads.
	var/load_file = "[preview_file].load.dmm"
	fdel(load_file)
	if(!fcopy(preview_file, load_file))
		set_status("error", "не удалось скопировать карту")
		return
	var/list/report = preview_report.Copy()
	report["output_path"] = load_file

	var/datum/map_generator/planet_generator/generator = new_generator(preview_name, preview_seed)
	var/list/site = generator.load_planet_map("Studio [preview_name] [preview_seed]", preview_size, report)
	if(!site)
		set_status("error", "не удалось загрузить планету, подробности в world.log (MAPGEN)")
		return
	loaded_ports = site[2]
	var/datum/virtual_level/surface = site[1]
	loaded_zone = surface.parent_map_zone
	set_status("ok", "планета в мире")
	jump_to_planet()
	log_game("Planet Studio: loaded [preview_name] [preview_size]x[preview_size] seed [preview_seed] by [key_name(owner)]")

/// Returns TRUE if nothing is loaded any more.
/datum/planet_gen_studio/proc/unload_planet()
	if(!loaded_zone)
		return TRUE
	if(length(loaded_zone.get_alive_client_mobs()))
		set_status("error", "на планете есть живые игроки")
		return FALSE
	for(var/obj/docking_port/stationary/port as anything in loaded_ports)
		if(port.get_docked())
			set_status("error", "на площадке стоит шаттл")
			return FALSE
	for(var/obj/docking_port/stationary/port as anything in loaded_ports)
		qdel(port, TRUE)
	loaded_ports = null
	QDEL_NULL(loaded_zone)
	set_status("ok", "планета выгружена")
	return TRUE

/// Teleports the admin to the open surface tile closest to the first landing pad.
/datum/planet_gen_studio/proc/jump_to_planet()
	if(!length(loaded_ports) || !owner?.mob)
		return
	var/obj/docking_port/stationary/port = loaded_ports[1]
	var/turf/center = locate(port.x + round(port.width / 2), port.y + round(port.height / 2), port.z)
	for(var/turf/tile as anything in RANGE_TURFS(10, center))
		if(!isopenturf(tile) || isopenspaceturf(tile) || tile.density)
			continue
		if(!.)
			. = tile
		else if(get_dist(tile, center) < get_dist(., center))
			. = tile
	owner.mob.forceMove(. || center)

/datum/planet_gen_studio/proc/export_preview()
	if(!preview_file)
		return
	var/path = "data/planet_studio_[preview_name]_[preview_size]_[preview_seed].dmm"
	fdel(path)
	if(!fcopy(preview_file, path))
		set_status("error", "не удалось сохранить [path]")
		return
	set_status("ok", "сохранено: [path]")
	log_game("Planet Studio: exported [path] for [key_name(owner)]")

ADMIN_VERB(planet_gen_studio, R_DEBUG, "Planet Gen Studio", "Превью процедурных планет: все уровни, доки и шаблоны, загрузка в мир, экспорт DMM.", ADMIN_CATEGORY_DEBUG)
	var/datum/planet_gen_studio/studio = GLOB.planet_gen_studios[user.ckey]
	if(QDELETED(studio))
		studio = new(user)
	else
		studio.owner = user
	studio.ui_interact(user.mob)

#undef PLANET_STUDIO_MIN_SIZE
#undef PLANET_STUDIO_MAX_SEED
#undef PLANET_STUDIO_STAIRS
#undef PLANET_STUDIO_BOSS_VENT
#undef PLANET_STUDIO_VENT
#undef PLANET_STUDIO_GEYSER
#undef PLANET_STUDIO_MOB
#undef PLANET_STUDIO_FLORA
