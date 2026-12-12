/// Atmosphere fills and ground previews share the existing space background plane.
/atom/movable/screen/orbital_cabin_sky
	plane = PLANE_SPACE_PARALLAX
	blend_mode = BLEND_OVERLAY
	icon = null
	screen_loc = "CENTER-7,CENTER-7"
	clear_with_screen = FALSE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	var/datum/virtual_level/level
	var/datum/orbital_object/planet/planet
	var/phase

/atom/movable/screen/orbital_cabin_sky/Initialize(mapload)
	. = ..()
	vis_contents = list(
		new /atom/movable/screen/orbital_cabin_effect/sky_tint,
		new /atom/movable/screen/orbital_cabin_effect/globe,
		new /atom/movable/screen/orbital_cabin_effect/globe/clouds,
		new /atom/movable/screen/orbital_cabin_effect/globe/air,
		new /atom/movable/screen/orbital_cabin_effect/backdrop,
		new /atom/movable/screen/orbital_cabin_effect/boundary_flash,
		new /atom/movable/screen/orbital_cabin_effect/entry,
		new /atom/movable/screen/orbital_cabin_effect/entry/crossing,
		new /atom/movable/screen/orbital_cabin_effect/haze,
		new /atom/movable/screen/orbital_cabin_effect/cloud,
		new /atom/movable/screen/orbital_cabin_effect/mist,
	)

/atom/movable/screen/orbital_cabin_sky/Destroy()
	var/list/sheets = vis_contents.Copy()
	vis_contents.Cut()
	QDEL_LIST(sheets)
	level = null
	planet = null
	return ..()

/atom/movable/screen/orbital_cabin_sky/proc/show_phase(datum/virtual_level/view_level)
	if(level == view_level && planet == view_level.orbital_view_planet && phase == view_level.orbital_view_phase)
		return
	var/same_view = level == view_level && planet == view_level.orbital_view_planet
	var/reversing = same_view && (phase == ORBITAL_VIEW_ENTRY || phase == ORBITAL_VIEW_EXIT)
	var/returning_to_cruise = same_view && phase == ORBITAL_VIEW_DESCENT && view_level.orbital_view_phase == ORBITAL_VIEW_CRUISE
	level = view_level
	planet = level.orbital_view_planet
	phase = level.orbital_view_phase
	for(var/atom/movable/screen/orbital_cabin_effect/sheet as anything in vis_contents)
		sheet.set_palette(planet)
		sheet.play_phase(phase, level.orbital_view_started_at, reversing, returning_to_cruise)

/atom/movable/screen/orbital_cabin_effect
	icon = '_horizon/icons/effect/orbital_landing/landing_view.dmi'
	plane = PLANE_SPACE_PARALLAX
	blend_mode = BLEND_OVERLAY
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	appearance_flags = RESET_COLOR | NO_CLIENT_COLOR
	alpha = 0
	var/tilt = 0
	var/list/playing_track
	var/started_at

/atom/movable/screen/orbital_cabin_effect/proc/set_palette(datum/orbital_object/planet/planet)
	return

/// Keys contain the time, opacity, scale, and vertical position.
/atom/movable/screen/orbital_cabin_effect/proc/phase_track(phase)
	return null

/atom/movable/screen/orbital_cabin_effect/proc/sample_track(list/track, elapsed)
	var/list/key = track[1]
	for(var/i in 2 to length(track))
		var/list/next = track[i]
		if(elapsed >= next[1])
			key = next
			continue
		var/progress = clamp((elapsed - key[1]) / (next[1] - key[1]), 0, 1)
		return list(elapsed, LERP(key[2], next[2], progress), LERP(key[3], next[3], progress), LERP(key[4], next[4], progress))
	return key

