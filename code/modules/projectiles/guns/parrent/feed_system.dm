/// Базовый датум системы питания. Отвечает за то, откуда берется выстрел.
/datum/feed_system
	var/obj/item/gun/owner

/datum/feed_system/New(obj/item/gun/G)
	owner = G

/// Может ли оружие стрелять?
/datum/feed_system/proc/can_shoot()
	return TRUE

/// Вызывается после выстрела для обработки патронника (выброс гильзы, зарядка нового)
/datum/feed_system/proc/handle_chamber(empty_chamber = TRUE, from_firing = TRUE, chamber_next_round = TRUE)
	return

/// Оболочка для handle_chamber, отправляет сигнал
/datum/feed_system/proc/process_chamber(empty_chamber = TRUE, from_firing = TRUE, chamber_next_round = TRUE)
	handle_chamber(empty_chamber, from_firing, chamber_next_round)
	SEND_SIGNAL(owner, COMSIG_GUN_CHAMBER_PROCESSED)

/// Попытка перезарядить оружие (для энергии и магии)
/datum/feed_system/proc/recharge_newshot(no_cyborg_drain = FALSE)
	SEND_SIGNAL(owner, COMSIG_GUN_REPLENISHED_CHARGE)

// --- ЭНЕРГЕТИЧЕСКОЕ ---
/datum/feed_system/energy/can_shoot()
	var/obj/item/gun/energy/E = owner
	var/obj/item/ammo_casing/energy/shot = E.ammo_type[E.select]
	return !QDELETED(E.cell) ? (E.cell.charge >= shot.e_cost) : FALSE

/datum/feed_system/energy/recharge_newshot(no_cyborg_drain = FALSE)
	var/obj/item/gun/energy/E = owner
	if (!E.ammo_type || !E.cell)
		return

	if(E.use_cyborg_cell && !no_cyborg_drain)
		if(iscyborg(E.loc))
			var/mob/living/silicon/robot/robot = E.loc
			if(robot.cell)
				var/obj/item/ammo_casing/energy/shot = E.ammo_type[E.select]
				if(robot.cell.use(shot.e_cost))
					E.cell.give(shot.e_cost)

	if(!E.chambered)
		var/obj/item/ammo_casing/energy/AC = E.ammo_type[E.select]
		if(E.cell.charge >= AC.e_cost)
			E.chambered = AC
			if(!E.chambered.loaded_projectile)
				E.chambered.newshot()

/datum/feed_system/energy/handle_chamber()
	var/obj/item/gun/energy/E = owner
	if(E.chambered && !E.chambered.loaded_projectile)
		var/obj/item/ammo_casing/energy/shot = E.chambered
		E.cell.use(shot.e_cost)
	E.chambered = null
	recharge_newshot()

// --- МАГИЧЕСКОЕ ---
/datum/feed_system/magic/can_shoot()
	var/obj/item/gun/magic/M = owner
	return M.charges

/datum/feed_system/magic/recharge_newshot()
	var/obj/item/gun/magic/M = owner
	if (!M.charges || !M.chambered || M.chambered.loaded_projectile)
		return
	M.chambered.newshot()

/datum/feed_system/magic/handle_chamber()
	var/obj/item/gun/magic/M = owner
	if(M.chambered && !M.chambered.loaded_projectile)
		M.charges--
		recharge_newshot()

// Didn't attempt to catch the casing.
#define CASING_CATCH_NO_ATTEMPT	0
// Tried to catch, failed because casing was hot and hands were unprotected.
#define CASING_CATCH_FAILED_SPICY	1
// Tried to catch, failed because clumsy.
#define CASING_CATCH_FAILED_CLUMSY	2
// Tried to catch, failed because hands full.
#define CASING_CATCH_FAILED_PLACEMENT	3
// Tried to catch, succeeded. Hands protected or casing was cold (not recently fired).
#define CASING_CATCH_SUCCESSFUL	4
// Tried to catch, succeeded. Casing was hot, hands were unprotected, hands burned.
#define CASING_CATCH_SUCCESSFUL_OUCH	5
// Offset added to an ejected casing's fire timestamp;
// if world.time is past the casing's fired timestamp plus this offset, casing is considered cold, and won't burn hands.
#define CASING_HOT_DELAY (5 SECONDS)

