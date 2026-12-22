/**
 * # Planet Generator
 */

/// Upstream Shiptest tunes perlin_zoom for full 255-tile z-levels (world.maxx).
/// Our planets are smaller than that, so the zoom is rescaled by planet size
/// to keep the same noise span (see generate_planet_level).
#define PLANET_NOISE_REFERENCE_SIZE 255

/datum/map_generator/planet_generator
	var/list/biome_table
	var/list/cave_biome_table
	var/height_seed
	var/heat_seed
	var/humidity_seed
	var/mountain_height = 0.80
	var/perlin_zoom = 65
	// Surface canyons (Voidcrew Mycelial Abyss style): rust-utils carves winding
	// chasm channels across the surface, punches open shafts down into the caves,
	// adds stairs climbing back up and land bridges over the spans. A threshold
	// of 0 or less disables the whole pass. canyon_rarity (0..1) culls that
	// share of the ridge network, so higher = fewer, larger canyon systems.
	var/canyon_threshold = 0.07
	var/canyon_zoom = 92
	var/canyon_rarity = 0.65
	var/canyon_bridges = 10
	var/canyon_stairs = 12
	// Small circular inter-level shafts (Dungeon<->Deep Caves, Deep
	// Caves<->Caves): rust-utils punches a disc of openspace into the upper
	// level with a stair below it, `level_transitions` per adjacent pair.
	// 0 disables the pass. Rust reports every shaft as a reserved zone in
	// a sidecar file so template stamping never builds over them.
	var/level_transitions = 3
	var/generating = FALSE
	var/zoom_scaled = FALSE
	var/initial_closed_chance = 45
	var/smoothing_iterations = 20
	var/birth_limit = 4
	var/death_limit = 3
	var/area/primary_area_type = /area/planet
	var/area/primary_area
	var/area/cave_area_type = /area/planet/cave
	var/area/cave_area
	var/use_dmm_generation = TRUE
	var/dmm_seed = 0
	var/static/next_planet_file_id = 0
	var/string_gen
	var/list/turf_biome_cache
	var/list/created_features
	var/list/created_mobs

	// These lists are overridable by planet subtypes. Unique POIs are authored multi-Z
	// structures; random ruin groups are kept separate so the planet profile can tune them.
	var/list/unique_poi_templates = list()
	var/list/surface_ruin_files = list()
	var/list/underground_ruin_files = list()
	var/surface_ruins_per_50_tiles = 1
	var/underground_ruins_per_100_tiles = 1

/datum/map_generator/planet_generator/New()
	. = ..()
	height_seed = rand(0, 50000)
	heat_seed = rand(0, 50000)
	humidity_seed = rand(0, 50000)
	if(!dmm_seed)
		dmm_seed = rand(0, 999999)
	primary_area = new primary_area_type
	cave_area = new cave_area_type
	turf_biome_cache = list()

