/// Arena maps keep their terrain intact when explosions hit; occupants still receive the contents explosion pass.
/datum/element/arena_blast_shield
	element_flags = ELEMENT_DETACH_ON_HOST_DESTROY

/datum/element/arena_blast_shield/Attach(datum/target)
	. = ..()
	if(!isturf(target))
		return ELEMENT_INCOMPATIBLE
	RegisterSignal(target, COMSIG_ATOM_PRE_EX_ACT, PROC_REF(block_terrain_explosion))
	RegisterSignal(target, COMSIG_TURF_CHANGE, PROC_REF(on_turf_change))

/datum/element/arena_blast_shield/Detach(datum/source)
	UnregisterSignal(source, list(COMSIG_ATOM_PRE_EX_ACT, COMSIG_TURF_CHANGE))
	return ..()

/// Walls remain destructible. Floors and the terrain exposed beneath destroyed walls stay intact.
/datum/element/arena_blast_shield/proc/block_terrain_explosion(turf/source, severity, target)
	SIGNAL_HANDLER
	if(istype(source, /turf/closed/wall))
		return
	return COMPONENT_CANCEL_EX_ACT

/// When a wall is replaced by its baseturf after an explosion, protect that newly exposed floor too.
/datum/element/arena_blast_shield/proc/protect_replacement_floor(turf/new_turf)
	if(istype(new_turf, /turf/open/floor))
		new_turf.AddElement(/datum/element/arena_blast_shield)

/datum/element/arena_blast_shield/proc/on_turf_change(turf/source, path, list/new_baseturfs, flags, list/post_change_callbacks)
	SIGNAL_HANDLER
	if(ispath(path, /turf/open/floor))
		post_change_callbacks += CALLBACK(src, PROC_REF(protect_replacement_floor))

/// One round on one map. Loads the map into a reservation, spawns the players, scores the kills and frees everything at the end.
/datum/arena_match
	var/datum/lazy_template/arena/template
	var/datum/turf_reservation/reservation
	var/stage = ARENA_STAGE_LOADING
	var/stage_end = 0
	var/number
	/// The map could not be played, the round does not count
	var/aborted = FALSE
	var/cleaning = FALSE
	/// team -> kills of the enemies in this round
	var/list/team_kills = list()
	/// body -> /datum/arena_player
	var/list/owners = list()
	/// body -> list(ckey, weapon, time) of the last hit made by a player
	var/list/last_hits = list()
	/// team -> spawn landmarks that were not used yet
	var/list/spawn_pool = list()
	var/datum/ctf_controller/ctf
	var/winner
	/// True for an admin-forced debug round where a team may intentionally be empty.
	var/ignore_empty_team_elimination = FALSE

/datum/arena_match/New(datum/lazy_template/arena/template, number)
	src.template = template
	src.number = number
	team_kills = list(ARENA_TEAM_RED = 0, ARENA_TEAM_BLUE = 0)

/datum/arena_match/Destroy()
	for(var/mob/body as anything in owners)
		UnregisterSignal(body, list(COMSIG_MOB_AFTER_APPLY_DAMAGE, COMSIG_LIVING_DEATH, COMSIG_LIVING_STATUS_KNOCKDOWN, COMSIG_QDELETING))
	owners = null
	last_hits = null
	spawn_pool = null
	template = null
	reservation = null
	ctf = null
	return ..()

/datum/arena_match/proc/announce(message)
	to_chat(world, span_boldannounce("Arena: [message]"), type = MESSAGE_TYPE_INFO)

// MARK: Start
/// Loads the map, then the preparation begins and everybody enters
/datum/arena_match/proc/start()
	SSarena.clear_spawns()
	reservation = template.lazy_load()
	if(QDELETED(src))
		return
	if(!reservation)
		abort("the map could not be loaded.")
		return
	prepare_arena_environment()
	if(template.mode == ARENA_MODE_CTF)
		if(!setup_ctf())
			return
	else
		if(!length(SSarena.spawn_points[ARENA_TEAM_RED]) || !length(SSarena.spawn_points[ARENA_TEAM_BLUE]))
			abort("the map has no spawns for both teams.")
			return
		if(!find_teamfight_beacons())
			abort("the map must contain at least one equipment beacon for each team.")
			return
	for(var/datum/arena_player/player as anything in SSarena.players_list())
		player.round_kills = 0
		player.round_number = 0
	stage = ARENA_STAGE_PREP
	stage_end = world.time + ARENA_PREP_TIME
	announce("round [number]/[ARENA_SERIES_ROUNDS] on [template.name]. Choose your equipment at your team's beacon!")
	for(var/datum/arena_player/player as anything in SSarena.get_participants())
		spawn_player(player)

