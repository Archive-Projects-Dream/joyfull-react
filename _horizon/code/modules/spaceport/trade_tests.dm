#ifdef UNIT_TESTS

#define TRADE_ASSERT(condition, message) if(!(condition)) { return Fail(message, __FILE__, __LINE__) }

/datum/unit_test/outpost_trade
	normal_floor_required = TRUE
	var/datum/export/test_export
	var/original_elasticity
	var/was_processing
	var/datum/export/iron_export
	var/iron_elasticity
	var/iron_was_processing
	var/starting_iron_stock
	var/starting_iron_price

/datum/unit_test/outpost_trade/Destroy()
	if(test_export)
		test_export.k_elasticity = original_elasticity
		if(!was_processing)
			SSprocessing.processing -= test_export
	if(iron_export)
		iron_export.k_elasticity = iron_elasticity
		if(!iron_was_processing)
			SSprocessing.processing -= iron_export
	if(!isnull(starting_iron_stock))
		SSstock_market.materials_quantity[/datum/material/iron] = starting_iron_stock
		SSstock_market.materials_prices[/datum/material/iron] = starting_iron_price
	return ..()

/datum/unit_test/outpost_trade/proc/mark_pad(obj/machinery/computer/outpost_trade/terminal, turf/origin, side)
	var/list/pad = terminal.pad_side(origin, side)
	for(var/turf/tile as anything in pad)
		allocate(/obj/effect/outpost_trade_pad, tile)
	return pad