/datum/map_generator/planet_generator/proc/generate_planet_level(planet_name = "Planet", planet_size = 100, baseturf = /turf/closed/void)
	if(generating)
		log_world("MAPGEN ERROR: Generator already busy; refusing a second operation for [planet_name]")
		return null
	if(!isnum(planet_size) || planet_size < 1 || round(planet_size) != planet_size || planet_size + 2 > min(world.maxx, world.maxy))
		log_world("MAPGEN ERROR: Invalid size [planet_size]; planet and its margin must fit in the world")
		return null
	log_world("MAPGEN: Starting generation for [planet_name] ([planet_size]x[planet_size])")
	generating = TRUE

	// Upstream perlin_zoom values are tuned for 255-tile z-levels: at that size a
	// planet spans ~255/zoom perlin cells across the map. Our planets are much
	// smaller, so the raw zoom leaves the whole surface inside 1-2 noise cells and
	// the terrain collapses into a couple of giant concentric biome rings. Rescale
	// the zoom with the planet size so every planet keeps the same noise span as
	// upstream. The flag prevents compounding if a generator is ever reused.
	// The canyon zoom follows the same rule (its base value is tuned for the
	// 255-tile reference too), so canyon systems keep their proportions at
	// every planet size: 250-tile planets get zoom ~90, 123-tile ~44.
	if(!zoom_scaled)
		perlin_zoom = max(1, perlin_zoom * planet_size / PLANET_NOISE_REFERENCE_SIZE)
		canyon_zoom = max(1, canyon_zoom * planet_size / PLANET_NOISE_REFERENCE_SIZE)
		zoom_scaled = TRUE

	var/total_size = planet_size + 2
	var/levels_to_generate = PLANET_TERRAIN_Z_LEVELS

	// The first four entries are the generated terrain stack. Sky levels are appended
	// only after Rust reports how many are needed by the stamped templates.
	var/list/level_definitions = list(
		list("name" = "[planet_name] Dungeon", "baseturf" = /turf/closed/void, "generate_terrain" = TRUE),
		list("name" = "[planet_name] Deep Caves", "baseturf" = /turf/open/openspace/airless/planetary, "generate_terrain" = TRUE),
		list("name" = "[planet_name] Caves", "baseturf" = /turf/open/openspace/airless/planetary, "generate_terrain" = TRUE),
		list("name" = "[planet_name] Surface", "baseturf" = /turf/open/openspace/airless/planetary, "generate_terrain" = TRUE)
	)

	// These 1-based map-local coordinates are authoritative. Rust reserves them before
	// placing anything; the physical BYOND docking ports are created from its report later.
	var/list/docking_plan = build_planet_docking_plan(planet_size, levels_to_generate)
	for(var/list/pad as anything in docking_plan)
		if(pad["x"] < 1 || pad["y"] < 1 || pad["x"] + pad["width"] - 1 > planet_size || pad["y"] + pad["height"] - 1 > planet_size)
			var/pad_id = pad["id"]
			log_world("MAPGEN ERROR: Dock [pad_id] does not fit a [planet_size]x[planet_size] map (physical footprint)")
			generating = FALSE
			return null
	var/file_name
	var/list/stamp_report

	if(use_dmm_generation)
		log_world("MAPGEN: Generating Multi-Z DMM for [planet_name]...")
		var/base_file_name = generate_planet_file(planet_name, planet_size, levels_to_generate, docking_plan)
		if(!base_file_name)
			log_world("MAPGEN ERROR: generate_planet_file failed for [planet_name]")
			generating = FALSE
			return null

		// Both DLL calls are synchronous. Never add world expansion to an exhausted tick.
		CHECK_TICK
		stamp_report = stamp_planet_file(planet_name, base_file_name, planet_size, levels_to_generate, docking_plan)
		if(!stamp_report)
			log_world("MAPGEN ERROR: template stamping failed for [planet_name]")
			generating = FALSE
			return null

		file_name = stamp_report["output_path"]
		var/required_levels = stamp_report["levels"]
		if(!istext(file_name) || !fexists(file_name) || !isnum(required_levels) || required_levels < levels_to_generate || stamp_report["surface_z"] != levels_to_generate)
			log_world("MAPGEN ERROR: Rust returned an invalid placement report for [planet_name]")
			if(file_name && fexists(file_name))
				fdel(file_name)
			generating = FALSE
			return null

		while(length(level_definitions) < required_levels)
			var/sky_level_index = length(level_definitions) - levels_to_generate + 1
			level_definitions += list(list(
				"name" = "[planet_name] Sky [sky_level_index]",
				"baseturf" = /turf/open/openspace/planet_sky,
				"generate_terrain" = FALSE
			))
	else
		// Preserve the legacy path's original single sky level. The DMM path gets
		// its sky tiles directly from Rust and must not be blanket-filled afterwards.
		level_definitions += list(list(
			"name" = "[planet_name] Sky 1",
			"baseturf" = /turf/open/openspace/planet_sky,
			"generate_terrain" = FALSE
		))

	CHECK_TICK
	var/datum/map_zone/mapzone = allocate_planet_stack(planet_name, total_size, total_size, level_definitions, use_dmm_generation)
	if(!mapzone)
		log_world("MAPGEN ERROR: No level space for [planet_name]")
		if(file_name && fexists(file_name))
			fdel(file_name)
		generating = FALSE
		return null

	var/list/datum/virtual_level/created_levels = mapzone.virtual_levels
	var/datum/virtual_level/surface_vlevel = created_levels[levels_to_generate]
	var/turf/load_turf = created_levels[1].get_unreserved_bottom_left_turf()

	if(!load_turf)
		log_world("MAPGEN ERROR: No unreserved turfs available")
		abort_planet(mapzone, list(), file_name)
		return null

	if(use_dmm_generation)
		var/loaded = FALSE
		try
			loaded = load_planet_file(planet_name, file_name, mapzone, planet_size)
		catch(var/exception/error)
			log_world("MAPGEN ERROR: Loading [planet_name] raised [error]")
		if(!loaded)
			log_world("MAPGEN ERROR: load_planet_file failed for [planet_name]")
			abort_planet(mapzone, list(), file_name)
			return null
	else
		// Legacy path: generate the terrain level by level.
		for(var/i in 1 to length(created_levels))
			var/datum/virtual_level/vlevel = created_levels[i]
			var/list/def = level_definitions[i]
			var/generate_terrain_flag = def["generate_terrain"]

			if(generate_terrain_flag)
				var/turf/bottom_left = vlevel.get_unreserved_bottom_left_turf()
				var/turf/top_right = vlevel.get_unreserved_top_right_turf()
				var/list/turf/turfs_to_generate = block(bottom_left, top_right)
				if(length(turfs_to_generate))
					generate_terrain(turfs_to_generate, null)
					override_turf_atmospheres(turfs_to_generate)
					populate_terrain(turfs_to_generate, null)
					smooth_generated_turfs(turfs_to_generate, vlevel.z_value)
					SSlighting.update_turfs_now(turfs_to_generate)

		created_levels[length(created_levels)].fill_in(/turf/open/openspace/planet_sky, /area/planet/sky)

	var/list/dock_report = docking_plan
	if(use_dmm_generation)
		dock_report = stamp_report["docks"]

	var/list/docking_ports = list()
	var/list/created_ports
	try
		created_ports = create_docking_ports(created_levels, load_turf, dock_report, planet_name, docking_ports)
	catch(var/exception/error)
		log_world("MAPGEN ERROR: Dock creation for [planet_name] raised: [error]")
	if(!islist(created_ports) || length(docking_ports) != length(docking_plan))
		log_world("MAPGEN ERROR: Could not create every planned docking port for [planet_name]")
		abort_planet(mapzone, docking_ports, file_name)
		return null

	if(use_dmm_generation)
		mapzone.stack_allocation.set_planet_state(PLANET_STACK_ACTIVE)
	log_world("MAPGEN: Planet [planet_name] generation complete!")
	generating = FALSE
	return list(surface_vlevel, docking_ports, created_levels)

