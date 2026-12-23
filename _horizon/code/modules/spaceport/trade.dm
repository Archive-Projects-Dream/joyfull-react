#define OUTPOST_TRADE_MAX_PACKS 10
#define OUTPOST_TRADE_SCAN_LIMIT 1024
/// CMSS13 supply elevator is a 5x5 shuttle area; the 160x160 sprite covers exactly that block.
#define OUTPOST_TRADE_PAD_WIDTH 5
#define OUTPOST_TRADE_PAD_TILES 25
/// Index of the centre tile in the list built by pad_side().
#define OUTPOST_TRADE_PAD_CENTER 11
/// CMSS13's ASRS elevator flicks: 21 frames at one tick each, per descent or ascent.
#define OUTPOST_TRADE_LIFT_TIME (2.1 SECONDS)
/// CMSS13's 70-tick pauses: after the platform is gone, and under the raising sound before it shows up.
#define OUTPOST_TRADE_LIFT_HOLD (7 SECONDS)
/// CMSS13 railings take 1.2 seconds to rise or drop.
#define OUTPOST_TRADE_RAILING_TIME (1.2 SECONDS)
/// East/north copies of the 160x160 icon sit four tiles from the south-west corner.
#define OUTPOST_TRADE_LIFT_CORNER_SHIFT -128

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

/// Persistent mapping marker underneath the visible loading-pad decal.
/obj/effect/outpost_trade_pad
	name = "cargo sales pad marker"
	icon = null
	invisibility = INVISIBILITY_ABSTRACT
	anchored = TRUE

/// The outpost's combined trade terminal, run like CMSS13's ASRS elevator: the 5x5 pad is
/// a freight lift that starts below. Ordered crates are loaded down there and ride up with
/// the platform; cargo stacked on the raised platform rides down, is settled and the rest
/// comes back with the next ascent.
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
	desc = "Order supplies and sell cargo: stack it on the raised platform, scan, then dispatch the freight elevator."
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
	/// The lower level holding everything that is not on the pad right now.
	var/obj/effect/outpost_lift_cabin/lift_cabin
	/// Cargo on the platform below: movable -> list("tile", "holder", "layer", "inherited_plane").
	var/list/lift_hold = list()
	/// A paid crate that has not been loaded onto the platform yet.
	var/obj/structure/closet/crate/pending_order
	/// Whether the platform rests at the pad.
	var/raised = FALSE
	/// Whether the shaft is open and swallows whatever steps in.
	var/pit_open = FALSE
	/// Whether the platform is visibly sliding, with the held cargo drawn on it.
	var/sliding = FALSE

/obj/machinery/computer/outpost_trade/Initialize(mapload)
	. = ..()
	if(!ispath(market_profile_type, /datum/outpost_trade_market_profile))
		log_mapping("Invalid trade market profile on [src] at [AREACOORD(src)].")
		return
	market_profile = new market_profile_type

/obj/machinery/computer/outpost_trade/post_machine_initialize()
	. = ..()
	var/list/pad = pad_turfs()
	if(length(pad) == OUTPOST_TRADE_PAD_TILES)
		place_lift(pad)

/obj/machinery/computer/outpost_trade/Destroy()
	// Never strand paid cargo or a fallen visitor below if the terminal breaks.
	if(!QDELETED(pending_order))
		pending_order.forceMove(get_turf(src))
	pending_order = null
	set_pit_open(FALSE, pad_turfs())
	land_batch()
	set_railings(FALSE, TRUE)
	quote = null
	QDEL_NULL(market_profile)
	QDEL_NULL(lift_cabin)
	for(var/obj/effect/elevator/effect as anything in list(lift_SW, lift_SE, lift_NW, lift_NE, lift_animation))
		if(effect)
			qdel(effect, TRUE)
	lift_SW = null
	lift_SE = null
	lift_NW = null
	lift_NE = null
	lift_animation = null
	return ..()

/obj/machinery/computer/outpost_trade/proc/can_trade(mob/user)
	if(!isliving(user))
		return FALSE
	var/mob/living/living_user = user
	return market_profile && anchored && is_operational && living_user.Adjacent(src) && !living_user.incapacitated && can_interact(living_user)

