// дохуя пиздатый код ниже, не завидую тому, кто попытается спиздить его

/**
 * # Violence dynamic ruleset
 *
 * Replaces the legacy /datum/game_mode/violence datum (which was removed in TG core
 * when the dynamic ruleset system became the only round-mode entry point).
 *
 * Violence is a Team-Deathmatch style gamemode where red and blue combatants fight
 * across multiple short rounds on randomly chosen arena maps. The ruleset is a
 * 'solo' roundstart ruleset — it disables all other roundstart/latejoin/midround
 * rulesets, similar to Nations / Extended / Meteor.
 */
/datum/dynamic_ruleset/roundstart/violence
	name = "Violence"
	config_tag = "Violence"
	weight = 0
	min_antag_cap = 0
	max_antag_cap = 0
	repeatable = FALSE
	solo = TRUE

/datum/dynamic_ruleset/roundstart/violence/execute()
	// No midround / latejoin rulesets — violence manages its own rounds.
	for(var/category in SSdynamic.rulesets_to_spawn)
		SSdynamic.rulesets_to_spawn[category] = 0

	// Bootstrap the violence subsystem; it owns the rest of the round lifecycle.
	SSviolence.can_fire = TRUE
	SSviolence.fire()
	SSviolence.setup_everything()

	// Cancel 'ready to play' on every new_player mob so nobody gets dumped into
	// nullspace before SSviolence has finished bootstrapping.
	unready_all_players()

	// Override the roundstart CentCom command report. Modern TG no longer has
	// /datum/game_mode/generate_report() or /datum/game_mode/send_intercept();
	// the roundstart bulletin is owned by GLOB.communications_controller, which
	// sends command_report_main_content in queue_roundstart_report()
	// (code/datums/communications.dm:74). Set the content here; the default
	// syndicate-chatter advisory is left intact so the player still sees the
	// standard CentCom header / station goals / dynamic threat advisory below.
	GLOB.communications_controller.command_report_main_content = "В вашем секторе проводится самый кровавый чемпионат, а также мы тестируем нашу новейшую систему удаленного клонирования. Приятной смены!"

	// Final-round fallback: when the last violence round ends, revert to secret
	// mode and queue a map rotation if there are no admins online to handle it.
	SSticker.OnRoundend(CALLBACK(src, PROC_REF(on_round_ending)))

/// Triggered by SSticker right before the round-end report is generated.
/datum/dynamic_ruleset/roundstart/violence/proc/on_round_ending()
	if(SSviolence.current_round != VIOLENCE_FINAL_ROUND)
		return

	// If admins are present, let them pick the next mode themselves.
	if(length(GLOB.admins) || length(GLOB.deadmins))
		return

	// Queue Box for the next round via the map vote subsystem.
	var/datum/map_config/next_map = global.config.maplist["Box"]
	if(next_map)
		SSmap_vote.set_next_map(next_map)

/**
 * Round-end summary. Violence doesn't really 'win' or 'lose' — the stats table
 * in SSviolence.end_round() handles the per-round summary already.
 */
/datum/dynamic_ruleset/roundstart/violence/round_result()
	SSticker.mode_result = "violence - round [SSviolence.current_round] of [VIOLENCE_FINAL_ROUND]"
	SSticker.news_report = "round-end violence"
	return TRUE

/**
 * Cancels 'ready to play' on every new_player mob so nobody gets dumped into
 * nullspace before SSviolence has finished bootstrapping.
 */
/datum/dynamic_ruleset/roundstart/violence/proc/unready_all_players()
	for(var/mob/dead/new_player/player as anything in GLOB.new_player_list)
		if(player.ready == PLAYER_READY_TO_PLAY)
			player.ready = PLAYER_NOT_READY

/proc/play_sound_to_everyone(snd, volume = 100, channel = null)
	for(var/mob/M in GLOB.player_list)
		var/sound/S = sound(snd, volume = volume)
		if(channel)
			S.channel = channel
		SEND_SOUND(M, S)

