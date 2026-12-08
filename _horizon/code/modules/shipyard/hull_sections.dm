/*
 * ## Hull sections
 *
 * Prefabricated wall-in-a-box components for ship assembly: crafted from sheets,
 * hauled to the shipyard, and bolted onto a girder to raise a hull wall in one step.
 * The girder is still required, so the standard custom shuttle construction flow
 * (lattice -> shuttle rods -> deck -> girder -> hull) stays intact - a hull section
 * only replaces the loose sheets of the final plating pass.
 */
/obj/item/hull_section
	name = "hull section"
	desc = "A prefabricated section of ship hull, ready to be bolted onto a girder."
	icon = 'icons/obj/stack_objects.dmi'
	icon_state = "sheet-titanium"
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
	/// The wall turf this section builds when bolted onto a fitting girder.
	var/wall_type
	/// What girder state accepts this section.
	var/required_girder_state = GIRDER_NORMAL
	/// Name of the wall we build, for examine hints.
	var/wall_name = "hull wall"
	/// Name of the girder we need, for examine hints.
	var/girder_name = "girder"
	/// How long bolting this section onto a girder takes.
	var/install_time = 2 SECONDS

/obj/item/hull_section/interact_with_atom(atom/interacting_with, mob/living/user, list/modifiers)
	. = ..()
	if(.)
		return
	if(!istype(interacting_with, /obj/structure/girder))
		return NONE
	var/obj/structure/girder/girder = interacting_with
	if(girder.state != required_girder_state)
		balloon_alert(user, "wrong girder!")
		return ITEM_INTERACT_BLOCKING
	var/turf/girder_turf = girder.loc
	if(!isfloorturf(girder_turf))
		balloon_alert(user, "need floor!")
		return ITEM_INTERACT_BLOCKING
	if(iswallturf(girder_turf))
		balloon_alert(user, "wall already present!")
		return ITEM_INTERACT_BLOCKING
	balloon_alert(user, "bolting hull section...")
	if(!do_after(user, install_time, girder))
		return ITEM_INTERACT_BLOCKING
	playsound(src, 'sound/items/tools/ratchet.ogg', 50, TRUE)
	var/turf/new_wall = girder_turf.place_on_top(wall_type)
	if(iswallturf(new_wall))
		var/turf/closed/wall/built_wall = new_wall
		// The wall breaks back down into the framing we bolted it onto
		built_wall.girder_type = girder.type
	transfer_fingerprints_to(new_wall)
	girder.transfer_fingerprints_to(new_wall)
	qdel(girder)
	qdel(src)
	return ITEM_INTERACT_SUCCESS

/obj/item/hull_section/examine(mob/user)
	. = ..()
	. += span_notice("Bolt it onto \a [girder_name] to raise \a [wall_name].")

/obj/item/hull_section/titanium
	name = "titanium hull section"
	desc = "A prefabricated section of titanium ship hull, ready to be bolted onto a girder."
	icon_state = "sheet-titanium"
	inhand_icon_state = "sheet-titanium"
	custom_materials = list(/datum/material/titanium = SHEET_MATERIAL_AMOUNT * 2)
	wall_type = /turf/closed/wall/mineral/titanium
	wall_name = "titanium hull wall"

/obj/item/hull_section/plasteel
	name = "reinforced hull section"
	desc = "A prefabricated section of reinforced hull plating. Goes onto a reinforced girder."
	icon_state = "sheet-plasteel"
	inhand_icon_state = "sheet-plasteel"
	custom_materials = list(/datum/material/alloy/plasteel = SHEET_MATERIAL_AMOUNT * 2)
	wall_type = /turf/closed/wall/r_wall
	wall_name = "reinforced wall"
	girder_name = "reinforced girder"
	required_girder_state = GIRDER_REINF
	install_time = 3 SECONDS

/obj/item/hull_section/plastitanium
	name = "plastitanium hull section"
	desc = "A prefabricated section of plastitanium ship hull, ready to be bolted onto a girder."
	icon_state = "sheet-plastitanium"
	inhand_icon_state = "sheet-plastitanium"
	custom_materials = list(/datum/material/alloy/plastitanium = SHEET_MATERIAL_AMOUNT * 2)
	wall_type = /turf/closed/wall/mineral/plastitanium
	wall_name = "plastitanium hull wall"

/datum/crafting_recipe/hull_section_titanium
	name = "Titanium Hull Section"
	result = /obj/item/hull_section/titanium
	reqs = list(
		/obj/item/stack/sheet/mineral/titanium = 2,
	)
	tool_behaviors = list(TOOL_WRENCH)
	time = 3 SECONDS
	category = CAT_CONSTRUCTION

/datum/crafting_recipe/hull_section_plasteel
	name = "Reinforced Hull Section"
	result = /obj/item/hull_section/plasteel
	reqs = list(
		/obj/item/stack/sheet/plasteel = 2,
	)
	tool_behaviors = list(TOOL_WRENCH)
	time = 3 SECONDS
	category = CAT_CONSTRUCTION

/datum/crafting_recipe/hull_section_plastitanium
	name = "Plastitanium Hull Section"
	result = /obj/item/hull_section/plastitanium
	reqs = list(
		/obj/item/stack/sheet/mineral/plastitanium = 2,
	)
	tool_behaviors = list(TOOL_WRENCH)
	time = 3 SECONDS
	category = CAT_CONSTRUCTION
