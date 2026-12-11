/// One sheet per effect, centered with the existing parallax home.
/atom/movable/screen/parallax_layer/gas_giant/landing_effect
	icon = '_horizon/icons/effect/orbital_landing/landing_view.dmi'
	cruise_alpha = 0
	scroll_with_view = FALSE
	layer = 9

/atom/movable/screen/parallax_layer/gas_giant/landing_effect/update_overlays()
	return

/atom/movable/screen/parallax_layer/gas_giant/landing_effect/globe
	icon_state = "planet"
	layer = 6.2
	var/globe_opacity = 250

/atom/movable/screen/parallax_layer/gas_giant/landing_effect/globe/proc/prepare_globe_color(datum/orbital_object/planet/planet)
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

/atom/movable/screen/parallax_layer/gas_giant/landing_effect/globe/clouds
	icon_state = "planet_clouds"
	layer = 6.3
	globe_opacity = 186
	color = "#dee7f5"

/atom/movable/screen/parallax_layer/gas_giant/landing_effect/globe/clouds/prepare_globe_color(datum/orbital_object/planet/planet)
	return

/atom/movable/screen/parallax_layer/gas_giant/landing_effect/globe/air
	icon_state = "planet_air"
	layer = 6.4
	globe_opacity = 164

/atom/movable/screen/parallax_layer/gas_giant/landing_effect/globe/air/prepare_globe_color(datum/orbital_object/planet/planet)
	color = BlendRGB(planet?.supercruise_color || "#a0bdfd", "#a8d7f7", 0.65)

/atom/movable/screen/parallax_layer/gas_giant/landing_effect/globe/animate_clouds(phase, entering)
	animate(src)
	alpha = 0
	if(phase == ORBITAL_VIEW_DESCENT)
		prepare_globe_color(home.orbital_view_level?.orbital_view_planet)
		transform = matrix().Scale(0.75).Translate(7, -50)
		animate(src, alpha = globe_opacity, transform = matrix().Scale(1.08).Translate(7, -34), time = 0.55 SECONDS)
		animate(transform = matrix().Scale(1.8).Translate(0, -21), time = 1.25 SECONDS, easing = QUAD_EASING | EASE_IN)
		animate(alpha = 0, transform = matrix().Scale(2.8), time = 0.9 SECONDS)
	else if(phase == ORBITAL_VIEW_ASCENT)
		prepare_globe_color(home.orbital_view_level?.orbital_view_planet)
		transform = matrix().Scale(2.2)
		animate(src, alpha = 0, time = 2.15 SECONDS)
		animate(alpha = globe_opacity, transform = matrix().Scale(1.04).Translate(0, -18), time = 1.3 SECONDS, easing = QUAD_EASING | EASE_OUT)
		animate(alpha = 0, transform = matrix().Scale(0.73).Translate(4, -38), time = 1.55 SECONDS, easing = SINE_EASING)

/atom/movable/screen/parallax_layer/gas_giant/landing_effect/entry
	icon_state = "streaks"
	color = "#ffbd78"

/atom/movable/screen/parallax_layer/gas_giant/landing_effect/entry/animate_clouds(phase, entering)
	animate(src)
	alpha = 0
	if(phase != ORBITAL_VIEW_DESCENT)
		return
	transform = matrix().Scale(0.85)
	animate(src, alpha = 0, time = 0.7 SECONDS)
	animate(alpha = 175, transform = matrix().Scale(1.22), time = 0.55 SECONDS)
	animate(alpha = 0, transform = matrix().Scale(1.9), time = 1 SECONDS, easing = QUAD_EASING | EASE_IN)

/atom/movable/screen/parallax_layer/gas_giant/landing_effect/mist
	icon_state = "wisps"
	color = "#d8e8f6"
	layer = 10

/atom/movable/screen/parallax_layer/gas_giant/landing_effect/mist/animate_clouds(phase, entering)
	animate(src)
	alpha = 0
	if(phase == ORBITAL_VIEW_DESCENT)
		transform = matrix().Scale(1.1)
		animate(src, alpha = 0, time = 1.58 SECONDS)
		animate(alpha = 185, transform = matrix().Scale(1.55), time = 0.85 SECONDS)
		animate(alpha = 0, transform = matrix().Scale(2.1), time = 1.2 SECONDS)
	else if(phase == ORBITAL_VIEW_ASCENT)
		alpha = 165
		transform = matrix().Scale(1.6)
		animate(src, alpha = 0, transform = matrix().Scale(1.0), time = 2.2 SECONDS, easing = SINE_EASING)

/obj/effect/temp_visual/orbital_entry_glow
	icon = '_horizon/icons/effect/orbital_landing/landing_view_glow.dmi'
	icon_state = "glow_n"
	blend_mode = BLEND_ADD
	randomdir = FALSE
	duration = 1.2 SECONDS

/obj/effect/temp_visual/orbital_entry_glow/Initialize(mapload, glow_state)
	. = ..()
	icon_state = glow_state
	alpha = 0
	animate(src, alpha = 190, time = 0.3 SECONDS)
	animate(alpha = 0, time = 0.8 SECONDS)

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

/obj/docking_port/mobile/proc/flash_orbital_entry_hull()
	var/static/list/edge_states = list(
		"[NORTH]" = "glow_n",
		"[SOUTH]" = "glow_s",
		"[EAST]" = "glow_e",
		"[WEST]" = "glow_w",
	)
	var/glows = 0
	for(var/turf/tile as anything in return_turfs())
		if(!shuttle_areas[tile.loc] || (tile.x + tile.y) % 3)
			continue
		for(var/edge in GLOB.cardinals)
			var/turf/outside = get_step(tile, edge)
			if(outside && !shuttle_areas[outside.loc])
				new /obj/effect/temp_visual/orbital_entry_glow(tile, edge_states["[edge]"])
				if(++glows >= 24)
					return

/obj/docking_port/mobile/proc/show_orbital_touchdown_dust()
	var/list/coords = return_coords()
	var/mid_x = round((coords[1] + coords[3]) / 2)
	var/mid_y = round((coords[2] + coords[4]) / 2)
	var/datum/virtual_level/level = get_virtual_level()
	var/list/edges = list(
		locate(mid_x, min(coords[2], coords[4]) - 1, z),
		locate(mid_x, max(coords[2], coords[4]) + 1, z),
		locate(min(coords[1], coords[3]) - 1, mid_y, z),
		locate(max(coords[1], coords[3]) + 1, mid_y, z),
	)
	for(var/turf/open/edge in edges)
		if(edge.get_virtual_level() == level)
			new /obj/effect/temp_visual/orbital_touchdown_dust(edge)
