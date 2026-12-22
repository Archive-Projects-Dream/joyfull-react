#define OUTPOST_TRADE_MAX_PACKS 10
#define OUTPOST_TRADE_SCAN_LIMIT 1024
#define OUTPOST_TRADE_DELIVERY_TIME (2 SECONDS)
/// The platform carrying sold cargo visibly sinks into the shaft, freight-lift style.
#define OUTPOST_TRADE_LIFT_TIME (1.6 SECONDS)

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

/// A public, locally operated trade terminal. Ship-account authorization will be shared here later.
/obj/machinery/computer/outpost_trade
	parent_type = /obj/machinery/computer/cargo
	can_send = FALSE
	can_approve_requests = FALSE
	stationcargo = FALSE
	self_paid = TRUE
	use_power = NO_POWER_USE
	icon = 'icons/obj/machines/computer.dmi'
	generate_map_preview = FALSE
	icon_keyboard = "tech_key"
	var/market_profile_type = /datum/outpost_trade_market_profile
	var/datum/outpost_trade_market_profile/market_profile

/obj/machinery/computer/outpost_trade/Initialize(mapload)
	. = ..()
	if(!ispath(market_profile_type, /datum/outpost_trade_market_profile))
		log_mapping("Invalid trade market profile on [src] at [AREACOORD(src)].")
		return
	market_profile = new market_profile_type

/obj/machinery/computer/outpost_trade/Destroy()
	QDEL_NULL(market_profile)
	return ..()

/obj/machinery/computer/outpost_trade/proc/can_trade(mob/living/user)
	return istype(user) && market_profile && anchored && is_operational && user.Adjacent(src) && !user.incapacitated && can_interact(user)

/obj/machinery/computer/outpost_trade/proc/personal_account(mob/living/user)
	if(!istype(user))
		return null
	var/obj/item/card/id/card = user.get_idcard(TRUE)
	if(!card || IS_DEPARTMENTAL_CARD(card) || QDELETED(card.registered_account))
		return null
	return card.registered_account

/obj/machinery/computer/outpost_trade/ui_interact(mob/living/user, datum/tgui/ui)
	if(!can_trade(user))
		return
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "OutpostTrade", name)
		ui.open()

/obj/machinery/computer/outpost_trade/ui_data(mob/living/user)
	var/datum/bank_account/account = personal_account(user)
	return list("account" = account?.account_holder, "account_id" = account?.account_id, "balance" = account?.account_balance)

/obj/machinery/computer/outpost_trade/buy
	name = "outpost supply terminal"
	desc = "Order supplies and collect one delivery crate from the adjoining outlet."
	icon_screen = "supply"
	var/outlet_direction = EAST
	var/checkout_version = 0
	var/last_buyer_id
	var/last_order

/obj/machinery/computer/outpost_trade/buy/proc/outlet()
	var/obj/structure/outpost_trade_outlet/linked = locate() in get_step(src, outlet_direction)
	if(linked?.anchored && get_area(linked) == get_area(src))
		return linked
	return null

/obj/machinery/computer/outpost_trade/buy/ui_static_data(mob/user)
	. = ..()
	var/list/materials = list()
	for(var/datum/material/material as anything in market_profile.catalogue_materials)
		materials += list(market_profile.catalogue_entry(material, "[MAX_STACK_SIZE] [initial(material.name)] sheets", "One full stack from the materials market.", "Materials", market_profile.material_subcategories[material]))
	.["materials"] = materials
	.["max_packs"] = OUTPOST_TRADE_MAX_PACKS

/// Restrict the existing cargo catalogue to this market; the asset and grouping remain shared.
/obj/machinery/computer/outpost_trade/buy/get_packs_data_by_group(datum/asset/json/cargo_catalogue/catalogue)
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

