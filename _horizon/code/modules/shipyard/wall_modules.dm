/*
 * ## Wall modules
 *
 * Machinery bolted straight onto the hull walls of a player-built ship. The
 * standard construction flow raises the wall first (girder + hull section),
 * then these modules are bolted onto the finished wall tile from either face,
 * like wall frames. Because they sit on the wall turfs themselves they move
 * and rotate with the ship, and they drop off as components when the wall
 * under them is torn down.
 *
 * * RCS thruster pods raise the orbital RCS authority of the ship they are
 *   bolted to, see get_rcs_module_scale in orbital_shuttle_flight.dm.
 * * Headlight arrays are toggleable flood lights for EVA work around the hull.
 * * Crash bars are ablative armor covering the wall tile they are bolted to.
 *
 * Sprites reuse the nearest stock analogs (burst engine, flood light, grille)
 * until dedicated hull module art lands with the shipbreaking port.
 */
/obj/item/wall_module
	name = "wall module"
	desc = "A bolt-on module for ship hull walls."
	icon = 'icons/turf/shuttle.dmi'
	lefthand_file = 'icons/mob/inhands/items/sheets_lefthand.dmi'
	righthand_file = 'icons/mob/inhands/items/sheets_righthand.dmi'
	inhand_icon_state = "sheet-titanium"
	w_class = WEIGHT_CLASS_BULKY
	force = 8
	throwforce = 10
	throw_speed = 1
	throw_range = 3
	attack_verb_continuous = list("bashes", "batters", "bludgeons")
	attack_verb_simple = list("bash", "batter", "bludgeon")
	/// The structure this module becomes when bolted onto a hull wall.
	var/structure_type = /obj/structure/hull_module
	/// How long bolting this module onto a wall takes.
	var/install_time = 2 SECONDS

/obj/item/wall_module/examine(mob/user)
	. = ..()
	. += span_notice("Bolt it onto a wall to mount it, on either face of the plating.")

/obj/item/wall_module/interact_with_atom(atom/interacting_with, mob/living/user, list/modifiers)
	. = ..()
	if(.)
		return
	if(!iswallturf(interacting_with))
		return NONE
	var/turf/closed/wall/target_wall = interacting_with
	var/install_face = get_dir(target_wall, get_turf(user))
	if(!(install_face in GLOB.cardinals))
		balloon_alert(user, "stand next to the wall!")
		return ITEM_INTERACT_BLOCKING
	if(locate(/obj/structure/hull_module) in target_wall)
		balloon_alert(user, "already a module on this wall!")
		return ITEM_INTERACT_BLOCKING
	balloon_alert(user, "bolting module...")
	if(!do_after(user, install_time, target_wall))
		return ITEM_INTERACT_BLOCKING
	if(QDELETED(target_wall) || !iswallturf(target_wall))
		balloon_alert(user, "wall is gone!")
		return ITEM_INTERACT_BLOCKING
	var/obj/structure/hull_module/module = new structure_type(target_wall)
	module.setDir(install_face)
	playsound(src, 'sound/items/tools/ratchet.ogg', 50, TRUE)
	transfer_fingerprints_to(module)
	qdel(src)
	return ITEM_INTERACT_SUCCESS

/obj/item/wall_module/rcs
	name = "RCS thruster pod"
	desc = "A bolt-on reaction control pod for hull walls. Every pod mounted on a ship raises its RCS authority during supercruise flight."
	icon_state = "burst_r"
	structure_type = /obj/structure/hull_module/rcs
	custom_materials = list(/datum/material/alloy/plasteel = SHEET_MATERIAL_AMOUNT * 2)

/obj/item/wall_module/headlight
	name = "hull headlight array"
	desc = "A bolt-on array of flood lights for hull walls, for EVA work and dark docks. Click it by hand to toggle."
	structure_type = /obj/structure/hull_module/headlight
	custom_materials = list(/datum/material/iron = SHEET_MATERIAL_AMOUNT, /datum/material/glass = SHEET_MATERIAL_AMOUNT * 2)

