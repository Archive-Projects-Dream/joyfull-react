/// Landing view and hull projection adapted from the sequence in Voidcrew #588.
/// The aerial view is assembled once per approach from the already loaded map.
/datum/orbital_landing_scene
	var/datum/orbital_object/shuttle/orbital_shuttle
	var/obj/docking_port/mobile/ship
	var/datum/virtual_level/surface
	var/datum/virtual_level/transit
	var/landing_x
	var/landing_y
	var/landing_dir
	var/obj/effect/abstract/orbital_landing_picture/hull
	var/obj/effect/abstract/orbital_landing_picture/shadow
	var/turf/transit_pivot
	var/list/atom/movable/screen/orbital_cabin_picture/picture = list()
	var/atom/movable/screen/orbital_cabin_picture/cabin_shadow
	var/cabin_rotation
	var/fading_out = FALSE

/datum/orbital_landing_scene/New(datum/orbital_object/shuttle/flight, obj/docking_port/stationary/berth)
	orbital_shuttle = flight
	ship = flight.shuttle_port
	surface = berth.get_virtual_level()
	transit = ship.assigned_transit?.get_virtual_level()
	landing_x = berth.x
	landing_y = berth.y
	landing_dir = berth.dir
	if(surface)
		RegisterSignal(surface, COMSIG_QDELETING, PROC_REF(level_removed))
	if(transit)
		RegisterSignal(transit, COMSIG_QDELETING, PROC_REF(level_removed))

/datum/orbital_landing_scene/Destroy()
	if(orbital_shuttle?.landing_scene == src)
		orbital_shuttle.landing_scene = null
	orbital_shuttle = null
	if(transit?.orbital_landing_scene == src)
		transit.orbital_landing_scene = null
		SEND_SIGNAL(transit, COMSIG_VIRTUAL_LEVEL_ORBITAL_VIEW_CHANGED)
	QDEL_LIST(picture)
	cabin_shadow = null
	transit_pivot = null
	QDEL_NULL(hull)
	QDEL_NULL(shadow)
	if(surface)
		UnregisterSignal(surface, COMSIG_QDELETING)
	if(transit)
		UnregisterSignal(transit, COMSIG_QDELETING)
	surface = null
	transit = null
	ship = null
	return ..()

/datum/orbital_landing_scene/proc/level_removed()
	SIGNAL_HANDLER
	qdel(src)

/// Visual failures should never get in the way of the physical arrival or departure.
/datum/orbital_object/shuttle/proc/prepare_orbital_landing_scene(obj/docking_port/stationary/berth, taking_off = FALSE)
	QDEL_NULL(landing_scene)
	var/datum/orbital_landing_scene/scene = new(src, berth)
	landing_scene = scene
	try
		scene.capture_hull(taking_off)
		scene.build_cabin_view(taking_off)
		if(!QDELETED(scene) && taking_off)
			scene.show_cabin_view()
	catch(var/exception/error)
		log_world("ORBITAL: Landing projection failed for [name]: [error]")
		qdel(scene)
		return null
	return QDELETED(scene) ? null : scene

/datum/orbital_landing_scene/proc/play(taking_off)
	if(QDELETED(src))
		return
	try
		if(!taking_off)
			show_cabin_view()
		if(length(picture))
			animate_ground(taking_off)
		animate_hull(taking_off)
		if(taking_off)
			QDEL_IN(src, ORBITAL_ASCENT_TIME)
	catch(var/exception/error)
		log_world("ORBITAL: Landing projection failed: [error]")
		qdel(src)

/datum/orbital_landing_scene/proc/fade_away()
	if(fading_out)
		return
	if(transit?.orbital_landing_scene != src)
		qdel(src)
		return
	fading_out = TRUE
	for(var/atom/movable/screen/orbital_cabin_picture/sheet as anything in picture)
		animate(sheet, alpha = 0, time = ORBITAL_PREVIEW_FADE, flags = ANIMATION_PARALLEL)
	if(!QDELETED(hull))
		animate(hull, alpha = 0, time = ORBITAL_PREVIEW_FADE, flags = ANIMATION_PARALLEL)
	if(!QDELETED(shadow))
		animate(shadow, alpha = 0, time = ORBITAL_PREVIEW_FADE, flags = ANIMATION_PARALLEL)
	QDEL_IN(src, ORBITAL_PREVIEW_FADE)

