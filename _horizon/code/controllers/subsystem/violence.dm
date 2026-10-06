SUBSYSTEM_DEF(violence)
	name = "Violence"
	wait = 1 SECONDS

	ss_flags = SS_NO_INIT
	can_fire = FALSE

	runlevels = RUNLEVEL_SETUP | RUNLEVEL_GAME | RUNLEVEL_POSTGAME

	// активность режима
	var/active = FALSE
	// текущий раунд
	var/current_round = 0
	// лимит времени раунда
	var/time_limit = 3 MINUTES
	// лимит кончился
	var/time_is_run_out = FALSE
	// огонь по своим
	var/friendlyfire = FALSE

	// тема, зависящая от карты
	var/theme
	// зафоршенная карта
	var/forced_map
	// режим игры
	var/playmode

	// датум команды
	var/datum/team/violence/red/red_team_datum
	var/datum/team/violence/blue/blue_team_datum

	// список игроков в командах
	var/list/red_team = list()
	var/list/blue_team = list()
	// общий список датумов игроков
	var/list/players = list()
	// места для закладки бомб
	var/list/bomb_locations = list()
	// активна ли бомба
	var/bomb_active = FALSE
	// установлена ли бомба
	var/bomb_planted = FALSE
	// сдетонировала ли бомба
	var/bomb_detonated = FALSE

	// активен ли раунд
	var/round_active = FALSE
	// основная зона, которая отслеживается
	var/area/main_area

	// последнее количество игроков после начала раунда
	var/last_reds = 0
	var/last_blues = 0

	// счётчик побед
	var/wins_reds = 0
	var/wins_blues = 0

	// стрик поражений
	var/losestreak_reds = 0
	var/losestreak_blues = 0

	// выплата в каждом раунде и за убийство
	var/payout = 75

	// текущий цвет на арене
	var/default_color

	// текущая альфа цвета на арене
	var/default_alpha

	var/list/timer_screens = list()

	// чёрных список предметов для сохранения
	var/list/blacklisted_types = list(
		/obj/item/clothing/shoes/jackboots,
		/obj/item/clothing/under/color/red,
		/obj/item/clothing/under/color/blue,
		/obj/item/card/id/red,
		/obj/item/card/id/blue,
		/obj/item/radio/headset,
		/obj/item/offhand, // Это же The offhand!
		/obj/item/storage/backpack,
		/obj/item/storage/backpack/satchel,
		/obj/item/storage/backpack/duffelbag,
		/obj/item/storage/backpack/satchel/leather,
		/obj/item/gun/energy/wormhole_projector/core_inserted,
	)

/datum/controller/subsystem/violence/stat_entry(msg)
	msg += "RO:[current_round]"
	msg += "|FF:[friendlyfire]"
	msg += "|TH:[theme]"
	msg += "|FM:[forced_map]"
	msg += "|PM:[playmode]"
	msg += "|PL:[LAZYLEN(players)]"
	msg += "|RP:[LAZYLEN(red_team)]"
	msg += "|BP:[LAZYLEN(blue_team)]"
	msg += "|RA:[round_active]"
	msg += "|PO:[payout]"
	return msg

/datum/controller/subsystem/violence/proc/register_combatant_for_timer(mob/living/L)
	if(!L?.client)
		return null
	var/ckey = L.ckey
	if(!ckey)
		return null
	var/atom/movable/screen/timelimit/existing = timer_screens[ckey]
	if(existing && !QDELETED(existing))
		return existing
	var/atom/movable/screen/timelimit/timer = new()
	L.client.screen += timer
	timer_screens[ckey] = timer
	return timer

/datum/controller/subsystem/violence/proc/unregister_combatant_from_timer(ckey)
	var/atom/movable/screen/timelimit/timer = timer_screens[ckey]
	if(!timer)
		return
	var/mob/M = get_mob_by_ckey(ckey)
	if(M?.client)
		M.client.screen -= timer
	qdel(timer)
	timer_screens -= ckey