/atom/movable/screen/orbital_cabin_effect/proc/play_phase(phase, phase_start, reversing, returning_to_cruise)
	var/list/track = phase_track(phase)
	if(length(playing_track))
		if(reversing && length(track) && (phase == ORBITAL_VIEW_ENTRY || phase == ORBITAL_VIEW_EXIT))
			var/list/previous = sample_track(playing_track, phase_start - started_at)
			track = track.Copy()
			track[1] = list(0, previous[2], previous[3], previous[4])
		else if(returning_to_cruise)
			var/list/previous = sample_track(playing_track, phase_start - started_at)
			var/list/target = length(track) ? track[1] : list(0, 0, previous[3], previous[4])
			track = list(list(0, previous[2], previous[3], previous[4]), list(ORBITAL_PREVIEW_FADE, target[2], target[3], target[4]))
	playing_track = track
	started_at = phase_start
	animate(src)
	if(!length(track))
		alpha = 0
		return
	var/elapsed = max(0, world.time - started_at)
	var/list/current = sample_track(track, elapsed)
	alpha = current[2]
	transform = matrix().Scale(current[3]).Turn(tilt).Translate(0, current[4])
	var/first = TRUE
	for(var/list/key as anything in track)
		if(key[1] <= elapsed)
			continue
		var/matrix/next = matrix().Scale(key[3]).Turn(tilt).Translate(0, key[4])
		if(first)
			animate(src, alpha = key[2], transform = next, time = key[1] - elapsed)
			first = FALSE
		else
			animate(alpha = key[2], transform = next, time = key[1] - elapsed)
		elapsed = key[1]

/atom/movable/screen/orbital_cabin_effect/globe
	icon_state = "planet"
	layer = 20
	var/globe_opacity = 250

/atom/movable/screen/orbital_cabin_effect/globe/set_palette(datum/orbital_object/planet/planet)
	var/tint = planet?.supercruise_color || "#9b9fbc"
	var/list/light_land = rgb2num(BlendRGB(tint, "#f4f0dd", 0.55))
	var/list/dark_land = rgb2num(BlendRGB(tint, "#303344", 0.4))
	var/list/basins = rgb2num(planet?.planet_surface == "oceanic" ? "#345d8b" : BlendRGB(tint, "#293b53", 0.62))
	color = list(
		light_land[1] / 255, light_land[2] / 255, light_land[3] / 255, 0,
		dark_land[1] / 255, dark_land[2] / 255, dark_land[3] / 255, 0,
		basins[1] / 255, basins[2] / 255, basins[3] / 255, 0,
		0, 0, 0, 1,
		0, 0, 0, 0,
	)

/atom/movable/screen/orbital_cabin_effect/globe/clouds
	icon_state = "planet_clouds"
	layer = 21
	globe_opacity = 186
	color = "#dee7f5"

/atom/movable/screen/orbital_cabin_effect/globe/clouds/set_palette(datum/orbital_object/planet/planet)
	return

/atom/movable/screen/orbital_cabin_effect/globe/air
	icon_state = "planet_air"
	layer = 22
	globe_opacity = 164

/atom/movable/screen/orbital_cabin_effect/globe/air/set_palette(datum/orbital_object/planet/planet)
	color = BlendRGB(planet?.supercruise_color || "#a0bdfd", "#a8d7f7", 0.65)

/// Crossing the boundary is the only time the whole planet is visible from the cabin.
/atom/movable/screen/orbital_cabin_effect/globe/phase_track(phase)
	switch(phase)
		if(ORBITAL_VIEW_ENTRY)
			return list(list(0, 0, 0.5, -24), list(0.2 SECONDS, globe_opacity, 1.25, 0), list(0.45 SECONDS, globe_opacity, 2.6, 0), list(0.65 SECONDS, 0, 3.6, 0))
		if(ORBITAL_VIEW_EXIT)
			return list(list(0, 0, 3.6, 0), list(0.25 SECONDS, globe_opacity, 2.6, 0), list(0.55 SECONDS, globe_opacity, 1.25, 0), list(ORBITAL_EXIT_TIME, 0, 0.5, -24))

/atom/movable/screen/orbital_cabin_effect/entry
	icon_state = "streaks"
	layer = EFFECTS_LAYER + 26
	color = "#ff7959"
	var/delay = 0