/obj/machinery/computer/outpost_trade/buy/ui_data(mob/living/user)
	. = ..()
	var/datum/bank_account/account = personal_account(user)
	var/list/offers = list()
	for(var/offer in market_profile.catalogue_packs + market_profile.catalogue_materials)
		var/price = market_profile.offer_price(offer, account)
		if(price > 0)
			offers["[offer]"] = list("price" = price, "stock" = market_profile.offer_stock(offer))
	.["offers"] = offers
	.["self_paid"] = TRUE
	.["max_order"] = OUTPOST_TRADE_MAX_PACKS
	.["goody_order_cost_modifier"] = account?.goody_order_cost_modifier || 1
	.["private_order_cost_modifier"] = account?.private_order_cost_modifier || 1
	.["packaging_fee"] = market_profile.packaging_fee
	var/obj/structure/outpost_trade_outlet/linked = outlet()
	.["outlet_status"] = !linked?.output_turf() ? "Unavailable" : linked.pending_crate || linked.reserved ? "Order pending" : linked.delivery_turf() ? "Ready" : "Blocked; order will wait"
	.["can_order"] = linked && !linked.pending_crate && !linked.reserved && !!linked.output_turf()
	.["version"] = checkout_version
	.["last_order"] = account && account.account_id == last_buyer_id ? last_order : null

/obj/machinery/computer/outpost_trade/buy/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	// Local checkout must never dispatch shuttle or departmental-account actions.
	if(action != "purchase")
		return
	var/mob/living/user = ui.user
	if(!can_trade(user))
		return TRUE
	var/datum/bank_account/account = personal_account(user)
	if(!account || params["account_id"] != account.account_id || params["version"] != checkout_version)
		to_chat(user, span_warning("Account or terminal state changed. Review the order."))
		return TRUE
	var/result = purchase(account, params["cart"], params["total"])
	to_chat(user, span_notice(result))
	return TRUE

/obj/machinery/computer/outpost_trade/buy/proc/purchase(datum/bank_account/account, list/cart, quoted_total)
	if(QDELETED(account) || !market_profile || !islist(cart) || !length(cart) || length(cart) > OUTPOST_TRADE_MAX_PACKS)
		return "Invalid order."
	var/obj/structure/outpost_trade_outlet/linked = outlet()
	if(!linked || linked.reserved || linked.pending_crate || !linked.output_turf())
		return "The delivery outlet is occupied or unavailable."
	var/total_count = 0
	var/total_price = market_profile.packaging_fee
	var/list/packs = list()
	var/list/materials = list()
	for(var/id in cart)
		if(!istext(id))
			return "Invalid product."
		var/quantity = cart[id]
		if(!isnum(quantity) || quantity != round(quantity) || quantity < 1 || quantity > OUTPOST_TRADE_MAX_PACKS)
			return "Invalid quantity."
		var/offer = text2path(id)
		var/price = market_profile.offer_price(offer, account)
		if("[offer]" != id || price <= 0 || quantity > market_profile.offer_stock(offer))
			return "Product availability changed. Review the order."
		total_count += quantity
		total_price += price * quantity
		if(offer in market_profile.catalogue_materials)
			var/datum/material/material = offer
			materials[initial(material.sheet_type)] = quantity * MAX_STACK_SIZE
		else
			packs[market_profile.supply_pack(offer)] = quantity
	if(total_count > OUTPOST_TRADE_MAX_PACKS || total_price <= 0 || total_price != quoted_total)
		return "Order or price changed. Review the cart."
	if(!account.has_money(total_price))
		return "Insufficient funds."
	linked.reserved = TRUE
	if(!account.adjust_money(-total_price, "Outpost supply order"))
		linked.reserved = FALSE
		return "Insufficient funds."
	var/order_number = SSshuttle.order_number++
	// Cardboard shipping has a modest export value, including when a single small good is ordered.
	var/obj/structure/closet/crate/cardboard/crate = new(linked)
	crate.name = "supply order #[order_number] - [account.account_holder]"
	crate.AddComponent(/datum/component/locked_to_account, account)
	if(length(materials))
		market_profile.fill_material_order(crate, materials, account, total_price)
	for(var/datum/supply_pack/pack as anything in packs)
		for(var/count in 1 to packs[pack])
			pack.fill(crate)
	linked.pending_crate = crate
	linked.reserved = FALSE
	linked.queue_delivery(OUTPOST_TRADE_DELIVERY_TIME)
	checkout_version++
	last_buyer_id = account.account_id
	last_order = order_number
	log_econ("[account.account_holder] purchased outpost order #[order_number] for [total_price] credits.")
	return "Order #[order_number] paid. Collect the crate from the outlet."

/// Visual outlet with a private staging slot. It does not connect to the disposal network.
/obj/structure/outpost_trade_outlet
	name = "supply delivery outlet"
	desc = "A pneumatic outlet for paid supply orders. Keep the floor in front clear."
	icon = 'icons/obj/pipes_n_cables/disposal.dmi'
	icon_state = "outlet"
	density = TRUE
	anchored = TRUE
	var/obj/structure/closet/crate/pending_crate
	var/reserved = FALSE
	var/delivery_timer

