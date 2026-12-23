#define OUTPOST_TRADE_MAX_PACKS 10
#define OUTPOST_TRADE_SCAN_LIMIT 1024
/// CMSS13's ASRS elevator flicks: 21 frames at one tick each, per descent or ascent.
#define OUTPOST_TRADE_LIFT_TIME (2.1 SECONDS)
/// Adapted from CMSS13's 70-tick "away" pause: settle the sale below, load orders, then raise.
#define OUTPOST_TRADE_LIFT_HOLD (1.5 SECONDS)
/// The diagonal the cargo mirror slides along, matching the slope on the sprite (CMSS13).
#define OUTPOST_TRADE_LIFT_SLOPE_X 160
#define OUTPOST_TRADE_LIFT_SLOPE_Y -80

/// Shared rules for the outpost's terminals. Mappers can select a faction-specific profile
/// without changing transaction handling or the physical checkout machines.
/datum/outpost_trade_market_profile
	/// Match the existing cardboard-crate export value so free packaging cannot be resold through cargo.
	var/packaging_fee = CARGO_CRATE_VALUE / 5
	var/list/catalogue_packs = list(
		/datum/supply_pack/goody/ready_donk,
		/datum/supply_pack/goody/mothic_rations,
		/datum/supply_pack/goody/firstaid_single,
		/datum/supply_pack/goody/firstaidbruises_single,
		/datum/supply_pack/goody/firstaidburns_single,
		/datum/supply_pack/goody/bandagebox_singlepack,
		/datum/supply_pack/goody/medipen_twopak,
		/datum/supply_pack/goody/toolbox,
		/datum/supply_pack/emergency/internals,
		/datum/supply_pack/engineering/power,
		/datum/supply_pack/engineering/inducers,
		/datum/supply_pack/materials/cardboard50,
		/datum/supply_pack/materials/plastic50,
		/datum/supply_pack/materials/wood50,
		/datum/supply_pack/service/survivalknives,
	)
	var/list/catalogue_materials = list(/datum/material/iron, /datum/material/glass)
	var/list/export_markets = list(EXPORT_MARKET_STATION)
	/// Materials are market offers, not supply packs; keep their display metadata separate.
	var/list/material_subcategories = list(
		/datum/material/iron = "Metals",
		/datum/material/glass = "Glass",
	)

/datum/outpost_trade_market_profile/proc/catalogue_entry(offer, name, description, group, subcategory = "")
	return list(
		"id" = "[offer]",
		"name" = name,
		"description" = description,
		"group" = group,
		"subcategory" = subcategory,
	)

/// Only public, compatible supply packs can be combined in one crate.
/datum/outpost_trade_market_profile/proc/supply_pack(pack_id)
	if(!(pack_id in catalogue_packs))
		return null
	var/datum/supply_pack/pack = SSshuttle.supply_packs[pack_id]
	if(!pack || !length(pack.contains) || pack.access || pack.access_any || pack.access_view || (pack.order_flags & ~ORDER_GOODY))
		return null
	return pack

/datum/outpost_trade_market_profile/proc/offer_price(offer, datum/bank_account/account)
	var/datum/supply_pack/pack = supply_pack(offer)
	if(pack)
		var/modifier = (pack.order_flags & ORDER_GOODY) ? account?.goody_order_cost_modifier : account?.private_order_cost_modifier
		return round(pack.get_cost() * (modifier || 1))
	if(offer in catalogue_materials)
		return round(SSstock_market.materials_prices[offer] * MAX_STACK_SIZE * SSeconomy.pack_price_modifier * (account?.private_order_cost_modifier || 1))
	return 0

/datum/outpost_trade_market_profile/proc/offer_stock(offer)
	if(offer in catalogue_materials)
		return min(OUTPOST_TRADE_MAX_PACKS, FLOOR(SSstock_market.materials_quantity[offer] / MAX_STACK_SIZE, 1))
	return supply_pack(offer) ? OUTPOST_TRADE_MAX_PACKS : 0