/// Allocates one claim with the same XY footprint across the site's layers.
/datum/map_generator/planet_generator/proc/allocate_planet_stack(site_name, width, height, list/level_definitions, generated = FALSE)
	var/list/level_traits = list()
	for(var/list/definition as anything in level_definitions)
		var/list/traits = list(ZTRAIT_MINING = TRUE, ZTRAIT_BASETURF = definition["baseturf"])
		if(generated)
			traits[ZTRAIT_PLANET_POOL] = TRUE
		level_traits += list(traits)
	var/datum/level_allocation/stack = GLOB.level_allocator.allocate(width, height, level_traits)
	if(!stack)
		return null
	var/datum/map_zone/mapzone = SSmapping.create_map_zone("[site_name] Zone")
	mapzone.stack_allocation = stack
	if(generated)
		stack.planet_level_ids = list()
	for(var/i in 1 to length(level_definitions))
		var/list/definition = level_definitions[i]
		var/datum/virtual_level/vlevel = new(definition["name"], stack.get_level_traits(i), mapzone, stack.low_x, stack.low_y, stack.high_x, stack.high_y, stack.get_z(i))
		vlevel.reserve_margin(1, defer_edges = generated)
		if(generated)
			stack.planet_level_ids += vlevel.id
	if(generated)
		stack.set_planet_state(PLANET_STACK_RESERVED)
	return mapzone

/// Loads a standalone DMM whose layers define the whole stack for this site.
/datum/map_generator/planet_generator/proc/load_authored_planet_site(site_name, map_path, list/level_names, landing_level_index, list/docking_plan)
	var/datum/map_template/planet_site/template = new()
	template.mappath = map_path
	template.name = site_name
	var/list/bounds = template.preload_size(map_path, TRUE)
	if(!bounds || bounds[MAP_MINX] != 1 || bounds[MAP_MINY] != 1 || bounds[MAP_MINZ] != 1 || bounds[MAP_MAXZ] != length(level_names))
		log_world("MAPGEN ERROR: Invalid authored DMM bounds for [site_name]")
		return null
	if(landing_level_index < 1 || landing_level_index > length(level_names) || landing_level_index != round(landing_level_index))
		return null
	for(var/list/berth as anything in docking_plan)
		if(berth["z"] != landing_level_index)
			return null
	var/list/definitions = list()
	for(var/level_name in level_names)
		definitions += list(list("name" = "[site_name] [level_name]", "baseturf" = /turf/open/space/basic))
	var/datum/map_zone/mapzone = allocate_planet_stack(site_name, template.width + 2, template.height + 2, definitions)
	if(!mapzone)
		return null
	var/list/datum/virtual_level/levels = mapzone.virtual_levels
	var/datum/virtual_level/bottom_level = levels[1]
	var/turf/origin = bottom_level.get_unreserved_bottom_left_turf()
	var/list/docking_ports = list()
	try
		if(origin && template.load(origin, centered = FALSE) && create_docking_ports(levels, origin, docking_plan, site_name, docking_ports))
			return list(levels[landing_level_index], docking_ports, levels)
	catch(var/exception/error)
		log_world("MAPGEN ERROR: Authored site load failed for [site_name]: [error]")
	abort_planet(mapzone, docking_ports)
	return null

/// Releases the docks, map zone and any intermediate file after a failed site load.
/datum/map_generator/planet_generator/proc/abort_planet(datum/map_zone/mapzone, list/obj/docking_port/stationary/docking_ports, file_name)
	for(var/obj/docking_port/stationary/dock as anything in docking_ports)
		qdel(dock, TRUE)
	qdel(mapzone)
	if(file_name && fexists(file_name))
		fdel(file_name)
	generating = FALSE

/**
 * Generates the base terrain via rust-g and saves it as a multi-z DMM file.
 * Template stamping is a separate call so a failed placement never corrupts the base map.
 *
 * Returns the base file name, or null if rust-g failed.
 */
/datum/map_generator/planet_generator/proc/generate_planet_file(planet_name, planet_size, z_levels_count = 1, list/docking_plan = null)
	log_world("MAPGEN_DMM: Building JSON config for [planet_name] (Z-Levels: [z_levels_count])...")
	var/config_json = build_biome_config_json(planet_size, planet_size, dmm_seed, z_levels_count, docking_plan)

	var/file_name
	do
		var/run_id = ++next_planet_file_id
		file_name = "data/tmp/planet_[world.port]_[world.realtime]_[run_id]_base.dmm"
	while(fexists(file_name) || fexists("[file_name].stamped.dmm"))

	// The native generator opens the file directly and expects its parent directory to exist.
	rustg_file_write("", file_name)
	CHECK_TICK
	log_world("MAPGEN_DMM: Calling rust-g to save base DMM to [file_name]...")
	var/base_started = REALTIMEOFDAY
	var/result = rustg_planet_generator_save_dmm(config_json, file_name)
	log_world("MAPGEN_TIME [planet_name] seed=[dmm_seed] base_ffi_ds=[REALTIMEOFDAY - base_started]")
	if(result != "1")
		log_world("MAPGEN_DMM ERROR: rust-g failed: [result]")
		if(fexists(file_name))
			fdel(file_name)
		return null
	return file_name