/// Arena maps are combat spaces, not station-atmos puzzles. Restore breathable air only on vacuum floor tiles.
/// Existing pressurized rooms and deliberately open space remain unchanged.
/datum/arena_match/proc/prepare_arena_environment()
	if(!reservation)
		return
	for(var/index in 1 to length(reservation.bottom_left_turfs))
		var/turf/bottom_left = reservation.bottom_left_turfs[index]
		var/turf/top_right = reservation.top_right_turfs[index]
		for(var/turf/arena_turf as anything in block(bottom_left, top_right))
			// Keep Arena floors from being blown into space. Walls are explicitly allowed to react to explosions;
			// their replacement plating inherits the same protection through COMSIG_TURF_CHANGE.
			arena_turf.AddElement(/datum/element/arena_blast_shield)
			if(!istype(arena_turf, /turf/open/floor))
				continue
			var/turf/open/floor/floor = arena_turf
			if(!floor.air || floor.air.return_pressure() >= 5)
				continue
			floor.atmos_spawn_air("o2=22;n2=82;TEMP=293.15")

/datum/arena_match/proc/abort(reason)
	aborted = TRUE
	message_admins("Arena: round on [template.name] was cancelled, [reason]")
	announce("the round was cancelled, [reason]")
	stage = ARENA_STAGE_ENDING
	stage_end = world.time

/// Validates the beacons placed in the loaded map. Generic beacons are assigned to the nearest team spawn on the same Z-level.
/datum/arena_match/proc/find_teamfight_beacons()
	var/list/team_has_beacon = list(ARENA_TEAM_RED = FALSE, ARENA_TEAM_BLUE = FALSE)
	for(var/obj/machinery/arena/loadout_beacon/beacon as anything in SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/arena/loadout_beacon))
		if(!in_reservation(beacon))
			continue
		if(isnull(beacon.team))
			beacon.team = get_nearest_beacon_team(beacon)
		if(beacon.team in SSarena.teams)
			beacon.set_team(beacon.team)
			team_has_beacon[beacon.team] = TRUE
	return team_has_beacon[ARENA_TEAM_RED] && team_has_beacon[ARENA_TEAM_BLUE]

/// Generic map-placed beacons inherit the team of the nearest spawn landmark. Same-Z spawns are preferred.
/// A tie between different teams is left unassigned so the map must resolve it with a red/blue subtype.
/datum/arena_match/proc/get_nearest_beacon_team(obj/machinery/arena/loadout_beacon/beacon)
	var/turf/beacon_turf = get_turf(beacon)
	if(!beacon_turf)
		return null
	var/nearest_team
	var/nearest_distance = INFINITY
	var/ambiguous = FALSE
	for(var/team in SSarena.teams)
		for(var/obj/effect/landmark/arena_spawn/spawn_point as anything in SSarena.spawn_points[team])
			var/turf/spawn_turf = get_turf(spawn_point)
			if(!spawn_turf || spawn_turf.z != beacon_turf.z)
				continue
			var/distance = get_dist(beacon_turf, spawn_turf)
			if(distance < nearest_distance)
				nearest_team = team
				nearest_distance = distance
				ambiguous = FALSE
			else if(distance == nearest_distance && nearest_team != team)
				ambiguous = TRUE
	if(ambiguous)
		return null
	return nearest_team

