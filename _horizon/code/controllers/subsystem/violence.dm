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

	// list of /atom/movable/screen/timelimit instances shown to combatants.
	// Each entry is keyed by ckey. Created by register_combatant_for_timer()
	// when a combatant spawns; qdel'd by unregister_combatant_from_timer()
	// when they die or leave the arena. Iterated by update_timer() to push
	// new countdown text to every connected player.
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

/// Creates a /atom/movable/screen/timelimit for the given mob's client and
/// adds it to their client.screen. Idempotent — if the player already has
/// a timer screen registered, returns the existing one.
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

/// Removes the /atom/movable/screen/timelimit for the given ckey from the
/// player's client.screen and qdels it. Called when the player leaves the
/// arena, dies permanently, or disconnects.
/datum/controller/subsystem/violence/proc/unregister_combatant_from_timer(ckey)
	var/atom/movable/screen/timelimit/timer = timer_screens[ckey]
	if(!timer)
		return
	var/mob/M = get_mob_by_ckey(ckey)
	if(M?.client)
		M.client.screen -= timer
	qdel(timer)
	timer_screens -= ckey

/// [HORIZON-ADD] Auto-balance check: returns the team the player should join
/// to keep both teams within 2 players of each other.
/// Argument is the team the player WANTS to join ("red" or "blue").
/// If joining the requested team would put that team 2+ players ahead of
/// the other, return the OTHER team instead. Otherwise return the requested team.
/datum/controller/subsystem/violence/proc/auto_balance_check(requested_team)
	var/red_count = LAZYLEN(red_team)
	var/blue_count = LAZYLEN(blue_team)
	if(requested_team == "red" && red_count - blue_count >= 1)
		// Red is already at least as big as blue — joining would make red +1 over blue.
		// If red would be 2+ ahead, swap.
		if(red_count + 1 - blue_count >= 2)
			return "blue"
	else if(requested_team == "blue" && blue_count - red_count >= 1)
		if(blue_count + 1 - red_count >= 2)
			return "red"
	return requested_team

/// [HORIZON-ADD] Returns a turf on a landmark of the requested team.
/// Used by new_round() to relocate combatants to their team spawn points
/// without having to send them back to the lobby.
/datum/controller/subsystem/violence/proc/get_team_spawn_turf(team)
	var/landmark_name = team == "red" ? JOB_COMBATANT_RED : JOB_COMBATANT_BLUE
	var/list/landmarks = LAZYACCESS(GLOB.jobspawn_overrides, landmark_name)
	if(!length(landmarks))
		return null
	var/obj/effect/landmark/start/chosen = pick(landmarks)
	return get_turf(chosen)

/// [HORIZON-ADD] Opens the violence shop TGUI for the given mob.
/// Called by prepare_new_round() for both /mob/dead/new_player (those still
/// in the lobby) AND /mob/living/carbon/human combatants (those who survived
/// the previous round and were relocated to their team landmark by new_round()).
/// Both can buy gear between rounds — survivors can top up their loadout,
/// new arrivals can pick their first one.
/datum/controller/subsystem/violence/proc/open_violence_shop(mob/user)
	if(!user || !user.ckey)
		return
	var/datum/violence_shop/shop = new(user.ckey)
	shop.ui_interact(user)