/// Mirrors the shuttle move's port/heading transform at the intended physical berth.
/datum/orbital_landing_scene/proc/capture_hull(taking_off)
	if(!surface)
		return
	var/list/sources = ship.return_ordered_turfs(ship.x, ship.y, ship.z, ship.dir)
	var/list/targets = ship.return_ordered_turfs(landing_x, landing_y, surface.z_value, landing_dir)
	var/turf/pivot = get_orbital_landing_centre(ship, landing_x, landing_y, surface.z_value, landing_dir)
	if(!pivot || pivot.get_virtual_level() != surface || length(sources) != length(targets))
		return
	var/list/roof = list()
	var/list/silhouette = list()
	for(var/i in 1 to length(sources))
		var/turf/source = sources[i]
		var/turf/dest = targets[i]
		if(!is_orbital_hull_tile(ship, source) || !dest || dest.get_virtual_level() != surface)
			continue
		// Landed ships can have actual ceiling plating on the sky level. Keep exposed openings.
		var/turf/ceiling = taking_off ? get_step_multiz(source, UP) : null
		if(isopenspaceturf(ceiling))
			continue
		var/offset_x = (dest.x - pivot.x) * ICON_SIZE_X
		var/offset_y = (dest.y - pivot.y) * ICON_SIZE_Y
		var/edge = FALSE
		for(var/direction in GLOB.cardinals)
			if(!is_orbital_hull_tile(ship, get_step(source, direction)))
				edge = TRUE
				break
		var/turf/open/floor/engine/hull/panel_type = edge ? /turf/open/floor/engine/hull/reinforced : /turf/open/floor/engine/hull
		var/mutable_appearance/panel = mutable_appearance(initial(panel_type.icon), initial(panel_type.icon_state), plane = FLOAT_PLANE)
		panel.color = edge ? "#a6b0c2" : "#d4dce5"
		panel.pixel_w = offset_x
		panel.pixel_z = offset_y
		roof += panel
		var/mutable_appearance/black_tile = mutable_appearance('icons/effects/alphacolors.dmi', "white", plane = FLOAT_PLANE)
		black_tile.color = "#101221"
		black_tile.pixel_w = offset_x
		black_tile.pixel_z = offset_y
		silhouette += black_tile
	if(!length(silhouette))
		return

	shadow = new(pivot)
	SET_PLANE(shadow, ABOVE_LIGHTING_PLANE, pivot)
	shadow.layer = 1
	shadow.overlays = silhouette
	shadow.add_filter("soft edge", 1, gauss_blur_filter(size = 6))
	hull = new(pivot)
	SET_PLANE(hull, ABOVE_LIGHTING_PLANE, pivot)
	hull.layer = 2
	hull.overlays = roof
	var/list/bounds = ship.return_coords(landing_x, landing_y, landing_dir)
	var/extent = max(abs(bounds[3] - bounds[1]), abs(bounds[4] - bounds[2]))
	hull.cover_tiles(min(extent, 46) + 8)
	shadow.cover_tiles(min(extent, 46) + 8)

