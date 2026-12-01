SUBSYSTEM_DEF(arena)
	name = "Arena"
	wait = 1 SECONDS
	ss_flags = SS_NO_INIT
	runlevels = RUNLEVEL_GAME
	can_fire = FALSE

	/// Active match, if one is running.
	var/datum/arena_match/match
	/// ckey -> preferred side (A, B, or automatic balance).
	var/list/roster = list()
	/// Team -> spawn landmarks registered by the currently loaded teamfight map.
	var/list/spawn_points = list()
	/// Team -> matches won during this Arena round.
	var/list/wins = list()
	var/matches_played = 0
	/// Admin override for the next match.
	var/datum/lazy_template/arena/forced_map
	var/datum/lazy_template/arena/last_map
	var/next_match_at = 0
	var/countdown_end = 0
	var/last_countdown_notice = 0
	var/last_waiting_notice = 0

/datum/controller/subsystem/arena/proc/enable()
	roster = list()
	wins = list()
	matches_played = 0
	forced_map = null
	last_map = null
	countdown_end = 0
	next_match_at = world.time + ARENA_INTERMISSION
	can_fire = TRUE
	announce_lobby("Arena mode is active. Ghosts can join a side from the Ghost tab.")

/datum/controller/subsystem/arena/proc/disable()
	can_fire = FALSE
	countdown_end = 0
	if(match)
		if(match.stage == ARENA_STAGE_LOADING)
			// lazy_load() can yield. Let start() release its reservation after it resumes.
			match.cancel_requested = TRUE
		else if(match.stage == ARENA_STAGE_DONE)
			QDEL_NULL(match)
		else if(match.stage != ARENA_STAGE_CLEANUP)
			match.abort("The Arena round has ended.")
			match.stage = ARENA_STAGE_CLEANUP
			INVOKE_ASYNC(match, TYPE_PROC_REF(/datum/arena_match, cleanup))
	roster = list()
	spawn_points = list()
	forced_map = null

/datum/controller/subsystem/arena/stat_entry(msg)
	msg = "[match ? match.stage : "idle"]|R:[length(get_ready_roster())]"
	return ..()

/datum/controller/subsystem/arena/fire()
	if(!can_fire)
		return
	if(match)
		match.run_stage()
		if(match.stage == ARENA_STAGE_DONE)
			QDEL_NULL(match)
			next_match_at = world.time + ARENA_INTERMISSION
			countdown_end = 0
			announce_lobby("The previous match has ended. Next match in [DisplayTimeText(ARENA_INTERMISSION)].")
		return
	if(world.time < next_match_at)
		return
	try_start_match()

/datum/controller/subsystem/arena/proc/announce_lobby(message)
	to_chat(GLOB.current_observers_list, span_notice("Arena: [message]"))

/datum/controller/subsystem/arena/proc/get_ready_roster()
	. = list()
	for(var/ckey in roster)
		var/client/player_client = GLOB.directory[ckey]
		if(player_client && isobserver(player_client.mob))
			.[ckey] = roster[ckey]

/datum/controller/subsystem/arena/proc/get_queue_count(side, exclude_ckey)
	var/count = 0
	var/list/ready = get_ready_roster()
	for(var/ckey in ready)
		if(ckey == exclude_ckey)
			continue
		if(ready[ckey] == side)
			count++
	return count

/// Join or change side preference. Team A/B are balanced at queue time; auto is balanced after map selection.
/datum/controller/subsystem/arena/proc/join(client/joining, side = ARENA_QUEUE_AUTO)
	if(!can_fire || !joining || !joining.ckey || !isobserver(joining.mob))
		return FALSE
	if(!(side in list(ARENA_QUEUE_TEAM_A, ARENA_QUEUE_TEAM_B, ARENA_QUEUE_AUTO)))
		return FALSE

	if(side == ARENA_QUEUE_TEAM_A && get_queue_count(ARENA_QUEUE_TEAM_A, joining.ckey) > get_queue_count(ARENA_QUEUE_TEAM_B, joining.ckey))
		return FALSE
	if(side == ARENA_QUEUE_TEAM_B && get_queue_count(ARENA_QUEUE_TEAM_B, joining.ckey) > get_queue_count(ARENA_QUEUE_TEAM_A, joining.ckey))
		return FALSE

	roster[joining.ckey] = side
	return TRUE

/datum/controller/subsystem/arena/proc/leave(client/leaving)
	if(!leaving?.ckey || !(leaving.ckey in roster))
		return FALSE
	roster -= leaving.ckey
	return TRUE