/datum/outpost_trade_market_profile/proc/fill_material_order(obj/structure/closet/crate/crate, list/materials, datum/bank_account/account, total_price)
	var/datum/supply_pack/custom/minerals/material_pack = new(account.account_holder, total_price, materials)
	material_pack.adjust_market()
	material_pack.fill(crate)
	qdel(material_pack)

/// Ported from CMSS13's ASRS supply elevator (code/game/objects/effects/elevator.dm
/// and the cycle in code/modules/shuttles/shuttle_supply.dm, AGPLv3). Four copies
/// anchor at the shaft's corner tiles — so the whole plate never vanishes behind a
/// single opaque obstacle — and share one inset-blended animation overlay carrying
/// the cargo mirror, which slides along the sprite's diagonal slope while the
/// plate lowers or raises. The effect idles in nullspace, like CMSS13's elevator
/// hidden behind the raised shuttle floor.
/obj/effect/elevator
	name = "\proper empty space"
	desc = "There seems to be an awful lot of machinery down below..."
	icon = '_horizon/icons/effects/160x160.dmi'
	icon_state = "supply_elevator_lowered"
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	resistance_flags = INDESTRUCTIBLE
	appearance_flags = KEEP_TOGETHER
	// CMSS13 keeps the effect just above the turfs; joyfull's floor cutouts live on FLOOR_PLANE.
	layer = HIGH_TURF_LAYER
	plane = FLOOR_PLANE

/// The cargo mirror: inset-blended so the sliding cargo clips to the plate art.
/obj/effect/elevator/animation_overlay
	blend_mode = BLEND_INSET_OVERLAY
	appearance_flags = KEEP_TOGETHER

/// Persistent mapping marker underneath the visible loading-pad decal.
/obj/effect/outpost_trade_pad
	name = "cargo sales pad marker"
	icon = null
	invisibility = INVISIBILITY_ABSTRACT
	anchored = TRUE

/// The outpost's combined trade terminal, run exactly like CMSS13's ASRS elevator:
/// the mapped 3x2 loading pad in front is a freight lift. One dispatch lowers the
/// platform with whatever is staged on it, settles the accepted sale below, loads
/// any ordered crate and raises everything back onto the pad.
/obj/machinery/computer/outpost_trade
	parent_type = /obj/machinery/computer/cargo
	can_send = FALSE
	can_approve_requests = FALSE
	stationcargo = FALSE
	self_paid = TRUE
	use_power = NO_POWER_USE
	generate_map_preview = FALSE
	icon_keyboard = "tech_key"
	name = "outpost trade terminal"
	desc = "Order supplies and sell cargo: stack it on the marked pad tiles in front, scan, then dispatch the freight elevator."
	icon_screen = "supply"
	/// The parent cargo computer's ui_interact opens this interface for us.
	interface_type = "OutpostTrade"
	var/market_profile_type = /datum/outpost_trade_market_profile
	var/datum/outpost_trade_market_profile/market_profile
	var/status_report = "Ready for dispatch."
	var/quote_version = 0
	var/quote_account_id
	var/list/quote
	/// Payout of the most recent completed sale, shown post-factum instead of a confirmation step.
	var/last_sale_value
	var/last_sale_account_id
	var/last_order_number
	var/last_order_account_id
	/// Locks quotes and orders while the platform is moving.
	var/cycling = FALSE
	var/obj/effect/elevator/lift_SW
	var/obj/effect/elevator/lift_SE
	var/obj/effect/elevator/lift_NW
	var/obj/effect/elevator/lift_NE
	var/obj/effect/elevator/animation_overlay/lift_animation
	/// Cargo riding the platform: object -> list("loc", "pixel_x", "pixel_y") for landing.
	var/list/lift_hold = list()