/datum/orbital_landing_scene/proc/animate_hull(taking_off)
	if(!hull || !shadow)
		return
	var/matrix/high = matrix().Scale(1.37).Translate(-34, 75)
	var/matrix/low = matrix()
	if(taking_off)
		hull.alpha = 255
		hull.transform = low
		animate(hull, transform = matrix().Scale(1.08).Translate(-9, 15), time = 0.7 SECONDS, easing = QUAD_EASING | EASE_IN)
		animate(alpha = 0, transform = high, time = 2.9 SECONDS, easing = QUAD_EASING | EASE_IN)
		shadow.alpha = 135
		animate(shadow, alpha = 0, transform = matrix().Scale(1.25).Translate(22, -25), time = 2.9 SECONDS, easing = SINE_EASING)
		return
	hull.transform = high
	animate(hull, alpha = 225, transform = matrix().Scale(1.12).Translate(-10, 26), time = ORBITAL_DESCENT_TIME - 1.8 SECONDS, easing = SINE_EASING)
	animate(alpha = 255, transform = low, time = 1.8 SECONDS, easing = QUAD_EASING | EASE_OUT)
	shadow.transform = matrix().Scale(1.35).Translate(48, -54)
	animate(shadow, alpha = 66, time = 1 SECONDS)
	animate(alpha = 128, transform = matrix().Scale(1.15).Translate(10, -12), time = ORBITAL_DESCENT_TIME - 2 SECONDS, easing = SINE_EASING)
	animate(alpha = 100, transform = low, time = 1 SECONDS, easing = QUAD_EASING | EASE_OUT)

/// On departure the first frame is ready at the transit port before the crew moves.
/datum/orbital_landing_scene/proc/build_cabin_view(taking_off)
	if(!transit || !surface)
		return
	var/obj/docking_port/stationary/transit/dock = ship.assigned_transit
	var/turf/ground = get_orbital_landing_centre(ship, landing_x, landing_y, surface.z_value, landing_dir)
	var/turf/anchor = get_orbital_landing_centre(ship, dock.x, dock.y, dock.z, dock.dir)
	if(!ground || !anchor || ground.get_virtual_level() != surface || anchor.get_virtual_level() != transit)
		return
	transit_pivot = anchor
	cabin_rotation = dir2angle(dock.dir) - dir2angle(landing_dir)
	// Keep the shoreline, trees and buildings on the same grid all the way to touchdown.
	// Cloud banks hide the limits of the snapshot, including sites near a map edge.
	var/radius = clamp(round(max(ship.width, ship.height) / 2) + 16, 20, 26)
	var/turf/first = surface.get_unreserved_bottom_left_turf()
	var/turf/last = surface.get_unreserved_top_right_turf()
	var/left = max(-radius, first.x - ground.x)
	var/right = min(radius, last.x - ground.x)
	var/bottom = max(-radius, first.y - ground.y)
	var/top = min(radius, last.y - ground.y)
	var/list/layers = list()
	for(var/x_offset in left to right)
		for(var/y_offset in bottom to top)
			var/turf/tile = locate(ground.x + x_offset, ground.y + y_offset, ground.z)
			if(!tile || tile.get_virtual_level() != surface)
				continue
			var/under_shuttle = taking_off && ship.shuttle_areas[tile.loc] && isshuttleturf(tile)
			add_orbital_landing_tile(layers, tile, x_offset * ICON_SIZE_X, y_offset * ICON_SIZE_Y, under_shuttle)
		CHECK_TICK
		if(QDELETED(src) || QDELETED(ship) || QDELETED(surface) || QDELETED(transit))
			return

	var/atom/movable/screen/orbital_cabin_picture/terrain = new_cabin_picture(12)
	terrain.overlays = flatten_orbital_landing_layers(layers)
	if(taking_off)
		terrain.alpha = 255
		terrain.transform = matrix().Turn(cabin_rotation)

	var/atom/movable/screen/orbital_cabin_picture/veil = new_cabin_picture(13)
	veil.appearance_flags = KEEP_TOGETHER
	veil.color = orbital_landing_cloud_color(orbital_shuttle.landing_site?.planet || orbital_shuttle.docked_at)
	var/list/billows = list()
	for(var/x_pos = left, x_pos <= right + 2, x_pos += 4)
		add_cloud_bank(billows, x_pos, bottom)
		add_cloud_bank(billows, x_pos, top)
	for(var/y_pos = bottom, y_pos <= top + 2, y_pos += 4)
		add_cloud_bank(billows, left, y_pos)
		add_cloud_bank(billows, right, y_pos)
	veil.overlays = billows

	if(shadow)
		cabin_shadow = new_cabin_picture(14)
		cabin_shadow.overlays = shadow.overlays
		cabin_shadow.add_filter("soft edge", 1, gauss_blur_filter(size = 6))