/// The shaft is a permanent fixture of its pad: an open pit while the platform is away,
/// the raised plate while it is docked.
/obj/machinery/computer/outpost_trade/proc/place_lift(list/pad)
	var/list/geometry = lift_geometry(pad)
	if(lift_SW)
		lift_SW.forceMove(geometry["sw"])
		lift_SE.forceMove(geometry["se"])
		lift_NW.forceMove(geometry["nw"])
		lift_NE.forceMove(geometry["ne"])
		lift_cabin.forceMove(pad[OUTPOST_TRADE_PAD_CENTER])
		return
	lift_animation = new
	lift_SW = new(geometry["sw"])
	lift_SE = new(geometry["se"])
	lift_NW = new(geometry["nw"])
	lift_NE = new(geometry["ne"])
	lift_SE.pixel_x = OUTPOST_TRADE_LIFT_CORNER_SHIFT
	lift_NW.pixel_y = OUTPOST_TRADE_LIFT_CORNER_SHIFT
	lift_NE.pixel_x = OUTPOST_TRADE_LIFT_CORNER_SHIFT
	lift_NE.pixel_y = OUTPOST_TRADE_LIFT_CORNER_SHIFT
	for(var/obj/effect/elevator/corner as anything in list(lift_SW, lift_SE, lift_NW, lift_NE))
		corner.vis_contents += lift_animation
	lift_cabin = new(pad[OUTPOST_TRADE_PAD_CENTER])
	set_pit_open(!raised, pad)
	set_railings(!raised, TRUE)

/// Mapped pits drop whatever stands on them while the shaft is open. Ordinary floors stay walkable.
/obj/machinery/computer/outpost_trade/proc/set_pit_open(open, list/pad)
	pit_open = open
	for(var/turf/open/floor/almayer/empty/pit in pad)
		pit.lift = QDELING(src) ? null : src
		if(!open)
			REMOVE_TRAIT(pit, TRAIT_AI_AVOID_TURF, REF(src))
			continue
		ADD_TRAIT(pit, TRAIT_AI_AVOID_TURF, REF(src))
		for(var/atom/movable/left_behind as anything in pit)
			pit.check_fall(left_behind)

/// The four corner tiles of the 5x5 pad. The south-west one is the origin of the art.
/obj/machinery/computer/outpost_trade/proc/lift_geometry(list/pad)
	var/turf/origin = pad[1]
	var/min_x = origin.x
	var/max_x = origin.x
	var/min_y = origin.y
	var/max_y = origin.y
	for(var/turf/tile as anything in pad)
		min_x = min(min_x, tile.x)
		max_x = max(max_x, tile.x)
		min_y = min(min_y, tile.y)
		max_y = max(max_y, tile.y)
	return list(
		"sw" = locate(min_x, min_y, origin.z),
		"se" = locate(max_x, min_y, origin.z),
		"nw" = locate(min_x, max_y, origin.z),
		"ne" = locate(max_x, max_y, origin.z),
	)

/obj/machinery/computer/outpost_trade/proc/personal_account(mob/user)
	if(!isliving(user))
		return null
	var/mob/living/living_user = user
	var/obj/item/card/id/card = living_user.get_idcard(TRUE)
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

/obj/machinery/computer/outpost_trade/ui_data(mob/user)
	. = ..()
	var/datum/bank_account/account = personal_account(user)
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
	// The window echoes account_id back with every action and only enables checkout
	// for a known balance; without these it cannot scan or order at all.
	.["account"] = account?.account_holder
	.["account_id"] = account?.account_id
	.["balance"] = account?.account_balance
	.["version"] = quote_version
	.["last_order"] = account && account.account_id == last_order_account_id ? last_order_number : null
	.["last_sale"] = account && account.account_id == last_sale_account_id ? last_sale_value : null
	.["pad"] = length(pad_turfs()) == OUTPOST_TRADE_PAD_TILES
	.["cycling"] = cycling
	.["raised"] = raised
	.["status_report"] = status_report
	if(account && account.account_id == quote_account_id && quote)
		.["rows"] = quote["rows"]
		.["sale_total"] = quote["total"]
		.["rejected"] = quote["rejected"]
		.["has_quote"] = TRUE