/obj/machinery/computer/outpost_trade/Initialize(mapload)
	. = ..()
	if(!ispath(market_profile_type, /datum/outpost_trade_market_profile))
		log_mapping("Invalid trade market profile on [src] at [AREACOORD(src)].")
		return
	market_profile = new market_profile_type
	lift_animation = new()
	lift_SW = new()
	lift_SE = new()
	lift_NW = new()
	lift_NE = new()
	// The four corners align onto one 160x160 plate: the 5x5 art anchors on the
	// pad's north-west tile with a (-32,-64) shift, so every other corner pulls
	// its own tile back onto that same origin, as CMSS13's -128 shifts do.
	for(var/obj/effect/elevator/corner in list(lift_SW, lift_SE, lift_NW, lift_NE))
		corner.vis_contents += lift_animation
	lift_SW.pixel_x = -32
	lift_SW.pixel_y = -32
	lift_SE.pixel_x = -96
	lift_SE.pixel_y = -32
	lift_NW.pixel_x = -32
	lift_NW.pixel_y = -64
	lift_NE.pixel_x = -96
	lift_NE.pixel_y = -64

/obj/machinery/computer/outpost_trade/Destroy()
	// Never strand paid cargo in the hidden hold if the terminal breaks mid-cycle.
	for(var/obj/cargo as anything in lift_hold)
		if(QDELETED(cargo))
			continue
		var/list/state = lift_hold[cargo]
		cargo.forceMove(state["loc"])
		cargo.pixel_x = state["pixel_x"]
		cargo.pixel_y = state["pixel_y"]
	lift_hold.Cut()
	quote = null
	QDEL_NULL(market_profile)
	QDEL_NULL(lift_animation)
	QDEL_NULL(lift_SW)
	QDEL_NULL(lift_SE)
	QDEL_NULL(lift_NW)
	QDEL_NULL(lift_NE)
	return ..()

/obj/machinery/computer/outpost_trade/proc/can_trade(mob/living/user)
	return istype(user) && market_profile && anchored && is_operational && user.Adjacent(src) && !user.incapacitated && can_interact(user)

/// The shaft is a permanent fixture: its raised plate art covers the pad even at
/// rest, so the loading area reads as a real freight platform from the start.
/obj/machinery/computer/outpost_trade/proc/place_lift()
	var/list/pad = pad_turfs()
	if(length(pad) != 6 || !lift_SW || !lift_SE || !lift_NW || !lift_NE)
		return
	var/list/corners = lift_corner_turfs(pad)
	lift_SW.forceMove(corners["sw"])
	lift_SE.forceMove(corners["se"])
	lift_NW.forceMove(corners["nw"])
	lift_NE.forceMove(corners["ne"])
	set_lift_state("supply_elevator_raised")

/obj/machinery/computer/outpost_trade/post_machine_initialize()
	. = ..()
	place_lift()

/// The four corner tiles of the 5x5 plate art plus its north-west anchor tile.
/obj/machinery/computer/outpost_trade/proc/lift_corner_turfs(list/pad)
	var/turf/northwest = pad[1]
	var/min_x = northwest.x
	var/max_x = northwest.x
	var/min_y = northwest.y
	var/max_y = northwest.y
	for(var/turf/tile as anything in pad)
		min_x = min(min_x, tile.x)
		max_x = max(max_x, tile.x)
		min_y = min(min_y, tile.y)
		max_y = max(max_y, tile.y)
	return list(
		"sw" = locate(min_x, min_y, northwest.z),
		"se" = locate(max_x, min_y, northwest.z),
		"nw" = locate(min_x, max_y, northwest.z),
		"ne" = locate(max_x, max_y, northwest.z),
		"northwest" = northwest,
	)

/obj/machinery/computer/outpost_trade/proc/personal_account(mob/living/user)
	if(!istype(user))
		return null
	var/obj/item/card/id/card = user.get_idcard(TRUE)
	if(!card || IS_DEPARTMENTAL_CARD(card) || QDELETED(card.registered_account))
		return null
	return card.registered_account

// This terminal reads the operator's worn/held ID; it must not retain inserted cards.
/obj/machinery/computer/outpost_trade/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	return NONE

/obj/machinery/computer/outpost_trade/ui_static_data(mob/user)
	. = ..()
	var/list/materials = list()
	for(var/datum/material/material as anything in market_profile.catalogue_materials)
		materials += list(market_profile.catalogue_entry(material, "[MAX_STACK_SIZE] [initial(material.name)] sheets", "One full stack from the materials market.", "Materials", market_profile.material_subcategories[material]))
	.["materials"] = materials
	.["max_packs"] = OUTPOST_TRADE_MAX_PACKS

