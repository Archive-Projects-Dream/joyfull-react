// [HORIZON-EDIT] DOPPLER_CUSTOMIZATION
// Charging stomachs for androids (adapted minimal port from DopplerShift modular_species/android/charging).
// Energy HUD and the wind-up key overlay are omitted (their HUD/overlay infra differs in this codebase).

/datum/movespeed_modifier/android_nocharge
	multiplicative_slowdown = CRAWLING_ADD_SLOWDOWN
	flags = IGNORE_NOSLOW

/obj/item/organ/stomach/charging
	name = "charging apparatus"
	desc = "An electronic device designed to allow a body to subsist off of electrical charge."
	icon_state = "stomach-c-u"
	organ_traits = list(TRAIT_NOHUNGER)
	organ_flags = parent_type::organ_flags | ORGAN_ROBOTIC
	maxHealth = 1.5 * STANDARD_ORGAN_THRESHOLD

	// Chance of permanent effects when EMP'd.
	var/emp_vulnerability = 40
	var/can_use_borg_charger = TRUE

	/// The rate at which this stomach type discharges.
	var/discharge_rate = CHARGING_STOMACH_DISCHARGE_RATE
	/// Internal cell we use for tracking our energy level.
	var/obj/item/stock_parts/power_store/internal_cell
	/// The typepath for our internal cell.
	var/internal_cell_type = /obj/item/stock_parts/power_store/cell/charging_stomach

/obj/item/organ/stomach/charging/Initialize(mapload)
	. = ..()
	internal_cell = new internal_cell_type(src)

/obj/item/organ/stomach/charging/Destroy()
	QDEL_NULL(internal_cell)
	return ..()

/obj/item/organ/stomach/charging/on_mob_insert(mob/living/carbon/organ_owner, special = FALSE, movement_flags)
	. = ..()
	RegisterSignal(organ_owner, COMSIG_LIVING_REVIVE, PROC_REF(on_revival))
	if(can_use_borg_charger)
		RegisterSignal(organ_owner, COMSIG_PROCESS_BORGCHARGER_OCCUPANT, PROC_REF(on_borgcharger_charge))

/obj/item/organ/stomach/charging/on_mob_remove(mob/living/carbon/organ_owner, special = FALSE, movement_flags)
	. = ..()
	UnregisterSignal(organ_owner, list(COMSIG_LIVING_REVIVE, COMSIG_PROCESS_BORGCHARGER_OCCUPANT))
	organ_owner.remove_movespeed_modifier(/datum/movespeed_modifier/android_nocharge)

/obj/item/organ/stomach/charging/on_life(seconds_per_tick, times_fired)
	. = ..()
	adjust_charge(-discharge_rate * seconds_per_tick)

/obj/item/organ/stomach/charging/emp_act(severity)
	. = ..()
	if(. & EMP_PROTECT_SELF)
		return
	if(!COOLDOWN_FINISHED(src, severe_cooldown)) // So we cant just spam EMP to kill people.
		adjust_charge(-CHARGING_STOMACH_EMP_DISCHARGE)
		var/atom/movable/sparks_source = owner ? owner : src
		do_sparks(3, FALSE, sparks_source)
		COOLDOWN_START(src, severe_cooldown, 10 SECONDS)
	if(prob(emp_vulnerability / severity))
		organ_flags |= ORGAN_EMP // Starts organ failure - gonna need replacing soon.

/obj/item/organ/stomach/charging/get_cell()
	return internal_cell

/// Adjust our charge, handle subsequent charge effects.
/obj/item/organ/stomach/charging/proc/adjust_charge(amount)
	internal_cell.change(amount)
	if(internal_cell.charge() <= 0)
		owner?.add_movespeed_modifier(/datum/movespeed_modifier/android_nocharge)
	else
		owner?.remove_movespeed_modifier(/datum/movespeed_modifier/android_nocharge)

/// Handles refilling ourselves slightly when our host gets revived, as a grace period.
/obj/item/organ/stomach/charging/proc/on_revival(datum/source, full_heal_flags)
	SIGNAL_HANDLER
	var/charge_difference = CHARGING_STOMACH_REVIVAL_CHARGE - internal_cell.charge()
	if(charge_difference <= 0)
		return
	adjust_charge(charge_difference)

/// Handles our charging when inside of a borg charger.
/obj/item/organ/stomach/charging/proc/on_borgcharger_charge(datum/source, datum/callback/charge_cell, seconds_per_tick)
	SIGNAL_HANDLER
	charge_cell.Invoke(internal_cell, seconds_per_tick)

/// Get a string representing our current charge, for use in crew monitors or such.
/obj/item/organ/stomach/charging/proc/get_charge_string()
	var/current_charge = internal_cell.charge()
	return "[round(current_charge, 0.1)]J"