/datum/unit_test/outpost_trade/Run()
	var/datum/bank_account/account = allocate(/datum/bank_account, "Outpost trade test", null, 1, FALSE)
	account.account_balance = 10000
	var/turf/floor_origin = run_loc_floor_bottom_left
	// Console sits two tiles in from the south-west corner so a 5x5 pad fits behind it.
	var/turf/start = locate(floor_origin.x + 2, floor_origin.y + 1, floor_origin.z)
	var/obj/machinery/computer/outpost_trade/terminal = allocate(/obj/machinery/computer/outpost_trade, start)
	terminal.setDir(SOUTH)
	var/list/pad = mark_pad(terminal, start, NORTH)
	TRADE_ASSERT(length(pad) == 25, "A 5x5 pad must be generated behind the console.")
	TRADE_ASSERT(length(terminal.pad_turfs()) == 25, "A complete marked pad behind the console must be found regardless of the console's dir.")
	var/turf/near_pad = pad[1]

	var/list/cart = list("[/datum/supply_pack/goody/toolbox]" = 1, "[/datum/supply_pack/goody/firstaid_single]" = 1)
	var/cost = terminal.market_profile.offer_price(/datum/supply_pack/goody/toolbox, account) + terminal.market_profile.offer_price(/datum/supply_pack/goody/firstaid_single, account) + terminal.market_profile.packaging_fee
	TRADE_ASSERT(cost > 0, "Public supply packs must have a positive price.")
	var/initial_balance = account.account_balance
	TRADE_ASSERT(terminal.dispatch(account, cart, cost - 1, 0) == "Order or price changed. Review the cart.", "A stale price must not start the elevator.")
	TRADE_ASSERT(account.account_balance == initial_balance, "A stale price must not charge the account.")
	account.account_balance = cost - 1
	TRADE_ASSERT(terminal.dispatch(account, cart, cost, 0) == "Insufficient funds.", "An unpaid order must not start the elevator.")
	account.account_balance = initial_balance
	var/mob/living/carbon/human/stander = allocate(/mob/living/carbon/human/consistent, near_pad)
	TRADE_ASSERT(terminal.dispatch(account, cart, cost, 0) == "Clear the loading pad before dispatching.", "CMSS13's forbidden-atoms check must refuse to lower with crew on the pad.")
	TRADE_ASSERT(account.account_balance == initial_balance, "A refused dispatch must not charge the account.")
	qdel(stander)
	TRADE_ASSERT(terminal.dispatch(account, cart, cost, 0) == "Dispatched. Watch the loading pad: the elevator is leaving.", "A valid dispatch reports the cycle.")
	TRADE_ASSERT(account.account_balance == initial_balance - cost, "A valid order charges once per cycle.")
	var/obj/structure/closet/crate/cardboard/order
	for(var/obj/structure/closet/crate/cardboard/landed in near_pad)
		order = landed
	TRADE_ASSERT(order, "The ordered crate must land on the loading pad.")
	TRADE_ASSERT(locate(/obj/item/storage/toolbox/mechanical) in order, "The order must include the toolbox.")
	TRADE_ASSERT(locate(/obj/item/storage/medkit/regular) in order, "The same crate must contain the first aid kit.")
	TRADE_ASSERT(order.GetComponent(/datum/component/locked_to_account), "The paid crate must be account locked.")
	TRADE_ASSERT(isnull(terminal.lift_NW.loc), "CMSS13 hides the shaft effects as soon as the platform is back.")
	TRADE_ASSERT(terminal.lift_animation in terminal.lift_SW.vis_contents, "The cargo mirror stays attached to the corner copies.")
	TRADE_ASSERT(terminal.lift_SE.pixel_x == -128 && terminal.lift_NW.pixel_y == -128 && terminal.lift_NE.pixel_x == -128 && terminal.lift_NE.pixel_y == -128, "The four corners must align their 160x160 copies with CMSS13's -128 shifts.")
	TRADE_ASSERT(!terminal.cycling, "The cycle must finish cleanly.")

	starting_iron_stock = SSstock_market.materials_quantity[/datum/material/iron]
	starting_iron_price = SSstock_market.materials_prices[/datum/material/iron]
	var/iron_cost = terminal.market_profile.offer_price(/datum/material/iron, account) + terminal.market_profile.packaging_fee
	TRADE_ASSERT(iron_cost > terminal.market_profile.packaging_fee && starting_iron_stock >= MAX_STACK_SIZE, "The materials market must list iron.")
	var/before_material_purchase = account.account_balance
	terminal.dispatch(account, list("[/datum/material/iron]" = 1), iron_cost, 0)
	var/obj/structure/closet/crate/iron_crate
	for(var/obj/structure/closet/crate/cardboard/landed in near_pad)
		if(landed != order)
			iron_crate = landed
	TRADE_ASSERT(iron_crate && account.account_balance == before_material_purchase - iron_cost, "The material order must debit the quoted credits.")
	var/obj/item/stack/sheet/iron/iron_stack = locate() in iron_crate
	TRADE_ASSERT(iron_stack && iron_stack.amount == MAX_STACK_SIZE, "A material order must contain a complete stack.")
	TRADE_ASSERT(SSstock_market.materials_quantity[/datum/material/iron] == starting_iron_stock - MAX_STACK_SIZE, "Material purchases must reduce the shared market stock.")

	var/obj/structure/closet/crate/first = allocate(/obj/structure/closet/crate, get_step(near_pad, EAST))
	var/obj/structure/closet/crate/second = allocate(/obj/structure/closet/crate, get_step(near_pad, WEST))
	var/obj/structure/closet/crate/locked = allocate(/obj/structure/closet/crate, get_step(near_pad, NORTH))
	locked.locked = TRUE
	var/obj/item/stack/sheet/cardboard/first_stack = allocate(/obj/item/stack/sheet/cardboard, first, 3)
	var/obj/item/stack/sheet/cardboard/second_stack = allocate(/obj/item/stack/sheet/cardboard, second, 5)
	var/obj/item/stack/sheet/cardboard/locked_stack = allocate(/obj/item/stack/sheet/cardboard, locked, 2)
	var/obj/item/wrench/unsold = allocate(/obj/item/wrench, first)
	order.forceMove(start)
	iron_crate.forceMove(get_step(near_pad, NORTH))
	qdel(iron_crate.GetComponent(/datum/component/locked_to_account))
	iron_export = terminal.find_export(iron_stack)
	TRADE_ASSERT(iron_export, "Iron must use the shared market export rules.")
	iron_elasticity = iron_export.k_elasticity
	iron_was_processing = (iron_export in SSprocessing.processing)
	iron_export.k_elasticity = 1
	test_export = terminal.find_export(first_stack)
	TRADE_ASSERT(test_export, "Cardboard must use the existing export rules.")
	original_elasticity = test_export.k_elasticity
	was_processing = (test_export in SSprocessing.processing)
	test_export.k_elasticity = 1
	terminal.quote = terminal.build_quote()
	terminal.quote_account_id = account.account_id
	var/list/entries = terminal.quote["entries"]
	TRADE_ASSERT(length(entries) == 3 && !entries[WEAKREF(locked_stack)], "Multiple crates are scanned while locked and unsupported contents are left alone.")
	var/old_balance = account.account_balance
	second_stack.forceMove(start)
	TRADE_ASSERT(findtext(terminal.dispatch(account, null, 0, 0), "changed") > 0, "A moved stack must invalidate the quote.")
	TRADE_ASSERT(account.account_balance == old_balance && !QDELETED(first_stack), "Changing the cargo after appraisal requires a new send.")
	second_stack.forceMove(second)
	terminal.quote = terminal.build_quote()
	terminal.quote_account_id = account.account_id
	var/payout = terminal.quote["total"]
	TRADE_ASSERT(payout > 0, "The new quote should contain both material stacks.")
	terminal.dispatch(account, null, 0, 0)
	TRADE_ASSERT(account.account_balance == old_balance + payout, "A multi-stack sale pays the exact accepted quote.")
	TRADE_ASSERT(QDELETED(first_stack) && QDELETED(second_stack) && QDELETED(iron_stack), "Accepted stacks must settle below.")
	TRADE_ASSERT(SSstock_market.materials_quantity[/datum/material/iron] == starting_iron_stock, "Selling purchased iron must return it to the shared market stock.")
	TRADE_ASSERT(!QDELETED(first) && first.loc == get_step(near_pad, EAST) && !QDELETED(second) && second.loc == get_step(near_pad, WEST) && !QDELETED(locked) && locked.loc == get_step(near_pad, NORTH), "Containers ride the platform and return to their pad tiles.")
	TRADE_ASSERT(unsold.loc == first && locked_stack.loc == locked, "Unsupported cargo must return inside its container.")
	TRADE_ASSERT(terminal.last_sale_value == payout && terminal.last_sale_account_id == account.account_id, "The completed batch is reported post-factum.")
	terminal.dispatch(account, null, 0, 0)
	TRADE_ASSERT(account.account_balance == old_balance + payout, "Sending the same sale twice cannot pay twice.")

	var/obj/item/stack/sheet/cardboard/third_stack = allocate(/obj/item/stack/sheet/cardboard, first, 2)
	terminal.quote = terminal.build_quote()
	terminal.quote_account_id = account.account_id
	var/payout2 = terminal.quote["total"]
	TRADE_ASSERT(payout2 > 0, "The combined cycle needs a fresh sale batch.")
	var/combined_before = account.account_balance
	var/toolbox_cost = terminal.market_profile.offer_price(/datum/supply_pack/goody/toolbox, account) + terminal.market_profile.packaging_fee
	terminal.dispatch(account, list("[/datum/supply_pack/goody/toolbox]" = 1), toolbox_cost, 0)
	TRADE_ASSERT(account.account_balance == combined_before - toolbox_cost + payout2, "One elevator cycle sells the batch and raises the order together.")
	TRADE_ASSERT(QDELETED(third_stack), "The combined cycle must settle the sale below.")
	var/obj/structure/closet/crate/cardboard/combined_order
	for(var/obj/structure/closet/crate/cardboard/landed in near_pad)
		combined_order = landed
	TRADE_ASSERT(combined_order && locate(/obj/item/storage/toolbox/mechanical) in combined_order, "The combined cycle must raise the ordered crate.")
	TRADE_ASSERT(terminal.lift_hold.len == 0, "The elevator hold must empty after every cycle.")

	var/list/geometry = terminal.lift_geometry(pad)
	var/turf/southwest = geometry["sw"]
	TRADE_ASSERT(southwest.x == start.x - 2 && southwest.y == start.y + 1, "The 5x5 pad is centred on the console and starts one tile north.")
	var/turf/first_loc = get_step(near_pad, EAST)
	var/turf/second_loc = get_step(near_pad, WEST)
	var/first_pixel = first.pixel_x
	var/second_pixel = second.pixel_x
	var/first_layer = first.layer
	terminal.take_batch(pad)
	TRADE_ASSERT(isnull(first.loc) && isnull(second.loc), "Loose pad cargo leaves the real tiles while the shaft is open.")
	TRADE_ASSERT(first.pixel_x == first_pixel + (first_loc.x - southwest.x) * 32 && second.pixel_x == second_pixel + (second_loc.x - southwest.x) * 32, "Riders keep their pad position inside the cargo mirror.")
	TRADE_ASSERT((southwest in terminal.lift_animation.vis_contents) && (first in terminal.lift_animation.vis_contents), "The mirror carries both the pad turfs and the staged cargo.")
	terminal.land_batch()
	TRADE_ASSERT(first.loc == first_loc && first.pixel_x == first_pixel && first.pixel_y == 0 && first.layer == first_layer, "Landing must restore the rider's tile, offsets and layer.")

	var/mob/living/carbon/human/consistent/operator = allocate(/mob/living/carbon/human/consistent, get_step(start, SOUTH))
	operator.equipOutfit(/datum/outfit/job/assistant/consistent)
	var/obj/item/card/id/advanced/card = operator.wear_id
	if(card)
		card.registered_account = null
	var/list/no_account = terminal.ui_data(operator)
	TRADE_ASSERT(no_account["pad"], "Without a bank card the window must still describe the pad.")
	TRADE_ASSERT(isnull(no_account["account_id"]) && isnull(no_account["balance"]), "Without a bank card the window must offer no checkout.")
	card.registered_account = account
	var/list/window = terminal.ui_data(operator)
	var/list/window_static = terminal.ui_static_data(operator)
	TRADE_ASSERT(window["account"] == account.account_holder && window["account_id"] == account.account_id && window["balance"] == account.account_balance, "The window must carry the operator's account, its id and balance.")
	var/window_toolbox_price = terminal.market_profile.offer_price(/datum/supply_pack/goody/toolbox, account)
	TRADE_ASSERT(window["packaging_fee"] == terminal.market_profile.packaging_fee && window["max_order"] == window_static["max_packs"] && window["offers"]["[/datum/supply_pack/goody/toolbox]"]["price"] == window_toolbox_price, "The window must price the catalogue the way dispatch charges it.")
	TRADE_ASSERT(length(window_static["materials"]) == length(terminal.market_profile.catalogue_materials) && length(window_static["catalogue"]["groups"]) > 0, "The window must receive the shared catalogue and the material offers.")
	var/obj/item/stack/sheet/cardboard/window_stack = allocate(/obj/item/stack/sheet/cardboard, first, 2)
	var/datum/tgui/ui = new(operator, terminal, "OutpostTrade", terminal.name)
	TRADE_ASSERT(terminal.ui_act("recalc", list("account_id" = -1), ui, ui.state) == TRUE && !terminal.quote, "A scan sent for another account must be ignored.")
	terminal.ui_act("recalc", list("account_id" = account.account_id), ui, ui.state)
	var/list/scanned = terminal.ui_data(operator)
	TRADE_ASSERT(scanned["has_quote"] && scanned["sale_total"] == terminal.quote["total"] && length(scanned["rows"]) == 1 && scanned["version"] == terminal.quote_version, "A scan from the window must appraise the pad and return the quote it will pay.")
	var/list/window_cart = list("[/datum/supply_pack/goody/toolbox]" = 1)
	var/stale_balance = account.account_balance
	terminal.ui_act("dispatch", list("cart" = window_cart, "total" = toolbox_cost, "account_id" = account.account_id, "version" = terminal.quote_version - 1), ui, ui.state)
	TRADE_ASSERT(account.account_balance == stale_balance && !terminal.cycling && !QDELETED(window_stack), "A dispatch drawn from a stale scan must be refused.")
	terminal.ui_act("dispatch", list("cart" = window_cart, "total" = toolbox_cost, "account_id" = account.account_id, "version" = terminal.quote_version), ui, ui.state)
	TRADE_ASSERT(terminal.cycling && account.account_balance == stale_balance - toolbox_cost, "A dispatch from the window must charge the order and start the cycle.")
	for(var/wait in 1 to 300)
		if(!terminal.cycling)
			break
		sleep(2)
	TRADE_ASSERT(!terminal.cycling, "The cycle started from the window must finish.")
	TRADE_ASSERT(account.account_balance == stale_balance - toolbox_cost + scanned["sale_total"] && QDELETED(window_stack), "The window's dispatch must settle the scanned sale together with the order.")
	var/obj/structure/closet/crate/cardboard/window_order
	for(var/obj/structure/closet/crate/cardboard/landed in near_pad)
		if(landed != combined_order)
			window_order = landed
	TRADE_ASSERT(window_order && (locate(/obj/item/storage/toolbox/mechanical) in window_order), "The order placed from the window must land on the pad.")
	TRADE_ASSERT(unsold.loc == first && terminal.lift_hold.len == 0, "The window's cycle must return the unsold cargo and empty the hold.")
	qdel(ui)

	var/list/markers = list()
	for(var/turf/tile in pad)
		var/obj/effect/outpost_trade_pad/marker = locate(/obj/effect/outpost_trade_pad) in tile
		if(marker)
			markers += marker
	for(var/obj/effect/outpost_trade_pad/marker in markers)
		qdel(marker)
	terminal.setDir(NORTH)
	TRADE_ASSERT(length(terminal.pad_turfs()) == 25, "An unmarked terminal must keep the 5x5 floor tiles in front as its pad.")
	allocate(/obj/effect/outpost_trade_pad, near_pad)
	TRADE_ASSERT(!length(terminal.pad_turfs()), "A partially marked pad must be refused.")

#undef TRADE_ASSERT
#endif