/obj/machinery/computer/outpost_trade/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	// /obj/machinery/computer/cargo/ui_act drives the station supply shuttle (send,
	// loan, approve, add, ...) with nothing but hidden buttons in front of it. This
	// terminal shares its catalogue but must never act on those, so only its own
	// actions reach the parent.
	if(!(action in list("recalc", "dispatch", "platform")))
		return TRUE
	. = ..()
	if(.)
		return TRUE
	var/mob/user = ui.user
	if(!can_trade(user))
		return TRUE
	if(action == "platform")
		status_report = move_platform()
		to_chat(user, span_notice(status_report))
		return TRUE
	var/datum/bank_account/account = personal_account(user)
	if(!account || params["account_id"] != account.account_id)
		// A card swapped or removed since the window was drawn must not act on another account.
		to_chat(user, span_warning("Present an ID with a linked bank account, then try again."))
		return TRUE
	if(cycling)
		to_chat(user, span_warning("The elevator is in transit. Wait for it to return."))
		return TRUE
	if(action == "recalc")
		if(!raised)
			to_chat(user, span_warning("Raise the platform first."))
			return TRUE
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

/// The 25 tiles of a 5x5 loading pad attached to one side of the console.
/// The first entry is the centre tile of the near row, used as the landing turf.
/obj/machinery/computer/outpost_trade/proc/pad_side(turf/origin, side)
	var/list/tiles = list()
	var/half = (OUTPOST_TRADE_PAD_WIDTH - 1) / 2
	for(var/depth in 1 to OUTPOST_TRADE_PAD_WIDTH)
		var/turf/center = origin
		for(var/step_depth in 1 to depth)
			center = get_step(center, side)
		if(!center)
			return list()
		tiles += center
		var/turf/cursor = center
		for(var/offset in 1 to half)
			cursor = get_step(cursor, turn(side, 90))
			if(!cursor)
				return list()
			tiles += cursor
		cursor = center
		for(var/offset in 1 to half)
			cursor = get_step(cursor, turn(side, -90))
			if(!cursor)
				return list()
			tiles += cursor
	return tiles

/// A mapped elevator landmark on the centre tile defines the pad and may lie in an area of
/// its own. Otherwise a complete set of 25 markers is searched for on every side, so the
/// console can face the corridor while the platform sits behind it; without any marker the plain floor tiles
/// in front (`dir`) remain the pad, so a terminal spawned anywhere still gets its
/// lift. A half-marked pad, or a blocked side, is refused.
/obj/machinery/computer/outpost_trade/proc/pad_turfs()
	var/turf/origin = get_turf(src)
	if(!origin)
		return list()
	for(var/side in list(dir) + (list(NORTH, SOUTH, EAST, WEST) - dir))
		var/list/tiles = pad_side(origin, side)
		if(length(tiles) != OUTPOST_TRADE_PAD_TILES || !(locate(/obj/effect/landmark/supply_elevator) in tiles[OUTPOST_TRADE_PAD_CENTER]))
			continue
		for(var/turf/tile as anything in tiles)
			if(!isfloorturf(tile))
				return list()
		return tiles
	var/area/our_area = get_area(src)
	var/list/facing = pad_side(origin, dir)
	var/facing_usable = length(facing) == OUTPOST_TRADE_PAD_TILES
	var/facing_marked = 0
	if(facing_usable)
		for(var/turf/tile as anything in facing)
			if(!isfloorturf(tile) || get_area(tile) != our_area)
				facing_usable = FALSE
				break
			if(locate(/obj/effect/outpost_trade_pad) in tile)
				facing_marked++
	if(facing_usable && facing_marked == OUTPOST_TRADE_PAD_TILES)
		return facing
	for(var/side in list(NORTH, SOUTH, EAST, WEST) - dir)
		var/list/tiles = pad_side(origin, side)
		if(length(tiles) != OUTPOST_TRADE_PAD_TILES)
			continue
		var/marked = 0
		var/usable = TRUE
		for(var/turf/tile as anything in tiles)
			if(!isfloorturf(tile) || get_area(tile) != our_area)
				usable = FALSE
				break
			if(locate(/obj/effect/outpost_trade_pad) in tile)
				marked++
		if(usable && marked == OUTPOST_TRADE_PAD_TILES)
			return tiles
	// Markers in front that do not cover the whole pad leave the mapper's intent unclear.
	if(facing_marked || !facing_usable)
		return list()
	return facing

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
	if(length(pad) != OUTPOST_TRADE_PAD_TILES)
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

/// Build and charge one private order crate. It is loaded once the platform is below,
/// like CMSS13's buy().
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