/obj/structure/outpost_trade_outlet/proc/output_turf()
	var/turf/open/floor/target = get_step(src, dir)
	if(!istype(target) || get_area(target) != get_area(src))
		return null
	return target

/obj/structure/outpost_trade_outlet/proc/delivery_turf()
	var/turf/target = output_turf()
	if(!target || target.is_blocked_turf())
		return null
	for(var/obj/item/item in target)
		return null
	return target

/obj/structure/outpost_trade_outlet/proc/queue_delivery(delay)
	if(!delivery_timer)
		delivery_timer = addtimer(CALLBACK(src, PROC_REF(deliver)), delay, TIMER_STOPPABLE)

/obj/structure/outpost_trade_outlet/proc/deliver()
	delivery_timer = null
	if(QDELETED(pending_crate))
		pending_crate = null
		return
	var/turf/target = delivery_turf()
	if(!target)
		queue_delivery(1 SECONDS)
		return
	var/obj/structure/closet/crate/delivered = pending_crate
	pending_crate = null
	flick("outlet-open", src)
	playsound(src, 'sound/machines/hiss.ogg', 50, TRUE)
	delivered.forceMove(target)
	visible_message(span_notice("[src] delivers [delivered]."))

/obj/structure/outpost_trade_outlet/Destroy()
	if(delivery_timer)
		deltimer(delivery_timer)
	if(!QDELETED(pending_crate))
		pending_crate.forceMove(get_turf(src))
	pending_crate = null
	return ..()

/// Persistent mapping marker underneath the visible loading-pad decal.
/obj/effect/outpost_trade_pad
	name = "cargo sales pad marker"
	icon = null
	invisibility = INVISIBILITY_ABSTRACT
	anchored = TRUE

/// A 3x2 loading pad immediately in front of this console. Each booth has its own quote.
/obj/machinery/computer/outpost_trade/sell
	parent_type = /obj/machinery/computer/piratepad_control/civilian
	use_power = NO_POWER_USE
	generate_map_preview = FALSE
	var/market_profile_type = /datum/outpost_trade_market_profile
	var/datum/outpost_trade_market_profile/market_profile
	name = "outpost cargo sales terminal"
	desc = "Place resource crates or loose material stacks on the six marked tiles in front, then scan and sell."
	icon_screen = "supply"
	var/quote_version = 0
	var/quote_account_id
	var/list/quote
	/// Payout of the most recent completed batch, shown post-factum instead of a confirmation step.
	var/last_sale_value
	var/last_sale_account_id
	/// Only the submitted batch may move; later arrivals remain for the next customer.
	var/list/return_cargo = list()
	var/list/trade_belts = list()
	var/return_deadline = 0

/// Bounded traversal also detects mobs hidden inside nested storage.
/obj/machinery/computer/outpost_trade/sell/proc/unsafe_cargo(atom/root)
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

/obj/machinery/computer/outpost_trade/sell/Initialize(mapload)
	. = ..()
	if(ispath(market_profile_type, /datum/outpost_trade_market_profile))
		market_profile = new market_profile_type

/obj/machinery/computer/outpost_trade/sell/Destroy()
	for(var/obj/machinery/conveyor/outpost_trade/belt as anything in trade_belts)
		qdel(belt)
	trade_belts.Cut()
	return_cargo.Cut()
	QDEL_NULL(market_profile)
	return ..()

/obj/machinery/computer/outpost_trade/sell/proc/can_trade(mob/living/user)
	return istype(user) && market_profile && anchored && is_operational && user.Adjacent(src) && !user.incapacitated && can_interact(user)

/obj/machinery/computer/outpost_trade/sell/proc/personal_account(mob/living/user)
	if(!istype(user))
		return null
	var/obj/item/card/id/card = user.get_idcard(TRUE)
	if(!card || IS_DEPARTMENTAL_CARD(card) || QDELETED(card.registered_account))
		return null
	return card.registered_account

/obj/machinery/computer/outpost_trade/sell/ui_static_data(mob/user)
	return list("resource_sales" = TRUE)

