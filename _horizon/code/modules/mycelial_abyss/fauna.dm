// =============================================================================
// MYCELIAL ABYSS FAUNA — 5 ECOLOGICAL SPECIES (joyfull: simple_animal AI)
// Ported from Voidcrew2 /mob/living/basic onto this codebase's classic
// simple_animal AI (no ai_controller framework here).
// =============================================================================

/mob/living/simple_animal/mycelial
	name = "mycelial creature"
	desc = "A bioluminescent organism adapted to layered fungal chasms."
	icon = 'icons/mycelial_abyss/mob/fauna.dmi'
	faction = list(FACTION_MINING)
	mob_biotypes = MOB_ORGANIC | MOB_BEAST
	unsuitable_atmos_damage = 0
	minbodytemp = 0
	maxbodytemp = INFINITY
	/// Soft no-bloom emissive glow alpha while alive.
	var/emissive_alpha = 90

/mob/living/simple_animal/mycelial/Initialize(mapload)
	. = ..()
	add_traits(list(TRAIT_SPORE_SQUALL_IMMUNE), INNATE_TRAIT)
	AddElement(/datum/element/mob_killed_tally, "mobs_killed_mining")
	update_icon()

/mob/living/simple_animal/mycelial/update_overlays()
	. = ..()
	if(stat == DEAD || emissive_alpha <= 0)
		return
	. += emissive_appearance(icon, icon_state, offset_spokesman = src, alpha = emissive_alpha, effect_type = EMISSIVE_NO_BLOOM)

/mob/living/simple_animal/mycelial/death(gibbed)
	. = ..()
	set_light(0)
	update_icon()

// -----------------------------------------------------------------------------
// 1. SPORE-MOTH (Z3 Canopy Shelf — Flying Peaceful Pollinator)
// -----------------------------------------------------------------------------

/mob/living/simple_animal/mycelial/spore_moth
	name = "spore-moth"
	desc = "A broad-winged moth dusted with glowing teal and amber scales."
	icon_state = "spore_moth"
	icon_living = "spore_moth"
	icon_dead = "spore_moth_dead"
	maxHealth = 45
	health = 45
	speed = 1.6
	speak_emote = list("flutters softly")
	death_message = "flutters down in a soft scatter of glowing dust."
	light_range = 2
	light_power = 0.6
	light_color = "#7EECE0"
	emissive_alpha = 115
	butcher_results = list(
		/obj/item/stack/mycelial_moth_dust = 2,
	)

/mob/living/simple_animal/mycelial/spore_moth/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/simple_flying)

/mob/living/simple_animal/mycelial/spore_moth/handle_automated_action()
	. = ..()
	if(stat != STABLE || !prob(6))
		return
	var/turf/here = get_turf(src)
	if(!here)
		return
	for(var/obj/structure/flora/mycelial/plant in range(1, here))
		if(plant.harvested && plant.regrowth_time_high > 0)
			plant.regrow()
			playsound(src, 'sound/mycelial_abyss/moth_flutter.ogg', 35, TRUE)
			visible_message(span_notice("[src] shakes glowing dust over [plant], coaxing fresh growth."))
			break

// -----------------------------------------------------------------------------
// 2. LANTERN-BEETLE (Z2 Root Terraces — Armored Defensive Shell Forager)
// -----------------------------------------------------------------------------

/mob/living/simple_animal/mycelial/lantern_beetle
	name = "lantern-beetle"
	desc = "A heavy bronze-shelled beetle carrying a glowing emerald dome along its back."
	icon_state = "lantern_beetle"
	icon_living = "lantern_beetle"
	icon_dead = "lantern_beetle_dead"
	maxHealth = 110
	health = 110
	speed = 2.6
	speak_emote = list("clicks softly")
	death_message = "tips onto its armored back with a hollow clack."
	light_range = 3
	light_power = 0.85
	light_color = "#7CE8B4"
	emissive_alpha = 120
	butcher_results = list(
		/obj/item/stack/mycelial_beetle_carapace = 2,
	)
	var/curled = FALSE
	var/last_health
	COOLDOWN_DECLARE(curl_cooldown)

/mob/living/simple_animal/mycelial/lantern_beetle/Initialize(mapload)
	. = ..()
	last_health = health

/mob/living/simple_animal/mycelial/lantern_beetle/handle_automated_action()
	. = ..()
	if(stat == STABLE && health < last_health)
		curl_up()
	last_health = health