/datum/arena_match/proc/setup_ctf()
	ctf = GLOB.ctf_games[CTF_GHOST_CTF_GAME_ID]
	if(!ctf || !ctf.teams[ARENA_CTF_RED] || !ctf.teams[ARENA_CTF_BLUE])
		abort("the map has no red and blue CTF teams.")
		return FALSE
	var/datum/lazy_template/arena/ctf/ctf_template = template
	ctf.setup_rules(ctf_template.points_to_win)
	RegisterSignal(ctf, COMSIG_CTF_VICTORY, PROC_REF(on_ctf_victory))
	ctf.start_ctf()
	return TRUE

// MARK: Spawning
/// Puts a player into the round, they must be a ghost and the round must have no body of theirs yet
/datum/arena_match/proc/spawn_player(datum/arena_player/player)
	var/client/player_client = player.get_client()
	if(!player_client || !QDELETED(player.body))
		return
	if(stage != ARENA_STAGE_PREP && stage != ARENA_STAGE_ACTIVE)
		return
	SSarena.release_hub_body(player_client)
	if(!isobserver(player_client.mob))
		return
	var/mob/living/carbon/human/body = (template.mode == ARENA_MODE_CTF) ? spawn_ctf_body(player, player_client) : spawn_fighter(player, player_client)
	if(!body)
		return
	// Arena fighters use a 100-point health pool; this applies to TeamFight and every CTF respawn.
	body.maxHealth = ARENA_FIGHTER_MAX_HEALTH
	body.health = ARENA_FIGHTER_MAX_HEALTH
	// Snapshot every issued item, including nested belt contents and guns that may later be dropped.
	player.loadout_items = body.get_all_gear(INCLUDE_ACCESSORIES, recursive = TRUE)
	if(template.mode == ARENA_MODE_CTF)
		player.track_dropped_equipment()
	// Arena fighters keep normal gravity even on maps with zero-gravity or space areas.
	body.AddElement(/datum/element/forced_gravity, STANDARD_GRAVITY, TRUE, TRUE)
	body.refresh_gravity()
	player.name = body.real_name
	player.round_number = number
	player.body = body
	owners[body] = player
	RegisterSignal(body, COMSIG_MOB_AFTER_APPLY_DAMAGE, PROC_REF(on_body_damaged))
	RegisterSignal(body, COMSIG_LIVING_DEATH, PROC_REF(on_body_death))
	RegisterSignal(body, COMSIG_LIVING_STATUS_KNOCKDOWN, PROC_REF(on_body_knockdown))
	RegisterSignal(body, COMSIG_QDELETING, PROC_REF(on_body_deleted))
	SSarena.clear_ctf_respawn_timer(player.ckey)
	if(template.mode == ARENA_MODE_CTF)
		to_chat(body, span_userdanger("You fight for the [player.team] team! Change your equipment at the beacon of your team."), type = MESSAGE_TYPE_INFO)
	else
		if(stage == ARENA_STAGE_PREP)
			GLOB.arena_menu.ui_interact(body)
		to_chat(body, span_userdanger("You fight for the [player.team] team! Choose your equipment at your team's beacon."), type = MESSAGE_TYPE_INFO)

/datum/arena_match/proc/spawn_fighter(datum/arena_player/player, client/player_client)
	var/turf/spawn_turf = get_spawn_turf(player.team)
	if(!spawn_turf)
		return null
	var/mob/living/carbon/human/body = new(spawn_turf)
	player_client.prefs.safe_transfer_prefs_to(body, is_antag = TRUE)
	if(body.dna.species.outfit_important_for_life)
		body.set_species(/datum/species/human)
	// The component has to know the ghost before the mind leaves it
	var/datum/mind/old_mind = player_client.mob.mind
	if(old_mind)
		body.AddComponent(/datum/component/temporary_body, old_mind = old_mind, return_on_death = TRUE)
	body.PossessByPlayer(player_client.ckey)
	body.add_faction(player.team)
	equip_class(player, body)
	return body

/datum/arena_match/proc/spawn_ctf_body(datum/arena_player/player, client/player_client)
	var/datum/ctf_team/ctf_team = ctf?.teams[arena_ctf_team(player.team)]
	if(!ctf_team?.spawner)
		return null
	var/datum/component/ctf_player/ctf_player = ctf.get_player_component(arena_ctf_team(player.team), player.ckey)
	return ctf_team.spawner.spawn_team_member(player_client, ctf_player, arena_class_outfit(player.class, player.team))

