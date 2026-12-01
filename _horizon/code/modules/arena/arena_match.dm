/// One match on one map. Created by SSarena, loads the map into a reservation, plays it and frees everything at the end.
/datum/arena_match
	var/datum/lazy_template/arena/template
	var/datum/turf_reservation/reservation
	var/stage = ARENA_STAGE_LOADING
	/// world.time at which the current stage ends
	var/stage_end = 0
	/// ckeys that were taken into this match
	var/list/roster
	/// team -> list of ckeys
	var/list/team_ckeys = list()
	/// team -> list of bodies that are still alive (team fight only)
	var/list/team_alive = list()
	/// every body we created, so they can be removed at the end
	var/list/mob/living/carbon/human/bodies = list()
	/// bodies that already got their class
	var/list/equipped = list()
	/// The ghost CTF game, only for CTF maps
	var/datum/ctf_controller/ctf
	var/winner

/datum/arena_match/New(datum/lazy_template/arena/template, list/roster)
	src.template = template
	src.roster = roster

/datum/arena_match/Destroy()
	template = null
	reservation = null
	ctf = null
	bodies = null
	equipped = null
	return ..()

/// Sleeps (map loading), call it with INVOKE_ASYNC.
/datum/arena_match/proc/start()
	SSarena.clear_spawns()
	reservation = template.lazy_load()
	if(!reservation)
		abort("The map could not be loaded.")
		return
	assign_teams()
	announce(span_boldannounce("Arena: [template.name]. [template.description]"))
	if(template.mode == ARENA_MODE_CTF)
		start_ctf()
	else
		start_teamfight()

/datum/arena_match/proc/abort(reason)
	announce(span_warning("Arena: match cancelled. [reason]"))
	stage = ARENA_STAGE_ENDING
	stage_end = world.time
	winner = null

/datum/arena_match/proc/announce(message)
	to_chat(GLOB.player_list, message)

/// Round robin over the shuffled roster. CTF uses the teams the map has, a team fight uses red and blue.
/datum/arena_match/proc/assign_teams()
	var/list/teams = list(ARENA_TEAM_RED, ARENA_TEAM_BLUE)
	if(template.mode == ARENA_MODE_CTF)
		ctf = GLOB.ctf_games[CTF_GHOST_CTF_GAME_ID]
		teams = ctf ? assoc_to_keys(ctf.teams) : list()
	if(length(teams) < 2)
		return
	var/list/shuffled = shuffle(roster.Copy())
	for(var/team in teams)
		team_ckeys[team] = list()
	var/index = 0
	for(var/ckey in shuffled)
		team_ckeys[teams[(index % length(teams)) + 1]] += ckey
		index++

/datum/arena_match/proc/get_client(ckey)
	var/client/player_client = GLOB.directory[ckey]
	if(player_client && isobserver(player_client.mob))
		return player_client
	return null

// MARK: Team fight
/datum/arena_match/proc/start_teamfight()
	if(length(team_ckeys) < 2)
		abort("The map has no teams.")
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
			var/mob/living/carbon/human/body = spawn_body(player_client, get_turf(pick(spawns)), team)
			team_alive[team] += body
			RegisterSignal(body, COMSIG_LIVING_DEATH, PROC_REF(on_fighter_death))
			RegisterSignal(body, COMSIG_QDELETING, PROC_REF(on_fighter_death))
			ADD_TRAIT(body, TRAIT_IMMOBILIZED, ARENA_TRAIT)
			INVOKE_ASYNC(src, PROC_REF(pick_class), body, team)
	stage = ARENA_STAGE_FREEZE
	stage_end = world.time + ARENA_FREEZE_TIME
	announce(span_notice("Arena: pick a class, the fight starts in [DisplayTimeText(ARENA_FREEZE_TIME)]."))

/datum/arena_match/proc/spawn_body(client/player_client, turf/where, team)
	var/mob/living/carbon/human/body = new(where)
	player_client.prefs.safe_transfer_prefs_to(body, is_antag = TRUE)
	if(body.dna.species.outfit_important_for_life)
		body.set_species(/datum/species/human)
	var/datum/mind/old_mind = player_client.mob.mind
	body.PossessByPlayer(player_client.ckey)
	if(old_mind)
		body.AddComponent(/datum/component/temporary_body, old_mind = old_mind, return_on_death = TRUE)
	body.add_faction(team)
	bodies += body
	return body

/// Radial menu with the hd_gun presets of CTF, the first one is the default when nothing was picked.
/datum/arena_match/proc/pick_class(mob/living/carbon/human/body, team)
	var/static/list/class_keys = list("AK-545" = "ak", "Combat Shotgun" = "combat", "SVD" = "svd", "PPSh" = "ppsh")
	var/list/options = list()
	var/list/outfits = list()
	for(var/class_name in class_keys)
		var/datum/outfit/ctf/class = text2path("/datum/outfit/ctf/[team]/hd/[class_keys[class_name]]")
		outfits[class_name] = class
		var/datum/radial_menu_choice/option = new
		option.image = image(icon = initial(class.icon), icon_state = initial(class.icon_state))
		option.info = span_boldnotice("[initial(class.class_description)]")
		options[class_name] = option
	var/choice = show_radial_menu(body, body, options, radius = 38, require_near = FALSE)
	if(QDELETED(body) || stage != ARENA_STAGE_FREEZE || (body in equipped))
		return
	equip_class(body, outfits[choice] || outfits[outfits[1]])

