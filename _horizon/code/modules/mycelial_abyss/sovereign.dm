// =============================================================================
// THE MYCELIAL SOVEREIGN — 64x64 TWO-PHASE APEX BOSS (joyfull port)
// Ported from Voidcrew2's /mob/living/basic boss onto this codebase's classic
// hostile simple_animal AI; the ai_controller rotation subtree becomes a
// non-repeating ability rotation inside handle_automated_action().
// =============================================================================

#define SOVEREIGN_BLOOM_FILTER "sovereign_full_bloom"

/// Expanding ring telegraph used by Full Bloom (base temp_visual missing on this codebase).
/obj/effect/temp_visual/circle_wave
	icon = 'icons/effects/96x96.dmi'
	icon_state = "ring"
	plane = GAME_PLANE
	layer = ABOVE_ALL_MOB_LAYER
	duration = 0.65 SECONDS
	pixel_x = -32
	pixel_y = -32

/obj/effect/temp_visual/circle_wave/Initialize(mapload)
	. = ..()
	animate(src, alpha = 0, transform = matrix()*2.2, time = duration)

/obj/effect/temp_visual/circle_wave/sovereign
	color = "#78F4E2"
	light_range = 6
	light_power = 1.2
	light_color = "#78F4E2"

/mob/living/simple_animal/hostile/mycelial_sovereign
	name = "mycelial sovereign"
	desc = "A towering fungal matriarch crowned in glowing crystal spires, wrapped in heavy coral folds with blazing golden gills beneath her cap."
	icon = 'icons/mycelial_abyss/mob/sovereign.dmi'
	icon_state = "mycelial_sovereign"
	icon_living = "mycelial_sovereign"
	icon_dead = "mycelial_sovereign_dead"
	pixel_x = -16
	base_pixel_x = -16
	mouse_opacity = MOUSE_OPACITY_ICON

	maxHealth = 850
	health = 850
	melee_damage_lower = 24
	melee_damage_upper = 29
	armour_penetration = 20
	obj_damage = 60
	speed = 3
	status_flags = NONE
	mob_size = MOB_SIZE_LARGE
	sentience_type = SENTIENCE_BOSS
	mob_biotypes = MOB_ORGANIC | MOB_BEAST | MOB_MINING
	faction = list(FACTION_MINING)
	environment_smash = ENVIRONMENT_SMASH_WALLS
	move_force = MOVE_FORCE_VERY_STRONG
	move_resist = MOVE_FORCE_VERY_STRONG
	pull_force = MOVE_FORCE_VERY_STRONG

	unsuitable_atmos_damage = 0
	minimum_survivable_temperature = 0
	maximum_survivable_temperature = INFINITY
	light_range = 4
	light_power = 0.85
	light_color = "#7CECE0"

	speak_emote = list("resonates")
	attack_verb_continuous = "cleaves"
	attack_verb_simple = "cleave"
	attack_sound = 'sound/items/weapons/punch1.ogg'
	attack_vis_effect = ATTACK_EFFECT_CLAW
	death_message = "collapses in a shower of dimming golden spores."
	death_sound = 'sound/mycelial_abyss/sovereign_death.ogg'

	butcher_results = list(
		/obj/item/stack/sheet/bone = 6,
		/obj/item/stack/sheet/sinew = 4,
	)

	var/datum/action/cooldown/mob_cooldown/fire_breath/sovereign_spore_surge/spore_surge
	var/datum/action/cooldown/mob_cooldown/sovereign_bloom_nova/bloom_nova
	var/datum/action/cooldown/mob_cooldown/sovereign_root_ring/root_ring

	/// TRUE once Phase 2 (Full Bloom) triggers at <= 50% HP. One-way.
	var/bloomed = FALSE
	var/bloom_threshold = 0.5
	var/bloom_cooldown_scale = 0.75

	/// TRUE while planted for Sovereign Bloom Nova: no movement, melee, or casts.
	var/inert = FALSE

	/// Blocks Bloom Nova immediately after Spore Surge so slow never chains into lethal field.
	COOLDOWN_DECLARE(spore_surge_lockout)

	/// Anti-cheese disengagement timer & regen.
	COOLDOWN_DECLARE(disengage_timer)
	var/disengage_grace = 10 SECONDS
	var/disengage_range = 14
	var/disengage_regen = 0.04

	/// Optional Sanctum home turf for wild Red-zone guardians (keeps her anchored to her arena).
	var/turf/home_turf
	var/home_leash_range = 18

	/// Chance a landed melee swipe triggers a knockback tendril slam.
	var/slam_chance = 20
	var/slam_throw_distance = 2
	var/slam_knockdown = 1.2 SECONDS

	/// Non-repeating ability rotation bookkeeping.
	var/last_ability

	/// Guaranteed drops on death (fires strictly once so revival never duplicates boss loot).
	var/loot_dropped = FALSE
	var/mantle_dropped = 6
	var/heart_mycelium_dropped = 2
	var/static/list/jackpot_pool = list(
		/obj/item/sovereign_censer,
		/obj/item/sovereign_spore_horn,
	)

