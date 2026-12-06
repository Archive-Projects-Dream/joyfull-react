/// Runs the arena in every round of this server, the same as the admin verb but before the lobby opens
/datum/config_entry/flag/arena_mode

/// Runs the arena mode: a series of rounds, the players and their teams, the kill feed.
SUBSYSTEM_DEF(arena)
	name = "Arena"
	wait = 1 SECONDS
	runlevels = RUNLEVEL_GAME
	can_fire = FALSE

	/// The mode was chosen for the round, set before roundstart so the lobby has no Ready
	var/mode_selected = FALSE
	/// The mode is running
	var/mode_active = FALSE
	var/list/teams = list(ARENA_TEAM_RED, ARENA_TEAM_BLUE)
	/// class key -> name
	var/list/class_names = list(
		"ak" = "AK-545",
		"combat" = "Bulldog",
		"svd" = "SVD",
		"ppsh" = "PPSh",
		"g36" = "G36",
		"solitario" = "Solitario",
		"revolver" = "Revolver",
	)
	/// The round that is played now
	var/datum/arena_match/match
	/// ckey -> /datum/arena_player, everybody who chose a team, kept for the whole series
	var/list/players = list()
	/// team -> list of spawn landmarks of the loaded map
	var/list/spawn_points = list()
	/// team -> rounds won
	var/list/wins = list()
	var/draws = 0
	/// Number of the current (or the last started) round
	var/round_number = 0
	var/series_over = FALSE
	/// The map of the series while rotation is disabled.
	var/datum/lazy_template/arena/series_map
	/// Admin override for the next round only.
	var/datum/lazy_template/arena/forced_map
	/// Last map actually started. Used to avoid immediate repeats during rotation.
	var/datum/lazy_template/arena/last_map
	/// Defaults to the old behaviour: one map is used for the whole series.
	var/map_rotation_enabled = FALSE
	/// Category used when choosing a random map. Explicitly queued maps override this filter.
	var/map_category = ARENA_MAP_CATEGORY_ALL
	/// Templates that failed to load, they are not picked again
	var/list/broken_maps = list()
	/// world.time after which the next round may start
	var/next_round_at = 0
	var/last_waiting_notice = 0
	/// list(text, expires)
	var/list/killfeed = list()
	var/killfeed_dirty = FALSE
	var/next_screen_sync = 0
	var/atom/movable/screen/arena_killfeed/killfeed_screen
	/// ckey -> personal score and K/D HUD object.
	var/list/player_stats_screens = list()
	/// "height" -> list of the free z stacks of this height, every stack is a list of z values (the lowest first)
	var/list/free_stacks = list()
	/// "height" -> how many stacks of this height are being cleared
	var/list/clearing_stacks = list()
	var/atom/movable/screen/arena_round_timer/round_timer_screen
	var/next_timer_sync = 0
	/// ckey -> world.time when the dead CTF player respawns
	var/list/ctf_respawn_end_times = list()
	/// ckey -> the countdown on their screen
	var/list/atom/movable/screen/arena_respawn_timer/ctf_respawn_screens = list()

/// Launch flags: the config flag ARENA_MODE or the parameter of the server start (DreamDaemon -params "arena=1") choose the arena before the lobby opens
/datum/controller/subsystem/arena/proc/launched_by_flags()
#ifdef ARENA_MODE_AUTOSTART
	return TRUE
#else
	return CONFIG_GET(flag/arena_mode) || text2num(world.params[ARENA_LAUNCH_PARAMETER])
#endif

/datum/controller/subsystem/arena/Initialize()
	if(launched_by_flags())
		select_mode()
		log_game("The arena mode was chosen by the launch flags.")
	return SS_INIT_SUCCESS