/// Helper that sets both total_positions and spawn_positions on a combatant job.
/// Replaces the legacy SSjob.SetJobPositions(job_type, total, spawn, force) API
/// which was removed in modern TG. The modern way is direct assignment to
/// /datum/job/total_positions and /datum/job/spawn_positions (see the canonical
/// use in code/controllers/subsystem/job.dm:130-131).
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
	// включаем киллкаунтер
	GLOB.prikol_mode = TRUE
	message_admins(span_danger("VM: KC enabled!"))
	// включаем турнирный режим
	GLOB.is_tournament_rules = TRUE
	message_admins(span_danger("VM: Tournament mode enabled!"))
	message_admins(span_danger("VM: Map seeded!"))
	// генерируем штуки для закупа
	generate_violence_gear()
	message_admins(span_danger("VM: Gear generated!"))
	// отключаем ивенты станции
	GLOB.disable_fucking_station_shit_please = TRUE
	message_admins(span_danger("VM: Misc station things disabled!"))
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
	// Modern TG no longer has GLOB.position_categories / GLOB.exp_jobsmap.
	// The legacy experience/positions subsystem was rewritten; SSjob now
	// discovers combatant jobs automatically via SSjob.all_occupations and
	// the job_categories bitfield on /datum/job (see code/datums/job_configs/).
	// Combatant jobs are flagged with EXP_TYPE_COMBATANT_RED / BLUE so they
	// show up correctly in any UI that filters by experience category.
	message_admins(span_danger("VM: Combatant jobs registered via SSjob!"))
	// удаляем все CTF-машины из мира. Modern TG: GLOB.machines удалён,
	// итерация машин идёт через SSmachines.get_machines_by_type_and_subtypes().
	// Тип /obj/machinery/capture_the_flag не существует; modern CTF type = /obj/machinery/ctf.
	for(var/obj/machinery/ctf/CTF as anything in SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/ctf))
		qdel(CTF)
	message_admins(span_danger("VM: CTF removed!"))
	// выставляем особый параллакс
	GLOB.forced_parallax_type = 100
	message_admins(span_danger("VM: Parallax adjusted!"))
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
	for(var/list/spawner in GLOB.mob_spawners)
		QDEL_LIST_ASSOC(spawner)
	message_admins(span_danger("VM: All ghost spawners removed!"))
	// [HORIZON-ADD] Open combatant job slots immediately so players can
	// join via the lobby team-picker buttons from t=0. Previously the
	// first prepare_new_round() that sets 999 slots was scheduled 1s + 10s
	// after setup_everything(), leaving an 11-second window where the lobby
	// buttons returned 'Combantant: Red is unavailable' (JOB_UNAVAILABLE_SLOTFULL)
	// because total_positions was still 0.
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

			// Modern TG has no /datum/disease/heart_failure type. The legacy
			// ForceContractDisease hack was an elaborate way to force a crit-state
			// human to die on the next tick without applying gibbing damage.
			// The modern equivalent is just H.death() — android/IPC/TAG mobs
			// already go through that path on the previous branch.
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
		// Player is permanently dead this round — remove their timer screen.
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
	// timer_screens is an assoc list keyed by ckey -> screen object.
	// Iterating `for (X in assoc_list)` yields KEYS (the ckey strings),
	// not values — which was causing 'Cannot execute "guest12345".update_info()'
	// runtimes because BYOND tried to call update_info() on a string.
	// Iterate by key and look up the value explicitly.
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
// [HORIZON-ADD] Пропускаем живых бойцов (с antag_datum combatant/red или blue и с
// живым клиентом) — new_round() только что перенёс их на ландмарк, нельзя их удалять.
/datum/controller/subsystem/violence/proc/clean_arena()
	var/count_deleted = 0
	for(var/atom/A in main_area)
		if(ismob(A))
			var/mob/M = A
			// Пропускаем живых игроков-комбатантов — они перенесены сюда new_round().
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