/datum/controller/subsystem/violence/proc/auto_balance_check(requested_team)
	var/red_count = LAZYLEN(red_team)
	var/blue_count = LAZYLEN(blue_team)
	if(requested_team == "red" && red_count - blue_count >= 1)
		if(red_count + 1 - blue_count >= 2)
			return "blue"
	else if(requested_team == "blue" && blue_count - red_count >= 1)
		if(blue_count + 1 - red_count >= 2)
			return "red"
	return requested_team

// возвращает перемешанный список точек спауна команды
/datum/controller/subsystem/violence/proc/get_team_spawn_turfs(team)
	var/landmark_name = team == "red" ? JOB_COMBATANT_RED : JOB_COMBATANT_BLUE
	var/list/landmarks = LAZYACCESS(GLOB.jobspawn_overrides, landmark_name)
	var/list/spawns = list()
	for(var/obj/effect/landmark/start/L as anything in landmarks)
		var/turf/T = get_turf(L)
		if(T)
			spawns += T
	return shuffle(spawns)

// берёт первую точку списка и переставляет её в конец —
// так бойцы распределяются по всем ландмаркам, а не кучкуются на одной
/datum/controller/subsystem/violence/proc/take_spawn_from_list(list/spawns)
	if(!length(spawns))
		return null
	. = spawns[1]
	if(length(spawns) > 1)
		spawns.Swap(1, length(spawns))

/datum/controller/subsystem/violence/proc/open_violence_shop(mob/user)
	if(!user || !user.ckey)
		return
	var/datum/violence_shop/shop = new(user.ckey)
	shop.ui_interact(user)

/datum/controller/subsystem/violence/proc/set_combatant_positions(job_type, total_positions, spawn_positions)
	var/datum/job/combatant_job = SSjob.get_job_type(job_type)
	if(!combatant_job)
		stack_trace("set_combatant_positions: failed to find job of type [job_type]")
		return
	combatant_job.total_positions = total_positions
	combatant_job.spawn_positions = spawn_positions