/// Reads the transition-shaft reservations rust-utils wrote next to the base
/// DMM ("<file>.transitions.json") and deletes the sidecar: template stamping
/// consumes it exactly once, so a failed stamp never leaves stale zones
/// behind. Returns an empty list when the pass was disabled or the file is
/// unreadable — a missing reservation only risks a ruin over a shaft, never a
/// broken map.
/datum/map_generator/planet_generator/proc/read_transition_zones(base_file_name)
	var/sidecar_path = "[base_file_name].transitions.json"
	if(!fexists(sidecar_path))
		return list()
	var/list/payload
	try
		payload = json_decode(file2text(sidecar_path))
	catch(var/exception/error)
		log_world("MAPGEN_STAMP ERROR: could not read [sidecar_path]: [error]")
		return list()
	fdel(sidecar_path)
	var/list/zones = payload["transitions"]
	if(!islist(zones) || !length(zones))
		log_world("MAPGEN_STAMP ERROR: malformed transition zones in [sidecar_path]")
		return list()
	log_world("MAPGEN_STAMP: reserving [length(zones)] inter-level transition shafts")
	return zones

/**
 * Stamps the DM-owned dock plan, authored unique POIs, and ordinary ruins into the base DMM.
 * The returned report is authoritative for both the final Z count and physical docking ports.
 */
/datum/map_generator/planet_generator/proc/stamp_planet_file(planet_name, base_file_name, planet_size, levels_to_generate, list/docking_plan)
	var/output_file = "[base_file_name].stamped.dmm"

	var/surface_ruin_count = max(1, round(planet_size / 50) * surface_ruins_per_50_tiles)
	var/underground_ruin_count = max(1, round(planet_size / 100) * underground_ruins_per_100_tiles)

	var/list/template_groups = list(
		"unique" = unique_poi_templates,
		"surface" = list(
			"files" = surface_ruin_files,
			"count" = surface_ruin_count,
			"min_separation" = 6,
			"avoid_turfs" = list("/turf/open/water", "/turf/open/openspace/airless/planetary"),
			"avoid_max_fraction" = 0.1
		),
		"underground" = list(
			"files" = underground_ruin_files,
			"count" = underground_ruin_count,
			"min_separation" = 6
		)
	)

	if(!length(surface_ruin_files) || surface_ruins_per_50_tiles <= 0)
		template_groups -= "surface"
	if(!length(underground_ruin_files) || underground_ruins_per_100_tiles <= 0)
		template_groups -= "underground"
	var/list/stamp_config = list(
		"map_path" = base_file_name,
		"output_path" = output_file,
		"seed" = dmm_seed,
		"margin" = 2,
		"min_separation" = 6,
		"placement_tries" = 200,
		// Keep one sky level for open space; taller surface POIs automatically add more.
		"sky_levels" = 1,
		"sky_turf" = "/turf/open/openspace/planet_sky",
		"sky_area" = "/area/planet/sky",
		"docks" = docking_plan,
		// The generator's transition shafts (small circular inter-level
		// holes with stairs) come back as reserved rectangles in a
		// sidecar next to the base DMM; claim them before any template
		// so ruins never build over a shaft.
		"reserved_zones" = read_transition_zones(base_file_name),
		"templates" = template_groups
	)

	log_world("MAPGEN_STAMP: Reserving [length(docking_plan)] landing zones and stamping templates...")
	var/stamp_started = REALTIMEOFDAY
	var/result = rustg_planet_generator_stamp_templates(json_encode(stamp_config))
	log_world("MAPGEN_TIME [planet_name] seed=[dmm_seed] stamp_ffi_incl_json_ds=[REALTIMEOFDAY - stamp_started]")
	if(!istext(result) || copytext(result, 1, 2) != "{")
		log_world("MAPGEN_STAMP ERROR: [result]")
		if(fexists(base_file_name))
			fdel(base_file_name)
		if(fexists(output_file))
			fdel(output_file)
		return null

	var/list/report
	try
		report = json_decode(result)
	catch(var/exception/error)
		log_world("MAPGEN_STAMP ERROR: Failed to decode report for [planet_name]: [error]")
		if(fexists(base_file_name))
			fdel(base_file_name)
		if(fexists(output_file))
			fdel(output_file)
		return null
	if(!islist(report) || !report["ok"] || !isnum(report["levels"]) || !islist(report["docks"]) || length(report["docks"]) != length(docking_plan))
		log_world("MAPGEN_STAMP ERROR: Rust returned an incomplete report: [result]")
		if(fexists(base_file_name))
			fdel(base_file_name)
		if(fexists(output_file))
			fdel(output_file)
		return null

	if(report["output_path"] != output_file || report["levels"] != round(report["levels"]) || !fexists(output_file) || report["width"] != planet_size || report["height"] != planet_size || report["surface_z"] != levels_to_generate || report["levels"] < levels_to_generate)
		log_world("MAPGEN_STAMP ERROR: Rust output dimensions do not match the planet plan")
		if(fexists(base_file_name))
			fdel(base_file_name)
		if(fexists(output_file))
			fdel(output_file)
		return null

	fdel(base_file_name)
	var/placed_count = length(report["placed"])
	var/skipped_count = length(report["skipped"])
	var/failed_count = length(report["failed"])
	var/total_levels = report["levels"]
	log_world("MAPGEN_STAMP: [placed_count] templates placed; [skipped_count] skipped; [failed_count] placement failures; [total_levels] total levels")
	return report

#define PLANET_DEFAULT_ATMOS "o2=22;n2=82;TEMP=293.15"