/// Internal cell used by the charging stomach type.
/obj/item/stock_parts/power_store/cell/charging_stomach
	name = "charging stomach cell"
	desc = "An internal power cell for a charging stomach."
	maxcharge = CHARGING_STOMACH_CHARGE_FULL
	charge = CHARGING_STOMACH_CHARGE_START
	icon_state = null
	charge_light_type = null
	connector_type = null
	custom_materials = null
	emp_damage_modifier = 0

/// Rate at which a power cord can charge its stomach cell.
#define POWER_CORD_CHARGE_RATE (CHARGING_STOMACH_DISCHARGE_RATE * 66)
/// Delay between power cord charging attempts.
#define POWER_CORD_CHARGE_DELAY 0.5 SECONDS
/// Minimum charge percent an APC must have for a power cord to be able to drain it.
#define POWER_CORD_APC_MINIMUM_PERCENT 5

/obj/item/organ/stomach/charging/power_cord
	name = "plug-based charging apparatus"
	desc = "An electronic device designed to replace the need for food with \
	the need to plug into the wall every once in a while."
	actions_types = list(/datum/action/item_action/organ_action/power_cord)

	// Weakref to our power cord item.
	var/datum/weakref/power_cord_ref
	/// Last time we drained power, to block spam-draining.
	var/last_drain_time = 0

/obj/item/organ/stomach/charging/power_cord/Destroy()
	var/obj/item/hand_item/power_cord/our_cord = power_cord_ref?.resolve()
	if(our_cord)
		qdel(our_cord)
	power_cord_ref = null
	return ..()

/obj/item/organ/stomach/charging/power_cord/on_mob_remove(mob/living/carbon/stomach_owner)
	. = ..()
	var/obj/item/hand_item/power_cord/our_cord = power_cord_ref?.resolve()
	if(our_cord)
		playsound(src, 'sound/vehicles/mecha/mechmove03.ogg', 20, TRUE)
		qdel(our_cord)

/obj/item/organ/stomach/charging/power_cord/ui_action_click()
	var/obj/item/hand_item/power_cord/our_cord = power_cord_ref?.resolve()
	if(our_cord)
		qdel(our_cord)
		playsound(owner, 'sound/vehicles/mecha/mechmove03.ogg', 20, TRUE)
		return
	if(owner.get_active_held_item())
		owner.balloon_alert(owner, "hand occupied!")
		return
	our_cord = new
	power_cord_ref = WEAKREF(our_cord)
	owner.put_in_active_hand(our_cord)
	playsound(owner, 'sound/vehicles/mecha/mechmove03.ogg', 20, TRUE)

/// Check whether we can currently drain power.
/obj/item/organ/stomach/charging/power_cord/proc/can_currently_drain()
	if(world.time < (last_drain_time + POWER_CORD_CHARGE_DELAY))
		return FALSE
	return TRUE

/datum/action/item_action/organ_action/power_cord
	name = "Toggle Power Cord"
	check_flags = AB_CHECK_INCAPACITATED|AB_CHECK_HANDS_BLOCKED|AB_CHECK_CONSCIOUS
	button_icon_state = "toolkit_generic"
	button_icon = 'icons/obj/medical/organs/organs.dmi'
	background_icon_state = "bg_default"

/obj/item/hand_item/power_cord
	name = "power cord"
	desc = "An internal power cord. Useful if you run on electricity. Not so much otherwise."
	icon = 'icons/obj/stack_objects.dmi'
	icon_state = "wire"
	/// What can be drained
	var/static/list/cord_whitelist = typecacheof(list(
		/obj/item/stock_parts/power_store,
		/obj/machinery/power/apc,
	))
	/// Cooldown for requesting to charge from another mob
	COOLDOWN_DECLARE(charge_request_cooldown)

/obj/item/hand_item/power_cord/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(!can_power_draw(tool, user))
		return NONE
	try_power_draw(tool, user)
	return ITEM_INTERACT_SUCCESS

/obj/item/hand_item/power_cord/interact_with_atom(atom/interacting_with, mob/living/user, list/modifiers)
	if(!can_power_draw(interacting_with, user))
		return NONE
	try_power_draw(interacting_with, user)
	return ITEM_INTERACT_SUCCESS

/obj/item/hand_item/power_cord/attack(mob/living/target_mob, mob/living/user)
	if(ishuman(target_mob))
		try_mob_power_draw(target_mob, user)
		return
	return ..()

/// Returns TRUE or FALSE depending on if the target object can be used as a power source.
/obj/item/hand_item/power_cord/proc/can_power_draw(obj/target, mob/user)
	return ishuman(user) && is_type_in_typecache(target, cord_whitelist)