/datum/controller/subsystem/violence/proc/setup_everything()
	// ставим тематическую заставку
	//var/icon/great_title_icon = icon(pick('white/valtos/icons/violence/violence1.jpg', 'white/valtos/icons/violence/violence2.jpg', 'white/valtos/icons/violence/violence3.jpg'))
	//SStitle.autorotate = FALSE
	//SStitle.icon = great_title_icon
	//SStitle.icon = great_title_icon
	//// выключаем ротацию картинок в лобби
	//SStitle.autorotate = FALSE
	//message_admins(span_danger("VM: SStitle Success!"))
	// создаём команды
	red_team_datum = new
	blue_team_datum = new
	message_admins(span_danger("VM: Teams Success!"))
	// делаем датумы игроков на всякий случай
	for(var/client/C in GLOB.clients)
		if(!players[C.ckey])
			players[C.ckey] = new /datum/violence_player
	message_admins(span_danger("VM: Total players created [LAZYLEN(players)]!"))
	// пикаем арену
	var/obj/effect/landmark/violence/V = GLOB.violence_landmark
	V.load_map()
	message_admins(span_danger("VM: Map loaded!"))
	// генерируем штуки для закупа
	generate_violence_gear()
	message_admins(span_danger("VM: Gear generated!"))
	// включаем режим насилия, который немного изменяет правила игры
	active = TRUE
	message_admins(span_danger("VM: Active!"))
	// выбираем зону (если её нет, то высрет рантайм)
	main_area = GLOB.areas_by_type[/area/violence]
	message_admins(span_danger("VM: Main area selected!"))
	// настраиваем свет в основной зоне
	adjust_arena_light(default_color, default_alpha)
	message_admins(span_danger("VM: Area lighting adjusted!"))
	// отключаем лишние подсистемы
	SSair.ss_flags |= SS_NO_FIRE
	SSevents.ss_flags |= SS_NO_FIRE
	SSweather.ss_flags |= SS_NO_FIRE
	SSeconomy.ss_flags |= SS_NO_FIRE
	// чёрный ящик будет пуст
	SSblackbox.Seal()
	message_admins(span_danger("VM: Some SS disabled!"))
	message_admins(span_danger("VM: Combatant jobs registered via SSjob!"))
	// удаляем все CTF-машины из мира.
	for(var/obj/machinery/ctf/CTF as anything in SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/ctf))
		qdel(CTF)
	message_admins(span_danger("VM: CTF removed!"))
	// маркируем все текущие атомы, чтобы чистильщик их не удалил
	for(var/atom/A in main_area)
		A.flags_1 |= KEEP_ON_ARENA_1
	message_admins(span_danger("VM: KEEP_ON_ARENA_1 items Marked!"))
	// отменяем готовность и тут на всякий случай
	for(var/i in GLOB.new_player_list)
		var/mob/dead/new_player/player = i
		if(player.ready == PLAYER_READY_TO_PLAY)
			player.ready = PLAYER_NOT_READY
	message_admins(span_danger("VM: Unreadied players in case of sending them into nullspace!"))
	// 2x урон всегда
	CONFIG_SET(number/damage_multiplier, 2)
	message_admins(span_danger("VM: 2x damage enabled!"))
	// выбираем рандом по весу, если не зафоршен режим
	if(!playmode)
		playmode = pick_weight(list(VIOLENCE_PLAYMODE_TEAMFIGHT = 80, VIOLENCE_PLAYMODE_TAG = 10))
	to_chat(GLOB.player_list, span_alert("Был выбран режим [playmode]!"))
	// выключаем рандомные ивенты наверняка
	CONFIG_SET(flag/allow_random_events, FALSE)
	message_admins(span_danger("VM: Random events disabled!"))
	// удаляем все спаунеры из мира, дополнительно
	for(var/spawner_group in GLOB.mob_spawners.Copy())
		for(var/obj/effect/mob_spawn/ghost_role/spawner in GLOB.mob_spawners[spawner_group])
			qdel(spawner)
	message_admins(span_danger("VM: All ghost spawners removed!"))
	set_combatant_positions(/datum/job/combantant/red, 999, 999)
	set_combatant_positions(/datum/job/combantant/blue, 999, 999)
	// готовим новый раунд
	addtimer(CALLBACK(src, PROC_REF(new_round)), 1 SECONDS)
	message_admins(span_danger("VM: New round preparing in background!"))
	// регистрируем сигнал о смерти
	RegisterSignal(SSdcs, COMSIG_GLOB_MOB_DEATH, PROC_REF(someone_has_died))
	message_admins(span_danger("VM: Death signal registered!"))
	message_admins(span_danger("VM: Init complete!"))

/datum/controller/subsystem/violence/fire()
	if(!active || !round_active)
		return

	// удаляем хотспоты
	for(var/obj/effect/hotspot/H in SSair.hotspots)
		qdel(H)

	// добейте выживших и сбежавших
	for(var/mob/living/carbon/human/H in GLOB.human_list)
		if(H.stat != DEAD && H.health <= 0)
			if(!(get_turf(H) in main_area))
				REMOVE_TRAIT(H, TRAIT_CORPSELOCKED, "violence")
				H.dust()
				continue

			if(isandroid(H) || playmode == VIOLENCE_PLAYMODE_TAG)
				H.death()
				continue

			H.death()

	// заставляем людей произносить рандомные реплики
	for(var/mob/living/carbon/human/H in main_area)
		if(prob(2) && H.stat != DEAD)
			random_speech(H)

	// обновляем таймер
	update_timer()
	// принуждаем торопиться
	if(!time_is_run_out && time_limit <= 0)
		to_chat(GLOB.player_list, span_alert("ВРЕМЯ НА ИСХОДЕ!"))
		play_sound_to_everyone('_horizon/sound/redalert1.ogg')
		time_is_run_out = TRUE

	if(time_is_run_out)
		if(bomb_planted && LAZYLEN(blue_team))
			return

		if(LAZYLEN(red_team) < LAZYLEN(blue_team))
			end_round("СИНИХ")
			return

		if(LAZYLEN(red_team) > LAZYLEN(blue_team))
			end_round("КРАСНЫХ")
			return

		if(LAZYLEN(red_team) == LAZYLEN(blue_team))
			for(var/mob/living/carbon/human/H in main_area)
				// добиваем шутников
				H.apply_damage(1, BRUTE, wound_bonus = 100, forced = TRUE, sharpness = pick(NONE, SHARP_EDGED, SHARP_POINTY))

	if(LAZYLEN(red_team) == 0 && LAZYLEN(blue_team))
		end_round("СИНИХ")

	if(LAZYLEN(blue_team) == 0 && LAZYLEN(red_team))
		end_round("КРАСНЫХ")

	if(LAZYLEN(red_team) == 0 && LAZYLEN(blue_team) == 0)
		end_round()

