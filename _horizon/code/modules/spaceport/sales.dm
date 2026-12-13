/obj/machinery/computer/spaceport
	name = "spaceport ship sales"
	desc = "Buy a shuttle and collect it from the indicated hangar lift."
	icon_screen = "shuttle"
	icon_keyboard = "tech_key"

	// This public terminal also works on the unpowered runtime test station.
	use_power = NO_POWER_USE

/obj/machinery/computer/spaceport/ui_interact(mob/living/user)
	var/datum/spaceport/port = SSsupercruise.home_station?.spaceport
	if(!istype(user) || !user.Adjacent(src) || !port)
		return
	var/obj/item/card/id/card = user.get_idcard(TRUE)
	var/datum/bank_account/account = card?.registered_account
	if(!account)
		to_chat(user, span_warning("Present an ID with a linked bank account."))
		return
	var/list/options = list()
	for(var/model in port.prices)
		var/datum/map_template/shuttle/ship = SSmapping.shuttle_templates[model]
		if(ship)
			options["[ship.name] - [port.prices[model]] cr"] = model
	var/choice = tgui_input_list(user, "Available balance: [account.account_balance] cr", name, options)
	if(!choice || tgui_alert(user, "Purchase [choice]?", name, list("Buy", "Cancel")) != "Buy")
		return
	if(QDELETED(src) || QDELETED(user) || QDELETED(port) || !user.Adjacent(src) || !can_interact(user) || user.incapacitated)
		return
	if(QDELETED(card) || user.get_idcard(TRUE) != card || card.registered_account != account)
		to_chat(user, span_warning("ID changed. Purchase cancelled."))
		return
	to_chat(user, span_notice("Checking available hangars..."))
	var/result = port.purchase(account, options[choice])
	to_chat(user, span_notice(result))

/datum/spaceport
	/// Starter ships are priced relative to the crew paycheck.
	var/list/prices = list(
		"mining_box" = 2 * PAYCHECK_CREW,
		"mining_large" = 4 * PAYCHECK_CREW,
		"ship_delta" = 5 * PAYCHECK_CREW,
	)
	var/processing_sale = FALSE

/datum/spaceport/proc/purchase(datum/bank_account/account, model)
	var/cost = prices[model]
	var/datum/map_template/shuttle/ship = SSmapping.shuttle_templates[model]
	if(!cost || !ship || QDELETED(account))
		return "Invalid account or ship."
	if(processing_sale || expanding)
		return "A hangar is being prepared. Please try again shortly."
	if(!account.has_money(cost))
		return "Insufficient funds."
	processing_sale = TRUE
	sale_berth = find_berth(ship.width, ship.height, TRUE)
	var/result = "No suitable hangar is available."
	if(sale_berth)
		result = deliver_ship(ship, account, cost)
	sale_berth = null
	processing_sale = FALSE
	return result

/// Use a private staging area, never the global admin preview or its replacement target.
/datum/spaceport/proc/deliver_ship(datum/map_template/shuttle/ship, datum/bank_account/account, cost)
	var/static/serial = 0
	var/datum/turf_reservation/staging = SSmapping.request_turf_block_reservation(ship.width, ship.height, 1, reservation_type = /datum/turf_reservation/transit)
	if(!staging)
		return "Shuttle staging unavailable. No charge."
	var/turf/origin = staging.bottom_left_turfs[1]
	var/obj/docking_port/mobile/hull
	if(ship.load(origin, centered = FALSE, register = FALSE))
		for(var/turf/tile as anything in ship.get_affected_turfs(origin, centered = FALSE))
			hull = locate() in tile
			if(hull)
				break
	if(!hull)
		qdel(staging)
		return "Shuttle assembly failed. No charge."

	serial++
	hull.shuttle_id = "spaceport_[serial]"
	hull.name = "[ship.name] #[serial]"
	ship.post_load(hull)
	if(QDELETED(account) || QDELETED(sale_berth) || sale_berth.get_docked() || !sale_berth.pad_clear() || !account.adjust_money(-cost, "Spaceport purchase: [hull.name]"))
		hull.jumpToNullSpace()
		qdel(staging)
		return "Could not complete purchase. No charge."

	hull.register()
	hull.mode = SHUTTLE_PREARRIVAL
	var/result = hull.initiate_docking(sale_berth)
	hull.mode = SHUTTLE_IDLE
	if(result != DOCKING_SUCCESS || hull.get_docked() != sale_berth)
		hull.jumpToNullSpace()
		qdel(staging)
		account.adjust_money(cost, "Spaceport refund: [ship.name]")
		return "Docking failed. Payment refunded."

	hull.postregister()
	if(istype(hull, /obj/docking_port/mobile/shiphorizon))
		var/obj/docking_port/mobile/shiphorizon/ship_with_crew = hull
		ship_with_crew.purchaser_account_id = account.account_id
	qdel(staging)
	SSsupercruise.register_placed_shuttle(hull)
	hull.linkup(sale_berth)
	log_econ("[account.account_holder] purchased [hull.name] for [cost] at [sale_berth.name].")
	return "Purchased [hull.name] for [cost] cr. Collect it at [sale_berth.name]."