/atom/movable/screen/orbital_cabin_effect/entry/crossing
	tilt = 137
	delay = 0.35 SECONDS

/atom/movable/screen/orbital_cabin_effect/entry/phase_track(phase)
	if((phase == ORBITAL_VIEW_ENTRY || phase == ORBITAL_VIEW_EXIT) && !delay)
		return list(list(0, 0, 1, 0), list(0.12 SECONDS, 245, 1.14, 0), list(0.4 SECONDS, 135, 1.4, 0), list(ORBITAL_ENTRY_TIME, 0, 1.8, 0))
	if(phase == ORBITAL_VIEW_DESCENT)
		var/start = ORBITAL_DESCENT_HEAT_START + delay
		var/end = ORBITAL_DESCENT_HEAT_START + ORBITAL_DESCENT_HEAT_TIME
		return list(list(0, 0, 1, 0), list(start, 0, 1, 0), list(start + 0.25 SECONDS, 220, 1.36, 0), list(end, 0, 2.2, 0))

/atom/movable/screen/orbital_cabin_effect/sky_tint
	icon = 'icons/effects/alphacolors.dmi'
	icon_state = "white"
	pixel_w = 224
	pixel_z = 224
	// Under the moving cloud deck, also covers space with parallax turned off.
	layer = 4.5

/atom/movable/screen/orbital_cabin_effect/sky_tint/phase_track(phase)
	switch(phase)
		if(ORBITAL_VIEW_ENTRY)
			return list(list(0, 0, 64, 0), list(0.5 SECONDS, 255, 64, 0))
		if(ORBITAL_VIEW_EXIT)
			return list(list(0, 255, 64, 0), list(0.3 SECONDS, 255, 64, 0), list(ORBITAL_EXIT_TIME, 0, 64, 0))
		if(ORBITAL_VIEW_CRUISE, ORBITAL_VIEW_ASCENT, ORBITAL_VIEW_DESCENT)
			return list(list(0, 255, 64, 0))

/atom/movable/screen/orbital_cabin_effect/sky_tint/set_palette(datum/orbital_object/planet/planet)
	color = BlendRGB(planet?.supercruise_color || "#9baec3", "#bccdde", 0.72)

/atom/movable/screen/orbital_cabin_effect/backdrop
	parent_type = /atom/movable/screen/orbital_cabin_effect/sky_tint
	layer = 10

/// Match the billows at the edge of the moving ground to the sky beyond it.
/proc/orbital_landing_cloud_color(datum/orbital_object/planet/planet)
	return BlendRGB(planet?.supercruise_color || "#9baec3", "#bdcedd", 0.84)

/atom/movable/screen/orbital_cabin_effect/backdrop/set_palette(datum/orbital_object/planet/planet)
	color = orbital_landing_cloud_color(planet)

/atom/movable/screen/orbital_cabin_effect/backdrop/phase_track(phase)
	switch(phase)
		if(ORBITAL_VIEW_DESCENT)
			return list(list(0, 0, 64, 0), list(1 SECONDS, 255, 64, 0))
		if(ORBITAL_VIEW_ASCENT)
			return list(list(0, 255, 64, 0), list(ORBITAL_ASCENT_GROUND_END, 255, 64, 0), list(4.5 SECONDS, 0, 64, 0))

/atom/movable/screen/orbital_cabin_effect/boundary_flash
	parent_type = /atom/movable/screen/orbital_cabin_effect/sky_tint
	layer = EFFECTS_LAYER + 30

/atom/movable/screen/orbital_cabin_effect/boundary_flash/set_palette(datum/orbital_object/planet/planet)
	color = "#ffc1a3"

/atom/movable/screen/orbital_cabin_effect/boundary_flash/phase_track(phase)
	if(phase == ORBITAL_VIEW_ENTRY || phase == ORBITAL_VIEW_EXIT)
		return list(list(0, 0, 64, 0), list(0.1 SECONDS, 220, 64, 0), list(0.25 SECONDS, 82, 64, 0), list(0.55 SECONDS, 0, 64, 0))

