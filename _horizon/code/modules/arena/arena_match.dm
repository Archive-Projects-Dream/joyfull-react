/// One arena match. Owns one lazy-map reservation and all temporary player state.
/datum/arena_match
	var/datum/lazy_template/arena/template
	var/datum/turf_reservation/reservation
	var/stage = ARENA_STAGE_LOADING
	/// world.time at which the current stage ends
	var/stage_end = 0
	/// ckey -> preferred queue side (A, B, or auto)
	var/list/roster
	/// team -> list of ckeys assigned to this match
	var/list/team_ckeys = list()
	/// team -> bodies that are still alive (team fight only)
	var/list/team_alive = list()
	/// Every temporary body created by this match
	var/list/mob/living/carbon/human/bodies = list()
	/// Body -> arena team, retained after death for result and cleanup handling.
	var/list/body_teams = list()
	/// Bodies that already received a class preset
	var/list/equipped = list()
	/// Private CTF controller for arena maps
	var/datum/ctf_controller/ctf
	var/winner
	var/cleanup_done = FALSE
	var/cancel_requested = FALSE

/datum/arena_match/New(datum/lazy_template/arena/new_template, list/new_roster)
	template = new_template
	roster = list()
	if(new_roster)
		roster = new_roster.Copy()

/datum/arena_match/Destroy()
	template = null
	reservation = null
	ctf = null
	bodies = null
	body_teams = null
	equipped = null
	team_ckeys = null
	team_alive = null
	roster = null
	return ..()

/// Sleeps while loading; always call through INVOKE_ASYNC.
/datum/arena_match/proc/start()
	if(QDELETED(src) || !template)
		return
	SSarena.clear_spawns()
	reservation = template.lazy_load()
	if(cancel_requested || QDELETED(src) || !SSarena.can_fire)
		if(!QDELETED(src))
			stage = ARENA_STAGE_CLEANUP
			cleanup()
			if(SSarena.match == src)
				QDEL_NULL(SSarena.match)
		return
	if(!reservation)
		abort("The map could not be loaded.")
		return
	if(!assign_teams())
		abort("The loaded map does not provide the configured teams.")
		return
	var/list/teams = template.team_order
	announce(span_boldannounce("Arena: [template.name]. [template.description] Team A: [teams[1]], Team B: [teams[2]]."))
	if(template.mode == ARENA_MODE_CTF)
		start_ctf()
	else
		start_teamfight()

/datum/arena_match/proc/abort(reason)
	if(stage == ARENA_STAGE_ENDING || stage == ARENA_STAGE_CLEANUP || stage == ARENA_STAGE_DONE)
		return
	announce(span_warning("Arena: match cancelled. [reason]"))
	stage = ARENA_STAGE_ENDING
	stage_end = world.time
	winner = null

/datum/arena_match/proc/announce(message)
	to_chat(GLOB.player_list, message)

/// Map queue-side preferences (A/B) onto the actual team identifiers used by the loaded map.
/datum/arena_match/proc/assign_teams()
	var/list/teams = template.team_order?.Copy()
	if(template.mode == ARENA_MODE_CTF)
		ctf = GLOB.ctf_games[CTF_ARENA_GAME_ID]
		if(!ctf)
			return FALSE
		for(var/team in teams)
			if(!(team in ctf.teams))
				return FALSE
	if(length(teams) < 2)
		return FALSE

	for(var/team in teams)
		team_ckeys[team] = list()

	var/list/auto_queue = list()
	for(var/ckey in roster)
		var/preference = roster[ckey]
		if(preference == ARENA_QUEUE_TEAM_A)
			team_ckeys[teams[1]] += ckey
		else if(preference == ARENA_QUEUE_TEAM_B)
			team_ckeys[teams[2]] += ckey
		else
			auto_queue += ckey

	for(var/ckey in shuffle(auto_queue))
		var/min_count = INFINITY
		var/list/least_populated = list()
		for(var/team in teams)
			var/team_size = length(team_ckeys[team])
			if(team_size < min_count)
				min_count = team_size
				least_populated = list(team)
			else if(team_size == min_count)
				least_populated += team
		team_ckeys[pick(least_populated)] += ckey

	return TRUE

