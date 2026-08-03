#define DUALWIELD_PENALTY_EXTRA_MULTIPLIER 1.4
#define FIRING_PIN_REMOVAL_DELAY 50

/// Базовый датум режима огня. Отвечает за то, как стреляет оружие (одиночные, очередь, и т.д.)
/datum/firemode
	var/obj/item/gun/owner
	/// Сколько выстрелов в очереди
	var/burst_size = 1
	/// Задержка между выстрелами в очереди
	var/burst_delay = 2
	/// Задержка между очередями / одиночными выстрелами
	var/fire_delay = 0 SECONDS

	/// Идет ли сейчас очередь
	var/firing_burst = FALSE
	/// Кулдаун стрельбы
	var/fire_cd = FALSE

/datum/firemode/New(obj/item/gun/G)
	owner = G

/// Основной прок стрельбы. Вызывается пушкой.
/datum/firemode/proc/fire(atom/target, mob/living/user, message = TRUE, params = null, zone_override = "", bonus_spread = 0)
	if(fire_cd)
		return NONE

	var/base_bonus_spread = 0
	if(user)
		var/list/bonus_spread_values = list(base_bonus_spread, bonus_spread)
		SEND_SIGNAL(user, COMSIG_MOB_FIRED_GUN, owner, target, params, zone_override, bonus_spread_values)
		base_bonus_spread = bonus_spread_values[MIN_BONUS_SPREAD_INDEX]
		bonus_spread = bonus_spread_values[MAX_BONUS_SPREAD_INDEX]

	SEND_SIGNAL(owner, COMSIG_GUN_FIRED, user, target, params, zone_override)
	owner.add_fingerprint(user)

	// Расчет спреда
	var/randomized_bonus_spread = rand(base_bonus_spread, bonus_spread)
	var/randomized_gun_spread = owner.spread ? rand(0, owner.spread) : 0
	var/total_random_spread = max(0, randomized_bonus_spread + randomized_gun_spread)
	var/burst_spread_mult = rand()

	// Модификаторы для трейта Double Tap
	var/modified_burst_delay = burst_delay
	var/modified_fire_delay = fire_delay
	if(user && HAS_TRAIT(user, TRAIT_DOUBLE_TAP))
		modified_burst_delay = ROUND_UP(burst_delay * 0.5)
		modified_fire_delay = ROUND_UP(fire_delay * 0.5)

	if(burst_size > 1)
		firing_burst = TRUE
		fire_cd = TRUE
		for(var/i = 1 to burst_size)
			addtimer(CALLBACK(src, PROC_REF(process_burst), user, target, message, params, zone_override, total_random_spread, burst_spread_mult, i), modified_burst_delay * (i - 1))
			addtimer(CALLBACK(src, PROC_REF(reset_fire_cd)), modified_fire_delay) // На случай, если fire_delay длиннее очереди
	else
		if(!owner.chambered)
			owner.shoot_with_empty_chamber(user)
			return user.combat_mode ? ITEM_INTERACT_SKIP_TO_ATTACK : NONE
		if(HAS_TRAIT(user, TRAIT_PACIFISM) && owner.chambered.harmful)
			to_chat(user, span_warning("[owner] is lethally chambered! You don't want to risk harming anyone..."))
			return NONE

		var/sprd = round((rand(0, 1) - 0.5) * DUALWIELD_PENALTY_EXTRA_MULTIPLIER * total_random_spread)
		owner.before_firing(target,user)
		if(!owner.chambered.fire_casing(target, user, params, 0, owner.suppressed, zone_override, sprd, owner))
			owner.shoot_with_empty_chamber(user)
			return user.combat_mode ? ITEM_INTERACT_SKIP_TO_ATTACK : NONE

		owner.shoot_live_shot(user, get_dist(user, target) <= 1, target, message)
		if (!QDELETED(owner))
			owner.process_chamber()
			owner.update_appearance()
			fire_cd = TRUE
			addtimer(CALLBACK(src, PROC_REF(reset_fire_cd)), modified_fire_delay)

	user?.update_held_items()
	SSblackbox.record_feedback("tally", "gun_fired", 1, owner.type)
	return TRUE

/// Обработка одного выстрела в очереди
/datum/firemode/proc/process_burst(mob/living/user, atom/target, message = TRUE, params=null, zone_override = "", random_spread = 0, burst_spread_mult = 0, iteration = 0)
	if(!user || !firing_burst)
		firing_burst = FALSE
		return FALSE
	if(!issilicon(user))
		if(iteration > 1 && !(user.is_holding(owner)))
			firing_burst = FALSE
			return FALSE
	if(!owner.chambered?.loaded_projectile)
		owner.shoot_with_empty_chamber(user)
		firing_burst = FALSE
		return FALSE

	if(HAS_TRAIT(user, TRAIT_PACIFISM) && owner.chambered.harmful)
		to_chat(user, span_warning("[owner] is lethally chambered! You don't want to risk harming anyone..."))
		firing_burst = FALSE
		return FALSE

	var/sprd = 0
	if(owner.randomspread)
		sprd = round((rand(0, 1) - 0.5) * DUALWIELD_PENALTY_EXTRA_MULTIPLIER * (random_spread))
	else
		sprd = round((((burst_spread_mult/burst_size) * iteration) - (0.5 + (burst_spread_mult * 0.25))) * (random_spread))

	owner.before_firing(target,user)
	if(!owner.chambered.fire_casing(target, user, params, 0, owner.suppressed, zone_override, sprd, owner))
		owner.shoot_with_empty_chamber(user)
		firing_burst = FALSE
		return FALSE
	owner.shoot_live_shot(user, get_dist(user, target) <= 1, target, message)
	if (iteration >= burst_size)
		firing_burst = FALSE

	owner.process_chamber()
	owner.update_appearance()
	return TRUE

/datum/firemode/proc/reset_fire_cd()
	fire_cd = FALSE
	owner?.reset_fire_cd_hook()

#undef FIRING_PIN_REMOVAL_DELAY
#undef DUALWIELD_PENALTY_EXTRA_MULTIPLIER