/// Makes the arena the only ruleset of the round, the lobby has no Ready from now on. Works only before roundstart.
/datum/controller/subsystem/arena/proc/select_mode()
	for(var/datum/dynamic_ruleset/queued as anything in SSdynamic.queued_rulesets)
		SSdynamic.unqueue_ruleset(queued)
		qdel(queued)
	SSdynamic.rulesets_to_spawn[ROUNDSTART] = 1
	SSdynamic.rulesets_to_spawn[LIGHT_MIDROUND] = 0
	SSdynamic.rulesets_to_spawn[HEAVY_MIDROUND] = 0
	SSdynamic.rulesets_to_spawn[LATEJOIN] = 0
	SSdynamic.queue_ruleset(/datum/dynamic_ruleset/roundstart/arena)
	mode_selected = TRUE

/// True while Arena is selected for roundstart or is currently running.
/datum/controller/subsystem/arena/proc/is_round_queued()
	if(mode_selected || mode_active)
		return TRUE
	for(var/datum/dynamic_ruleset/queued_rule as anything in SSdynamic.queued_rulesets)
		if(istype(queued_rule, /datum/dynamic_ruleset/roundstart/arena))
			return TRUE
	return FALSE

/datum/controller/subsystem/arena/proc/enable()
	mode_selected = TRUE
	mode_active = TRUE
	can_fire = TRUE
	next_round_at = world.time + 5 SECONDS
	wins = list(ARENA_TEAM_RED = 0, ARENA_TEAM_BLUE = 0)
	killfeed_screen = new
	round_timer_screen = new
	SSevents.can_fire = FALSE
	// Replace the normal lobby theme with the Arena playlist rather than playing both at once.
	for(var/client/player_client as anything in GLOB.clients)
		player_client.mob?.stop_sound_channel(CHANNEL_LOBBYMUSIC)
	for(var/mob/dead/observer/ghost as anything in GLOB.current_observers_list)
		ghost.hud_used?.add_screen_object(/atom/movable/screen/ghost/arena_join, HUD_GHOST_ARENA, update_screen = TRUE)

/datum/controller/subsystem/arena/stat_entry(msg)
	msg = "[get_stage()]|R:[round_number]/[ARENA_SERIES_ROUNDS]|P:[length(players)]"
	return ..()

/datum/controller/subsystem/arena/fire()
	update_killfeed()
	update_round_timer()
	update_player_stats_hud()
	update_ctf_respawn_timers()
	process_music()
	process_casings()
	if(series_over)
		return
	if(match)
		match.run_stage()
		if(match.stage == ARENA_STAGE_DONE)
			round_finished()
		return
	if(world.time < next_round_at)
		return
	try_start_round()

/datum/controller/subsystem/arena/proc/get_stage()
	if(series_over)
		return ARENA_STAGE_OVER
	return match ? match.stage : ARENA_STAGE_WAITING

/// Deciseconds until the end of the current stage
/datum/controller/subsystem/arena/proc/get_time_left()
	if(!match || match.stage == ARENA_STAGE_LOADING)
		return 0
	return max(0, match.stage_end - world.time)

// MARK: Rounds
/datum/controller/subsystem/arena/proc/try_start_round(force = FALSE)
	var/list/participants = get_participants()
	if(!force)
		for(var/team in teams)
			if(!length(get_team_players(team)))
				if(world.time >= last_waiting_notice + 1 MINUTES)
					last_waiting_notice = world.time
					to_chat(GLOB.current_observers_list, span_notice("Arena: both teams need a player to start. Use the Arena button below to join a team."), type = MESSAGE_TYPE_INFO)
				return FALSE
	var/datum/lazy_template/arena/chosen = pick_map(length(participants), force)
	if(!chosen)
		next_round_at = world.time + 30 SECONDS
		message_admins("Arena: there is no map to play on.")
		return FALSE
	if(forced_map == chosen)
		forced_map = null
	last_map = chosen
	if(map_rotation_enabled)
		series_map = null
	else
		series_map = chosen
	round_number++
	match = new(chosen, round_number)
	// A forced solo test must not end immediately because the unused team has no fighters.
	match.ignore_empty_team_elimination = force
	INVOKE_ASYNC(match, TYPE_PROC_REF(/datum/arena_match, start))
	return TRUE

