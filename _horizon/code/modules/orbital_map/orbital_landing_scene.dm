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
	var/obj/effect/abstract/orbital_landing_picture/transit_anchor
	var/list/image/picture = list()
	var/list/area/masked_areas = list()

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
	for(var/area/masked as anything in masked_areas)
		if(!QDELETED(masked))
			masked.cut_overlay(orbital_landing_mask())
	masked_areas.Cut()
	picture.Cut()
	QDEL_NULL(transit_anchor)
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
/datum/orbital_object/shuttle/proc/prepare_orbital_landing_scene(obj/docking_port/stationary/berth)
	QDEL_NULL(landing_scene)
	var/datum/orbital_landing_scene/scene = new(src, berth)
	landing_scene = scene
	try
		scene.capture_hull()
	catch(var/exception/error)
		log_world("ORBITAL: Hull projection failed for [name]: [error]")
		qdel(scene)
		return null
	return scene

/datum/orbital_landing_scene/proc/play(taking_off)
	try
		if(taking_off)
			animate_hull(TRUE)
		show_cabin_view(taking_off)
		if(QDELETED(src))
			return
		if(taking_off)
			QDEL_IN(src, ORBITAL_ASCENT_TIME)
		else
			animate_hull(FALSE)
	catch(var/exception/error)
		log_world("ORBITAL: Landing projection failed: [error]")
		qdel(src)

/// Mirrors the shuttle move's port/heading transform at the intended physical berth.
/datum/orbital_landing_scene/proc/capture_hull()
	if(!surface)
		return
	var/list/sources = ship.return_ordered_turfs(ship.x, ship.y, ship.z, ship.dir)
	var/list/targets = ship.return_ordered_turfs(landing_x, landing_y, surface.z_value, landing_dir)
	var/turf/pivot = get_orbital_landing_centre(ship, landing_x, landing_y, surface.z_value, landing_dir)
	if(!pivot || pivot.get_virtual_level() != surface || length(sources) != length(targets))
		return
	var/rotation = dir2angle(landing_dir) - dir2angle(ship.dir)
	var/list/layers = list()
	var/list/silhouette = list()
	for(var/i in 1 to length(sources))
		var/turf/source = sources[i]
		var/turf/dest = targets[i]
		if(!source || !dest || !ship.shuttle_areas[source.loc] || isspaceturf(source) || dest.get_virtual_level() != surface)
			continue
		var/offset_x = (dest.x - pivot.x) * ICON_SIZE_X
		var/offset_y = (dest.y - pivot.y) * ICON_SIZE_Y
		add_orbital_landing_tile(layers, source, offset_x, offset_y, rotation)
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
	shadow.add_filter("soft edge", 1, gauss_blur_filter(size = 2))
	hull = new(pivot)
	SET_PLANE(hull, ABOVE_LIGHTING_PLANE, pivot)
	hull.layer = 2
	hull.overlays = flatten_orbital_landing_layers(layers)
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
	shadow.transform = matrix().Scale(0.7).Translate(30, -34)
	animate(shadow, alpha = 148, transform = low, time = ORBITAL_DESCENT_TIME, easing = SINE_EASING)

