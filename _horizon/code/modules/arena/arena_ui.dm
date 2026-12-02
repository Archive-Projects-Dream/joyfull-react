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
		"can_pick_class" = !!(player?.body && stage == ARENA_STAGE_PREP && SSarena.match.template.mode != ARENA_MODE_CTF),
		"can_enter" = !!(player && !player.body && stage == ARENA_STAGE_PREP),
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
		to_chat(src, span_warning("The arena mode is not running."))
		return
	GLOB.arena_scoreboard.ui_interact(mob)

// MARK: Kill feed
/// Text in the top right corner: who killed whom and with what.
/atom/movable/screen/arena_killfeed
	name = "Kill feed"
	screen_loc = "EAST-10,NORTH-4"
	maptext_width = 320
	maptext_height = 128
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

// MARK: Round timer
/// Time of the current stage in the top center of the screen.
/atom/movable/screen/arena_round_timer
	name = "Round timer"
	screen_loc = "NORTH,CENTER"
	maptext_x = -128
	maptext_y = -32
	maptext_width = 256
	maptext_height = 32
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	/// What is shown now, the maptext is set only when it changes
	var/shown

/atom/movable/screen/arena_round_timer/proc/show_text(text)
	if(text == shown)
		return
	shown = text
	maptext = MAPTEXT("<div align='center' style='font-size: 14pt'><span style='color: #ffffff; background-color: #101820; padding: 3px 10px'>[text]</span></div>")

/datum/controller/subsystem/arena/proc/update_round_timer()
	if(!round_timer_screen)
		return
	var/seconds = round(get_time_left() / 10)
	var/clock = "[round(seconds / 60)]:[add_leading(num2text(seconds % 60), 2, "0")]"
	var/text
	switch(get_stage())
		if(ARENA_STAGE_WAITING)
			text = "WAITING FOR PLAYERS"
		if(ARENA_STAGE_LOADING)
			text = "LOADING THE MAP"
		if(ARENA_STAGE_PREP)
			text = "ROUND [round_number]/[ARENA_SERIES_ROUNDS] - PREPARATION [clock]"
		if(ARENA_STAGE_ACTIVE)
			text = "ROUND [round_number]/[ARENA_SERIES_ROUNDS] - [clock]"
		if(ARENA_STAGE_ENDING, ARENA_STAGE_DONE)
			text = "ROUND [round_number]/[ARENA_SERIES_ROUNDS] IS OVER"
		else
			text = "THE SERIES IS OVER"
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
		to_chat(src, span_warning("The arena mode is not running."))
		return
	SSarena.open_menu(src)