/// Starts a debug round without waiting for a second team or satisfying map population limits.
/// If the admin has not joined Arena yet, temporarily enroll them in the smaller team.
/datum/controller/subsystem/arena/proc/admin_force_start_round(mob/admin)
	if(!mode_active || !admin?.client)
		return FALSE

	var/client/admin_client = admin.client
	if(match)
		to_chat(admin_client, span_warning("An Arena round is already running."), type = MESSAGE_TYPE_INFO)
		return FALSE
	if(series_over)
		to_chat(admin_client, span_warning("The Arena series has already ended."), type = MESSAGE_TYPE_INFO)
		return FALSE

	var/datum/arena_player/admin_player = get_player(admin_client.ckey)
	if(!admin_player)
		var/mob/current_mob = admin_client.mob
		if(!is_hub_body(current_mob) && !isnewplayer(current_mob) && !isobserver(current_mob))
			current_mob.ghostize(can_reenter_corpse = TRUE, forced = TRUE)
		if(!spawn_hub_body(admin_client))
			to_chat(admin_client, span_warning("Could not place you in the Arena hub. Become an observer or return to the lobby first."), type = MESSAGE_TYPE_INFO)
			return FALSE
		var/team = get_team_count(ARENA_TEAM_RED) <= get_team_count(ARENA_TEAM_BLUE) ? ARENA_TEAM_RED : ARENA_TEAM_BLUE
		admin_player = new(admin_client, team)
		players[admin_client.ckey] = admin_player
		to_chat(admin_client, span_notice("You were added to the [team] team for this debug round."), type = MESSAGE_TYPE_INFO)

	next_round_at = world.time
	if(!try_start_round(TRUE))
		to_chat(admin_client, span_warning("No eligible Arena map could be started. Check the map list and broken-map status."), type = MESSAGE_TYPE_INFO)
		return FALSE

	log_admin("[key_name(admin_client)] forced an Arena round to start.")
	message_admins("[key_name_admin(admin_client)] forced Arena round [round_number] to start, bypassing team and map population requirements.")
	return TRUE

/// Removes the admin from the Arena roster and transfers them to observer mode.
/datum/controller/subsystem/arena/proc/admin_leave_to_observer(mob/admin)
	var/client/admin_client = admin?.client
	if(!mode_active || !admin_client)
		return FALSE

	var/datum/arena_player/player = get_player(admin_client.ckey)
	if(player)
		player.clear_loadout_items()
		clear_ctf_respawn_timer(admin_client.ckey)
		var/mob/living/carbon/human/body = player.body
		if(body && !QDELETED(body))
			if(body.client == admin_client)
				body.ghostize(can_reenter_corpse = FALSE, forced = TRUE)
			if(!QDELETED(body))
				qdel(body)

		// Detach the CTF-side player record as well, so rejoining creates a fresh participant.
		if(match?.ctf)
			var/ctf_team_color = arena_ctf_team(player.team)
			var/datum/ctf_team/ctf_team = match.ctf.teams[ctf_team_color]
			var/datum/component/ctf_player/ctf_member = ctf_team?.team_members[player.ckey]
			if(ctf_member)
				ctf_team.team_members -= player.ckey
				ctf_member.player_mob = null
				ctf_member.end_game()

		players -= player.ckey
		qdel(player)

	var/mob/current_mob = admin_client.mob
	if(is_hub_body(current_mob))
		release_hub_body(admin_client)
	else if(isnewplayer(current_mob))
		if(spawn_hub_body(admin_client))
			release_hub_body(admin_client)
	else if(!isobserver(current_mob))
		current_mob.ghostize(can_reenter_corpse = TRUE, forced = TRUE)

	if(!isobserver(admin_client.mob))
		return FALSE

	var/mob/dead/observer/ghost = admin_client.mob
	ghost.hud_used?.add_screen_object(/atom/movable/screen/ghost/arena_join, HUD_GHOST_ARENA, update_screen = TRUE)
	log_admin("[key_name(admin_client)] left the Arena and entered observer mode.")
	message_admins("[key_name_admin(admin_client)] left the Arena and entered observer mode.")
	to_chat(ghost, span_notice("You are now observing the Arena. Use the Arena button to join again."), type = MESSAGE_TYPE_INFO)
	return TRUE

