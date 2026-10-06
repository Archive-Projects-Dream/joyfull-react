/// Late-equip helpers extracted from /datum/outfit/job/combantant/post_equip
/// and other violence spawn() callbacks.
///
/// Per LLM-instructions.md §7 the codebase prefers addtimer(CALLBACK(...))
/// over the deprecated spawn() proc — spawn() blocks are paused when the
/// host datum is deleted (which can freeze round transitions if SSviolence
/// is recreated) and they cannot be cancelled.

/// Late-equip callback that runs 1 second after post_equip finishes.
/// Waits so that any subsystems that consume the mob on spawn (mind transfer,
/// latejoin hooks, etc.) have settled before we dump the violence loadout onto them.
/datum/outfit/job/combantant/proc/equip_combatant_late(mob/living/carbon/human/H, team)
	if(QDELETED(H))
		return
	if(!SSviolence.players[H?.ckey])
		return
	var/datum/violence_player/VP = SSviolence.players[H.ckey]
	VP.equip_everything(H)
	VP.team = team

/// Announces the loaded violence map to all players after a short delay.
/// Called by /obj/effect/landmark/violence/load_map() 3 seconds after the map
/// has been loaded into the world.
/obj/effect/landmark/violence/proc/announce_map_loaded(map_name, map_description)
	to_chat(GLOB.player_list, span_alert("[map_name]! [map_description]"))

/// Displays the round-end stats table and announces the winner.
/// Extracted from /datum/controller/subsystem/violence/end_round() which used
/// to do this inside a spawn(3 SECONDS) block.
/datum/controller/subsystem/violence/proc/show_round_end_stats(winner)
	sortTim(players, GLOBAL_PROC_REF(cmp_violence_players), TRUE)
	play_sound_to_everyone('sound/effects/gong.ogg')
	var/list/stats_reds = list()
	var/list/stats_blues = list()
	var/list/stats = list()
	stats += "<table><tr><td>Игрок</td><td>Убийств</td><td>Смертей</td></tr>"
	if(playmode != VIOLENCE_PLAYMODE_TAG)
		for(var/key in players)
			var/datum/violence_player/VP = players[key]
			// раздаём деньги бомжам
			VP.money += payout * current_round
			VP.money += VP.team == "red" ? losestreak_reds * payout : losestreak_blues * payout
			if(VP.team == "red")
				stats_reds += "<tr><td><b class='red'>[key]</b></td><td>[VP.kills]</td><td>[VP.deaths]</td></tr>"
			else if(VP.team == "blue")
				stats_blues += "<tr><td><b class='blue'>[key]</b></td><td>[VP.kills]</td><td>[VP.deaths]</td></tr>"
		LAZYADD(stats, stats_reds)
		LAZYADD(stats, stats_blues)
	else
		for(var/key in players)
			var/datum/violence_player/VP = players[key]
			LAZYADD(stats, "<tr><td><b>[key]</b></td><td>[VP.kills]</td><td>[VP.deaths]</td></tr>")
	stats += "</table>"
	to_chat(GLOB.player_list, span_info(stats.Join()))
	to_chat(GLOB.player_list, span_alert("РАУНД [current_round]/[VIOLENCE_FINAL_ROUND-1] ЗАВЕРШЁН!"))
	if(playmode != VIOLENCE_PLAYMODE_TAG)
		to_chat(GLOB.player_list, span_alert("ПОБЕДА [winner]! <b class='red'>[wins_reds]</b>/<b class='blue'>[wins_blues]</b>"))
		to_chat(GLOB.player_list, span_alert("Выдано [payout * current_round]₽ победителям и [(payout * current_round) + (winner != "КРАСНЫХ" ? losestreak_reds * payout : losestreak_blues * payout)]₽ проигравшим!"))

/// Resets job positions and announces the start of a new round.
/// Extracted from /datum/controller/subsystem/violence/new_round() which used
/// to do this inside a spawn(10 SECONDS) block.
/datum/controller/subsystem/violence/proc/prepare_new_round()
	// сбрасываем статистику
	SSjob.reset_occupations()
	set_combatant_positions(/datum/job/combantant/red, 999, 999)
	set_combatant_positions(/datum/job/combantant/blue, 999, 999)
	message_admins(span_danger("VM: Resetted statistics and enabling spawn!"))
	// оповещаем игроков
	to_chat(GLOB.player_list, span_alert("РАУНД [current_round]!"))
	play_sound_to_everyone('_horizon/sound/drown.ogg')
	// [HORIZON-ADD] Автоматически открываем магазин закупки для всех игроков
	// с violence_player datum — и тех кто в лобби (new_player), и тех кто
	// выжил и перенесён на ландмарк своей команды (living combatant). Обе
	// категории могут докупать снаряжение в течение 30 секунд до activate_round().
	for(var/mob/dead/new_player/NP as anything in GLOB.new_player_list)
		if(!NP.ckey || !players[NP.ckey])
			continue
		open_violence_shop(NP)
	for(var/mob/living/carbon/human/H as anything in GLOB.human_list)
		if(!H.ckey || !players[H.ckey])
			continue
		if(!H.mind?.has_antag_datum(/datum/antagonist/combatant/red) && !H.mind?.has_antag_datum(/datum/antagonist/combatant/blue))
			continue
		open_violence_shop(H)
	// открываем шаттерсы через время
	addtimer(CALLBACK(src, PROC_REF(activate_round)), 30 SECONDS)

/// Activates the round: marks round_active = TRUE, captures starting team sizes.
/// Extracted from /datum/controller/subsystem/violence/new_round() which used
/// to do this inside a nested spawn(30 SECONDS) block.
/datum/controller/subsystem/violence/proc/activate_round()
	round_active = TRUE
	message_admins(span_danger("VM: Round active!"))
	to_chat(GLOB.player_list, span_alert("В БОЙ!"))
	last_reds = LAZYLEN(red_team)
	last_blues = LAZYLEN(blue_team)
	// [HORIZON-ADD] Выдать всем выжившим бойцам их pending loadout — те
	// предметы которые они купили в магазине между раундами, но не успели
	// подтвердить кнопкой 'ПОГНАЛИ!'.
	for(var/mob/living/carbon/human/H as anything in GLOB.human_list)
		if(!H.ckey)
			continue
		var/datum/violence_player/VP = players?[H.ckey]
		if(!VP || !LAZYLEN(VP.loadout_items))
			continue
		// Только если игрок в команде.
		if(!H.mind?.has_antag_datum(/datum/antagonist/combatant/red) && !H.mind?.has_antag_datum(/datum/antagonist/combatant/blue))
			continue
		VP.equip_everything(H)
		to_chat(H, span_notice("Снаряжение выдано автоматически (раунд начался). Удачи!"))
	// [HORIZON-ADD] Закрываем все открытые UI магазинов закупки. Магазин был
	// открыт prepare_new_round() на 30 секунд до старта боя; игроки должны
	// успеть купить что нужно до 'В БОЙ!', после чего окно принудительно
	// закрывается чтобы не висело открытым во время боя.
	// Используем close_uis(src_object) вместо ui.close() — это вызывает
	// надёжный close-floу и срабатывает для всех UI с этим src_object.
	for(var/datum/tgui/ui as anything in SStgui.all_uis)
		if(!istype(ui?.src_object, /datum/violence_shop))
			continue
		SStgui.close_uis(ui.src_object)
