// MARK: Hub
// Everybody who waits for a round is a living body in the hub: from the moment of joining, in the queue and between the rounds.
// A player enters a round as a ghost -> fighter, the dead of a round are ghosts until the round is over.

/datum/outfit/arena_hub
	name = "Arena Hub"
	uniform = /obj/item/clothing/under/color/grey
	shoes = /obj/item/clothing/shoes/sneakers/black

/// The place of the hub where the players appear
/datum/controller/subsystem/arena/proc/get_hub_turf()
	var/obj/effect/landmark/observer_start/hub_point
	for(var/obj/effect/landmark/observer_start/candidate as anything in GLOB.landmarks_list)
		if(istype(get_area(candidate), /area/arena/hub))
			hub_point = candidate
			break
	if(!hub_point && length(GLOB.newplayer_start))
		return get_turf(pick(GLOB.newplayer_start))
	if(!hub_point)
		return null
	var/turf/hub_turf = get_turf(hub_point)
	var/list/around = get_adjacent_open_turfs(hub_turf)
	return length(around) ? pick(around + hub_turf) : hub_turf

/datum/controller/subsystem/arena/proc/is_hub_body(mob/target)
	return ishuman(target) && HAS_TRAIT_FROM(target, TRAIT_GODMODE, ARENA_TRAIT)

/// Gives the client a living body in the hub, from the lobby or from a ghost
/datum/controller/subsystem/arena/proc/spawn_hub_body(client/player_client)
	var/mob/old_mob = player_client?.mob
	if(!old_mob)
		return null
	if(is_hub_body(old_mob))
		return old_mob
	if(!isnewplayer(old_mob) && !isobserver(old_mob))
		return null
	var/turf/start = get_hub_turf()
	if(!start)
		return null
	var/mob/living/carbon/human/body = new(start)
	player_client.prefs.safe_transfer_prefs_to(body, is_antag = TRUE)
	if(body.dna.species.outfit_important_for_life)
		body.set_species(/datum/species/human)
	body.equipOutfit(/datum/outfit/arena_hub)
	ADD_TRAIT(body, TRAIT_GODMODE, ARENA_TRAIT)
	ADD_TRAIT(body, TRAIT_PACIFISM, ARENA_TRAIT)
	// The mind moves by hand and the key after it, like it is done for the new characters of the lobby
	var/datum/mind/old_mind = old_mob.mind
	if(old_mind)
		old_mind.active = FALSE
		old_mind.transfer_to(body)
	body.PossessByPlayer(player_client.ckey)
	if(old_mind)
		old_mind.active = TRUE
	body.stop_sound_channel(CHANNEL_LOBBYMUSIC)
	qdel(old_mob)
	return body

/// The hub body of a player who enters a round turns into a ghost, the round takes the ghost
/datum/controller/subsystem/arena/proc/release_hub_body(client/player_client)
	var/mob/hub_body = player_client?.mob
	if(!is_hub_body(hub_body))
		return
	var/mob/dead/observer/ghost = hub_body.ghostize(can_reenter_corpse = TRUE, forced = TRUE)
	if(QDELETED(ghost))
		return
	qdel(hub_body)

/// The round is over: everybody who plays gets a body in the hub, the ghosts and the survivors alike
/datum/controller/subsystem/arena/proc/send_players_to_hub()
	for(var/datum/arena_player/player as anything in players_list())
		var/client/player_client = player.get_client()
		if(player_client)
			spawn_hub_body(player_client)

/client/verb/arena_team_menu()
	set name = "Arena Menu"
	set category = "OOC"
	set desc = "Choose a team and a class in the arena."
	SSarena.open_menu(mob)