/// Charge the order and send the platform. A docked platform first rides down with whatever
/// is staged on it and settles the accepted sale; either way it comes up with the order.
/obj/machinery/computer/outpost_trade/proc/dispatch(datum/bank_account/account, list/cart, quoted_total, speed = 1)
	if(QDELETED(account) || !market_profile)
		return "Invalid order."
	if(cycling)
		return "The elevator is already in transit."
	var/list/pad = pad_turfs()
	if(length(pad) != OUTPOST_TRADE_PAD_TILES)
		return "The loading pad is unavailable."
	var/list/sale_entries = list()
	if(raised)
		if(pad_occupied(pad))
			return "Clear the loading pad before dispatching."
		var/list/current = build_quote()
		if(!current)
			return "Unable to appraise the cargo. Verify the loading pad or split large shipments."
		// A sale only ships with this account's fresh, still-matching quote; everything
		// staged on the pad rides the platform down regardless, as on the ASRS lift.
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
	if(length(cart))
		var/list/order = prepare_order(account, cart, quoted_total)
		if(order["error"])
			return order["error"]
		pending_order = order["crate"]
	start_cycle(raised, TRUE, speed, account, sale_entries)
	return "Dispatched. Watch the loading pad: the elevator is on its way."

/// CMSS13's plain raise/lower order, without any purchase or sale.
/obj/machinery/computer/outpost_trade/proc/move_platform(speed = 1)
	if(cycling)
		return "The elevator is already in transit."
	var/list/pad = pad_turfs()
	if(length(pad) != OUTPOST_TRADE_PAD_TILES)
		return "The loading pad is unavailable."
	if(raised && pad_occupied(pad))
		return "Clear the loading pad before lowering the platform."
	. = raised ? "The platform is going down." : "The platform is coming up."
	start_cycle(raised, !raised, speed)

/// CMSS13's forbidden_atoms_check: never lower the platform with crew on it.
/obj/machinery/computer/outpost_trade/proc/pad_occupied(list/pad)
	for(var/turf/tile as anything in pad)
		if(locate(/mob/living) in tile)
			playsound(src, 'sound/machines/buzz/buzz-two.ogg', 50, FALSE)
			return TRUE
	return FALSE

/obj/machinery/computer/outpost_trade/proc/start_cycle(lower, raise, speed, datum/bank_account/account, list/sale_entries)
	// Locked before anything can sleep: a second dispatch must not charge another order.
	cycling = TRUE
	quote = null
	quote_version++
	if(speed)
		INVOKE_ASYNC(src, PROC_REF(run_elevator_cycle), lower, raise, speed, account, sale_entries)
	else
		run_elevator_cycle(lower, raise, 0, account, sale_entries)

/// CMSS13's supply-elevator transit: down with the staged cargo, settle the sale, load the order, up again.
/obj/machinery/computer/outpost_trade/proc/run_elevator_cycle(lower, raise, speed, datum/bank_account/account, list/sale_entries)
	var/list/pad = pad_turfs()
	if(length(pad) != OUTPOST_TRADE_PAD_TILES)
		if(!QDELETED(pending_order))
			pending_order.forceMove(get_turf(src))
		pending_order = null
		cycling = FALSE
		status_report = "The loading pad is unavailable; the order was left at the terminal."
		return
	place_lift(pad)
	var/payout = 0
	if(lower)
		// CMSS13 raises the rails, waits for them, and only then sends the platform down.
		if(set_railings(TRUE, !speed) && speed)
			sleep(OUTPOST_TRADE_RAILING_TIME * speed)
			if(QDELETED(src))
				return
		playsound(pad[OUTPOST_TRADE_PAD_CENTER], 'sound/machines/asrs_lowering.ogg', 50, FALSE)
		take_batch(pad)
		raised = FALSE
		set_pit_open(TRUE, pad)
		slide_platform(TRUE, speed)
		if(QDELETED(src))
			return
		if(length(sale_entries))
			payout = settle_sale(account, sale_entries)
		if(raise)
			sleep(OUTPOST_TRADE_LIFT_HOLD * speed)
			if(QDELETED(src))
				return
	if(raise)
		if(!QDELETED(pending_order))
			board(pending_order, free_tile(pad))
		pending_order = null
		playsound(pad[OUTPOST_TRADE_PAD_CENTER], 'sound/machines/asrs_raising.ogg', 50, FALSE)
		sleep(OUTPOST_TRADE_LIFT_HOLD * speed)
		if(QDELETED(src))
			return
		slide_platform(FALSE, speed)
		if(QDELETED(src))
			return
		raised = TRUE
		set_pit_open(FALSE, pad)
		land_batch()
		set_railings(FALSE, !speed)
	cycling = FALSE
	if(payout > 0)
		status_report = "Cycle complete: +[payout] cr sale."
	else
		status_report = raised ? "The platform is up." : "The platform is down."