// --- БАЛЛИСТИЧЕСКОЕ ---
/datum/feed_system/ballistic/handle_chamber(empty_chamber = TRUE, from_firing = TRUE, chamber_next_round = TRUE)
	var/obj/item/gun/ballistic/B = owner
	if(!B.semi_auto && from_firing)
		return
	var/obj/item/ammo_casing/casing = B.chambered
	if(istype(casing))
		if(QDELING(casing))
			stack_trace("Trying to move a qdeleted casing of type [casing.type]!")
			B.chambered = null
		else if(B.casing_ejector || !from_firing)
			casing.forceMove(B.drop_location())
			if(!QDELETED(casing))
				SEND_SIGNAL(casing, COMSIG_CASING_EJECTED)
				var/hitting_ground = TRUE
				if(ishuman(B.loc))
					var/mob/living/carbon/human/wielder = B.loc
					var/caught_casing = B.can_catch_casing(casing, wielder, from_firing)
					switch(caught_casing)
						if(CASING_CATCH_NO_ATTEMPT)
							hitting_ground = TRUE
						if(CASING_CATCH_FAILED_SPICY)
							hitting_ground = TRUE
							wielder.visible_message(
								span_warning("[wielder] reaches out for \the [casing] as it ejects from [B], and catches it... before fumbling it because it's a hot casing. Uncool!"),
								span_warning("You reach out and catch \the [casing] as it ejects from [B]... before dropping it, because it's a hot casing! Ouch! Uncool!"),
								span_notice("You hear someone reaching for something before a hiss of pain and the sound of something clattering."),
							)
							var/obj/item/bodypart/affecting = wielder.get_inactive_hand()
							wielder.apply_damage(2, BURN, affecting, wound_bonus = CANT_WOUND)
						if(CASING_CATCH_FAILED_CLUMSY)
							hitting_ground = TRUE
							wielder.visible_message(
								span_warning("[wielder] reaches out for \the [casing] as it ejects from [B]... before fumbling it in an incredibly unlikely, comical manner! Uncool!"),
								span_warning("You reach out and catch \the [casing] as it ejects from [B]... before fumbling it in an incredibly unlikely, comical manner! Uncool!"),
								span_notice("You hear someone reaching for something, shortly followed by an embarassingly loud, comedic clattering."),
							)
							if(!(world.time >= casing.shot_timestamp + CASING_HOT_DELAY))
								var/obj/item/bodypart/affecting = wielder.get_inactive_hand()
								to_chat(wielder, span_warning("As if to add insult to injury, \the [casing] lands in the perfect way... to burn your [affecting.plaintext_zone]."))
								wielder.apply_damage(5, BURN, affecting, wound_bonus = CANT_WOUND)
						if(CASING_CATCH_FAILED_PLACEMENT)
							hitting_ground = TRUE
							wielder.visible_message(
								span_warning("[wielder] reaches out for \the [casing] as it ejects from [B] and fumbles it due to [wielder.p_their()] full hands. Uncool!"),
								span_warning("You try and reach out for \the [casing] as it ejects from [B], and fumble it because your hands are full. Uncool!"),
								span_notice("You hear someone reaching for something, before a metallic clattering."),
							)
						if(CASING_CATCH_SUCCESSFUL)
							hitting_ground = FALSE
							casing.update_appearance()
							to_chat(wielder, span_notice("You reach out and catch \the [casing] as it ejects from [B]. Awesome."))
						if(CASING_CATCH_SUCCESSFUL_OUCH)
							hitting_ground = FALSE
							casing.update_appearance()
							var/obj/item/bodypart/affecting = wielder.get_inactive_hand()
							to_chat(wielder, span_notice("You reach out and catch \the [casing] as it ejects from [B]. Awesome. Your [affecting.plaintext_zone] hurts, though."))
							wielder.apply_damage(4, BURN, affecting, wound_bonus = CANT_WOUND)
				if(hitting_ground)
					casing.bounce_away(TRUE)
		else if(empty_chamber)
			B.clear_chambered()
	if (chamber_next_round && (B.magazine?.max_ammo > 1))
		B.chamber_round()

#undef CASING_CATCH_NO_ATTEMPT
#undef CASING_CATCH_FAILED_SPICY
#undef CASING_CATCH_FAILED_CLUMSY
#undef CASING_CATCH_FAILED_PLACEMENT
#undef CASING_CATCH_SUCCESSFUL
#undef CASING_CATCH_SUCCESSFUL_OUCH
#undef CASING_HOT_DELAY