/// The puff artwork is centred on a 480px canvas. Vary the silhouettes without rerolling on launch.
/datum/orbital_landing_scene/proc/add_cloud_bank(list/billows, x_pos, y_pos)
	var/mutable_appearance/puff = mutable_appearance('_horizon/icons/effect/orbital_landing/landing_view.dmi', "puff", plane = FLOAT_PLANE)
	puff.pixel_w = x_pos * ICON_SIZE_X - 224
	puff.pixel_z = y_pos * ICON_SIZE_Y - 224
	puff.transform = matrix().Scale(1.2 + (length(billows) % 3) * 0.12).Turn(length(billows) * 67)
	billows += puff

/datum/orbital_landing_scene/proc/show_cabin_view()
	if(!length(picture) || QDELETED(transit) || QDELETED(ship))
		return
	transit.orbital_landing_scene = src
	SEND_SIGNAL(transit, COMSIG_VIRTUAL_LEVEL_ORBITAL_VIEW_CHANGED)

/datum/orbital_landing_scene/proc/new_cabin_picture(picture_layer)
	var/atom/movable/screen/orbital_cabin_picture/sheet = new()
	// World images normally sit below every screen object, including the opaque sky.
	sheet.layer = EFFECTS_LAYER + picture_layer
	picture += sheet
	return sheet

/datum/orbital_landing_scene/proc/animate_ground(taking_off)
	var/atom/movable/screen/orbital_cabin_picture/terrain = picture[1]
	var/atom/movable/screen/orbital_cabin_picture/veil = picture[2]
	var/matrix/full = matrix().Turn(cabin_rotation)
	if(taking_off)
		var/matrix/lifting = matrix(full).Scale(0.85)
		var/matrix/climbing = matrix(full).Scale(0.36)
		veil.transform = full
		for(var/atom/movable/screen/orbital_cabin_picture/sheet as anything in list(terrain, veil))
			animate(sheet, alpha = 255, transform = lifting, time = 1 SECONDS, easing = QUAD_EASING | EASE_IN)
			animate(transform = climbing, time = ORBITAL_ASCENT_GROUND_END - 1.4 SECONDS, easing = SINE_EASING)
			animate(alpha = 0, time = 0.4 SECONDS)
		if(cabin_shadow)
			cabin_shadow.transform = full
			animate(cabin_shadow, alpha = 130, transform = matrix(full).Scale(1.08).Translate(12, -14), time = 0.3 SECONDS)
			animate(alpha = 110, transform = matrix(lifting).Translate(40, -44), time = 0.7 SECONDS)
			animate(alpha = 0, transform = matrix(climbing).Translate(60, -68), time = 1.7 SECONDS)
		return

	var/matrix/distant = matrix(full).Scale(0.42)
	var/preview_start = ORBITAL_DESCENT_PREVIEW_START
	var/grow_time = ORBITAL_DESCENT_TIME - preview_start - ORBITAL_DESCENT_GROUND_LEAD
	for(var/atom/movable/screen/orbital_cabin_picture/sheet as anything in list(terrain, veil))
		sheet.transform = distant
		animate(sheet, alpha = 0, time = preview_start)
		animate(alpha = 255, time = 0.3 SECONDS)
		if(sheet == veil)
			animate(alpha = 255, time = 1.7 SECONDS)
			animate(alpha = 0, time = 1.7 SECONDS, easing = SINE_EASING)
		animate(sheet, transform = distant, time = preview_start, flags = ANIMATION_PARALLEL)
		animate(transform = full, time = grow_time, easing = QUAD_EASING | EASE_OUT)
	if(cabin_shadow)
		cabin_shadow.transform = matrix(distant).Translate(96, -108)
		animate(cabin_shadow, alpha = 0, time = preview_start)
		animate(alpha = 100, transform = matrix(full).Scale(0.95).Translate(72, -80), time = 3 SECONDS - preview_start)
		animate(alpha = 138, transform = matrix(full).Scale(1.13).Translate(14, -16), time = ORBITAL_DESCENT_TIME - 4 SECONDS, easing = SINE_EASING)
		animate(alpha = 0, transform = full, time = 0.9 SECONDS, easing = QUAD_EASING | EASE_IN)