/datum/controller/subsystem/violence/proc/random_speech(mob/living/carbon/human/H)
	var/is_heavy = FALSE
	if(H.wear_mask)
		is_heavy = TRUE
	var/sound/S
	if(H?.mind?.has_antag_datum(/datum/antagonist/combatant/red))
		if(is_heavy)
			S = "_horizon/sound/violence/voice/bear/h/[rand(1, 45)].ogg"
		else
			S = "_horizon/sound/violence/voice/bear/[rand(1, 52)].ogg"
	else if(H?.mind?.has_antag_datum(/datum/antagonist/combatant/blue))
		if(is_heavy)
			S = "_horizon/sound/violence/voice/usec/h/[rand(1, 38)].ogg"
		else
			S = "_horizon/sound/violence/voice/usec/[rand(1, 31)].ogg"
	if(S)
		H.visible_message("<b>[H]</b> выкрикивает что-то!", pick("Щас мы им!", "Засранец!", "Ну-ну, сволочь!"))
		playsound(get_turf(H), S, 100)
		var/list/speech_bubble_recipients = list()
		for(var/mob/M in view(7, get_turf(H)))
			if(M.client)
				speech_bubble_recipients.Add(M.client)
		var/image/I = image('icons/mob/effects/talk.dmi', H, "default2", ABOVE_GAME_PLANE)
		SET_PLANE(I, ABOVE_GAME_PLANE, H)
		I.appearance_flags = APPEARANCE_UI_IGNORE_ALPHA
		flick_overlay_global(I, speech_bubble_recipients, 30)

/datum/controller/subsystem/violence/proc/someone_has_died(datum/source, mob/living/dead, gibbed)
	SIGNAL_HANDLER

	var/datum/violence_player/vp_dead = vp_get_player(dead?.ckey)

	// если нет датума игрока, то игнорируем
	if(!vp_dead)
		return

	//play_sound_to_everyone(pick(list('_horizon/sound/violence/fame1.ogg', '_horizon/sound/violence/fame2.ogg', '_horizon/sound/violence/fame3.ogg', '_horizon/sound/violence/fame4.ogg', '_horizon/sound/violence/fame5.ogg')), rand(25, 50))

	vp_dead.deaths++

	if(!dead?.mind || !ishuman(dead))
		return

	var/datum/violence_player/vp_killer = vp_get_player(dead?.lastattackerckey)

	if(vp_killer)

		var/rightkill = vp_dead.team != vp_killer.team

		vp_killer.money += rightkill ? payout : -payout
		vp_killer.kills += rightkill ? 1 : -1

		var/mob/living/killer_mob
		if(dead?.lastattackerckey)
			for(var/mob/M as anything in GLOB.player_list)
				if(M.ckey == dead.lastattackerckey)
					killer_mob = M
					break
		to_chat(killer_mob, span_boldnotice("[rightkill ? "+[payout]" : "-[payout]"]₽"))

	if(playmode != VIOLENCE_PLAYMODE_TAG)
		unregister_combatant_from_timer(dead?.ckey)
		switch(vp_dead.team)
			if("red")
				red_team -= dead.mind
				to_chat(GLOB.player_list, span_red("[LAZYLEN(red_team)]/[last_reds]"))
			if("blue")
				blue_team -= dead.mind
				to_chat(GLOB.player_list, span_blue("[LAZYLEN(blue_team)]/[last_blues]"))
		return

	var/mob/living/carbon/human/H = dead
	var/obj/item/card/id/new_card
	qdel(H.wear_id)
	var/obj/item/radio/R = H.ears
	switch(vp_dead.team)
		if("red")
			vp_dead.team = "blue"
			new_card = new /obj/item/card/id/blue
			R?.set_frequency(FREQ_CTF_BLUE)
			SSid_access.apply_trim_to_card(new_card, /datum/id_trim/combatant/blue)
			dead.mind.remove_antag_datum(/datum/antagonist/combatant/red)
			dead.mind.add_antag_datum(/datum/antagonist/combatant/blue)
			H.set_faction(list("combatant_blue"))
			H.w_uniform?.set_greyscale("#52aecc")
		if("blue")
			vp_dead.team = "red"
			new_card = new /obj/item/card/id/red
			R?.set_frequency(FREQ_CTF_RED)
			SSid_access.apply_trim_to_card(new_card, /datum/id_trim/combatant/red)
			dead.mind.remove_antag_datum(/datum/antagonist/combatant/blue)
			dead.mind.add_antag_datum(/datum/antagonist/combatant/red)
			H.set_faction(list("combatant_red"))
			H.w_uniform?.set_greyscale("#eb0c07")
	H.revive(HEAL_ALL)
	H.equip_to_slot_or_del(new_card, ITEM_SLOT_ID)
	new_card.update_label()
	H.sec_hud_set_security_status()
	H.sec_hud_set_implants()
	H.update_clothing(ITEM_SLOT_ICLOTHING)
	to_chat(GLOB.player_list, span_alert("Красные: [LAZYLEN(red_team)] | Синие: [LAZYLEN(blue_team)]"))

