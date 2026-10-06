
/datum/team/violence
	name = "Боевики: Белые"

/datum/team/violence/red
	name = "Боевики: Красные"
	member_name = "Боевики красных"

/datum/team/violence/blue
	name = "Боевики: Синие"
	member_name = "Боевики синих"

/datum/antagonist/combatant
	name = "Боевик белых"

// добавляем худ в зависимости от команды
/datum/antagonist/combatant/apply_innate_effects(mob/living/mob_override)
	add_team_hud(mob_override || owner.current)

/datum/antagonist/combatant/red
	name = "Боевик красных"
	antag_hud_name = "hog-red-2"

/datum/antagonist/combatant/red/get_team()
	return SSviolence.red_team_datum

/datum/antagonist/combatant/red/on_gain()
	. = ..()
	LAZYREMOVE(SSviolence.blue_team, owner)
	LAZYOR(SSviolence.red_team, owner)
	var/datum/team/T = SSviolence.red_team_datum
	if(T)
		T.add_member(owner)

/datum/antagonist/combatant/blue
	name = "Боевик синих"
	antag_hud_name = "hog-blue-2"

/datum/antagonist/combatant/blue/get_team()
	return SSviolence.blue_team_datum

/datum/antagonist/combatant/blue/on_gain()
	. = ..()
	LAZYREMOVE(SSviolence.red_team, owner)
	LAZYOR(SSviolence.blue_team, owner)
	var/datum/team/T = SSviolence.blue_team_datum
	if(T)
		T.add_member(owner)

/datum/job/combantant
	title = "Combantant"
	faction = "Violence"
	total_positions = 0
	spawn_positions = 0
	supervisors = "практически всем"
	//selection_color = "#dddddd"
	outfit = /datum/outfit/job/combantant
	// [HORIZON-ADD] JOB_NEW_PLAYER_JOINABLE is required by IsJobUnavailable()
	// (code/modules/mob/dead/new_player/new_player.dm:136) — without it the
	// job returns JOB_UNAVAILABLE_GENERIC and AttemptLateSpawn() bails out
	// with the 'Combantant: Red is unavailable' error.
	// JOB_EQUIP_RANK makes SSjob.equip_rank() actually equip the outfit
	// (code/controllers/subsystem/ticker.dm:542).
	// JOB_CANNOT_OPEN_SLOTS prevents the HoP from opening extra combatant
	// slots outside the violence round (the slots are set to 999 by
	// SSviolence.prepare_new_round() only when the violence round is active).
	job_flags = JOB_NEW_PLAYER_JOINABLE | JOB_EQUIP_RANK | JOB_CANNOT_OPEN_SLOTS

/datum/job/combantant/red
	title = JOB_COMBATANT_RED
	faction = "Violence"
	supervisors = "красным"
	//selection_color = "#dd0000"
	outfit = /datum/outfit/job/combantant/red

/datum/job/combantant/red/after_spawn(mob/living/spawned, client/player_client)
	. = ..()
	var/datum/antagonist/combatant/red/comb = new
	spawned.mind.add_antag_datum(comb)
	spawned.set_faction(list("combatant_red"))

/datum/job/combantant/blue
	title = JOB_COMBATANT_BLUE
	faction = "Violence"
	supervisors = "синим"
	//selection_color = "#0000dd"
	outfit = /datum/outfit/job/combantant/blue

/datum/job/combantant/blue/after_spawn(mob/living/spawned, client/player_client)
	. = ..()
	var/datum/antagonist/combatant/blue/comb = new
	spawned.mind.add_antag_datum(comb)
	spawned.set_faction(list("combatant_blue"))

/datum/id_trim/combatant
	assignment = "white"
	access = list(ACCESS_CENT_SPECOPS)

/datum/id_trim/combatant/red
	assignment = "red"

/datum/id_trim/combatant/blue
	assignment = "blue"

/datum/outfit/job/combantant
	name = "Combantant"
	jobtype = /datum/job/combantant
	uniform = /obj/item/clothing/under/syndicate/camo
	shoes = /obj/item/clothing/shoes/jackboots
	l_pocket = null
	r_pocket = null
	id = null
	belt = null
	ears = /obj/item/radio/headset
	box = null
	var/team = "white"

/datum/outfit/job/combantant/red
	name = JOB_COMBATANT_RED
	jobtype = /datum/job/combantant/red
	uniform = /obj/item/clothing/under/color/red
	id = /obj/item/card/id/red
	team = "red"

