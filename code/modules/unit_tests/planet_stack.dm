/// A generated stack can be recycled while its neighbour on the same physical Zs stays live.
/datum/unit_test/planet_stack
	var/list/datum/map_zone/zones = list()
	var/datum/map_generator/planet_generator/generator

/datum/unit_test/planet_stack/Destroy()
	for(var/datum/map_zone/zone as anything in zones)
		if(!QDELETED(zone))
			qdel(zone)
	QDEL_NULL(generator)
	return ..()

/datum/unit_test/planet_stack/proc/reserve_site()
	var/list/definitions = list()
	for(var/i in 1 to 2)
		definitions += list(list("name" = "Test [i]", "baseturf" = /turf/closed/void))
	var/datum/map_zone/zone = generator.allocate_planet_stack("Stack test", 5, 5, definitions, generated = TRUE)
	zones += zone
	return zone

/datum/unit_test/planet_stack/proc/load_site(datum/map_zone/zone, incomplete = FALSE)
	var/path = "data/tmp/planet_unit_[world.port]_[zone.id].dmm"
	var/dmm = "\"a\" = (\n/turf/open/floor/plating,\n/area/planet/rocky)\n"
	dmm += "\"b\" = (\n/turf/closed/mineral/iron/ice,\n/area/planet/rocky)\n"
	dmm += "\"c\" = (\n/turf/open/openspace/planet_sky,\n/area/planet/sky)\n"
	dmm += "\"d\" = (\n/turf/closed/mineral/random/jungle,\n/area/planet/jungle)\n"
	for(var/z_index in 1 to 2)
		for(var/x_index in 1 to 3)
			if(incomplete && x_index == 2 && z_index == 2)
				continue
			var/north = x_index == 3 ? "b" : "a"
			var/middle = (x_index == 2 && z_index == 2) ? "c" : "a"
			var/south = x_index == 3 ? "d" : "a"
			dmm += "([x_index],1,[z_index]) = {\"\n[north]\n[middle]\n[south]\n\"}\n"
	rustg_file_write(dmm, path)
	return generator.load_planet_file("Test", path, zone, 3)

/// Inspect the actual turf, including overlays installed outside update_icon().
/datum/unit_test/planet_stack/proc/check_mineral_sprites(turf/closed/mineral/tile, atlas)
	// Inspect the result of loading before doing anything that could repair it.
	TEST_ASSERT(!(tile.smoothing_flags & SMOOTH_QUEUED), "Unfinished mineral on [COORD(tile)]")
	check_mineral_layers(tile, atlas)
	tile.smooth_icon() // Same shape, now served from the cache.
	check_mineral_layers(tile, atlas)

/datum/unit_test/planet_stack/proc/check_mineral_layers(turf/closed/mineral/tile, atlas)
	var/list/planes = list(MUTATE_PLANE(WALL_PLANE, tile), MUTATE_PLANE(ABOVE_GAME_PLANE, tile))
	var/lights = 0
	for(var/mutable_appearance/sprite as anything in tile.overlays)
		if(sprite.plane == MUTATE_PLANE(LIGHTING_PLANE, tile))
			lights++
			continue
		TEST_ASSERT_NOTEQUAL(sprite.icon, 'icons/turf/mining.dmi', "Default rock underneath [tile.type]")
		TEST_ASSERT_EQUAL(length(sprite.overlays), 4, "Expected four atlas quarters on [tile.type]")
		var/mutable_appearance/first = sprite.overlays[1]
		TEST_ASSERT(planes.Remove(first.plane), "Duplicate or misplaced mineral sprite on [tile.type]")
		for(var/mutable_appearance/quarter as anything in sprite.overlays)
			TEST_ASSERT_EQUAL(quarter.icon, atlas, "Unexpected rock atlas on [tile.type]")
			TEST_ASSERT_EQUAL(quarter.plane, first.plane, "Mixed planes in one mineral sprite")
	TEST_ASSERT(!length(planes), "Missing mineral sprite on [tile.type]")
	// Offset zero uses an area overlay. Deeper levels use one overlay per turf.
	TEST_ASSERT_EQUAL(lights, !!GET_TURF_PLANE_OFFSET(tile), "Wrong ambient light count on [tile.type]")