/datum/controller/subsystem/arena/proc/round_finished()
	if(match.aborted)
		round_number--
		broken_maps += match.template
		if(series_map == match.template)
			series_map = null // the next round picks another one
	QDEL_NULL(match)
	clear_all_ctf_respawn_timers()
	for(var/datum/arena_player/player as anything in players_list())
		player.body = null
	if(round_number >= ARENA_SERIES_ROUNDS)
		end_series()
		return
	next_round_at = world.time + 2 SECONDS

/datum/controller/subsystem/arena/proc/round_won(winning_team)
	if(winning_team)
		wins[winning_team]++
	else
		draws++

/datum/controller/subsystem/arena/proc/end_series()
	series_over = TRUE
	var/result
	if(wins[ARENA_TEAM_RED] > wins[ARENA_TEAM_BLUE])
		result = "The red team wins the series"
	else if(wins[ARENA_TEAM_BLUE] > wins[ARENA_TEAM_RED])
		result = "The blue team wins the series"
	else
		result = "The series ended in a draw"
	to_chat(world, span_boldannounce("Arena: [result], [wins[ARENA_TEAM_RED]] : [wins[ARENA_TEAM_BLUE]] ([draws] draws). The round ends soon."), type = MESSAGE_TYPE_INFO)
	addtimer(CALLBACK(src, PROC_REF(end_server_round)), 20 SECONDS)

/datum/controller/subsystem/arena/proc/end_server_round()
	SSticker.force_ending = FORCE_END_ROUND

/datum/controller/subsystem/arena/proc/pick_map(player_count, ignore_player_limits = FALSE)
	// A manually queued map takes priority over the automatic category filter.
	if(forced_map && !(forced_map in broken_maps) && (ignore_player_limits || forced_map.fits(player_count)))
		return forced_map
	if(!map_rotation_enabled && series_map && !(series_map in broken_maps) && (ignore_player_limits || series_map.fits(player_count)) && map_matches_category(series_map))
		return series_map

	var/list/weighted = list()
	for(var/key, template in GLOB.lazy_templates)
		if(!istype(template, /datum/lazy_template/arena))
			continue
		var/datum/lazy_template/arena/candidate = template
		if(candidate in broken_maps || !map_matches_category(candidate))
			continue
		if(!ignore_player_limits && !candidate.fits(player_count))
			continue
		if(map_rotation_enabled && candidate == last_map)
			continue
		weighted[candidate] = candidate.weight

	// If only one map fits the roster, repeating it is preferable to stalling the series.
	if(!length(weighted) && last_map && !(last_map in broken_maps) && (ignore_player_limits || last_map.fits(player_count)) && map_matches_category(last_map))
		return last_map
	return pick_weight(weighted)

/datum/controller/subsystem/arena/proc/map_matches_category(datum/lazy_template/arena/candidate)
	switch(map_category)
		if(ARENA_MAP_CATEGORY_CTF)
			return candidate.mode == ARENA_MODE_CTF
		if(ARENA_MAP_CATEGORY_DEATHMATCH)
			return candidate.mode == ARENA_MODE_TEAMFIGHT
	return TRUE

/datum/controller/subsystem/arena/proc/set_map_category(category)
	if(!(category in list(ARENA_MAP_CATEGORY_ALL, ARENA_MAP_CATEGORY_CTF, ARENA_MAP_CATEGORY_DEATHMATCH)))
		return FALSE
	if(map_category == category)
		return TRUE
	map_category = category
	// A fixed map from the previous category must not silently bypass the new filter.
	if(!map_rotation_enabled && series_map && !map_matches_category(series_map))
		series_map = null
	return TRUE

/datum/controller/subsystem/arena/proc/get_map_by_key(map_key)
	var/datum/lazy_template/arena/selected = GLOB.lazy_templates[map_key]
	if(!istype(selected) || selected in broken_maps)
		return null
	return selected

