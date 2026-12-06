// MARK: Team and class menu
GLOBAL_DATUM_INIT(arena_menu, /datum/arena_menu, new)

/// Opens from the lobby (Join Game) and from the ghost HUD. First step is the team, then the class during the preparation of a round.
/datum/arena_menu

/datum/arena_menu/ui_state(mob/user)
	return GLOB.always_state

/datum/arena_menu/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "ArenaMenu")
		ui.open()

/datum/arena_menu/ui_static_data(mob/user)
	return list("classes" = SSarena.get_class_data())

/datum/arena_menu/ui_data(mob/user)
	var/datum/arena_player/player = SSarena.get_player(user.ckey)
	var/stage = SSarena.get_stage()
	var/list/teams = list()
	var/switch_team
	var/can_switch_team = FALSE
	var/switch_team_count = 0
	if(player)
		switch_team = player.team == ARENA_TEAM_RED ? ARENA_TEAM_BLUE : ARENA_TEAM_RED
		can_switch_team = SSarena.team_switch_allowed(player, switch_team)
		switch_team_count = SSarena.get_team_count(switch_team)
	for(var/team in SSarena.teams)
		teams += list(list(
			"id" = team,
			"name" = capitalize(team),
			"count" = SSarena.get_team_count(team),
			"closed" = SSarena.team_closed(team),
		))
	return list(
		"stage" = stage,
		"time_left" = SSarena.get_time_left(),
		"round" = SSarena.round_number,
		"rounds" = ARENA_SERIES_ROUNDS,
		"team" = player?.team,
		"class" = player?.class,
		"ctf" = SSarena.match?.template.mode == ARENA_MODE_CTF,
		"can_pick_class" = FALSE,
		"can_enter" = !!(player && !player.body && stage == ARENA_STAGE_PREP),
		"switch_team" = switch_team,
		"can_switch_team" = can_switch_team,
		"switch_team_count" = switch_team_count,
		"teams" = teams,
	)

/datum/arena_menu/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	var/client/user_client = ui.user.client
	if(!user_client)
		return
	switch(action)
		if("join_team")
			SSarena.join_team(user_client, params["team"])
			return TRUE
		if("pick_class")
			SSarena.pick_class(user_client, params["class"])
			return TRUE
		if("switch_team")
			SSarena.switch_team(user_client, params["team"])
			return TRUE
		if("enter")
			SSarena.enter_round(user_client)
			return TRUE

// MARK: Scoreboard
GLOBAL_DATUM_INIT(arena_scoreboard, /datum/arena_scoreboard, new)

/// Series score and the K/D of everybody, shown while TAB is held.
/datum/arena_scoreboard

/datum/arena_scoreboard/ui_state(mob/user)
	return GLOB.always_state

/datum/arena_scoreboard/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "ArenaScoreboard")
		ui.open()

/datum/arena_scoreboard/ui_data(mob/user)
	var/list/teams = list()
	for(var/team in SSarena.teams)
		var/list/members = list()
		var/list/team_players = SSarena.get_team_players(team)
		sortTim(team_players, GLOBAL_PROC_REF(cmp_arena_player_kills))
		for(var/datum/arena_player/player as anything in team_players)
			members += list(list(
				"name" = player.name,
				"kills" = player.kills,
				"deaths" = player.deaths,
				"alive" = !!player.is_alive(),
				"playing" = player.round_number == SSarena.round_number,
			))
		teams += list(list(
			"id" = team,
			"name" = capitalize(team),
			"wins" = SSarena.wins[team],
			"round_kills" = SSarena.match?.team_kills[team] || 0,
			"members" = members,
		))
	return list(
		"stage" = SSarena.get_stage(),
		"time_left" = SSarena.get_time_left(),
		"round" = SSarena.round_number,
		"rounds" = ARENA_SERIES_ROUNDS,
		"draws" = SSarena.draws,
		"map" = SSarena.match?.template.name,
		"teams" = teams,
	)

/proc/cmp_arena_player_kills(datum/arena_player/a, datum/arena_player/b)
	return b.kills - a.kills

/datum/keybinding/client/arena_scoreboard
	hotkey_keys = list("Tab")
	name = "arena_scoreboard"
	full_name = "Arena Scoreboard"
	description = "Hold to see the score and the K/D of the arena."
	keybind_signal = COMSIG_KB_ARENA_SCOREBOARD_DOWN

/datum/keybinding/client/arena_scoreboard/down(client/user, turf/target, mousepos_x, mousepos_y)
	. = ..()
	if(.)
		return
	if(!SSarena.mode_active)
		return FALSE
	GLOB.arena_scoreboard.ui_interact(user.mob)
	return TRUE

/datum/keybinding/client/arena_scoreboard/up(client/user, turf/target)
	. = ..()
	SStgui.close_user_uis(user.mob, GLOB.arena_scoreboard)
	return TRUE