/datum/arena_match/proc/equip_class(mob/living/carbon/human/body, outfit_type)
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
		abort("The map has no CTF teams.")
		return
	var/datum/lazy_template/arena/ctf/ctf_template = template
	ctf.setup_rules(ctf_template.points_to_win)
	RegisterSignal(ctf, COMSIG_CTF_VICTORY, PROC_REF(on_ctf_victory))
	ctf.start_ctf()
	for(var/team in team_ckeys)
		var/datum/ctf_team/ctf_team = ctf.teams[team]
		for(var/ckey in team_ckeys[team])
			var/client/player_client = get_client(ckey)
			if(!player_client)
				continue
			ctf.add_player(team, ckey)
			INVOKE_ASYNC(ctf_team.spawner, TYPE_PROC_REF(/obj/machinery/ctf/spawner, spawn_team_member), player_client)
	stage = ARENA_STAGE_ACTIVE
	stage_end = world.time + ARENA_CTF_TIME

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
				INVOKE_ASYNC(src, PROC_REF(cleanup))
				stage = ARENA_STAGE_DONE

/datum/arena_match/proc/begin_fighting()
	for(var/mob/living/carbon/human/body as anything in bodies)
		if(QDELETED(body))
			continue
		if(!(body in equipped))
			equip_class(body, text2path("/datum/outfit/ctf/[get_team(body)]/hd/ak"))
		REMOVE_TRAIT(body, TRAIT_IMMOBILIZED, ARENA_TRAIT)
	stage = ARENA_STAGE_ACTIVE
	stage_end = world.time + ARENA_TEAMFIGHT_TIME
	announce(span_userdanger("Arena: fight!"))

/datum/arena_match/proc/get_team(mob/living/carbon/human/body)
	for(var/team in team_alive)
		if(body in team_alive[team])
			return team
	return ARENA_TEAM_RED

/datum/arena_match/proc/check_end()
	if(template.mode == ARENA_MODE_CTF)
		if(world.time >= stage_end)
			finish(null)
		return
	var/list/teams_left = list()
	for(var/team in team_alive)
		if(length(team_alive[team]))
			teams_left += team
	if(length(teams_left) <= 1)
		finish(length(teams_left) ? teams_left[1] : null)
		return
	if(world.time >= stage_end)
		// time is out: more survivors win, equal is a draw
		var/best_team
		var/best_count = 0
		var/tie = FALSE
		for(var/team in teams_left)
			var/count = length(team_alive[team])
			if(count > best_count)
				best_team = team
				best_count = count
				tie = FALSE
			else if(count == best_count)
				tie = TRUE
		finish(tie ? null : best_team)

/datum/arena_match/proc/finish(winning_team)
	if(stage == ARENA_STAGE_ENDING || stage == ARENA_STAGE_DONE)
		return
	stage = ARENA_STAGE_ENDING
	stage_end = world.time + 8 SECONDS
	winner = winning_team
	if(winning_team)
		announce(span_boldannounce("Arena: the [winning_team] team wins!"))
		SSarena.add_win(winning_team)
	else
		announce(span_boldannounce("Arena: a draw."))

/// Sleeps (reservation wipe), call it with INVOKE_ASYNC.
/datum/arena_match/proc/cleanup()
	if(ctf)
		UnregisterSignal(ctf, COMSIG_CTF_VICTORY)
		ctf.stop_ctf()
	for(var/mob/living/carbon/human/body as anything in bodies)
		if(!QDELETED(body))
			qdel(body) // temporary_body puts the player back into the ghost
	if(reservation)
		// ghosts watching the map must not be swept away with it
		var/turf/safe_turf = get_safe_turf()
		for(var/mob/dead/observer/ghost in GLOB.player_list)
			if(in_reservation(ghost))
				ghost.forceMove(safe_turf)
		template.reservations -= reservation
		qdel(reservation)
		reservation = null
	SSarena.clear_spawns()

/datum/arena_match/proc/get_safe_turf()
	return get_turf(pick(GLOB.newplayer_start)) || locate(world.maxx / 2, world.maxy / 2, SSmapping.station_start)

/datum/arena_match/proc/in_reservation(atom/movable/thing)
	var/turf/thing_turf = get_turf(thing)
	if(!thing_turf)
		return FALSE
	for(var/index in 1 to length(reservation.bottom_left_turfs))
		var/turf/bottom_left = reservation.bottom_left_turfs[index]
		var/turf/top_right = reservation.top_right_turfs[index]
		if(thing_turf.z == bottom_left.z && ISINRANGE(thing_turf.x, bottom_left.x, top_right.x) && ISINRANGE(thing_turf.y, bottom_left.y, top_right.y))
			return TRUE
	return FALSE