/obj/item/wall_module/crash_bar
	name = "hull crash bar"
	desc = "A bolt-on grid of hazard-striped bars for hull walls. It takes the hits meant for the plating behind it."
	structure_type = /obj/structure/hull_module/crash_bar
	custom_materials = list(/datum/material/alloy/plasteel = SHEET_MATERIAL_AMOUNT * 3)

/datum/armor/hull_module
	melee = 30
	bullet = 20
	laser = 20
	energy = 20
	bomb = 20
	fire = 80
	acid = 60

/datum/armor/hull_module_crash_bar
	melee = 60
	bullet = 50
	laser = 30
	energy = 30
	bomb = 50
	fire = 90
	acid = 60

/obj/structure/hull_module
	name = "wall module"
	desc = "A module bolted to a hull wall."
	icon = 'icons/turf/shuttle.dmi'
	icon_state = "burst_r"
	density = FALSE
	anchored = TRUE
	obj_flags = CAN_BE_HIT
	max_integrity = 150
	armor_type = /datum/armor/hull_module
	/// The module kit the structure turns back into when unbolted.
	var/obj/item/wall_module/module_type = /obj/item/wall_module
	/// How long wrenching the module off the wall takes.
	var/unfasten_time = 2 SECONDS
	/// The wall turf we are bolted onto, watched so we drop off when it goes.
	var/turf/wall_turf

/obj/structure/hull_module/Initialize(mapload)
	. = ..()
	register_context()
	bind_wall()

/obj/structure/hull_module/Destroy()
	unbind_wall()
	return ..()

/obj/structure/hull_module/examine(mob/user)
	. = ..()
	. += span_notice("It is bolted to the wall behind it and can be removed with a [EXAMINE_HINT("wrench")].")

/// Binds to the wall turf we are sitting on, if it is a wall.
/obj/structure/hull_module/proc/bind_wall()
	unbind_wall()
	wall_turf = get_turf(src)
	if(!iswallturf(wall_turf))
		wall_turf = null
		return
	RegisterSignal(wall_turf, COMSIG_TURF_CHANGE, PROC_REF(on_wall_changed))

/obj/structure/hull_module/proc/unbind_wall()
	if(wall_turf)
		UnregisterSignal(wall_turf, COMSIG_TURF_CHANGE)
		wall_turf = null

/**
 * The wall tile changed under us. The check is deferred a tick so it sees the
 * finished turf, whatever order ChangeTurf sends the signal in.
 */
/obj/structure/hull_module/proc/on_wall_changed()
	SIGNAL_HANDLER
	addtimer(CALLBACK(src, PROC_REF(check_wall)), 0)

/obj/structure/hull_module/proc/check_wall()
	if(QDELETED(src))
		return
	if(wall_turf && iswallturf(wall_turf))
		return
	detach()

/// Drops the module off the wall as its component kit.
/obj/structure/hull_module/proc/detach()
	var/obj/item/wall_module/module = new module_type(drop_location())
	transfer_fingerprints_to(module)
	qdel(src)

/obj/structure/hull_module/wrench_act(mob/living/user, obj/item/tool)
	. = ..()
	balloon_alert(user, "unbolting module...")
	if(!tool.use_tool(src, user, unfasten_time, volume = 50))
		return ITEM_INTERACT_BLOCKING
	detach()
	return ITEM_INTERACT_SUCCESS

/obj/structure/hull_module/add_context(atom/source, list/context, obj/item/held_item, mob/user)
	. = ..()
	if(isnull(held_item))
		return NONE
	if(held_item.tool_behaviour == TOOL_WRENCH)
		context[SCREENTIP_CONTEXT_LMB] = "Unbolt Module"
		return CONTEXTUAL_SCREENTIP_SET
	return NONE

/obj/structure/hull_module/rcs
	name = "RCS thruster pod"
	desc = "A reaction control pod bolted to a hull wall. Its cold gas jets spin and nudge the ship during supercruise flight; every pod mounted on a ship raises its RCS authority."
	icon_state = "burst_r"
	module_type = /obj/item/wall_module/rcs
	max_integrity = 100

/// Follow the same areas as mobile ports, including hulls assembled after map load.
/area
	var/list/orbital_rcs_pods