/atom/movable/screen/orbital_cabin_effect/haze
	parent_type = /atom/movable/screen/orbital_cabin_effect/sky_tint
	layer = EFFECTS_LAYER + 27

/atom/movable/screen/orbital_cabin_effect/haze/phase_track(phase)
	switch(phase)
		if(ORBITAL_VIEW_DESCENT)
			return list(list(0, 0, 64, 0), list(ORBITAL_DESCENT_PREVIEW_START, 185, 64, 0), list(2.7 SECONDS, 102, 64, 0), list(4.8 SECONDS, 0, 64, 0))
		if(ORBITAL_VIEW_ASCENT)
			return list(list(0, 0, 64, 0), list(0.8 SECONDS, 0, 64, 0), list(2.4 SECONDS, 160, 64, 0), list(ORBITAL_ASCENT_GROUND_END, 225, 64, 0), list(4.1 SECONDS, 0, 64, 0))

/atom/movable/screen/orbital_cabin_effect/cloud
	parent_type = /atom/movable/screen/orbital_cabin_effect/sky_tint
	layer = EFFECTS_LAYER + 28

/atom/movable/screen/orbital_cabin_effect/cloud/set_palette(datum/orbital_object/planet/planet)
	color = BlendRGB(planet?.supercruise_color || "#d6e0ed", "#eef4fb", 0.85)

/atom/movable/screen/orbital_cabin_effect/cloud/phase_track(phase)
	switch(phase)
		if(ORBITAL_VIEW_ENTRY)
			return list(list(0, 0, 64, 0), list(0.3 SECONDS, 0, 64, 0), list(0.55 SECONDS, 230, 64, 0), list(ORBITAL_ENTRY_TIME, 0, 64, 0))
		if(ORBITAL_VIEW_EXIT)
			return list(list(0, 0, 64, 0), list(0.2 SECONDS, 210, 64, 0), list(0.5 SECONDS, 0, 64, 0))
		if(ORBITAL_VIEW_DESCENT)
			return list(list(0, 0, 64, 0), list(0.55 SECONDS, 0, 64, 0), list(1.1 SECONDS, 248, 64, 0), list(1.65 SECONDS, 248, 64, 0), list(2.6 SECONDS, 0, 64, 0))
		if(ORBITAL_VIEW_ASCENT)
			return list(list(0, 0, 64, 0), list(1.65 SECONDS, 0, 64, 0), list(2.8 SECONDS, 248, 64, 0), list(3.55 SECONDS, 248, 64, 0), list(4.6 SECONDS, 0, 64, 0))

/atom/movable/screen/orbital_cabin_effect/mist
	icon_state = "wisps"
	color = "#d8e8f6"
	layer = EFFECTS_LAYER + 29
	tilt = 73

/atom/movable/screen/orbital_cabin_effect/mist/phase_track(phase)
	switch(phase)
		if(ORBITAL_VIEW_ENTRY)
			return list(list(0, 0, 1.2, -64), list(0.35 SECONDS, 0, 1.5, -40), list(0.6 SECONDS, 205, 2.4, -10), list(ORBITAL_ENTRY_TIME, 55, 3.2, 0))
		if(ORBITAL_VIEW_CRUISE)
			return list(list(0, 55, 3.2, 0))
		if(ORBITAL_VIEW_EXIT)
			return list(list(0, 55, 3.2, 0), list(0.2 SECONDS, 205, 2.4, -10), list(0.5 SECONDS, 0, 1.5, -40))
		if(ORBITAL_VIEW_DESCENT)
			return list(list(0, 55, 3.2, 0), list(0.55 SECONDS, 0, 3.6, 40), list(0.65 SECONDS, 0, 1.5, -75), list(1.6 SECONDS, 210, 2.4, -30), list(2.5 SECONDS, 145, 3.3, 10), list(3.8 SECONDS, 0, 4.8, 95))
		if(ORBITAL_VIEW_ASCENT)
			return list(list(0, 0, 4.8, 95), list(1 SECONDS, 0, 4.8, 95), list(2 SECONDS, 145, 3.3, 10), list(3 SECONDS, 210, 2.4, -30), list(4.2 SECONDS, 0, 1.5, -75), list(ORBITAL_ASCENT_TIME, 55, 3.2, 0))

