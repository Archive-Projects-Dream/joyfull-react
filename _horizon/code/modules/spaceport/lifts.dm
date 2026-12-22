/datum/map_template/spaceport_cabin
	name = "Spaceport lift cabin"
	mappath = '_maps/_horizon/outpost/elevator/elevator_ice.dmm'

/obj/structure/elevator_platform
	name = "lift platform"
	icon = 'icons/obj/smooth_structures/catwalk.dmi'
	icon_state = "catwalk-0"
	base_icon_state = "catwalk"
	smoothing_flags = SMOOTH_BITMASK
	smoothing_groups = SMOOTH_GROUP_CATWALK
	canSmoothWith = SMOOTH_GROUP_CATWALK
	plane = FLOOR_PLANE
	layer = TURF_PLATING_DECAL_LAYER
	anchored = TRUE
	density = FALSE
	resistance_flags = INDESTRUCTIBLE

/obj/effect/spaceport_lift_sign
	name = "lift number"
	anchored = TRUE
	layer = WALL_OBJ_LAYER
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/// Southwest corner of a fixed 3x3 cabin. Only the hub defines shaft IDs.
/obj/effect/landmark/outpost/elevator
	name = "spaceport lift"
	var/shaft
	var/datum/spaceport/port
	var/obj/docking_port/stationary/hangar/berth
	var/busy = FALSE

/obj/effect/landmark/outpost/elevator/proc/connect_lift(datum/spaceport/spaceport, obj/docking_port/stationary/hangar/dock)
	if(!spaceport.cabin_template.load(loc))
		return FALSE
	var/obj/machinery/elevator_call_button/panel
	for(var/turf/tile as anything in block(loc, locate(x + 2, y + 2, z)))
		// The empty shaft has a dense lattice. Only clear the tiles covered by the cabin.
		for(var/obj/effect/decal/fakelattice/barrier in tile)
			qdel(barrier)
		for(var/obj/effect/spaceport_lift_sign/sign in tile)
			sign.maptext = MAPTEXT_PIXELLARI("[shaft]")
		for(var/obj/machinery/elevator_call_button/control in tile)
			panel = control
	if(!panel)
		return FALSE
	port = spaceport
	berth = dock
	panel.cabin = src
	panel.name = "Lift [shaft] - [dock ? dock.name : "Spaceport"]"
	for(var/obj/effect/landmark/outpost/elevator_machine/marker in GLOB.landmarks_list)
		if(dock ? !dock.site.is_in_bounds(marker) : (marker.z != z || marker.shaft != shaft))
			continue
		var/obj/machinery/elevator_call_button/button = locate(/obj/machinery/elevator_call_button) in marker.loc
		if(button)
			button.cabin = src
			button.name = panel.name
	return TRUE

/obj/effect/landmark/outpost/elevator_machine
	name = "lift equipment"
	var/shaft

/obj/machinery/elevator_call_button
	name = "hangar lift"
	icon = '_horizon/icons/obj/stationobjs.dmi'
	icon_state = "elevator"
	layer = WALL_OBJ_LAYER
	use_power = NO_POWER_USE
	density = FALSE
	anchored = TRUE
	var/obj/effect/landmark/outpost/elevator/cabin

/obj/effect/landmark/outpost/elevator/proc/contains_rider(mob/living/rider)
	return istype(rider) && isturf(rider.loc) && rider.z == z && ISINRANGE(rider.x - x, 0, 2) && ISINRANGE(rider.y - y, 0, 2)

/obj/effect/landmark/outpost/elevator/proc/destinations()
	var/list/options = list()
	if(berth)
		options["Spaceport - ship sales"] = port.lifts[shaft]
	else
		for(var/obj/docking_port/stationary/hangar/dock as anything in port.berths)
			if(dock.cabin.shaft != shaft)
				continue
			var/obj/docking_port/mobile/ship = dock.get_docked()
			options["[dock.name] - [ship ? ship.name : "empty"]"] = dock.cabin
	return options

/obj/machinery/elevator_call_button/ui_interact(mob/living/user)
	if(!istype(user) || !cabin?.port || !user.Adjacent(src))
		return
	var/list/options = cabin.destinations()
	if(!cabin.contains_rider(user))
		to_chat(user, span_notice("Lift [cabin.shaft] serves [english_list(options)]. Step inside and use the cabin panel."))
		return
	var/choice = tgui_input_list(user, "Passengers and loose cargo in this cabin travel together.", name, options)
	var/obj/effect/landmark/outpost/elevator/destination = options[choice]
	if(!destination || !is_operational || !cabin.contains_rider(user) || user.incapacitated)
		return
	if(cabin.busy || destination.busy)
		to_chat(user, span_warning("The lift is already in use."))
		return
	cabin.busy = TRUE
	destination.busy = TRUE
	visible_message(span_notice("Lift [cabin.shaft] departing for [choice]."))
	addtimer(CALLBACK(cabin, TYPE_PROC_REF(/obj/effect/landmark/outpost/elevator, transfer), destination, user), 2 SECONDS)

/// The two ends need not be on neighboring z-levels. Recheck the rider after the departure delay.
/obj/effect/landmark/outpost/elevator/proc/transfer(obj/effect/landmark/outpost/elevator/destination, mob/living/rider)
	busy = FALSE
	if(QDELETED(destination))
		return
	destination.busy = FALSE
	if(!contains_rider(rider) || rider.incapacitated || !port || destination.port != port || destination.shaft != shaft)
		return
	var/list/passengers = list()
	for(var/turf/tile as anything in block(loc, locate(x + 2, y + 2, z)))
		var/turf/arrival = locate(destination.x + tile.x - x, destination.y + tile.y - y, destination.z)
		if(!isopenturf(arrival))
			to_chat(rider, span_warning("Cabin obstructed. Trip cancelled."))
			return
		for(var/atom/movable/traveller in tile)
			if(traveller.anchored || (!isliving(traveller) && !isobj(traveller)) || istype(traveller, /obj/effect))
				continue
			if(isliving(traveller))
				var/mob/living/passenger = traveller
				if(passenger.buckled)
					continue
				passenger.stop_pulling()
			passengers[traveller] = arrival
	for(var/atom/movable/traveller as anything in passengers)
		traveller.forceMove(passengers[traveller])
	destination.visible_message(span_notice("Lift [shaft] has arrived."))