/datum/arena_match/proc/get_spawn_turf(team)
	var/list/pool = spawn_pool[team]
	if(!length(pool))
		var/list/points = SSarena.spawn_points[team]
		if(!length(points))
			return null
		pool = points.Copy()
		spawn_pool[team] = pool
	var/obj/effect/landmark/arena_spawn/spawn_point = pick_n_take(pool)
	return get_turf(spawn_point)

/datum/arena_match/proc/equip_class(datum/arena_player/player, mob/living/carbon/human/body)
	// Remove the last kit from the body and from the map, including any guns that were dropped.
	player.clear_loadout_items()
	body.delete_equipment()
	body.equipOutfit(arena_class_outfit(player.class, player.team))
	player.loadout_items = body.get_all_gear(INCLUDE_ACCESSORIES, recursive = TRUE)
	player.track_dropped_equipment()

/// The player picked another class: in the preparation, or at the beacon in CTF
/datum/arena_match/proc/change_class(datum/arena_player/player)
	if(QDELETED(player.body) || (stage != ARENA_STAGE_PREP && template.mode != ARENA_MODE_CTF))
		return
	equip_class(player, player.body)

// MARK: Stages
/datum/arena_match/proc/run_stage()
	switch(stage)
		if(ARENA_STAGE_PREP)
			if(world.time >= stage_end)
				begin_fighting()
		if(ARENA_STAGE_ACTIVE)
			if(template.mode == ARENA_MODE_CTF)
				respawn_ctf_players()
			check_end()
		if(ARENA_STAGE_ENDING)
			if(world.time >= stage_end && !cleaning)
				cleaning = TRUE
				INVOKE_ASYNC(src, PROC_REF(cleanup))

/datum/arena_match/proc/begin_fighting()
	for(var/mob/living/carbon/human/body as anything in owners)
		// Whoever did not pick in time is closed out of the window
		SStgui.close_user_uis(body, GLOB.arena_menu)
	open_poddoors()
	stage = ARENA_STAGE_ACTIVE
	stage_end = world.time + ((template.mode == ARENA_MODE_CTF) ? ARENA_CTF_ROUND_TIME : ARENA_ROUND_TIME)
	announce("fight!")

/// The maps keep the teams behind blast doors and shutters during the preparation, they all open when the fight begins
/datum/arena_match/proc/open_poddoors()
	for(var/obj/machinery/door/poddoor/door as anything in SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/door/poddoor))
		if(door.density && in_reservation(door))
			INVOKE_ASYNC(door, TYPE_PROC_REF(/obj/machinery/door, open))

/// CTF allows respawns: a dead player comes back when the CTF cooldown is over
/datum/arena_match/proc/respawn_ctf_players()
	for(var/datum/arena_player/player as anything in SSarena.get_participants())
		if(player.round_number != number || !QDELETED(player.body))
			continue
		var/datum/component/ctf_player/ctf_player = ctf.get_player_component(arena_ctf_team(player.team), player.ckey)
		if(ctf_player && !ctf_player.can_respawn)
			continue
		spawn_player(player)

/datum/arena_match/proc/count_alive(team)
	. = 0
	for(var/mob/body as anything in owners)
		var/datum/arena_player/player = owners[body]
		if(player.team == team && player.is_alive())
			.++

/datum/arena_match/proc/check_end()
	if(template.mode == ARENA_MODE_TEAMFIGHT)
		var/red_alive = count_alive(ARENA_TEAM_RED)
		var/blue_alive = count_alive(ARENA_TEAM_BLUE)
		var/both_teams_present = length(SSarena.get_team_players(ARENA_TEAM_RED)) && length(SSarena.get_team_players(ARENA_TEAM_BLUE))
		if((!ignore_empty_team_elimination || both_teams_present) && (!red_alive || !blue_alive))
			// One team is wiped out, the team that is still standing wins. Nobody is standing - the kills decide
			if(red_alive)
				finish(ARENA_TEAM_RED)
			else if(blue_alive)
				finish(ARENA_TEAM_BLUE)
			else
				finish(winner_by_score())
			return
	if(world.time >= stage_end)
		finish(winner_by_score())