/obj/effect/abstract/orbital_landing_picture
	name = "orbital landing projection"
	invisibility = INVISIBILITY_NONE
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	appearance_flags = KEEP_TOGETHER | PIXEL_SCALE
	alpha = 0

/obj/effect/abstract/orbital_landing_picture/proc/cover_tiles(radius)
	bound_x = -radius * ICON_SIZE_X
	bound_y = -radius * ICON_SIZE_Y
	bound_width = (radius * 2 + 1) * ICON_SIZE_X
	bound_height = (radius * 2 + 1) * ICON_SIZE_Y

/// Temporary images are world-anchored but never move with the physical hull.
/obj/effect/abstract/orbital_landing_picture/onShuttleMove(turf/newT, turf/oldT, list/movement_force, move_dir, obj/docking_port/stationary/old_dock, obj/docking_port/mobile/moving_dock)
	return

/proc/get_orbital_landing_centre(obj/docking_port/mobile/ship, x, y, z, direction)
	var/list/coords = ship.return_coords(x, y, direction)
	return locate(round((coords[1] + coords[3]) / 2), round((coords[2] + coords[4]) / 2), z)

/proc/is_orbital_hull_tile(obj/docking_port/mobile/ship, turf/tile)
	return tile && ship.shuttle_areas[tile.loc] && isshuttleturf(tile) && !isspaceturf(tile) && !isopenspaceturf(tile)

/// Read the surface the shuttle move will uncover, without changing the live turf.
/proc/add_ground_under_shuttle(list/layers, turf/tile, offset_x, offset_y)
	var/depth = tile.depth_to_find_baseturf(/turf/baseturf_skipover/shuttle)
	var/turf/ground_type = tile.baseturf_at_depth(depth + 1)
	while(ispath(ground_type, /turf/baseturf_skipover))
		ground_type = tile.baseturf_at_depth(++depth + 1)
	if(!ispath(ground_type, /turf/open))
		return
	var/mutable_appearance/ground = mutable_appearance(initial(ground_type.icon), initial(ground_type.icon_state), plane = FLOAT_PLANE)
	ground.pixel_w = offset_x
	ground.pixel_z = offset_y
	var/static/ground_key = "[FLOOR_PLANE]"
	LAZYINITLIST(layers[ground_key])
	layers[ground_key] += ground

/// Copy the scene's tile and static scenery.
/proc/add_orbital_landing_tile(list/layers, turf/tile, offset_x, offset_y, under_shuttle)
	if(under_shuttle)
		add_ground_under_shuttle(layers, tile, offset_x, offset_y)
		return
	var/tile_plane = clamp(PLANE_TO_TRUE(tile.plane), FLOOR_PLANE, ABOVE_GAME_PLANE)
	add_orbital_landing_part(layers, tile, tile_plane, offset_x, offset_y)
	for(var/obj/thing in tile)
		if(!thing.anchored || !thing.icon || thing.invisibility > SEE_INVISIBLE_LIVING || !thing.alpha || istype(thing, /obj/effect) || istype(thing, /obj/docking_port))
			continue
		var/true_plane = PLANE_TO_TRUE(thing.plane)
		if(true_plane >= FLOOR_PLANE && true_plane <= ABOVE_GAME_PLANE)
			add_orbital_landing_part(layers, thing, true_plane, offset_x, offset_y)
	var/atom/movable/lighting_object/light = tile.lighting_object
	var/area/tile_area = tile.loc
	if(light && tile_area.static_lighting && !tile_area.base_lighting_alpha)
		var/mutable_appearance/tone = new(light)
		tone.plane = FLOAT_PLANE
		tone.invisibility = INVISIBILITY_NONE
		tone.appearance_flags &= ~(RESET_ALPHA | RESET_TRANSFORM | RESET_COLOR)
		tone.blend_mode = BLEND_MULTIPLY
		tone.pixel_w += offset_x
		tone.pixel_z += offset_y
		var/key = "[ABOVE_GAME_PLANE + 1]"
		LAZYINITLIST(layers[key])
		layers[key] += tone