/datum/arena_match/proc/get_client(ckey)
	var/client/player_client = GLOB.directory[ckey]
	if(player_client && isobserver(player_client.mob))
		return player_client
	return null

// MARK: Team fight
/datum/arena_match/proc/start_teamfight()
	if(length(team_ckeys) < 2)
		abort("The map has fewer than two teams.")
		return

	for(var/team in team_ckeys)
		var/list/spawns = SSarena.spawn_points[team]?.Copy()
		if(!length(spawns))
			abort("The map has no spawn points for the [team] team.")
			return

		team_alive[team] = list()
		for(var/ckey in team_ckeys[team])
			var/client/player_client = get_client(ckey)
			if(!player_client)
				continue
			var/obj/effect/landmark/arena_spawn/spawn_point = pick(spawns)
			var/turf/spawn_origin = get_turf(spawn_point)
			if(!spawn_origin)
				continue
			var/list/open_spawn_turfs = get_adjacent_open_turfs(spawn_origin)
			var/turf/spawn_turf = length(open_spawn_turfs) ? pick(open_spawn_turfs) : spawn_origin
			var/mob/living/carbon/human/body = spawn_body(player_client, spawn_turf, team)
			if(!body)
				continue
			team_alive[team] += body
			to_chat(body, span_notice("You are fighting for the [team] team. Choose your class before the match starts."))
			RegisterSignal(body, COMSIG_LIVING_DEATH, PROC_REF(on_fighter_death))
			RegisterSignal(body, COMSIG_QDELETING, PROC_REF(on_fighter_death))
			ADD_TRAIT(body, TRAIT_IMMOBILIZED, ARENA_TRAIT)
			INVOKE_ASYNC(src, PROC_REF(pick_class), body, team)

	stage = ARENA_STAGE_FREEZE
	stage_end = world.time + ARENA_FREEZE_TIME
	announce(span_notice("Arena: pick a class. The fight starts in [DisplayTimeText(ARENA_FREEZE_TIME)]."))

/datum/arena_match/proc/spawn_body(client/player_client, turf/where, team)
	if(!player_client || !where || !isobserver(player_client.mob))
		return null

	var/mob/living/carbon/human/body = new(where)
	player_client.prefs.safe_transfer_prefs_to(body, is_antag = TRUE)
	if(body.dna.species.outfit_important_for_life)
		body.set_species(/datum/species/human)

	// Attach before assigning the client, matching the CTF temporary-body lifecycle.
	var/datum/mind/old_mind = player_client.mob.mind
	if(old_mind)
		body.AddComponent(/datum/component/temporary_body, old_mind = old_mind, return_on_death = TRUE)
	body.ckey = player_client.ckey
	body.add_faction(team)
	ADD_TRAIT(body, TRAIT_ARENA_PLAYER, ARENA_TRAIT)
	bodies += body
	body_teams[body] = team
	return body

/// Pick one of the HD CTF presets. Cancelling the radial menu falls back to AK-545.
/datum/arena_match/proc/pick_class(mob/living/carbon/human/body, team)
	var/static/list/class_keys = list("AK-545" = "ak", "Combat Shotgun" = "combat", "SVD" = "svd", "PPSh" = "ppsh")
	if(QDELETED(body) || body.stat == DEAD || stage != ARENA_STAGE_FREEZE)
		return

	var/list/options = list()
	var/list/outfits = list()
	for(var/class_name in class_keys)
		var/datum/outfit/ctf/class_type = text2path("/datum/outfit/ctf/[team]/hd/[class_keys[class_name]]")
		if(!class_type)
			continue
		outfits[class_name] = class_type
		var/datum/radial_menu_choice/option = new
		option.image = image(icon = initial(class_type.icon), icon_state = initial(class_type.icon_state))
		option.info = span_boldnotice("[initial(class_type.class_description)]")
		options[class_name] = option

	var/choice = show_radial_menu(body, body, options, radius = 38, require_near = FALSE)
	if(QDELETED(body) || stage != ARENA_STAGE_FREEZE || (body in equipped))
		return

	var/datum/outfit/chosen_outfit = outfits[choice] || outfits["AK-545"]
	if(chosen_outfit)
		equip_class(body, chosen_outfit)