/// Only the newly reserved procedural stack may use direct construction.
/datum/map_generator/planet_generator/proc/load_planet_file(planet_name, file_name, datum/map_zone/zone, expected_size)
	var/datum/level_allocation/stack = zone.stack_allocation
	var/list/levels = zone.virtual_levels
	var/expected_levels = length(levels)
	var/stage_started = REALTIMEOFDAY
	var/datum/parsed_map/planet_stack/parsed = new(file(file_name))
	fdel(file_name)
	log_world("MAPGEN_TIME [planet_name] seed=[dmm_seed] preload_ds=[REALTIMEOFDAY - stage_started]")
	if(!parsed.valid_shape(expected_size, expected_levels))
		return FALSE
	if(stack.high_x - stack.low_x != expected_size + 1 || stack.high_y - stack.low_y != expected_size + 1)
		return FALSE
	var/load_started = REALTIMEOFDAY
	if(!stack.prepare_planet(levels))
		return FALSE

	var/min_x = stack.low_x + 1
	var/min_y = stack.low_y + 1
	if(!parsed.load_into(stack))
		return FALSE
	var/list/bounds = parsed.bounds
	if(!bounds || bounds[MAP_MINX] != min_x || bounds[MAP_MINY] != min_y || bounds[MAP_MINZ] != stack.low_z || bounds[MAP_MAXX] != stack.high_x - 1 || bounds[MAP_MAXY] != stack.high_y - 1 || bounds[MAP_MAXZ] != stack.get_z(expected_levels))
		return FALSE
	log_world("MAPGEN_TIME [planet_name] seed=[dmm_seed] placement_ds=[REALTIMEOFDAY - load_started]")

	stack.set_planet_state(PLANET_STACK_INITIALIZING)
	stage_started = REALTIMEOFDAY
	var/list/turfs = block(min_x, min_y, stack.low_z, stack.high_x - 1, stack.high_y - 1, stack.get_z(expected_levels))
	for(var/turf/tile as anything in turfs)
		// A skipped or missing TGM coordinate must never become a live placeholder.
		if(tile.type == /turf/planet_placeholder)
			return FALSE
		if(isopenturf(tile))
			var/turf/open/open_tile = tile
			if(open_tile.planetary_atmos)
				open_tile.initial_gas_mix = PLANET_DEFAULT_ATMOS
		CHECK_TICK

	require_area_resort()
	var/datum/map_template/planet_site/template = new()
	// The perimeter isolates this stack. Finish its wall and terrain sprites
	// before the landing camera or the shuttle can see the site.
	if(!template.initialize_template_atoms(turfs, budgeted = TRUE, finish_smoothing = TRUE))
		return FALSE
	log_world("MAPGEN_TIME [planet_name] seed=[dmm_seed] initialize_ds=[REALTIMEOFDAY - stage_started]")
	stage_started = REALTIMEOFDAY
	// The solid perimeter has no air links.
	for(var/turf/tile as anything in turfs)
		SSair.adjacent_rebuild -= tile
		if(isopenturf(tile))
			tile.immediate_calculate_adjacent_turfs()
		tile.levelupdate()
		CHECK_TICK
	log_world("MAPGEN_TIME [planet_name] seed=[dmm_seed] atmos_ds=[REALTIMEOFDAY - stage_started]")
	stage_started = REALTIMEOFDAY
	stack.bake_planet_navigation(levels)
	log_world("MAPGEN_TIME [planet_name] seed=[dmm_seed] nav_ds=[REALTIMEOFDAY - stage_started]")
	stage_started = REALTIMEOFDAY
	SSlighting.update_turfs_now(turfs)
	log_world("MAPGEN_TIME [planet_name] seed=[dmm_seed] lighting_ds=[REALTIMEOFDAY - stage_started]")
	log_world("MAPGEN_TIME [planet_name] seed=[dmm_seed] load_ds=[REALTIMEOFDAY - load_started]")
	return TRUE

/**
 * Builds a JSON config string containing all generation parameters and biome
 * configurations, to be passed to rust-g's planet_generator_save_dmm.
 */
