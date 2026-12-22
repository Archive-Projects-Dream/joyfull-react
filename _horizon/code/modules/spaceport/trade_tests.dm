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

/datum/unit_test/outpost_trade/Run()
	var/datum/bank_account/account = allocate(/datum/bank_account, "Outpost trade test", null, 1, FALSE)
	account.account_balance = 10000
	var/turf/start = run_loc_floor_bottom_left
	// One unified terminal: the six marked tiles to the north are its freight-elevator pad.
	var/obj/machinery/computer/outpost_trade/terminal = allocate(/obj/machinery/computer/outpost_trade, start)
	terminal.setDir(NORTH)
	var/turf/near_pad = get_step(start, NORTH)
	for(var/turf/center in list(near_pad, get_step(near_pad, NORTH)))
		for(var/turf/tile in list(center, get_step(center, EAST), get_step(center, WEST)))
			allocate(/obj/effect/outpost_trade_pad, tile)
	TRADE_ASSERT(length(terminal.pad_turfs()) == 6, "A complete loading pad must span six marked floors.")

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
	// A full elevator cycle raises exactly one account-locked crate onto the pad.
	TRADE_ASSERT(terminal.dispatch(account, cart, cost, 0) == "Dispatched. Watch the loading pad: the elevator is leaving.", "A valid dispatch reports the cycle.")
	TRADE_ASSERT(account.account_balance == initial_balance - cost, "A valid order charges once per cycle.")
	var/obj/structure/closet/crate/cardboard/order
	for(var/obj/structure/closet/crate/cardboard/landed in near_pad)
		order = landed
	TRADE_ASSERT(order, "The ordered crate must land on the loading pad.")
	TRADE_ASSERT(locate(/obj/item/storage/toolbox/mechanical) in order, "The order must include the toolbox.")
	TRADE_ASSERT(locate(/obj/item/storage/medkit/regular) in order, "The same crate must contain the first aid kit.")
	TRADE_ASSERT(order.GetComponent(/datum/component/locked_to_account), "The paid crate must be account locked.")
	TRADE_ASSERT(terminal.lift_NW.loc && terminal.lift_NW.icon_state == "supply_elevator_raised", "The raised plate must stay anchored on the pad between cycles.")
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
	// Sell the purchased iron through the same elevator: unlock it and stage it on the pad.
	order.forceMove(start)
	iron_crate.forceMove(get_step(near_pad, NORTH))
	qdel(iron_crate.GetComponent(/datum/component/locked_to_account))
	iron_export = terminal.find_export(iron_stack)
	TRADE_ASSERT(iron_export, "Iron must use the shared market export rules.")
	iron_elasticity = iron_export.k_elasticity
	iron_was_processing = iron_export in SSprocessing.processing
	iron_export.k_elasticity = 1
	test_export = terminal.find_export(first_stack)
	TRADE_ASSERT(test_export, "Cardboard must use the existing export rules.")
	original_elasticity = test_export.k_elasticity
	was_processing = test_export in SSprocessing.processing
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

	// One cycle can sell a batch and raise an order at the same time.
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

#undef TRADE_ASSERT
#endif
