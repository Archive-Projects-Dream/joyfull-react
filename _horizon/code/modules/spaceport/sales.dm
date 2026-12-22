/obj/machinery/computer/spaceport
	name = "spaceport ship sales"
	desc = "Buy a shuttle and collect it from the indicated hangar lift."
	icon_screen = "shuttle"
	icon_keyboard = "tech_key"

	// This public terminal also works on the unpowered runtime test station.
	use_power = NO_POWER_USE

/obj/machinery/computer/spaceport/ui_interact(mob/living/user, datum/tgui/ui)
	if(!istype(user) || !user.Adjacent(src) || !SSsupercruise.home_station?.spaceport)
		return
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "Shipyard", name)
		ui.open()

/obj/machinery/computer/spaceport/ui_assets(mob/user)
	return list(get_asset_datum(/datum/asset/simple/horizon_ship_previews))

/obj/machinery/computer/spaceport/ui_static_data(mob/user)
	var/datum/spaceport/port = SSsupercruise.home_station?.spaceport
	if(!port)
		return list()
	if(!port.catalogue)
		var/list/models = list()
		for(var/model in port.prices)
			var/datum/map_template/shuttle/ship = SSmapping.shuttle_templates[model]
			if(ship)
				var/list/entry = ship.shipyard_data()
				if(!entry)
					log_mapping("Spaceport cannot load deck plan for [model].")
					continue
				entry["cost"] = port.prices[model]
				models += list(entry)
		port.catalogue = models
	return list("models" = port.catalogue)

/obj/machinery/computer/spaceport/ui_data(mob/living/user)
	if(!istype(user))
		return list()
	var/datum/spaceport/port = SSsupercruise.home_station?.spaceport
	var/obj/item/card/id/card = user.get_idcard(TRUE)
	var/datum/bank_account/account = card?.registered_account
	return list(
		"balance" = account?.account_balance,
		"busy" = !port || port.processing_sale || port.expanding,
		"docks" = port?.dock_data(),
		"yours" = port?.owned_docks(account),
	)

/obj/machinery/computer/spaceport/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(. || action != "purchase")
		return
	var/mob/living/user = ui.user
	var/datum/spaceport/port = SSsupercruise.home_station?.spaceport
	if(!istype(user) || !port || !user.Adjacent(src) || !can_interact(user) || user.incapacitated)
		return TRUE
	var/obj/item/card/id/card = user.get_idcard(TRUE)
	var/datum/bank_account/account = card?.registered_account
	if(!account)
		to_chat(user, span_warning("Present an ID with a linked bank account."))
		return TRUE
	var/model = params["model"]
	if(!istext(model) || !port.prices[model])
		return TRUE
	var/datum/map_template/shuttle/ship = SSmapping.shuttle_templates[model]
	var/list/fittings = params["fittings"]
	var/berth_id = params["dock"]
	if(!ship || !ship.valid_fittings(fittings) || (!isnull(berth_id) && !istext(berth_id)))
		return TRUE
	var/price = port.prices[model]
	if(tgui_alert(user, "Purchase [ship.name] for [price] cr from [account.account_holder]'s account?", name, list("Buy", "Cancel")) != "Buy")
		return TRUE
	if(QDELETED(src) || QDELETED(user) || QDELETED(port) || !user.Adjacent(src) || !can_interact(user) || user.incapacitated)
		return TRUE
	if(QDELETED(card) || user.get_idcard(TRUE) != card || card.registered_account != account || price != port.prices[model])
		to_chat(user, span_warning("ID or offer changed. Purchase cancelled."))
		return TRUE
	var/result = port.purchase(account, model, fittings, berth_id)
	if(!QDELETED(user))
		to_chat(user, span_notice(result))
		tgui_alert(user, result, name, list("OK"))
	return TRUE

/datum/spaceport
	/// Starter ships are priced relative to the crew paycheck.
	var/list/prices = list(
		"mining_box" = 2 * PAYCHECK_CREW,
		"mining_large" = 4 * PAYCHECK_CREW,
		"ship_delta" = 5 * PAYCHECK_CREW,
	)
	var/processing_sale = FALSE
	var/list/catalogue

/datum/spaceport/proc/purchase(datum/bank_account/account, model, list/fittings, berth_id)
	if(!istext(model) || (!isnull(berth_id) && !istext(berth_id)))
		return "Invalid order."
	var/cost = prices[model]
	var/datum/map_template/shuttle/ship = SSmapping.shuttle_templates[model]
	if(!cost || !ship || QDELETED(account))
		return "Invalid account or ship."
	if(!ship.valid_fittings(fittings))
		return "Invalid compartment selection."
	if(processing_sale || expanding)
		return "A hangar is being prepared. Please try again shortly."
	if(!account.has_money(cost))
		return "Insufficient funds."
	processing_sale = TRUE
	if(isnull(berth_id))
		sale_berth = find_berth(ship.width, ship.height, TRUE)
	else
		// A specific lift was requested. Never silently reroute a stale selection.
		for(var/obj/docking_port/stationary/hangar/berth as anything in berths)
			if(REF(berth) != berth_id)
				continue
			if(berth.layout.fits(ship.width, ship.height) && !berth.is_adjusting_now && host.can_use_berth(berth) && berth.pad_clear())
				sale_berth = berth
			break
	var/result = "No suitable hangar is available."
	if(sale_berth)
		result = deliver_ship(ship, account, cost, fittings)
	sale_berth = null
	processing_sale = FALSE
	return result

/// Use a private staging area, never the global admin preview or its replacement target.
/datum/spaceport/proc/deliver_ship(datum/map_template/shuttle/ship, datum/bank_account/account, cost, list/fittings)
	var/static/serial = 0
	if(length(ship.compartments))
		var/datum/map_template/shuttle/horizon/order = new ship.type()
		order.prepare_order(fittings)
		ship = order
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

	if(ship.assembly_failed)
		hull.jumpToNullSpace()
		qdel(staging)
		return "Compartment assembly failed. No charge."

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
	qdel(staging)
	SSsupercruise.register_placed_shuttle(hull)
	var/datum/orbital_object/shuttle/orbital_ship = SSsupercruise.orbital_shuttles_by_port[hull]
	orbital_ship?.setup_crew(ship, account)
	hull.linkup(sale_berth)
	log_econ("[account.account_holder] purchased [hull.name] for [cost] at [sale_berth.name].")
	return "Purchased [hull.name] for [cost] cr. Collect it at [sale_berth.name]."
