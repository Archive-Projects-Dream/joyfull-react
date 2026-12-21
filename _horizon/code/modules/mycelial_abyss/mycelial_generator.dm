// =============================================================================
// MYCELIAL ABYSS PLANET — orbital planet type + worldgen v2 generator
//
// The full Voidcrew2 "Mycelial Planet": a 123x123 3-tier stack (Abyss, Root
// Terraces, Canopy Shelf) carved by the deterministic worldgen v2 planner —
// winding chasm canyons, waterfalls, root bridges, ramps, updrafts, veins and
// the Sovereign Sanctum — realized straight onto reserved planet-pool virtual
// levels instead of the rust-utils DMM pipeline.
// =============================================================================

// The /datum/orbital_object/planet/mycelial type itself lives in
// modules/orbital_map/object_types/planets.dm next to the other ported worlds.

/datum/map_generator/planet_generator/mycelial
        use_dmm_generation = FALSE
        primary_area_type = /area/planet/mycelial_canopy
        cave_area_type = /area/planet/mycelial_terraces

/datum/map_generator/planet_generator/mycelial/generate_planet_level(planet_name = "Mycelial Planet", planet_size = 123, baseturf = /turf/open/misc/mycelial/canopy_loam)
        if(generating)
                log_world("MAPGEN ERROR: Generator already busy; refusing a second operation for [planet_name]")
                return null
        var/size = clamp(round(planet_size), 60, 123)
        if(size + 2 > min(world.maxx, world.maxy))
                log_world("MAPGEN ERROR: Invalid size [size]; planet and its margin must fit in the world")
                return null
        log_world("MAPGEN: Starting Mycelial Abyss generation for [planet_name] ([size]x[size], worldgen v2)")
        generating = TRUE

        var/list/level_definitions = list(
                list("name" = "[planet_name] Abyss", "baseturf" = /turf/open/misc/mycelial/abyss_basalt),
                list("name" = "[planet_name] Root Terraces", "baseturf" = /turf/open/openspace/mycelial),
                list("name" = "[planet_name] Canopy Shelf", "baseturf" = /turf/open/misc/mycelial/canopy_loam),
                list("name" = "[planet_name] Sky", "baseturf" = /turf/open/openspace/planet_sky),
        )

        var/datum/map_zone/mapzone = allocate_planet_stack(planet_name, size + 2, size + 2, level_definitions, TRUE)
        if(!mapzone)
                log_world("MAPGEN ERROR: No level space for [planet_name]")
                generating = FALSE
                return null

        var/list/datum/virtual_level/created_levels = mapzone.virtual_levels
        var/datum/level_allocation/stack = mapzone.stack_allocation
        var/list/datum/virtual_level/terrain_levels = list(created_levels[1], created_levels[2], created_levels[3])
        var/turf/load_turf = created_levels[1].get_unreserved_bottom_left_turf()
        if(!load_turf || !stack.prepare_planet(terrain_levels))
                log_world("MAPGEN ERROR: Could not prepare the mycelial stack for [planet_name]")
                abort_planet(mapzone, list())
                return null

        // Deterministic Voidcrew2 planner + bottom-up realization.
        GLOB.mycelial_fauna_spawned = 0
        var/datum/worldgen_v2/mycelial_abyss/worldgen = new
        if(!worldgen.generate_stack(terrain_levels, list(), dmm_seed, ZONE_YELLOW, TRUE))
                log_world("MAPGEN ERROR: Mycelial worldgen v2 failed for [planet_name]")
                abort_planet(mapzone, list())
                return null

        // Layer areas, atmos rebuild and edge handling mirroring the DMM loader.
        var/area/abyss_area = new /area/planet/mycelial_abyss
        var/area/terrace_area = new /area/planet/mycelial_terraces
        var/area/canopy_area = new /area/planet/mycelial_canopy
        var/list/layer_areas = list(abyss_area, terrace_area, canopy_area)
        var/list/turf/turfs = list()
        for(var/i in 1 to 3)
                var/datum/virtual_level/level = terrain_levels[i]
                var/area/layer_area = layer_areas[i]
                for(var/turf/tile as anything in level.get_block())
                        turfs += tile
                        if(tile.type == /turf/planet_placeholder)
                                log_world("MAPGEN ERROR: Unmaterialized mycelial tile at [COORD(tile)]")
                                abort_planet(mapzone, list())
                                return null
                        var/area/old_area = get_area(tile)
                        layer_area.contents += tile
                        tile.change_area(old_area, layer_area)
                        CHECK_TICK

        require_area_resort()
        for(var/turf/tile as anything in turfs)
                SSair.adjacent_rebuild -= tile
                if(isopenturf(tile))
                        tile.immediate_calculate_adjacent_turfs()
                tile.levelupdate()
                CHECK_TICK
        stack.bake_planet_navigation(terrain_levels)
        SSlighting.update_turfs_now(turfs)

        // Spore squalls sweep the canopy shelf.
        var/datum/weather/spore_squall/squall = new(list(created_levels[3].z_value))
        squall.start()

        // Landing berths on the solid southern canopy shelf.
        var/list/docking_plan = build_planet_docking_plan(size, 3)
        var/list/docking_ports = list()
        try
                if(!create_docking_ports(created_levels, load_turf, docking_plan, planet_name, docking_ports))
                        abort_planet(mapzone, docking_ports)
                        return null
        catch(var/exception/error)
                log_world("MAPGEN ERROR: Dock creation for [planet_name] raised: [error]")
                abort_planet(mapzone, docking_ports)
                return null

        stack.set_planet_state(PLANET_STACK_ACTIVE)
        log_world("MAPGEN: Mycelial planet [planet_name] generation complete! waterfalls=[worldgen.waterfall_count] ramps=[length(worldgen.ramps_32) + length(worldgen.ramps_21)] bridges=[worldgen.river_bridge_count + worldgen.chasm_bridge_count] sanctum_reachable=[worldgen.sanctum_reachable]")
        generating = FALSE
        return list(created_levels[3], docking_ports, created_levels)
