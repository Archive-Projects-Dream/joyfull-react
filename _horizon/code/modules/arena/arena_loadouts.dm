// Arena uses finite-ammo versions of the existing HD firearms. Public Ghost CTF presets are left alone.

// The HD Bulldog inherits the internal-tube shotgun type. Arena uses its intended
// external 8-round magazine so spare drums can be carried in the loadout belt.
/obj/item/gun/ballistic/shotgun/hd_gun/bulldog/arena
	accepted_magazine_type = /obj/item/ammo_box/magazine/m12g
	spawn_magazine_type = /obj/item/ammo_box/magazine/m12g
	internal_magazine = FALSE

/// Keeps Arena gun handling familiar while restricting its projectiles to current Arena fighters.
/// Unlike /datum/element/ctf_weapon, this element never replenishes fired ammunition.
/datum/element/arena_weapon
	/// The element is shared by all guns, so keep one timer per attached weapon.
	var/list/drop_cleanup_timers = list()

/datum/element/arena_weapon/Attach(datum/target)
	. = ..()
	if(!istype(target, /obj/item/gun/ballistic))
		return ELEMENT_INCOMPATIBLE
	var/obj/item/gun/ballistic/gun = target
	gun.safety_flags &= ~GUN_SAFETY_ENABLED
	for(var/datum/action/item_action/toggle_safety/safety_action in gun.actions)
		safety_action.update_icon()
	for(var/obj/item/ammo_casing/casing as anything in gun.magazine?.ammo_list())
		casing.AddElement(/datum/element/arena_casing)
	gun.chambered?.AddElement(/datum/element/arena_casing)
	RegisterSignal(gun, COMSIG_PROJECTILE_BEFORE_FIRE, PROC_REF(on_before_fire))
	RegisterSignal(gun, COMSIG_ITEM_DROPPED, PROC_REF(on_weapon_dropped))
	RegisterSignal(gun, COMSIG_MOVABLE_MOVED, PROC_REF(on_weapon_moved))
	gun.update_appearance()

/datum/element/arena_weapon/Detach(datum/source)
	UnregisterSignal(source, list(COMSIG_PROJECTILE_BEFORE_FIRE, COMSIG_ITEM_DROPPED, COMSIG_MOVABLE_MOVED))
	var/drop_timer = drop_cleanup_timers[source]
	if(drop_timer)
		deltimer(drop_timer)
	drop_cleanup_timers -= source
	return ..()

/datum/element/arena_weapon/proc/on_weapon_dropped(obj/item/gun/source)
	SIGNAL_HANDLER
	var/old_timer = drop_cleanup_timers[source]
	if(old_timer)
		deltimer(old_timer)
	drop_cleanup_timers[source] = addtimer(CALLBACK(src, PROC_REF(delete_if_still_dropped), WEAKREF(source)), ARENA_WEAPON_DROP_TIMEOUT, TIMER_STOPPABLE)

/datum/element/arena_weapon/proc/on_weapon_moved(obj/item/gun/source)
	SIGNAL_HANDLER
	// Picking the gun up or putting it into storage cancels the floor timer.
	var/drop_timer = drop_cleanup_timers[source]
	if(!isturf(source.loc) && drop_timer)
		deltimer(drop_timer)
		drop_cleanup_timers -= source

/datum/element/arena_weapon/proc/delete_if_still_dropped(datum/weakref/weapon_ref)
	var/obj/item/gun/dropped_weapon = weapon_ref.resolve()
	if(!dropped_weapon)
		return
	drop_cleanup_timers -= dropped_weapon
	if(isturf(dropped_weapon.loc))
		dropped_weapon.dust()

/datum/element/arena_weapon/proc/on_before_fire(obj/item/gun/source, obj/projectile/projectile, atom/original)
	SIGNAL_HANDLER
	projectile.AddElement(/datum/element/arena_projectile)

/// Arena shots retain normal damage against structures while remaining harmless to non-participants.
/// The shared CTF projectile element also suppresses damage to structures, so Arena needs its own filter.
/datum/element/arena_projectile

/datum/element/arena_projectile/Attach(datum/target)
	. = ..()
	if(!istype(target, /obj/projectile))
		return ELEMENT_INCOMPATIBLE
	RegisterSignal(target, COMSIG_PROJECTILE_SELF_PREHIT, PROC_REF(on_prehit))