/datum/unit_test/planet_stack/Run()
	generator = new
	var/datum/map_zone/first = reserve_site()
	TEST_ASSERT_NOTNULL(first, "No first site")
	var/datum/level_allocation/claim = first.stack_allocation
	var/datum/virtual_level/top = first.virtual_levels[2]
	var/turf/origin = top.get_unreserved_bottom_left_turf()
	var/area/space_area = GLOB.areas_by_type[/area/space]
	var/turf/border = get_step(origin, WEST)
	TEST_ASSERT_EQUAL(origin.type, /turf/planet_placeholder, "New allocation contained a live tile")
	TEST_ASSERT(!(origin in space_area.get_turfs_by_zlevel(origin.z)), "Blank registered as playable space")
	TEST_ASSERT(!(origin.flags_1 & INITIALIZED_1), "Unused tile was initialized")
	TEST_ASSERT(!load_site(first, incomplete = TRUE), "Accepted a missing interior column")
	TEST_ASSERT_EQUAL(claim.planet_state, PLANET_STACK_RESERVED, "Malformed input started construction")
	TEST_ASSERT_EQUAL(origin.type, /turf/planet_placeholder, "Malformed input changed the site")
	var/obj/item/crowbar/obstruction = new(origin)
	var/accepted_obstruction = claim.prepare_planet(first.virtual_levels)
	qdel(obstruction)
	TEST_ASSERT(!accepted_obstruction, "Accepted an occupied site")
	TEST_ASSERT(load_site(first), "First site failed to load")
	TEST_ASSERT_EQUAL(claim.planet_state, PLANET_STACK_INITIALIZING, "Loading did not reach initialization")
	TEST_ASSERT_EQUAL(origin.virtual_z, top.id, "Lost virtual Z")
	TEST_ASSERT_EQUAL(origin.type, /turf/open/floor/plating, "Wrong terrain type")
	TEST_ASSERT(origin.flags_1 & INITIALIZED_1, "Missing turf initialization")
	TEST_ASSERT(origin.lighting_object, "Missing lighting overlay")
	TEST_ASSERT(origin.nav_pass & NAV_BAKED, "Missing navigation data")
	TEST_ASSERT(istype(border, /turf/closed/indestructible/edge), "Missing perimeter")
	var/turf/closed/indestructible/edge/south = get_step(origin, SOUTH)
	TEST_ASSERT(istype(south), "Missing south perimeter")
	TEST_ASSERT(!(south.smoothing_flags & USES_SMOOTHING), "Boundary queued as a wall")
	south.update_appearance()
	TEST_ASSERT_EQUAL(south.icon_state, "black", "Boundary lost its sprite")
	TEST_ASSERT(border in space_area.get_turfs_by_zlevel(origin.z), "Live perimeter missing from area index")
	var/area/first_area = origin.loc
	TEST_ASSERT(origin in first_area.get_turfs_by_zlevel(origin.z), "Live floor missing from area index")
	var/turf/sky = get_step(origin, NORTHEAST)
	TEST_ASSERT(GET_TURF_BELOW(sky) in sky.vis_contents, "Sky does not display terrain")
	var/turf/closed/mineral/rock = get_step(sky, NORTHEAST)
	for(var/turf/closed/mineral/tile as anything in list(rock, GET_TURF_BELOW(rock)))
		TEST_ASSERT(istype(tile), "Missing mineral")
		TEST_ASSERT(tile.debris_pending && !tile._listen_lookup?[COMSIG_ATOM_PROJECTILE_IMPACT], "Unused rock registered particle effects")
		tile.ensure_debris_element()
		var/datum/element/debris/effect = tile._listen_lookup?[COMSIG_ATOM_PROJECTILE_IMPACT]
		TEST_ASSERT(istype(effect), "Missing first-use debris effect")
		TEST_ASSERT_EQUAL(effect.debris, DEBRIS_SNOW, "Ice lost its material-specific particles")
		tile.ensure_debris_element()
		TEST_ASSERT_EQUAL(tile._listen_lookup?[COMSIG_ATOM_PROJECTILE_IMPACT], effect, "Duplicate debris listeners")
		check_mineral_sprites(tile, '_horizon/icons/turf/walls/rock/ice_rock.dmi')
		TEST_ASSERT_EQUAL(length(tile.shadow.overlays), 4, "Mineral lost a shadow corner")
		for(var/mutable_appearance/frame as anything in tile.shadow.overlays)
			TEST_ASSERT_EQUAL(frame.plane, MUTATE_PLANE(ATOMS_FOV_SHADOWS_PLANE, tile), "Shadow used another Z's plane")
	var/turf/closed/mineral/random/jungle/jungle = get_step(sky, SOUTHEAST)
	for(var/turf/closed/mineral/random/jungle/tile as anything in list(jungle, GET_TURF_BELOW(jungle)))
		TEST_ASSERT(istype(tile), "Missing jungle rock")
		check_mineral_sprites(tile, '_horizon/icons/turf/walls/rock/jungle_rock.dmi')
	TEST_ASSERT(get_step(origin, EAST) in origin.atmos_adjacent_turfs, "Upper layer has no air links")
	SSair.add_to_active(origin)
	TEST_ASSERT(!(origin in SSair.active_turfs), "Unfinished tile entered atmos")
	claim.set_planet_state(PLANET_STACK_ACTIVE)
	TEST_ASSERT(!GLOB.inactive_planet_levels[top.id], "Hold survived activation")
	TEST_ASSERT(!claim.prepare_planet(first.virtual_levels), "Allowed overwrite of active site")

	var/datum/map_zone/other = reserve_site()
	TEST_ASSERT_NOTNULL(other, "No second site")
	TEST_ASSERT_EQUAL(other.stack_allocation.root, claim.root, "Sites did not share a pool")
	TEST_ASSERT(load_site(other), "Neighbour did not load")
	other.stack_allocation.set_planet_state(PLANET_STACK_ACTIVE)
	var/datum/virtual_level/other_top = other.virtual_levels[2]
	var/turf/neighbor = other_top.get_unreserved_bottom_left_turf()
	TEST_ASSERT_NOTEQUAL(neighbor.loc, origin.loc, "Sites share an area")
	var/other_area = neighbor.loc
	var/old_id = top.id
	origin.rcd_memory = RCD_MEMORY_WALL
	origin.blueprint_data = list(image(origin.icon))
	qdel(first)
	var/deadline = world.time + 30 SECONDS
	UNTIL(!claim.node || world.time > deadline)
	TEST_ASSERT_NULL(claim.node, "Scrub failed to release the allocation")
	TEST_ASSERT(!GLOB.inactive_planet_levels[old_id], "Hold survived release")
	TEST_ASSERT_EQUAL(origin.type, /turf/planet_placeholder, "Scrub did not restore a placeholder")
	TEST_ASSERT_EQUAL(origin.virtual_z, origin.z, "Lost physical Z")
	TEST_ASSERT(!(origin.flags_1 & INITIALIZED_1), "Blank triggered initialization on release")
	TEST_ASSERT(!(origin in SSair.active_turfs), "Blank is active in atmos")
	TEST_ASSERT_NULL(origin.lighting_object, "Blank retained an overlay")
	TEST_ASSERT_NULL(origin.rcd_memory, "Blank retained construction history")
	TEST_ASSERT_NULL(origin.blueprint_data, "Blank retained blueprints")
	TEST_ASSERT(!length(origin.overlays), "Blank retained area lighting")
	TEST_ASSERT(!length(origin.atmos_adjacent_turfs), "Blank retained air links")
	TEST_ASSERT(!length(origin.contents), "Blank retained movable atoms")
	TEST_ASSERT(!length(sky.vis_contents) && !length(sky.contents), "Released sky still displays terrain")
	TEST_ASSERT(!(origin in space_area.get_turfs_by_zlevel(origin.z)), "Released floor registered as space")
	TEST_ASSERT(!(border in space_area.get_turfs_by_zlevel(origin.z)), "Released perimeter stayed indexed")
	TEST_ASSERT(get_step(neighbor, WEST) in space_area.get_turfs_by_zlevel(origin.z), "Lost neighbour's perimeter")

	var/datum/map_zone/reused = reserve_site()
	TEST_ASSERT_NOTNULL(reused, "No recycled site")
	var/datum/virtual_level/reused_top = reused.virtual_levels[2]
	TEST_ASSERT_EQUAL(reused_top.get_unreserved_bottom_left_turf(), origin, "Did not reclaim the released rectangle")
	TEST_ASSERT(load_site(reused), "Recycled site failed to load")
	reused.stack_allocation.set_planet_state(PLANET_STACK_ACTIVE)
	TEST_ASSERT_EQUAL(origin.virtual_z, reused_top.id, "Recycled tile kept old ID")
	TEST_ASSERT_EQUAL(neighbor.virtual_z, other_top.id, "Neighbour lost its virtual Z")
	TEST_ASSERT_EQUAL(neighbor.loc, other_area, "Neighbour lost its area")
	TEST_ASSERT_EQUAL(neighbor.type, /turf/open/floor/plating, "Neighbour changed type")