/// Play one descent or ascent with the held cargo glued to the platform. CMSS13 slides the
/// cargo linearly while the platform in the art eases in and out, so the crates drift across
/// it; these offsets are measured from the art, one per frame, and are stepped with it.
/obj/machinery/computer/outpost_trade/proc/slide_platform(lowering, speed)
	var/static/list/frame_offsets = list(0, 2, 6, 10, 18, 28, 36, 44, 52, 58, 66, 74, 82, 90, 99, 110, 118, 128, 140, 150, 160)
	var/frames = length(frame_offsets)
	animate(lift_animation)
	var/offset = frame_offsets[lowering ? 1 : frames]
	lift_animation.pixel_x = offset
	lift_animation.pixel_y = -round(offset / 2)
	show_cargo()
	set_lift_state(lowering ? "supply_elevator_lowering" : "supply_elevator_raising")
	if(speed)
		// JUMP_EASING jumps as its step begins, so the first step only holds the first frame.
		for(var/frame in 1 to frames)
			offset = frame_offsets[lowering ? frame : frames + 1 - frame]
			if(frame == 1)
				animate(lift_animation, pixel_x = offset, pixel_y = -round(offset / 2), time = 1 * speed, easing = JUMP_EASING)
			else
				animate(pixel_x = offset, pixel_y = -round(offset / 2), time = 1 * speed, easing = JUMP_EASING)
	sleep(OUTPOST_TRADE_LIFT_TIME * speed)
	if(QDELETED(src))
		return
	set_lift_state(lowering ? "supply_elevator_lowered" : "supply_elevator_raised")
	hide_cargo()

/// Draw everything held below on the platform, northern rows first so nearer crates overlap them.
/obj/machinery/computer/outpost_trade/proc/show_cargo()
	sliding = TRUE
	for(var/row in OUTPOST_TRADE_PAD_WIDTH - 1 to 0 step -1)
		for(var/atom/movable/cargo as anything in lift_hold)
			var/obj/effect/outpost_lift_rider/holder = lift_hold[cargo]["holder"]
			if(!QDELETED(cargo) && !QDELETED(holder) && holder.pixel_y == row * ICON_SIZE_Y)
				lift_animation.vis_contents += holder

/// Parked cargo is taken off the mirror: glowing parts live on another plane and would not be clipped.
/obj/machinery/computer/outpost_trade/proc/hide_cargo()
	sliding = FALSE
	lift_animation?.vis_contents.Cut()

/// All loose objects ride the platform down, like CMSS13's shuttle area.
/obj/machinery/computer/outpost_trade/proc/take_batch(list/pad)
	for(var/turf/tile as anything in pad)
		for(var/obj/cargo in tile)
			if(!cargo.anchored && !iseffect(cargo) && !isprojectile(cargo))
				board(cargo, tile)

/// Put something on the platform while it is below, at the given pad position. The rider keeps
/// its own pixels; a holder carries the pad offset. While drawn it shares the shaft's plane and
/// uses a floor-plane layer above the platform art.
/obj/machinery/computer/outpost_trade/proc/board(atom/movable/cargo, turf/tile)
	if(lift_hold[cargo])
		return
	var/turf/southwest = get_turf(lift_SW)
	var/obj/effect/outpost_lift_rider/holder = new(lift_cabin)
	holder.pixel_x = (tile.x - southwest.x) * ICON_SIZE_X
	holder.pixel_y = (tile.y - southwest.y) * ICON_SIZE_Y
	var/list/state = list(
		"tile" = tile,
		"holder" = holder,
		"layer" = cargo.layer,
		"inherited_plane" = cargo.vis_flags & VIS_INHERIT_PLANE,
	)
	cargo.forceMove(lift_cabin)
	lift_hold[cargo] = state
	holder.vis_contents += cargo
	cargo.layer = TOPDOWN_ABOVE_WATER_LAYER + 1
	cargo.vis_flags |= VIS_INHERIT_PLANE
	if(sliding)
		lift_animation.vis_contents += holder

/// The nearest pad tile with room for a crate, counting cargo that is still below.
/obj/machinery/computer/outpost_trade/proc/free_tile(list/pad)
	var/list/taken = list()
	for(var/atom/movable/cargo as anything in lift_hold)
		if(!QDELETED(cargo) && cargo.density)
			taken[lift_hold[cargo]["tile"]] = TRUE
	for(var/turf/tile as anything in pad)
		if(!taken[tile] && !tile.is_blocked_turf(exclude_mobs = TRUE))
			return tile
	return pad[1]