// новый раунд: очищает арену и переносит выживших бойцов обратно на их
// командные ландмарки. Мёртвые игроки возвращаются в лобби как new_player
// (с очищенными saved_items и loadout_items) чтобы снова выбрать команду.
/datum/controller/subsystem/violence/proc/new_round()
	current_round++
	// проверяем, был ли предыдущий раунд финальным
	if(current_round == VIOLENCE_FINAL_ROUND)
		return
	// очищаем команды (mind-список боящихся в этом раунде)
	red_team = list()
	blue_team = list()
	// сбрасываем таймер-экраны для всех бойцов — новый раунд создаст их заново
	// через register_combatant_for_timer при спавне / переносе на ландмарк.
	for(var/timer_ckey in timer_screens)
		unregister_combatant_from_timer(timer_ckey)
	message_admins(span_danger("VM: Current round [current_round] preparing!"))
	if(current_round != 1)
		for(var/mob/M in GLOB.player_list)
			// [HORIZON-ADD] Гибнутые/дастленные бойцы становятся /mob/dead/observer
			// (ghostize() в gib()/dust() создаёт призрака и удаляет тело).
			// Раньше цикл пропускал их через if(!ishuman(M)) continue —
			// и игрок застревал в призраке навсегда, не возвращаясь в лобби.
			// Теперь обрабатываем observer отдельно: переносим в new_player.
			if(isobserver(M))
				var/mob/dead/observer/O = M
				var/datum/violence_player/VP = vp_get_player(O.ckey)
				if(!VP)
					continue
				// Сбрасываем покупки мёртвого игрока.
				VP.saved_items = list()
				VP.loadout_items = list()
				SEND_SOUND(O, sound(null, channel = CHANNEL_EVENT_MUSIC))
				var/mob/dead/new_player/NP = new()
				if(O.mind)
					O.mind.remove_all_antag_datums()
					O.mind.transfer_to(NP)
				else
					NP.ckey = O.ckey
				qdel(O)
				continue
			if(!ishuman(M))
				continue
			var/mob/living/carbon/human/H = M
			var/datum/violence_player/VP = vp_get_player(H.ckey)
			if(!VP)
				continue
			// Мёртвые игроки: сбрасываем их купленные предметы (не должны
			// сохраняться между раундами у мёртвых, как просил юзер) и
			// возвращаем их в лобби как new_player, чтобы могли снова нажать
			// кнопку команды. Тело удаляется, но это нормально — игрок уже
			// мёртв и его экипировка не нужна.
			if(H.stat == DEAD)
				VP.saved_items = list()
				VP.loadout_items = list()
				SEND_SOUND(H, sound(null, channel = CHANNEL_EVENT_MUSIC))
				// [HORIZON-ADD] Переносим игрока в новое тело new_player через
				// mind.transfer_to() — это корректно переносит клиента на новый
				// моб. Раньше просто присваивалось NP.ckey = H.ckey, что оставляло
				// клиента прикреплённым к H (старому мобу), а после qdel(H)
				// клиент терялся (disconnect из-за 'Mob with client has been
				// deleted') и игрок не мог заново выбрать команду в лобби.
				var/mob/dead/new_player/NP = new()
				if(H.mind)
					H.mind.remove_all_antag_datums()
					H.mind.transfer_to(NP)
				else
					// Нет mind (observer?) — fallback к старому способу.
					NP.ckey = H.ckey
				qdel(H)
				continue
			// Определяем команду игрока — проверяем antag_datum на mind.
			var/team = "red"
			if(H.mind?.has_antag_datum(/datum/antagonist/combatant/blue))
				team = "blue"
			else if(!H.mind?.has_antag_datum(/datum/antagonist/combatant/red))
				// Игрок не в команде — пропускаем (например, наблюдает).
				continue
			// Сохраняем купленные игроком предметы (не базовую экипировку
			// outfit — она фильтруется через blacklisted_types, в котором
			// перечислены: jackboots, color/red uniform, headset, card/id и т.д.).
			// Эти типы будут выданы заново через equip_everything() ниже.
			var/list/saved_shit = H.get_all_gear()
			for(var/obj/item/I as anything in saved_shit)
				if(!I || (I.type in blacklisted_types))
					continue
				LAZYADD(VP.saved_items, I.type)
			// Полное лечение.
			H.revive(HEAL_ALL, excess_healing = INFINITY)
			// Телепорт на ландмарк команды.
			var/turf/spawn_turf = get_team_spawn_turf(team)
			if(spawn_turf)
				H.forceMove(spawn_turf)
			else
				message_admins(span_danger("VM: Не найден ландмарк для команды [team]! Игрок [key_name(H)] останется на текущей позиции."))
			// Останавливаем бой (снимаем combat mode).
			H.set_combat_mode(FALSE)
			// Аннонсим игроку.
			to_chat(H, span_boldnotice("Раунд [current_round]! Переносим вас на вашу базу."))
			// Регистрируем заново таймер-экран (он был снят выше).
			register_combatant_for_timer(H)
			// [HORIZON-ADD] Удаляем только НЕ-базовую экипировку — купленные
			// предметы (оружие, броня, медикиты и т.д.). Базовая экипировка
			// outfit (uniform, shoes, id, headset) НЕ удаляется — она остаётся
			// на игроке, чтобы не пересоздавать outfit заново.
			// Раньше я делал qdel() всего gear — это удаляло базовую одежду,
			// что выглядело как баг (игрок оказывался голым на секунду).
			var/list/current_gear = H.get_all_gear()
			for(var/obj/item/old_item as anything in current_gear)
				if(QDELETED(old_item))
					continue
				if(old_item.type in blacklisted_types)
					continue // базовая экипировка outfit — оставляем.
				qdel(old_item)
			// Также снимаем и удаляем held items (если они не базовые).
			// ВАЖНО: qdel() в предыдущем цикле мог установить элементы
			// held_items в null (doUnEquip делает held_items[i] = null),
			// поэтому нужна null-проверка — иначе 'Cannot read null.type'.
			for(var/obj/item/held_item as anything in H.held_items)
				if(QDELETED(held_item))
					continue
				if(held_item.type in blacklisted_types)
					continue
				qdel(held_item)
			// Заново экипируем всё что игрок купил в прошлом раунде + saved_items.
			// Это НЕ выдаст базовую экипировку заново (её типы не в saved_items).
			VP.equip_everything(H)
			// Не удаляем antag_datum — оставляем как есть, что сохраняет
			// team hud и faction.

	clean_arena()
	addtimer(CALLBACK(src, PROC_REF(prepare_new_round)), 10 SECONDS)

/datum/controller/subsystem/violence/proc/adjust_arena_light(new_color, new_alpha)
	main_area?.set_base_lighting(new_color, new_alpha)
