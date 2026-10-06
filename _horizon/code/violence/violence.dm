// дохуя пиздатый код ниже, не завидую тому, кто попытается спиздить его

/datum/dynamic_ruleset/roundstart/violence
	name = "Violence"
	config_tag = "Violence"
	weight = 0
	min_antag_cap = 0
	max_antag_cap = 0
	repeatable = FALSE
	solo = TRUE

/datum/dynamic_ruleset/roundstart/violence/execute()
	for(var/category in SSdynamic.rulesets_to_spawn)
		SSdynamic.rulesets_to_spawn[category] = 0

	SSviolence.can_fire = TRUE
	SSviolence.fire()
	SSviolence.setup_everything()

	unready_all_players()

	GLOB.communications_controller.command_report_main_content = "В вашем секторе проводится самый кровавый чемпионат, а также мы тестируем нашу новейшую систему удаленного клонирования. Приятной смены!"

	SSticker.OnRoundend(CALLBACK(src, PROC_REF(on_round_ending)))

/datum/dynamic_ruleset/roundstart/violence/proc/on_round_ending()
	if(SSviolence.current_round != VIOLENCE_FINAL_ROUND)
		return

	if(length(GLOB.admins) || length(GLOB.deadmins))
		return

	var/datum/map_config/next_map = global.config.maplist["Box"]
	if(next_map)
		SSmap_vote.set_next_map(next_map)

/datum/dynamic_ruleset/roundstart/violence/round_result()
	SSticker.mode_result = "violence - round [SSviolence.current_round] of [VIOLENCE_FINAL_ROUND]"
	SSticker.news_report = "round-end violence"
	return TRUE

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