// The mapped six-tile loading area replaces the single linked bounty pad only for this subtype.
/obj/machinery/computer/outpost_trade/sell/post_machine_initialize()
	for(var/turf/tile as anything in pad_turfs())
		if(locate(/obj/machinery/conveyor) in tile)
			continue
		var/obj/machinery/conveyor/outpost_trade/belt = new(tile, turn(dir, 90))
		belt.terminal = WEAKREF(src)
		trade_belts += belt
	for(var/obj/machinery/conveyor/outpost_trade/belt as anything in trade_belts)
		belt.build_neighbors()

/obj/machinery/computer/outpost_trade/sell/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	// This subtype reads the operator's worn/held ID; it must not retain inserted cards.
	return NONE

/obj/machinery/computer/outpost_trade/sell/proc/pad_turfs()
	var/list/tiles = list()
	var/turf/center = get_turf(src)
	for(var/depth in 1 to 2)
		center = get_step(center, dir)
		tiles += list(center, get_step(center, turn(dir, 90)), get_step(center, turn(dir, -90)))
	for(var/turf/tile as anything in tiles)
		if(!isfloorturf(tile) || get_area(tile) != get_area(src) || !(locate(/obj/effect/outpost_trade_pad) in tile))
			return list()
	return tiles

/obj/machinery/computer/outpost_trade/sell/proc/find_export(obj/item/stack/item)
	if(QDELETED(item) || !item.amount || item.anchored || item.contents.len || (item.flags_1 & (HOLOGRAM_1 | ADMIN_SPAWNED_1)) || item.GetComponent(/datum/component/pricetag))
		return null
	for(var/datum/export/export as anything in GLOB.exports_list)
		if((istype(export, /datum/export/material) || istype(export, /datum/export/stack)) && export.scannable && export.applies_to(item, TRUE, market_profile.export_markets))
			return export
	return null

/// Scan only floor cargo and accessible containers. Never traverse mobs, equipped items or locked storage.
/obj/machinery/computer/outpost_trade/sell/proc/build_quote()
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

/obj/machinery/computer/outpost_trade/sell/proc/quotes_match(list/old_quote, list/new_quote)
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

/obj/machinery/computer/outpost_trade/sell/ui_data(mob/living/user)
	var/datum/bank_account/account = personal_account(user)
	. = list("account" = account?.account_holder, "account_id" = account?.account_id, "balance" = account?.account_balance,
		"id_inserted" = !!account, "pad" = length(pad_turfs()) == 6, "sending" = FALSE, "status_report" = status_report,
		"returning" = length(return_cargo) > 0)
	.["version"] = quote_version
	.["pad_ready"] = length(pad_turfs()) == 6
	if(account && account.account_id == quote_account_id && quote)
		.["rows"] = quote["rows"]
		.["total"] = quote["total"]
		.["rejected"] = quote["rejected"]
		.["has_quote"] = TRUE
	.["last_sale"] = account && account.account_id == last_sale_account_id ? last_sale_value : null

/obj/machinery/computer/outpost_trade/sell/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	// Do not dispatch bounty or pirate export actions for the resource-sales subtype.
	var/mob/living/user = ui.user
	if(!can_trade(user))
		return TRUE
	if(!(action in list("recalc", "send")))
		return TRUE
	var/datum/bank_account/account = personal_account(user)
	if(!account || params["account_id"] != account.account_id)
		return TRUE
	if(length(return_cargo))
		to_chat(user, span_warning("The previous batch is still returning. Wait for the belt to clear."))
		return TRUE
	if(action == "recalc")
		quote = build_quote()
		quote_account_id = account.account_id
		quote_version++
		if(!quote)
			to_chat(user, span_warning("Unable to appraise the cargo. Verify the loading pad or split large shipments."))
		return TRUE
	// Sending sells the scanned batch at a freshly verified quote; there is no confirm step to desync.
	if(params["version"] != quote_version || account.account_id != quote_account_id || !quote)
		to_chat(user, span_warning("Scan the cargo again before sending."))
		return TRUE
	status_report = dispatch_sale(account)
	to_chat(user, span_notice(status_report))
	return TRUE