/mob/living/simple_animal/mycelial/lantern_beetle/proc/curl_up()
	if(curled || stat != STABLE)
		return FALSE
	if(!COOLDOWN_FINISHED(src, curl_cooldown))
		return FALSE
	curled = TRUE
	COOLDOWN_START(src, curl_cooldown, 14 SECONDS)
	icon_state = "lantern_beetle_curled"
	stop_automated_movement = TRUE
	update_icon()
	playsound(src, 'sound/mycelial_abyss/beetle_curl.ogg', 65, TRUE)
	visible_message(span_notice("[src] tucks tightly beneath its heavy dome!"))
	addtimer(CALLBACK(src, PROC_REF(uncurl)), 6 SECONDS, TIMER_UNIQUE | TIMER_OVERRIDE)
	return TRUE

/mob/living/simple_animal/mycelial/lantern_beetle/proc/uncurl()
	if(QDELETED(src) || !curled)
		return
	curled = FALSE
	stop_automated_movement = FALSE
	if(stat == STABLE)
		icon_state = icon_living
		update_icon()

/mob/living/simple_animal/mycelial/lantern_beetle/death(gibbed)
	if(curled)
		curled = FALSE
		stop_automated_movement = FALSE
	return ..()

/// Shared hostile-branch base: the Z3-Z1 predators sit under
/// /mob/living/simple_animal/hostile/mycelial, a different branch from the
/// passive /mob/living/simple_animal/mycelial, so they get their own copy of
/// the spore-immunity + emissive glow treatment.
/mob/living/simple_animal/hostile/mycelial
	/// Soft no-bloom emissive glow alpha while alive.
	var/emissive_alpha = 90

/mob/living/simple_animal/hostile/mycelial/Initialize(mapload)
	. = ..()
	add_traits(list(TRAIT_SPORE_SQUALL_IMMUNE), INNATE_TRAIT)
	AddElement(/datum/element/mob_killed_tally, "mobs_killed_mining")
	update_icon()

/mob/living/simple_animal/hostile/mycelial/update_overlays()
	. = ..()
	if(stat == DEAD || emissive_alpha <= 0)
		return
	. += emissive_appearance(icon, icon_state, offset_spokesman = src, alpha = emissive_alpha, effect_type = EMISSIVE_NO_BLOOM)

/mob/living/simple_animal/hostile/mycelial/death(gibbed)
	. = ..()
	set_light(0)
	update_icon()

// -----------------------------------------------------------------------------
// 3. ROOT-STALKER (Z3 Outer & Z2 Root Terraces — Camouflaged Ambush Lunger)
// -----------------------------------------------------------------------------

/mob/living/simple_animal/hostile/mycelial/root_stalker
	name = "root-stalker"
	desc = "A low-slung knotted predator draped in damp moss with glowing amber eyes."
	icon = 'icons/mycelial_abyss/mob/fauna.dmi'
	icon_state = "root_stalker"
	icon_living = "root_stalker"
	icon_dead = "root_stalker_dead"
	maxHealth = 125
	health = 125
	speed = 2.1
	melee_damage_lower = 14
	melee_damage_upper = 18
	obj_damage = 30
	speak_emote = list("rasps")
	attack_verb_continuous = "mauls"
	attack_verb_simple = "maul"
	attack_sound = 'sound/items/weapons/bladeslice.ogg'
	attack_vis_effect = ATTACK_EFFECT_CLAW
	death_message = "collapses into a motionless tangle of split roots."
	emissive_alpha = 65
	ranged_ignores_vision = FALSE
	butcher_results = list(
		/obj/item/stack/sheet/sinew = 2,
		/obj/item/stack/sheet/bone = 2,
		/obj/item/reagent_containers/cup/mycelial_sap_sac = 1,
	)
	var/burrowed = FALSE
	var/datum/action/cooldown/mob_cooldown/root_stalker_lunge/lunge_ability

/mob/living/simple_animal/hostile/mycelial/root_stalker/Initialize(mapload)
	. = ..()
	lunge_ability = new(src)
	lunge_ability.Grant(src)
	burrow()

/mob/living/simple_animal/hostile/mycelial/root_stalker/Destroy()
	lunge_ability = null
	return ..()

/mob/living/simple_animal/hostile/mycelial/root_stalker/proc/burrow()
	if(burrowed || stat != STABLE)
		return
	burrowed = TRUE
	icon_state = "root_stalker_burrowed"
	update_icon()

/mob/living/simple_animal/hostile/mycelial/root_stalker/proc/unburrow()
	if(!burrowed)
		return
	burrowed = FALSE
	if(stat == STABLE)
		icon_state = icon_living
		update_icon()