/mob/living/simple_animal/hostile/mycelial_sovereign/Initialize(mapload)
	. = ..()
	add_traits(list(
		TRAIT_SPORE_SQUALL_IMMUNE,
		TRAIT_SOVEREIGN_BLOOM_IMMUNE,
	), INNATE_TRAIT)

	AddElement(/datum/element/footstep, FOOTSTEP_MOB_HEAVY)
	AddElement(/datum/element/mob_killed_tally, "mobs_killed_mining")
	AddElement(\
		/datum/element/crusher_loot,\
		trophy_type = /obj/item/crusher_trophy/mycelial_crest,\
		drop_mod = 100,\
		drop_immediately = TRUE,\
	)

	spore_surge = new(src)
	bloom_nova = new(src)
	root_ring = new(src)
	spore_surge.Grant(src)
	bloom_nova.Grant(src)
	root_ring.Grant(src)

	COOLDOWN_START(src, disengage_timer, disengage_grace)
	update_icon()

/mob/living/simple_animal/hostile/mycelial_sovereign/Destroy()
	spore_surge = null
	bloom_nova = null
	root_ring = null
	home_turf = null
	return ..()

/mob/living/simple_animal/hostile/mycelial_sovereign/update_overlays()
	. = ..()
	if(stat == DEAD)
		return
	var/alpha_val = bloomed ? 155 : 100
	. += emissive_appearance(icon, icon_state, offset_spokesman = src, alpha = alpha_val, effect_type = EMISSIVE_NO_BLOOM)

// =============================================================================
// PHASE TWO — FULL BLOOM
// =============================================================================

/mob/living/simple_animal/hostile/mycelial_sovereign/proc/begin_full_bloom()
	if(bloomed || stat == DEAD)
		return
	bloomed = TRUE
	icon_living = "mycelial_sovereign_bloom"
	if(!inert && stat != DEAD)
		icon_state = icon_living
	set_light(5, 1.15, "#F6CC68")
	add_filter(SOVEREIGN_BLOOM_FILTER, 2, list("type" = "outline", "color" = "#78F4E2", "size" = 1))
	update_icon()

	visible_message(span_boldwarning("[src] flares her crown into FULL BLOOM! Golden spores pour from beneath her cap!"))
	playsound(src, 'sound/mycelial_abyss/sovereign_roar.ogg', 110, TRUE)
	new /obj/effect/temp_visual/circle_wave/sovereign(get_turf(src))
	for(var/mob/living/witness in view(7, src))
		shake_camera(witness, 4, 2)

	for(var/datum/action/cooldown/ability as anything in list(spore_surge, bloom_nova, root_ring))
		if(isnull(ability))
			continue
		ability.cooldown_time = round(ability.cooldown_time * bloom_cooldown_scale, 0.1)

/mob/living/simple_animal/hostile/mycelial_sovereign/proc/on_root_ring_landed()
	if(!bloomed || inert || stat != CONSCIOUS)
		return
	if(!bloom_nova?.IsAvailable())
		return
	bloom_nova.Trigger(src)

// =============================================================================
// PLANTED STATE (SOVEREIGN BLOOM NOVA)
// =============================================================================

/mob/living/simple_animal/hostile/mycelial_sovereign/proc/set_inert(planted)
	if(inert == planted)
		return
	inert = planted
	stop_automated_movement = planted
	if(planted)
		if(stat != DEAD)
			icon_state = "mycelial_sovereign_cast"
			update_icon()
		return
	if(stat != DEAD)
		icon_state = icon_living
		update_icon()

// =============================================================================
// MELEE TENDRIL SLAM
// =============================================================================

/mob/living/simple_animal/hostile/mycelial_sovereign/AttackingTarget(atom/attacked_atom)
	if(inert)
		return FALSE
	. = ..()
	if(!. || !isliving(attacked_atom))
		return
	if(!prob(slam_chance))
		return
	INVOKE_ASYNC(src, PROC_REF(tendril_slam), attacked_atom)