/// Freight-lift scene for one sold stack: a phantom copy rides the sinking
/// platform down into the shaft while the real item leaves silently.
/obj/machinery/computer/outpost_trade/sell/proc/lift_visual(obj/item/stack/item, obj/effect/temp_visual/outpost_trade_lift/platform)
	if(isnull(platform))
		return
	var/obj/effect/temp_visual/outpost_trade_lift_cargo/visual = new(get_turf(item))
	visual.appearance = item.appearance
	// The appearance copy drags the item's plane and click settings along; undo both.
	visual.plane = platform.plane
	visual.layer = platform.layer + 0.1
	visual.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	animate(visual, pixel_y = visual.pixel_y - 32, time = OUTPOST_TRADE_LIFT_TIME, easing = SINE_EASING|EASE_IN, flags = ANIMATION_PARALLEL)

/// One action sells the appraised cargo: re-verify the batch, credit the payout, then animate the sold stacks away.
/obj/machinery/computer/outpost_trade/sell/proc/dispatch_sale(datum/bank_account/account)
	if(QDELETED(account) || !quote)
		return "No active sale."
	var/list/current = build_quote()
	if(!quotes_match(quote, current))
		quote = current
		quote_version++
		return "Cargo or market price changed. Review the updated quote."
	if(!length(current["roots"]))
		return "There is nothing to send."
	if(length(trade_belts) != 6)
		return "The return conveyor is unavailable."
	// Refuse before exporting if either return lane is obstructed.
	for(var/obj/machinery/conveyor/outpost_trade/belt as anything in trade_belts)
		if(QDELETED(belt))
			return "The return conveyor needs repair."
		var/turf/exit = get_step(belt, belt.dir)
		if(!(exit in pad_turfs()) && (!isfloorturf(exit) || get_area(exit) != get_area(src) || exit.is_blocked_turf()))
			return "Clear the return conveyor exits first."
	quote = null
	quote_version++
	var/datum/export_report/report = new
	var/list/entries = current["entries"]
	var/obj/effect/temp_visual/outpost_trade_lift/platform = spawn_lift()
	for(var/datum/weakref/item_ref as anything in entries)
		var/obj/item/stack/item = item_ref.resolve()
		var/list/entry = entries[item_ref]
		if(QDELETED(item) || (SEND_SIGNAL(item, COMSIG_ITEM_PRE_EXPORT) & COMPONENT_STOP_EXPORT))
			continue
		var/datum/export/export = entry["export"]
		// The accepted quote fixes per-stack values for this shipment; export still updates market prices and stock.
		if(export.sell_object(item, report, FALSE, TRUE, entry["price"]) == EXPORT_SOLD)
			lift_visual(item, platform)
			item.moveToNullspace()
			qdel(item)
	// The chained fade starts by itself once the sink animation finishes.
	if(platform)
		animate(platform, alpha = 0, time = 0.4 SECONDS)
	var/payout = counterlist_sum(report.total_value)
	if(payout > 0)
		account.adjust_money(payout, "Outpost cargo sale")
		account.bank_card_talk("Cargo sold: [payout] cr.")
		log_econ("[account.account_holder] sold cargo for [payout] credits at [src].")
	last_sale_account_id = account.account_id
	last_sale_value = payout
	return_deadline = world.time + 30 SECONDS
	return_cargo = current["roots"]
	for(var/obj/machinery/conveyor/outpost_trade/belt as anything in trade_belts)
		for(var/obj/cargo in get_turf(belt))
			belt.start_conveying(cargo)
	START_PROCESSING(SSmachines, src)
	playsound(src, 'sound/machines/piston/piston_lower.ogg', 60, TRUE)
	playsound(src, 'sound/machines/chime.ogg', 50, TRUE)
	qdel(report)
	return "Cargo sold for [payout] credits. Containers and unsold cargo are returning."

/obj/machinery/computer/outpost_trade/sell/process()
	if(!length(return_cargo))
		return PROCESS_KILL
	if(world.time >= return_deadline)
		for(var/datum/weakref/root as anything in return_cargo)
			var/obj/cargo = root.resolve()
			if(cargo)
				GLOB.move_manager.stop_looping(cargo, SSconveyors)
		return_cargo.Cut()
		status_report = "Return interrupted. Remaining cargo is on the belt; clear the obstruction. No additional payment was made."
		return PROCESS_KILL
	var/list/pad = pad_turfs()
	for(var/datum/weakref/root as anything in return_cargo.Copy())
		var/obj/cargo = root.resolve()
		if(QDELETED(cargo) || !(cargo.loc in pad))
			return_cargo -= root
	if(!length(return_cargo))
		return PROCESS_KILL