/mob/living/simple_animal/hostile/mycelial/root_stalker/handle_automated_action()
	. = ..()
	if(stat != STABLE)
		return
	var/has_target = !QDELETED(target)
	if(has_target && burrowed)
		unburrow()
		visible_message(span_warning("[src] erupts out of the moss!"))
	else if(!has_target && !burrowed && prob(12))
		burrow()
		return
	// Telegraphed pounce when prey sits inside the ability's band.
	if(has_target && !burrowed && istype(lunge_ability) && lunge_ability.IsAvailable())
		var/dist = get_dist(src, target)
		if(dist >= lunge_ability.min_range && dist <= lunge_ability.max_range)
			lunge_ability.Trigger(src, NONE, target)

// -----------------------------------------------------------------------------
// 4. BLIGHT-SPITTER (Z2 Terraces & Z1 Abyss — Airborne Acid Skirmisher)
// -----------------------------------------------------------------------------

/mob/living/simple_animal/hostile/mycelial/blight_spitter
	name = "blight-spitter"
	desc = "A buzzing translucent hornet with a bloated chartreuse venom sac."
	icon = 'icons/mycelial_abyss/mob/fauna.dmi'
	icon_state = "blight_spitter"
	icon_living = "blight_spitter"
	icon_dead = "blight_spitter_dead"
	maxHealth = 85
	health = 85
	speed = 2.0
	melee_damage_lower = 8
	melee_damage_upper = 11
	speak_emote = list("buzzes sharply")
	attack_verb_continuous = "stings"
	attack_verb_simple = "sting"
	death_message = "drops out of the air with a wet pop."
	light_range = 2
	light_power = 0.6
	light_color = "#94F478"
	emissive_alpha = 125
	ranged = TRUE
	projectiletype = /obj/projectile/mycelial_blight_glob
	retreat_distance = 2
	butcher_results = list(
		/obj/item/reagent_containers/cup/mycelial_ichor_gland = 1,
	)

/mob/living/simple_animal/hostile/mycelial/blight_spitter/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/simple_flying)

/mob/living/simple_animal/hostile/mycelial/blight_spitter/Shoot(atom/target)
	playsound(src, 'sound/mycelial_abyss/spitter_spit.ogg', 60, TRUE)
	return ..()

// -----------------------------------------------------------------------------
// 5. ABYSSAL WEAVER (Z1 Mycelial Abyss — Deep Cavern Phase-Blink Hunter)
// -----------------------------------------------------------------------------

/mob/living/simple_animal/hostile/mycelial/abyssal_weaver
	name = "abyssal weaver"
	desc = "A tall, spindly obsidian hunter whose violet mandibles crackle with static."
	icon = 'icons/mycelial_abyss/mob/fauna.dmi'
	icon_state = "abyssal_weaver"
	icon_living = "abyssal_weaver"
	icon_dead = "abyssal_weaver_dead"
	maxHealth = 165
	health = 165
	speed = 1.85
	melee_damage_lower = 18
	melee_damage_upper = 22
	armour_penetration = 10
	obj_damage = 40
	speak_emote = list("chitters")
	attack_verb_continuous = "slashes"
	attack_verb_simple = "slash"
	attack_sound = 'sound/items/weapons/bladeslice.ogg'
	attack_vis_effect = ATTACK_EFFECT_SLASH
	death_message = "curls its long dark legs inward as its glow flickers out."
	light_range = 2
	light_power = 0.75
	light_color = "#CE7CFF"
	emissive_alpha = 140
	butcher_results = list(
		/obj/item/mycelial_weaver_silk = 1,
		/obj/item/stack/sheet/sinew = 2,
	)
	var/datum/action/cooldown/mob_cooldown/weaver_blink_strike/blink_ability

/mob/living/simple_animal/hostile/mycelial/abyssal_weaver/Initialize(mapload)
	. = ..()
	blink_ability = new(src)
	blink_ability.Grant(src)

/mob/living/simple_animal/hostile/mycelial/abyssal_weaver/Destroy()
	blink_ability = null
	return ..()

/mob/living/simple_animal/hostile/mycelial/abyssal_weaver/handle_automated_action()
	. = ..()
	if(stat != STABLE || QDELETED(target) || !istype(blink_ability))
		return
	if(!blink_ability.IsAvailable())
		return
	var/dist = get_dist(src, target)
	if(dist >= blink_ability.min_range && dist <= blink_ability.max_range)
		blink_ability.Trigger(src, NONE, target)