/datum/element/arena_projectile/Detach(datum/source)
	UnregisterSignal(source, COMSIG_PROJECTILE_SELF_PREHIT)
	return ..()

/datum/element/arena_projectile/proc/on_prehit(obj/projectile/source, atom/target)
	SIGNAL_HANDLER
	if(is_ctf_target(target) || SSarena.is_fighter(target) || istype(target, /obj/structure))
		return NONE
	if(isliving(target))
		return PROJECTILE_INTERRUPT_HIT_PHASE
	source.damage = 0
	return NONE

/// Worn Arena kit pieces are removed from the floor after a minute using the standard dust effect.
/// The element is shared, so each piece keeps its own stoppable timer.
/datum/element/arena_dropped_equipment
	element_flags = ELEMENT_DETACH_ON_HOST_DESTROY
	var/list/drop_cleanup_timers = list()

/datum/element/arena_dropped_equipment/Attach(datum/target)
	. = ..()
	if(!istype(target, /obj/item))
		return ELEMENT_INCOMPATIBLE
	RegisterSignal(target, COMSIG_ITEM_DROPPED, PROC_REF(on_equipment_dropped))
	RegisterSignal(target, COMSIG_MOVABLE_MOVED, PROC_REF(on_equipment_moved))

/datum/element/arena_dropped_equipment/Detach(datum/source)
	UnregisterSignal(source, list(COMSIG_ITEM_DROPPED, COMSIG_MOVABLE_MOVED))
	var/drop_timer = drop_cleanup_timers[source]
	if(drop_timer)
		deltimer(drop_timer)
	drop_cleanup_timers -= source
	return ..()

/datum/element/arena_dropped_equipment/proc/on_equipment_dropped(obj/item/source)
	SIGNAL_HANDLER
	if(!isturf(source.loc))
		return
	var/old_timer = drop_cleanup_timers[source]
	if(old_timer)
		deltimer(old_timer)
	drop_cleanup_timers[source] = addtimer(CALLBACK(src, PROC_REF(dust_if_still_dropped), WEAKREF(source)), ARENA_WEAPON_DROP_TIMEOUT, TIMER_STOPPABLE)

/datum/element/arena_dropped_equipment/proc/on_equipment_moved(obj/item/source)
	SIGNAL_HANDLER
	// Picking the item up or putting it into storage cancels the floor timer.
	var/drop_timer = drop_cleanup_timers[source]
	if(!isturf(source.loc) && drop_timer)
		deltimer(drop_timer)
		drop_cleanup_timers -= source

/datum/element/arena_dropped_equipment/proc/dust_if_still_dropped(datum/weakref/item_ref)
	var/obj/item/dropped_equipment = item_ref.resolve()
	if(!dropped_equipment)
		return
	drop_cleanup_timers -= dropped_equipment
	if(isturf(dropped_equipment.loc))
		dropped_equipment.dust()

/// Arena-only armor variants allow the standard pistol to occupy the suit storage slot.
/// Keeping this whitelist local avoids changing what regular security armor can carry.
/obj/item/clothing/suit/armor/vest/marine/arena
/obj/item/clothing/suit/armor/vest/marine/arena/Initialize(mapload)
	. = ..()
	allowed += /obj/item/gun/ballistic/automatic/pistol

/obj/item/clothing/suit/armor/riot/arena
/obj/item/clothing/suit/armor/riot/arena/Initialize(mapload)
	. = ..()
	allowed += /obj/item/gun/ballistic/automatic/pistol

/obj/item/clothing/suit/armor/bulletproof/arena
/obj/item/clothing/suit/armor/bulletproof/arena/Initialize(mapload)
	. = ..()
	allowed += /obj/item/gun/ballistic/automatic/pistol

/obj/item/clothing/suit/armor/vest/alt/arena
/obj/item/clothing/suit/armor/vest/alt/arena/Initialize(mapload)
	. = ..()
	allowed += /obj/item/gun/ballistic/automatic/pistol

/obj/item/clothing/suit/armor/vest/marine/pmc/arena
/obj/item/clothing/suit/armor/vest/marine/pmc/arena/Initialize(mapload)
	. = ..()
	allowed += /obj/item/gun/ballistic/automatic/pistol

/obj/item/clothing/suit/armor/vest/old/arena
/obj/item/clothing/suit/armor/vest/old/arena/Initialize(mapload)
	. = ..()
	allowed += /obj/item/gun/ballistic/automatic/pistol