/// Model a HUD opened before the stack was allocated, independent of station depth.
/datum/unit_test/planet_stack/proc/prepare_pilot(mob/pilot)
	var/datum/hud/hud = new(pilot)
	pilot.hud_used = hud
	var/datum/plane_master_group/group = hud.get_plane_group(PLANE_GROUP_MAIN)
	group.hide_hud()
	QDEL_LIST_ASSOC_VAL(group.plane_masters)
	group.build_plane_masters(0, 0)
	group.set_perspective(pilot)
	var/atom/movable/screen/plane_master/original = hud.get_plane_master(ATOMS_FOV_SHADOWS_PLANE)
	group.on_plane_increase(SSmapping, 0, SSmapping.max_plane_offset)
	TEST_ASSERT_EQUAL(hud.get_plane_master(ATOMS_FOV_SHADOWS_PLANE), original, "Replaced the existing shadow plane")
	for(var/offset in 1 to SSmapping.max_plane_offset)
		TEST_ASSERT(pilot.screens["lighting_backdrop_lit_[group.key]#[offset]"], "Missing lighting before landing on offset [offset]")
		var/atom/movable/screen/plane_master/mask = hud.get_plane_master(GET_NEW_PLANE(ATOMS_FOV_SHADOWS_PLANE, offset))
		TEST_ASSERT(mask?.critical & PLANE_CRITICAL_DISPLAY, "Culling exposes raw shadows at offset [offset]")

