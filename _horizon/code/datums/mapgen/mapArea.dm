
// ============================================================================
// AREAS
// ============================================================================

/area/planet
	name = "Planet Surface"
	icon_state = "yellow"
	default_gravity = STANDARD_GRAVITY
	area_flags = CAVES_ALLOWED | FLORA_ALLOWED | MOB_SPAWN_ALLOWED
	// Make planet surfaces bright (like outside stations)
	static_lighting = TRUE
	base_lighting_alpha = 255
	base_lighting_color = COLOR_WHITE

/area/planet/rocky
	name = "Rocky Planet Surface"
	icon_state = "dark"

/area/planet/ice
	name = "Ice Planet Surface"
	icon_state = "blue"

/area/planet/lava
	name = "Lava Planet Surface"
	icon_state = "red"

/area/planet/jungle
	name = "Jungle Planet Surface"
	icon_state = "green"

/area/planet/desert
	name = "Desert Planet Surface"
	icon_state = "yellow"

/area/planet/beach
	name = "Beach Planet Surface"
	icon_state = "purple"

/area/planet/grassland
	name = "Grassland Planet Surface"
	icon_state = "green"

/area/planet/wasteland
	name = "Wasteland Planet Surface"
	icon_state = "orange"

/area/planet/moon
	name = "Moon Planet Surface"
	icon_state = "yellow"

/area/planet/shrouded
	name = "Shrouded Planet Surface"
	icon_state = "blue"
	// Perpetual particle storms keep the surface in gloom.
	base_lighting_alpha = 90
	base_lighting_color = "#3A2A50"

/area/planet/waterplanet
	name = "Water Planet Surface"
	icon_state = "blue"

/area/planet/asteroid
	name = "Asteroid Field"
	icon_state = "dark"

/// Sky layer above generated planet surfaces. Full base lighting keeps it
/// consistent with the always-lit planet surface, while the sky turfs
/// themselves (/turf/open/openspace/planet_sky) carry space_lit so the ghost
/// level never spawns per-turf lighting objects. See planet_turfs.dm.
/area/planet/sky
	name = "Planet Sky"
	icon_state = "yellow"
	default_gravity = STANDARD_GRAVITY
	base_lighting_alpha = 255
	base_lighting_color = COLOR_WHITE

// ============================================================================
// CAVE AREAS (darker lighting, underground feel)
// ============================================================================

/area/planet/cave
	name = "Planet Cave"
	icon_state = "cave"
	// Darker lighting for caves
	base_lighting_alpha = 180
	base_lighting_color = "#B0B0B0"

/area/planet/cave/rocky
	name = "Rocky Planet Cave"

/area/planet/cave/ice
	name = "Ice Planet Cave"

/area/planet/cave/lava
	name = "Lava Planet Cave"

/area/planet/cave/jungle
	name = "Jungle Planet Cave"

/area/planet/cave/desert
	name = "Desert Planet Cave"

/area/planet/cave/beach
	name = "Beach Planet Cave"

/area/planet/cave/grassland
	name = "Grassland Planet Cave"

/area/planet/cave/wasteland
	name = "Wasteland Planet Cave"

/area/planet/cave/moon
	name = "Moon Planet Cave"

/area/planet/cave/shrouded
	name = "Shrouded Planet Cave"

/area/planet/cave/waterplanet
	name = "Water Planet Cave"

/area/planet/cave/asteroid
	name = "Asteroid Field Cave"

/// Only the boundary of the moved footprint can gain or lose an exposed edge.
/turf/proc/refresh_planet_edge_lights()
	if(lighting_object?.light || istype(loc, /area/planet))
		lighting_object?.update_planet_edge_light()
	for(var/direction in GLOB.cardinals)
		var/turf/outside = get_step(src, direction)
		if(istype(outside?.loc, /area/planet) && outside.virtual_z == virtual_z)
			outside.lighting_object?.update_planet_edge_light()

/// Area light stops at the hull. Like starlight, let the open tiles just outside
/// it illuminate shared corners through SSlighting. The lighting object stays
/// at its coordinate and leaves the terrain's own light source untouched.
/atom/movable/lighting_object/proc/update_planet_edge_light()
	var/area/planet/surface = affected_turf.loc
	if(istype(surface) && surface.area_has_base_lighting && isopenturf(affected_turf) && !IS_OPAQUE_TURF(affected_turf))
		for(var/direction in GLOB.cardinals)
			var/turf/neighbor = get_step(affected_turf, direction)
			if(!istype(neighbor?.loc, /area/shuttle) || neighbor.virtual_z != affected_turf.virtual_z || !isshuttleturf(neighbor))
				continue
			if(!light)
				set_light(l_range = 2, l_power = surface.base_lighting_alpha / 255, l_color = surface.base_lighting_color)
			return
	if(light)
		set_light(l_range = 0)

/area/planet/whitesands
	name = "Whitesands Surface"
	icon_state = "yellow"

/area/planet/cave/whitesands
	name = "Whitesands Caves"

/area/planet/rockplanet
	name = "Rockplanet Surface"
	icon_state = "red"

/area/planet/cave/rockplanet
	name = "Rockplanet Caves"

// ============================================================================
// VOIDCREW PLANET AREAS
// ============================================================================

/area/planet/vc_snow
	name = "Frozen Planet Surface"
	icon_state = "blue"

/area/planet/cave/vc_snow
	name = "Frozen Planet Cave"

/area/planet/vc_lava
	name = "Volcanic Planet Surface"
	icon_state = "red"

/area/planet/cave/vc_lava
	name = "Volcanic Planet Cave"

/area/planet/vc_beach
	name = "Tropical Planet Surface"
	icon_state = "purple"

/area/planet/cave/vc_beach
	name = "Tropical Planet Cave"

/area/planet/vc_jungle
	name = "Jungle Planet Surface"
	icon_state = "green"

/area/planet/cave/vc_jungle
	name = "Jungle Planet Cave"

/area/planet/vc_wasteland
	name = "Wasteland Planet Surface"
	icon_state = "yellow"

/area/planet/cave/vc_wasteland
	name = "Wasteland Planet Cave"
