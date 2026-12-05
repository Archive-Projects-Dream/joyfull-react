/// Somebody who takes part in the series. Exists from the moment a team was chosen until the server round ends.
/datum/arena_player
	var/ckey
	var/name
	var/team
	/// Key of the class from SSarena.class_names
	var/class = ARENA_DEFAULT_CLASS
	var/kills = 0
	var/deaths = 0
	var/round_kills = 0
	/// Number of the round in which this player was spawned, 0 while they only wait in the queue
	var/round_number = 0
	/// The body in the current round, null when the player waits as a ghost
	var/mob/living/carbon/human/body
	/// References to gear issued by the current class, including weapons dropped on the floor.
	var/list/loadout_items = list()

/datum/arena_player/New(client/owner, team)
	ckey = owner?.ckey
	name = owner?.prefs?.read_preference(/datum/preference/name/real_name) || ckey
	src.team = team

/datum/arena_player/Destroy()
	body = null
	return ..()

/// Deletes every item issued by the previous class, even if the player already dropped it.
/datum/arena_player/proc/clear_loadout_items()
	for(var/obj/item/loadout_item as anything in loadout_items)
		if(!QDELETED(loadout_item))
			qdel(loadout_item)
	loadout_items = list()

/datum/arena_player/proc/clear_loadout_weapons()
	for(var/obj/item/gun/weapon as anything in loadout_items.Copy())
		loadout_items -= weapon
		if(!QDELETED(weapon))
			qdel(weapon)

/// Worn kit pieces use the Arena floor cleanup. Weapons and ammunition keep their own cleanup rules.
/datum/arena_player/proc/track_dropped_equipment()
	for(var/obj/item/loadout_item as anything in loadout_items)
		if(
			!loadout_item.slot_flags \
			|| istype(loadout_item, /obj/item/gun) \
			|| istype(loadout_item, /obj/item/ammo_box) \
			|| istype(loadout_item, /obj/item/reagent_containers) \
			|| istype(loadout_item, /obj/item/grenade)
		)
			continue
		loadout_item.AddElement(/datum/element/arena_dropped_equipment)

/datum/arena_player/proc/get_client()
	return GLOB.directory[ckey]

/datum/arena_player/proc/is_alive()
	return !QDELETED(body) && body.stat != DEAD && body.client

/// Arena-specific outfit for a class and team. Public Ghost CTF presets remain separate.
/proc/arena_class_outfit(class_id, team)
	return text2path("/datum/outfit/arena/[team]/[class_id]")

/// The CTF names its teams "Red" and "Blue"
/proc/arena_ctf_team(team)
	return team == ARENA_TEAM_RED ? ARENA_CTF_RED : ARENA_CTF_BLUE