/// The Delta's stern alternates titanium walls and exposed engine plating.
/datum/unit_test/planet_stack/hull_lighting/Run()
	generator = new
	var/datum/map_zone/zone = reserve_site()
	TEST_ASSERT(zone && load_site(zone), "Could not load the landing site")
	zone.stack_allocation.set_planet_state(PLANET_STACK_ACTIVE)
	var/datum/virtual_level/top = zone.virtual_levels[2]
	var/turf/berth = top.get_unreserved_bottom_left_turf()
	var/turf/adjacent = get_step(berth, EAST)
	var/turf/outside = get_step(GET_TURF_BELOW(berth), NORTH)
	var/turf/landing = get_step(outside, NORTH)
	var/turf/deck = get_step(landing, EAST)
	var/area/surface = landing.loc
	// Shelter the berth. At the destination only the south edge faces the surface.
	for(var/turf/side as anything in list(get_step(berth, NORTH), get_step(adjacent, NORTH), get_step(adjacent, EAST)))
		side.ChangeTurf(/turf/closed/wall)

	var/obj/docking_port/stationary/home = new(berth)
	var/obj/docking_port/stationary/destination = new(landing)
	var/area/shuttle/cabin = new(null, TRUE)
	var/obj/docking_port/mobile/ship = new(berth, list(cabin))
	ship.width = 2
	ship.height = 1
	ship.register()
	for(var/turf/tile as anything in list(berth, adjacent))
		ship.underlying_areas_by_turf[tile] = tile.loc
		tile.change_area(tile.loc, cabin)
		var/list/layers = list()
		layers += tile.baseturfs
		layers += tile.type
		layers += /turf/baseturf_skipover/shuttle
		tile.ChangeTurf(tile == berth ? /turf/closed/wall/mineral/titanium : /turf/open/floor/plating, layers)

	var/mob/living/carbon/human/consistent/pilot = allocate(__IMPLIED_TYPE__, adjacent)
	prepare_pilot(pilot)
	var/datum/plane_master_group/group = pilot.hud_used.get_plane_group(PLANE_GROUP_MAIN)
	var/landed = ship.initiate_docking(destination, force = TRUE)
	var/landed_on_deck = get_turf(pilot) == deck && group.active_offset == GET_TURF_PLANE_OFFSET(deck)
	var/atom/movable/screen/plane_master/hub = pilot.hud_used.get_plane_master(MUTATE_PLANE(RENDER_PLANE_MASKED_WORLD, deck))
	var/mask_applied = !!hub?.get_filter("wall_fov_mask")
	check_lighting(landing, deck, outside)
	var/departed = ship.initiate_docking(home, force = TRUE)
	SSlighting.update_turfs_now(list(landing, deck, outside, get_step(outside, EAST), berth, adjacent))
	for(var/turf/tile as anything in ship.underlying_areas_by_turf)
		tile.change_area(cabin, ship.underlying_areas_by_turf[tile])
	qdel(ship, force = TRUE)
	qdel(home, force = TRUE)
	qdel(destination, force = TRUE)
	qdel(cabin)
	TEST_ASSERT_EQUAL(landed, DOCKING_SUCCESS, "Failed to land")
	TEST_ASSERT_EQUAL(departed, DOCKING_SUCCESS, "Failed to take off")
	TEST_ASSERT(landed_on_deck && mask_applied, "Pilot lost the deck or its wall mask on landing")
	TEST_ASSERT(get_turf(pilot) == adjacent && group.active_offset == GET_TURF_PLANE_OFFSET(adjacent), "Pilot HUD did not follow takeoff")
	TEST_ASSERT_EQUAL(landing.loc, surface, "Lost the surface area on departure")
	TEST_ASSERT_EQUAL(berth.type, /turf/closed/wall/mineral/titanium, "Hull failed to return")
	TEST_ASSERT_EQUAL(berth.get_static_lumcount(), 0, "Sheltered hull retained surface light")
	TEST_ASSERT_EQUAL(landing.get_static_lumcount(), 0, "Landing site retained edge light")

	// A wall built on the surface itself must retain the area's own overlay.
	var/turf/closed/wall/hull = landing.ChangeTurf(/turf/closed/wall/mineral/titanium)
	var/mutable_appearance/ambient = surface.lighting_effects[GET_TURF_PLANE_OFFSET(landing) + 1]
	TEST_ASSERT(ambient.appearance in landing.overlays, "Missing planet lighting before smoothing")
	hull.smooth_icon()
	var/list/first_shape = hull.get_wall_sprites()
	var/overlay_count = length(hull.overlays)
	hull.smooth_icon()
	TEST_ASSERT_EQUAL(hull.get_wall_sprites(), first_shape, "Identical wall shape missed the cache")
	deck.ChangeTurf(hull.type)
	hull.smooth_icon()
	TEST_ASSERT(!(first_shape[1] in hull.overlays), "Wall retained the previous shape after joining a neighbour")
	TEST_ASSERT_EQUAL(length(hull.overlays), overlay_count, "Wall gained an extra overlay on a shape change")
	TEST_ASSERT(ambient.appearance in landing.overlays, "Wall smoothing removed the area's lighting")