/mob/living/simple_animal/hostile/mycelial_sovereign/proc/tendril_slam(mob/living/victim)
	if(QDELETED(victim) || victim.stat == DEAD)
		return
	victim.visible_message(
		span_boldwarning("[src] sweeps [victim] aside with a heavy clawed strike!"),
		span_userdanger("[src] hammers you backward off your feet!"),
	)
	playsound(src, 'sound/effects/gravhit.ogg', 75, TRUE)
	victim.Knockdown(slam_knockdown)
	var/throw_dir = get_dir(src, victim)
	if(!throw_dir)
		throw_dir = pick(GLOB.cardinals)
	var/atom/landing = get_edge_target_turf(victim, throw_dir)
	victim.safe_throw_at(landing, slam_throw_distance, 1, src)

// =============================================================================
// AI TICK: ROTATION, DISENGAGEMENT REGEN, SANCTUM LEASH & FULL BLOOM
// =============================================================================

/mob/living/simple_animal/hostile/mycelial_sovereign/handle_automated_action()
	. = ..()
	if(stat == DEAD)
		return
	// Phase two trigger.
	if(!bloomed && health <= maxHealth * bloom_threshold)
		begin_full_bloom()
	if(inert)
		return
	// Gentle Sanctum arena tether for wild Red-zone guardians.
	if(home_turf && !QDELETED(home_turf) && (z != home_turf.z || get_dist(src, home_turf) > home_leash_range))
		target = null
		forceMove(home_turf)
		visible_message(span_warning("[src] sinks into the mycelium and resurfaces back inside the sanctum."))
		return
	handle_disengagement(2 SECONDS)
	// Non-repeating 3-move rotation against an engaged quarry.
	if(stat != CONSCIOUS || QDELETED(target))
		return
	if(!isliving(target))
		var/mob/living/living_quarry = target
		if(QDELETED(living_quarry) || living_quarry.stat == DEAD)
			return
	if(target.z != z || get_dist(src, target) > 8)
		return
	var/static/list/kit = list("surge", "nova", "ring")
	var/list/options = list()
	if(last_ability != "surge" && spore_surge?.IsAvailable() && COOLDOWN_FINISHED(src, spore_surge_lockout))
		options += "surge"
	if(last_ability != "nova" && bloom_nova?.IsAvailable())
		options += "nova"
	if(last_ability != "ring" && root_ring?.IsAvailable())
		options += "ring"
	if(!length(options))
		return
	var/chosen = pick(options)
	last_ability = chosen
	switch(chosen)
		if("surge")
			spore_surge.Trigger(src, NONE, target)
			COOLDOWN_START(src, spore_surge_lockout, 6 SECONDS)
		if("nova")
			bloom_nova.Trigger(src)
		if("ring")
			root_ring.Trigger(src, NONE, target)

/mob/living/simple_animal/hostile/mycelial_sovereign/proc/handle_disengagement(delta_time)
	if(is_engaged(target))
		COOLDOWN_START(src, disengage_timer, disengage_grace)
		return
	if(!COOLDOWN_FINISHED(src, disengage_timer) || health >= maxHealth)
		return
	adjustBruteLoss(-(maxHealth * disengage_regen))
	if(prob(20))
		visible_message(span_boldwarning("Luminous threads knit [src]'s torn mantle back together."))

/mob/living/simple_animal/hostile/mycelial_sovereign/proc/is_engaged(atom/quarry)
	if(QDELETED(quarry))
		return FALSE
	if(quarry.z != z)
		return FALSE
	if(isliving(quarry))
		var/mob/living/living_quarry = quarry
		if(living_quarry.stat == DEAD)
			return FALSE
	if(get_dist(src, quarry) > disengage_range)
		return FALSE
	return can_see(src, quarry, disengage_range)

// =============================================================================
// DEATH & JACKPOT DROPS
// =============================================================================

/mob/living/simple_animal/hostile/mycelial_sovereign/death(gibbed)
	remove_filter(SOVEREIGN_BLOOM_FILTER)
	set_light(0)
	if(inert)
		inert = FALSE
		stop_automated_movement = FALSE
	. = ..()
	update_icon()
	if(gibbed)
		return
	drop_sovereign_spoils()

/mob/living/simple_animal/hostile/mycelial_sovereign/proc/drop_sovereign_spoils()
	if(loot_dropped)
		return
	loot_dropped = TRUE
	var/atom/spot = drop_location()
	if(isnull(spot))
		return
	new /obj/item/stack/sovereign_mantle(spot, mantle_dropped)
	new /obj/item/stack/heart_mycelium(spot, heart_mycelium_dropped)
	var/jackpot_type = pick(jackpot_pool)
	new jackpot_type(spot)
	visible_message(span_boldnotice("A glowing relic cracks free from [src]'s crown as the cap settles."))

#undef SOVEREIGN_BLOOM_FILTER