/// Attempts to start using an object as a power source.
/obj/item/hand_item/power_cord/proc/try_power_draw(obj/target, mob/living/carbon/human/user)
	var/obj/item/organ/stomach/charging/power_cord/charging_stomach = user.get_organ_slot(ORGAN_SLOT_STOMACH)
	if(!istype(charging_stomach))
		return

	if(charging_stomach.internal_cell.used_charge() <= 0)
		balloon_alert(user, "fully charged!")
		return
	if(!charging_stomach.can_currently_drain())
		balloon_alert(user, "too soon!")
		return

	user.visible_message(span_notice("[user] inserts a power connector into [target]."), span_notice("You begin to draw power from [target]."))
	do_power_draw(target, user, charging_stomach)

	if(QDELETED(user) || QDELETED(target))
		return

	user.visible_message(span_notice("[user] unplugs from [target]."), span_notice("You unplug from [target]."))

/// Attempts to use another mob as a power source.
/obj/item/hand_item/power_cord/proc/try_mob_power_draw(mob/living/carbon/human/target, mob/living/carbon/human/user)
	var/obj/item/organ/stomach/charging/power_cord/our_stomach = user.get_organ_slot(ORGAN_SLOT_STOMACH)
	if(!istype(our_stomach))
		return

	if(!istype(target))
		return

	var/obj/item/organ/stomach/charging/target_stomach = target.get_organ_slot(ORGAN_SLOT_STOMACH)
	if(!istype(target_stomach))
		balloon_alert(user, "no connector!")
		return

	if(our_stomach.internal_cell.used_charge() <= 0)
		balloon_alert(user, "fully charged!")
		return

	if(!our_stomach.can_currently_drain())
		balloon_alert(user, "too soon!")
		return

	if(!COOLDOWN_FINISHED(src, charge_request_cooldown))
		balloon_alert(user, "wait before asking again!")
		return

	var/target_permission = tgui_alert(target, "Allow [user] to charge from your cell?", "Allow charging?", list("Yes", "No"))
	if(target_permission == "No")
		balloon_alert(user, "refused!")
		COOLDOWN_START(src, charge_request_cooldown, 5 SECONDS)
		return

	user.visible_message(span_notice("[user] inserts a power connector into [target]. Is that allowed in public..?"), span_notice("You begin to draw power from [target]."))
	do_power_draw(target_stomach.get_cell(), user, our_stomach)

	if(QDELETED(user) || QDELETED(target))
		return

	user.visible_message(span_notice("[user] unplugs from [target]."), span_notice("You unplug from [target]."))

/obj/item/hand_item/power_cord/proc/do_power_draw(obj/target, mob/living/carbon/human/user, obj/item/organ/stomach/charging/charging_stomach)
	var/obj/item/stock_parts/power_store/target_cell = target?.get_cell(src, user)
	if(!istype(target_cell))
		target.balloon_alert(user, "no cell!")
		return

	// The minimum percent charge our target needs to let us drain it.
	var/target_minimum_charge = 0
	if(istype(target, /obj/machinery/power/apc))
		target_minimum_charge = target_cell.max_charge() * POWER_CORD_APC_MINIMUM_PERCENT / 100
	if(target_cell.charge() < target_minimum_charge)
		target.balloon_alert(user, "charge too low!")
		return

	var/obj/item/stock_parts/power_store/stomach_cell = charging_stomach.internal_cell
	while(do_after(user, POWER_CORD_CHARGE_DELAY, user))
		if(isnull(charging_stomach) || (charging_stomach != user.get_organ_slot(ORGAN_SLOT_STOMACH)))
			balloon_alert(user, "stomach removed!?")
			return
		if(isnull(target_cell) || (target_cell != target.get_cell(src, user)))
			target.balloon_alert(user, "cell removed!")
			return
		if(target_cell.charge() < target_minimum_charge)
			target.balloon_alert(user, "charge too low!")
			return

		var/our_available_charge = target_cell.charge() - target_minimum_charge
		var/stomach_used_charge = stomach_cell.used_charge()
		var/potential_charge = min(our_available_charge, stomach_used_charge)
		var/to_drain = min(POWER_CORD_CHARGE_RATE, potential_charge)
		var/energy_drained = target_cell.use(to_drain, force = TRUE)
		if(energy_drained)
			charging_stomach.adjust_charge(energy_drained)
			if(prob(8))
				do_sparks(3, FALSE, get_turf(target_cell))

		if(QDELETED(target_cell) || QDELETED(target))
			return
		if(stomach_cell.used_charge() <= 0)
			balloon_alert(user, "fully charged!")
			return
		if(target_cell.charge() <= 0)
			target.balloon_alert(user, "empty!")
			return
		if(target_cell.charge() < target_minimum_charge)
			target.balloon_alert(user, "charge too low!")
			return

#undef POWER_CORD_CHARGE_RATE
#undef POWER_CORD_CHARGE_DELAY
#undef POWER_CORD_APC_MINIMUM_PERCENT
// [/HORIZON-EDIT]