/datum/unit_test/planet_stack/hull_lighting/proc/check_lighting(turf/landing, turf/deck, turf/outside)
	var/list/tiles = list(landing, deck, outside, get_step(outside, EAST))
	SSlighting.update_turfs_now(tiles)
	landing.smooth_icon()
	landing.smooth_icon()
	TEST_ASSERT(istype(landing, /turf/closed/wall/mineral/titanium), "Missing hull")
	TEST_ASSERT_EQUAL(deck.loc, landing.loc, "Engine plating did not move with the hull")
	for(var/turf/tile as anything in list(landing, deck))
		var/atom/movable/lighting_object/light = tile.lighting_object
		TEST_ASSERT_EQUAL(light.plane, MUTATE_PLANE(LIGHTING_PLANE, tile), "Light on wrong plane")
		// SSlighting's color matrix stores SW, SE, NW and NE in successive rows.
		TEST_ASSERT(islist(light.color) && light.color[1] > light.color[9], "Expected south-to-north light gradient on [tile.type]")
		for(var/mutable_appearance/frame as anything in tile.overlays)
			TEST_ASSERT_NOTEQUAL(frame.plane, light.plane, "A full-tile overlay masks the corner lighting")

	var/list/before = landing.lighting_object.color
	deck.set_light(l_range = 3, l_power = 1, l_color = COLOR_RED)
	SSlighting.update_turfs_now(tiles)
	var/list/lit = landing.lighting_object.color
	deck.set_light(l_range = 0)
	SSlighting.update_turfs_now(tiles)
	TEST_ASSERT(lit[13] > before[13] && lit[13] > lit[14], "Red deck light did not reach the wall's NE corner")
	TEST_ASSERT_EQUAL(landing.lighting_object.color[13], before[13], "Ship light persisted after switch-off")