/datum/outfit/job/combantant/blue
	name = JOB_COMBATANT_BLUE
	jobtype = /datum/job/combantant/blue
	uniform = /obj/item/clothing/under/color/blue
	id = /obj/item/card/id/blue
	team = "blue"

/datum/outfit/job/combantant/pre_equip(mob/living/carbon/human/H, visuals_only = FALSE)
	..()

	// Character-setup preview dummies must not receive traits, implants
	// or signal handlers — everything below is a gameplay side effect.
	// See /datum/outfit/proc/pre_equip in code/datums/outfit.dm:143.
	if(visuals_only)
		return

	if(SSviolence.playmode == VIOLENCE_PLAYMODE_TAG)
		ADD_TRAIT(H, TRAIT_CORPSELOCKED, "violence")

	if(SSviolence.playmode != VIOLENCE_PLAYMODE_TAG)
		implants = list(/obj/item/implant/explosive/deathmatch)

	// something

	if(SSviolence.friendlyfire)
		return

	RegisterSignal(H, COMSIG_MOB_EQUIPPED_ITEM, PROC_REF(factionee_projectiles))

/datum/outfit/job/combantant/post_equip(mob/living/carbon/human/H, visuals_only = FALSE)
	// Everything below is a gameplay side effect (ID registration, radio
	// freqlock, HUD updates, timer screen registration, NODROP traits) —
	// none of it should run for character-setup preview dummies.
	// See /datum/outfit/proc/post_equip in code/datums/outfit.dm:158.
	if(visuals_only)
		return
	var/obj/item/card/id/W = H.wear_id
	if(W)
		W.registered_name = H.real_name
		W.update_label()
	var/obj/item/radio/R = H.ears
	if(R)
		switch(team)
			if("red")
				R.set_frequency(FREQ_CTF_RED)
				SSid_access.apply_trim_to_card(W, /datum/id_trim/combatant/red)
			if("blue")
				R.set_frequency(FREQ_CTF_BLUE)
				SSid_access.apply_trim_to_card(W, /datum/id_trim/combatant/blue)
		R.AddComponent(/datum/component/wearertargeting/earprotection)
		R.freqlock = RADIO_FREQENCY_LOCKED
		R.special_channels |= RADIO_SPECIAL_CENTCOM
	H.sec_hud_set_security_status()
	H.sec_hud_set_implants()
	// Register this combatant for the round timer screen overlay.
	// The screen object is created and added to the player's client.screen
	// here; update_timer() on SSviolence iterates the timer_screens list
	// every second to push new countdown text.
	SSviolence.register_combatant_for_timer(H)
	// экипируем штуки спустя секунду, чтобы некоторый стаф не падал в нуллспейс случайно
	addtimer(CALLBACK(src, PROC_REF(equip_combatant_late), H, team), 1 SECONDS)
	// запрет на снятие ID и униформы
	// ADD_TRAIT dereferences its target with no null check
	// (code/__DEFINES/traits/_traits.dm:5) — white combatants have no ID
	// (outfit id = null) and w_uniform can be missing on odd spawns.
	if(W)
		ADD_TRAIT(W, TRAIT_NODROP, ABSTRACT_ITEM_TRAIT)
	if(H.w_uniform)
		ADD_TRAIT(H.w_uniform, TRAIT_NODROP, ABSTRACT_ITEM_TRAIT)

/datum/outfit/job/combantant/proc/factionee_projectiles(mob/living/source, obj/item/equipped_item, slot)
	SIGNAL_HANDLER

	// /atom/movable/var/faction is VAR_PROTECTED (code/game/atoms_movable.dm:25).
	// Access via /atom/movable/proc/get_faction() (code/game/atoms_movable.dm:1964).
	// Direct access triggers a VAR_PROTECTED compile-time warning.
	var/actual_faction = source?.get_faction()

	if(!actual_faction)
		return

	// Modern TG projectiles use projectile.faction + FAST_FACTION_CHECK to skip
	// same-faction targets. The legacy ignored_factions field on /obj/projectile
	// is commented out in code/modules/projectiles/projectile.dm:650 and silently
	// no-ops, so we set projectile.faction to the firer faction instead.
	if(!isgun(equipped_item))
		return
	var/list/casings = list()
	var/obj/item/gun/ballistic/G = equipped_item
	if(istype(G) && G.magazine)
		casings = G.magazine.contents
	else if(istype(equipped_item, /obj/item/ammo_box))
		casings = equipped_item.contents
	for(var/obj/item/ammo_casing/AC as() in casings)
		AC?.loaded_projectile?.faction = actual_faction