/datum/map_generator/planet_generator/proc/build_biome_config_json(width, height, seed, z_levels = 1, list/docking_plan = null)
	// 1. Collect unique biome types from both tables
	var/list/biome_type_to_index = list()
	var/list/biome_defs = list()

	var/list/tables_to_scan = list(biome_table, cave_biome_table)
	for(var/list/table in tables_to_scan)
		if(!table)
			continue
		for(var/heat_key in table)
			var/list/humidity_map = table[heat_key]
			if(!humidity_map)
				continue
			for(var/humidity_key in humidity_map)
				var/biome_path = humidity_map[humidity_key]
				if(!biome_path || (biome_path in biome_type_to_index))
					continue
				biome_type_to_index[biome_path] = biome_defs.len // 0-indexed
				biome_defs += list(get_biome_def_json(biome_path))

	// 2. Build surface table (6 heat × 5 humidity)
	var/list/surface_indices = list()
	var/list/heat_keys_surface = list(
		BIOME_COLDEST, BIOME_COLD, BIOME_WARM,
		BIOME_TEMPERATE, BIOME_HOT, BIOME_HOTTEST,
	)
	var/list/humidity_keys = list(
		BIOME_LOWEST_HUMIDITY, BIOME_LOW_HUMIDITY, BIOME_MEDIUM_HUMIDITY,
		BIOME_HIGH_HUMIDITY, BIOME_HIGHEST_HUMIDITY,
	)
	for(var/heat_key in heat_keys_surface)
		var/list/row = list()
		for(var/humidity_key in humidity_keys)
			var/biome_path = biome_table?[heat_key]?[humidity_key]
			row += biome_type_to_index[biome_path] || 0
		surface_indices += list(row)

	// 3. Build cave table (4 heat × 5 humidity)
	var/list/cave_indices = list()
	var/list/heat_keys_cave = list(
		BIOME_COLDEST_CAVE, BIOME_COLD_CAVE, BIOME_WARM_CAVE, BIOME_HOT_CAVE,
	)
	for(var/heat_key in heat_keys_cave)
		var/list/row = list()
		for(var/humidity_key in humidity_keys)
			var/biome_path = cave_biome_table?[heat_key]?[humidity_key]
			row += biome_type_to_index[biome_path] || 0
		cave_indices += list(row)

	// 4. Build final config and encode as JSON
	// The native generator splits one 64-bit seed into its three perlin fields:
	//   height   = Perlin(seed & 0xFFFFFFFF)
	//   heat     = Perlin(seed >> 32)
	//   humidity = Perlin((seed & 0xFFFFFFFF) ^ 0xDEADBEEF)
	// dmm_seed never reaches 2^32, so the heat field would collapse to Perlin(0)
	// for every planet, making all worlds share one climate layout. Carry a fresh
	// heat seed in the upper 32 bits instead; rand(0, 50000) * 2^32 + seed stays
	// exactly representable as a BYOND number (a double).
	var/noise_seed = rand(0, 50000) * 4294967296 + seed
	var/list/config = list(
		"width" = width,
		"height" = height,
		"seed" = noise_seed,
		"mountain_height" = mountain_height,
		"perlin_zoom" = perlin_zoom,
		"ca_closed_chance" = initial_closed_chance,
		"ca_iterations" = smoothing_iterations,
		"ca_birth_limit" = birth_limit,
		"ca_death_limit" = death_limit,
		"surface_area" = "[primary_area_type]",
		"cave_area" = "[cave_area_type]",
		"biome_defs" = biome_defs,
		"surface_table" = surface_indices,
		"cave_table" = cave_indices,
		"z_levels" = z_levels,
		"canyon_threshold" = canyon_threshold,
		"canyon_zoom" = canyon_zoom,
		"canyon_rarity" = canyon_rarity,
		"canyon_bridges" = canyon_bridges,
		"canyon_stairs" = canyon_stairs,
		"canyon_turf" = "/turf/open/openspace/airless/planetary",
		"level_transitions" = level_transitions,
		"docks" = docking_plan || list(),
	)
	var/config_json = json_encode(config)
	// The native side parses the seed as an unsigned 64-bit integer. If BYOND's
	// JSON writer ever degrades the number (scientific notation, lost precision),
	// fall back to the plain 32-bit seed so the planet still generates.
	var/static/regex/seed_guard = new/regex("\"seed\": *(\[0-9\]+)\[,}]")
	if(!seed_guard.Find(config_json) || text2num(seed_guard.group[1]) != noise_seed)
		config["seed"] = seed
		config_json = json_encode(config)
	return config_json

/**
 * Reads a biome type's definition and returns it as an associative list
 * suitable for JSON encoding.
 */
/datum/map_generator/planet_generator/proc/get_biome_def_json(biome_path)
	var/datum/biome/B = new biome_path

	var/list/flora_json = weights_from_expanded(B.flora_types)
	var/list/feature_json = weights_from_expanded(B.feature_types)
	var/list/fauna_json = weights_from_expanded(B.fauna_types)

	var/open_turf = B.open_turf_type
	var/closed_turf = B.closed_turf_type
	var/flora_chance = B.flora_density
	var/feature_chance = B.feature_density
	var/fauna_chance = B.fauna_density
	var/mob_exclusion_radius = B.mob_exclusion_radius
	var/feature_exclusion_radius = B.feature_exclusion_radius

	qdel(B)

	return list(
		"open_turf" = open_turf ? "[open_turf]" : "",
		"closed_turf" = closed_turf ? "[closed_turf]" : "",
		"flora_chance" = flora_chance,
		"flora" = flora_json,
		"feature_chance" = feature_chance,
		"features" = feature_json,
		"fauna_chance" = fauna_chance,
		"fauna" = fauna_json,
		"mob_exclusion_radius" = mob_exclusion_radius,
		"feature_exclusion_radius" = feature_exclusion_radius,
	)

/**
 * Takes an expanded flat list (output of expand_weights) and reconstructs
 * a list of (path, weight) pairs by counting occurrences of each entry.
 */
/datum/map_generator/planet_generator/proc/weights_from_expanded(list/expanded)
	var/list/result = list()
	if(!length(expanded))
		return result

	var/list/path_counts = list()
	for(var/entry in expanded)
		path_counts[entry] = (path_counts[entry] || 0) + 1

	for(var/entry in path_counts)
		result += list(list(
			"path" = "[entry]",
			"weight" = path_counts[entry],
		))
	return result

/**
 * Creates docking ports for ship landing
 */
/**
 * Builds map-local (1-based) reservations. The same records are passed to Rust and
 * later used to create BYOND ports, so the two systems cannot roll different locations.
 */