/// Restrict the existing cargo catalogue to this market; the asset and grouping remain shared.
/obj/machinery/computer/outpost_trade/get_packs_data_by_group(datum/asset/json/cargo_catalogue/catalogue)
	var/list/groups = list()
	for(var/pack_id in market_profile.catalogue_packs)
		var/datum/supply_pack/pack = market_profile.supply_pack(pack_id)
		if(!pack)
			continue
		var/index = catalogue.pack_indices[pack]
		if(isnull(index))
			catalogue.needs_build = TRUE
			continue
		if(!groups[pack.group])
			groups[pack.group] = list()
		groups[pack.group] += list(index, pack.get_cost())
	return groups

/obj/machinery/computer/outpost_trade/ui_data(mob/living/user)
	. = ..()
	var/datum/bank_account/account = personal_account(user)
	.["account"] = account?.account_holder
	.["account_id"] = account?.account_id
	.["balance"] = account?.account_balance
	var/list/offers = list()
	for(var/offer in market_profile.catalogue_packs + market_profile.catalogue_materials)
		var/price = market_profile.offer_price(offer, account)
		if(price > 0)
			offers["[offer]"] = list("price" = price, "stock" = market_profile.offer_stock(offer))
	.["offers"] = offers
	.["max_order"] = OUTPOST_TRADE_MAX_PACKS
	.["goody_order_cost_modifier"] = account?.goody_order_cost_modifier || 1
	.["private_order_cost_modifier"] = account?.private_order_cost_modifier || 1
	.["packaging_fee"] = market_profile.packaging_fee
	.["version"] = quote_version
	.["last_order"] = account && account.account_id == last_order_account_id ? last_order_number : null
	.["last_sale"] = account && account.account_id == last_sale_account_id ? last_sale_value : null
	.["pad"] = length(pad_turfs()) == 6
	.["cycling"] = cycling
	.["status_report"] = status_report
	if(account && account.account_id == quote_account_id && quote)
		.["rows"] = quote["rows"]
		.["sale_total"] = quote["total"]
		.["rejected"] = quote["rejected"]
		.["has_quote"] = TRUE

/obj/machinery/computer/outpost_trade/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	// Local checkout must never dispatch shuttle or departmental-account actions:
	// gate our own verbs before the cargo parent can run its switch on them.
	if(!(action in list("recalc", "dispatch")))
		return TRUE
	. = ..()
	if(.)
		return
	var/mob/living/user = ui.user
	if(!can_trade(user))
		return TRUE
	var/datum/bank_account/account = personal_account(user)
	if(!account || params["account_id"] != account.account_id)
		return TRUE
	if(cycling)
		to_chat(user, span_warning("The elevator is in transit. Wait for it to return."))
		return TRUE
	if(action == "recalc")
		quote = build_quote()
		quote_account_id = account.account_id
		quote_version++
		if(!quote)
			to_chat(user, span_warning("Unable to appraise the cargo. Verify the loading pad or split large shipments."))
		return TRUE
	// One dispatch sells the accepted batch and raises the ordered crate in a single cycle.
	var/list/cart = params["cart"]
	if(quote && (params["version"] != quote_version || account.account_id != quote_account_id))
		to_chat(user, span_warning("Scan the cargo again before sending."))
		return TRUE
	status_report = dispatch(account, cart, params["total"])
	to_chat(user, span_notice(status_report))
	return TRUE

/obj/machinery/computer/outpost_trade/proc/pad_turfs()
	var/list/tiles = list()
	var/turf/center = get_turf(src)
	for(var/depth in 1 to 2)
		center = get_step(center, dir)
		tiles += list(center, get_step(center, turn(dir, 90)), get_step(center, turn(dir, -90)))
	for(var/turf/tile as anything in tiles)
		if(!isfloorturf(tile) || get_area(tile) != get_area(src) || !(locate(/obj/effect/outpost_trade_pad) in tile))
			return list()
	return tiles