/obj/structure/hull_module/rcs/Initialize(mapload)
	. = ..()
	become_area_sensitive(INNATE_TRAIT)
	RegisterSignal(src, COMSIG_ENTER_AREA, PROC_REF(register_rcs_area))
	RegisterSignal(src, COMSIG_EXIT_AREA, PROC_REF(unregister_rcs_area))
	register_rcs_area(src, get_area(src))

/obj/structure/hull_module/rcs/Destroy()
	unregister_rcs_area(src, get_area(src))
	lose_area_sensitivity(INNATE_TRAIT)
	return ..()

/obj/structure/hull_module/rcs/proc/register_rcs_area(datum/source, area/new_area)
	SIGNAL_HANDLER
	if(new_area)
		LAZYOR(new_area.orbital_rcs_pods, src)

/obj/structure/hull_module/rcs/proc/unregister_rcs_area(datum/source, area/old_area)
	SIGNAL_HANDLER
	if(old_area)
		LAZYREMOVE(old_area.orbital_rcs_pods, src)

/obj/structure/hull_module/headlight
	name = "hull headlight array"
	desc = "An array of flood lights bolted to a hull wall, for EVA work and dark docks. Click it by hand to toggle."
	icon = 'icons/obj/lighting.dmi'
	icon_state = "floodlight"
	light_range = 5
	light_power = 1.5
	light_color = "#E0F8FF"
	module_type = /obj/item/wall_module/headlight
	max_integrity = 60

/obj/structure/hull_module/headlight/attack_hand(mob/user, list/modifiers)
	. = ..()
	if(.)
		return
	light_on = !light_on
	set_light(light_on ? light_range : 0, light_power, light_color)
	balloon_alert(user, light_on ? "lights on" : "lights off")
	playsound(src, 'sound/machines/click.ogg', 30, TRUE)

/obj/structure/hull_module/crash_bar
	name = "hull crash bar"
	desc = "A grid of hazard-striped bars bolted across a hull wall. It takes the hits meant for the plating behind it, commonly called a \"Carp Catcher\"."
	icon = 'icons/obj/structures.dmi'
	icon_state = "grille"
	armor_type = /datum/armor/hull_module_crash_bar
	module_type = /obj/item/wall_module/crash_bar
	max_integrity = 300

/datum/crafting_recipe/rcs_pod
	name = "RCS Thruster Pod"
	result = /obj/item/wall_module/rcs
	reqs = list(
		/obj/item/stack/sheet/plasteel = 2,
		/obj/item/stack/cable_coil = 3,
		/obj/item/stock_parts/servo = 1,
		/obj/item/stock_parts/matter_bin = 1,
	)
	tool_behaviors = list(TOOL_SCREWDRIVER, TOOL_WRENCH)
	time = 6 SECONDS
	category = CAT_CONSTRUCTION
	crafting_flags = CRAFT_CHECK_DENSITY | CRAFT_ONE_PER_TURF

/datum/crafting_recipe/headlight_array
	name = "Hull Headlight Array"
	result = /obj/item/wall_module/headlight
	reqs = list(
		/obj/item/stack/sheet/plasteel = 1,
		/obj/item/stack/sheet/glass = 2,
		/obj/item/stack/cable_coil = 2,
	)
	tool_behaviors = list(TOOL_SCREWDRIVER, TOOL_WRENCH)
	time = 4 SECONDS
	category = CAT_CONSTRUCTION
	crafting_flags = CRAFT_CHECK_DENSITY | CRAFT_ONE_PER_TURF

/datum/crafting_recipe/crash_bar
	name = "Hull Crash Bar"
	result = /obj/item/wall_module/crash_bar
	reqs = list(
		/obj/item/stack/sheet/plasteel = 2,
		/obj/item/stack/rods = 6,
	)
	tool_behaviors = list(TOOL_SCREWDRIVER, TOOL_WRENCH)
	time = 5 SECONDS
	category = CAT_CONSTRUCTION
	crafting_flags = CRAFT_CHECK_DENSITY | CRAFT_ONE_PER_TURF