/proc/cmp_violence_players(datum/violence_player/a, datum/violence_player/b)
	return a.kills - b.kills

/mob/dead/new_player/proc/violence_choices()
	// Open the TGUI shop interface instead of the legacy inline HTML browse()
	// window. The /datum/violence_shop datum owns the static data snapshot
	// (gear catalog) and the per-round dynamic data (player money, loadout).
	var/datum/violence_shop/shop = new(ckey)
	shop.ui_interact(src)

ADMIN_VERB(force_violence_map, R_FUN, "Violence Map", "Выбрать карту для следующего раунда Violence", "Admin.Violence")
	var/list/maplist = list()
	for(var/item in subtypesof(/datum/map_template/violence))
		LAZYADD(maplist, item)
	var/chosen_map = tgui_input_list(user, "Maps?", "Gay Bitch Industries", maplist)
	if(!chosen_map)
		return
	SSviolence.forced_map = chosen_map
	log_admin("[key_name(user)] устанавливает карту [chosen_map] для насилия.")
	message_admins("[key_name_admin(user)] устанавливает карту [chosen_map] для насилия.")

ADMIN_VERB(force_violence_mode, R_FUN, "Violence Mode", "Выбрать игровой режим Violence (стенка на стенку / тэг-тим)", "Admin.Violence")
	var/list/modelist = list(VIOLENCE_PLAYMODE_TEAMFIGHT, VIOLENCE_PLAYMODE_TAG)
	var/chosen_mode = tgui_input_list(user, "Modes?", "Cum Fuck Fuck Fuck Fuck", modelist)
	if(!chosen_mode)
		return
	SSviolence.playmode = chosen_mode
	log_admin("[key_name(user)] выбирает режим [chosen_mode] для насилия.")
	message_admins("[key_name_admin(user)] выбирает режим [chosen_mode] для насилия.")

ADMIN_VERB(violence_friendlyfire, R_FUN, "Violence Friendlyfire", "Переключить огонь по своим для режима Violence", "Admin.Violence")
	SSviolence.friendlyfire = !SSviolence.friendlyfire
	log_admin("[key_name(user)] [SSviolence.friendlyfire ? "включает" : "выключает"] огонь по своим для насилия.")
	message_admins("[key_name_admin(user)] [SSviolence.friendlyfire ? "включает" : "выключает"] огонь по своим для насилия.")

ADMIN_VERB(force_violence_round, R_ADMIN, "Force Violence Round", "Принудительно запустить режим Violence в следующем раунде (pre-game)", "Admin.Violence")
	// Проверяем, что раунд еще не начался — violence может быть выбран только как roundstart ruleset.
	if(SSticker.current_state >= GAME_STATE_PLAYING)
		tgui_alert(user, "Раунд уже начался — Violence можно выбрать только до roundstart!", "Нельзя сменить режим")
		return
	// Чистим очередь ruleset'ов — violence это solo ruleset, он подавит любые другие попытки.
	for(var/datum/dynamic_ruleset/queued as anything in SSdynamic.queued_rulesets)
		SSdynamic.unqueue_ruleset(queued)
		qdel(queued)
	// Блокируем midround / latejoin rulesets — violence ведет свои раунды и не должен перекрываться всплывающими эвентами станции.
	SSdynamic.rulesets_to_spawn[ROUNDSTART] = 1
	SSdynamic.rulesets_to_spawn[LIGHT_MIDROUND] = 0
	SSdynamic.rulesets_to_spawn[HEAVY_MIDROUND] = 0
	SSdynamic.rulesets_to_spawn[LATEJOIN] = 0
	// Заставляем dynamic взять именно violence — прямо в очередь.
	SSdynamic.queue_ruleset(/datum/dynamic_ruleset/roundstart/violence)
	log_admin("[key_name(user)] принудительно запускает режим Violence в следующем раунде.")
	message_admins("[key_name_admin(user)] принудительно запускает режим Violence в следующем раунде. Правильный порядок запуска: ждать полного начала раунда (start game).")