/datum/controller/subsystem/arena/proc/try_start_match()
	var/list/ready = get_ready_roster()
	if(length(ready) < ARENA_MIN_PLAYERS)
		countdown_end = 0
		if(world.time >= last_waiting_notice + 1 MINUTES)
			last_waiting_notice = world.time
			announce_lobby("Waiting for players ([length(ready)]/[ARENA_MIN_PLAYERS]). Use Arena: Join to enter a team.")
		return

	if(!countdown_end)
		countdown_end = world.time + ARENA_READY_COUNTDOWN
		last_countdown_notice = world.time
		announce_lobby("Match starts in [DisplayTimeText(ARENA_READY_COUNTDOWN)]. Queue: [get_queue_count(ARENA_QUEUE_TEAM_A)] Team A, [get_queue_count(ARENA_QUEUE_TEAM_B)] Team B, [get_queue_count(ARENA_QUEUE_AUTO)] auto.")
		return

	if(world.time < countdown_end)
		if(world.time >= last_countdown_notice + 5 SECONDS)
			last_countdown_notice = world.time
			announce_lobby("Match starts in [DisplayTimeText(countdown_end - world.time)].")
		return

	var/datum/lazy_template/arena/chosen = pick_map(length(ready))
	if(!chosen)
		countdown_end = 0
		announce_lobby("No Arena map currently fits [length(ready)] players. The queue is still open.")
		return

	forced_map = null
	last_map = chosen
	countdown_end = 0
	match = new(chosen, ready)
	announce_lobby("Loading [chosen.name] for [length(ready)] players.")
	INVOKE_ASYNC(match, TYPE_PROC_REF(/datum/arena_match, start))

/datum/controller/subsystem/arena/proc/pick_map(player_count)
	if(forced_map)
		return forced_map.fits(player_count) ? forced_map : null

	var/list/weighted = list()
	for(var/template_key in GLOB.lazy_templates)
		var/datum/lazy_template/template = GLOB.lazy_templates[template_key]
		if(!istype(template, /datum/lazy_template/arena))
			continue
		var/datum/lazy_template/arena/candidate = template
		if(!candidate.fits(player_count) || candidate.weight <= 0 || candidate == last_map)
			continue
		weighted[candidate] = candidate.weight

	// If only one map fits, allow it to repeat rather than stalling the queue forever.
	if(!length(weighted) && last_map?.fits(player_count) && last_map.weight > 0)
		weighted[last_map] = last_map.weight
	return length(weighted) ? pick_weight(weighted) : null

/datum/controller/subsystem/arena/proc/add_win(team)
	wins[team] = (wins[team] || 0) + 1

/datum/controller/subsystem/arena/proc/register_spawn(obj/effect/landmark/arena_spawn/spawn_point)
	LAZYINITLIST(spawn_points[spawn_point.team])
	spawn_points[spawn_point.team] += spawn_point

/datum/controller/subsystem/arena/proc/unregister_spawn(obj/effect/landmark/arena_spawn/spawn_point)
	var/list/team_spawns = spawn_points[spawn_point.team]
	if(team_spawns)
		team_spawns -= spawn_point

/datum/controller/subsystem/arena/proc/clear_spawns()
	spawn_points = list()

// MARK: Ghost lobby verbs
/mob/dead/observer/verb/arena_join()
	set name = "Arena: Join / Change Team"
	set category = "Ghost"
	set desc = "Join the Arena queue or change your preferred side."
	if(!SSarena.can_fire)
		to_chat(src, span_warning("The Arena mode is not running."))
		return
	var/list/choices = list(
		"Team A" = ARENA_QUEUE_TEAM_A,
		"Team B" = ARENA_QUEUE_TEAM_B,
		"Auto-balance" = ARENA_QUEUE_AUTO,
	)
	var/choice = tgui_input_list(src, "Choose your side for the next Arena match.", "Arena Lobby", choices)
	if(!choice || !client || !isobserver(src))
		return
	if(!SSarena.join(client, choices[choice]))
		to_chat(src, span_warning("That side is already larger. Choose the other side or Auto-balance."))
		return
	to_chat(src, span_notice("You are queued for [choice]. You can change sides before the next match."))

/mob/dead/observer/verb/arena_leave()
	set name = "Arena: Leave Queue"
	set category = "Ghost"
	set desc = "Leave the Arena queue."
	if(SSarena.leave(client))
		to_chat(src, span_notice("You left the Arena queue."))
	else
		to_chat(src, span_notice("You are not in the Arena queue."))