/datum/controller/subsystem/violence/proc/update_timer()
	var/formatted_time = "XX:XX"
	if(time_is_run_out)
		formatted_time = pick("УБЕЙ!", "БЕГИ!", "ДАВИ!", "ААААА", "?????", "ДАВАЙ", "ЖМИ!", "НУ ЖЕ", "УМРИ!")
	else
		time_limit -= 1 SECONDS
		time_limit = max(0, time_limit)
		formatted_time = time2text(time_limit, "mm:ss")
	for(var/timer_ckey in SSviolence.timer_screens)
		var/atom/movable/screen/timelimit/timer_screen = SSviolence.timer_screens[timer_ckey]
		if(QDELETED(timer_screen))
			continue
		timer_screen.update_info(formatted_time)

// конец раунда и запуск начала нового раунда
/datum/controller/subsystem/violence/proc/end_round(winner = "ХУЙ ЕГО ЗНАЕТ КОГО")
	message_admins(span_danger("VM: Round has ended!"))
	round_active = FALSE
	bomb_detonated = FALSE
	bomb_active = FALSE
	bomb_planted = FALSE
	time_limit = 3 MINUTES
	time_is_run_out = FALSE
	set_combatant_positions(/datum/job/combantant/red, 0, 0)
	set_combatant_positions(/datum/job/combantant/blue, 0, 0)
	switch(winner)
		if("КРАСНЫХ")
			wins_reds++
			losestreak_reds = 0
			losestreak_blues++
		if("СИНИХ")
			wins_blues++
			losestreak_blues = 0
			losestreak_reds++
	addtimer(CALLBACK(src, PROC_REF(show_round_end_stats), winner), 3 SECONDS)
	play_sound_to_everyone('_horizon/sound/attention_jingle.ogg')
	message_admins(span_danger("VM: Trying to start a new round!"))
	addtimer(CALLBACK(src, PROC_REF(new_round)), 10 SECONDS)

// удаляет все атомы без флага KEEP_ON_ARENA_1 в основной зоне, также закрывает шаттерсы.
// живых бойцов не трогаем — new_round() переносит их на ландмарки
/datum/controller/subsystem/violence/proc/clean_arena()
	var/count_deleted = 0
	for(var/atom/A in main_area)
		if(ismob(A))
			var/mob/M = A
			if(M.client && M.mind && (M.mind.has_antag_datum(/datum/antagonist/combatant/red) || M.mind.has_antag_datum(/datum/antagonist/combatant/blue)))
				continue
		if(!(A.flags_1 & KEEP_ON_ARENA_1) && (isobj(A) || ismob(A)))
			count_deleted++
			qdel(A)
	message_admins("УДАЛЕНО [count_deleted] РАЗЛИЧНЫХ ШТУК.")
	// исправляем свет
	main_area.update_base_lighting()
	for(var/obj/machinery/door/poddoor/D in main_area)
		INVOKE_ASYNC(D, TYPE_PROC_REF(/obj/machinery/door/poddoor, close))