/datum/arena_match/proc/equip_class(mob/living/carbon/human/body, outfit_type)
	if(QDELETED(body) || body.stat == DEAD || !outfit_type || (body in equipped))
		return
	equipped += body
	body.equipOutfit(outfit_type)

/datum/arena_match/proc/on_fighter_death(mob/living/carbon/human/source)
	SIGNAL_HANDLER
	for(var/team in team_alive)
		team_alive[team] -= source
	UnregisterSignal(source, list(COMSIG_LIVING_DEATH, COMSIG_QDELETING))

// MARK: CTF
/datum/arena_match/proc/start_ctf()
	if(!ctf || length(ctf.teams) < 2)
		abort("The arena CTF map has no valid teams.")
		return

	var/datum/lazy_template/arena/ctf/ctf_template = template
	ctf.setup_rules(ctf_template.points_to_win)
	RegisterSignal(ctf, COMSIG_CTF_VICTORY, PROC_REF(on_ctf_victory))
	ctf.start_ctf()

	for(var/team in team_ckeys)
		var/datum/ctf_team/ctf_team = ctf.teams[team]
		if(!ctf_team?.spawner)
			abort("The [team] CTF team has no spawn controller.")
			return
		for(var/ckey in team_ckeys[team])
			var/client/player_client = get_client(ckey)
			if(!player_client)
				continue
			// The CTF spawner validates team membership before it creates the player component.
			ctf.add_player(team, ckey)
			INVOKE_ASYNC(ctf_team.spawner, TYPE_PROC_REF(/obj/machinery/ctf/spawner, spawn_team_member), player_client, null, TRUE)

	stage = ARENA_STAGE_ACTIVE
	stage_end = world.time + ARENA_CTF_TIME
	announce(span_notice("Arena CTF is live. First team to [ctf_template.points_to_win] captures wins."))

/datum/arena_match/proc/on_ctf_victory(datum/source, winning_team)
	SIGNAL_HANDLER
	finish(winning_team)

// MARK: Flow
/datum/arena_match/proc/run_stage()
	switch(stage)
		if(ARENA_STAGE_FREEZE)
			if(world.time >= stage_end)
				begin_fighting()
		if(ARENA_STAGE_ACTIVE)
			check_end()
		if(ARENA_STAGE_ENDING)
			if(world.time >= stage_end)
				stage = ARENA_STAGE_CLEANUP
				INVOKE_ASYNC(src, PROC_REF(cleanup))

/datum/arena_match/proc/begin_fighting()
	for(var/mob/living/carbon/human/body as anything in bodies)
		if(QDELETED(body) || body.stat == DEAD)
			continue
		if(!(body in equipped))
			var/team = get_team(body)
			var/datum/outfit/default_outfit = text2path("/datum/outfit/ctf/[team]/hd/ak")
			if(default_outfit)
				equip_class(body, default_outfit)
		REMOVE_TRAIT(body, TRAIT_IMMOBILIZED, ARENA_TRAIT)
	stage = ARENA_STAGE_ACTIVE
	stage_end = world.time + ARENA_TEAMFIGHT_TIME
	announce(span_userdanger("Arena: fight!"))

/datum/arena_match/proc/get_team(mob/living/carbon/human/body)
	return body_teams[body] || ARENA_TEAM_RED

