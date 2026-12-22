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
	var/obj/machinery/computer/outpost_trade/buy/buyer = allocate(/obj/machinery/computer/outpost_trade/buy, start)
	var/obj/structure/outpost_trade_outlet/outlet = allocate(/obj/structure/outpost_trade_outlet, get_step(start, EAST))
	outlet.setDir(NORTH)
	var/turf/output = outlet.output_turf()
	TRADE_ASSERT(output && buyer.outlet() == outlet, "Supply terminal must resolve its adjacent outlet.")
	var/list/cart = list("[/datum/supply_pack/goody/toolbox]" = 1, "[/datum/supply_pack/goody/firstaid_single]" = 1)
	var/cost = buyer.market_profile.offer_price(/datum/supply_pack/goody/toolbox, account) + buyer.market_profile.offer_price(/datum/supply_pack/goody/firstaid_single, account) + buyer.market_profile.packaging_fee
	TRADE_ASSERT(cost > 0, "Public supply packs must have a positive price.")
	var/initial_balance = account.account_balance
	buyer.purchase(account, cart, cost - 1)
	TRADE_ASSERT(account.account_balance == initial_balance && !outlet.pending_crate, "A stale price must not cause payment or delivery.")
	account.account_balance = cost - 1
	buyer.purchase(account, cart, cost)
	TRADE_ASSERT(account.account_balance == cost - 1 && !outlet.pending_crate, "Insufficient funds must not create a crate.")
	account.account_balance = initial_balance
	var/obj/item/blocker = allocate(/obj/item/wrench, output)
	buyer.purchase(account, cart, cost)
	var/obj/structure/closet/crate/receipt = outlet.pending_crate
	TRADE_ASSERT(receipt && account.account_balance == initial_balance - cost, "A valid purchase charges once and stages one crate.")
	TRADE_ASSERT(locate(/obj/item/storage/toolbox/mechanical) in receipt, "The order must include the toolbox.")
	TRADE_ASSERT(locate(/obj/item/storage/medkit/regular) in receipt, "The same crate must contain the first aid kit.")
	TRADE_ASSERT(receipt.GetComponent(/datum/component/locked_to_account), "The paid crate must be account locked.")
	buyer.purchase(account, cart, cost)
	TRADE_ASSERT(outlet.pending_crate == receipt && account.account_balance == initial_balance - cost, "A busy outlet cannot charge again.")
	deltimer(outlet.delivery_timer)
	outlet.delivery_timer = null
	outlet.deliver()
	TRADE_ASSERT(receipt.loc == outlet, "An obstructed outlet must retain its paid crate.")
	deltimer(outlet.delivery_timer)
	outlet.delivery_timer = null
	blocker.forceMove(start)
	outlet.deliver()
	TRADE_ASSERT(receipt.loc == output && !outlet.pending_crate, "Clearing the exit delivers the original crate exactly once.")
	receipt.forceMove(start)

	starting_iron_stock = SSstock_market.materials_quantity[/datum/material/iron]
	starting_iron_price = SSstock_market.materials_prices[/datum/material/iron]
	var/iron_cost = buyer.market_profile.offer_price(/datum/material/iron, account) + buyer.market_profile.packaging_fee
	TRADE_ASSERT(iron_cost > buyer.market_profile.packaging_fee && starting_iron_stock >= MAX_STACK_SIZE, "The materials market must list iron.")
	var/before_material_purchase = account.account_balance
	buyer.purchase(account, list("[/datum/material/iron]" = 1), iron_cost)
	var/obj/structure/closet/crate/iron_crate = outlet.pending_crate
	TRADE_ASSERT(iron_crate && account.account_balance == before_material_purchase - iron_cost, "The material order must debit the quoted credits.")
	var/obj/item/stack/sheet/iron/iron_stack = locate() in iron_crate
	TRADE_ASSERT(iron_stack && iron_stack.amount == MAX_STACK_SIZE, "A material order must contain a complete stack.")
	TRADE_ASSERT(SSstock_market.materials_quantity[/datum/material/iron] == starting_iron_stock - MAX_STACK_SIZE, "Material purchases must reduce the shared market stock.")
	deltimer(outlet.delivery_timer)
	outlet.delivery_timer = null
	outlet.deliver()
	TRADE_ASSERT(iron_crate.loc == output, "The market order must use the same delivery outlet.")

	var/turf/sales_location = get_step(start, NORTH)
	var/obj/machinery/computer/outpost_trade/sell/seller = allocate(/obj/machinery/computer/outpost_trade/sell, get_step(sales_location, EAST))
	seller.setDir(NORTH)
	var/turf/near_pad = get_step(seller, NORTH)
	for(var/turf/center in list(near_pad, get_step(near_pad, NORTH)))
		for(var/turf/tile in list(center, get_step(center, EAST), get_step(center, WEST)))
			allocate(/obj/effect/outpost_trade_pad, tile)
	TRADE_ASSERT(length(seller.pad_turfs()) == 6, "A complete loading pad must span six marked floors.")
	var/obj/structure/closet/crate/first = allocate(/obj/structure/closet/crate, near_pad)
	var/obj/structure/closet/crate/second = allocate(/obj/structure/closet/crate, get_step(near_pad, EAST))
	var/obj/structure/closet/crate/locked = allocate(/obj/structure/closet/crate, get_step(near_pad, WEST))
	locked.locked = TRUE
	var/obj/item/stack/sheet/cardboard/first_stack = allocate(/obj/item/stack/sheet/cardboard, first, 3)
	var/obj/item/stack/sheet/cardboard/second_stack = allocate(/obj/item/stack/sheet/cardboard, second, 5)
	var/obj/item/stack/sheet/cardboard/locked_stack = allocate(/obj/item/stack/sheet/cardboard, locked, 2)
	var/obj/item/wrench/unsold = allocate(/obj/item/wrench, first)
	iron_crate.forceMove(get_step(near_pad, NORTH))
	qdel(iron_crate.GetComponent(/datum/component/locked_to_account))
	iron_export = seller.find_export(iron_stack)
	TRADE_ASSERT(iron_export, "Iron must use the shared market export rules.")
	iron_elasticity = iron_export.k_elasticity
	iron_was_processing = iron_export in SSprocessing.processing
	iron_export.k_elasticity = 1
	test_export = seller.find_export(first_stack)
	TRADE_ASSERT(test_export, "Cardboard must use the existing export rules.")
	original_elasticity = test_export.k_elasticity
	was_processing = test_export in SSprocessing.processing
	test_export.k_elasticity = 1
	seller.quote = seller.build_quote()
	var/list/entries = seller.quote["entries"]
	TRADE_ASSERT(length(entries) == 3 && !entries[WEAKREF(locked_stack)], "Multiple crates are scanned while locked and unsupported contents are left alone.")
	var/old_balance = account.account_balance
	second_stack.forceMove(start)
	seller.dispatch_sale(account)
	TRADE_ASSERT(account.account_balance == old_balance && !QDELETED(first_stack), "Changing the cargo after appraisal requires a new send.")
	second_stack.forceMove(second)
	seller.quote = seller.build_quote()
	var/payout = seller.quote["total"]
	TRADE_ASSERT(payout > 0, "The new quote should contain both material stacks.")
	seller.dispatch_sale(account)
	TRADE_ASSERT(account.account_balance == old_balance + payout, "A multi-stack sale pays the exact accepted quote.")
	TRADE_ASSERT(QDELETED(first_stack) && QDELETED(second_stack) && QDELETED(iron_stack), "Accepted stacks must be consumed.")
	TRADE_ASSERT(SSstock_market.materials_quantity[/datum/material/iron] == starting_iron_stock, "Selling purchased iron must return it to the shared market stock.")
	TRADE_ASSERT(!QDELETED(first) && !QDELETED(second) && !QDELETED(locked) && unsold.loc == first && locked_stack.loc == locked, "Containers and rejected cargo must remain intact.")
	TRADE_ASSERT(seller.last_sale_value == payout && seller.last_sale_account_id == account.account_id, "The completed batch is reported post-factum.")
	seller.dispatch_sale(account)
	TRADE_ASSERT(account.account_balance == old_balance + payout, "Sending the same sale twice cannot pay twice.")

#undef TRADE_ASSERT
#endif