/// World-anchored pictures keep their position when the crew walks around the deck.
/datum/orbital_landing_scene/proc/show_cabin_view(taking_off)
	if(!transit || !surface || ship.get_virtual_level() != transit)
		return
	var/turf/ground = get_orbital_landing_centre(ship, landing_x, landing_y, surface.z_value, landing_dir)
	var/turf/anchor = get_orbital_landing_centre(ship, ship.x, ship.y, ship.z, ship.dir)
	if(!ground || !anchor || ground.get_virtual_level() != surface || anchor.get_virtual_level() != transit)
		return
	transit_anchor = new(anchor)
	transit_anchor.bound_x = (transit.low_x - anchor.x) * ICON_SIZE_X
	transit_anchor.bound_y = (transit.low_y - anchor.y) * ICON_SIZE_Y
	transit_anchor.bound_width = (transit.high_x - transit.low_x + 1) * ICON_SIZE_X
	transit_anchor.bound_height = (transit.high_y - transit.low_y + 1) * ICON_SIZE_Y
	var/rotation = dir2angle(ship.dir) - dir2angle(landing_dir)
	var/list/far_layers = list()
	var/list/near_layers = list()
	var/radius = clamp(round(max(ship.width, ship.height) / 2) + 10, 17, 24)
	for(var/x_offset in -radius to radius)
		for(var/y_offset in -radius to radius)
			var/turf/tile = locate(ground.x + x_offset, ground.y + y_offset, ground.z)
			if(!tile || tile.get_virtual_level() != surface)
				continue
			var/offset_x = x_offset * ICON_SIZE_X
			var/offset_y = y_offset * ICON_SIZE_Y
			add_orbital_landing_tile(near_layers, tile, offset_x, offset_y)
			if(!(x_offset % 2) && !(y_offset % 2))
				add_orbital_landing_tile(far_layers, tile, offset_x, offset_y, overview = TRUE)

		CHECK_TICK
		if(QDELETED(src) || QDELETED(ship) || QDELETED(surface) || QDELETED(transit))
			return

	var/image/far = new_cabin_picture(1)
	far.overlays = flatten_orbital_landing_layers(far_layers)
	var/image/near = new_cabin_picture(2)
	near.overlays = flatten_orbital_landing_layers(near_layers)
	var/image/haze = new_cabin_picture(3)
	haze.icon = '_horizon/icons/effect/orbital_landing/landing_view.dmi'
	haze.icon_state = "wisps"
	haze.color = "#dfebf7"
	haze.pixel_w = -224
	haze.pixel_z = -224
	haze.transform = matrix().Scale(2.8)

	if(ship.assigned_transit?.assigned_area)
		masked_areas |= ship.assigned_transit.assigned_area
	for(var/area/deck as anything in ship.shuttle_areas)
		masked_areas |= deck
	for(var/area/masked as anything in masked_areas)
		masked.add_overlay(orbital_landing_mask())
	transit.orbital_landing_scene = src
	SEND_SIGNAL(transit, COMSIG_VIRTUAL_LEVEL_ORBITAL_VIEW_CHANGED)
	animate_ground(far, near, haze, rotation, taking_off)

/datum/orbital_landing_scene/proc/new_cabin_picture(picture_layer)
	var/image/sheet = image(loc = transit_anchor)
	sheet.layer = picture_layer
	sheet.plane = ORBITAL_CINEMATIC_PLANE
	sheet.appearance_flags = KEEP_TOGETHER | PIXEL_SCALE
	sheet.alpha = 0
	sheet.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	picture += sheet
	return sheet

/datum/orbital_landing_scene/proc/animate_ground(image/far, image/near, image/haze, rotation, taking_off)
	var/matrix/full = matrix().Turn(rotation)
	var/matrix/close = matrix(full).Scale(0.68).Translate(6, -12)
	var/matrix/distant = matrix(full).Scale(0.34).Translate(22, -30)
	if(taking_off)
		near.alpha = 255
		near.transform = full
		animate(near, transform = close, time = 1.65 SECONDS, easing = QUAD_EASING | EASE_IN)
		animate(alpha = 0, transform = distant, time = 1.4 SECONDS, easing = SINE_EASING)
		far.transform = full
		animate(far, alpha = 255, transform = close, time = 1.65 SECONDS, easing = QUAD_EASING | EASE_IN)
		animate(alpha = 0, transform = distant, time = 1.85 SECONDS)
		animate(haze, alpha = 180, time = 2.2 SECONDS, easing = QUAD_EASING | EASE_IN)
		animate(alpha = 0, time = 1.55 SECONDS)
		return
	far.transform = distant
	near.transform = distant
	animate(far, alpha = 0, time = 2 SECONDS)
	animate(alpha = 245, transform = close, time = 2.1 SECONDS, easing = SINE_EASING)
	animate(transform = full, time = ORBITAL_DESCENT_TIME - 4.1 SECONDS, easing = QUAD_EASING | EASE_OUT)
	animate(near, transform = close, time = 4.1 SECONDS, easing = SINE_EASING)
	animate(alpha = 255, transform = full, time = ORBITAL_DESCENT_TIME - 4.1 SECONDS, easing = QUAD_EASING | EASE_OUT)
	animate(haze, alpha = 240, time = 2.7 SECONDS, easing = QUAD_EASING | EASE_IN)
	animate(alpha = 0, time = 1.75 SECONDS, easing = SINE_EASING)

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

