/*
 * ## Thruster assemblies
 *
 * Crafting recipes that assemble the ship engines used by custom shuttles straight
 * from stock materials and parts, without a circuit imprinter. Engines come off
 * the bench unfastened: drag them onto the ship deck, wrench them down, then weld
 * them in to finish installation.
 *
 * Remember the fuel: ion thrusters draw from the ship's powernet, while plasma and
 * expulsion thrusters need a fueled engine heater bolted on the adjacent tile,
 * facing the same way as the engine.
 */
/datum/crafting_recipe/ion_thruster
	name = "Ion Thruster"
	result = /obj/machinery/power/shuttle_engine/ship/electric
	reqs = list(
		/obj/item/stack/sheet/plasteel = 4,
		/obj/item/stack/cable_coil = 5,
		/obj/item/stock_parts/capacitor = 3,
		/obj/item/stock_parts/micro_laser = 3,
	)
	tool_behaviors = list(TOOL_SCREWDRIVER, TOOL_WRENCH)
	time = 6 SECONDS
	category = CAT_CONSTRUCTION
	crafting_flags = CRAFT_CHECK_DENSITY | CRAFT_ONE_PER_TURF

/datum/crafting_recipe/plasma_thruster
	name = "Plasma Thruster"
	result = /obj/machinery/power/shuttle_engine/ship/fueled/plasma
	reqs = list(
		/obj/item/stack/sheet/plasteel = 4,
		/obj/item/stack/sheet/mineral/plasma = 2,
		/obj/item/stack/cable_coil = 5,
		/obj/item/stock_parts/capacitor = 2,
		/obj/item/stock_parts/micro_laser = 1,
	)
	tool_behaviors = list(TOOL_SCREWDRIVER, TOOL_WRENCH)
	time = 6 SECONDS
	category = CAT_CONSTRUCTION
	crafting_flags = CRAFT_CHECK_DENSITY | CRAFT_ONE_PER_TURF

/datum/crafting_recipe/expulsion_thruster
	name = "Expulsion Thruster"
	result = /obj/machinery/power/shuttle_engine/ship/fueled/expulsion
	reqs = list(
		/obj/item/stack/sheet/plasteel = 4,
		/obj/item/stack/cable_coil = 5,
		/obj/item/stock_parts/servo = 2,
		/obj/item/stock_parts/matter_bin = 2,
	)
	tool_behaviors = list(TOOL_SCREWDRIVER, TOOL_WRENCH)
	time = 6 SECONDS
	category = CAT_CONSTRUCTION
	crafting_flags = CRAFT_CHECK_DENSITY | CRAFT_ONE_PER_TURF
