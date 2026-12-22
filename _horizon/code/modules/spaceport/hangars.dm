/obj/effect/landmark/outpost/arrival
	name = "spaceport arrivals"

/// The southwest corner of the clear landing pad.
/obj/effect/landmark/outpost/hangar_dock
	name = "hangar dock"

/obj/effect/landmark/outpost/hangar_numbers
	name = "hangar number"
	icon_state = ""
	invisibility = 0

/obj/effect/landmark/outpost/shaft_number
	name = "lift number"
	icon_state = ""
	invisibility = 0

/datum/map_template/orbital_service/hangar
	name = "Ice hangar 20x20"
	mappath = '_maps/_horizon/outpost/hangar/ice_20x20.dmm'
	var/pad_width = 20
	var/pad_height = 20
	/// Horizontal offset from the landing marker for a wider variant.
	var/pad_offset_x = 0

/datum/map_template/orbital_service/hangar/large
	name = "Ice hangar 40x20"
	mappath = '_maps/_horizon/outpost/hangar/ice_40x20.dmm'
	pad_width = 40

/// The ice layout has one clear column on each side of its marked 40-tile pad.
/datum/map_template/orbital_service/hangar/expedition
	name = "Ice hangar 42x20"
	mappath = '_maps/_horizon/outpost/hangar/ice_40x20.dmm'
	pad_width = 42
	pad_offset_x = -1

/datum/orbital_object/station
	var/datum/spaceport/spaceport

/// Only maps with marked lift cabins opt into the public spaceport.
/datum/orbital_object/station/proc/setup_spaceport()
	var/list/lifts = list()
	for(var/obj/effect/landmark/outpost/elevator/marker in GLOB.landmarks_list)
		if(!is_station_level(marker.z) || !marker.shaft || lifts[marker.shaft])
			continue
		lifts[marker.shaft] = marker
	if(length(lifts))
		spaceport = new(src, lifts)
		if(!length(spaceport.lifts))
			QDEL_NULL(spaceport)
			return
		// Use the same job override for round start and late joins. The arrivals shuttle
		// replaces SSjob.latejoin_trackers every time it moves.
		var/list/arrivals = list()
		for(var/obj/effect/landmark/outpost/arrival/arrival in GLOB.landmarks_list)
			if(is_station_level(arrival.z))
				arrivals += arrival
		if(length(arrivals))
			for(var/datum/job/job as anything in SSjob.joinable_occupations)
				if(ispath(job.spawn_type, /mob/living/carbon/human) && !length(GLOB.jobspawn_overrides[job.title]))
					GLOB.jobspawn_overrides[job.title] = arrivals.Copy()

/datum/spaceport
	var/datum/orbital_object/station/host
	var/list/obj/effect/landmark/outpost/elevator/lifts
	var/list/obj/docking_port/stationary/hangar/berths = list()
	var/list/datum/map_template/orbital_service/hangar/templates
	var/datum/map_template/spaceport_cabin/cabin_template
	/// Loading a map may sleep. Never publish a partially initialized berth.
	var/expanding = FALSE
	var/obj/docking_port/stationary/hangar/sale_berth

/datum/spaceport/New(datum/orbital_object/station/station, list/hub_lifts)
	host = station
	lifts = list()
	cabin_template = new
	for(var/id in hub_lifts)
		var/obj/effect/landmark/outpost/elevator/cabin = hub_lifts[id]
		if(cabin.connect_lift(src))
			lifts[id] = cabin
		else
			log_mapping("Failed to initialize spaceport lift [id].")
	if(!length(lifts))
		return
	for(var/model in list("diy_diy_small", "diy_diy_medium", "diy_diy_large", "outbound_expedition"))
		var/datum/map_template/shuttle/template = SSmapping.shuttle_templates[model]
		if(template && template.width && template.height && template.credit_cost > 0 && template.credit_cost < INFINITY)
			prices[model] = template.credit_cost
		else
			log_mapping("Spaceport: cannot list personal ship [model].")
	templates = list(new /datum/map_template/orbital_service/hangar, new /datum/map_template/orbital_service/hangar/large, new /datum/map_template/orbital_service/hangar/expedition)
	for(var/datum/map_template/orbital_service/hangar/layout as anything in templates)
		if(istype(layout, /datum/map_template/orbital_service/hangar/expedition))
			continue // Generate the oversize hangar only on demand.
		if(!add_hangar(layout))
			log_mapping("Failed to preload [layout.name] at [host.name].")