/mob/dead/observer/verb/arena_respawn()
	set name = "Arena: Respawn"
	set category = "Ghost"
	set desc = "Respawn in your current Arena CTF team when the cooldown is over."
	var/datum/arena_match/current_match = SSarena.match
	if(!current_match || current_match.stage != ARENA_STAGE_ACTIVE || current_match.template.mode != ARENA_MODE_CTF || !current_match.ctf?.ctf_enabled)
		to_chat(src, span_warning("There is no active Arena CTF match."))
		return

	var/player_team
	for(var/team in current_match.team_ckeys)
		if(ckey in current_match.team_ckeys[team])
			player_team = team
			break
	if(!player_team)
		to_chat(src, span_warning("You are not registered in the current Arena match."))
		return

	var/datum/component/ctf_player/player_component = current_match.ctf.get_player_component(player_team, ckey)
	if(!player_component)
		to_chat(src, span_warning("Your Arena team membership has expired."))
		return
	if(!player_component.can_respawn)
		to_chat(src, span_warning("You cannot respawn yet."))
		return
	var/datum/ctf_team/team_datum = current_match.ctf.teams[player_team]
	if(!team_datum?.spawner)
		to_chat(src, span_warning("Your team's spawn controller is unavailable."))
		return
	INVOKE_ASYNC(team_datum.spawner, TYPE_PROC_REF(/obj/machinery/ctf/spawner, spawn_team_member), client, player_component, TRUE)
	to_chat(src, span_notice("Respawning in the [player_team] team."))

/mob/dead/observer/verb/arena_status()
	set name = "Arena: Lobby Status"
	set category = "Ghost"
	set desc = "Show the Arena queue and current match status."
	var/side = SSarena.roster[ckey]
	var/side_text = side == ARENA_QUEUE_TEAM_A ? "Team A" : side == ARENA_QUEUE_TEAM_B ? "Team B" : side == ARENA_QUEUE_AUTO ? "Auto-balance" : "Not queued"
	var/list/ready = SSarena.get_ready_roster()
	var/message = "Queue: [length(ready)] ready. Team A: [SSarena.get_queue_count(ARENA_QUEUE_TEAM_A)], Team B: [SSarena.get_queue_count(ARENA_QUEUE_TEAM_B)], Auto: [SSarena.get_queue_count(ARENA_QUEUE_AUTO)]. Your side: [side_text]."
	if(SSarena.match)
		message += " Current match: [SSarena.match.template.name] ([SSarena.match.stage])."
	else if(SSarena.countdown_end > world.time)
		message += " Match starts in [DisplayTimeText(SSarena.countdown_end - world.time)]."
	else
		message += " Next match opens after the intermission."
	to_chat(src, span_notice("Arena: [message]"))

// MARK: Round mode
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
	SSarena.enable()
	GLOB.communications_controller.command_report_main_content = "Your sector is hosting a team championship. Enjoy your shift!"

/datum/dynamic_ruleset/roundstart/arena/round_result()
	SSarena.disable()
	var/list/standings = list()
	for(var/team in SSarena.wins)
		standings += "[team] [SSarena.wins[team]]"
	SSticker.mode_result = "Arena: [SSarena.matches_played] matches; [length(standings) ? jointext(standings, ", ") : "no team wins"]"
	SSticker.news_report = "arena"
	return TRUE

ADMIN_VERB(force_arena_round, R_ADMIN, "Force Arena Round", "Run the arena mode in the next round (pre-game only).", "Admin.Arena")
	if(SSticker.current_state >= GAME_STATE_PLAYING)
		tgui_alert(user, "The round has already started, the arena can only be chosen before roundstart.", "Too late")
		return
	for(var/datum/dynamic_ruleset/queued as anything in SSdynamic.queued_rulesets)
		SSdynamic.unqueue_ruleset(queued)
		qdel(queued)
	SSdynamic.rulesets_to_spawn[ROUNDSTART] = 1
	SSdynamic.rulesets_to_spawn[LIGHT_MIDROUND] = 0
	SSdynamic.rulesets_to_spawn[HEAVY_MIDROUND] = 0
	SSdynamic.rulesets_to_spawn[LATEJOIN] = 0
	SSdynamic.queue_ruleset(/datum/dynamic_ruleset/roundstart/arena)
	log_admin("[key_name(user)] forced the Arena mode for the next round.")
	message_admins("[key_name_admin(user)] forced the Arena mode for the next round.")

ADMIN_VERB(arena_set_map, R_ADMIN, "Arena Map", "Pick the map of the next Arena match.", "Admin.Arena")
	if(!SSarena.can_fire)
		tgui_alert(user, "Arena is not currently running.", "Arena")
		return
	var/list/choices = list()
	for(var/template_key in GLOB.lazy_templates)
		var/datum/lazy_template/template = GLOB.lazy_templates[template_key]
		if(istype(template, /datum/lazy_template/arena))
			var/datum/lazy_template/arena/arena_template = template
			choices["[arena_template.name] ([arena_template.mode])"] = arena_template
	var/choice = tgui_input_list(user, "Map for the next match", "Arena", choices)
	if(!choice)
		return
	SSarena.forced_map = choices[choice]
	log_admin("[key_name(user)] set the next Arena map to [choice].")
	message_admins("[key_name_admin(user)] set the next Arena map to [choice].")