/proc/build_planet_docking_plan(planet_size, surface_z)
	var/list/docks = list()
	var/dock_width = 20
	var/dock_height = 20
	var/dock_padding = 5
	var/first_x = dock_padding + 1
	var/first_y = dock_padding + 1
	var/second_x = first_x + dock_width + dock_padding
	var/second_y = first_y + dock_height + dock_padding
	// Reserve a wide berth for frigates before stamping ruins. Keep small maps in bounds.
	var/wide_dock_width = clamp(planet_size - second_x + 1 - dock_padding, dock_width, 40)

	docks += list(list(
		"id" = "landing_1",
		"x" = first_x,
		"y" = first_y,
		"width" = dock_width,
		"height" = dock_height,
		"z" = surface_z,
		"depth" = 0,
		"padding" = dock_padding
	))
	docks += list(list(
		"id" = "landing_2",
		"x" = second_x,
		"y" = first_y,
		"width" = wide_dock_width,
		"height" = dock_height,
		"z" = surface_z,
		"depth" = 0,
		"padding" = dock_padding
	))

	if(planet_size + 2 >= 150)
		docks += list(list(
			"id" = "landing_3",
			"x" = first_x,
			"y" = second_y,
			"width" = dock_width,
			"height" = dock_height,
			"z" = surface_z,
			"depth" = 0,
			"padding" = dock_padding
		))
		docks += list(list(
			"id" = "landing_4",
			"x" = second_x,
			"y" = second_y,
			"width" = dock_width,
			"height" = dock_height,
			"z" = surface_z,
			"depth" = 0,
		"padding" = dock_padding
		))

	return docks

/**
 * Creates physical docking ports at the exact local coordinates returned by the Rust stamper.
 * Every target is validated before any port is spawned, avoiding half-created dock plans.
 */
/datum/map_generator/planet_generator/proc/create_docking_ports(list/created_levels, turf/load_turf, list/dock_report, planet_name, list/docking_ports = null)
	if(!load_turf || !islist(created_levels) || !islist(dock_report) || !length(dock_report))
		return null

	var/list/port_placements = list()
	for(var/list/dock_data as anything in dock_report)
		var/dock_z = dock_data["z"]
		var/dock_x = dock_data["x"]
		var/dock_y = dock_data["y"]
		var/dock_width = dock_data["width"]
		var/dock_height = dock_data["height"]
		if(!isnum(dock_z) || dock_z < 1 || dock_z > length(created_levels) || !isnum(dock_x) || !isnum(dock_y) || !isnum(dock_width) || !isnum(dock_height) || dock_width < 1 || dock_height < 1)
			return null

		if(dock_x != round(dock_x) || dock_y != round(dock_y) || dock_width != round(dock_width) || dock_height != round(dock_height) || dock_z != round(dock_z))
			return null
		var/datum/virtual_level/dock_level = created_levels[dock_z]
		if(!dock_level)
			return null
		var/turf/first = dock_level.get_unreserved_bottom_left_turf()
		var/turf/last = dock_level.get_unreserved_top_right_turf()
		if(!first || !last || first.x != load_turf.x || first.y != load_turf.y)
			return null
		if(dock_x < 1 || dock_y < 1 || first.x + dock_x + dock_width - 2 > last.x || first.y + dock_y + dock_height - 2 > last.y)
			return null

		var/turf/dock_turf = locate(load_turf.x + dock_x - 1, load_turf.y + dock_y - 1, dock_level.z_value)
		if(!dock_turf)
			return null

		port_placements += list(list("data" = dock_data, "turf" = dock_turf))

	if(isnull(docking_ports))
		docking_ports = list()
	var/dock_index = 0
	for(var/list/placement as anything in port_placements)
		dock_index++
		var/list/dock_data = placement["data"]
		var/turf/primary_turf = placement["turf"]
		var/dock_id = dock_data["id"]
		if(!dock_id)
			dock_id = "landing_[dock_index]"

		var/obj/docking_port/stationary/dock = new(primary_turf)
		if(QDELETED(dock))
			return null
		docking_ports += dock
		dock.dir = NORTH
		dock.name = "[planet_name] Landing Zone #[dock_index] ([dock_id])"
		dock.height = dock_data["height"]
		dock.width = dock_data["width"]
		dock.dheight = 0
		dock.dwidth = 0
		dock.adjust_dock_for_landing = TRUE
		dock.planet_generator = src

	return docking_ports

/**
 * Get the appropriate biome for a turf based on perlin noise values
 */
/datum/map_generator/planet_generator/proc/get_biome(turf/target_turf)
	if(turf_biome_cache[target_turf])
		return turf_biome_cache[target_turf]

	var/drift_x = (target_turf.x + rand(-1, 1)) / perlin_zoom
	var/drift_y = (target_turf.y + rand(-1, 1)) / perlin_zoom

	var/height = text2num(rustg_noise_get_at_coordinates("[height_seed]", "[drift_x]", "[drift_y]"))
	var/heat = text2num(rustg_noise_get_at_coordinates("[heat_seed]", "[drift_x]", "[drift_y]"))
	var/humidity = text2num(rustg_noise_get_at_coordinates("[humidity_seed]", "[drift_x]", "[drift_y]"))

	var/is_cave = (mountain_height < 1) && (height > mountain_height)

	var/list/selected_table = is_cave ? cave_biome_table : biome_table
	if(!selected_table)
		log_world("ERROR: No biome table found for planet generator!")
		return null

	var/heat_level
	if(is_cave)
		if(heat < 0.25)
			heat_level = BIOME_COLDEST_CAVE
		else if(heat < 0.50)
			heat_level = BIOME_COLD_CAVE
		else if(heat < 0.75)
			heat_level = BIOME_WARM_CAVE
		else
			heat_level = BIOME_HOT_CAVE
	else
		if(heat < 0.20)
			heat_level = BIOME_COLDEST
		else if(heat < 0.40)
			heat_level = BIOME_COLD
		else if(heat < 0.60)
			heat_level = BIOME_WARM
		else if(heat < 0.65)
			heat_level = BIOME_TEMPERATE
		else if(heat < 0.80)
			heat_level = BIOME_HOT
		else
			heat_level = BIOME_HOTTEST

	var/humidity_level
	if(humidity < 0.20)
		humidity_level = BIOME_LOWEST_HUMIDITY
	else if(humidity < 0.40)
		humidity_level = BIOME_LOW_HUMIDITY
	else if(humidity < 0.60)
		humidity_level = BIOME_MEDIUM_HUMIDITY
	else if(humidity < 0.80)
		humidity_level = BIOME_HIGH_HUMIDITY
	else
		humidity_level = BIOME_HIGHEST_HUMIDITY

	var/biome_type = selected_table[heat_level]?[humidity_level]
	if(!biome_type)
		log_world("ERROR: No biome found for heat=[heat_level], humidity=[humidity_level]")
		return null

	var/datum/biome/selected_biome = new biome_type
	turf_biome_cache[target_turf] = selected_biome

	return selected_biome