/// A spent casing stays on the floor for a while and then goes. The casings are not timed one by one: SSarena keeps them in a queue, see track_casing()
/datum/element/arena_casing

/datum/element/arena_casing/Attach(datum/target)
	. = ..()
	if(!istype(target, /obj/item/ammo_casing))
		return ELEMENT_INCOMPATIBLE
	RegisterSignal(target, COMSIG_CASING_EJECTED, PROC_REF(on_ejected))

/datum/element/arena_casing/Detach(datum/source)
	UnregisterSignal(source, COMSIG_CASING_EJECTED)
	return ..()

/datum/element/arena_casing/proc/on_ejected(obj/item/ammo_casing/source)
	SIGNAL_HANDLER
	SSarena.track_casing(source)

/datum/controller/subsystem/arena
	/// Casings on the floor -> world.time when they go. The lifetime is the same for all of them, so the oldest is always the first
	var/list/casing_queue = list()

/// The casing waits in the queue. If there are too many of them, the oldest goes at once
/datum/controller/subsystem/arena/proc/track_casing(obj/item/ammo_casing/casing)
	if(casing_queue[casing])
		return
	RegisterSignal(casing, COMSIG_QDELETING, PROC_REF(forget_casing))
	casing_queue[casing] = world.time + ARENA_CASING_LIFETIME
	while(length(casing_queue) > ARENA_CASING_LIMIT)
		var/obj/item/ammo_casing/oldest = casing_queue[1]
		forget_casing(oldest)
		qdel(oldest)

/datum/controller/subsystem/arena/proc/forget_casing(obj/item/ammo_casing/casing)
	SIGNAL_HANDLER
	casing_queue -= casing
	UnregisterSignal(casing, COMSIG_QDELETING)

/datum/controller/subsystem/arena/proc/process_casings()
	while(length(casing_queue))
		var/obj/item/ammo_casing/oldest = casing_queue[1]
		if(casing_queue[oldest] > world.time)
			return
		forget_casing(oldest)
		// Somebody who took the casing with them is not litter
		if(isturf(oldest.loc))
			qdel(oldest)

/datum/storage/security_belt/webbing/arena
/datum/storage/security_belt/webbing/arena/New(atom/parent, max_slots, max_specific_storage, max_total_storage, rustle_sound, remove_rustle_sound)
	. = ..()
	set_holdable(list(
		/obj/item/ammo_box,
		/obj/item/ammo_casing/shotgun,
		/obj/item/assembly/flash/handheld,
		/obj/item/assembly/flash/hypnotic,
		/obj/item/clothing/glasses,
		/obj/item/clothing/gloves,
		/obj/item/flashlight/seclite,
		/obj/item/food/donut,
		/obj/item/grenade,
		/obj/item/holosign_creator/security,
		/obj/item/knife/combat,
		/obj/item/melee/baton,
		/obj/item/radio,
		/obj/item/reagent_containers/spray/pepper,
		/obj/item/restraints/handcuffs,
		/obj/item/restraints/legcuffs/bola,
		/obj/item/reagent_containers/hypospray/medipen,
	))

/obj/item/storage/belt/security/webbing/arena
	name = "Arena combat webbing"
	storage_type = /datum/storage/security_belt/webbing/arena

/// Shared Arena outfit base. Every loadout gets a real ballistic weapon and a belt of spare magazines.
/datum/outfit/arena
	name = "Arena fighter"
	var/obj/item/gun/ballistic/primary_weapon
	var/obj/item/gun/ballistic/secondary_weapon
	var/class_description = ""
	var/icon = 'icons/hud/radial_ctf.dmi'
	var/icon_state = "ctf_rifleman"
	belt = /obj/item/storage/belt/security/webbing/arena
	shoes = /obj/item/clothing/shoes/combat
	suit_store = /obj/item/gun/ballistic/automatic/pistol