/client/verb/arena_scoreboard()
	set name = "Arena Scoreboard"
	set category = "OOC"
	set desc = "Show the score and the K/D of the arena."
	if(!SSarena.mode_active)
		to_chat(src, span_warning("The arena mode is not running."), type = MESSAGE_TYPE_INFO)
		return
	GLOB.arena_scoreboard.ui_interact(mob)

// MARK: Player HUD
/// A compact, per-player score panel shown above the kill feed.
/atom/movable/screen/arena_player_stats
	name = "Arena score"
	screen_loc = "EAST-10,NORTH-2"
	maptext_width = 320
	maptext_height = 48
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	layer = SCREENTIP_LAYER
	var/shown

/atom/movable/screen/arena_player_stats/proc/show_text(text)
	if(text == shown)
		return
	shown = text
	maptext = MAPTEXT_PIXELLARI("<div style='text-align: right'>[text]</div>")

/datum/controller/subsystem/arena/proc/get_team_round_score(team)
	if(match?.ctf)
		return match.ctf.get_points(arena_ctf_team(team)) || 0
	return match?.team_kills[team] || 0

/datum/controller/subsystem/arena/proc/update_player_stats_hud()
	if(!mode_active)
		return

	var/round_score_label = match?.ctf ? "ЦЕЛИ" : "УБИЙСТВА"
	var/red_round_score = get_team_round_score(ARENA_TEAM_RED)
	var/blue_round_score = get_team_round_score(ARENA_TEAM_BLUE)

	for(var/client/player_client as anything in GLOB.clients)
		var/datum/arena_player/player = get_player(player_client.ckey)
		var/atom/movable/screen/arena_player_stats/stats_screen = player_stats_screens[player_client.ckey]
		if(!player)
			if(stats_screen)
				player_client.screen -= stats_screen
				qdel(stats_screen)
				player_stats_screens -= player_client.ckey
			continue

		if(!stats_screen || QDELETED(stats_screen))
			stats_screen = new
			player_stats_screens[player_client.ckey] = stats_screen
		player_client.screen |= stats_screen

		var/red_series_score = wins[ARENA_TEAM_RED] || 0
		var/blue_series_score = wins[ARENA_TEAM_BLUE] || 0
		var/score_text = "<span style='color: #ff6060'>КРАСНЫЕ [red_series_score]</span> : <span style='color: #6080ff'>[blue_series_score] СИНИЕ</span>"
		var/round_text = "<span style='color: #ff6060'>[red_round_score]</span> : <span style='color: #6080ff'>[blue_round_score]</span>"
		var/player_color = team_color(player.team)
		var/text = "СЕРИЯ [score_text]<br>[round_score_label] [round_text]  |  <span style='color: [player_color]'>K/D [player.kills]/[player.deaths]</span>"
		stats_screen.show_text(text)

	// A disconnected player's HUD object should not be retained for the whole series.
	for(var/ckey in player_stats_screens.Copy())
		if(GLOB.directory[ckey])
			continue
		var/atom/movable/screen/arena_player_stats/old_screen = player_stats_screens[ckey]
		qdel(old_screen)
		player_stats_screens -= ckey

// MARK: Kill feed
/// Text in the top right corner: who killed whom and with what.
/atom/movable/screen/arena_killfeed
	name = "Kill feed"
	screen_loc = "EAST-10,NORTH-4"
	maptext_width = 320
	maptext_height = 128
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

// MARK: Round timer
/// Time of the current stage in the top center of the screen, the same place and font as the reboot timer of the round end.
/atom/movable/screen/arena_round_timer
	name = "Round timer"
	screen_loc = "CENTER:-140,TOP:-42"
	maptext_width = 340
	maptext_height = 64
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	layer = SCREENTIP_LAYER
	/// What is shown now, the maptext is set only when it changes
	var/shown

/atom/movable/screen/arena_round_timer/proc/show_text(text)
	if(text == shown)
		return
	shown = text
	maptext = MAPTEXT_PIXELLARI("<center>[text]</center>")

/datum/controller/subsystem/arena/proc/update_round_timer()
	if(!round_timer_screen)
		return
	var/seconds = round(get_time_left() / 10)
	var/clock = "[round(seconds / 60)]:[add_leading(num2text(seconds % 60), 2, "0")]"
	var/text
	switch(get_stage())
		if(ARENA_STAGE_WAITING)
			text = "Ожидание игроков"
		if(ARENA_STAGE_LOADING)
			text = "Загрузка карты"
		if(ARENA_STAGE_PREP)
			text = "Раунд [round_number]/[ARENA_SERIES_ROUNDS]\n\ Подготовка: [clock]"
		if(ARENA_STAGE_ACTIVE)
			text = "Раунд [round_number]/[ARENA_SERIES_ROUNDS]\n\ [clock]"
		if(ARENA_STAGE_ENDING, ARENA_STAGE_DONE)
			text = "Раунд [round_number]/[ARENA_SERIES_ROUNDS] окончен"
		else
			text = "Серия окончена"
	round_timer_screen.show_text(text)
	if(world.time >= next_timer_sync)
		next_timer_sync = world.time + 10 SECONDS
		for(var/client/player_client as anything in GLOB.clients)
			player_client.screen |= round_timer_screen