// новый раунд: выжившие бойцы остаются на арене — лечатся и переносятся на
// ландмарки своих команд, мёртвые возвращаются в лобби как new_player со
// сброшенными покупками. Зрителей без команды не трогаем.
/datum/controller/subsystem/violence/proc/new_round()
	current_round++
	// финальный раунд сыгран — объявляем чемпиона и завершаем игру
	if(current_round == VIOLENCE_FINAL_ROUND)
		var/final_winner = wins_reds > wins_blues ? "КРАСНЫХ" : wins_blues > wins_reds ? "СИНИХ" : "ДРУЖБЫ"
		to_chat(GLOB.player_list, span_alert("ВИОЛЕНС ЗАВЕРШЁН! ОБЩАЯ ПОБЕДА — [final_winner] ([wins_reds]:[wins_blues])!"))
		SSticker.force_ending = FORCE_END_ROUND
		return
	// очищаем команды
	red_team = list()
	blue_team = list()
	// сбрасываем таймер-экраны для всех бойцов — новый раунд создаст их заново
	// через register_combatant_for_timer при спавне.
	for(var/timer_ckey in timer_screens.Copy())
		unregister_combatant_from_timer(timer_ckey)
	message_admins(span_danger("VM: Current round [current_round] preparing!"))
	if(current_round != 1)
		// перемешанные точки спауна команд
		var/list/red_spawns = get_team_spawn_turfs("red")
		var/list/blue_spawns = get_team_spawn_turfs("blue")
		for(var/mob/M in GLOB.player_list.Copy())
			var/datum/violence_player/VP = vp_get_player(M?.ckey)
			if(!VP)
				continue
			// уже сидит в лобби — не трогаем
			if(isnewplayer(M))
				continue
			var/mob/living/carbon/human/H = ishuman(M) ? M : null
			var/is_fighter = H?.mind?.has_antag_datum(/datum/antagonist/combatant/red) || H?.mind?.has_antag_datum(/datum/antagonist/combatant/blue)
			// зрители и админы, не играющие в раунде, — не трогаем
			if(!is_fighter && VP.team != "red" && VP.team != "blue")
				continue
			// выживший боец: лечение и перенос на точку своей команды
			if(is_fighter && H.stat != DEAD && H.client)
				var/is_red = H.mind.has_antag_datum(/datum/antagonist/combatant/red)
				VP.team = is_red ? "red" : "blue"
				H.revive(HEAL_ALL)
				var/turf/spawn_turf
				if(is_red)
					spawn_turf = take_spawn_from_list(red_spawns)
					LAZYOR(red_team, H.mind)
				else
					spawn_turf = take_spawn_from_list(blue_spawns)
					LAZYOR(blue_team, H.mind)
				if(spawn_turf)
					H.forceMove(spawn_turf)
				register_combatant_for_timer(H)
				SEND_SOUND(H, sound(null, channel = CHANNEL_EVENT_MUSIC))
				continue
			// мёртвый боец: сброс покупок и возврат в лобби
			var/saved_ckey = M.ckey
			VP.saved_items = list()
			VP.loadout_items = list()
			M.mind?.remove_all_antag_datums()
			SEND_SOUND(M, sound(null, channel = CHANNEL_EVENT_MUSIC))
			qdel(M)
			var/mob/dead/new_player/NP = new()
			NP.PossessByPlayer(saved_ckey)

	clean_arena()
	addtimer(CALLBACK(src, PROC_REF(prepare_new_round)), 10 SECONDS)

/datum/controller/subsystem/violence/proc/adjust_arena_light(new_color, new_alpha)
	main_area?.set_base_lighting(new_color, new_alpha)