/// Switch between a fixed map for the series and a new map for each round.
/datum/controller/subsystem/arena/proc/set_map_rotation(enabled)
	if(map_rotation_enabled == enabled)
		return TRUE
	map_rotation_enabled = enabled
	if(enabled)
		if(match)
			last_map = match.template
		else if(series_map)
			last_map = series_map
		series_map = null
	else
		if(match)
			series_map = match.template
		else if(!series_map && last_map)
			series_map = last_map
	return TRUE

// MARK: Players and teams
/datum/controller/subsystem/arena/proc/get_player(ckey)
	return players[ckey]

/// Everybody who has a team, connected or not
/datum/controller/subsystem/arena/proc/players_list()
	. = list()
	for(var/ckey in players)
		. += players[ckey]

/// Players with a team who are connected
/datum/controller/subsystem/arena/proc/get_participants()
	. = list()
	for(var/datum/arena_player/player as anything in players_list())
		if(player.get_client())
			. += player

/// Is this the living body of somebody who plays in the round
/datum/controller/subsystem/arena/proc/is_fighter(atom/target)
	if(!mode_active || !ishuman(target))
		return FALSE
	for(var/datum/arena_player/player as anything in players_list())
		if(player.body == target)
			return TRUE
	return FALSE

/datum/controller/subsystem/arena/proc/get_team_players(team)
	. = list()
	for(var/datum/arena_player/player as anything in get_participants())
		if(player.team == team)
			. += player

/datum/controller/subsystem/arena/proc/get_team_count(team)
	return length(get_team_players(team))

/// A team is closed if it would exceed the other one by more than ARENA_MAX_TEAM_DIFF players
/datum/controller/subsystem/arena/proc/team_closed(team)
	var/other_team = (team == ARENA_TEAM_RED) ? ARENA_TEAM_BLUE : ARENA_TEAM_RED
	return get_team_count(team) + 1 - get_team_count(other_team) > ARENA_MAX_TEAM_DIFF

/datum/controller/subsystem/arena/proc/get_class_data()
	. = list()
	for(var/id in class_names)
		var/datum/outfit/arena/class = arena_class_outfit(id, ARENA_TEAM_RED)
		var/list/weapons = list()
		for(var/weapon_path in list(initial(class.primary_weapon), initial(class.secondary_weapon), initial(class.suit_store)))
			if(!weapon_path)
				continue
			var/obj/item/gun/ballistic/weapon_type = weapon_path
			var/weapon_icon = initial(weapon_type.icon)
			var/weapon_icon_state = initial(weapon_type.icon_state)
			if(!weapon_icon || !weapon_icon_state)
				continue
			weapons += list(list(
				"name" = initial(weapon_type.name),
				"icon" = weapon_icon,
				"icon_state" = weapon_icon_state,
			))
		. += list(list(
			"id" = id,
			"name" = class_names[id],
			"desc" = initial(class.class_description),
			"weapons" = weapons,
		))

/datum/controller/subsystem/arena/proc/open_menu(mob/user)
	if(!mode_active)
		to_chat(user, span_warning("The arena mode is not running."), type = MESSAGE_TYPE_INFO)
		return
	GLOB.arena_menu.ui_interact(user)

/// A person chose a team, from the lobby or as a ghost
/datum/controller/subsystem/arena/proc/join_team(client/joiner, team)
	if(!(team in teams) || !joiner?.mob)
		return FALSE
	if(series_over)
		to_chat(joiner, span_warning("The series is over."), type = MESSAGE_TYPE_INFO)
		return FALSE
	var/datum/arena_player/player = get_player(joiner.ckey)
	if(player)
		to_chat(joiner, span_warning("You are already in the [player.team] team."), type = MESSAGE_TYPE_INFO)
		return FALSE
	if(team_closed(team))
		to_chat(joiner, span_warning("The [team] team is full, choose the other one."), type = MESSAGE_TYPE_INFO)
		return FALSE
	if(!spawn_hub_body(joiner))
		to_chat(joiner, span_warning("You cannot join the arena from this body."), type = MESSAGE_TYPE_INFO)
		return FALSE
	player = new(joiner, team)
	players[joiner.ckey] = player
	if(match?.stage == ARENA_STAGE_PREP)
		match.spawn_player(player)
	else
		to_chat(joiner, span_notice("You joined the [team] team. You will enter the arena in the next preparation stage."), type = MESSAGE_TYPE_INFO)
	if(!player.body)
		open_menu(joiner.mob)
	return TRUE

