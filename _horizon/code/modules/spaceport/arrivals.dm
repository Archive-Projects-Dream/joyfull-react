/// Only replace an ordinary human arrival. Special job spawn points remain authoritative.
/datum/latejoin_menu/proc/uses_outpost(rank)
	var/list/arrivals = GLOB.jobspawn_overrides[rank]
	return SSsupercruise.home_station?.spaceport && length(arrivals) && istype(arrivals[1], /obj/effect/landmark/outpost/arrival)

/// Eligible jobs are calculated once per player by the regular late-join menu.
/datum/latejoin_menu/proc/recruiting_ships(list/eligible_jobs)
	var/list/ships = list()
	for(var/obj/docking_port/mobile/shiphorizon/port in SSsupercruise.orbital_shuttles_by_port)
		var/datum/orbital_object/shuttle/ship = SSsupercruise.orbital_shuttles_by_port[port]
		if(!ship.joining_allowed || ship.is_docking)
			continue
		var/list/roles = list()
		for(var/title in ship.job_slots)
			var/datum/ship_crew_role/role = ship.job_slots[title]
			if(!eligible_jobs[role.base_job] || !uses_outpost(role.base_job) || !role.available_pod())
				continue
			roles += list(list(
				"name" = title,
				"job" = role.base_job,
				"slots" = role.slots,
				"officer" = role.officer,
			))
		if(length(roles))
			var/obj/docking_port/stationary/hangar/berth = port.get_docked()
			ships += list(list(
				"id" = REF(ship),
				"name" = port.name,
				"memo" = ship.memo,
				"dock" = istype(berth) ? berth.name : null,
				"roles" = roles,
			))
	return ships

/// Resolve against the live registry. Never take a base job, outfit or pod from the client.
/datum/latejoin_menu/proc/resolve_crew_role(ship_id, title)
	if(!istext(ship_id) || !istext(title))
		return null
	for(var/obj/docking_port/mobile/shiphorizon/port in SSsupercruise.orbital_shuttles_by_port)
		var/datum/orbital_object/shuttle/ship = SSsupercruise.orbital_shuttles_by_port[port]
		if(REF(ship) != ship_id || !ship.job_slots)
			continue
		var/datum/ship_crew_role/role = ship.job_slots[title]
		if(role && uses_outpost(role.base_job) && role.available_pod())
			return role
		return null

/// Keep the same destination order when TGUI is unavailable (Ctrl + Join).
/datum/latejoin_menu/proc/fallback_destination(mob/dead/new_player/user)
	var/list/eligible_jobs = list()
	for(var/datum/job/job as anything in SSjob.joinable_occupations)
		if(user.IsJobUnavailable(job.title, latejoin = TRUE) == JOB_AVAILABLE)
			eligible_jobs[job.title] = TRUE
	var/list/options = list("Outpost", "Other jobs")
	for(var/list/ship as anything in recruiting_ships(eligible_jobs))
		options["[length(options) - 1]. [ship["name"]]"] = ship
	var/choice = input(user, "Choose a destination", "Dock terminal") as null|anything in options
	if(choice == "Other jobs")
		return FALSE
	if(choice == "Outpost")
		user.AttemptLateSpawn(JOB_ASSISTANT)
	else if(choice)
		var/list/ship = options[choice]
		var/list/titles = list()
		for(var/list/role as anything in ship["roles"])
			titles += role["name"]
		var/title = input(user, "Choose a role", ship["name"]) as null|anything in titles
		if(title)
			var/datum/ship_crew_role/selected = resolve_crew_role(ship["id"], title)
			if(selected)
				user.AttemptLateSpawn(selected.base_job, selected)
			else
				to_chat(user, span_warning("This ship is no longer accepting that role."))
	return TRUE

/datum/spaceport/proc/dock_data()
	var/list/docks = list()
	for(var/obj/docking_port/stationary/hangar/berth as anything in berths)
		var/obj/docking_port/mobile/hull = berth.get_docked()
		docks += list(list(
			"id" = REF(berth),
			"name" = berth.name,
			"width" = berth.layout.pad_width,
			"height" = berth.layout.pad_height,
			"ship" = hull?.name,
			"available" = !berth.is_adjusting_now && host.can_use_berth(berth),
		))
	return docks

/// Where are my ships? The terminal answers with hangars the account's
/// vessels currently occupy, so a purchase never ends in a guessing game.
/datum/spaceport/proc/owned_docks(datum/bank_account/account)
	if(!account?.account_id)
		return list()
	var/list/owned = list()
	for(var/obj/docking_port/stationary/hangar/berth as anything in berths)
		var/obj/docking_port/mobile/hull = berth.get_docked()
		var/datum/orbital_object/shuttle/ship = SSsupercruise.orbital_shuttles_by_port[hull]
		if(!QDELETED(ship) && ship.shuttle_port == hull && ship.purchaser_account_id == account.account_id)
			owned += list(list(
				"name" = berth.name,
				"ship" = hull.name,
				"lift" = berth.cabin?.shaft,
			))
	return owned