/// The team with more kills, CTF counts the captures first. Null is a draw
/datum/arena_match/proc/winner_by_score()
	if(ctf)
		var/red_points = ctf.get_points(ARENA_CTF_RED)
		var/blue_points = ctf.get_points(ARENA_CTF_BLUE)
		if(red_points != blue_points)
			return (red_points > blue_points) ? ARENA_TEAM_RED : ARENA_TEAM_BLUE
	if(team_kills[ARENA_TEAM_RED] == team_kills[ARENA_TEAM_BLUE])
		return null
	return (team_kills[ARENA_TEAM_RED] > team_kills[ARENA_TEAM_BLUE]) ? ARENA_TEAM_RED : ARENA_TEAM_BLUE

/datum/arena_match/proc/on_ctf_victory(datum/source, winning_team)
	SIGNAL_HANDLER
	finish(winning_team == ARENA_CTF_RED ? ARENA_TEAM_RED : ARENA_TEAM_BLUE)

/datum/arena_match/proc/finish(winning_team)
	if(stage != ARENA_STAGE_ACTIVE)
		return
	stage = ARENA_STAGE_ENDING
	stage_end = world.time + ARENA_ENDING_TIME
	winner = winning_team
	SSarena.round_won(winning_team)
	var/result = winning_team ? "the [winning_team] team wins the round" : "the round is a draw"
	announce("[result] (kills: red [team_kills[ARENA_TEAM_RED]] : [team_kills[ARENA_TEAM_BLUE]] blue). Round [number]/[ARENA_SERIES_ROUNDS] is over.")

/// Removes the bodies and the map. Takes time because freeing a reservation yields
/datum/arena_match/proc/cleanup()
	if(ctf)
		UnregisterSignal(ctf, COMSIG_CTF_VICTORY)
		ctf.stop_ctf()
		ctf = null
	for(var/mob/living/carbon/human/body as anything in owners.Copy())
		if(!QDELETED(body))
			qdel(body)
	SSarena.send_players_to_hub()
	if(reservation)
		// Other ghosts are standing in the arena too, take them out before it is gone
		var/turf/safe_turf = SSarena.get_hub_turf()
		for(var/mob/dead/observer/ghost as anything in GLOB.current_observers_list)
			if(safe_turf && in_reservation(ghost))
				ghost.forceMove(safe_turf)
		template.reservations -= reservation
		qdel(reservation)
		reservation = null
	SSarena.clear_spawns()
	stage = ARENA_STAGE_DONE

/datum/arena_match/proc/in_reservation(atom/movable/thing)
	var/turf/thing_turf = get_turf(thing)
	if(!thing_turf || !reservation)
		return FALSE
	for(var/index in 1 to length(reservation.bottom_left_turfs))
		var/turf/bottom_left = reservation.bottom_left_turfs[index]
		var/turf/top_right = reservation.top_right_turfs[index]
		if(thing_turf.z == bottom_left.z && ISINRANGE(thing_turf.x, bottom_left.x, top_right.x) && ISINRANGE(thing_turf.y, bottom_left.y, top_right.y))
			return TRUE
	return FALSE

// Arena-only context flag: Knockdown() is synchronous, so the TeamFight kill handler can
// distinguish a landing from a combat knockdown without changing normal stun rules.
/mob/living
	var/arena_fall_impact = FALSE
	/// True only while a TeamFight player is resolving an ordinary slip-induced knockdown.
	var/arena_slipping = FALSE

/mob/living/onZImpact(turf/impacted_turf, levels, impact_flags = NONE)
	var/datum/arena_match/current_match = SSarena.match
	if(!current_match || current_match.template.mode != ARENA_MODE_TEAMFIGHT || !current_match.owners[src])
		return ..()
	var/was_arena_fall_impact = arena_fall_impact
	arena_fall_impact = TRUE
	. = ..()
	arena_fall_impact = was_arena_fall_impact
	return .