/// Bounded traversal also detects mobs hidden inside nested storage.
/obj/machinery/computer/outpost_trade/proc/unsafe_cargo(atom/root)
	var/list/pending = list(root)
	var/index = 0
	while(index < length(pending))
		if(length(pending) > OUTPOST_TRADE_SCAN_LIMIT)
			return TRUE
		var/atom/entry = pending[++index]
		if(ismob(entry))
			return TRUE
		for(var/atom/movable/child in entry)
			pending += child
	return FALSE

/obj/machinery/computer/outpost_trade/proc/find_export(obj/item/stack/item)
	if(QDELETED(item) || !item.amount || item.anchored || item.contents.len || (item.flags_1 & (HOLOGRAM_1 | ADMIN_SPAWNED_1)) || item.GetComponent(/datum/component/pricetag))
		return null
	for(var/datum/export/export as anything in GLOB.exports_list)
		if((istype(export, /datum/export/material) || istype(export, /datum/export/stack)) && export.scannable && export.applies_to(item, TRUE, market_profile.export_markets))
			return export
	return null

/// Scan only floor cargo and accessible containers. Never traverse mobs, equipped items or locked storage.
/obj/machinery/computer/outpost_trade/proc/build_quote()
	var/list/pad = pad_turfs()
	if(length(pad) != 6)
		return null
	var/list/pending = list()
	for(var/turf/tile as anything in pad)
		for(var/obj/cargo in tile)
			if(!cargo.anchored && (isitem(cargo) || istype(cargo, /obj/structure/closet/crate) || istype(cargo, /obj/structure/ore_box)))
				if(unsafe_cargo(cargo))
					return null
				pending += cargo
	var/list/roots = list()
	for(var/obj/root as anything in pending)
		roots[WEAKREF(root)] = WEAKREF(root.loc)
	var/list/entries = list()
	var/list/rows = list()
	var/rejected = 0
	var/total = 0
	var/index = 0
	while(index < length(pending))
		if(length(pending) > OUTPOST_TRADE_SCAN_LIMIT)
			return null
		var/obj/cargo = pending[++index]
		if(QDELETED(cargo))
			continue
		if(cargo.anchored || cargo.GetComponent(/datum/component/locked_to_account) || (cargo.flags_1 & (HOLOGRAM_1 | ADMIN_SPAWNED_1)))
			rejected++
			continue
		if(istype(cargo, /obj/structure/closet/crate))
			var/obj/structure/closet/crate/crate = cargo
			if(crate.locked || crate.welded || crate.GetComponent(/datum/component/locked_to_account))
				rejected++
				continue
		else if(cargo.atom_storage?.locked)
			rejected++
			continue
		if(istype(cargo, /obj/structure/closet/crate) || istype(cargo, /obj/structure/ore_box) || cargo.atom_storage)
			for(var/obj/contained in cargo)
				pending += contained
			continue
		var/obj/item/stack/item = cargo
		var/datum/export/export = istype(item) ? find_export(item) : null
		var/price = export?.get_cost(item, TRUE)
		if(!price || price <= 0)
			rejected++
			continue
		entries[WEAKREF(item)] = list("export" = export, "price" = price, "amount" = item.amount, "location" = WEAKREF(item.loc))
		var/row_key = "[item.type]"
		var/list/row = rows[row_key]
		if(!row)
			row = list("name" = item.singular_name || item.name, "quantity" = 0, "price" = 0)
			rows[row_key] = row
		row["quantity"] += item.amount
		row["price"] += price
		total += price
	var/list/summary = list()
	for(var/key in rows)
		summary += list(rows[key])
	return list("entries" = entries, "roots" = roots, "rows" = summary, "total" = total, "rejected" = rejected)