/proc/add_orbital_landing_part(list/layers, atom/source, source_plane, offset_x, offset_y)
	var/mutable_appearance/look = new(source)
	look.plane = FLOAT_PLANE
	look.pixel_w += offset_x
	look.pixel_z += offset_y
	look.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	look.render_source = null
	look.render_target = null
	look.maptext = null
	look.underlays = null
	if(length(look.overlays))
		var/list/kept = list()
		for(var/mutable_appearance/part as anything in look.overlays)
			if((part.plane == FLOAT_PLANE || (PLANE_TO_TRUE(part.plane) >= FLOOR_PLANE && PLANE_TO_TRUE(part.plane) <= ABOVE_GAME_PLANE)) && !(part.appearance_flags & KEEP_APART))
				kept += part
		look.overlays = kept
	var/key = "[source_plane]"
	LAZYINITLIST(layers[key])
	layers[key] += look

/proc/flatten_orbital_landing_layers(list/layers)
	. = list()
	for(var/plane in FLOOR_PLANE to ABOVE_GAME_PLANE + 1)
		var/list/parts = layers["[plane]"]
		if(!length(parts))
			continue
		var/mutable_appearance/group = new()
		group.plane = FLOAT_PLANE
		group.layer = plane - FLOOR_PLANE + 1
		group.appearance_flags = KEEP_TOGETHER | PIXEL_SCALE
		group.overlays = parts
		. += group

/// Terrain, cloud banks and shadow share the hull pivot and the space plane behind it.
/atom/movable/screen/orbital_cabin_picture
	icon = null
	plane = PLANE_SPACE_PARALLAX
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	appearance_flags = KEEP_TOGETHER | PIXEL_SCALE
	blend_mode = BLEND_OVERLAY
	alpha = 0

/// Like Voidcrew's landing view, anchor the ground on a visible turf under each viewer's eye.
/// Only the sky belongs on client.screen. The terrain must stay aligned with the hull as the viewer moves.
/atom/movable/screen/parallax_home/proc/set_orbital_landing_picture(datum/orbital_landing_scene/scene)
	if(submap)
		return
	var/turf/eye_turf = get_turf(perspective)
	if(QDELETED(owner) || !scene?.transit_pivot || !eye_turf || scene.transit != eye_turf.get_virtual_level())
		if(orbital_cabin_terrain)
			if(owner)
				owner.images -= orbital_cabin_terrain
			orbital_cabin_terrain.vis_contents.Cut()
			orbital_cabin_terrain = null
		orbital_landing_picture = null
		return
	if(!orbital_cabin_terrain)
		orbital_cabin_terrain = image(loc = eye_turf)
		orbital_cabin_terrain.plane = PLANE_SPACE_PARALLAX
		orbital_cabin_terrain.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
		owner.images += orbital_cabin_terrain
	else if(orbital_cabin_terrain.loc != eye_turf)
		orbital_cabin_terrain.loc = eye_turf
	if(orbital_landing_picture != scene)
		orbital_landing_picture = scene
		orbital_cabin_terrain.vis_contents = scene.picture.Copy()
	orbital_cabin_terrain.pixel_w = (scene.transit_pivot.x - eye_turf.x) * ICON_SIZE_X
	orbital_cabin_terrain.pixel_z = (scene.transit_pivot.y - eye_turf.y) * ICON_SIZE_Y

/atom/movable/screen/parallax_home/proc/update_orbital_cabin_sky(datum/virtual_level/level)
	if(submap || QDELETED(owner) || !level?.orbital_view_aboard || QDELETED(level.orbital_view_planet))
		if(orbital_cabin_sky && owner)
			owner.screen -= orbital_cabin_sky
		QDEL_NULL(orbital_cabin_sky)
		return
	if(!orbital_cabin_sky)
		orbital_cabin_sky = new()
		owner.screen |= orbital_cabin_sky
	orbital_cabin_sky.show_phase(level)