// MARK: Ghost HUD button
/atom/movable/screen/ghost/arena_join
	name = "Arena"
	icon_state = "minigames"
	screen_loc = ui_ghost_arena

/atom/movable/screen/ghost/arena_join/Click()
	SSarena.open_menu(usr)

/mob/dead/observer/verb/arena_menu()
	set name = "Arena: Team"
	set category = "Ghost"
	set desc = "Choose a team and a class in the arena."
	if(!SSarena.mode_active)
		to_chat(src, span_warning("The arena mode is not running."), type = MESSAGE_TYPE_INFO)
		return
	SSarena.open_menu(src)

// MARK: Admin map settings
GLOBAL_DATUM_INIT(arena_admin_menu, /datum/arena_admin_menu, new)

/datum/arena_admin_menu

/datum/arena_admin_menu/ui_state(mob/user)
	return ADMIN_STATE(R_ADMIN)

/datum/arena_admin_menu/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "ArenaAdminMenu")
		ui.open()

/datum/arena_admin_menu/ui_data(mob/user)
	var/current_map = "None"
	if(SSarena.match)
		current_map = SSarena.match.template.name
	else if(SSarena.series_map)
		current_map = SSarena.series_map.name

	var/next_map = "Selected when the first round starts"
	if(SSarena.forced_map)
		next_map = SSarena.forced_map.name
	else if(SSarena.map_rotation_enabled)
		next_map = "Automatic rotation"
	else if(SSarena.series_map)
		next_map = SSarena.series_map.name
	else if(SSarena.last_map)
		next_map = SSarena.last_map.name

	var/list/maps = list()
	for(var/map_key, template in GLOB.lazy_templates)
		if(!istype(template, /datum/lazy_template/arena))
			continue
		var/datum/lazy_template/arena/arena_template = template
		maps += list(list(
			"id" = map_key,
			"name" = arena_template.name,
			"mode" = arena_template.mode == ARENA_MODE_CTF ? "CTF" : "Deathmatch",
			"description" = arena_template.description,
			"broken" = (arena_template in SSarena.broken_maps),
			"min_players" = arena_template.min_players,
			"max_players" = arena_template.max_players,
			"selected" = (arena_template == SSarena.forced_map),
		))
	var/datum/arena_player/admin_player = SSarena.get_player(user.ckey)
	return list(
		"mode_active" = SSarena.mode_active,
		"stage" = SSarena.get_stage(),
		"round_number" = SSarena.round_number,
		"rounds" = ARENA_SERIES_ROUNDS,
		"can_force_start" = SSarena.mode_active && !SSarena.match && !SSarena.series_over,
		"can_spectate" = SSarena.mode_active && (admin_player || !isobserver(user)),
		"rotation_enabled" = SSarena.map_rotation_enabled,
		"map_category" = SSarena.map_category,
		"current_map" = current_map,
		"next_map" = next_map,
		"has_forced_map" = !!SSarena.forced_map,
		"maps" = maps,
	)

/datum/arena_admin_menu/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	if(..())
		return
	if(!check_rights(R_ADMIN))
		return
	switch(action)
		if("force_start_round")
			return SSarena.admin_force_start_round(ui.user)
		if("spectate")
			SStgui.close_user_uis(ui.user, src)
			return SSarena.admin_leave_to_observer(ui.user)
		if("set_rotation")
			var/enabled = !!params["enabled"]
			SSarena.set_map_rotation(enabled)
			var/setting_text = enabled ? "enabled map rotation" : "disabled map rotation"
			log_admin("[key_name(ui.user)] [setting_text].")
			message_admins("[key_name_admin(ui.user)] [setting_text].")
			return TRUE
		if("set_map_category")
			var/category = params["category"]
			if(!SSarena.set_map_category(category))
				return FALSE
			var/category_text = (category == ARENA_MAP_CATEGORY_ALL) ? "all map categories" : (category == ARENA_MAP_CATEGORY_CTF) ? "CTF maps" : "Deathmatch maps"
			log_admin("[key_name(ui.user)] set automatic Arena map category to [category_text].")
			message_admins("[key_name_admin(ui.user)] set automatic Arena map category to [category_text].")
			return TRUE
		if("set_next_map")
			var/datum/lazy_template/arena/selected = SSarena.get_map_by_key(params["map"])
			if(!selected)
				return
			SSarena.forced_map = selected
			log_admin("[key_name(ui.user)] set [selected.name] as the next Arena map.")
			message_admins("[key_name_admin(ui.user)] set [selected.name] as the next Arena map.")
			return TRUE
		if("clear_next_map")
			SSarena.forced_map = null
			log_admin("[key_name(ui.user)] cleared the forced next Arena map.")
			message_admins("[key_name_admin(ui.user)] cleared the forced next Arena map.")
			return TRUE