/obj/machinery/computer/outpost_trade/proc/quotes_match(list/old_quote, list/new_quote)
	if(!old_quote || !new_quote || old_quote["total"] != new_quote["total"] || old_quote["rejected"] != new_quote["rejected"])
		return FALSE
	var/list/old_roots = old_quote["roots"]
	var/list/new_roots = new_quote["roots"]
	if(length(old_roots) != length(new_roots))
		return FALSE
	for(var/root in old_roots)
		if(old_roots[root] != new_roots[root])
			return FALSE
	var/list/old_entries = old_quote["entries"]
	var/list/new_entries = new_quote["entries"]
	if(length(old_entries) != length(new_entries))
		return FALSE
	for(var/item in old_entries)
		var/list/old_entry = old_entries[item]
		var/list/new_entry = new_entries[item]
		if(!new_entry || old_entry["export"] != new_entry["export"] || old_entry["price"] != new_entry["price"] || old_entry["amount"] != new_entry["amount"] || old_entry["location"] != new_entry["location"])
			return FALSE
	return TRUE

/// Build and charge one private order crate. The crate waits in the hidden hold
/// until the elevator is down, then loads, exactly like CMSS13's buy() at the bottom.
/obj/machinery/computer/outpost_trade/proc/prepare_order(datum/bank_account/account, list/cart, quoted_total)
	if(QDELETED(account) || !market_profile || !islist(cart) || !length(cart) || length(cart) > OUTPOST_TRADE_MAX_PACKS)
		return list("error" = "Invalid order.")
	var/total_count = 0
	var/total_price = market_profile.packaging_fee
	var/list/packs = list()
	var/list/materials = list()
	for(var/id in cart)
		if(!istext(id))
			return list("error" = "Invalid product.")
		var/quantity = cart[id]
		if(!isnum(quantity) || quantity != round(quantity) || quantity < 1 || quantity > OUTPOST_TRADE_MAX_PACKS)
			return list("error" = "Invalid quantity.")
		var/offer = text2path(id)
		var/price = market_profile.offer_price(offer, account)
		if("[offer]" != id || price <= 0 || quantity > market_profile.offer_stock(offer))
			return list("error" = "Product availability changed. Review the cart.")
		total_count += quantity
		total_price += price * quantity
		if(offer in market_profile.catalogue_materials)
			var/datum/material/material = offer
			materials[initial(material.sheet_type)] = quantity * MAX_STACK_SIZE
		else
			packs[market_profile.supply_pack(offer)] = quantity
	if(total_count > OUTPOST_TRADE_MAX_PACKS || total_price <= 0 || total_price != quoted_total)
		return list("error" = "Order or price changed. Review the cart.")
	if(!account.has_money(total_price))
		return list("error" = "Insufficient funds.")
	if(!account.adjust_money(-total_price, "Outpost supply order"))
		return list("error" = "Insufficient funds.")
	var/order_number = SSshuttle.order_number++
	// Cardboard shipping has a modest export value, including when a single small good is ordered.
	var/obj/structure/closet/crate/cardboard/crate = new
	crate.name = "supply order #[order_number] - [account.account_holder]"
	crate.AddComponent(/datum/component/locked_to_account, account)
	if(length(materials))
		market_profile.fill_material_order(crate, materials, account, total_price)
	for(var/datum/supply_pack/pack as anything in packs)
		for(var/count in 1 to packs[pack])
			pack.fill(crate)
	last_order_number = order_number
	last_order_account_id = account.account_id
	log_econ("[account.account_holder] purchased outpost order #[order_number] for [total_price] credits.")
	return list("crate" = crate)

