#define OUTPOST_TRADE_MAX_PACKS 10
#define OUTPOST_TRADE_SCAN_LIMIT 1024
/// CMSS13's ASRS elevator flicks: 21 frames at one tick each, per descent or ascent.
#define OUTPOST_TRADE_LIFT_TIME (2.1 SECONDS)
/// Adapted from CMSS13's 70-tick "away" pause: settle the sale below, load orders, then raise.
#define OUTPOST_TRADE_LIFT_HOLD (1.5 SECONDS)
/// The diagonal the cargo mirror slides along, matching the slope on the sprite (CMSS13).
#define OUTPOST_TRADE_LIFT_SLOPE_X 160
#define OUTPOST_TRADE_LIFT_SLOPE_Y -80
/// The plate sits on the floor plane just under the pad's painted markings, which stay
/// visible so the six cargo tiles can be told apart on the 5x5 plate.
#define OUTPOST_TRADE_LIFT_LAYER (TURF_DECAL_LAYER - 0.5)
/// The cargo mirror paints the open shaft over those markings while the platform moves.
#define OUTPOST_TRADE_LIFT_MIRROR_LAYER HIGH_TURF_LAYER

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
/// anchor on the corner tiles of the 3x3 block formed by the console and its pad
/// — so the whole plate never vanishes behind a single opaque obstacle — and draw
/// one 160x160 plate with a one-tile margin around that block: BYOND pins an
/// oversized icon to its tile's south-west corner, so every corner shifts its copy
/// back onto the same origin. At rest only the raised plate shows; while the
/// platform moves the corners also carry one inset-blended mirror that slides the
/// cargo along the sprite's diagonal slope.
/obj/effect/elevator
	name = "\proper empty space"
	desc = "There seems to be an awful lot of machinery down below..."
	icon = '_horizon/icons/effects/160x160.dmi'
	icon_state = "supply_elevator_raised"
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	resistance_flags = INDESTRUCTIBLE
	appearance_flags = KEEP_TOGETHER
	// A floor-level plate: above the floor, below everything on the game plane.
	plane = FLOOR_PLANE
	layer = OUTPOST_TRADE_LIFT_LAYER

/// The cargo mirror: inset-blended so the sliding cargo clips to the plate art. It
/// shares the corners' plane, otherwise the inset blend would have nothing to clip to.
/obj/effect/elevator/animation_overlay
	icon_state = "supply_elevator_lowered"
	blend_mode = BLEND_INSET_OVERLAY
	appearance_flags = KEEP_TOGETHER
	plane = FLOOR_PLANE
	layer = OUTPOST_TRADE_LIFT_MIRROR_LAYER

/// Persistent mapping marker underneath the visible loading-pad decal.
/obj/effect/outpost_trade_pad
	name = "cargo sales pad marker"
	icon = null
	invisibility = INVISIBILITY_ABSTRACT
	anchored = TRUE

/// The outpost's combined trade terminal, run exactly like CMSS13's ASRS elevator:
/// the mapped 3x2 loading pad in front is a freight lift whose raised plate is always
/// visible. One dispatch lowers the platform with whatever is staged on it, settles
/// the accepted sale below, loads any ordered crate and raises everything back.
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
	/// Cargo riding the platform: object -> list("loc", "pixel_x", "pixel_y", "layer", "vis_flags") for landing.
	var/list/lift_hold = list()
	/// Pad markings hidden while the shaft is open: decal -> its former alpha.
	var/list/pad_markings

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
	// The four corners sit on the block's corner tiles and align onto one 160x160
	// plate whose art starts at the south-west corner of the tile one step outside
	// the block, as CMSS13's -128 shifts do for its 5x5 shaft.
	lift_SW.pixel_x = -32
	lift_SW.pixel_y = -32
	lift_SE.pixel_x = -96
	lift_SE.pixel_y = -32
	lift_NW.pixel_x = -32
	lift_NW.pixel_y = -96
	lift_NE.pixel_x = -96
	lift_NE.pixel_y = -96

