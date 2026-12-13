/*
	Map templates
*/

/datum/map_template/outpost
	// Necessary to stop planetary outposts from having space underneath all their turfs.
	// They were being "placed on top", so instead of their baseturf, there was just space underneath.
	// (Interestingly, this is much less of a problem for ruins: PlaceOnTop ignores the top closed turf in the baseturfs stack
	// of the new tile, meaning that placing plating on top of a wall doesn't result in a wall underneath the plating.)
	should_place_on_top = FALSE
	var/outpost_name = "Fallback Outpost"
	var/outpost_administrator = "Fallback Administration"

/datum/map_template/outpost/New()
	. = ..(path = "_maps/_horizon/outpost/[name].dmm")

/datum/map_template/outpost/hangar
	var/dock_width
	var/dock_height

/datum/map_template/outpost/elevator_test
	name = "elevator_test"

/datum/map_template/outpost/elevator_ice
	name = "elevator_ice"

/datum/map_template/outpost/elevator_rock
	name = "elevator_rock"

/*
	Ice Planet
*/
/datum/map_template/outpost/ice
	name = "outpost_ice"
	outpost_name = "Yebiri Sipili"
	outpost_administrator = "Nanotrasen Authorities"

/datum/map_template/outpost/hangar/ice_20x20
	name = "hangar/ice_20x20"
	dock_width = 20
	dock_height = 20

/datum/map_template/outpost/hangar/ice_40x20
	name = "hangar/ice_40x20"
	dock_width = 40
	dock_height = 20

/datum/map_template/outpost/hangar/ice_40x40
	name = "hangar/ice_40x40"
	dock_width = 40
	dock_height = 40

/*
	Rock Planet
*/
/datum/map_template/outpost/rock
	name = "outpost_rock"
	outpost_name = "Agni Trading Post"
	outpost_administrator = "The NGR Bureau Of Development"

/datum/map_template/outpost/hangar/rock_20x20
	name = "hangar/rock_20x20"
	dock_width = 20
	dock_height = 20

/datum/map_template/outpost/hangar/rock_40x20
	name = "hangar/rock_40x20"
	dock_width = 40
	dock_height = 20

/datum/map_template/outpost/hangar/rock_40x40
	name = "hangarrock_40x40"
	dock_width = 40
	dock_height = 40

/*
	Ocean outpost
*/
/datum/map_template/outpost/ocean
	name = "outpost_ocean"
	outpost_name = "Arrowsong Refueling Platform"
	outpost_administrator = "The Arrowsong Executive Council"

/datum/map_template/outpost/hangar/ocean_20x20
	name = "hangar/ocean_20x20"
	dock_width = 20
	dock_height = 20

/datum/map_template/outpost/hangar/ocean_40x20
	name = "hangar/ocean_40x20"
	dock_width = 40
	dock_height = 20

/datum/map_template/outpost/hangar/ocean_40x40
	name = "hangar/ocean_40x40"
	dock_width = 40
	dock_height = 40