/// One action runs the whole CMSS13 cycle: re-verify the batch, charge the order,
/// then lower the platform with the staged cargo, settle the sale below and raise
/// the ordered crate back onto the pad.
/obj/machinery/computer/outpost_trade/proc/dispatch(datum/bank_account/account, list/cart, quoted_total, speed = 1)
	if(QDELETED(account) || !market_profile)
		return "Invalid order."
	if(cycling)
		return "The elevator is already in transit."
	var/list/pad = pad_turfs()
	if(length(pad) != 6)
		return "The loading pad is unavailable."
	// CMSS13's forbidden_atoms_check: never lower the platform with living crew on it.
	for(var/turf/tile as anything in pad)
		if(locate(/mob/living) in tile)
			playsound(src, 'sound/machines/buzz/buzz-two.ogg', 50, FALSE)
			return "Clear the loading pad before dispatching."
	var/list/current = build_quote()
	if(!current)
		return "Unable to appraise the cargo. Verify the loading pad or split large shipments."
	// A sale only ships with this account's fresh, still-matching quote; everything
	// staged on the pad rides the platform down regardless, as on the ASRS lift.
	var/list/sale_entries = list()
	if(quote)
		if(account.account_id != quote_account_id)
			return "Scan the cargo with your ID first."
		if(!quotes_match(quote, current))
			quote = current
			quote_version++
			return "Cargo or market price changed. Review the updated quote."
		sale_entries = current["entries"]
	if(!length(cart) && !length(sale_entries))
		return "There is nothing to send."
	var/obj/structure/closet/crate/cardboard/order_crate
	if(length(cart))
		var/list/order = prepare_order(account, cart, quoted_total)
		if(order["error"])
			return order["error"]
		order_crate = order["crate"]
		lift_hold[order_crate] = list("loc" = pad[1], "pixel_x" = order_crate.pixel_x, "pixel_y" = order_crate.pixel_y)
	quote = null
	quote_version++
	if(speed)
		INVOKE_ASYNC(src, PROC_REF(run_elevator_cycle), account, sale_entries, order_crate, speed)
	else
		run_elevator_cycle(account, sale_entries, order_crate, 0)
	return "Dispatched. Watch the loading pad: the elevator is leaving."

/// The CMSS13 supply-elevator cycle, adapted to the outpost's 3x2 pad: lower with
/// the staged cargo, settle the accepted sale below, load the order, raise everything.
/obj/machinery/computer/outpost_trade/proc/run_elevator_cycle(datum/bank_account/account, list/sale_entries, obj/structure/closet/crate/cardboard/order_crate, speed)
	if(QDELETED(src))
		return
	cycling = TRUE
	var/list/pad = pad_turfs()
	if(length(pad) != 6)
		// The pad broke between validation and the cycle: hand the paid crate straight back.
		land_batch()
		cycling = FALSE
		status_report = "The loading pad is unavailable; the order was returned to the pad."
		return
	var/list/corners = lift_corner_turfs(pad)
	var/turf/northwest = corners["northwest"]
	playsound(pad[1], 'sound/machines/asrs_lowering.ogg', 50, FALSE)
	// The four corner effects anchor the shaft and play the 21-frame descent.
	lift_SW.forceMove(corners["sw"])
	lift_SE.forceMove(corners["se"])
	lift_NW.forceMove(corners["nw"])
	lift_NE.forceMove(corners["ne"])
	set_lift_state("supply_elevator_lowering")
	take_batch(pad, northwest)
	lift_animation.pixel_x = 0
	lift_animation.pixel_y = 0
	animate(lift_animation, pixel_x = OUTPOST_TRADE_LIFT_SLOPE_X, pixel_y = OUTPOST_TRADE_LIFT_SLOPE_Y, time = 2 SECONDS * speed)
	sleep(OUTPOST_TRADE_LIFT_TIME * speed)
	if(QDELETED(src))
		return
	set_lift_state("supply_elevator_lowered")
	// handle_sell, CMSS13-style: the accepted exports settle once they arrive below.
	var/payout = settle_sale(account, sale_entries)
	sleep(OUTPOST_TRADE_LIFT_HOLD * speed)
	if(QDELETED(src))
		return
	// buy(), CMSS13-style: the ordered crate loads while the platform is below.
	if(!QDELETED(order_crate))
		load_order(order_crate, pad[1], northwest)
	playsound(pad[1], 'sound/machines/asrs_raising.ogg', 50, FALSE)
	set_lift_state("supply_elevator_raising")
	animate(lift_animation, pixel_x = 0, pixel_y = 0, time = 2 SECONDS * speed)
	sleep(OUTPOST_TRADE_LIFT_TIME * speed)
	if(QDELETED(src))
		return
	// The platform docks raised: hand the riders back onto the pad; the plate stays.
	set_lift_state("supply_elevator_raised")
	land_batch()
	sleep(5 * speed)
	if(QDELETED(src))
		return
	cycling = FALSE
	status_report = "Cycle complete: +[payout] cr sale. Orders and staged cargo are back on the pad."