/**
 * Override generate_terrain from parent class
 */
/datum/map_generator/planet_generator/generate_terrain(list/turfs, area/generate_in)
	if(!biome_table)
		log_world("ERROR: No biome table set for planet generator!")
		return

	var/list/biome_to_turfs = list()
	var/list/turf/surface_turfs = list()
	var/list/turf/cave_turfs = list()

	log_world("MAPGEN: Beginning biome selection for [length(turfs)] turfs...")

	for(var/turf/T as anything in turfs)
		var/datum/biome/selected_biome = get_biome(T)
		if(!selected_biome)
			continue

		var/drift_x = (T.x + rand(-1, 1)) / perlin_zoom
		var/drift_y = (T.y + rand(-1, 1)) / perlin_zoom
		var/height = text2num(rustg_noise_get_at_coordinates("[height_seed]", "[drift_x]", "[drift_y]"))

		if(mountain_height < 1 && height > mountain_height)
			cave_turfs += T
		else
			surface_turfs += T

		if(!biome_to_turfs[selected_biome])
			biome_to_turfs[selected_biome] = list()
		biome_to_turfs[selected_biome] += T

		CHECK_TICK

	log_world("MAPGEN: Found [length(biome_to_turfs)] unique biomes. Surface: [length(surface_turfs)], Caves: [length(cave_turfs)]")

	for(var/datum/biome/current_biome as anything in biome_to_turfs)
		var/list/turf/biome_turfs = biome_to_turfs[current_biome]
		log_world("MAPGEN: Generating [length(biome_turfs)] turfs for biome [current_biome.type]...")

		var/use_string = (istype(current_biome, /datum/biome/cave) && string_gen) ? string_gen : null
		var/list/turf/generated_turfs = current_biome.generate_turfs_for_terrain(biome_turfs, use_string)

		for(var/turf/new_turf as anything in generated_turfs)
			if(new_turf in cave_turfs)
				cave_area.contents += new_turf
			else
				primary_area.contents += new_turf
			CHECK_TICK

	log_world("MAPGEN: Terrain generation complete!")

/**
 * Override populate_terrain from parent class
 */
/datum/map_generator/planet_generator/populate_terrain(list/turfs, area/generate_in)
	var/flora_allowed = TRUE
	var/features_allowed = TRUE
	var/fauna_allowed = TRUE

	log_world("MAPGEN: Beginning population of [length(turfs)] turfs...")

	for(var/turf/target_turf as anything in turfs)
		var/datum/biome/turf_biome = turf_biome_cache[target_turf]
		if(!turf_biome)
			continue

		if(isclosedturf(target_turf))
			turf_biome.populate_turfs(target_turf, FALSE, features_allowed, FALSE)
			CHECK_TICK
			continue

		turf_biome.populate_turfs(target_turf, flora_allowed, features_allowed, fauna_allowed)
		CHECK_TICK

	log_world("MAPGEN: Population complete!")

/**
 * Smooth all generated turfs to fix borders and transitions
 */
/datum/map_generator/planet_generator/proc/smooth_generated_turfs(list/turf/turfs, z_level)
	log_world("MAPGEN: Beginning smoothing pass for [length(turfs)] turfs...")

	var/smoothed_count = 0
	for(var/turf/T as anything in turfs)
		if(T.smoothing_flags & (SMOOTH_BITMASK | SMOOTH_DIAGONAL_CORNERS))
			T.smooth_icon()
			smoothed_count++

			for(var/turf/adjacent in orange(1, T))
				if(adjacent.smoothing_flags & (SMOOTH_BITMASK | SMOOTH_DIAGONAL_CORNERS))
					adjacent.smooth_icon()

		CHECK_TICK

	log_world("MAPGEN: Smoothing complete! Smoothed [smoothed_count] turfs.")

// ============================================================================
// ATMOSPHERIC PROCESSING
// ============================================================================

/datum/map_generator/planet_generator/proc/override_turf_atmospheres(list/turf/turfs_to_process)
	if(!length(turfs_to_process))
		return

	for(var/turf/open/target_turf as anything in turfs_to_process)
		CHECK_TICK
		if(!istype(target_turf))
			continue

		if(!target_turf.planetary_atmos)
			continue

		target_turf.initial_gas_mix = PLANET_DEFAULT_ATMOS

		if(target_turf.air)
			target_turf.air = target_turf.create_gas_mixture()

#undef PLANET_DEFAULT_ATMOS
#undef PLANET_NOISE_REFERENCE_SIZE