/obj/machinery/computer/outpost_trade/Destroy()
	// Never strand paid cargo in the hidden hold if the terminal breaks mid-cycle.
	for(var/obj/cargo as anything in lift_hold)
		if(QDELETED(cargo))
			continue
		var/list/state = lift_hold[cargo]
		cargo.forceMove(state["loc"])
		cargo.pixel_x = state["pixel_x"]
		cargo.pixel_y = state["pixel_y"]
		cargo.layer = state["layer"]
		cargo.vis_flags = state["vis_flags"] || 0
	lift_hold.Cut()
	show_pad_markings()
	quote = null
	QDEL_NULL(market_profile)
	QDEL_NULL(lift_animation)
	QDEL_NULL(lift_SW)
	QDEL_NULL(lift_SE)
	QDEL_NULL(lift_NW)
	QDEL_NULL(lift_NE)
	return ..()

/obj/machinery/computer/outpost_trade/proc/can_trade(mob/user)
	if(!isliving(user))
		return FALSE
	var/mob/living/living_user = user
	return market_profile && anchored && is_operational && living_user.Adjacent(src) && !living_user.incapacitated && can_interact(living_user)

/// The shaft is a permanent fixture: its raised plate art covers the pad even at
/// rest. The cargo mirror stays detached between cycles, since its open-shaft
/// frame would otherwise paint a pit over the raised plate.
/obj/machinery/computer/outpost_trade/proc/place_lift()
	var/list/pad = pad_turfs()
	if(length(pad) != 6 || !lift_SW || !lift_SE || !lift_NW || !lift_NE)
		return
	var/list/geometry = lift_geometry(pad)
	lift_SW.forceMove(geometry["sw"])
	lift_SE.forceMove(geometry["se"])
	lift_NW.forceMove(geometry["nw"])
	lift_NE.forceMove(geometry["ne"])
	set_lift_mirror(FALSE)
	set_lift_state("supply_elevator_raised")

/obj/machinery/computer/outpost_trade/post_machine_initialize()
	. = ..()
	place_lift()

/// Where the 5x5 plate sits for this terminal and its pad. The console and the six
/// pad tiles form a 3x3 block; the plate's four corners anchor on that block's
/// corner tiles, and its art starts at the south-west corner of the tile one
/// step outside the block (anchor_x/anchor_y), so the plate keeps a one-tile
/// margin on every side whichever way the pad is attached. An object's offset
/// inside the cargo mirror is its distance in tiles from that anchor.
/obj/machinery/computer/outpost_trade/proc/lift_geometry(list/pad)
	var/turf/origin = get_turf(src)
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
		"anchor_x" = min_x - 1,
		"anchor_y" = min_y - 1,
		"z" = origin.z,
	)

/// The 25 tiles under the plate art.
/obj/machinery/computer/outpost_trade/proc/plate_turfs(list/geometry)
	var/list/tiles = list()
	for(var/offset_x in 0 to 4)
		for(var/offset_y in 0 to 4)
			var/turf/tile = locate(geometry["anchor_x"] + offset_x, geometry["anchor_y"] + offset_y, geometry["z"])
			if(tile)
				tiles += tile
	return tiles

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
	.["pad"] = length(pad_turfs()) == 6
	.["cycling"] = cycling
	.["status_report"] = status_report
	if(account && account.account_id == quote_account_id && quote)
		.["rows"] = quote["rows"]
		.["sale_total"] = quote["total"]
		.["rejected"] = quote["rejected"]
		.["has_quote"] = TRUE

/obj/machinery/computer/outpost_trade/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	// /obj/machinery/computer/cargo/ui_act drives the station supply shuttle (send,
	// loan, approve, add, ...) with nothing but hidden buttons in front of it. This
	// terminal shares its catalogue but must never act on those, so only its own two
	// actions reach the parent.
	if(!(action in list("recalc", "dispatch")))
		return TRUE
	. = ..()
	if(.)
		return TRUE
	var/mob/user = ui.user
	if(!can_trade(user))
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

/// The six tiles of a loading pad attached to one side of the console: three
/// wide, two deep.
/obj/machinery/computer/outpost_trade/proc/pad_side(turf/origin, side)
	var/list/tiles = list()
	var/turf/center = origin
	for(var/depth in 1 to 2)
		center = get_step(center, side)
		tiles += list(center, get_step(center, turn(side, 90)), get_step(center, turn(side, -90)))
	return tiles