/// Copy the scene's tile and static scenery. The overview uses larger samples and no contents.
/proc/add_orbital_landing_tile(list/layers, turf/tile, offset_x, offset_y, rotation = 0, overview = FALSE)
	var/tile_plane = clamp(PLANE_TO_TRUE(tile.plane), FLOOR_PLANE, ABOVE_GAME_PLANE)
	add_orbital_landing_part(layers, tile, tile_plane, offset_x, offset_y, rotation, overview ? 2 : 1)
	if(overview)
		return
	for(var/obj/thing in tile)
		if(!thing.anchored || !thing.icon || thing.invisibility > SEE_INVISIBLE_LIVING || !thing.alpha || istype(thing, /obj/effect) || istype(thing, /obj/docking_port))
			continue
		var/true_plane = PLANE_TO_TRUE(thing.plane)
		if(true_plane >= FLOOR_PLANE && true_plane <= ABOVE_GAME_PLANE)
			add_orbital_landing_part(layers, thing, true_plane, offset_x, offset_y, rotation)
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
		if(rotation)
			tone.transform = matrix().Turn(rotation)
		var/key = "[ABOVE_GAME_PLANE + 1]"
		LAZYINITLIST(layers[key])
		layers[key] += tone

/proc/add_orbital_landing_part(list/layers, atom/source, source_plane, offset_x, offset_y, rotation, sample_scale = 1)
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
	if(rotation || sample_scale != 1)
		look.transform = matrix(look.transform).Turn(rotation).Scale(sample_scale)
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

/proc/orbital_landing_mask()
	var/static/mutable_appearance/mask
	if(!mask)
		mask = mutable_appearance('icons/effects/alphacolors.dmi', "white", plane = ORBITAL_CINEMATIC_MASK_PLANE, appearance_flags = RESET_COLOR | RESET_ALPHA | RESET_TRANSFORM, offset_const = 0)
	return mask

/// Image ownership follows the viewer's eye, not the physical Z shared with other ships.
/atom/movable/screen/parallax_home/proc/set_orbital_landing_picture(datum/orbital_landing_scene/scene)
	if(submap || orbital_landing_picture == scene)
		return
	if(orbital_landing_picture && owner)
		owner.images -= orbital_landing_picture.picture
	orbital_landing_picture = scene
	if(scene && owner)
		owner.images |= scene.picture

/atom/movable/screen/plane_master/orbital_cinematic_mask
	name = "orbital landing sight mask"
	plane = ORBITAL_CINEMATIC_MASK_PLANE
	appearance_flags = PLANE_MASTER | NO_CLIENT_COLOR
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	render_target = ORBITAL_CINEMATIC_MASK_TARGET
	render_relay_planes = list()
	offsetting_flags = BLOCKS_PLANE_OFFSETTING
	multiz_scaled = FALSE

/atom/movable/screen/plane_master/orbital_cinematic
	name = "orbital landing view"
	plane = ORBITAL_CINEMATIC_PLANE
	appearance_flags = PLANE_MASTER | NO_CLIENT_COLOR
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	render_relay_planes = list(RENDER_PLANE_UNLIT_GAME)
	offsetting_flags = BLOCKS_PLANE_OFFSETTING
	multiz_scaled = FALSE

/atom/movable/screen/plane_master/orbital_cinematic/Initialize(mapload, datum/hud/hud_owner, datum/plane_master_group/home, offset)
	. = ..()
	add_filter("orbital sight mask", 1, alpha_mask_filter(render_source = ORBITAL_CINEMATIC_MASK_TARGET))
