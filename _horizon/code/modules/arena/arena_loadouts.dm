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

/datum/element/arena_weapon/Attach(datum/target)
	. = ..()
	if(!istype(target, /obj/item/gun/ballistic))
		return ELEMENT_INCOMPATIBLE
	var/obj/item/gun/ballistic/gun = target
	gun.safety_flags &= ~GUN_SAFETY_ENABLED
	gun.AddElement(/datum/element/delete_on_drop)
	for(var/obj/item/ammo_casing/casing as anything in gun.magazine?.ammo_list())
		casing.AddElement(/datum/element/delete_on_drop)
	gun.chambered?.AddElement(/datum/element/delete_on_drop)
	RegisterSignal(gun, COMSIG_PROJECTILE_BEFORE_FIRE, PROC_REF(on_before_fire))
	gun.update_appearance()

/datum/element/arena_weapon/Detach(datum/source)
	UnregisterSignal(source, COMSIG_PROJECTILE_BEFORE_FIRE)
	return ..()

/datum/element/arena_weapon/proc/on_before_fire(obj/item/gun/source, obj/projectile/projectile, atom/original)
	SIGNAL_HANDLER
	projectile.AddElement(/datum/element/ctf_projectile)

/// Shared Arena outfit base. Every loadout gets a real ballistic weapon and a belt of spare magazines.
/datum/outfit/arena
	name = "Arena fighter"
	var/obj/item/gun/ballistic/primary_weapon
	var/class_description = ""
	var/icon = 'icons/hud/radial_ctf.dmi'
	var/icon_state = "ctf_rifleman"
	belt = /obj/item/storage/belt/security/webbing

/datum/outfit/arena/post_equip(mob/living/carbon/human/user, visuals_only = FALSE)
	. = ..()
	if(visuals_only || !primary_weapon)
		return
	var/obj/item/gun/ballistic/primary = new primary_weapon(user)
	primary.AddElement(/datum/element/arena_weapon)
	user.put_in_hands(primary)

// Loadout definitions shared between the Red and Blue variants.
/datum/outfit/arena/loadout/ak
	name = "AK-545"
	primary_weapon = /obj/item/gun/ballistic/automatic/hd_gun/rifle/assault_545/ak
	suit = /obj/item/clothing/suit/armor/vest/marine
	head = /obj/item/clothing/head/helmet/marine
	belt_contents = list(/obj/item/ammo_box/magazine/a545 = 3)
	icon_state = "ctf_rifleman"
	class_description = "Balanced assault rifle with a full marine armor set and three spare 5.45 magazines."

/datum/outfit/arena/loadout/combat
	name = "Bulldog"
	primary_weapon = /obj/item/gun/ballistic/shotgun/hd_gun/bulldog/arena
	suit = /obj/item/clothing/suit/armor/riot
	head = /obj/item/clothing/head/helmet/marine
	belt_contents = list(/obj/item/ammo_box/magazine/m12g = 3)
	icon_state = "ctf_assaulter"
	class_description = "Close-range shotgun preset with heavy anti-melee armor and three spare 12-gauge drum magazines."

/datum/outfit/arena/loadout/svd
	name = "SVD"
	primary_weapon = /obj/item/gun/ballistic/automatic/hd_gun/rifle/svd
	suit = /obj/item/clothing/suit/armor/bulletproof
	head = /obj/item/clothing/head/helmet/marine
	belt_contents = list(/obj/item/ammo_box/magazine/a762svd = 3)
	icon_state = "ctf_marksman"
	class_description = "Long-range marksman rifle with heavy bullet-resistant armor and three spare 7.62 magazines."

/datum/outfit/arena/loadout/ppsh
	name = "PPSh"
	primary_weapon = /obj/item/gun/ballistic/automatic/hd_gun/smg/ppsh
	suit = /obj/item/clothing/suit/armor/vest/alt
	head = null
	belt_contents = list(/obj/item/ammo_box/magazine/ppsh9mm = 3)
	icon_state = "ctf_rifleman"
	class_description = "Mobile close-to-mid-range SMG preset with light armor and three spare 9mm magazines."