/// Mapped markers define the pad explicitly and win over `dir`, so the console
/// can face the corridor while the platform sits behind it. A complete set of six
/// markers is searched for on every side; without any marker the plain floor tiles
/// in front (`dir`) remain the pad, so a terminal spawned anywhere still gets its
/// lift. A half-marked pad, or a blocked side, is refused.
/obj/machinery/computer/outpost_trade/proc/pad_turfs()
	var/turf/origin = get_turf(src)
	if(!origin)
		return list()
	var/area/our_area = get_area(src)
	var/list/facing = pad_side(origin, dir)
	var/facing_usable = TRUE
	var/facing_marked = 0
	for(var/turf/tile as anything in facing)
		if(!isfloorturf(tile) || get_area(tile) != our_area)
			facing_usable = FALSE
		else if(locate(/obj/effect/outpost_trade_pad) in tile)
			facing_marked++
	if(facing_marked == length(facing))
		return facing
	for(var/side in list(NORTH, SOUTH, EAST, WEST) - dir)
		var/list/tiles = pad_side(origin, side)
		var/marked = 0
		var/usable = TRUE
		for(var/turf/tile as anything in tiles)
			if(!isfloorturf(tile) || get_area(tile) != our_area)
				usable = FALSE
				break
			if(locate(/obj/effect/outpost_trade_pad) in tile)
				marked++
		if(usable && marked == length(tiles))
			return tiles
	// Markers in front that do not cover all six tiles leave the mapper's intent unclear.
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
		lift_hold[order_crate] = list("loc" = pad[1], "pixel_x" = order_crate.pixel_x, "pixel_y" = order_crate.pixel_y, "layer" = order_crate.layer, "vis_flags" = order_crate.vis_flags)
	quote = null
	quote_version++
	// Locked from here on: the cycle itself runs asynchronously, and a second
	// dispatch must not charge another order before it has even started.
	cycling = TRUE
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
	var/list/pad = pad_turfs()
	if(length(pad) != 6)
		// The pad broke between validation and the cycle: hand the paid crate straight back.
		land_batch()
		cycling = FALSE
		status_report = "The loading pad is unavailable; the order was returned to the pad."
		return
	var/list/geometry = lift_geometry(pad)
	playsound(pad[1], 'sound/machines/asrs_lowering.ogg', 50, FALSE)
	// The four corner effects anchor the shaft and play the 21-frame descent; the
	// mirror joins them for the cycle only.
	lift_SW.forceMove(geometry["sw"])
	lift_SE.forceMove(geometry["se"])
	lift_NW.forceMove(geometry["nw"])
	lift_NE.forceMove(geometry["ne"])
	hide_pad_markings(plate_turfs(geometry))
	set_lift_state("supply_elevator_lowering")
	set_lift_mirror(TRUE)
	take_batch(pad, geometry)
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
		load_order(order_crate, pad[1], geometry)
	playsound(pad[1], 'sound/machines/asrs_raising.ogg', 50, FALSE)
	set_lift_state("supply_elevator_raising")
	animate(lift_animation, pixel_x = 0, pixel_y = 0, time = 2 SECONDS * speed)
	sleep(OUTPOST_TRADE_LIFT_TIME * speed)
	if(QDELETED(src))
		return
	// The platform docks raised: drop the mirror first, then show the closed plate and
	// hand the riders back onto the pad.
	set_lift_mirror(FALSE)
	set_lift_state("supply_elevator_raised")
	land_batch()
	sleep(5 * speed)
	if(QDELETED(src))
		return
	cycling = FALSE
	status_report = "Cycle complete: +[payout] cr sale. Orders and staged cargo are back on the pad."