/// Sinking freight platform covering the whole pad, drawn from its north-west tile.
/// The plate art (adapted from CMSS13's supply elevator, AGPLv3) hides the shaft
/// until the moment the loaded cargo rides it below floor level.
/obj/effect/temp_visual/outpost_trade_lift
	icon = '_horizon/icons/effects/outpost_trade_lift.dmi'
	duration = OUTPOST_TRADE_LIFT_TIME + 0.5 SECONDS
	layer = ABOVE_OBJ_LAYER
	plane = GAME_PLANE
	randomdir = FALSE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/// The dark shaft revealed while the platform is down.
/obj/effect/temp_visual/outpost_trade_lift/pit
	layer = TURF_DECAL_LAYER
	plane = FLOOR_PLANE

/// Phantom copy of a sold stack riding the platform down.
/obj/effect/temp_visual/outpost_trade_lift_cargo
	icon = null
	duration = OUTPOST_TRADE_LIFT_TIME
	layer = ABOVE_OBJ_LAYER
	plane = GAME_PLANE
	randomdir = FALSE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/// Lay the shaft under the pad and the platform on top, then sink the platform.
/obj/machinery/computer/outpost_trade/sell/proc/spawn_lift()
	var/list/pad = pad_turfs()
	if(!length(pad))
		return null
	// The pad is 3 tiles across (perpendicular to dir) and 2 deep; the lift art
	// anchors at the pad's north-west tile (max y, min x — north is +y in BYOND)
	// and spreads east and south across the footprint.
	var/turf/northwest = pad[1]
	for(var/turf/tile as anything in pad)
		if(tile.y > northwest.y || (tile.y == northwest.y && tile.x < northwest.x))
			northwest = tile
	// Pads facing north/south spread east-west (wide art); east/west pads use tall
	// art. Both anchor at the pad's north-west tile and spread east and south.
	var/wide = dir & (NORTH|SOUTH) ? TRUE : FALSE
	var/obj/effect/temp_visual/outpost_trade_lift/pit = new(northwest)
	pit.icon_state = "pit_[wide ? "wide" : "tall"]"
	animate(pit, alpha = 0, time = 0.4 SECONDS, delay = OUTPOST_TRADE_LIFT_TIME, flags = ANIMATION_PARALLEL)
	var/obj/effect/temp_visual/outpost_trade_lift/platform = new(northwest)
	platform.icon_state = "plate_[wide ? "wide" : "tall"]"
	animate(platform, pixel_y = -32, time = OUTPOST_TRADE_LIFT_TIME, easing = SINE_EASING|EASE_IN)
	return platform

/// Existing conveyor movement, restricted to the console's paid/submitted batch.
/obj/machinery/conveyor/outpost_trade
	use_power = NO_POWER_USE
	operating = 1
	last_command = 1
	var/datum/weakref/terminal

/obj/machinery/conveyor/outpost_trade/conveyable_enter(datum/source, atom/movable/cargo)
	SIGNAL_HANDLER
	if(cargo.loc == loc)
		start_conveying(cargo)

/obj/machinery/conveyor/outpost_trade/start_conveying(atom/movable/cargo)
	var/obj/machinery/computer/outpost_trade/sell/console = terminal?.resolve()
	if(!console || !isobj(cargo) || cargo.anchored || !(WEAKREF(cargo) in console.return_cargo))
		return
	return ..()

/obj/machinery/conveyor/outpost_trade/Destroy()
	for(var/atom/movable/cargo in loc)
		stop_conveying(cargo)
	return ..()

/obj/machinery/conveyor/outpost_trade/set_operating(op)
	// Public switches cannot move another customer's unsubmitted goods.
	return

/obj/machinery/conveyor/outpost_trade/wrench_act(mob/living/user, obj/item/tool)
	return ITEM_INTERACT_BLOCKING

/obj/machinery/conveyor/outpost_trade/screwdriver_act(mob/living/user, obj/item/tool)
	return ITEM_INTERACT_BLOCKING

/obj/machinery/conveyor/outpost_trade/wrench_act_secondary(mob/living/user, obj/item/tool)
	return ITEM_INTERACT_BLOCKING

/obj/machinery/conveyor/outpost_trade/screwdriver_act_secondary(mob/living/user, obj/item/tool)
	return ITEM_INTERACT_BLOCKING

#undef OUTPOST_TRADE_MAX_PACKS
#undef OUTPOST_TRADE_SCAN_LIMIT
#undef OUTPOST_TRADE_DELIVERY_TIME