/// Whether a player may switch without making the team sizes differ by more than one.
/datum/controller/subsystem/arena/proc/team_switch_allowed(datum/arena_player/player, target_team)
	if(!player || !(target_team in teams) || target_team == player.team || series_over)
		return FALSE
	if(match && match.stage != ARENA_STAGE_PREP)
		return FALSE
	var/old_team_after = get_team_count(player.team) - 1
	var/new_team_after = get_team_count(target_team) + 1
	return abs(old_team_after - new_team_after) <= ARENA_MAX_TEAM_DIFF

/// Move a queued player between teams. During preparation their spawn, faction and outfit follow them.
/datum/controller/subsystem/arena/proc/switch_team(client/switcher, target_team)
	var/datum/arena_player/player = get_player(switcher?.ckey)
	if(!switcher?.mob || !team_switch_allowed(player, target_team))
		if(switcher)
			to_chat(switcher, span_warning("You cannot switch to that team now. Teams may differ by at most one player, and switching is locked during combat."), type = MESSAGE_TYPE_INFO)
		return FALSE

	var/old_team = player.team
	var/turf/new_spawn

	if(match?.stage == ARENA_STAGE_PREP)
		if(match.template.mode == ARENA_MODE_CTF)
			var/old_ctf_team = arena_ctf_team(old_team)
			var/new_ctf_team = arena_ctf_team(target_team)
			var/datum/ctf_team/old_team_data = match.ctf?.teams[old_ctf_team]
			var/datum/ctf_team/new_team_data = match.ctf?.teams[new_ctf_team]
			if(!new_team_data?.spawner)
				return FALSE
			var/list/spawn_turfs = get_adjacent_open_turfs(get_turf(new_team_data.spawner))
			new_spawn = length(spawn_turfs) ? pick(spawn_turfs) : get_turf(new_team_data.spawner)
			if(!new_spawn)
				return FALSE
			var/datum/component/ctf_player/ctf_member = match.ctf.get_player_component(old_ctf_team, player.ckey)
			if(player.body && !ctf_member)
				return FALSE
			if(ctf_member)
				if(old_team_data)
					old_team_data.team_members -= player.ckey
				new_team_data.team_members[player.ckey] = ctf_member
				ctf_member.team = new_ctf_team
			if(player.body)
				player.body.remove_faction(old_ctf_team)
				player.body.add_faction(new_ctf_team)
		else if(player.body)
			new_spawn = match.get_spawn_turf(target_team)
			if(!new_spawn)
				return FALSE
			player.body.remove_faction(old_team)
			player.body.add_faction(target_team)

	player.team = target_team
	if(player.body && match?.stage == ARENA_STAGE_PREP)
		if(new_spawn)
			player.body.forceMove(new_spawn)
		match.equip_class(player, player.body)
	else if(match?.stage == ARENA_STAGE_PREP)
		match.spawn_player(player)

	to_chat(switcher, span_notice("You switched to the [target_team] team."), type = MESSAGE_TYPE_INFO)
	GLOB.arena_menu.ui_interact(switcher.mob)
	return TRUE

/datum/controller/subsystem/arena/proc/pick_class(client/chooser, class)
	var/datum/arena_player/player = get_player(chooser.ckey)
	if(!player || !(class in class_names))
		return FALSE
	player.class = class
	match?.change_class(player)
	return TRUE

/// A player that is on a team but is not in the round yet, enters during the preparation
/datum/controller/subsystem/arena/proc/enter_round(client/enterer)
	var/datum/arena_player/player = get_player(enterer.ckey)
	if(!player || player.body || match?.stage != ARENA_STAGE_PREP)
		return FALSE
	match.spawn_player(player)
	return TRUE

