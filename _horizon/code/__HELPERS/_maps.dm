/area/hangar
	name = "Hangar"
	icon = '_horizon/icons/area.dmi'
	icon_state = "hangar"

	area_flags = NOTELEPORT | HIDDEN_AREA
	requires_power = FALSE
	sound_environment = SOUND_AREA_LARGE_ENCLOSED
	default_gravity = STANDARD_GRAVITY

	power_equip = TRUE // provided begrudgingly, mostly for mappers
	power_light = TRUE
	power_environ = TRUE

/turf/closed/indestructible/rock/red_rock
	name = "dense hematite"
	desc = "Densely-packed rock. The iron grit rusts softly, bringing forth a crimson hue."
	icon = '_horizon/icons/turf/walls/rock/mars_rock.dmi'
	icon_state = "wall"
	base_icon_state = "wall"
	smoothing_flags = SMOOTH_CONNECTOR

/turf/closed/indestructible/rock/shale
	name = "dense shale"
	desc = "Densely-packed layers of shale. Say it ten times fast."
	icon = '_horizon/icons/turf/walls/rock/blackstone_rock.dmi'
	icon_state = "wall"
	base_icon_state = "wall"
	smoothing_flags = SMOOTH_CONNECTOR

/obj/machinery/conveyor/auto/outpost
	id = "outpost-conveyor"
	desc = "A sturdy conveyor belt. It is well-fastened to the floor and cannot be pried up."
	resistance_flags = INDESTRUCTIBLE | FIRE_PROOF | ACID_PROOF | LAVA_PROOF

/obj/structure/plasticflaps/indestructible
	resistance_flags = INDESTRUCTIBLE | FIRE_PROOF | ACID_PROOF | LAVA_PROOF

/obj/structure/plasticflaps/indestructible/screwdriver_act(mob/living/user, obj/item/W)
	return

/obj/effect/turf_decal/industrial
	icon = '_horizon/icons/decals.dmi'
	icon_state = "warningfulltile"

/obj/effect/turf_decal/industrial/outline/blue
	name = "blue outline"
	color = "#00b8b2"

/obj/effect/turf_decal/industrial/outline/yellow
	name = "yellow outline"
	color = "#cfcf55"

/obj/effect/turf_decal/industrial/outline/grey
	name = "grey outline"
	color = "#808080"

/obj/effect/turf_decal/industrial/outline/red
	name = "red outline"
	color = COLOR_RED_GRAY

/obj/effect/turf_decal/industrial/outline/orange
	name = "orange outline"
	color = COLOR_DARK_ORANGE

/obj/effect/turf_decal/industrial/traffic
	name = "traffic hazard stripes"
	icon_state = "stripe"
	color = "#fb9700"

/obj/effect/turf_decal/industrial/traffic/corner
	icon_state = "stripecorner"

/obj/effect/turf_decal/industrial/traffic/full
	icon_state = "stripefull"

/obj/effect/turf_decal/industrial/traffic/cee
	icon_state = "stripecee"

/obj/effect/turf_decal/industrial/traffic/fulltile
	icon_state = "stripefulltile"
