// [HORIZON-ADD] Dock terminal ship claims.
// Shiptest-style join flow: a new player can take command of a crewed ship class
// straight from the dock terminal, free of charge. Hangar space and one claim
// per player per round are the limits. Bigger spending stays at the paid
// shipyard sales console (see sales.dm).

/datum/spaceport
	/// ckeys that already claimed a ship this round.
	var/list/claimed = list()

/// Every crewed Horizon ship class the dock terminal can hand out.
/datum/spaceport/proc/claimable_models()
	var/list/models = list()
	for(var/model in SSmapping.shuttle_templates)
		var/datum/map_template/shuttle/horizon/ship = SSmapping.shuttle_templates[model]
		if(istype(ship) && length(ship.job_slots))
			models[model] = ship
	return models

/// Whether the port can take a ship of this size right now (growth included).
/datum/spaceport/proc/can_take(width, height)
	return !!layout_for(width, height)

/// Hand a crewed ship to a joining player. Returns the orbital ship on success.
/datum/spaceport/proc/claim(ckey, model)
	if(!istext(model) || claimed[ckey] || processing_sale || expanding)
		return null
	var/datum/map_template/shuttle/horizon/ship = SSmapping.shuttle_templates[model]
	if(!istype(ship) || !length(ship.job_slots))
		return null
	processing_sale = TRUE
	sale_berth = find_berth(ship.width, ship.height, TRUE)
	var/datum/orbital_object/shuttle/orbital_ship
	if(sale_berth)
		orbital_ship = deliver_ship(ship, null, 0, null)
	sale_berth = null
	processing_sale = FALSE
	if(orbital_ship)
		claimed[ckey] = model
		// The new owner starts recruiting right away; the cryo console can pause it.
		orbital_ship.joining_allowed = TRUE
	return orbital_ship

/// Dock terminal cards for the claimable ship classes.
/datum/latejoin_menu/proc/claimable_ships(mob/dead/new_player/owner)
	var/datum/spaceport/port = SSsupercruise.home_station?.spaceport
	var/list/cards = list()
	var/list/models = port?.claimable_models()
	for(var/model in models)
		var/datum/map_template/shuttle/horizon/ship = models[model]
		var/crew = 0
		for(var/title in ship.job_slots)
			var/list/spec = ship.job_slots[title]
			crew += isnum(spec["slots"]) ? spec["slots"] : 0
		cards += list(list(
			"id" = model,
			"name" = ship.name,
			"desc" = ship.description,
			"crew" = crew,
			"width" = ship.width,
			"height" = ship.height,
			"claimed" = !!port.claimed[owner?.ckey],
			"available" = port.can_take(ship.width, ship.height),
		))
	return cards