/datum/outfit/arena/loadout/g36
	name = "G36"
	primary_weapon = /obj/item/gun/ballistic/automatic/hd_gun/rifle/g36
	suit = /obj/item/clothing/suit/armor/vest/marine/pmc
	head = /obj/item/clothing/head/helmet/marine
	belt_contents = list(/obj/item/ammo_box/magazine/a556g36 = 3)
	icon_state = "ctf_rifleman"
	class_description = "Versatile 5.56 carbine with PMC armor and three spare 5.56 magazines."

/datum/outfit/arena/loadout/solitario
	name = "Solitario"
	primary_weapon = /obj/item/gun/ballistic/automatic/hd_gun/smg/solitario
	suit = /obj/item/clothing/suit/armor/vest/old
	head = null
	belt_contents = list(/obj/item/ammo_box/magazine/hksmg22lr = 3)
	icon_state = "ctf_rifleman"
	class_description = "Lightweight SMG preset with minimal armor and three spare .22 LR magazines."

// Red team outfit paths.
/datum/outfit/arena/red/ak
	parent_type = /datum/outfit/arena/loadout/ak
	uniform = /obj/item/clothing/under/color/red

/datum/outfit/arena/red/combat
	parent_type = /datum/outfit/arena/loadout/combat
	uniform = /obj/item/clothing/under/color/red

/datum/outfit/arena/red/svd
	parent_type = /datum/outfit/arena/loadout/svd
	uniform = /obj/item/clothing/under/color/red

/datum/outfit/arena/red/ppsh
	parent_type = /datum/outfit/arena/loadout/ppsh
	uniform = /obj/item/clothing/under/color/red

/datum/outfit/arena/red/g36
	parent_type = /datum/outfit/arena/loadout/g36
	uniform = /obj/item/clothing/under/color/red

/datum/outfit/arena/red/solitario
	parent_type = /datum/outfit/arena/loadout/solitario
	uniform = /obj/item/clothing/under/color/red

// Blue team outfit paths.
/datum/outfit/arena/blue/ak
	parent_type = /datum/outfit/arena/loadout/ak
	uniform = /obj/item/clothing/under/color/blue

/datum/outfit/arena/blue/combat
	parent_type = /datum/outfit/arena/loadout/combat
	uniform = /obj/item/clothing/under/color/blue

/datum/outfit/arena/blue/svd
	parent_type = /datum/outfit/arena/loadout/svd
	uniform = /obj/item/clothing/under/color/blue

/datum/outfit/arena/blue/ppsh
	parent_type = /datum/outfit/arena/loadout/ppsh
	uniform = /obj/item/clothing/under/color/blue

/datum/outfit/arena/blue/g36
	parent_type = /datum/outfit/arena/loadout/g36
	uniform = /obj/item/clothing/under/color/blue

/datum/outfit/arena/blue/solitario
	parent_type = /datum/outfit/arena/loadout/solitario
	uniform = /obj/item/clothing/under/color/blue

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
	var/team = ARENA_TEAM_RED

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
		to_chat(user, span_warning("Pick your equipment at the beacon of your own team."))
		return FALSE

	var/list/choices = list()
	var/list/class_ids = list()
	for(var/class_id in class_names)
		var/class_name = class_names[class_id]
		var/datum/outfit/arena/class = arena_class_outfit(class_id, player.team)
		if(!ispath(class))
			continue
		var/datum/radial_menu_choice/option = new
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
		to_chat(user, span_notice("You will enter the next round with [choice]."))
		return TRUE
	if(player.body != user || user.stat == DEAD)
		return FALSE
	if(match.stage == ARENA_STAGE_PREP)
		match.change_class(player)
		to_chat(user, span_notice("You take the [choice] equipment."))
	else
		to_chat(user, span_notice("Your [choice] loadout is saved for the next round."))
	return TRUE