/// Someone or something went over the edge and landed on the platform. A person must not be
/// trapped down there until somebody uses the console, so an idle platform brings them back.
/obj/machinery/computer/outpost_trade/proc/catch_faller(atom/movable/faller, turf/tile)
	board(faller, tile)
	if(!isliving(faller))
		return
	var/mob/living/victim = faller
	victim.Knockdown(3 SECONDS)
	addtimer(CALLBACK(src, PROC_REF(rescue)), 3 SECONDS, TIMER_UNIQUE)

/obj/machinery/computer/outpost_trade/proc/rescue()
	if(!cycling && !raised)
		start_cycle(FALSE, TRUE, 1)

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

/// The platform is docked: hand everything back to the pad it left from.
/obj/machinery/computer/outpost_trade/proc/land_batch()
	hide_cargo()
	var/turf/fallback = get_turf(src)
	for(var/atom/movable/cargo as anything in lift_hold)
		if(QDELETED(cargo))
			continue
		var/list/state = lift_hold[cargo]
		var/obj/effect/outpost_lift_rider/holder = state["holder"]
		if(holder)
			holder.vis_contents -= cargo
			qdel(holder, TRUE)
		cargo.layer = state["layer"]
		if(!state["inherited_plane"])
			cargo.vis_flags &= ~VIS_INHERIT_PLANE
		if(cargo.loc == lift_cabin)
			cargo.forceMove(state["tile"] || fallback)
	// Riders deleted below still leave their holders behind.
	for(var/atom/movable/lost as anything in lift_hold)
		var/obj/effect/outpost_lift_rider/holder = lift_hold[lost]["holder"]
		if(holder)
			qdel(holder, TRUE)
	lift_hold.Cut()
	// Whatever spilled out of its container below was never boarded on its own.
	for(var/atom/movable/spilled as anything in lift_cabin)
		if(!iseffect(spilled))
			spilled.forceMove(get_turf(lift_cabin) || fallback)

/obj/machinery/computer/outpost_trade/proc/set_lift_state(state)
	for(var/obj/effect/elevator/corner in list(lift_SW, lift_SE, lift_NW, lift_NE))
		corner.icon_state = state

/// Rails mapped on the tiles around the shaft, each facing the pit tile it guards.
/obj/machinery/computer/outpost_trade/proc/pad_railings(list/pad)
	var/list/rails = list()
	for(var/turf/tile as anything in pad)
		for(var/direction in list(NORTH, SOUTH, EAST, WEST))
			var/turf/outside = get_step(tile, direction)
			if(!outside || (outside in pad))
				continue
			for(var/obj/machinery/door/poddoor/railing/rail in outside)
				if(get_step(rail, rail.dir) == tile)
					rails |= rail
	return rails

/// CMSS13 raise_railings / lower_railings. Returns TRUE if any rail actually moved.
/obj/machinery/computer/outpost_trade/proc/set_railings(raised_rails, instant = FALSE)
	var/list/pad = pad_turfs()
	if(length(pad) != OUTPOST_TRADE_PAD_TILES)
		return FALSE
	var/moved = FALSE
	for(var/obj/machinery/door/poddoor/railing/rail as anything in pad_railings(pad))
		if(raised_rails && !rail.density)
			moved = TRUE
			if(instant)
				rail.close(TRUE)
			else
				INVOKE_ASYNC(rail, TYPE_PROC_REF(/obj/machinery/door, close))
		else if(!raised_rails && rail.density)
			moved = TRUE
			if(instant)
				rail.open(TRUE)
			else
				INVOKE_ASYNC(rail, TYPE_PROC_REF(/obj/machinery/door, open))
	if(moved && !instant)
		playsound(pad[OUTPOST_TRADE_PAD_CENTER], 'sound/machines/elevator_openclose.ogg', 50, FALSE)
	return moved

#undef OUTPOST_TRADE_MAX_PACKS
#undef OUTPOST_TRADE_SCAN_LIMIT
#undef OUTPOST_TRADE_PAD_WIDTH
#undef OUTPOST_TRADE_PAD_TILES
#undef OUTPOST_TRADE_PAD_CENTER
#undef OUTPOST_TRADE_LIFT_TIME
#undef OUTPOST_TRADE_LIFT_HOLD
#undef OUTPOST_TRADE_RAILING_TIME
#undef OUTPOST_TRADE_LIFT_CORNER_SHIFT
