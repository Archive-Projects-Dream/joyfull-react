SUBSYSTEM_DEF(arena)
	name = "Arena"
	wait = 1 SECONDS
	ss_flags = SS_NO_INIT
	runlevels = RUNLEVEL_GAME
	can_fire = FALSE

	/// The match that is running now
	var/datum/arena_match/match
	/// ckeys that want to play, they stay here between matches
	var/list/roster = list()
	/// team -> list of spawn landmarks of the loaded map
	var/list/spawn_points = list()
	/// team -> matches won since the mode started
	var/list/wins = list()
	var/matches_played = 0
	/// Admin override for the next map
	var/datum/lazy_template/arena/forced_map
	var/datum/lazy_template/arena/last_map
	/// world.time after which the next match may start
	var/next_match_at = 0
	var/last_waiting_notice = 0

/datum/controller/subsystem/arena/proc/enable()
	can_fire = TRUE
	next_match_at = world.time + ARENA_INTERMISSION

/datum/controller/subsystem/arena/stat_entry(msg)
	msg = "[match ? match.stage : "idle"]|R:[length(roster)]"
	return ..()

/datum/controller/subsystem/arena/fire()
	if(match)
		match.run_stage()
		if(match.stage == ARENA_STAGE_DONE)
			QDEL_NULL(match)
			next_match_at = world.time + ARENA_INTERMISSION
		return
	if(world.time < next_match_at)
		return
	try_start_match()

/datum/controller/subsystem/arena/proc/try_start_match()
	var/list/ready = get_ready_ckeys()
	if(length(ready) < ARENA_MIN_PLAYERS)
		if(world.time >= last_waiting_notice + 1 MINUTES)
			last_waiting_notice = world.time
			to_chat(GLOB.current_observers_list, span_notice("Arena: waiting for players ([length(ready)]/[ARENA_MIN_PLAYERS]). Use \"Arena: Join\" in the Ghost tab."))
		return
	var/datum/lazy_template/arena/chosen = pick_map(length(ready))
	if(!chosen)
		return
	forced_map = null
	last_map = chosen
	matches_played++
	match = new(chosen, ready)
	INVOKE_ASYNC(match, TYPE_PROC_REF(/datum/arena_match, start))

/// Roster members that are connected and are ghosts right now
/datum/controller/subsystem/arena/proc/get_ready_ckeys()
	. = list()
	for(var/ckey in roster)
		var/client/player_client = GLOB.directory[ckey]
		if(player_client && isobserver(player_client.mob))
			. += ckey

/datum/controller/subsystem/arena/proc/pick_map(player_count)
	if(forced_map)
		return forced_map
	var/list/weighted = list()
	for(var/key, template in GLOB.lazy_templates)
		if(!istype(template, /datum/lazy_template/arena))
			continue
		var/datum/lazy_template/arena/candidate = template
		if(!candidate.fits(player_count))
			continue
		if(candidate == last_map && length(weighted) >= 1)
			continue
		weighted[candidate] = candidate.weight
	if(!length(weighted) && last_map?.fits(player_count))
		return last_map
	return pick_weight(weighted)

/datum/controller/subsystem/arena/proc/add_win(team)
	wins[team] = (wins[team] || 0) + 1

/datum/controller/subsystem/arena/proc/register_spawn(obj/effect/landmark/arena_spawn/spawn_point)
	LAZYINITLIST(spawn_points[spawn_point.team])
	spawn_points[spawn_point.team] += spawn_point

/datum/controller/subsystem/arena/proc/unregister_spawn(obj/effect/landmark/arena_spawn/spawn_point)
	spawn_points[spawn_point.team] -= spawn_point

/datum/controller/subsystem/arena/proc/clear_spawns()
	spawn_points = list()

/datum/controller/subsystem/arena/proc/join(client/joining)
	if(joining.ckey in roster)
		return FALSE
	roster += joining.ckey
	return TRUE

/datum/controller/subsystem/arena/proc/leave(client/leaving)
	roster -= leaving.ckey

// MARK: Verbs
/mob/dead/observer/verb/arena_join()
	set name = "Arena: Join"
	set category = "Ghost"
	set desc = "Take part in the next arena match."
	if(!SSarena.can_fire)
		to_chat(src, span_warning("The arena mode is not running."))
		return
	if(SSarena.join(client))
		to_chat(src, span_notice("You will play in the next arena match."))
	else
		to_chat(src, span_notice("You are already in the arena queue."))

/mob/dead/observer/verb/arena_leave()
	set name = "Arena: Leave"
	set category = "Ghost"
	set desc = "Stop taking part in arena matches."
	SSarena.leave(client)
	to_chat(src, span_notice("You left the arena queue."))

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
	SSarena.enable()
	GLOB.communications_controller.command_report_main_content = "Your sector is hosting a team championship. Enjoy your shift!"

/datum/dynamic_ruleset/roundstart/arena/round_result()
	SSticker.mode_result = "arena - [SSarena.matches_played] matches, red [SSarena.wins[ARENA_TEAM_RED] || 0] : [SSarena.wins[ARENA_TEAM_BLUE] || 0] blue"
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
	log_admin("[key_name(user)] forced the arena mode for the next round.")
	message_admins("[key_name_admin(user)] forced the arena mode for the next round.")

ADMIN_VERB(arena_set_map, R_ADMIN, "Arena Map", "Pick the map of the next arena match.", "Admin.Arena")
	var/list/choices = list()
	for(var/key, template in GLOB.lazy_templates)
		if(istype(template, /datum/lazy_template/arena))
			var/datum/lazy_template/arena/arena_template = template
			choices["[arena_template.name] ([arena_template.mode])"] = arena_template
	var/choice = tgui_input_list(user, "Map for the next match", "Arena", choices)
	if(!choice)
		return
	SSarena.forced_map = choices[choice]
	log_admin("[key_name(user)] set the next arena map to [choice].")
	message_admins("[key_name_admin(user)] set the next arena map to [choice].")