/// Every rooted pad object rides the platform down, like the CMSS13 shuttle area:
/// accepted exports settle below, everything else returns with the next raise.
/// Riders are drawn where they stood, relative to the plate's south-west corner.
/obj/machinery/computer/outpost_trade/proc/take_batch(list/pad, list/geometry)
	var/list/riders = list()
	for(var/turf/tile as anything in pad)
		for(var/obj/cargo in tile)
			if(!cargo.anchored && (isitem(cargo) || istype(cargo, /obj/structure/closet/crate) || istype(cargo, /obj/structure/ore_box)))
				riders += cargo
	for(var/obj/cargo as anything in riders)
		var/atom/original_loc = cargo.loc
		lift_hold[cargo] = list("loc" = original_loc, "pixel_x" = cargo.pixel_x, "pixel_y" = cargo.pixel_y, "layer" = cargo.layer, "vis_flags" = cargo.vis_flags)
		ride_mirror(cargo, (original_loc.x - geometry["anchor_x"]) * 32, (original_loc.y - geometry["anchor_y"]) * 32)

/// Draw an object inside the cargo mirror. A vis_contents atom without a loc is
/// drawn at its holder's position plus its own pixel offsets, so the rider is
/// pinned to the mirror: it inherits the mirror's floor plane (the inset blend
/// clips to the plate there) and sits one step above the mirror's own art.
/obj/machinery/computer/outpost_trade/proc/ride_mirror(obj/cargo, offset_x, offset_y)
	cargo.pixel_x = offset_x + cargo.pixel_x
	cargo.pixel_y = offset_y + cargo.pixel_y
	cargo.layer = OUTPOST_TRADE_LIFT_MIRROR_LAYER + 0.1
	cargo.vis_flags |= VIS_INHERIT_PLANE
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
/obj/machinery/computer/outpost_trade/proc/load_order(obj/structure/closet/crate/crate, turf/landing, list/geometry)
	ride_mirror(crate, (landing.x - geometry["anchor_x"]) * 32, (landing.y - geometry["anchor_y"]) * 32)

/// The platform is raised: hand every rider back onto the pad it left from.
/obj/machinery/computer/outpost_trade/proc/land_batch()
	for(var/obj/cargo as anything in lift_hold)
		if(QDELETED(cargo))
			continue
		var/list/state = lift_hold[cargo]
		cargo.forceMove(state["loc"])
		cargo.pixel_x = state["pixel_x"]
		cargo.pixel_y = state["pixel_y"]
		cargo.layer = state["layer"]
		cargo.vis_flags = state["vis_flags"] || 0
	lift_hold.Cut()
	lift_animation.vis_contents.Cut()

/obj/machinery/computer/outpost_trade/proc/set_lift_state(state)
	for(var/obj/effect/elevator/corner in list(lift_SW, lift_SE, lift_NW, lift_NE))
		corner.icon_state = state

/// The cargo mirror belongs to the plate's corners only while the platform moves.
/obj/machinery/computer/outpost_trade/proc/set_lift_mirror(attached)
	for(var/obj/effect/elevator/corner in list(lift_SW, lift_SE, lift_NW, lift_NE))
		if(attached)
			if(!(lift_animation in corner.vis_contents))
				corner.vis_contents += lift_animation
		else
			corner.vis_contents -= lift_animation

/// Floor markings lie on top of the plate; hide them for the cycle so they do not
/// float over the open shaft while the platform is down.
/obj/machinery/computer/outpost_trade/proc/hide_pad_markings(list/tiles)
	pad_markings = list()
	for(var/turf/tile as anything in tiles)
		for(var/obj/effect/turf_decal/marking in tile)
			pad_markings[marking] = marking.alpha
			marking.alpha = 0

/obj/machinery/computer/outpost_trade/proc/show_pad_markings()
	if(isnull(pad_markings))
		return
	for(var/obj/effect/turf_decal/marking as anything in pad_markings)
		if(!QDELETED(marking))
			marking.alpha = pad_markings[marking]
	pad_markings = null

#undef OUTPOST_TRADE_MAX_PACKS
#undef OUTPOST_TRADE_SCAN_LIMIT
#undef OUTPOST_TRADE_LIFT_TIME
#undef OUTPOST_TRADE_LIFT_HOLD
#undef OUTPOST_TRADE_LIFT_SLOPE_X
#undef OUTPOST_TRADE_LIFT_SLOPE_Y
#undef OUTPOST_TRADE_LIFT_LAYER
#undef OUTPOST_TRADE_LIFT_MIRROR_LAYER