/obj/effect/temp_visual/orbital_entry_glow
	color = "#ff7959"
	blend_mode = BLEND_OVERLAY
	randomdir = FALSE
	duration = ORBITAL_ENTRY_TIME

/obj/effect/temp_visual/orbital_entry_glow/Initialize(mapload, hull_edges, burn_time)
	duration = burn_time
	. = ..()
	SET_PLANE(src, ABOVE_LIGHTING_PLANE, loc)
	var/static/list/edge_states = list(
		"[NORTH]" = "glow_n",
		"[SOUTH]" = "glow_s",
		"[EAST]" = "glow_e",
		"[WEST]" = "glow_w",
	)
	for(var/edge in GLOB.cardinals)
		if(hull_edges & edge)
			add_overlay(mutable_appearance('_horizon/icons/effect/orbital_landing/landing_view_glow.dmi', edge_states["[edge]"]))
	alpha = 0
	animate(src, alpha = 248, time = 0.12 SECONDS)
	animate(alpha = 175, time = 0.16 SECONDS)
	animate(alpha = 225, time = 0.14 SECONDS)
	animate(alpha = 0, time = duration - 0.42 SECONDS, easing = SINE_EASING)

/obj/effect/temp_visual/orbital_touchdown_dust
	icon = '_horizon/icons/effect/orbital_landing/landing_view.dmi'
	icon_state = "puff"
	pixel_x = -224
	pixel_y = -224
	randomdir = FALSE
	duration = 1.4 SECONDS

/obj/effect/temp_visual/orbital_touchdown_dust/Initialize(mapload)
	. = ..()
	alpha = 0
	transform = matrix().Scale(0.09)
	animate(src, alpha = 165, transform = matrix().Scale(0.17), time = 0.35 SECONDS)
	animate(alpha = 0, transform = matrix().Scale(0.25), time = 1 SECONDS)

/obj/docking_port/mobile/proc/flash_orbital_entry_hull(burn_time)
	var/obj/docking_port/stationary/transit/dock = assigned_transit
	if(!dock || get_docked() != dock)
		return
	var/list/edges_by_turf = list()
	for(var/turf/tile as anything in return_turfs())
		if(!is_orbital_hull_tile(src, tile))
			continue
		for(var/edge in GLOB.cardinals)
			var/turf/outside = get_step(tile, edge)
			if(isspaceturf(outside) && outside.loc == dock.assigned_area)
				edges_by_turf[outside] |= turn(edge, 180)
	for(var/turf/outside as anything in edges_by_turf)
		new /obj/effect/temp_visual/orbital_entry_glow(outside, edges_by_turf[outside], burn_time)

/obj/docking_port/mobile/proc/show_orbital_touchdown_dust(obj/docking_port/stationary/berth)
	var/list/coords = berth ? return_coords(berth.x, berth.y, berth.dir) : return_coords()
	var/dust_z = berth ? berth.z : z
	var/mid_x = round((coords[1] + coords[3]) / 2)
	var/mid_y = round((coords[2] + coords[4]) / 2)
	var/datum/virtual_level/level = berth ? berth.get_virtual_level() : get_virtual_level()
	var/list/edges = list(
		locate(mid_x, min(coords[2], coords[4]) - 1, dust_z),
		locate(mid_x, max(coords[2], coords[4]) + 1, dust_z),
		locate(min(coords[1], coords[3]) - 1, mid_y, dust_z),
		locate(max(coords[1], coords[3]) + 1, mid_y, dust_z),
	)
	for(var/turf/open/edge in edges)
		if(edge.get_virtual_level() == level)
			new /obj/effect/temp_visual/orbital_touchdown_dust(edge)