/datum/outfit/arena/post_equip(mob/living/carbon/human/user, visuals_only = FALSE)
	. = ..()
	if(visuals_only)
		return
	var/obj/item/gun/ballistic/sidearm = user.get_item_by_slot(ITEM_SLOT_SUITSTORE)
	if(istype(sidearm))
		sidearm.AddElement(/datum/element/arena_weapon)
	if(primary_weapon)
		var/obj/item/gun/ballistic/primary = new primary_weapon(user)
		primary.AddElement(/datum/element/arena_weapon)
		user.put_in_hands(primary)
	if(secondary_weapon)
		var/obj/item/gun/ballistic/secondary = new secondary_weapon(user)
		secondary.AddElement(/datum/element/arena_weapon)
		user.put_in_hands(secondary)
	// The spare magazines are cleaned up like the loaded one: dropped magazines go at once, spent casings stay for a while
	for(var/obj/item/ammo_box/magazine/spare in user.belt?.contents)
		spare.AddElement(/datum/element/delete_on_drop)
		for(var/obj/item/ammo_casing/casing as anything in spare.ammo_list())
			casing.AddElement(/datum/element/arena_casing)

// Loadout definitions shared between the Red and Blue variants.
/datum/outfit/arena/loadout/ak
	name = "AK-545"
	primary_weapon = /obj/item/gun/ballistic/automatic/hd_gun/rifle/assault_545/ak
	suit = /obj/item/clothing/suit/armor/vest/alt/arena
	head = null
	belt_contents = list(/obj/item/ammo_box/magazine/a545 = 2)
	r_pocket = /obj/item/reagent_containers/hypospray/medipen/blood_loss
	icon_state = "ctf_rifleman"
	class_description = "Assault: medium armor and helmet, two spare 5.45 magazines, and one smoke grenade. A balanced all-rounder."

/datum/outfit/arena/loadout/combat
	name = "Shotgun - Riot"
	primary_weapon = /obj/item/gun/ballistic/shotgun/hd_gun/bulldog/arena
	suit = /obj/item/clothing/suit/armor/vest/marine/security
	head = /obj/item/clothing/head/helmet/marine/security
	belt_contents = list(/obj/item/ammo_box/magazine/m12g = 2)
	r_pocket = /obj/item/reagent_containers/hypospray/medipen/blood_loss
	icon_state = "ctf_assaulter"
	class_description = "Breacher: heavy anti-melee armor and helmet with two spare 12-gauge drums. Extremely strong up close, limited at range and on ammunition."

/datum/outfit/arena/loadout/svd
	name = "SVD"
	primary_weapon = /obj/item/gun/ballistic/automatic/hd_gun/rifle/svd
	suit = /obj/item/clothing/suit/armor/bulletproof/arena
	head = /obj/item/clothing/head/helmet/marine
	belt_contents = list(/obj/item/ammo_box/magazine/a762svd = 2, /obj/item/grenade/smokebomb = 1)
	r_pocket = /obj/item/reagent_containers/hypospray/medipen/blood_loss
	icon_state = "ctf_marksman"
	class_description = "Marksman: strong bullet protection and helmet, two spare 7.62 magazines, and smoke for repositioning. Less forgiving at close range."

/datum/outfit/arena/loadout/ppsh
	name = "PPSh"
	primary_weapon = /obj/item/gun/ballistic/automatic/hd_gun/smg/ppsh
	suit = /obj/item/clothing/suit/armor/vest/alt/arena
	head = null
	belt_contents = list(/obj/item/ammo_box/magazine/ppsh9mm = 3, /obj/item/grenade/flashbang = 1)
	r_pocket = /obj/item/reagent_containers/hypospray/medipen/blood_loss
	icon_state = "ctf_rifleman"
	class_description = "Assault SMG: light armor, no helmet, three spare 9mm magazines, and one flashbang. Mobile, but vulnerable."

/datum/outfit/arena/loadout/g36
	name = "G36"
	primary_weapon = /obj/item/gun/ballistic/automatic/hd_gun/rifle/g36
	suit = /obj/item/clothing/suit/armor/vest/alt/arena
	head = /obj/item/clothing/head/helmet/marine
	belt_contents = list(/obj/item/ammo_box/magazine/a556g36 = 2)
	r_pocket = /obj/item/reagent_containers/hypospray/medipen/blood_loss
	icon_state = "ctf_rifleman"
	class_description = "Rifleman: PMC armor and helmet, two spare 5.56 magazines, and one fragmentation grenade. Versatile, but has less sustained ammunition."

/datum/outfit/arena/loadout/solitario
	name = "Solitario"
	primary_weapon = /obj/item/gun/ballistic/automatic/hd_gun/smg/solitario
	suit = /obj/item/clothing/suit/armor/vest/durathread/arena
	shoes = /obj/item/clothing/shoes/wheelys/rollerskates
	head = null
	mask = /obj/item/clothing/mask/madness_mask
	belt_contents = list(/obj/item/ammo_box/magazine/hksmg22lr = 2, /obj/item/grenade/frag = 1)
	r_pocket = /obj/item/reagent_containers/hypospray/medipen/blood_loss
	icon_state = "ctf_rifleman"
	class_description = "Scout: minimal armor, no helmet, four spare .22 LR magazines, and smoke. High mobility and ammunition, low protection and stopping power."