/datum/spaceport/Destroy()
	for(var/obj/docking_port/stationary/hangar/berth as anything in berths)
		host.docking_ports -= berth
		qdel(berth.site.parent_map_zone)
		qdel(berth, force = TRUE)
	QDEL_LIST(templates)
	QDEL_NULL(cabin_template)
	berths = null
	lifts = null
	host = null
	return ..()

/datum/map_template/orbital_service/hangar/proc/fits(ship_width, ship_height)
	return max(ship_width, ship_height) <= pad_width && min(ship_width, ship_height) <= pad_height

/datum/spaceport/proc/layout_for(ship_width, ship_height)
	for(var/datum/map_template/orbital_service/hangar/layout as anything in templates)
		if(layout.fits(ship_width, ship_height))
			return layout
	return null

/// UI queries only scan existing hangars. Only a confirmed order or docking request can expand the port.
/datum/spaceport/proc/find_berth(ship_width, ship_height, allow_growth = FALSE)
	var/datum/map_template/orbital_service/hangar/layout = layout_for(ship_width, ship_height)
	if(!layout)
		return null
	var/obj/docking_port/stationary/hangar/larger
	for(var/obj/docking_port/stationary/hangar/berth as anything in berths)
		if(!host.can_use_berth(berth) || berth.layout.pad_width < layout.pad_width || berth.is_adjusting_now)
			continue
		if(allow_growth && !berth.pad_clear())
			continue
		if(berth.layout == layout)
			return berth
		larger = berth
	if(larger || !allow_growth || expanding)
		return larger
	return add_hangar(layout)

/datum/spaceport/proc/add_hangar(datum/map_template/orbital_service/hangar/layout)
	if(expanding || !layout.width || !layout.height)
		return null
	expanding = TRUE
	var/number = length(berths) + 1
	var/shaft = lifts[((number - 1) % length(lifts)) + 1]
	var/label = "Hangar [number] (Lift [shaft])"
	var/datum/map_zone/zone = SSmapping.create_map_zone(label)
	var/datum/virtual_level/site = SSmapping.create_virtual_level(label, list(ZTRAIT_ORBITAL_STATION = TRUE), zone, layout.width + 2, layout.height + 2)
	var/obj/effect/landmark/outpost/elevator/cabin
	var/obj/effect/landmark/outpost/hangar_dock/pad
	if(site)
		site.reserve_margin(1)
		if(layout.load(site.get_unreserved_bottom_left_turf()))
			for(var/obj/effect/landmark/outpost/marker in GLOB.landmarks_list)
				if(!site.is_in_bounds(marker))
					continue
				if(istype(marker, /obj/effect/landmark/outpost/elevator))
					cabin = marker
				else if(istype(marker, /obj/effect/landmark/outpost/hangar_dock))
					pad = marker
				else if(istype(marker, /obj/effect/landmark/outpost/hangar_numbers))
					marker.maptext = MAPTEXT("[number]")
				else if(istype(marker, /obj/effect/landmark/outpost/shaft_number))
					marker.maptext = MAPTEXT("[shaft] -")
	if(!cabin || !pad)
		qdel(zone)
		expanding = FALSE
		return null

	var/turf/dock_turf = locate(pad.x + layout.pad_offset_x, pad.y, pad.z)
	if(!dock_turf || !site.is_in_bounds(dock_turf))
		qdel(zone)
		expanding = FALSE
		return null
	var/obj/docking_port/stationary/hangar/berth = new(dock_turf, layout, site, number)
	berth.name = label
	berth.cabin = cabin
	cabin.shaft = shaft
	if(!cabin.connect_lift(src, berth))
		qdel(berth, force = TRUE)
		qdel(zone)
		expanding = FALSE
		return null
	host.add_docking_port(berth)
	berths += berth
	expanding = FALSE
	return berth

/obj/docking_port/stationary/hangar
	dir = NORTH
	adjust_dock_for_landing = TRUE
	var/datum/virtual_level/site
	var/datum/map_template/orbital_service/hangar/layout
	var/obj/effect/landmark/outpost/elevator/cabin

/obj/docking_port/stationary/hangar/Initialize(mapload, datum/map_template/orbital_service/hangar/template, datum/virtual_level/level, number)
	layout = template
	site = level
	shuttle_id = "spaceport_hangar_[number]"
	width = layout.pad_width
	height = layout.pad_height
	dwidth = 0
	dheight = 0
	return ..()

/// A vacant port may still have people standing in the landing footprint.
/obj/docking_port/stationary/hangar/proc/pad_clear()
	for(var/turf/tile as anything in return_turfs())
		if(locate(/mob/living) in tile)
			return FALSE
	return TRUE