/mob/living/carbon/slip(knockdown_amount, obj/slipped_on, lube_flags, paralyze, daze, force_drop = FALSE)
	var/datum/arena_player/arena_player
	if(SSarena && SSarena.mode_active && SSarena.match?.template.mode == ARENA_MODE_TEAMFIGHT)
		arena_player = SSarena.get_player(ckey)
	if(!arena_player || arena_player.body != src)
		return ..()
	var/was_arena_slipping = arena_slipping
	arena_slipping = TRUE
	. = ..()
	arena_slipping = was_arena_slipping
	return .

// MARK: Kills
/// A knockdown is an elimination in Team Fight; CTF owns its own knockdown/respawn rules.
/datum/arena_match/proc/on_body_knockdown(mob/living/source, amount)
	SIGNAL_HANDLER
	if(source.arena_fall_impact || source.arena_slipping)
		return
	if(stage != ARENA_STAGE_ACTIVE || template.mode == ARENA_MODE_CTF || amount <= 0 || source.stat == DEAD)
		return
	source.death()

/datum/arena_match/proc/on_body_damaged(mob/living/source, damage_dealt, damagetype, def_zone, blocked, wound_bonus, exposed_wound_bonus, sharpness, attack_direction, atom/attacking_item)
	SIGNAL_HANDLER
	if(stage != ARENA_STAGE_ACTIVE || damage_dealt <= 0)
		return
	var/mob/attacker
	var/weapon
	if(istype(attacking_item, /obj/projectile))
		var/obj/projectile/bullet = attacking_item
		attacker = ismob(bullet.firer) ? bullet.firer : null
		var/atom/shooting_gun = bullet.fired_from
		weapon = replacetext(istype(shooting_gun) ? shooting_gun.name : bullet.name, " (Wielded)", "")
	else if(attacking_item)
		attacker = ismob(attacking_item.loc) ? attacking_item.loc : null
		weapon = replacetext(attacking_item.name, " (Wielded)", "")
	// Only credit a direct, identifiable attacker. Environmental damage after an old hit
	// must not turn into a delayed kill through source.lastattackerckey.
	var/attacker_ckey = attacker?.ckey
	if(!attacker_ckey || attacker_ckey == source.ckey)
		last_hits -= source
	else
		last_hits[source] = list(attacker_ckey, weapon || "bare hands", world.time)

	// Arena has no downed/crit phase: crossing the critical health threshold is an elimination.
	if(source.stat != DEAD && source.health < source.crit_threshold)
		source.death()

/datum/arena_match/proc/on_body_death(mob/living/source, gibbed)
	SIGNAL_HANDLER
	var/datum/arena_player/victim = owners[source]
	if(!victim)
		return
	// Keep the full loadout on the corpse; it disappears with the body's dust animation.
	UnregisterSignal(source, list(COMSIG_LIVING_DEATH, COMSIG_LIVING_STATUS_KNOCKDOWN))
	if(stage != ARENA_STAGE_ACTIVE)
		return
	victim.deaths++
	var/datum/arena_player/killer
	var/weapon
	var/list/hit = last_hits[source]
	if(hit && world.time - hit[3] <= ARENA_KILL_CREDIT_TIME)
		killer = SSarena.get_player(hit[1])
		weapon = hit[2]
	if(killer && killer != victim && killer.team != victim.team)
		killer.kills++
		killer.round_kills++
		team_kills[killer.team]++
	SSarena.add_killfeed(killer, victim, weapon)
	// Dead bodies are dusted, the player is a ghost already
	addtimer(CALLBACK(src, PROC_REF(dust_body), WEAKREF(source)), 2 SECONDS)

/datum/arena_match/proc/dust_body(datum/weakref/body_ref)
	var/mob/living/carbon/human/body = body_ref.resolve()
	if(!QDELETED(body) && body.stat == DEAD)
		body.dust()

/datum/arena_match/proc/on_body_deleted(mob/living/source)
	SIGNAL_HANDLER
	var/datum/arena_player/player = owners[source]
	if(player?.body == source)
		player.body = null
	owners -= source
	last_hits -= source
	UnregisterSignal(source, list(COMSIG_MOB_AFTER_APPLY_DAMAGE, COMSIG_LIVING_DEATH, COMSIG_LIVING_STATUS_KNOCKDOWN, COMSIG_QDELETING))