/datum/arena_match/proc/check_end()
	if(template.mode == ARENA_MODE_CTF)
		// A disconnected team forfeits; ghosts waiting for their respawn cooldown still count.
		var/list/connected_teams = list()
		for(var/team in ctf.teams)
			var/datum/ctf_team/ctf_team = ctf.teams[team]
			for(var/ckey in ctf_team.team_members)
				if(GLOB.directory[ckey])
					connected_teams += team
					break
		if(length(connected_teams) <= 1)
			finish(length(connected_teams) ? connected_teams[1] : null)
			return

		if(world.time >= stage_end)
			var/best_team
			var/best_score = -1
			var/tied = FALSE
			for(var/team in ctf.teams)
				var/score = ctf.get_points(team)
				if(score > best_score)
					best_score = score
					best_team = team
					tied = FALSE
				else if(score == best_score)
					tied = TRUE
			finish(tied ? null : best_team)
		return

	// An abandoned body must not keep a team alive after its player disconnects.
	for(var/team in team_alive)
		for(var/mob/living/carbon/human/body as anything in team_alive[team].Copy())
			if(QDELETED(body) || !body.client)
				team_alive[team] -= body

	var/list/teams_left = list()
	for(var/team in team_alive)
		if(length(team_alive[team]))
			teams_left += team
	if(length(teams_left) <= 1)
		finish(length(teams_left) ? teams_left[1] : null)
		return
	if(world.time >= stage_end)
		var/best_team
		var/best_count = -1
		var/tied = FALSE
		for(var/team in teams_left)
			var/count = length(team_alive[team])
			if(count > best_count)
				best_team = team
				best_count = count
				tied = FALSE
			else if(count == best_count)
				tied = TRUE
		finish(tied ? null : best_team)

/datum/arena_match/proc/finish(winning_team)
	if(stage == ARENA_STAGE_ENDING || stage == ARENA_STAGE_CLEANUP || stage == ARENA_STAGE_DONE)
		return
	SSarena.matches_played++
	stage = ARENA_STAGE_ENDING
	stage_end = world.time + 8 SECONDS
	winner = winning_team
	if(winning_team)
		announce(span_boldannounce("Arena: the [winning_team] team wins!"))
		SSarena.add_win(winning_team)
	else
		announce(span_boldannounce("Arena: a draw."))

/datum/arena_match/proc/cleanup()
	if(cleanup_done)
		return
	cleanup_done = TRUE

	if(ctf)
		UnregisterSignal(ctf, COMSIG_CTF_VICTORY)
		ctf.stop_ctf()

	for(var/mob/living/carbon/human/body as anything in bodies)
		if(!QDELETED(body))
			qdel(body)

	if(reservation)
		// Ghosts observing from inside the map must be moved before its turf block is released.
		var/turf/safe_turf = get_safe_turf()
		if(safe_turf)
			for(var/mob/dead/observer/ghost in GLOB.player_list)
				if(in_reservation(ghost))
					ghost.forceMove(safe_turf)
		template.reservations -= reservation
		qdel(reservation)
		reservation = null

	SSarena.clear_spawns()
	stage = ARENA_STAGE_DONE
	if(!SSarena.can_fire && SSarena.match == src)
		QDEL_NULL(SSarena.match)

/datum/arena_match/proc/get_safe_turf()
	var/turf/safe_turf = get_turf(pick(GLOB.newplayer_start))
	if(safe_turf)
		return safe_turf
	if(SSmapping.station_start)
		safe_turf = locate(round(world.maxx / 2), round(world.maxy / 2), SSmapping.station_start)
	if(!safe_turf)
		safe_turf = locate(1, 1, 1)
	return safe_turf

/datum/arena_match/proc/in_reservation(atom/movable/thing)
	if(!reservation || QDELETED(thing))
		return FALSE
	var/turf/thing_turf = get_turf(thing)
	if(!thing_turf)
		return FALSE
	for(var/index in 1 to length(reservation.bottom_left_turfs))
		var/turf/bottom_left = reservation.bottom_left_turfs[index]
		var/turf/top_right = reservation.top_right_turfs[index]
		if(thing_turf.z == bottom_left.z && ISINRANGE(thing_turf.x, bottom_left.x, top_right.x) && ISINRANGE(thing_turf.y, bottom_left.y, top_right.y))
			return TRUE
	return FALSE