/obj/item/clothing/suit/armor/vest/durathread/arena/Initialize(mapload)
	. = ..()
	ADD_TRAIT(src, TRAIT_NODROP, INNATE_TRAIT)
/obj/item/clothing/mask/madness_mask/arena/Initialize(mapload)
	. = ..()
	ADD_TRAIT(src, TRAIT_NODROP, INNATE_TRAIT)
/obj/item/clothing/shoes/wheelys/rollerskates/Initialize(mapload)
	. = ..()
	ADD_TRAIT(src, TRAIT_NODROP, INNATE_TRAIT)

/datum/outfit/arena/loadout/revolver
	name = "Revolver Man"
	primary_weapon = /obj/item/gun/ballistic/revolver/hd_gun/gado/ctf
	suit = /obj/item/clothing/suit/armor/vest/alt/arena
	head = /obj/item/clothing/head/helmet/marine
	suit_store = null
	belt_contents = list(/obj/item/ammo_box/magazine/ammo_stack/c357/loaded = 2)
	r_pocket = /obj/item/reagent_containers/hypospray/medipen/blood_loss
	icon_state = "ctf_marksman"
	class_description = "Rev: .357-caliber revolvers light armor, two reserve ammunition stacks, and a blood-loss autoinjector."

// MARK: Uniform
/obj/item/clothing/under/color/arena/red
	name = "red jumpsuit"
	icon_state = "/obj/item/clothing/under/color/red"
	greyscale_colors = "#eb0c07"

/obj/item/clothing/under/color/arena/blue
	name = "blue jumpsuit"
	icon_state = "/obj/item/clothing/under/color/blue"
	greyscale_colors = "#52aecc"

/obj/item/clothing/under/color/arena/Initialize(mapload)
	. = ..()
	ADD_TRAIT(src, TRAIT_NODROP, INNATE_TRAIT)

// Red team outfit paths.
/datum/outfit/arena/red/ak
	parent_type = /datum/outfit/arena/loadout/ak
	uniform = /obj/item/clothing/under/color/arena/red

/datum/outfit/arena/red/combat
	parent_type = /datum/outfit/arena/loadout/combat
	uniform = /obj/item/clothing/under/color/arena/red

/datum/outfit/arena/red/svd
	parent_type = /datum/outfit/arena/loadout/svd
	uniform = /obj/item/clothing/under/color/arena/red

/datum/outfit/arena/red/ppsh
	parent_type = /datum/outfit/arena/loadout/ppsh
	uniform = /obj/item/clothing/under/color/arena/red

/datum/outfit/arena/red/g36
	parent_type = /datum/outfit/arena/loadout/g36
	uniform = /obj/item/clothing/under/color/arena/red

/datum/outfit/arena/red/solitario
	parent_type = /datum/outfit/arena/loadout/solitario
	uniform = /obj/item/clothing/under/color/arena/red

/datum/outfit/arena/red/revolver
	parent_type = /datum/outfit/arena/loadout/revolver
	uniform = /obj/item/clothing/under/color/arena/red

// Blue team outfit paths.
/datum/outfit/arena/blue/ak
	parent_type = /datum/outfit/arena/loadout/ak
	uniform = /obj/item/clothing/under/color/arena/blue

/datum/outfit/arena/blue/combat
	parent_type = /datum/outfit/arena/loadout/combat
	uniform = /obj/item/clothing/under/color/arena/blue

/datum/outfit/arena/blue/svd
	parent_type = /datum/outfit/arena/loadout/svd
	uniform = /obj/item/clothing/under/color/arena/blue

/datum/outfit/arena/blue/ppsh
	parent_type = /datum/outfit/arena/loadout/ppsh
	uniform = /obj/item/clothing/under/color/arena/blue

/datum/outfit/arena/blue/g36
	parent_type = /datum/outfit/arena/loadout/g36
	uniform = /obj/item/clothing/under/color/arena/blue

/datum/outfit/arena/blue/solitario
	parent_type = /datum/outfit/arena/loadout/solitario
	uniform = /obj/item/clothing/under/color/arena/blue