/// Every rooted pad object rides the platform down, like the CMSS13 shuttle area:
/// accepted exports settle below, everything else returns with the next raise.
/obj/machinery/computer/outpost_trade/proc/take_batch(list/pad, turf/northwest)
	var/list/riders = list()
	for(var/turf/tile as anything in pad)
		for(var/obj/cargo in tile)
			if(!cargo.anchored && (isitem(cargo) || istype(cargo, /obj/structure/closet/crate) || istype(cargo, /obj/structure/ore_box)))
				riders += cargo
	for(var/obj/cargo as anything in riders)
		var/atom/original_loc = cargo.loc
		lift_hold[cargo] = list("loc" = original_loc, "pixel_x" = cargo.pixel_x, "pixel_y" = cargo.pixel_y)
		// Position inside the shared mirror, relative to the anchored plate art.
		cargo.pixel_x = (original_loc.x - northwest.x) * 32 + cargo.pixel_x
		cargo.pixel_y = (northwest.y - original_loc.y) * 32 + cargo.pixel_y
		cargo.moveToNullspace()
		lift_animation.vis_contents += cargo

/// CMSS13 handle_sell: once the cargo arrives below, the accepted exports pay out.
/obj/machinery/computer/outpost_trade/proc/settle_sale(datum/bank_account/account, list/sale_entries)
	var/datum/export_report/report = new
	for(var/datum/weakref/item_ref as anything in sale_entries)
		var/obj/item/stack/item = item_ref.resolve()
		var/list/entry = sale_entries[item_ref]
		if(QDELETED(item) || (SEND_SIGNAL(item, COMSIG_ITEM_PRE_EXPORT) & COMPONENT_STOP_EXPORT))
			continue
		var/datum/export/export = entry["export"]
		// The accepted quote fixes per-stack values for this shipment; export still updates market prices and stock.
		if(export.sell_object(item, report, FALSE, TRUE, entry["price"]) == EXPORT_SOLD)
			qdel(item)
	var/payout = counterlist_sum(report.total_value)
	if(payout > 0)
		account.adjust_money(payout, "Outpost cargo sale")
		account.bank_card_talk("Cargo sold: [payout] cr.")
		log_econ("[account.account_holder] sold cargo for [payout] credits at [src].")
	last_sale_account_id = account.account_id
	last_sale_value = payout
	qdel(report)
	return payout

/// CMSS13 buy: the ordered crate loads onto the platform while it is below.
/obj/machinery/computer/outpost_trade/proc/load_order(obj/structure/closet/crate/crate, turf/landing, turf/northwest)
	crate.pixel_x = (landing.x - northwest.x) * 32 + crate.pixel_x
	crate.pixel_y = (northwest.y - landing.y) * 32 + crate.pixel_y
	lift_animation.vis_contents += crate

/// The platform is raised: hand every rider back onto the pad it left from.
/obj/machinery/computer/outpost_trade/proc/land_batch()
	for(var/obj/cargo as anything in lift_hold)
		if(QDELETED(cargo))
			continue
		var/list/state = lift_hold[cargo]
		cargo.forceMove(state["loc"])
		cargo.pixel_x = state["pixel_x"]
		cargo.pixel_y = state["pixel_y"]
	lift_hold.Cut()
	lift_animation.vis_contents.Cut()

/obj/machinery/computer/outpost_trade/proc/set_lift_state(state)
	for(var/obj/effect/elevator/corner in list(lift_SW, lift_SE, lift_NW, lift_NE))
		corner.icon_state = state

#undef OUTPOST_TRADE_MAX_PACKS
#undef OUTPOST_TRADE_SCAN_LIMIT
#undef OUTPOST_TRADE_LIFT_TIME
#undef OUTPOST_TRADE_LIFT_HOLD
#undef OUTPOST_TRADE_LIFT_SLOPE_X
#undef OUTPOST_TRADE_LIFT_SLOPE_Y