// MARK: Spawns
/datum/controller/subsystem/arena/proc/register_spawn(obj/effect/landmark/arena_spawn/spawn_point)
	LAZYINITLIST(spawn_points[spawn_point.team])
	spawn_points[spawn_point.team] += spawn_point

/datum/controller/subsystem/arena/proc/unregister_spawn(obj/effect/landmark/arena_spawn/spawn_point)
	LAZYREMOVE(spawn_points[spawn_point.team], spawn_point)

/datum/controller/subsystem/arena/proc/clear_spawns()
	spawn_points = list()

// MARK: Kill feed
/datum/controller/subsystem/arena/proc/team_color(team)
	return (team == ARENA_TEAM_RED) ? "#ff6060" : "#6080ff"

/datum/controller/subsystem/arena/proc/add_killfeed(datum/arena_player/killer, datum/arena_player/victim, weapon)
	var/victim_text = "<span style='color: [team_color(victim.team)]'>[victim.name]</span>"
	var/line
	if(killer && killer != victim)
		line = "<span style='color: [team_color(killer.team)]'>[killer.name]</span> \[[weapon]\] [victim_text]"
	else
		line = "[victim_text] died"
	killfeed += list(list(line, world.time + ARENA_KILLFEED_TIME))
	if(length(killfeed) > ARENA_KILLFEED_LINES)
		killfeed.Cut(1, length(killfeed) - ARENA_KILLFEED_LINES + 1)
	killfeed_dirty = TRUE

/datum/controller/subsystem/arena/proc/update_killfeed()
	if(!killfeed_screen)
		return
	for(var/list/entry as anything in killfeed.Copy())
		if(entry[2] <= world.time)
			killfeed -= list(entry)
			killfeed_dirty = TRUE
	if(killfeed_dirty)
		killfeed_dirty = FALSE
		var/list/lines = list()
		for(var/list/entry as anything in killfeed)
			lines += entry[1]
		killfeed_screen.maptext = lines.len ? MAPTEXT("<div style='text-align: right'>[jointext(lines, "<br>")]</div>") : ""
	if(world.time >= next_screen_sync)
		next_screen_sync = world.time + 10 SECONDS
		for(var/client/player_client as anything in GLOB.clients)
			player_client.screen |= killfeed_screen

// MARK: Mode
/datum/dynamic_ruleset/roundstart/arena
	name = "Arena"
	config_tag = "Arena"
	weight = 0
	min_antag_cap = 0
	max_antag_cap = 0
	repeatable = FALSE
	solo = TRUE

/datum/dynamic_ruleset/roundstart/arena/execute()
	for(var/category in SSdynamic.rulesets_to_spawn)
		SSdynamic.rulesets_to_spawn[category] = 0
	// Nobody gets a job, everyone enters through Join Game
	for(var/mob/dead/new_player/lobby_mob as anything in GLOB.new_player_list)
		lobby_mob.ready = PLAYER_NOT_READY
	SSarena.enable()

/datum/dynamic_ruleset/roundstart/arena/round_result()
	SSticker.mode_result = "arena - [SSarena.round_number] rounds, red [SSarena.wins[ARENA_TEAM_RED] || 0] : [SSarena.wins[ARENA_TEAM_BLUE] || 0] blue, [SSarena.draws] draws"
	SSticker.news_report = "arena"
	return TRUE

ADMIN_VERB(force_arena_round, R_ADMIN, "Force Arena Round", "Run the arena mode in the next round (pre-game only).", "Admin.Arena")
	if(SSticker.current_state >= GAME_STATE_PLAYING)
		tgui_alert(user, "The round has already started, the arena can only be chosen before roundstart.", "Too late")
		return
	SSarena.select_mode()
	log_admin("[key_name(user)] forced the arena mode for the next round.")
	message_admins("[key_name_admin(user)] forced the arena mode for the next round.")

ADMIN_VERB(arena_admin_settings, R_ADMIN, "Arena Settings", "Configure Arena map rotation and the next map.", "Admin.Arena")
	GLOB.arena_admin_menu.ui_interact(user.mob)