/datum/outfit/arena/blue/revolver
	parent_type = /datum/outfit/arena/loadout/revolver
	uniform = /obj/item/clothing/under/color/arena/blue

// MARK: TeamFight loadout beacons. CTF maps keep their existing CTF controllers.
/obj/machinery/arena/loadout_beacon
	name = "Arena equipment beacon"
	desc = "Select a combat preset for your team."
	icon = 'icons/obj/machines/beacon.dmi'
	icon_state = "syndbeacon"
	density = TRUE
	anchored = TRUE
	use_power = NO_POWER_USE
	resistance_flags = INDESTRUCTIBLE | LAVA_PROOF | FIRE_PROOF | UNACIDABLE | ACID_PROOF
	/// Null on generic map-placed beacons: the match assigns the nearest team spawn.
	var/team

/obj/machinery/arena/loadout_beacon/proc/set_team(new_team)
	team = new_team
	switch(team)
		if(ARENA_TEAM_RED)
			name = "Red team equipment beacon"
			icon_state = "syndbeacon"
		if(ARENA_TEAM_BLUE)
			name = "Blue team equipment beacon"
			icon_state = "bluebeacon"

/obj/machinery/arena/loadout_beacon/red
	name = "Red team equipment beacon"
	icon_state = "syndbeacon"
	team = ARENA_TEAM_RED

/obj/machinery/arena/loadout_beacon/blue
	name = "Blue team equipment beacon"
	icon_state = "bluebeacon"
	team = ARENA_TEAM_BLUE

/obj/machinery/arena/loadout_beacon/attack_hand(mob/living/user, list/modifiers)
	if(SSarena.mode_active && SSarena.match?.template.mode == ARENA_MODE_TEAMFIGHT)
		SSarena.select_teamfight_loadout(user, src, team)
		return TRUE
	return ..()

/obj/machinery/arena/loadout_beacon/attack_ghost(mob/user)
	if(SSarena.mode_active && SSarena.match?.template.mode == ARENA_MODE_TEAMFIGHT)
		SSarena.select_teamfight_loadout(user, src, team)
		return
	return ..()

/datum/controller/subsystem/arena/proc/select_teamfight_loadout(mob/user, obj/machinery/arena/loadout_beacon/beacon, expected_team)
	if(!mode_active || match?.template.mode != ARENA_MODE_TEAMFIGHT || !user?.client)
		return FALSE
	var/datum/arena_player/player = get_player(user.ckey)
	if(!player || player.team != expected_team)
		to_chat(user, span_warning("Pick your equipment at the beacon of your own team."), type = MESSAGE_TYPE_INFO)
		return FALSE

	var/list/choices = list()
	var/list/class_ids = list()
	for(var/class_id in class_names)
		var/class_name = class_names[class_id]
		var/datum/outfit/arena/class = arena_class_outfit(class_id, player.team)
		if(!ispath(class))
			continue
		var/datum/radial_menu_choice/option = new
		var/obj/item/gun/ballistic/primary_weapon = initial(class.primary_weapon)
		if(primary_weapon)
			option.image = image(icon = initial(primary_weapon.icon), icon_state = initial(primary_weapon.icon_state))
		else
			option.image = image(icon = initial(class.icon), icon_state = initial(class.icon_state))
		option.info = span_boldnotice("[initial(class.class_description)]")
		choices[class_name] = option
		class_ids[class_name] = class_id

	var/choice = show_radial_menu(user, beacon, choices, require_near = TRUE, radius = 38)
	if(!choice || QDELETED(beacon) || !user.client || !mode_active || match?.template.mode != ARENA_MODE_TEAMFIGHT || get_player(user.ckey) != player)
		return FALSE

	var/selected_class = class_ids[choice]
	if(!selected_class)
		return FALSE
	player.class = selected_class
	if(isobserver(user))
		to_chat(user, span_notice("You will enter the next round with [choice]."), type = MESSAGE_TYPE_INFO)
		return TRUE
	if(player.body != user || user.stat == DEAD)
		return FALSE
	if(match.stage == ARENA_STAGE_PREP)
		match.change_class(player)
		to_chat(user, span_notice("You take the [choice] equipment."), type = MESSAGE_TYPE_INFO)
	else
		to_chat(user, span_notice("Your [choice] loadout is saved for the next round."), type = MESSAGE_TYPE_INFO)
	return TRUE
